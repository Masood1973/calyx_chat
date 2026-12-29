import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../data/calyx_store.dart';
import '../theme/calyx_theme.dart';
import '../widgets/calyx_widgets.dart';

class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key, required this.store});

  final CalyxStore store;

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  final LocalAuthentication _localAuth = LocalAuthentication();
  final FocusNode _focusNode = FocusNode();
  String _pin = '';
  String? _error;
  bool _biometricAvailable = false;
  bool _authenticating = false;

  @override
  void initState() {
    super.initState();
    _initBiometrics();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _initBiometrics() async {
    if (kIsWeb) return;
    try {
      final bool supported = await _localAuth.isDeviceSupported();
      final bool canCheck = await _localAuth.canCheckBiometrics;
      if (!mounted) return;
      final bool available = supported || canCheck;
      setState(() => _biometricAvailable = available);
      if (available) {
        await _tryBiometricUnlock();
      }
    } catch (_) {}
  }

  Future<void> _tryBiometricUnlock() async {
    if (_authenticating || kIsWeb) return;
    setState(() {
      _authenticating = true;
      _error = null;
    });
    try {
      final bool ok = await _localAuth.authenticate(
        localizedReason: 'Unlock CalyxChat',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      if (!mounted) return;
      if (ok) {
        widget.store.unlockWithBiometrics();
      }
    } catch (_) {
      // Ignore and let user enter PIN
    } finally {
      if (mounted) {
        setState(() => _authenticating = false);
      }
    }
  }

  void _onDigit(String d) {
    if (_pin.length >= 4) return;
    HapticFeedback.selectionClick();
    final String next = '$_pin$d';
    setState(() {
      _pin = next;
      _error = null;
    });
    if (next.length == 4) {
      final bool ok = widget.store.verifyAppPin(next);
      if (!ok) {
        HapticFeedback.vibrate();
        setState(() {
          _pin = '';
          _error = 'Incorrect PIN. Try again.';
        });
      }
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (KeyEvent event) {
        if (event is! KeyDownEvent) return;
        final String? ch = event.character;
        if (ch != null && RegExp(r'^[0-9]$').hasMatch(ch)) {
          _onDigit(ch);
        } else if (event.logicalKey == LogicalKeyboardKey.backspace) {
          _onBackspace();
        }
      },
      child: Scaffold(
        backgroundColor: c.canvas,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: c.accent.withValues(alpha: 0.34),
                            blurRadius: 28,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/branding/lock_emblem.jpg',
                          width: 108,
                          height: 108,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const CalyxBrandLogo(
                            iconSize: 48,
                            showWordmark: false,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'CalyxChat Locked',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _error ?? 'Enter PIN or use Biometrics',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _error != null ? c.danger : c.textSecondary,
                        fontSize: 13,
                        fontWeight: _error != null
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 22),
                    // 4 PIN dots
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List<Widget>.generate(4, (int i) {
                        final bool filled = i < _pin.length;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          width: 15,
                          height: 15,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: filled ? c.accent : Colors.transparent,
                            border: Border.all(
                              color: filled
                                  ? c.accent
                                  : c.accent.withValues(alpha: 0.45),
                              width: 1.8,
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 28),
                    // 3x4 Circular Numeric Keypad
                    _KeypadRow(
                      children: <Widget>[
                        _PinKey(
                          digit: '1',
                          letters: '',
                          onTap: () => _onDigit('1'),
                        ),
                        _PinKey(
                          digit: '2',
                          letters: 'ABC',
                          onTap: () => _onDigit('2'),
                        ),
                        _PinKey(
                          digit: '3',
                          letters: 'DEF',
                          onTap: () => _onDigit('3'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _KeypadRow(
                      children: <Widget>[
                        _PinKey(
                          digit: '4',
                          letters: 'GHI',
                          onTap: () => _onDigit('4'),
                        ),
                        _PinKey(
                          digit: '5',
                          letters: 'JKL',
                          onTap: () => _onDigit('5'),
                        ),
                        _PinKey(
                          digit: '6',
                          letters: 'MNO',
                          onTap: () => _onDigit('6'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _KeypadRow(
                      children: <Widget>[
                        _PinKey(
                          digit: '7',
                          letters: 'PQRS',
                          onTap: () => _onDigit('7'),
                        ),
                        _PinKey(
                          digit: '8',
                          letters: 'TUV',
                          onTap: () => _onDigit('8'),
                        ),
                        _PinKey(
                          digit: '9',
                          letters: 'WXYZ',
                          onTap: () => _onDigit('9'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _KeypadRow(
                      children: <Widget>[
                        _IconPinKey(
                          icon: Icons.fingerprint_rounded,
                          color: _biometricAvailable ? c.accent : c.textMuted,
                          highlighted: _biometricAvailable,
                          onTap: _biometricAvailable
                              ? _tryBiometricUnlock
                              : null,
                        ),
                        _PinKey(
                          digit: '0',
                          letters: '',
                          onTap: () => _onDigit('0'),
                        ),
                        _IconPinKey(
                          icon: Icons.backspace_outlined,
                          color: c.textPrimary,
                          onTap: _onBackspace,
                        ),
                      ],
                    ),
                    if (_biometricAvailable) ...<Widget>[
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _tryBiometricUnlock,
                          style: OutlinedButton.styleFrom(
                            backgroundColor: c.accentSoft,
                            foregroundColor: c.textPrimary,
                            side: BorderSide(
                              color: c.accent.withValues(alpha: 0.35),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          icon: Icon(
                            Icons.fingerprint_rounded,
                            color: c.accent,
                            size: 19,
                          ),
                          label: const Text(
                            'Unlock with Face ID / Fingerprint',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 13,
                          color: c.textMuted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'End-to-End Encrypted',
                          style: TextStyle(color: c.textMuted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KeypadRow extends StatelessWidget {
  const _KeypadRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: children,
    );
  }
}

class _PinKey extends StatelessWidget {
  const _PinKey({
    required this.digit,
    required this.letters,
    required this.onTap,
  });

  final String digit;
  final String letters;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 70,
        height: 70,
        decoration: BoxDecoration(
          color: c.surface,
          shape: BoxShape.circle,
          border: Border.all(color: c.accent.withValues(alpha: 0.25)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              digit,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 23,
                fontWeight: FontWeight.w600,
                height: 1.1,
              ),
            ),
            if (letters.isNotEmpty)
              Text(
                letters,
                style: TextStyle(
                  color: c.textMuted,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.1,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _IconPinKey extends StatelessWidget {
  const _IconPinKey({
    required this.icon,
    required this.color,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 70,
        height: 70,
        decoration: BoxDecoration(
          color: c.surface,
          shape: BoxShape.circle,
          border: Border.all(
            color: highlighted ? c.accent : c.accent.withValues(alpha: 0.25),
            width: highlighted ? 1.6 : 1.0,
          ),
          boxShadow: highlighted
              ? <BoxShadow>[
                  BoxShadow(
                    color: c.accent.withValues(alpha: 0.28),
                    blurRadius: 14,
                  ),
                ]
              : null,
        ),
        child: Icon(icon, color: color, size: 24),
      ),
    );
  }
}
