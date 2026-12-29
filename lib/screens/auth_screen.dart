import 'package:flutter/material.dart';

import '../data/calyx_store.dart';
import '../theme/calyx_theme.dart';
import '../widgets/calyx_widgets.dart';

enum AuthMode { signup, login }

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.store,
    this.initialMode = AuthMode.signup,
  });

  final CalyxStore store;
  final AuthMode initialMode;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final TextEditingController _twoStepController = TextEditingController();

  late AuthMode _mode;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _useOtpLogin = false;
  bool _sendingOtp = false;
  String? _generatedOtpHint;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    widget.store.clearAuthError();
    widget.store.clearPendingTwoStep();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _otpController.dispose();
    _twoStepController.dispose();
    super.dispose();
  }

  void _switchMode(AuthMode mode) {
    setState(() {
      _mode = mode;
      _useOtpLogin = false;
      _generatedOtpHint = null;
      _otpController.clear();
      _twoStepController.clear();
    });
    widget.store.clearAuthError();
    widget.store.clearPendingTwoStep();
  }

  Future<void> _requestOtp() async {
    final String phone = _phoneController.text.trim();
    final String digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.length < 7) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid mobile number first')),
      );
      return;
    }
    setState(() => _sendingOtp = true);
    final String? code = await widget.store.requestOtp(phone);
    if (!mounted) return;
    setState(() {
      _sendingOtp = false;
      if (code != null && code.isNotEmpty) {
        _generatedOtpHint = code;
        _otpController.text = code;
        if (_mode == AuthMode.login) {
          _useOtpLogin = true;
        }
      }
    });
    if (code != null && code.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('OTP generated: $code (valid for 5 min)')),
      );
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final String twoStepPin = _twoStepController.text.trim();
    final bool ok;
    if (_mode == AuthMode.signup) {
      ok = await widget.store.signUp(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
    } else if (_useOtpLogin) {
      ok = await widget.store.loginWithOtp(
        phone: _phoneController.text.trim(),
        otp: _otpController.text.trim(),
        twoStepPin: twoStepPin.isEmpty ? null : twoStepPin,
      );
    } else {
      ok = await widget.store.login(
        phone: _phoneController.text.trim(),
        password: _passwordController.text,
        twoStepPin: twoStepPin.isEmpty ? null : twoStepPin,
      );
    }

    if (ok && mounted) {
      Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final bool dark = context.isDark;
    final bool isSignup = _mode == AuthMode.signup;

    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, _) {
        final bool loading = widget.store.isAuthLoading;
        final String? error = widget.store.authError;

        return Scaffold(
          body: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: dark
                    ? const <Color>[
                        Color(0xFF0E392C),
                        Color(0xFF0A1D17),
                        Color(0xFF081410),
                      ]
                    : const <Color>[
                        Color(0xFFFFFFFF),
                        Color(0xFFF1FAF5),
                        Color(0xFFE3F4EB),
                      ],
              ),
            ),
            child: SafeArea(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 16, 0),
                            child: Row(
                              children: <Widget>[
                                IconButton(
                                  onPressed: loading
                                      ? null
                                      : () => Navigator.of(context).pop(),
                                  icon: Icon(
                                    Icons.arrow_back_rounded,
                                    color: c.textPrimary,
                                  ),
                                ),
                                const Spacer(),
                                ThemeTogglePill(
                                  isDark: dark,
                                  onToggle: widget.store.toggleThemeMode,
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 16,
                            ),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: c.surface,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(color: c.cardBorder),
                                  boxShadow: <BoxShadow>[
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: dark ? 0.28 : 0.06,
                                      ),
                                      blurRadius: 28,
                                      offset: const Offset(0, 12),
                                    ),
                                  ],
                                ),
                                child: Form(
                                  key: _formKey,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Row(
                                        children: <Widget>[
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            child: Image.asset(
                                              dark
                                                  ? 'assets/branding/app_icon_dark.png'
                                                  : 'assets/branding/app_icon_light.png',
                                              width: 42,
                                              height: 42,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: <Widget>[
                                                Text(
                                                  isSignup
                                                      ? 'Create your account'
                                                      : 'Welcome back',
                                                  style: TextStyle(
                                                    color: c.textPrimary,
                                                    fontSize: 21,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: -0.4,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  isSignup
                                                      ? 'Private encrypted messaging with CalyxChat'
                                                      : 'Log in to your CalyxChat account',
                                                  style: TextStyle(
                                                    color: c.textSecondary,
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 20),
                                      // Mode switcher pill
                                      Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: c.surfaceElevated,
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: c.cardBorder,
                                          ),
                                        ),
                                        child: Row(
                                          children: <Widget>[
                                            Expanded(
                                              child: _ModeTab(
                                                label: 'Sign Up',
                                                selected: isSignup,
                                                onTap: loading
                                                    ? null
                                                    : () => _switchMode(
                                                        AuthMode.signup,
                                                      ),
                                              ),
                                            ),
                                            Expanded(
                                              child: _ModeTab(
                                                label: 'Log In',
                                                selected: !isSignup,
                                                onTap: loading
                                                    ? null
                                                    : () => _switchMode(
                                                        AuthMode.login,
                                                      ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      if (error != null) ...<Widget>[
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEF4444)
                                                .withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFEF4444)
                                                  .withValues(alpha: 0.45),
                                            ),
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              const Icon(
                                                Icons.error_outline_rounded,
                                                color: Color(0xFFEF4444),
                                                size: 18,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  error,
                                                  style: TextStyle(
                                                    color: dark
                                                        ? const Color(
                                                            0xFFFCA5A5,
                                                          )
                                                        : const Color(
                                                            0xFFB91C1C,
                                                          ),
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                      ],
                                      if (isSignup) ...<Widget>[
                                        _buildField(
                                          context,
                                          controller: _nameController,
                                          label: 'Full Name',
                                          hint: 'e.g. Elena Vance',
                                          icon: Icons.person_outline_rounded,
                                          textInputAction: TextInputAction.next,
                                          validator: (String? v) {
                                            if ((v ?? '').trim().length < 2) {
                                              return 'Enter at least 2 characters';
                                            }
                                            return null;
                                          },
                                        ),
                                        const SizedBox(height: 12),
                                      ],
                                      _buildField(
                                        context,
                                        controller: _phoneController,
                                        label: 'Mobile Number',
                                        hint: '+974 5555 1234',
                                        icon: Icons.phone_outlined,
                                        keyboardType: TextInputType.phone,
                                        textInputAction: TextInputAction.next,
                                        suffixIcon: TextButton(
                                          onPressed: (_sendingOtp || loading)
                                              ? null
                                              : _requestOtp,
                                          child: Text(
                                            _sendingOtp ? '...' : 'Send OTP',
                                            style: TextStyle(
                                              color: c.accent,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        validator: (String? v) {
                                          final String digits = (v ?? '')
                                              .replaceAll(
                                                RegExp(r'[^0-9+]'),
                                                '',
                                              );
                                          if (digits.length < 7) {
                                            return 'Enter a valid mobile number';
                                          }
                                          return null;
                                        },
                                      ),
                                      if (_generatedOtpHint !=
                                          null) ...<Widget>[
                                        const SizedBox(height: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: c.accent.withValues(
                                              alpha: 0.12,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Text(
                                            'OTP Generated: $_generatedOtpHint (valid 5 min)',
                                            style: TextStyle(
                                              color: c.accent,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (isSignup) ...<Widget>[
                                          const SizedBox(height: 12),
                                          _buildField(
                                            context,
                                            controller: _otpController,
                                            label: '6-Digit OTP',
                                            hint: 'Enter OTP code',
                                            icon: Icons.sms_outlined,
                                            keyboardType: TextInputType.number,
                                            textInputAction:
                                                TextInputAction.next,
                                            validator: (String? v) {
                                              if ((v ?? '').trim().length < 4) {
                                                return 'Enter the OTP code';
                                              }
                                              return null;
                                            },
                                          ),
                                        ],
                                      ],
                                      if (isSignup) ...<Widget>[
                                        const SizedBox(height: 12),
                                        _buildField(
                                          context,
                                          controller: _emailController,
                                          label: 'Email',
                                          hint: 'you@example.com',
                                          icon: Icons.mail_outline_rounded,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          textInputAction: TextInputAction.next,
                                          validator: (String? v) {
                                            final String val = (v ?? '').trim();
                                            if (!RegExp(
                                              r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                            ).hasMatch(val)) {
                                              return 'Enter a valid email address';
                                            }
                                            return null;
                                          },
                                        ),
                                      ],
                                      if (!isSignup) ...<Widget>[
                                        const SizedBox(height: 6),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton(
                                            onPressed: loading
                                                ? null
                                                : () => setState(
                                                    () => _useOtpLogin =
                                                        !_useOtpLogin,
                                                  ),
                                            child: Text(
                                              _useOtpLogin
                                                  ? 'Log in with Password instead'
                                                  : 'Log in with OTP instead',
                                              style: TextStyle(
                                                color: c.accent,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (!isSignup &&
                                          _useOtpLogin) ...<Widget>[
                                        _buildField(
                                          context,
                                          controller: _otpController,
                                          label: '6-Digit OTP',
                                          hint: 'Enter OTP code',
                                          icon: Icons.sms_outlined,
                                          keyboardType: TextInputType.number,
                                          textInputAction: TextInputAction.done,
                                          onFieldSubmitted: (_) => _submit(),
                                          validator: (String? v) {
                                            if ((v ?? '').trim().length < 4) {
                                              return 'Enter the OTP code';
                                            }
                                            return null;
                                          },
                                        ),
                                      ] else ...<Widget>[
                                        const SizedBox(height: 12),
                                        _buildField(
                                          context,
                                          controller: _passwordController,
                                          label: 'Password',
                                          hint: 'At least 6 characters',
                                          icon: Icons.lock_outline_rounded,
                                          obscureText: _obscurePassword,
                                          textInputAction: isSignup
                                              ? TextInputAction.next
                                              : TextInputAction.done,
                                          onFieldSubmitted: isSignup
                                              ? null
                                              : (_) => _submit(),
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              _obscurePassword
                                                  ? Icons.visibility_outlined
                                                  : Icons
                                                        .visibility_off_outlined,
                                              size: 19,
                                              color: c.textSecondary,
                                            ),
                                            onPressed: () {
                                              setState(() {
                                                _obscurePassword =
                                                    !_obscurePassword;
                                              });
                                            },
                                          ),
                                          validator: (String? v) {
                                            if ((v ?? '').length < 6) {
                                              return 'Password must be at least 6 characters';
                                            }
                                            return null;
                                          },
                                        ),
                                      ],
                                      if (isSignup) ...<Widget>[
                                        const SizedBox(height: 12),
                                        _buildField(
                                          context,
                                          controller: _confirmController,
                                          label: 'Confirm Password',
                                          hint: 'Re-enter password',
                                          icon: Icons.lock_reset_rounded,
                                          obscureText: _obscureConfirm,
                                          textInputAction: TextInputAction.done,
                                          onFieldSubmitted: (_) => _submit(),
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              _obscureConfirm
                                                  ? Icons.visibility_outlined
                                                  : Icons
                                                        .visibility_off_outlined,
                                              size: 19,
                                              color: c.textSecondary,
                                            ),
                                            onPressed: () {
                                              setState(() {
                                                _obscureConfirm =
                                                    !_obscureConfirm;
                                              });
                                            },
                                          ),
                                          validator: (String? v) {
                                            if (v != _passwordController.text) {
                                              return 'Passwords do not match';
                                            }
                                            return null;
                                          },
                                        ),
                                      ],
                                      if (!isSignup &&
                                          widget
                                              .store
                                              .pendingTwoStep) ...<Widget>[
                                        const SizedBox(height: 14),
                                        Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: c.accentSoft,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: c.accent.withValues(
                                                alpha: 0.4,
                                              ),
                                            ),
                                          ),
                                          child: Row(
                                            children: <Widget>[
                                              Icon(
                                                Icons.key_rounded,
                                                color: c.accent,
                                                size: 18,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  'Two-Step Verification is enabled. Enter your 6-digit PIN to continue.',
                                                  style: TextStyle(
                                                    color: c.textPrimary,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        _buildField(
                                          context,
                                          controller: _twoStepController,
                                          label: 'Two-Step Verification PIN',
                                          hint: '6-digit PIN',
                                          icon: Icons.verified_user_outlined,
                                          obscureText: true,
                                          keyboardType: TextInputType.number,
                                          textInputAction: TextInputAction.done,
                                          onFieldSubmitted: (_) => _submit(),
                                          validator: (String? v) {
                                            if (widget.store.pendingTwoStep &&
                                                (v ?? '').trim().length != 6) {
                                              return 'Enter your 6-digit 2FA PIN';
                                            }
                                            return null;
                                          },
                                        ),
                                      ],
                                      const SizedBox(height: 22),
                                      SizedBox(
                                        height: 50,
                                        child: ElevatedButton(
                                          onPressed: loading ? null : _submit,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: c.accent,
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                          ),
                                          child: loading
                                              ? const SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2.4,
                                                        color: Colors.white,
                                                      ),
                                                )
                                              : Text(
                                                  isSignup
                                                      ? 'Create Account'
                                                      : 'Log In',
                                                  style: const TextStyle(
                                                    fontSize: 15.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Center(
                                        child: TextButton.icon(
                                          onPressed: loading
                                              ? null
                                              : _showServerUrlDialog,
                                          icon: Icon(
                                            Icons.dns_outlined,
                                            size: 15,
                                            color: c.textSecondary,
                                          ),
                                          label: Text(
                                            'Server: ${widget.store.serverUrl} (Change)',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: c.textSecondary,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showServerUrlDialog() async {
    final TextEditingController ctrl = TextEditingController(
      text: widget.store.serverUrl,
    );
    final String? result = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Server Address'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'PC IP or URL',
            hintText: 'e.g. 10.193.123.207 or http://192.168.1.5:3001',
          ),
          keyboardType: TextInputType.url,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result != null) {
      await widget.store.setServerUrl(result);
    }
  }

  Widget _buildField(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    ValueChanged<String>? onFieldSubmitted,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    final CalyxColors c = context.calyx;
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      validator: validator,
      style: TextStyle(color: c.textPrimary, fontSize: 14.5),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: TextStyle(color: c.textSecondary, fontSize: 13.5),
        hintStyle: TextStyle(
          color: c.textMuted.withValues(alpha: 0.7),
          fontSize: 13.5,
        ),
        prefixIcon: Icon(icon, size: 19, color: c.accent),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: c.surfaceElevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.accent, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFEF4444)),
        ),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? c.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? Colors.white : c.textSecondary,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}
