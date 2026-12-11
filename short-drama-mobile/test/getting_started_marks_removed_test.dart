// The first screen carries no decorative marks. This file replaces the old
// ornament guard, which pinned the six positioned marks (x, circle, x, dash,
// circle, x) inside the art area.
//
// Ruling (main agent, 10 Dec, on the first-run palette): "the whole first-run
// flow goes dark and reads the app theme, and the orphaned marks come out."
// The marks were colour-painted decoration on a hardcoded light screen; with
// the screen reading the theme they were orphans, and the ruling deletes them
// rather than re-tinting them. So the geometry this file used to pin is gone,
// and what is worth pinning now is that the art area holds the logo and
// nothing else: a positioned mark coming back is the regression.
//
// Fails on 43d3595b (six positioned marks in the art Stack) and passes after
// the removal.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/getting_started_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

Future<void> _pump(WidgetTester t, Size size, double scale, Locale locale) async {
  await t.runAsync(loadRenderFonts);
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const GettingStartedScreen(),
      ),
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
    t.takeException();
  }
}

/// The logo asset the art area shows.
Finder _logo() => find.byWidgetPredicate((w) =>
    w is Image &&
    w.image is AssetImage &&
    (w.image as AssetImage).assetName == 'assets/images/hero_logo.png');

void main() {
  for (final size in const [Size(320, 568), Size(320, 640)]) {
    for (final scale in const [1.0, 2.0]) {
      for (final locale in const [Locale('en'), Locale('zh')]) {
        final where = '${size.width.toInt()}x${size.height.toInt()} '
            '${scale == 1.0 ? '100%' : '200%'} ${locale.languageCode}';
        testWidgets('the art area holds the logo and no positioned marks at $where',
            (t) async {
          await _pump(t, size, scale, locale);
          expect(_logo(), findsOneWidget, reason: 'the app mark is on screen');
          final marks = find.descendant(
              of: find.byType(GettingStartedScreen),
              matching: find.byType(Positioned));
          expect(marks, findsNothing,
              reason: 'the ruling removed the decorative marks; '
                  '${marks.evaluate().length} positioned mark(s) are back at $where');
          expect(find.text('×'), findsNothing,
              reason: 'the decorative x is back at $where');
        });
      }
    }
  }
}
