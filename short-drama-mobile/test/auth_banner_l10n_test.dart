// 143 / 145 / 144: what the sign-in screen says when something fails.
//
// 143: auth_service handed the banner English developer text - the SHA-1, the
// google-services.json path, the Firebase console steps - and showed it
// verbatim in the Chinese UI. 145: an unmapped error fell through to
// e.toString(), so a wrong email and password printed raw framework text. Both
// now go through l10n keys in en and zh, with the raw text in the log only.
//
// 144: a docked snackbar covered the pinned Continue as Guest button at
// 320x568, so the only way in was hidden while the message was up.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/auth/login_screen.dart';
import 'package:drama_now/services/auth/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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

Widget _harness(Locale locale) => MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LoginScreen(actions: _FakeAuth()),
    );

final _cjk = RegExp(r'[\u3400-\u9fff]');
const _buildInternals = [
  'SHA-1',
  'sha-1',
  'google-services.json',
  'Firebase',
  'Console',
  'misconfigured',
  'debug',
  'ApiException',
  'PlatformException',
];

void main() {
  final zh = lookupAppLocalizations(const Locale('zh'));
  final en = lookupAppLocalizations(const Locale('en'));

  group('143: no build internals reach the banner', () {
    final cases = <String, Object>{
      'google misconfigured':
          PlatformException(code: 'sign_in_failed', message: 'ApiException: 10'),
      'invalid email': FirebaseAuthException(code: 'invalid-email'),
      'wrong password': FirebaseAuthException(code: 'wrong-password'),
      'network': FirebaseAuthException(code: 'network-request-failed'),
      'unknown code': FirebaseAuthException(code: 'something-new'),
      'not an auth error': StateError('internal detail 42'),
    };
    for (final entry in cases.entries) {
      test('${entry.key}: zh text is Chinese and clean', () {
        final text =
            AuthService.instance.getAuthErrorMessage(entry.value, zh);
        expect(text, isNotEmpty);
        expect(_cjk.hasMatch(text), isTrue,
            reason: 'zh banner is not Chinese: $text');
        for (final bad in _buildInternals) {
          expect(text.contains(bad), isFalse,
              reason: 'zh banner carries "$bad": $text');
        }
      });

      test('${entry.key}: en text carries no build internals either', () {
        final text =
            AuthService.instance.getAuthErrorMessage(entry.value, en);
        for (final bad in _buildInternals) {
          expect(text.contains(bad), isFalse,
              reason: 'en banner carries "$bad": $text');
        }
      });
    }
  });

  for (final size in const [Size(320, 568), Size(320, 640)]) {
    for (final locale in const [Locale('en'), Locale('zh')]) {
      final where =
          '${size.width.toInt()}x${size.height.toInt()} ${locale.languageCode}';
      testWidgets('144: the snackbar does not cover Continue as Guest at $where',
          (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.reset);
        await t.pumpWidget(_harness(locale));
        await t.pump();

        final guest = t.getRect(find.byKey(const Key('auth_guest_button')));
        // Forgot password with an empty email: the shortest path to a snackbar.
        await t.tap(find.byType(TextButton).first);
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));

        final snack = find.byType(SnackBar);
        expect(snack, findsOneWidget, reason: 'no snackbar at $where');
        // The SnackBar widget's own box spans the scaffold; the message box is
        // what a viewer sees move.
        final box = t.getRect(
            find.descendant(of: snack, matching: find.byType(Text)).first);
        expect(box.bottom, lessThanOrEqualTo(guest.top),
            reason: 'the snackbar covers the guest button at $where: '
                'snackbar bottom ${box.bottom.toStringAsFixed(1)} vs guest top '
                '${guest.top.toStringAsFixed(1)}');
      });
    }
  }
}
