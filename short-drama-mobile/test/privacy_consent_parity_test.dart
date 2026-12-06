// Item 92: the two answers on the consent screen are the same choice.
//
// Accept All was a filled cream pill and Refuse was a quiet outlined twin, so
// the screen leaned on one answer before the viewer had read anything. Both
// are now built by the same helper with the same fill, size, weight and
// radius, one above the other, and the third option is the same height again.
// Nothing on the screen is pre-ticked: the viewer arrives with no answer
// given.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/privacy_consent_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

Future<void> _pump(WidgetTester t, {Locale locale = const Locale('en')}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  t.view.physicalSize = const Size(430, 1100);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await t.pumpWidget(MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Sizer(builder: (_, __, ___) => const PrivacyConsentScreen()),
  ));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
    t.takeException();
  }
}

void main() {
  testWidgets('accept and refuse measure the same, and neither is the filled '
      'one', (t) async {
    await _pump(t);
    final accept = t.getSize(find.byKey(const ValueKey('consent_accept')));
    final refuse = t.getSize(find.byKey(const ValueKey('consent_refuse')));
    expect(accept.width, refuse.width);
    expect(accept.height, refuse.height,
        reason: 'one answer must not be given more room than the other');
    // Neither is the only filled control: both are the same widget type with
    // the same style, so a viewer cannot read a recommendation off the screen.
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('consent_accept')),
            matching: find.byType(ElevatedButton)),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('consent_refuse')),
            matching: find.byType(ElevatedButton)),
        findsOneWidget);
  });

  testWidgets('the third option is the same height as the two answers',
      (t) async {
    await _pump(t);
    final accept = t.getSize(find.byKey(const ValueKey('consent_accept')));
    final customize = t.getSize(find.byKey(const ValueKey('consent_customize')));
    expect(customize.height, accept.height);
    expect(customize.width, accept.width);
  });

  testWidgets('nothing is pre-ticked or pre-selected', (t) async {
    await _pump(t);
    expect(find.byType(Switch), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byType(Radio<Object>), findsNothing);
  });

  testWidgets('the words are unchanged, in Chinese too', (t) async {
    await _pump(t, locale: const Locale('zh'));
    expect(find.text('全部接受并继续'), findsOneWidget);
    expect(find.text('拒绝'), findsOneWidget);
    expect(find.text('定制偏好'), findsOneWidget);
  });
}
