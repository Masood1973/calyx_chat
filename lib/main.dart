import 'package:flutter/material.dart';

import 'data/calyx_store.dart';
import 'screens/app_lock_screen.dart';
import 'screens/call_screen.dart';
import 'screens/calyx_live_hub_screen.dart';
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

class _CalyxChatAppState extends State<CalyxChatApp>
    with WidgetsBindingObserver {
  late final CalyxStore _store;
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  static const bool _isLiveDefine = bool.fromEnvironment('CALYX_LIVE_APP');

  static bool _isLiveRoute() {
    if (_isLiveDefine) return true;
    final String p = Uri.base.path.toLowerCase().replaceAll(RegExp(r'/+$'), '');
    return Uri.base.queryParameters['app'] == 'live' || p == '/live';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store = CalyxStore(isLiveStandalone: _isLiveRoute());
    if (widget.initialSkipOnboarding) {
      _store.completeOnboarding();
    } else {
      _store.restoreSession();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _store.handleAppLifecycleState(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isLiveStandalone = _isLiveRoute();
    return AnimatedBuilder(
      animation: _store,
      builder: (BuildContext context, _) {
        Widget home;
        if (_store.isRestoringSession) {
          home = const Scaffold(
            key: ValueKey<String>('restoring'),
            body: Center(child: CircularProgressIndicator()),
          );
        } else if (isLiveStandalone) {
          home = CalyxLiveHubScreen(
            key: const ValueKey<String>('calyx_live_standalone'),
            store: _store,
          );
        } else if (_store.hasCompletedOnboarding) {
          home = HomeShell(key: const ValueKey<String>('home'), store: _store);
        } else {
          home = OnboardingScreen(
            key: const ValueKey<String>('onboarding'),
            store: _store,
          );
        }

        final IncomingCall? incoming = _store.incomingCall;

        return MaterialApp(
          title: isLiveStandalone ? 'Calyx Live' : 'CalyxChat',
          debugShowCheckedModeBanner: false,
          navigatorKey: _navigatorKey,
          themeMode: _store.themeMode,
          theme: CalyxTheme.build(Brightness.light),
          darkTheme: CalyxTheme.build(Brightness.dark),
          builder: (BuildContext ctx, Widget? child) {
            return Stack(
              children: <Widget>[
                if (child != null) child,
                if (_store.isAppLocked && incoming == null)
                  Positioned.fill(child: AppLockScreen(store: _store)),
                if (incoming != null)
                  Positioned(
                    top: 16,
                    left: 16,
                    right: 16,
                    child: SafeArea(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: IncomingCallBanner(
                            incoming: incoming,
                            onDecline: _store.rejectIncomingCall,
                            onAccept: () {
                              final IncomingCall call = incoming;
                              _store.clearIncomingCall(accepted: true);
                              if (call.isTransfer) {
                                _store.sendCallSignal(<String, dynamic>{
                                  'type': 'call_transfer_accept',
                                  'callId': call.callId,
                                  'peerId': call.caller.id,
                                  'isVideo': call.isVideo,
                                });
                              }
                              _navigatorKey.currentState?.push(
                                MaterialPageRoute<void>(
                                  builder: (_) => CallScreen(
                                    contact: call.caller,
                                    store: _store,
                                    incomingCall: call,
                                    initialMode: call.isVideo
                                        ? CallMode.video
                                        : CallMode.voice,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: home,
          ),
        );
      },
    );
  }
}
