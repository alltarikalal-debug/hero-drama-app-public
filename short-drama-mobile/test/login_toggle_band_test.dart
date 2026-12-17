// A (141 residual): measure, do not guess.
//
// At 320x568 the sign-in/register toggle sat at y 446.0 to 466.0, inside the
// guest footer's 18 px fade band (450 to 468), so the label was clipped and
// faded at rest. The fix trims the space above the toggle on a short screen.
//
// The test loads the app's real Inter face and uses the app theme, so the
// numbers here are the numbers the audit measures on the device. With the
// test's default square font everything is taller and the geometry does not
// match the phone at all.
import 'dart:io';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/auth/login_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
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

Future<void> _loadInter() async {
  final loader = FontLoader('Inter');
  for (final weight in const ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    final bytes = File('assets/fonts/Inter-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

Widget _harness(Locale locale) => MaterialApp(
      theme: AppTheme.darkTheme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LoginScreen(actions: _FakeAuth()),
    );

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadInter();
  });

  for (final locale in const [Locale('en'), Locale('zh')]) {
    testWidgets('320x568 ${locale.languageCode}: toggle ends above the fade band',
        (t) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(_harness(locale));
      await t.pump();

      final l10n = lookupAppLocalizations(locale);
      await t.tap(find.text(l10n.loginNoAccount));
      await t.pump();

      final viewport = t.getRect(find.byType(Scrollable).first);
      final label = t.getRect(find.text(l10n.loginHaveAccount));
      final signIn = t.getRect(find.byKey(const Key('auth_register_button')));
      final bandTop = viewport.bottom - 18;
      // ignore: avoid_print
      print('MEASURE ${locale.languageCode} toggle='
          '${label.top.toStringAsFixed(1)}-${label.bottom.toStringAsFixed(1)} '
          'gap=${(label.top - signIn.bottom).toStringAsFixed(1)} '
          'band=${bandTop.toStringAsFixed(1)}-${viewport.bottom.toStringAsFixed(1)}');

      // The band covers the last 18 px of the scroll view. The toggle has to
      // end above it, not in it.
      expect(label.bottom, lessThanOrEqualTo(bandTop),
          reason: 'the toggle ends in the footer fade band at 320x568 '
              '(${locale.languageCode}): label bottom '
              '${label.bottom.toStringAsFixed(1)}, band top '
              '${bandTop.toStringAsFixed(1)}');

      // Register mode still fits the first screen, toggle included.
      for (final key in const [
        'auth_email_field',
        'auth_password_field',
        'auth_register_button',
      ]) {
        final r = t.getRect(find.byKey(Key(key)));
        expect(r.bottom, lessThanOrEqualTo(568),
            reason: '$key below the fold in register mode (bottom ${r.bottom})');
      }
    });

    testWidgets('320x568 ${locale.languageCode}: sign-in toggle clears the band',
        (t) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(_harness(locale));
      await t.pump();

      final l10n = lookupAppLocalizations(locale);
      final viewport = t.getRect(find.byType(Scrollable).first);
      final label = t.getRect(find.text(l10n.loginNoAccount));
      final signIn = t.getRect(find.byKey(const Key('auth_sign_in_button')));
      // ignore: avoid_print
      print('MEASURE signin ${locale.languageCode} toggle='
          '${label.top.toStringAsFixed(1)}-${label.bottom.toStringAsFixed(1)} '
          'gap=${(label.top - signIn.bottom).toStringAsFixed(1)} '
          'band=${(viewport.bottom - 18).toStringAsFixed(1)}-'
          '${viewport.bottom.toStringAsFixed(1)}');

      expect(label.bottom, lessThanOrEqualTo(viewport.bottom - 18),
          reason: 'the sign-in toggle ends in the footer fade band '
              '(${locale.languageCode})');
    });
  }
}