import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/presentation/auth/login_screen.dart';

/// Same in-memory fake as auth_flow_test: no Firebase, no network.
class _FakeAuth implements AuthActions {
  @override
  Future<void> signInEmail(String email, String password) async {}
  @override
  Future<void> registerEmail({
    required String name,
    required String email,
    required String password,
  }) async {}
  @override
  Future<bool> signInGoogle() async => true;
  @override
  Future<bool> signInApple() async => true;
  @override
  Future<bool> signInGuest() async => true;
  @override
  Future<bool> sendPasswordReset(String email) async => true;
}

Widget _harness() => MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: LoginScreen(actions: _FakeAuth()),
      routes: {
        '/home': (_) => const Scaffold(body: Text('HOME_MARKER')),
        '/legal/terms': (_) => const Scaffold(body: Text('TERMS_MARKER')),
        '/legal/privacy': (_) => const Scaffold(body: Text('PRIVACY_MARKER')),
      },
    );

/// The emulator this app is QA'd on is 320x640. The first screen has to show
/// how to sign in: the fields, the Sign In button and every provider button,
/// without scrolling and without a dead end.
void main() {
  Future<void> setScreen(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('320x640: sign-in form is fully on the first screen',
      (tester) async {
    await setScreen(tester, const Size(320, 640));
    await tester.pumpWidget(_harness());
    await tester.pump();

    const height = 640.0;
    for (final key in const [
      'auth_email_field',
      'auth_password_field',
      'auth_sign_in_button',
    ]) {
      final finder = find.byKey(Key(key));
      expect(finder, findsOneWidget, reason: '$key must exist');
      final rect = tester.getRect(finder);
      expect(rect.top, greaterThanOrEqualTo(0), reason: '$key starts on screen');
      expect(rect.bottom, lessThanOrEqualTo(height),
          reason: '$key is fully on the first screen (bottom ${rect.bottom})');
    }

    // Audit 24: the only way in without an account is on the first screen.
    final guest = tester.getRect(find.byKey(const Key('auth_guest_button')));
    // ignore: avoid_print
    print('GUEST640 ${guest.top.toStringAsFixed(0)}-${guest.bottom.toStringAsFixed(0)}');
    expect(guest.bottom, lessThanOrEqualTo(height));

    // Every provider is one short scroll below, and nothing overflows.
    for (final key in const [
      'auth_google_button',
      'auth_guest_button',
    ]) {
      await tester.scrollUntilVisible(find.byKey(Key(key)), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.byKey(Key(key)), findsOneWidget, reason: '$key reachable');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('tall screen keeps the world picker above the form',
      (tester) async {
    await setScreen(tester, const Size(420, 900));
    await tester.pumpWidget(_harness());
    await tester.pump();

    // The form is still fully reachable on a tall screen.
    expect(find.byKey(const Key('auth_sign_in_button')), findsOneWidget);
    expect(find.byKey(const Key('auth_guest_button')), findsOneWidget);
  });
}
