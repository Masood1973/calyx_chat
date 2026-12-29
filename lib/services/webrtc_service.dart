import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;

import '../data/calyx_store.dart';
import '../services/chat_service.dart';

enum WebRtcCallState { connecting, calling, ringing, connected, ended, error }

class WebRtcCallController extends ChangeNotifier {
  static const MethodChannel _permChannel = MethodChannel(
    'calyxchat/permissions',
  );

  WebRtcCallController({
    required this.store,
    required this.peerId,
    required this.isVideo,
    required this.callId,
    this.incomingOffer,
  });

  final CalyxStore store;
  final String peerId;
  final bool isVideo;
  final String callId;
  final Map<String, dynamic>? incomingOffer;

  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();

  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  StreamSubscription<Map<String, dynamic>>? _signalSub;
  Timer? _ringTimeoutTimer;
  final List<RTCIceCandidate> _pendingIce = <RTCIceCandidate>[];
  bool _remoteDescSet = false;

  WebRtcCallState _state = WebRtcCallState.connecting;
  String? _statusMessage;
  bool _hasLocalVideo = false;
  bool _hasRemoteVideo = false;
  bool _disposed = false;

  WebRtcCallState get state => _state;
  String? get statusMessage => _statusMessage;
  bool get hasLocalVideo => _hasLocalVideo;
  bool get hasRemoteVideo => _hasRemoteVideo;

  Future<bool> _ensureAndroidCallPermissions() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      final bool? granted = await _permChannel.invokeMethod<bool>(
        'requestCallPermissions',
        <String, dynamic>{'video': isVideo},
      );
      return granted ?? false;
    } catch (_) {
      return true;
    }
  }

  Future<void> _setKeepScreenOn(bool enabled) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _permChannel.invokeMethod<bool>(
        'setKeepScreenOn',
        <String, dynamic>{'enabled': enabled},
      );
    } catch (_) {}
  }

  Future<void> start() async {
    try {
      await _setKeepScreenOn(true);
      final bool permsOk = await _ensureAndroidCallPermissions();
      if (_disposed) return;

      await localRenderer.initialize();
      await remoteRenderer.initialize();

      if (permsOk) {
        _localStream = await _acquireUserMedia(wantVideo: isVideo);
      } else {
        _statusMessage = 'Microphone permission denied (receive-only)';
      }
      if (_disposed) return;

      if (_localStream != null) {
        localRenderer.srcObject = _localStream;
        _hasLocalVideo = _localStream!.getVideoTracks().isNotEmpty;
      }
      await _applySmartAudioRoute();
      if (!kIsWeb) {
        try {
          navigator.mediaDevices.ondevicechange = (_) {
            _applySmartAudioRoute();
          };
        } catch (_) {}
      }

      final List<Map<String, dynamic>> iceServers = await _fetchIceServers();
      _pc = await createPeerConnection(<String, dynamic>{
        'iceServers': iceServers,
        'iceCandidatePoolSize': 4,
      });

      if (_localStream != null) {
        for (final MediaStreamTrack track in _localStream!.getTracks()) {
          await _pc!.addTrack(track, _localStream!);
        }
      }

      _pc!.onIceCandidate = (RTCIceCandidate candidate) {
        if (candidate.candidate == null) return;
        store.sendCallSignal(<String, dynamic>{
          'type': 'call_ice',
          'toUserId': peerId,
          'callId': callId,
          'candidate': candidate.toMap(),
        });
      };

      _pc!.onTrack = (RTCTrackEvent event) {
        if (event.streams.isNotEmpty) {
          remoteRenderer.srcObject = event.streams.first;
          _hasRemoteVideo = event.streams.first.getVideoTracks().isNotEmpty;
          _setState(WebRtcCallState.connected);
        }
      };

      _pc!.onConnectionState = (RTCPeerConnectionState state) {
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          _setState(WebRtcCallState.connected);
        } else if (state ==
                RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
            state == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
          _setState(WebRtcCallState.ended);
        }
      };

      _signalSub = store.callSignals.listen(_handleSignal);

      if (incomingOffer == null) {
        // Outgoing call: create & send offer
        final RTCSessionDescription offer = await _pc!.createOffer();
        await _pc!.setLocalDescription(offer);
        _setState(WebRtcCallState.calling, message: 'Calling...');
        store.sendCallSignal(<String, dynamic>{
          'type': 'call_offer',
          'toUserId': peerId,
          'callId': callId,
          'isVideo': isVideo,
          'sdp': offer.toMap(),
        });
        _ringTimeoutTimer?.cancel();
        _ringTimeoutTimer = Timer(const Duration(seconds: 40), () {
          if (_disposed) return;
          if (_state == WebRtcCallState.calling ||
              _state == WebRtcCallState.ringing) {
            store.sendCallSignal(<String, dynamic>{
              'type': 'call_end',
              'toUserId': peerId,
              'callId': callId,
              'reason': 'timeout',
            });
            _setState(WebRtcCallState.ended, message: 'No answer');
          }
        });
      } else {
        // Incoming call: apply remote offer & send answer
        await _pc!.setRemoteDescription(
          RTCSessionDescription(
            incomingOffer!['sdp'] as String?,
            incomingOffer!['type'] as String?,
          ),
        );
        _remoteDescSet = true;
        await _flushPendingIce();

        final RTCSessionDescription answer = await _pc!.createAnswer();
        await _pc!.setLocalDescription(answer);
        store.sendCallSignal(<String, dynamic>{
          'type': 'call_answer',
          'toUserId': peerId,
          'callId': callId,
          'sdp': answer.toMap(),
        });
        _setState(WebRtcCallState.connected);
      }
    } catch (e) {
      _setState(WebRtcCallState.error, message: 'Media/WebRTC error: $e');
    }
  }

  Future<List<Map<String, dynamic>>> _fetchIceServers() async {
    final List<Map<String, dynamic>> defaults = <Map<String, dynamic>>[
      <String, dynamic>{
        'urls': <String>[
          'stun:stun.l.google.com:19302',
          'stun:stun1.l.google.com:19302',
          'stun:stun2.l.google.com:19302',
          'stun:stun.cloudflare.com:3478',
        ],
      },
    ];
    const String turnUrl = String.fromEnvironment('TURN_URL');
    const String turnUser = String.fromEnvironment('TURN_USERNAME');
    const String turnCred = String.fromEnvironment('TURN_CREDENTIAL');
    if (turnUrl.isNotEmpty) {
      defaults.add(<String, dynamic>{
        'urls': turnUrl,
        if (turnUser.isNotEmpty) 'username': turnUser,
        if (turnCred.isNotEmpty) 'credential': turnCred,
      });
    }

    final String? token = store.authToken;
    if (token == null) return defaults;

    try {
      final String base = ChatService().baseUrl;
      final http.Response res = await http
          .get(
            Uri.parse('$base/api/webrtc/ice-servers'),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 3));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final Map<String, dynamic> json =
            jsonDecode(res.body) as Map<String, dynamic>;
        final List<dynamic> raw =
            json['iceServers'] as List<dynamic>? ?? <dynamic>[];
        final List<Map<String, dynamic>> parsed = raw
            .whereType<Map<String, dynamic>>()
            .toList();
        if (parsed.isNotEmpty) return parsed;
      }
    } catch (_) {}
    return defaults;
  }

  bool _hdVideo = true;
  bool get isHdVideo => _hdVideo;

  Future<void> toggleHdVideo() async {
    _hdVideo = !_hdVideo;
    notifyListeners();
    await _applyVideoQuality();
  }

  Future<void> _applyVideoQuality() async {
    if (_pc == null || _disposed) return;
    try {
      final List<RTCRtpSender> senders = await _pc!.getSenders();
      for (final RTCRtpSender sender in senders) {
        if (sender.track?.kind == 'video') {
          final RTCRtpParameters params = sender.parameters;
          final List<RTCRtpEncoding>? encodings = params.encodings;
          if (encodings != null && encodings.isNotEmpty) {
            for (final RTCRtpEncoding enc in encodings) {
              enc.maxBitrate = _hdVideo ? 2500000 : 800000;
              enc.minBitrate = _hdVideo ? 500000 : 150000;
              enc.maxFramerate = _hdVideo ? 30 : 24;
            }
            await sender.setParameters(params);
          }
        }
      }
    } catch (_) {}
  }

  Future<MediaStream?> _acquireUserMedia({required bool wantVideo}) async {
    if (wantVideo) {
      try {
        return await navigator.mediaDevices.getUserMedia(<String, dynamic>{
          'audio': <String, dynamic>{
            'echoCancellation': true,
            'noiseSuppression': true,
            'autoGainControl': true,
          },
          'video': <String, dynamic>{
            'facingMode': 'user',
            'width': <String, dynamic>{'ideal': 1280},
            'height': <String, dynamic>{'ideal': 720},
            'frameRate': <String, dynamic>{'ideal': 30},
          },
        });
      } catch (_) {}
    }
    try {
      return await navigator.mediaDevices.getUserMedia(<String, dynamic>{
        'audio': true,
        'video': wantVideo ? <String, dynamic>{'facingMode': 'user'} : false,
      });
    } catch (_) {
      if (wantVideo) {
        // Fallback to audio-only if camera is missing/blocked
        try {
          return await navigator.mediaDevices.getUserMedia(<String, dynamic>{
            'audio': true,
            'video': false,
          });
        } catch (_) {}
      }
      _statusMessage = 'Microphone unavailable (receive-only)';
      return null;
    }
  }

  Future<void> _handleSignal(Map<String, dynamic> signal) async {
    if (_disposed) return;
    if (signal['callId'] != callId) return;

    final String? type = signal['type'] as String?;
    if (type == 'call_ringing') {
      if (_state == WebRtcCallState.calling ||
          _state == WebRtcCallState.connecting) {
        _setState(WebRtcCallState.ringing, message: 'Ringing...');
      }
    } else if (type == 'call_answer') {
      _ringTimeoutTimer?.cancel();
      _ringTimeoutTimer = null;
      final Map<String, dynamic>? sdp = signal['sdp'] as Map<String, dynamic>?;
      if (sdp != null && _pc != null) {
        await _pc!.setRemoteDescription(
          RTCSessionDescription(sdp['sdp'] as String?, sdp['type'] as String?),
        );
        _remoteDescSet = true;
        await _flushPendingIce();
        _setState(WebRtcCallState.connected);
      }
    } else if (type == 'call_ice') {
      final Map<String, dynamic>? candMap =
          signal['candidate'] as Map<String, dynamic>?;
      if (candMap != null) {
        final RTCIceCandidate candidate = RTCIceCandidate(
          candMap['candidate'] as String?,
          candMap['sdpMid'] as String?,
          candMap['sdpMLineIndex'] as int?,
        );
        if (_remoteDescSet && _pc != null) {
          await _pc!.addCandidate(candidate);
        } else {
          _pendingIce.add(candidate);
        }
      }
    } else if (type == 'call_end') {
      _ringTimeoutTimer?.cancel();
      _ringTimeoutTimer = null;
      final String reason = signal['reason'] as String? ?? 'ended';
      final String msg = reason == 'offline'
          ? 'User is offline'
          : (reason == 'rejected'
                ? 'Call declined'
                : (reason == 'timeout' ? 'No answer' : 'Call ended'));
      _setState(WebRtcCallState.ended, message: msg);
    }
  }

  Future<void> _flushPendingIce() async {
    if (_pc == null) return;
    for (final RTCIceCandidate c in _pendingIce) {
      await _pc!.addCandidate(c);
    }
    _pendingIce.clear();
  }

  void setMuted(bool muted) {
    if (_localStream == null) return;
    for (final MediaStreamTrack t in _localStream!.getAudioTracks()) {
      t.enabled = !muted;
    }
  }

  bool _usingFrontCamera = true;

  bool get usingFrontCamera => _usingFrontCamera;

  Future<void> switchCamera() async {
    if (_localStream == null) return;
    final List<MediaStreamTrack> videoTracks = _localStream!.getVideoTracks();
    if (videoTracks.isEmpty) return;

    if (!kIsWeb) {
      await Helper.switchCamera(videoTracks.first);
      _usingFrontCamera = !_usingFrontCamera;
      notifyListeners();
      return;
    }

    // On Web: request opposite facingMode (or next camera device) and replaceTrack
    try {
      final bool nextFront = !_usingFrontCamera;
      final MediaStream newStream = await navigator.mediaDevices.getUserMedia(
        <String, dynamic>{
          'audio': false,
          'video': <String, dynamic>{
            'facingMode': nextFront ? 'user' : 'environment',
          },
        },
      );
      final List<MediaStreamTrack> newTracks = newStream.getVideoTracks();
      if (newTracks.isEmpty) return;
      final MediaStreamTrack newTrack = newTracks.first;

      for (final MediaStreamTrack oldTrack in videoTracks) {
        await _localStream!.removeTrack(oldTrack);
        await oldTrack.stop();
      }
      await _localStream!.addTrack(newTrack);
      localRenderer.srcObject = _localStream;

      if (_pc != null) {
        final List<RTCRtpSender> senders = await _pc!.getSenders();
        for (final RTCRtpSender sender in senders) {
          if (sender.track?.kind == 'video') {
            await sender.replaceTrack(newTrack);
          }
        }
      }

      _usingFrontCamera = nextFront;
      notifyListeners();
    } catch (_) {}
  }

  void setCameraEnabled(bool enabled) {
    if (_localStream == null) return;
    for (final MediaStreamTrack t in _localStream!.getVideoTracks()) {
      t.enabled = enabled;
    }
  }

  bool? _manualSpeakerOverride;

  Future<void> _applySmartAudioRoute() async {
    if (kIsWeb || _disposed) return;
    if (_manualSpeakerOverride != null) {
      await setSpeakerphoneOn(_manualSpeakerOverride!, fromUser: false);
      return;
    }
    try {
      final List<MediaDeviceInfo> devices = await Helper.enumerateDevices(
        'audiooutput',
      );
      final bool hasHeadset = devices.any((MediaDeviceInfo d) {
        final String label = d.label.toLowerCase();
        final String id = d.deviceId.toLowerCase();
        return label.contains('wired') ||
            label.contains('headset') ||
            label.contains('headphone') ||
            label.contains('earphone') ||
            label.contains('handsfree') ||
            label.contains('bluetooth') ||
            id.contains('wired') ||
            id.contains('headset') ||
            id.contains('bluetooth');
      });
      // When earphones/hands-free are plugged in, avoid forcing speakerphone
      // so audio routes directly to the headset; otherwise speaker for video,
      // earpiece for voice.
      await setSpeakerphoneOn(hasHeadset ? false : isVideo, fromUser: false);
    } catch (_) {
      await setSpeakerphoneOn(isVideo, fromUser: false);
    }
  }

  Future<void> setSpeakerphoneOn(bool enabled, {bool fromUser = true}) async {
    if (fromUser) {
      _manualSpeakerOverride = enabled;
    }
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

  void hangUp() {
    _ringTimeoutTimer?.cancel();
    _ringTimeoutTimer = null;
    store.sendCallSignal(<String, dynamic>{
      'type': 'call_end',
      'toUserId': peerId,
      'callId': callId,
      'reason': 'hangup',
    });
    _setState(WebRtcCallState.ended, message: 'Call ended');
  }

  void _setState(WebRtcCallState next, {String? message}) {
    if (_disposed) return;
    _state = next;
    if (message != null) _statusMessage = message;
    notifyListeners();
    if (next == WebRtcCallState.connected) {
      _applySmartAudioRoute();
      _applyVideoQuality();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _ringTimeoutTimer?.cancel();
    _ringTimeoutTimer = null;
    _setKeepScreenOn(false);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        _permChannel.invokeMethod<bool>('resetAudioMode');
      } catch (_) {}
    }
    if (!kIsWeb) {
      try {
        navigator.mediaDevices.ondevicechange = null;
      } catch (_) {}
    }
    _signalSub?.cancel();
    try {
      _localStream?.getTracks().forEach((MediaStreamTrack t) => t.stop());
      _localStream?.dispose();
    } catch (_) {}
    try {
      _pc?.close();
    } catch (_) {}
    try {
      localRenderer.dispose();
    } catch (_) {}
    try {
      remoteRenderer.dispose();
    } catch (_) {}
    super.dispose();
  }
}
