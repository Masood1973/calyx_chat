import 'package:flutter/material.dart';

import 'data/calyx_store.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'theme/calyx_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CalyxChatApp());
}

class CalyxChatApp extends StatefulWidget {
  const CalyxChatApp({super.key, this.initialSkipOnboarding = false});

  final bool initialSkipOnboarding;

  @override
  State<CalyxChatApp> createState() => _CalyxChatAppState();
}

class _CalyxChatAppState extends State<CalyxChatApp> {
  late final CalyxStore _store;

  @override
  void initState() {
    super.initState();
    _store = CalyxStore();
    if (widget.initialSkipOnboarding) {
      _store.completeOnboarding();
    }
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (BuildContext context, _) {
        return MaterialApp(
          title: 'CalyxChat',
          debugShowCheckedModeBanner: false,
          themeMode: _store.themeMode,
          theme: CalyxTheme.build(Brightness.light),
          darkTheme: CalyxTheme.build(Brightness.dark),
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _store.hasCompletedOnboarding
                ? HomeShell(key: const ValueKey<String>('home'), store: _store)
                : OnboardingScreen(
                    key: const ValueKey<String>('onboarding'),
                    store: _store,
                  ),
          ),
        );
      },
    );
  }
}
