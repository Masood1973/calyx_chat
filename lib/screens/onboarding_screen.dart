import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/calyx_store.dart';
import '../theme/calyx_theme.dart';
import '../widgets/calyx_widgets.dart';
import 'auth_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.store});

  final CalyxStore store;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const MethodChannel _mediaChannel = MethodChannel('calyxchat/media');
  final PageController _pageController = PageController();
  int _pageIndex = 0;

  static const List<_ShowcaseSlide> _slides = <_ShowcaseSlide>[
    _ShowcaseSlide(
      badge: 'WELCOME TO CALYXCHAT',
      title: 'Connect Naturally.\nPrivate by Design.',
      subtitle:
          'End-to-end encrypted messaging, HD voice & video calls, community channels, and multi-device sync.',
      icon: Icons.verified_user_rounded,
      accentColor: Color(0xFF10B981),
      highlights: <String>[
        'Zero-knowledge E2E encryption',
        'Mobile, Desktop & Web sync',
        'Biometric & 2FA protection',
      ],
    ),
    _ShowcaseSlide(
      badge: 'HOME PAGE',
      title: 'Your Live Hub\nin One Glance',
      subtitle:
          'Quick-launch chats, calls, and Live Voice Lounges, browse your active contacts, and jump back into recent conversations.',
      icon: Icons.home_rounded,
      accentColor: Color(0xFF34D399),
      highlights: <String>[
        'One-tap Start Chat & Voice Lounge',
        'Real-time online presence',
        'Pinned & unread highlights',
      ],
    ),
    _ShowcaseSlide(
      badge: 'CHATS PAGE',
      title: 'Rich, Private\nMessaging',
      subtitle:
          'Browser-style open chat tabs, View Once media, Gallery & Camera, Documents, Audio, GPS Google Maps Location, Phone Contacts, Polls & Events.',
      icon: Icons.chat_bubble_rounded,
      accentColor: Color(0xFF38BDF8),
      highlights: <String>[
        'Multi-tab chat strip',
        'View Once & disappearing timers',
        'Polls, Calendar Events & Maps',
      ],
    ),
    _ShowcaseSlide(
      badge: 'CALLS PAGE',
      title: 'Crystal-Clear\nHD Voice & Video',
      subtitle:
          'Make secure 1-on-1 or group calls with Screen Sharing, Portrait Background Blur, Raise Hand, Noise Suppression & Live Call Transfer.',
      icon: Icons.videocam_rounded,
      accentColor: Color(0xFFA78BFA),
      highlights: <String>[
        'Share Screen & Background Blur',
        'Noise Suppression & Raise Hand',
        'Seamless device-to-device Call Transfer',
      ],
    ),
    _ShowcaseSlide(
      badge: 'CHANNELS PAGE',
      title: 'Broadcasts &\nCommunities',
      subtitle:
          'Follow team updates, announcements, and topic channels with clean threaded feeds and instant search.',
      icon: Icons.campaign_rounded,
      accentColor: Color(0xFFF59E0B),
      highlights: <String>[
        'Create & join public or team channels',
        'Announcement broadcasts',
        'Instant channel search',
      ],
    ),
    _ShowcaseSlide(
      badge: 'SETTINGS PAGE',
      title: 'Total Control &\nStorage Insights',
      subtitle:
          'Monitor real-time Storage & Data usage, switch Light/Dark themes, configure Biometric App Lock, and enable 6-digit 2FA.',
      icon: Icons.settings_rounded,
      accentColor: Color(0xFFEC4899),
      highlights: <String>[
        'Live Storage & Recent Data breakdown',
        'Biometric + 4-digit App Lock',
        '6-digit Two-Step Verification (2FA)',
      ],
    ),
    _ShowcaseSlide(
      badge: 'PROFILE PAGE',
      title: 'Your Identity,\nYour Way',
      subtitle:
          'Customize your display name, handle, bio, status, and avatar—synced instantly across all your signed-in devices.',
      icon: Icons.person_rounded,
      accentColor: Color(0xFF14B8A6),
      highlights: <String>[
        'Custom profile photo & bio',
        'Verified @handle identity',
        'Instant cross-device sync',
      ],
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _shareApp() async {
    const String inviteText =
        'Join me on CalyxChat — private, end-to-end encrypted messaging, HD video calls, screen sharing, and communities! Download or open CalyxChat today.';
    bool sharedNatively = false;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        sharedNatively =
            await _mediaChannel.invokeMethod<bool>(
              'shareText',
              <String, dynamic>{
                'subject': 'Try CalyxChat — Connect Naturally',
                'text': inviteText,
              },
            ) ??
            false;
      } catch (_) {}
    }
    if (!sharedNatively) {
      await Clipboard.setData(const ClipboardData(text: inviteText));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Invite message copied! Paste it to share with friends & family.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final bool dark = context.isDark;
    final CalyxStore store = widget.store;
    final bool isLast = _pageIndex == _slides.length - 1;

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
          child: Column(
            children: <Widget>[
              // Top bar
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const EncryptedBanner(text: 'END-TO-END ENCRYPTED'),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        IconButton(
                          onPressed: _shareApp,
                          icon: Icon(Icons.share_rounded, color: c.accent),
                          tooltip: 'Share with Friends & Family',
                        ),
                        ThemeTogglePill(
                          isDark: dark,
                          onToggle: store.toggleThemeMode,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Interactive showcase carousel
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: _slides.length,
                      onPageChanged: (int idx) =>
                          setState(() => _pageIndex = idx),
                      itemBuilder: (BuildContext _, int idx) {
                        final _ShowcaseSlide slide = _slides[idx];
                        return SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              if (idx == 0) ...<Widget>[
                                Container(
                                  width: 118,
                                  height: 118,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(30),
                                    boxShadow: <BoxShadow>[
                                      BoxShadow(
                                        color: c.accent.withValues(
                                          alpha: dark ? 0.36 : 0.22,
                                        ),
                                        blurRadius: 28,
                                        spreadRadius: 2,
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(30),
                                    child: Image.asset(
                                      dark
                                          ? 'assets/branding/app_icon_dark.png'
                                          : 'assets/branding/app_icon_light.png',
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                              ] else ...<Widget>[
                                Container(
                                  width: 92,
                                  height: 92,
                                  decoration: BoxDecoration(
                                    color: slide.accentColor.withValues(
                                      alpha: 0.16,
                                    ),
                                    borderRadius: BorderRadius.circular(26),
                                    border: Border.all(
                                      color: slide.accentColor.withValues(
                                        alpha: 0.5,
                                      ),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Icon(
                                    slide.icon,
                                    size: 46,
                                    color: slide.accentColor,
                                  ),
                                ),
                                const SizedBox(height: 18),
                              ],
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: slide.accentColor.withValues(
                                    alpha: 0.14,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  slide.badge,
                                  style: TextStyle(
                                    color: slide.accentColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.9,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                slide.title,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  height: 1.15,
                                  letterSpacing: -0.6,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                slide.subtitle,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: c.textSecondary,
                                  fontSize: 14.5,
                                  height: 1.48,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: c.surface.withValues(
                                    alpha: dark ? 0.78 : 0.92,
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: c.cardBorder),
                                ),
                                child: Column(
                                  children: slide.highlights
                                      .map(
                                        (String h) => Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 5,
                                          ),
                                          child: Row(
                                            children: <Widget>[
                                              Icon(
                                                Icons.check_circle_rounded,
                                                size: 18,
                                                color: slide.accentColor,
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Text(
                                                  h,
                                                  style: TextStyle(
                                                    color: c.textPrimary,
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),

              // Bottom controls: Dots + Share + Next/Back to App/Get Started
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List<Widget>.generate(_slides.length, (
                          int i,
                        ) {
                          final bool active = i == _pageIndex;
                          return GestureDetector(
                            onTap: () => _pageController.animateToPage(
                              i,
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOut,
                            ),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: active ? 22 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: active
                                    ? c.accent
                                    : c.textMuted.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _shareApp,
                              icon: const Icon(Icons.share_rounded, size: 18),
                              label: const Text('Share App'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.accent,
                                side: BorderSide(color: c.accent),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              onPressed: () {
                                if (!isLast) {
                                  _pageController.nextPage(
                                    duration: const Duration(milliseconds: 280),
                                    curve: Curves.easeOut,
                                  );
                                } else {
                                  store.completeOnboarding();
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: c.accent,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(
                                isLast
                                    ? (store.isAuthenticated
                                          ? 'Back to App'
                                          : 'Get Started')
                                    : 'Next (${_pageIndex + 1}/${_slides.length})',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (store.isAuthenticated)
                        TextButton(
                          onPressed: store.completeOnboarding,
                          child: Text(
                            'Skip & Return to Settings',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Text(
                              'Already have an account? ',
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 13.5,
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
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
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

class _ShowcaseSlide {
  const _ShowcaseSlide({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.highlights,
  });

  final String badge;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final List<String> highlights;
}
