import 'package:flutter/material.dart';

import '../data/calyx_store.dart';
import '../theme/calyx_theme.dart';
import '../widgets/calyx_widgets.dart';
import 'auth_screen.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key, required this.store});

  final CalyxStore store;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final bool dark = context.isDark;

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
          child: Stack(
            children: <Widget>[
              // Subtle botanical radial glow behind logo
              Positioned(
                top: -60,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    width: 340,
                    height: 340,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: <Color>[
                          c.accent.withValues(alpha: dark ? 0.22 : 0.14),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Top bar with E2E badge and Light/Dark switch
              Positioned(
                top: 12,
                left: 20,
                right: 20,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const EncryptedBanner(text: 'END-TO-END ENCRYPTED'),
                    ThemeTogglePill(
                      isDark: dark,
                      onToggle: store.toggleThemeMode,
                    ),
                  ],
                ),
              ),
              // Center hero card (scales cleanly on Mobile, Tablet & Desktop)
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 72,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        // Exact user CalyxChat glowing icon
                        Container(
                          width: 156,
                          height: 156,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(38),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: c.accent.withValues(
                                  alpha: dark ? 0.36 : 0.22,
                                ),
                                blurRadius: 34,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(38),
                            child: Image.asset(
                              dark
                                  ? 'assets/branding/app_icon_dark.png'
                                  : 'assets/branding/app_icon_light.png',
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        RichText(
                          textAlign: TextAlign.center,
                          text: TextSpan(
                            style: const TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.9,
                            ),
                            children: <TextSpan>[
                              TextSpan(
                                text: 'Calyx',
                                style: TextStyle(
                                  color: dark
                                      ? Colors.white
                                      : const Color(0xFF0A3A27),
                                ),
                              ),
                              TextSpan(
                                text: 'Chat',
                                style: TextStyle(
                                  color: dark ? c.accentGlow : c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Connect Naturally',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Crystal-clear calls, messages, and secure groups, inspired by nature.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 15,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Feature badges matching hero slides
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: <Widget>[
                            _FeatureChip(
                              icon: Icons.graphic_eq_rounded,
                              label: 'HD Voice & Transcripts',
                            ),
                            _FeatureChip(
                              icon: Icons.videocam_rounded,
                              label: 'HD Group Video',
                            ),
                            _FeatureChip(
                              icon: Icons.devices_rounded,
                              label: 'Mobile · Tablet · Desktop',
                            ),
                          ],
                        ),
                        const SizedBox(height: 36),
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => AuthScreen(
                                    store: store,
                                    initialMode: AuthMode.signup,
                                  ),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: c.accent,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text(
                              'Get Started',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Text(
                              'Already have an account? ',
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 14,
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => AuthScreen(
                                      store: store,
                                      initialMode: AuthMode.login,
                                    ),
                                  ),
                                );
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                'Log In',
                                style: TextStyle(
                                  color: c.accent,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  const _FeatureChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: c.surface.withValues(alpha: context.isDark ? 0.72 : 0.9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: c.accent),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
