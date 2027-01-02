import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../models/calyx_models.dart';
import '../theme/calyx_theme.dart';

class CalyxBrandLogo extends StatelessWidget {
  const CalyxBrandLogo({
    super.key,
    this.iconSize = 30,
    this.fontSize = 20,
    this.showWordmark = true,
  });

  final double iconSize;
  final double fontSize;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final bool dark = context.isDark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(iconSize * 0.28),
          child: Image.asset(
            dark
                ? 'assets/branding/app_icon_dark.png'
                : 'assets/branding/app_icon_light.png',
            width: iconSize,
            height: iconSize,
            fit: BoxFit.cover,
          ),
        ),
        if (showWordmark) ...<Widget>[
          const SizedBox(width: 9),
          RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
              children: <TextSpan>[
                TextSpan(
                  text: 'Calyx',
                  style: TextStyle(
                    color: dark ? Colors.white : const Color(0xFF0B462D),
                  ),
                ),
                TextSpan(
                  text: 'Chat',
                  style: TextStyle(
                    color: dark ? c.accentGlow : c.textPrimary,
                    fontWeight: dark ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class CalyxCircleImage extends StatelessWidget {
  const CalyxCircleImage({super.key, required this.path, required this.size});

  final String path;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (path.startsWith('data:image/')) {
      final int comma = path.indexOf(',');
      if (comma != -1) {
        try {
          final Uint8List bytes = base64Decode(path.substring(comma + 1));
          return ClipOval(
            child: Image.memory(
              bytes,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Image.asset(
                'assets/avatars/you.jpg',
                width: size,
                height: size,
                fit: BoxFit.cover,
              ),
            ),
          );
        } catch (_) {}
      }
    }
    final bool isNetwork =
        path.startsWith('http://') || path.startsWith('https://');
    return ClipOval(
      child: isNetwork
          ? Image.network(
              path,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Image.asset(
                'assets/avatars/you.jpg',
                width: size,
                height: size,
                fit: BoxFit.cover,
              ),
            )
          : Image.asset(path, width: size, height: size, fit: BoxFit.cover),
    );
  }
}

class CalyxAvatar extends StatelessWidget {
  const CalyxAvatar({
    super.key,
    required this.contact,
    this.radius = 24,
    this.showRing = false,
    this.showOnlineDot = false,
    this.useHd = false,
  });

  final Contact contact;
  final double radius;
  final bool showRing;
  final bool showOnlineDot;
  final bool useHd;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final double diameter = radius * 2;

    Widget avatarContent;
    if (contact.isSupportShield) {
      avatarContent = Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: c.accentSoft,
          border: Border.all(color: c.accent.withValues(alpha: 0.35)),
        ),
        child: Icon(
          Icons.verified_user_outlined,
          color: c.accent,
          size: radius * 1.05,
        ),
      );
    } else if (contact.isGroup && contact.groupMemberAvatars.length >= 4) {
      final double mini = radius * 0.92;
      avatarContent = SizedBox(
        width: diameter,
        height: diameter,
        child: Wrap(
          spacing: 2,
          runSpacing: 2,
          alignment: WrapAlignment.center,
          runAlignment: WrapAlignment.center,
          children: contact.groupMemberAvatars.take(4).map((String path) {
            return ClipOval(
              child: Image.asset(
                path,
                width: mini,
                height: mini,
                fit: BoxFit.cover,
              ),
            );
          }).toList(),
        ),
      );
    } else {
      final String path = useHd && contact.hdAvatarAsset != null
          ? contact.hdAvatarAsset!
          : contact.avatarAsset;
      avatarContent = CalyxCircleImage(path: path, size: diameter);
    }

    Widget framed = avatarContent;
    if (showRing) {
      framed = Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: <Color>[c.accentGlow, c.accent],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: c.accent.withValues(alpha: context.isDark ? 0.38 : 0.22),
              blurRadius: 10,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(shape: BoxShape.circle, color: c.canvas),
          child: avatarContent,
        ),
      );
    }

    if (!showOnlineDot || contact.isGroup || contact.isSupportShield) {
      return framed;
    }

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        framed,
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: radius * 0.52,
            height: radius * 0.52,
            decoration: BoxDecoration(
              color: contact.isOnline ? c.accent : c.textMuted,
              shape: BoxShape.circle,
              border: Border.all(color: c.canvas, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

class EncryptedBanner extends StatelessWidget {
  const EncryptedBanner({super.key, this.text = 'End-to-End Encrypted'});

  final String text;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: c.bannerBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.lock_rounded, size: 13, color: c.bannerText),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: c.bannerText,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

class EncryptedShieldCard extends StatelessWidget {
  const EncryptedShieldCard({super.key});

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final bool dark = context.isDark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: dark
              ? const <Color>[Color(0xFF12362B), Color(0xFF0E251E)]
              : const <Color>[Color(0xFFE7F8EF), Color(0xFFF3FBF6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: c.accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: <Color>[
                  c.accent.withValues(alpha: 0.28),
                  c.accentGlow.withValues(alpha: 0.12),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                color: const Color(0xFFE5C158).withValues(alpha: 0.7),
                width: 1.5,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: c.accent.withValues(alpha: 0.28),
                  blurRadius: 14,
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Icon(Icons.shield_rounded, color: c.accent, size: 30),
                const Positioned(
                  bottom: 12,
                  right: 11,
                  child: Icon(
                    Icons.lock_rounded,
                    color: Color(0xFFFFD56B),
                    size: 14,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(Icons.lock_rounded, size: 14, color: c.accent),
              const SizedBox(width: 5),
              Text(
                'End-to-End Encrypted',
                style: TextStyle(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Your calls and messages are secured with advanced encryption.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 11.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class ThemeTogglePill extends StatelessWidget {
  const ThemeTogglePill({
    super.key,
    required this.isDark,
    required this.onToggle,
    this.compact = false,
  });

  final bool isDark;
  final VoidCallback onToggle;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(24),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 5 : 6,
        ),
        decoration: BoxDecoration(
          color: c.surfaceElevated,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: c.cardBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.light_mode_rounded,
              size: 16,
              color: !isDark ? c.accent : c.textMuted,
            ),
            const SizedBox(width: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 30,
              height: 16,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: c.accent.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(12),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 220),
                alignment: isDark
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: c.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.dark_mode_rounded,
              size: 16,
              color: isDark ? c.accentGlow : c.textMuted,
            ),
            if (!compact) ...<Widget>[
              const SizedBox(width: 6),
              Text(
                isDark ? 'Dark' : 'Light',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class VoiceNoteBubble extends StatefulWidget {
  const VoiceNoteBubble({super.key, required this.message});

  final ChatMessage message;

  @override
  State<VoiceNoteBubble> createState() => _VoiceNoteBubbleState();
}

class _VoiceNoteBubbleState extends State<VoiceNoteBubble> {
  bool _isPlaying = false;
  double _progress = 0.0;
  Timer? _timer;
  AudioPlayer? _player;
  Duration _duration = Duration.zero;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<void>? _doneSub;

  @override
  void initState() {
    super.initState();
    if (widget.message.fileUrl == null) {
      _progress = 0.28;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _doneSub?.cancel();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    final String? url = widget.message.fileUrl;
    if (url != null) {
      if (_player == null) {
        final AudioPlayer p = AudioPlayer();
        _player = p;
        _durSub = p.onDurationChanged.listen((Duration d) {
          if (mounted) _duration = d;
        });
        _posSub = p.onPositionChanged.listen((Duration pos) {
          if (!mounted) return;
          final int totalMs = _duration.inMilliseconds;
          if (totalMs > 0) {
            setState(() {
              _progress = (pos.inMilliseconds / totalMs).clamp(0.0, 1.0);
            });
          }
        });
        _doneSub = p.onPlayerComplete.listen((_) {
          if (!mounted) return;
          setState(() {
            _isPlaying = false;
            _progress = 0.0;
          });
        });
      }

      if (_isPlaying) {
        await _player!.pause();
        if (mounted) setState(() => _isPlaying = false);
      } else {
        setState(() => _isPlaying = true);
        await _player!.play(UrlSource(url));
      }
      return;
    }

    setState(() {
      _isPlaying = !_isPlaying;
    });
    _timer?.cancel();
    if (_isPlaying) {
      _timer = Timer.periodic(const Duration(milliseconds: 120), (_) {
        if (!mounted) return;
        setState(() {
          _progress += 0.03;
          if (_progress >= 1.0) {
            _progress = 0.0;
            _isPlaying = false;
            _timer?.cancel();
          }
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final bool isMe = widget.message.isMe;
    final List<double> bars = widget.message.waveform.isNotEmpty
        ? widget.message.waveform
        : const <double>[
            0.3,
            0.7,
            0.5,
            0.9,
            0.6,
            0.8,
            0.4,
            0.95,
            0.7,
            0.5,
            0.8,
            0.4,
            0.6,
            0.3,
          ];

    final Color bg = isMe
        ? c.outgoingBubble
        : (context.isDark ? const Color(0xFF142D26) : const Color(0xFFE7F6EE));
    final Color fg = isMe ? c.outgoingText : c.textPrimary;
    final Color sub = isMe
        ? c.outgoingText.withValues(alpha: 0.78)
        : c.textSecondary;

    return Container(
      constraints: const BoxConstraints(maxWidth: 360),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isMe
              ? c.accentGlow.withValues(alpha: 0.3)
              : c.accent.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              InkWell(
                onTap: _togglePlay,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isMe
                        ? Colors.white.withValues(alpha: 0.2)
                        : c.accent,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 28,
                  child: CustomPaint(
                    painter: _SleekWaveformPainter(
                      bars: bars,
                      progress: _progress,
                      activeColor: isMe ? Colors.white : c.accent,
                      inactiveColor: isMe
                          ? Colors.white.withValues(alpha: 0.34)
                          : c.accent.withValues(alpha: 0.28),
                    ),
                    size: Size.infinite,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                widget.message.voiceDuration ?? '0:38',
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (widget.message.voiceTranscript != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isMe
                    ? Colors.black.withValues(alpha: 0.16)
                    : c.surface.withValues(alpha: context.isDark ? 0.55 : 0.85),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.accent.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.mic_rounded,
                        size: 13,
                        color: isMe ? c.accentGlow : c.accent,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Transcript',
                        style: TextStyle(
                          color: isMe ? c.accentGlow : c.accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.accent.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          widget.message.voiceAccuracy ?? 'Transcribed',
                          style: TextStyle(
                            color: isMe ? Colors.white : c.accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '"${widget.message.voiceTranscript!}"',
                    style: TextStyle(color: sub, fontSize: 12.5, height: 1.35),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              Text(
                widget.message.timestamp,
                style: TextStyle(color: sub, fontSize: 10.5),
              ),
              if (isMe) ...<Widget>[
                const SizedBox(width: 4),
                Icon(
                  Icons.done_all_rounded,
                  size: 14,
                  color: widget.message.isRead ? const Color(0xFF86EFAC) : sub,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class LiveCallWaveform extends StatefulWidget {
  const LiveCallWaveform({super.key, this.isActive = true, this.height = 72});

  final bool isActive;
  final double height;

  @override
  State<LiveCallWaveform> createState() => _LiveCallWaveformState();
}

class _LiveCallWaveformState extends State<LiveCallWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, _) {
          return CustomPaint(
            painter: _WaveformPainter(
              phase: _controller.value * math.pi * 2,
              color: c.accent,
              glowColor: c.accentGlow,
              active: widget.isActive,
            ),
          );
        },
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.phase,
    required this.color,
    required this.glowColor,
    required this.active,
  });

  final double phase;
  final Color color;
  final Color glowColor;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final double midY = size.height / 2;
    const int barCount = 33;
    final double spacing = size.width / (barCount + 2);

    // Subtle horizontal emerald glow line
    final Paint linePaint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = 1.6;
    canvas.drawLine(Offset(0, midY), Offset(size.width, midY), linePaint);

    // Smooth wave envelope behind bars
    final Path wavePath = Path();
    for (int x = 0; x <= size.width.toInt(); x += 4) {
      final double norm = x / size.width;
      final double envelope = math.sin(norm * math.pi);
      final double amp = active ? size.height * 0.38 : size.height * 0.06;
      final double y =
          midY +
          math.sin(norm * 14 + phase) *
              math.cos(norm * 5 - phase * 0.7) *
              amp *
              envelope;
      if (x == 0) {
        wavePath.moveTo(x.toDouble(), y);
      } else {
        wavePath.lineTo(x.toDouble(), y);
      }
    }
    canvas.drawPath(
      wavePath,
      Paint()
        ..color = glowColor.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Vertical rounded waveform bars centered vertically
    final Paint barPaint = Paint()
      ..color = color
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < barCount; i++) {
      final double norm = i / (barCount - 1);
      final double envelope = math
          .pow(math.sin(norm * math.pi), 1.4)
          .toDouble();
      final double wave = active
          ? (0.3 + 0.7 * (0.5 + 0.5 * math.sin(i * 0.75 + phase * 1.3)))
          : 0.14;
      final double halfH = math.max(3.0, size.height * 0.44 * envelope * wave);
      final double x = spacing * (i + 1.5);
      canvas.drawLine(
        Offset(x, midY - halfH),
        Offset(x, midY + halfH),
        barPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.active != active;
}

class _SleekWaveformPainter extends CustomPainter {
  const _SleekWaveformPainter({
    required this.bars,
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
  });

  final List<double> bars;
  final double progress;
  final Color activeColor;
  final Color inactiveColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || bars.isEmpty) return;
    const int count = 36;
    final double step = size.width / count;
    final double strokeWidth = math.min(2.4, step * 0.48);
    final double midY = size.height / 2;
    final Paint paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;

    for (int i = 0; i < count; i++) {
      final double norm = i / (count - 1);
      final double srcPos = norm * (bars.length - 1);
      final int lo = srcPos.floor();
      final int hi = math.min(lo + 1, bars.length - 1);
      final double frac = srcPos - lo;
      final double amp = (bars[lo] * (1.0 - frac) + bars[hi] * frac).clamp(
        0.18,
        1.0,
      );
      final double halfH = math.max(2.2, (size.height * 0.44) * amp);
      final double x = step * (i + 0.5);
      paint.color = norm <= progress ? activeColor : inactiveColor;
      canvas.drawLine(Offset(x, midY - halfH), Offset(x, midY + halfH), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SleekWaveformPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.inactiveColor != inactiveColor ||
      oldDelegate.bars != bars;
}
