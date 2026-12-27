import 'package:calyx_chat/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Onboarding transitions into Mobile Chats list', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const CalyxChatApp());
    expect(find.text('Connect Naturally'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Elena Vance'), findsOneWidget);
    expect(find.text('Design Sync 🌱 (Group)'), findsOneWidget);
    expect(find.text('David Chen'), findsOneWidget);
    expect(find.text('Calyx Support'), findsOneWidget);
  });

  testWidgets(
    'Desktop 3-pane layout renders chats, voice note, and HD video panel',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1366, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const CalyxChatApp(initialSkipOnboarding: true));
      await tester.pumpAndSettle();

      expect(find.text('Active Threads'), findsOneWidget);
      expect(find.text('HD Video Call'), findsOneWidget);
      expect(find.text('End-to-End Encrypted'), findsWidgets);
      expect(find.text('Transcript'), findsOneWidget);

      // Navigate to Channels and verify Live Voice Lounge
      await tester.tap(find.text('Channels 🌱'));
      await tester.pumpAndSettle();
      expect(find.text('Live Voice Lounge: Design Sync'), findsOneWidget);
      expect(find.text('+ Join Room'), findsOneWidget);

      // Navigate to Privacy & Security settings
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Privacy & Security'), findsOneWidget);
      expect(find.text('Biometric App Lock'), findsOneWidget);
    },
  );
}
