// The shipped Firebase key is denied by Identity Toolkit (403 on every
// endpoint), so Google sign-in has no outcome but an error toast. When that
// refusal is on record the Google entry goes away - and nothing else does.
//
// The whole risk of hiding a button is hiding the wrong one. These cases pin
// both halves: with the refusal set, guest and email are still offered and
// only Google is gone; with it clear, Google comes back.
//
// Run this alone with:
//   flutter test test/login_google_refusal_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:firebase_auth/firebase_auth.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/auth/login_screen.dart';
import 'package:drama_now/services/auth/auth_service.dart';
import 'package:drama_now/services/api/token_store.dart';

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
        '/home': (_) => const Scaffold(body: Text('HOME')),
        '/legal/terms': (_) => const Scaffold(body: Text('TERMS')),
        '/legal/privacy': (_) => const Scaffold(body: Text('PRIVACY')),
      },
    );

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_harness());
  await tester.pump();
}

void main() {
  setUp(() {
    HeroConfig.apply(null);
    TokenStore.instance.setFirebaseRefusedForTest(false);
  });
  tearDown(() {
    HeroConfig.apply(null);
    TokenStore.instance.setFirebaseRefusedForTest(false);
  });

  testWidgets('a refused Firebase key removes the Google entry and nothing else',
      (tester) async {
    TokenStore.instance.setFirebaseRefusedForTest(true);
    await _pump(tester);

    expect(find.byKey(const Key('auth_google_button')), findsNothing,
        reason: 'a button whose only outcome is an error toast is not offered');

    // The two doors that do work stay exactly where they were.
    expect(find.byKey(const Key('auth_email_field')), findsOneWidget,
        reason: 'email sign-in is our own server and never touches Firebase');
    expect(find.byKey(const Key('auth_sign_in_button')), findsOneWidget);
    expect(find.byKey(const Key('auth_guest_button')), findsOneWidget,
        reason: 'guest is a server session now, not a Firebase one');

    expect(tester.takeException(), isNull);
  });

  testWidgets('without the refusal the Google entry is back', (tester) async {
    // The control: if this also found nothing, the case above would pass on a
    // screen that never drew Google at all.
    await _pump(tester);
    expect(find.byKey(const Key('auth_google_button')), findsOneWidget);
    expect(find.byKey(const Key('auth_guest_button')), findsOneWidget);
    expect(find.byKey(const Key('auth_email_field')), findsOneWidget);
  });

  testWidgets('the flag is what moves it, not the dashboard', (tester) async {
    HeroConfig.apply({
      'login': {
        'guest': true,
        'email': true,
        'google': true,
        'apple': false,
        'wechat': false,
        'qq': false,
        'weibo': false,
        'douyin': false,
      },
    });
    TokenStore.instance.setFirebaseRefusedForTest(true);
    await _pump(tester);
    expect(find.byKey(const Key('auth_google_button')), findsNothing,
        reason: 'google is switched ON in the config and still hidden, because '
            'the refusal is what hides it');
  });

  group('what counts as the refusal', () {
    test('a 403 / PERMISSION_DENIED is the refusal', () {
      expect(
        AuthService.isFirebasePermissionDenial(FirebaseAuthException(
          code: 'internal-error',
          message: 'An internal error has occurred. [ PERMISSION_DENIED ]',
        )),
        isTrue,
      );
      expect(
        AuthService.isFirebasePermissionDenial(Exception(
            'HTTP 403: PERMISSION_DENIED: Identity Toolkit API has not been '
            'used in project 123 before')),
        isTrue,
      );
    });

    test('everything else leaves the buttons alone', () {
      // Each of these works again on the next try, so none may hide a button.
      for (final e in <Object>[
        FirebaseAuthException(code: 'wrong-password', message: 'bad password'),
        FirebaseAuthException(code: 'network-request-failed'),
        Exception('SocketException: Failed host lookup'),
        Exception('TimeoutException after 0:00:10'),
        Exception('too-many-requests'),
      ]) {
        expect(AuthService.isFirebasePermissionDenial(e), isFalse,
            reason: '$e must not hide Google and Apple');
      }
    });
  });
}
