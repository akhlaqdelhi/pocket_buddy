// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_buddy/main.dart';
import 'package:pocket_buddy/screens/dashboard.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  testWidgets('registration and login screens link to each other', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SmartBillApp());
    await tester.pumpAndSettle();
    expect(find.text('Welcome Back'), findsOneWidget);

    await tester.tap(find.text("Don't have an account? Register"));
    await tester.pumpAndSettle();
    expect(find.text('Create Account'), findsOneWidget);

    await tester.ensureVisible(find.text('Already have an account? Log in'));
    await tester.tap(find.text('Already have an account? Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome Back'), findsOneWidget);
  });

  testWidgets('logout signs out and replaces the dashboard with login', (
    tester,
  ) async {
    const channel =
        'dev.flutter.pigeon.firebase_auth_platform_interface.FirebaseAuthHostApi.signOut';
    const codec = StandardMessageCodec();
    var signOutCalls = 0;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler(channel, (message) async {
      signOutCalls++;
      return codec.encodeMessage(<Object?>[null]);
    });
    addTearDown(() => messenger.setMockMessageHandler(channel, null));

    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.tap(find.byTooltip('Logout'));
    await tester.pumpAndSettle();

    expect(signOutCalls, 1);
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.byType(DashboardScreen), findsNothing);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
      isFalse,
    );
  });

  testWidgets('logout failure keeps dashboard visible and reports an error', (
    tester,
  ) async {
    const channel =
        'dev.flutter.pigeon.firebase_auth_platform_interface.FirebaseAuthHostApi.signOut';
    const codec = StandardMessageCodec();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler(channel, (message) async {
      return codec.encodeMessage(<Object?>[
        'sign-out-failed',
        'Sign out failed',
        null,
      ]);
    });
    addTearDown(() => messenger.setMockMessageHandler(channel, null));

    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.tap(find.byTooltip('Logout'));
    await tester.pump();

    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.text('Unable to log out. Please try again.'), findsOneWidget);
  });
}
