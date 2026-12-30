import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../data/calyx_store.dart';
import '../models/calyx_models.dart';
import '../services/sound_service.dart';
import '../services/webrtc_service.dart';
import '../theme/calyx_theme.dart';
import '../widgets/calyx_widgets.dart';

enum CallMode { voice, video, groupVideo }

class CallScreen extends StatefulWidget {
  const CallScreen({
    super.key,
    required this.contact,
    this.initialMode = CallMode.voice,
    this.groupMembers = const <Contact>[],
    this.store,
    this.incomingCall,
  });

  final Contact contact;
  final CallMode initialMode;
  final List<Contact> groupMembers;
  final CalyxStore? store;
  final IncomingCall? incomingCall;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  late CallMode _mode;
  bool _muted = false;
  bool _speakerOn = true;
  bool _cameraOn = true;
  late int _elapsedSeconds;
  Timer? _timer;
  WebRtcCallController? _rtc;
  bool _closing = false;
  bool _handRaised = false;
  bool _noiseSuppression = true;
  bool _backgroundBlur = false;
  bool _screenSharing = false;
  String? _floatingReaction;

  bool get _isRealCall =>
      widget.store != null && widget.contact.id.startsWith('usr_');

  @override
  void initState() {
    super.initState();
    widget.store?.setInActiveCall(true);
    _mode = widget.initialMode;
    _speakerOn = _mode != CallMode.voice;

    if (_isRealCall) {
      _elapsedSeconds = 0;
      final bool isTransferAccept = widget.incomingCall?.isTransfer == true;
      final String callId =
          widget.incomingCall?.callId ??
          'call_${DateTime.now().microsecondsSinceEpoch}';
      _rtc = WebRtcCallController(
        store: widget.store!,
        peerId: widget.contact.id,
        isVideo: _mode == CallMode.video,
        callId: callId,
        incomingOffer: isTransferAccept ? null : widget.incomingCall?.offerSdp,
        isTransferAccept: isTransferAccept,
      )..addListener(_onRtcChanged);
      _rtc!.start();
      if (widget.incomingCall != null) {
        SoundService.instance.stopRingtone();
      }
    } else {
      _elapsedSeconds = _mode == CallMode.groupVideo
          ? 514
          : 252; // 08:34 or 04:12
      _startTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _elapsedSeconds++);
      }
    });
  }

  void _onRtcChanged() {
    if (!mounted || _rtc == null) return;
    _screenSharing = _rtc!.isScreenSharing;
    _handRaised = _rtc!.localHandRaised;
    _noiseSuppression = _rtc!.noiseSuppression;
    _backgroundBlur = _rtc!.videoEffect != 'none';

    final String? transferMsg = _rtc!.transferStatusMessage;
    if (transferMsg != null) {
      _rtc!.clearTransferStatus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(transferMsg), duration: const Duration(seconds: 3)),
        );
      });
    }

    if (_rtc!.state == WebRtcCallState.ringing && widget.incomingCall == null) {
      SoundService.instance.startOutgoingRingtone();
    } else if (_rtc!.state == WebRtcCallState.connected && _timer == null) {
      SoundService.instance.stopRingtone();
      _startTimer();
    } else if (_rtc!.state == WebRtcCallState.error) {
      SoundService.instance.stopRingtone();
    } else if (_rtc!.state == WebRtcCallState.ended && !_closing) {
      SoundService.instance.stopRingtone();
      _closing = true;
      final String msg = _rtc!.statusMessage ?? 'Call ended';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
        );
        Navigator.of(context).pop();
      });
    }
    setState(() {});
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    _rtc?.setMuted(_muted);
  }

  void _toggleCamera() {
    setState(() => _cameraOn = !_cameraOn);
    _rtc?.setCameraEnabled(_cameraOn);
  }

  void _endCall() {
    if (_closing) return;
    _closing = true;
    SoundService.instance.stopRingtone();
    _rtc?.hangUp();
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    widget.store?.setInActiveCall(false);
    SoundService.instance.stopRingtone();
    _timer?.cancel();
    _rtc?.removeListener(_onRtcChanged);
    _rtc?.dispose();
    super.dispose();
  }

  String get _formattedDuration {
    if (_rtc != null && _rtc!.state != WebRtcCallState.connected) {
      return _rtc!.statusMessage ??
          (_rtc!.state == WebRtcCallState.ringing
              ? 'Ringing...'
              : (_rtc!.state == WebRtcCallState.calling
                    ? 'Calling...'
                    : 'Connecting...'));
    }
    final int mins = _elapsedSeconds ~/ 60;
    final int secs = _elapsedSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    switch (_mode) {
      case CallMode.voice:
        return _buildVoiceCall(context);
      case CallMode.video:
        return _buildVideoCall(context);
      case CallMode.groupVideo:
        return _buildGroupVideoCall(context);
    }
  }

  Widget _buildVoiceCall(BuildContext context) {
    final CalyxColors c = context.calyx;
    final bool dark = context.isDark;

    return Scaffold(
      backgroundColor: c.canvas,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const <Color>[Color(0xFF0E251F), Color(0xFF081411)]
                : const <Color>[Color(0xFFEDF9F3), Color(0xFFF6FCF9)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: c.textPrimary,
                            size: 30,
                          ),
                          tooltip: 'Minimize call',
                        ),
                        Column(
                          children: <Widget>[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.lock_rounded,
                                  size: 13,
                                  color: c.textSecondary,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'End-to-End Encrypted',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _formattedDuration,
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 12.5,
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: () =>
                              setState(() => _mode = CallMode.groupVideo),
                          icon: Icon(
                            Icons.person_add_alt_1_rounded,
                            color: c.textPrimary,
                          ),
                          tooltip: 'Add participants (Group Call)',
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  // Glowing portrait ring matching reference
                  CalyxAvatar(
                    contact: widget.contact,
                    radius: 64,
                    showRing: true,
                    useHd: true,
                  ),
                  const SizedBox(height: 22),
                  Text(
                    widget.contact.name,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _muted
                        ? 'Muted · HD Audio'
                        : 'Active Voice Call · HD Audio',
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 36),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: LiveCallWaveform(isActive: !_muted, height: 84),
                  ),
                  const Spacer(),
                  // Floating call controls dock matching light & dark screens
                  Container(
                    margin: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: c.cardBorder),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: dark ? 0.35 : 0.08,
                          ),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: <Widget>[
                            _CallActionCircle(
                              icon: _muted
                                  ? Icons.mic_off_rounded
                                  : Icons.mic_rounded,
                              active: _muted,
                              onTap: _toggleMute,
                              tooltip: _muted ? 'Unmute' : 'Mute',
                            ),
                            _CallActionCircle(
                              icon: Icons.videocam_rounded,
                              active: false,
                              onTap: () =>
                                  setState(() => _mode = CallMode.video),
                              tooltip: 'Switch to Video',
                            ),
                            _CallActionCircle(
                              icon: _speakerOn
                                  ? Icons.volume_up_rounded
                                  : Icons.hearing_rounded,
                              active: _speakerOn,
                              onTap: () {
                                setState(() => _speakerOn = !_speakerOn);
                                _rtc?.setSpeakerphoneOn(_speakerOn);
                              },
                              tooltip: _speakerOn
                                  ? 'Switch to Earpiece'
                                  : 'Switch to Speaker',
                            ),
                            _CallActionCircle(
                              icon: Icons.call_end_rounded,
                              isDestructive: true,
                              onTap: _endCall,
                              tooltip: 'End Call',
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: () => setState(() => _mode = CallMode.video),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: c.surfaceElevated,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  'Switch to Video Call',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.videocam_rounded,
                                  size: 15,
                                  color: c.accent,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _applyVideoEffect(Widget child, String effect) {
    switch (effect) {
      case 'blur':
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            child,
            Positioned.fill(
              child: ClipPath(
                clipper: const _PortraitCutoutClipper(
                  widthFactor: 0.46,
                  heightFactor: 0.58,
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                  child: const ColoredBox(color: Colors.transparent),
                ),
              ),
            ),
            Positioned.fill(
              child: ClipPath(
                clipper: const _PortraitCutoutClipper(
                  widthFactor: 0.62,
                  heightFactor: 0.72,
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: const ColoredBox(color: Colors.transparent),
                ),
              ),
            ),
          ],
        );
      case 'warm':
        return ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            1.12, 0.04, 0, 0, 8,
            0.02, 1.04, 0, 0, 2,
            0, 0, 0.88, 0, 0,
            0, 0, 0, 1, 0,
          ]),
          child: child,
        );
      case 'mono':
        return ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0, 0, 0, 1, 0,
          ]),
          child: child,
        );
      default:
        return child;
    }
  }

  Widget _buildVideoCall(BuildContext context) {
    final CalyxColors c = context.calyx;
    final String bgAsset =
        widget.contact.hdAvatarAsset ?? widget.contact.avatarAsset;
    final bool remoteSharing = _rtc?.remoteScreenSharing == true;
    final String remoteEffect = _rtc?.remoteVideoEffect ?? 'none';

    return Scaffold(
      backgroundColor: const Color(0xFF071310),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // Main HD video feed
          if (_rtc != null && _rtc!.hasRemoteVideo)
            _applyVideoEffect(
              RTCVideoView(
                _rtc!.remoteRenderer,
                objectFit: remoteSharing
                    ? RTCVideoViewObjectFit.RTCVideoViewObjectFitContain
                    : RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                filterQuality: FilterQuality.high,
              ),
              remoteEffect,
            )
          else
            Image.asset(
              bgAsset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.25),
            ),
          // Top and bottom gradient readability scrims
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color(0xAA071310),
                  Colors.transparent,
                  Colors.transparent,
                  Color(0xCC071310),
                ],
                stops: <double>[0.0, 0.22, 0.7, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      IconButton(
                        onPressed: _endCall,
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (_rtc != null) ...<Widget>[
                            InkWell(
                              onTap: () => _rtc!.toggleHdVideo(),
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _rtc!.isHdVideo
                                      ? c.accent.withValues(alpha: 0.9)
                                      : Colors.black54,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Text(
                                  _rtc!.isHdVideo ? 'HD' : 'SD',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xCC113628),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: c.accentGlow.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: c.accentGlow,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'HD VIDEO CALL · $_formattedDuration',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: () =>
                            setState(() => _mode = CallMode.groupVideo),
                        icon: const Icon(
                          Icons.grid_view_rounded,
                          color: Colors.white,
                        ),
                        tooltip: 'Switch to 4-person Group View',
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                // Picture-in-picture "You" preview matching reference
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.only(right: 20, bottom: 16),
                    width: 112,
                    height: 152,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.7),
                        width: 2,
                      ),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(color: Colors.black54, blurRadius: 16),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: _cameraOn
                          ? Stack(
                              fit: StackFit.expand,
                              children: <Widget>[
                                if (_rtc != null && _rtc!.hasLocalVideo)
                                  _applyVideoEffect(
                                    RTCVideoView(
                                      _rtc!.localRenderer,
                                      mirror:
                                          !_screenSharing &&
                                          _rtc!.usingFrontCamera,
                                      objectFit: _screenSharing
                                          ? RTCVideoViewObjectFit
                                                .RTCVideoViewObjectFitContain
                                          : RTCVideoViewObjectFit
                                                .RTCVideoViewObjectFitCover,
                                      filterQuality: FilterQuality.high,
                                    ),
                                    _screenSharing
                                        ? 'none'
                                        : (_rtc?.videoEffect ?? 'none'),
                                  )
                                else if ((widget.store?.currentUserAvatarUrl ??
                                        '')
                                    .startsWith('http'))
                                  Image.network(
                                    widget.store!.currentUserAvatarUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Image.asset(
                                      'assets/avatars/you.jpg',
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                else
                                  Image.asset(
                                    widget.store?.currentUserAvatarUrl ??
                                        'assets/avatars/you.jpg',
                                    fit: BoxFit.cover,
                                  ),
                                Positioned(
                                  left: 8,
                                  bottom: 6,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      _screenSharing ? 'Screen' : 'You',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Container(
                              color: const Color(0xFF142A24),
                              child: const Center(
                                child: Icon(
                                  Icons.videocam_off_rounded,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
                if (_floatingReaction != null ||
                    _rtc?.remoteReaction != null ||
                    _handRaised ||
                    (_rtc?.remoteHandRaised == true) ||
                    _screenSharing ||
                    (_rtc?.remoteScreenSharing == true) ||
                    _backgroundBlur)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10, left: 16, right: 16),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: <Widget>[
                        if (_floatingReaction != null)
                          Chip(
                            label: Text(
                              _floatingReaction!,
                              style: const TextStyle(fontSize: 20),
                            ),
                            backgroundColor: Colors.black54,
                          ),
                        if (_rtc?.remoteReaction != null)
                          Chip(
                            label: Text(
                              '${widget.contact.name}: ${_rtc!.remoteReaction!}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                            ),
                            backgroundColor: Colors.black54,
                          ),
                        if (_handRaised)
                          const Chip(
                            label: Text(
                              '✋ Hand Raised',
                              style: TextStyle(color: Colors.white),
                            ),
                            backgroundColor: Color(0xCC0E7C5B),
                          ),
                        if (_rtc?.remoteHandRaised == true)
                          Chip(
                            label: Text(
                              '✋ ${widget.contact.name} raised hand',
                              style: const TextStyle(color: Colors.white),
                            ),
                            backgroundColor: const Color(0xCC0E7C5B),
                          ),
                        if (_screenSharing)
                          const Chip(
                            label: Text(
                              '🖥️ Sharing Screen',
                              style: TextStyle(color: Colors.white),
                            ),
                            backgroundColor: Colors.black54,
                          ),
                        if (_rtc?.remoteScreenSharing == true)
                          Chip(
                            label: Text(
                              '🖥️ ${widget.contact.name} is sharing',
                              style: const TextStyle(color: Colors.white),
                            ),
                            backgroundColor: Colors.black54,
                          ),
                        if (_backgroundBlur)
                          Chip(
                            label: Text(
                              _rtc?.videoEffect == 'warm'
                                  ? '🌅 Warm Effect'
                                  : (_rtc?.videoEffect == 'mono'
                                        ? '🖤 Mono Effect'
                                        : '✨ Blur On'),
                              style: const TextStyle(color: Colors.white),
                            ),
                            backgroundColor: Colors.black54,
                          ),
                      ],
                    ),
                  ),
                // Bottom frosted call bar
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  constraints: const BoxConstraints(maxWidth: 460),
                  decoration: BoxDecoration(
                    color: const Color(0xCC0D221C),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: <Widget>[
                      _CallActionCircle(
                        icon: _muted
                            ? Icons.mic_off_rounded
                            : Icons.mic_rounded,
                        active: _muted,
                        darkOverlay: true,
                        onTap: _toggleMute,
                        tooltip: 'Mute',
                      ),
                      _CallActionCircle(
                        icon: _cameraOn
                            ? Icons.videocam_rounded
                            : Icons.videocam_off_rounded,
                        active: _cameraOn,
                        darkOverlay: true,
                        onTap: _toggleCamera,
                        tooltip: 'Camera',
                      ),
                      _CallActionCircle(
                        icon: Icons.cameraswitch_rounded,
                        active: false,
                        darkOverlay: true,
                        onTap: () => _rtc?.switchCamera(),
                        tooltip: 'Reverse Camera',
                      ),
                      _CallActionCircle(
                        icon: Icons.graphic_eq_rounded,
                        active: false,
                        darkOverlay: true,
                        onTap: () => setState(() => _mode = CallMode.voice),
                        tooltip: 'Switch to Audio Only',
                      ),
                      _CallActionCircle(
                        icon: Icons.more_vert_rounded,
                        active: false,
                        darkOverlay: true,
                        onTap: () => _showMoreInCallOptions(context),
                        tooltip: 'More Options',
                      ),
                      _CallActionCircle(
                        icon: Icons.call_end_rounded,
                        isDestructive: true,
                        onTap: _endCall,
                        tooltip: 'End Call',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showMoreInCallOptions(BuildContext context) async {
    final CalyxColors c = context.calyx;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext bCtx, StateSetter setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: const <String>['👍', '❤️', '😂', '👏', '🔥']
                      .map(
                        (String emoji) => InkWell(
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _rtc?.sendReaction(emoji);
                            setState(() => _floatingReaction = emoji);
                            Future<void>.delayed(
                              const Duration(seconds: 3),
                              () {
                                if (mounted && _floatingReaction == emoji) {
                                  setState(() => _floatingReaction = null);
                                }
                              },
                            );
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 24),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const Divider(),
                SwitchListTile(
                  secondary: Icon(Icons.screen_share_rounded, color: c.accent),
                  title: Text(
                    'Share Screen',
                    style: TextStyle(color: c.textPrimary),
                  ),
                  value: _screenSharing,
                  onChanged: (bool v) async {
                    if (_rtc != null) {
                      final bool ok = await _rtc!.setScreenSharing(v);
                      if (!ok && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Screen sharing was cancelled or unavailable'),
                          ),
                        );
                      }
                      if (bCtx.mounted) setSheetState(() {});
                    } else {
                      setSheetState(() {});
                      setState(() => _screenSharing = v);
                    }
                  },
                ),
                SwitchListTile(
                  secondary: Icon(Icons.blur_on_rounded, color: c.accent),
                  title: Text(
                    'Effects & Background Blur',
                    style: TextStyle(color: c.textPrimary),
                  ),
                  value: _backgroundBlur,
                  onChanged: (bool v) {
                    final String nextEffect = v ? 'blur' : 'none';
                    _rtc?.setVideoEffect(nextEffect);
                    setSheetState(() {});
                    setState(() => _backgroundBlur = v);
                  },
                ),
                if (_backgroundBlur)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Wrap(
                      spacing: 8,
                      children: <MapEntry<String, String>>[
                        const MapEntry<String, String>('blur', '✨ Blur'),
                        const MapEntry<String, String>('warm', '🌅 Warm'),
                        const MapEntry<String, String>('mono', '🖤 Mono'),
                      ].map((MapEntry<String, String> e) {
                        final String current = _rtc?.videoEffect ?? 'blur';
                        final bool selected = current == e.key;
                        return ChoiceChip(
                          label: Text(e.value),
                          selected: selected,
                          onSelected: (_) {
                            _rtc?.setVideoEffect(e.key);
                            setSheetState(() {});
                            setState(() {});
                          },
                        );
                      }).toList(),
                    ),
                  ),
                SwitchListTile(
                  secondary: Icon(Icons.front_hand_rounded, color: c.accent),
                  title: Text(
                    'Raise Hand',
                    style: TextStyle(color: c.textPrimary),
                  ),
                  value: _handRaised,
                  onChanged: (bool v) {
                    _rtc?.setHandRaised(v);
                    setSheetState(() {});
                    setState(() => _handRaised = v);
                  },
                ),
                SwitchListTile(
                  secondary: Icon(Icons.noise_aware_rounded, color: c.accent),
                  title: Text(
                    'Noise Suppression',
                    style: TextStyle(color: c.textPrimary),
                  ),
                  value: _noiseSuppression,
                  onChanged: (bool v) async {
                    if (_rtc != null) {
                      await _rtc!.setNoiseSuppression(v);
                      if (bCtx.mounted) setSheetState(() {});
                    } else {
                      setSheetState(() {});
                      setState(() => _noiseSuppression = v);
                    }
                  },
                ),
                ListTile(
                  leading: Icon(Icons.devices_rounded, color: c.accent),
                  title: Text(
                    'Call Transfer',
                    style: TextStyle(color: c.textPrimary),
                  ),
                  subtitle: Text(
                    'Move active call to another signed-in device',
                    style: TextStyle(color: c.textSecondary, fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    if (_rtc != null) {
                      _rtc!.requestCallTransfer(
                        peerName: widget.contact.name,
                        peerHandle: widget.contact.handle,
                        peerAvatar: widget.contact.avatarAsset,
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Call transfer is available during live calls',
                          ),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGroupVideoCall(BuildContext context) {
    final CalyxColors c = context.calyx;
    final List<({String name, String asset})> tiles =
        <({String name, String asset})>[
          (name: 'Elena', asset: 'assets/avatars/elena.jpg'),
          (name: 'Marcus', asset: 'assets/avatars/marcus.jpg'),
          (name: 'Sasha', asset: 'assets/avatars/sasha.jpg'),
          (name: 'David', asset: 'assets/avatars/david.jpg'),
        ];

    return Scaffold(
      backgroundColor: const Color(0xFF0A1B16),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: <Widget>[
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.chevron_left_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: <Widget>[
                        Text(
                          'CalyxChat Group Call · $_formattedDuration',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              Icons.lock_rounded,
                              size: 12,
                              color: c.accentGlow,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'End-to-End Encrypted',
                              style: TextStyle(
                                color: c.accentGlow,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _mode = CallMode.voice),
                    icon: const Icon(
                      Icons.call_rounded,
                      color: Color(0xFF6EE7B7),
                    ),
                    tooltip: 'Switch to Voice Mode',
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: tiles.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.78,
                  ),
                  itemBuilder: (BuildContext context, int i) {
                    final tile = tiles[i];
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          Image.asset(tile.asset, fit: BoxFit.cover),
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  Colors.transparent,
                                  Color(0x9906130F),
                                ],
                                stops: <double>[0.65, 1.0],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 10,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xB3091B15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    Icons.signal_cellular_alt_rounded,
                                    size: 13,
                                    color: c.accentGlow,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    tile.name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              constraints: const BoxConstraints(maxWidth: 440),
              decoration: BoxDecoration(
                color: const Color(0xFF122721),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: <Widget>[
                  _CallActionCircle(
                    icon: _muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                    active: _muted,
                    darkOverlay: true,
                    onTap: () => setState(() => _muted = !_muted),
                    tooltip: 'Mute',
                  ),
                  _CallActionCircle(
                    icon: _cameraOn
                        ? Icons.videocam_rounded
                        : Icons.videocam_off_rounded,
                    active: _cameraOn,
                    darkOverlay: true,
                    onTap: () => setState(() => _cameraOn = !_cameraOn),
                    tooltip: 'Camera',
                  ),
                  _CallActionCircle(
                    icon: Icons.volume_up_rounded,
                    active: _speakerOn,
                    darkOverlay: true,
                    onTap: () => setState(() => _speakerOn = !_speakerOn),
                    tooltip: 'Speaker',
                  ),
                  _CallActionCircle(
                    icon: Icons.call_end_rounded,
                    isDestructive: true,
                    onTap: () => Navigator.of(context).pop(),
                    tooltip: 'Leave Group Call',
                  ),
                  _CallActionCircle(
                    icon: Icons.add_rounded,
                    active: false,
                    darkOverlay: true,
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Encrypted invite link copied for group call',
                          ),
                        ),
                      );
                    },
                    tooltip: 'Invite Participant',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CallActionCircle extends StatelessWidget {
  const _CallActionCircle({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.active = false,
    this.isDestructive = false,
    this.darkOverlay = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final bool active;
  final bool isDestructive;
  final bool darkOverlay;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    Color bg;
    Color fg;

    if (isDestructive) {
      bg = const Color(0xFFE53935);
      fg = Colors.white;
    } else if (active) {
      bg = darkOverlay ? Colors.white : c.accent;
      fg = darkOverlay ? const Color(0xFF0A1D17) : Colors.white;
    } else {
      bg = darkOverlay ? const Color(0xFF233B34) : c.surfaceElevated;
      fg = darkOverlay ? Colors.white : c.textPrimary;
    }

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Icon(icon, color: fg, size: 24),
        ),
      ),
    );
  }
}

class _PortraitCutoutClipper extends CustomClipper<Path> {
  const _PortraitCutoutClipper({
    required this.widthFactor,
    required this.heightFactor,
  });

  final double widthFactor;
  final double heightFactor;

  @override
  Path getClip(Size size) {
    final Path outer = Path()..addRect(Offset.zero & size);
    final Rect oval = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.48),
      width: size.width * widthFactor,
      height: size.height * heightFactor,
    );
    final Path cutout = Path()..addOval(oval);
    return Path.combine(PathOperation.difference, outer, cutout);
  }

  @override
  bool shouldReclip(_PortraitCutoutClipper oldClipper) =>
      oldClipper.widthFactor != widthFactor ||
      oldClipper.heightFactor != heightFactor;
}

