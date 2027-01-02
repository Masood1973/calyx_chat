import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../data/calyx_store.dart';

class LoungeAudioService {
  LoungeAudioService({
    required this.store,
    required this.myUserId,
    this.onRenderersChanged,
  });

  static const MethodChannel _permChannel = MethodChannel(
    'calyxchat/permissions',
  );

  final CalyxStore store;
  final String myUserId;
  final VoidCallback? onRenderersChanged;

  MediaStream? _localStream;
  MediaStream? _localVideoStream;
  final RTCVideoRenderer _localVideoRenderer = RTCVideoRenderer();
  bool _localRendererInitialized = false;
  final Map<String, RTCPeerConnection> _peers = <String, RTCPeerConnection>{};
  final Map<String, RTCVideoRenderer> _remoteRenderers =
      <String, RTCVideoRenderer>{};
  final Map<String, bool> _remoteDescSet = <String, bool>{};
  final Map<String, List<RTCIceCandidate>> _pendingIce =
      <String, List<RTCIceCandidate>>{};
  StreamSubscription<Map<String, dynamic>>? _signalSub;
  bool _disposed = false;
  bool _muted = false;
  bool _speakerOn = true;
  bool _videoOn = false;
  bool _isFrontCamera = true;

  bool get isMuted => _muted;
  bool get isSpeakerOn => _speakerOn;
  bool get isVideoOn => _videoOn;
  bool get isFrontCamera => _isFrontCamera;
  RTCVideoRenderer? get localVideoRenderer =>
      (_videoOn &&
              _localRendererInitialized &&
              _localVideoRenderer.srcObject != null)
          ? _localVideoRenderer
          : null;
  RTCVideoRenderer? remoteRendererFor(String userId) {
    final RTCVideoRenderer? r = _remoteRenderers[userId];
    return (r != null && r.srcObject != null) ? r : null;
  }
  List<RTCVideoRenderer> get remoteRenderers =>
      _remoteRenderers.values.toList(growable: false);

  Future<void> start(
    List<String> initialParticipantIds, {
    bool initialVideo = false,
  }) async {
    if (_disposed) return;
    // Subscribe before async permission/mic setup so no peer offer is missed.
    _signalSub ??= store.callSignals.listen(_handleSignal);

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _permChannel.invokeMethod<bool>(
          'requestCallPermissions',
          <String, dynamic>{'video': initialVideo},
        );
      } catch (_) {}
    }
    try {
      _localStream = await navigator.mediaDevices.getUserMedia(
        <String, dynamic>{
          'audio': <String, dynamic>{
            'echoCancellation': true,
            'noiseSuppression': true,
            'autoGainControl': true,
          },
          'video': false,
        },
      );
    } catch (_) {
      // Receive-only if microphone unavailable
    }
    if (initialVideo && !_disposed) {
      await setVideoEnabled(true);
    }
    if (_disposed) {
      await _cleanupLocalStream();
      return;
    }
    await setSpeakerphoneOn(_speakerOn);
    await syncParticipants(initialParticipantIds);
  }

  Future<bool> setVideoEnabled(bool enabled) async {
    if (_disposed) return false;
    if (!enabled) {
      _videoOn = false;
      try {
        _localVideoStream
            ?.getTracks()
            .forEach((MediaStreamTrack t) => t.stop());
        await _localVideoStream?.dispose();
      } catch (_) {}
      _localVideoStream = null;
      if (_localRendererInitialized) {
        _localVideoRenderer.srcObject = null;
      }
      onRenderersChanged?.call();
      return true;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _permChannel.invokeMethod<bool>(
          'requestCallPermissions',
          <String, dynamic>{'video': true},
        );
      } catch (_) {}
    }
    try {
      if (!_localRendererInitialized) {
        await _localVideoRenderer.initialize();
        _localRendererInitialized = true;
      }
      final MediaStream camStream = await navigator.mediaDevices.getUserMedia(
        <String, dynamic>{
          'audio': false,
          'video': <String, dynamic>{
            'facingMode': _isFrontCamera ? 'user' : 'environment',
          },
        },
      );
      if (_disposed) {
        camStream.getTracks().forEach((MediaStreamTrack t) => t.stop());
        await camStream.dispose();
        return false;
      }
      _localVideoStream = camStream;
      _localVideoRenderer.srcObject = camStream;
      _videoOn = true;
      onRenderersChanged?.call();

      final List<MediaStreamTrack> vTracks = camStream.getVideoTracks();
      if (vTracks.isNotEmpty) {
        for (final MapEntry<String, RTCPeerConnection> entry in _peers.entries) {
          try {
            await entry.value.addTrack(vTracks.first, camStream);
            final RTCSessionDescription offer =
                await entry.value.createOffer();
            await entry.value.setLocalDescription(offer);
            store.sendCallSignal(<String, dynamic>{
              'type': 'lounge_offer',
              'toUserId': entry.key,
              'sdp': offer.toMap(),
            });
          } catch (_) {}
        }
      }
      return true;
    } catch (_) {
      _videoOn = false;
      onRenderersChanged?.call();
      return false;
    }
  }

  Future<void> switchCamera() async {
    if (_disposed || !_videoOn || _localVideoStream == null) return;
    final List<MediaStreamTrack> videoTracks =
        _localVideoStream!.getVideoTracks();
    if (videoTracks.isEmpty) return;

    if (!kIsWeb) {
      await Helper.switchCamera(videoTracks.first);
      _isFrontCamera = !_isFrontCamera;
      onRenderersChanged?.call();
      return;
    }

    final bool nextFront = !_isFrontCamera;
    final String targetFacing = nextFront ? 'user' : 'environment';
    String? oldDeviceId;
    try {
      oldDeviceId = videoTracks.first.getSettings()['deviceId'] as String?;
    } catch (_) {}

    // Stop and dispose current camera track FIRST — Android/iOS browsers lock hardware to 1 active camera
    for (final MediaStreamTrack old in List<MediaStreamTrack>.from(videoTracks)) {
      try {
        await old.stop();
        await _localVideoStream!.removeTrack(old);
      } catch (_) {}
    }
    _localVideoRenderer.srcObject = null;
    try {
      await _localVideoStream?.dispose();
    } catch (_) {}
    _localVideoStream = null;
    await Future<void>.delayed(const Duration(milliseconds: 120));

    MediaStream? newStream;
    try {
      newStream = await navigator.mediaDevices.getUserMedia(<String, dynamic>{
        'audio': false,
        'video': <String, dynamic>{
          'facingMode': <String, dynamic>{'exact': targetFacing},
        },
      });
      final List<MediaStreamTrack> t = newStream.getVideoTracks();
      final String? gotId = t.isNotEmpty
          ? t.first.getSettings()['deviceId'] as String?
          : null;
      if (oldDeviceId != null && gotId != null && gotId == oldDeviceId) {
        for (final MediaStreamTrack tr in t) {
          await tr.stop();
        }
        await newStream.dispose();
        newStream = null;
      }
    } catch (_) {
      newStream = null;
    }

    if (newStream == null) {
      try {
        final List<MediaDeviceInfo> devices =
            await navigator.mediaDevices.enumerateDevices();
        final List<MediaDeviceInfo> cams = devices
            .where((MediaDeviceInfo d) => d.kind == 'videoinput')
            .toList();
        final List<MediaDeviceInfo> others = cams
            .where((MediaDeviceInfo c) => c.deviceId != oldDeviceId)
            .toList();
        // Prioritize matching label (back/rear/environment vs front/user)
        others.sort((MediaDeviceInfo a, MediaDeviceInfo b) {
          final String la = a.label.toLowerCase();
          final String lb = b.label.toLowerCase();
          final bool ma = nextFront
              ? (la.contains('front') || la.contains('user'))
              : (la.contains('back') ||
                    la.contains('rear') ||
                    la.contains('environment'));
          final bool mb = nextFront
              ? (lb.contains('front') || lb.contains('user'))
              : (lb.contains('back') ||
                    lb.contains('rear') ||
                    lb.contains('environment'));
          if (ma == mb) return 0;
          return ma ? -1 : 1;
        });
        for (final MediaDeviceInfo cam in others) {
          try {
            newStream = await navigator.mediaDevices.getUserMedia(
              <String, dynamic>{
                'audio': false,
                'video': <String, dynamic>{
                  'deviceId': <String, dynamic>{'exact': cam.deviceId},
                },
              },
            );
            break;
          } catch (_) {}
        }
      } catch (_) {}
    }

    if (newStream == null) {
      // Fallback: re-open previous camera if switch failed
      try {
        newStream = await navigator.mediaDevices.getUserMedia(<String, dynamic>{
          'audio': false,
          'video': <String, dynamic>{
            'facingMode': _isFrontCamera ? 'user' : 'environment',
          },
        });
      } catch (_) {}
      if (newStream != null) {
        final List<MediaStreamTrack> ft = newStream.getVideoTracks();
        if (ft.isNotEmpty) {
          for (final RTCPeerConnection pc in _peers.values) {
            for (final RTCRtpSender s in await pc.getSenders()) {
              if (s.track?.kind == 'video') {
                try {
                  await s.replaceTrack(ft.first);
                } catch (_) {}
              }
            }
          }
          _localVideoStream = newStream;
          _localVideoRenderer.srcObject = newStream;
          onRenderersChanged?.call();
        }
      }
      return;
    }
    final List<MediaStreamTrack> newTracks = newStream.getVideoTracks();
    if (newTracks.isEmpty) {
      await newStream.dispose();
      return;
    }
    final MediaStreamTrack newTrack = newTracks.first;
    for (final RTCPeerConnection pc in _peers.values) {
      final List<RTCRtpSender> senders = await pc.getSenders();
      for (final RTCRtpSender s in senders) {
        if (s.track?.kind == 'video') {
          try {
            await s.replaceTrack(newTrack);
          } catch (_) {}
        }
      }
    }
    try {
      await _localVideoStream?.dispose();
    } catch (_) {}
    _localVideoStream = newStream;
    _localVideoRenderer.srcObject = newStream;
    _isFrontCamera = nextFront;
    onRenderersChanged?.call();
  }

  Future<void> syncParticipants(List<String> participantIds) async {
    if (_disposed) return;
    final Set<String> activeOthers = participantIds
        .where((String id) => id.isNotEmpty && id != myUserId)
        .toSet();

    // Remove peers who left
    final List<String> toRemove = _peers.keys
        .where((String id) => !activeOthers.contains(id))
        .toList();
    for (final String id in toRemove) {
      await _closePeer(id);
    }

    // Deterministically initiate offers to peers with higher ID
    for (final String peerId in activeOthers) {
      if (!_peers.containsKey(peerId) && myUserId.compareTo(peerId) < 0) {
        await _createOfferFor(peerId);
      }
    }
  }

  Future<RTCPeerConnection> _createPeer(String peerId) async {
    final RTCPeerConnection pc = await createPeerConnection(<String, dynamic>{
      'iceServers': <Map<String, dynamic>>[
        <String, dynamic>{
          'urls': <String>[
            'stun:stun.l.google.com:19302',
            'stun:stun1.l.google.com:19302',
            'stun:stun.cloudflare.com:3478',
          ],
        },
      ],
    });
    _peers[peerId] = pc;
    _remoteDescSet[peerId] = false;
    _pendingIce[peerId] = <RTCIceCandidate>[];

    final RTCVideoRenderer renderer = RTCVideoRenderer();
    await renderer.initialize();
    _remoteRenderers[peerId] = renderer;

    pc.onTrack = (RTCTrackEvent event) {
      if (_disposed) return;
      if (event.streams.isNotEmpty) {
        renderer.srcObject = event.streams.first;
        onRenderersChanged?.call();
      }
    };

    if (_localStream != null) {
      for (final MediaStreamTrack track in _localStream!.getAudioTracks()) {
        track.enabled = !_muted;
        await pc.addTrack(track, _localStream!);
      }
    }
    if (_localVideoStream != null) {
      for (final MediaStreamTrack track in _localVideoStream!.getVideoTracks()) {
        await pc.addTrack(track, _localVideoStream!);
      }
    }

    pc.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate == null || _disposed) return;
      store.sendCallSignal(<String, dynamic>{
        'type': 'lounge_ice',
        'toUserId': peerId,
        'candidate': candidate.toMap(),
      });
    };

    return pc;
  }

  Future<void> _createOfferFor(String peerId) async {
    try {
      final RTCPeerConnection pc = await _createPeer(peerId);
      final RTCSessionDescription offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      store.sendCallSignal(<String, dynamic>{
        'type': 'lounge_offer',
        'toUserId': peerId,
        'sdp': offer.toMap(),
      });
    } catch (_) {}
  }

  Future<void> _handleSignal(Map<String, dynamic> signal) async {
    if (_disposed) return;
    final String? type = signal['type'] as String?;
    final String fromId = signal['fromUserId'] as String? ?? '';
    if (fromId.isEmpty || fromId == myUserId) return;

    if (type == 'lounge_offer') {
      final Map<String, dynamic>? sdp = signal['sdp'] as Map<String, dynamic>?;
      if (sdp == null) return;
      try {
        await _closePeer(fromId);
        final RTCPeerConnection pc = await _createPeer(fromId);
        await pc.setRemoteDescription(
          RTCSessionDescription(sdp['sdp'] as String?, sdp['type'] as String?),
        );
        _remoteDescSet[fromId] = true;
        await _flushIce(fromId);
        final RTCSessionDescription answer = await pc.createAnswer();
        await pc.setLocalDescription(answer);
        store.sendCallSignal(<String, dynamic>{
          'type': 'lounge_answer',
          'toUserId': fromId,
          'sdp': answer.toMap(),
        });
      } catch (_) {}
    } else if (type == 'lounge_answer') {
      final Map<String, dynamic>? sdp = signal['sdp'] as Map<String, dynamic>?;
      final RTCPeerConnection? pc = _peers[fromId];
      if (sdp != null && pc != null) {
        try {
          await pc.setRemoteDescription(
            RTCSessionDescription(
              sdp['sdp'] as String?,
              sdp['type'] as String?,
            ),
          );
          _remoteDescSet[fromId] = true;
          await _flushIce(fromId);
        } catch (_) {}
      }
    } else if (type == 'lounge_ice') {
      final Map<String, dynamic>? candMap =
          signal['candidate'] as Map<String, dynamic>?;
      if (candMap == null) return;
      final RTCIceCandidate candidate = RTCIceCandidate(
        candMap['candidate'] as String?,
        candMap['sdpMid'] as String?,
        candMap['sdpMLineIndex'] as int?,
      );
      final RTCPeerConnection? pc = _peers[fromId];
      if (pc != null && (_remoteDescSet[fromId] ?? false)) {
        try {
          await pc.addCandidate(candidate);
        } catch (_) {}
      } else {
        _pendingIce
            .putIfAbsent(fromId, () => <RTCIceCandidate>[])
            .add(candidate);
      }
    }
  }

  Future<void> _flushIce(String peerId) async {
    final RTCPeerConnection? pc = _peers[peerId];
    final List<RTCIceCandidate>? list = _pendingIce[peerId];
    if (pc == null || list == null) return;
    for (final RTCIceCandidate c in list) {
      try {
        await pc.addCandidate(c);
      } catch (_) {}
    }
    list.clear();
  }

  void setMuted(bool muted) {
    _muted = muted;
    if (_localStream == null) return;
    for (final MediaStreamTrack t in _localStream!.getAudioTracks()) {
      t.enabled = !muted;
    }
  }

  Future<void> setSpeakerphoneOn(bool enabled) async {
    _speakerOn = enabled;
    if (kIsWeb) return;
    try {
      await Helper.setSpeakerphoneOn(enabled);
    } catch (_) {}
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _permChannel.invokeMethod<bool>(
          'setSpeakerMode',
          <String, dynamic>{'speaker': enabled},
        );
      } catch (_) {}
    }
  }

  Future<void> _closePeer(String peerId) async {
    final RTCPeerConnection? pc = _peers.remove(peerId);
    final RTCVideoRenderer? renderer = _remoteRenderers.remove(peerId);
    _remoteDescSet.remove(peerId);
    _pendingIce.remove(peerId);
    try {
      renderer?.srcObject = null;
      await renderer?.dispose();
    } catch (_) {}
    try {
      await pc?.close();
    } catch (_) {}
  }

  Future<void> _cleanupLocalStream() async {
    try {
      _localStream?.getTracks().forEach((MediaStreamTrack t) => t.stop());
      await _localStream?.dispose();
    } catch (_) {}
    _localStream = null;
    try {
      _localVideoStream?.getTracks().forEach((MediaStreamTrack t) => t.stop());
      await _localVideoStream?.dispose();
    } catch (_) {}
    _localVideoStream = null;
    if (_localRendererInitialized) {
      try {
        _localVideoRenderer.srcObject = null;
        await _localVideoRenderer.dispose();
      } catch (_) {}
      _localRendererInitialized = false;
    }
  }

  Future<void> leave() async {
    _disposed = true;
    await _signalSub?.cancel();
    _signalSub = null;
    final List<String> ids = _peers.keys.toList();
    for (final String id in ids) {
      await _closePeer(id);
    }
    await _cleanupLocalStream();
    if (!kIsWeb) {
      try {
        await Helper.setSpeakerphoneOn(false);
      } catch (_) {}
      if (defaultTargetPlatform == TargetPlatform.android) {
        try {
          await _permChannel.invokeMethod<bool>(
            'setSpeakerMode',
            <String, dynamic>{'speaker': false},
          );
        } catch (_) {}
      }
    }
  }
}
