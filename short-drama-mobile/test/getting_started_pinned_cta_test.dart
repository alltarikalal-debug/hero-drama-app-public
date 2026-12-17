// The opening screen's way forward must be on screen at every text scale.
//
// Ruling (main agent, 10 Dec, after the 2.0x before frame): at 2.0x the Get
// Started pill and the legal line sat entirely below the fold - measured at
// 360x800 en as headline 488.5..873.5, button 885.5..952.5, legal
// 960.5..1014.5 against an 800 px viewport, a 223 px overflow - and "it
// scrolls" is not an answer for the one screen whose only job is to get
// someone moving. The pill and the legal line are pinned to the bottom of the
// viewport; the headline takes what is left and scrolls inside it.
//
// So this asserts what a viewer needs: at 2.0x, on the two shortest viewports
// in use, in both languages, the button and the legal line are wholly inside
// the viewport without scrolling. It fails on the old tree with the numbers
// above.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/getting_started_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _sizes = <Size>[Size(320, 568), Size(360, 800)];
const _locales = <Locale>[Locale('en'), Locale('zh')];
const _scales = <double>[1.0, 2.0];

Future<void> _pump(WidgetTester t, Size size, double scale, Locale locale) async {
  await t.runAsync(loadRenderFonts);
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MaterialApp(
      theme: AppTheme.darkTheme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: const GettingStartedScreen(),
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
    t.takeException();
  }
}

void main() {
  for (final size in _sizes) {
    for (final scale in _scales) {
      for (final locale in _locales) {
        final where = '${size.width.toInt()}x${size.height.toInt()} '
            '${scale}x ${locale.languageCode}';
        testWidgets('the way forward is on screen at $where', (t) async {
          await _pump(t, size, scale, locale);
          final screen = Offset.zero & size;
          final button = t.getRect(find.byKey(const ValueKey('get_started')));
          final legal = t.getRect(find.byType(RichText).last);
          expect(button.top, greaterThanOrEqualTo(screen.top - 0.5),
              reason: 'the Get Started pill starts above the viewport at '
                  '$where: ${button.top.toStringAsFixed(1)}');
          expect(button.bottom, lessThanOrEqualTo(screen.bottom + 0.5),
              reason: 'the Get Started pill ends below the viewport at $where: '
                  '${button.bottom.toStringAsFixed(1)} against '
                  '${size.height.toStringAsFixed(1)}');
          expect(legal.top, greaterThanOrEqualTo(screen.top - 0.5),
              reason: 'the legal line starts above the viewport at $where: '
                  '${legal.top.toStringAsFixed(1)}');
          expect(legal.bottom, lessThanOrEqualTo(screen.bottom + 0.5),
              reason: 'the legal line ends below the viewport at $where: '
                  '${legal.bottom.toStringAsFixed(1)} against '
                  '${size.height.toStringAsFixed(1)}');
          // The headline lands whole above the pill: the logo is the elastic
          // element (ruling, main agent, 10 Dec), so the sentence is never cut.
          final head = t.getRect(find.text(
              lookupAppLocalizations(locale).gettingStartedHeadline));
          expect(head.bottom, lessThanOrEqualTo(button.top + 0.5),
              reason: 'the headline runs under the pill at $where: '
                  '${head.bottom.toStringAsFixed(1)} vs pill top '
                  '${button.top.toStringAsFixed(1)}');
          expect(head.top, greaterThanOrEqualTo(screen.top - 0.5),
              reason: 'the headline starts above the viewport at $where');
          // The logo gives up height, never below the named floor of 64 dp.
          final logo = t.getRect(find.byWidgetPredicate((w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName ==
                  'assets/images/hero_logo.png'));
          expect(logo.height, greaterThanOrEqualTo(64 - 0.5),
              reason: 'the logo is ${logo.height.toStringAsFixed(1)} dp at '
                  '$where, under its 64 dp floor');
          expect(button.height, greaterThanOrEqualTo(44),
              reason: 'the pill is only ${button.height.toStringAsFixed(1)} dp '
                  'tall at $where');
        });
      }
    }
  }
}
