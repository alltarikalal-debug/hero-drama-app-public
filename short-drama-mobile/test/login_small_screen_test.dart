import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/auth/login_screen.dart';
import 'package:drama_now/widgets/world_picker.dart';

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

Widget _harness({Locale locale = const Locale('en')}) => MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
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

    // Both doors into the app are fully on the screen at rest.
    //
    // They used to be "one short scroll below", and on a 1080x1920 phone that
    // put the Google button exactly on the fold: a 48 dp white pill cut to
    // 23 dp with the footer's fade band over the cut, which reads as a blank
    // bar rather than as a button (run 50265515268, frame
    // 07_after_accept_1080x1920). The provider row is pinned in the footer at
    // compact heights now, so nothing is sliced and neither door needs a hunt.
    for (final key in const ['auth_google_button', 'auth_guest_button']) {
      final finder = find.byKey(Key(key));
      expect(finder, findsOneWidget, reason: '$key must exist');
      final rect = tester.getRect(finder);
      expect(rect.top, greaterThanOrEqualTo(0), reason: '$key starts on screen');
      expect(rect.bottom, lessThanOrEqualTo(height),
          reason: '$key is fully on the first screen '
              '(bottom ${rect.bottom.toStringAsFixed(1)})');
    }
    expect(tester.takeException(), isNull);
  });

  // The same invariant at the size the store stills are cut at: 1080x1920 at
  // density 480 is a 360x640 logical screen, and that is where the sliced pill
  // was actually seen.
  testWidgets('360x640 (1080x1920 at 480): both doors are on the screen',
      (tester) async {
    await setScreen(tester, const Size(360, 640));
    await tester.pumpWidget(_harness());
    await tester.pump();

    for (final key in const ['auth_google_button', 'auth_guest_button']) {
      final finder = find.byKey(Key(key));
      expect(finder, findsOneWidget, reason: '$key must exist');
      final rect = tester.getRect(finder);
      expect(rect.bottom, lessThanOrEqualTo(640),
          reason: '$key is below the fold at 360x640 '
              '(bottom ${rect.bottom.toStringAsFixed(1)})');
      expect(rect.height, greaterThanOrEqualTo(40),
          reason: '$key is sliced: only ${rect.height.toStringAsFixed(1)} dp '
              'of it is laid out');
    }
    expect(tester.takeException(), isNull);
  });

  // 140: on the non-compact layout the world picker sat above the form, which
  // put Sign In at y 802.8 on a 733-high screen: 467 px of scroll to submit.
  // The picker is below the form on both layouts now, so the three things a
  // viewer needs to sign in share the first screen at every size we ship to.
  for (final size in const [Size(412, 733), Size(320, 640), Size(320, 568)]) {
    for (final locale in const [Locale('en'), Locale('zh')]) {
      final where =
          '${size.width.toInt()}x${size.height.toInt()} ${locale.languageCode}';
      testWidgets('sign-in form is on the first screen at $where',
          (tester) async {
        await setScreen(tester, size);
        await tester.pumpWidget(_harness(locale: locale));
        await tester.pump();

        for (final key in const [
          'auth_email_field',
          'auth_password_field',
          'auth_sign_in_button',
        ]) {
          final rect = tester.getRect(find.byKey(Key(key)));
          expect(rect.top, greaterThanOrEqualTo(0), reason: '$key at $where');
          expect(rect.bottom, lessThanOrEqualTo(size.height),
              reason: '$key below the fold at $where: bottom '
                  '${rect.bottom.toStringAsFixed(1)}');
        }

        // The picker is below the form, not above it.
        final signIn = tester.getRect(find.byKey(const Key('auth_sign_in_button')));
        final picker = tester.getRect(find.byType(WorldPicker));
        expect(picker.top, greaterThan(signIn.bottom),
            reason: 'the world picker is still above the form at $where');
      });
    }
  }
}
