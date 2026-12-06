// Item 141: the "Already have an account? Sign in" toggle was split at the
// question mark on a 320-wide screen and the second line was then clipped and
// faded by the guest footer's band: label bottom 476.0, scroll viewport ends
// 468.0. The whole string measures 252.2 px and the button's content box at 320
// is 256.0 px, so the split was unnecessary.
//
// It is one line now (and scales down rather than splitting if a locale ever
// needs more room), and these tests hold both halves: the label sits above the
// footer band, and it is a single line at 320 wide.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/auth/login_screen.dart';
import 'package:flutter/material.dart';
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
      routes: {
        '/home': (_) => const Scaffold(body: Text('HOME_MARKER')),
        '/legal/terms': (_) => const Scaffold(body: Text('TERMS_MARKER')),
        '/legal/privacy': (_) => const Scaffold(body: Text('PRIVACY_MARKER')),
      },
    );

void main() {
  for (final size in const [Size(320, 568), Size(320, 640)]) {
    for (final locale in const [Locale('en'), Locale('zh')]) {
      final where =
          '${size.width.toInt()}x${size.height.toInt()} ${locale.languageCode}';
      testWidgets('the sign-in toggle is whole and above the footer at $where',
          (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.reset);

        await t.pumpWidget(_harness(locale));
        await t.pump();

        final l10n = lookupAppLocalizations(locale);
        // Switch to register mode, where the toggle reads "Already have an
        // account? Sign in" - the string the audit measured.
        await t.tap(find.text(l10n.loginNoAccount));
        await t.pumpAndSettle();

        final label = find.text(l10n.loginHaveAccount);
        expect(label, findsOneWidget, reason: 'toggle label missing at $where');
        // Scroll it into view first: the toggle sits after the provider
        // buttons, and the defect is what happens once it is visible.
        await t.scrollUntilVisible(label, 200,
            scrollable: find.byType(Scrollable).first);
        await t.pumpAndSettle();
        final rect = t.getRect(label);

        // One line: the label's height is one line of its own text, not two.
        final widget = t.widget<Text>(label);
        final painter = TextPainter(
          text: TextSpan(text: widget.data, style: widget.style),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(t.element(label)),
        )..layout();
        expect(rect.height, lessThan(painter.height * 1.5),
            reason: 'the toggle is split into more than one line at $where '
                '(label ${rect.height.toStringAsFixed(1)} px, one line '
                '${painter.height.toStringAsFixed(1)} px)');
        expect(widget.data!.contains('\n'), isFalse,
            reason: 'the label still carries a forced line break at $where');

        // Whole: the label is above the footer's fade band, not under it. The
        // band is 18 px tall and sits over the last 18 px of the scroll view.
        final viewport = t.getRect(find.byType(Scrollable).first);
        expect(rect.bottom, lessThanOrEqualTo(viewport.bottom - 18),
            reason: 'the label sits in the footer band at $where: bottom '
                '${rect.bottom.toStringAsFixed(1)} vs band top '
                '${(viewport.bottom - 18).toStringAsFixed(1)}');
      });
    }
  }
}
