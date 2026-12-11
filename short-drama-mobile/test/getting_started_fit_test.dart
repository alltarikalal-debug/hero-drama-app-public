// Item 138: the Get Started screen must fit a 320x568 phone at rest.
//
// After the CTA sizing fix (133) the button is 51 px instead of 35 px, and the
// screen's fixed content grew past its flex-4 area: at 320x568 en the scroll
// view carries 28.8 px, so the legal line (Terms of Service / Privacy Policy)
// sits cut at the fold until the viewer scrolls. The first screen a new viewer
// sees should not open with a clipped legal line.
//
// The assertions are the two things a viewer would notice: nothing to scroll
// at rest, and the legal line entirely inside the viewport.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/getting_started_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

const _sizes = <Size>[Size(320, 568), Size(320, 640), Size(412, 733)];
const _locales = <Locale>[Locale('en'), Locale('zh')];

Future<void> _pump(WidgetTester t, Size size, Locale locale) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MaterialApp(
      theme: AppTheme.lightTheme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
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
    for (final locale in _locales) {
      final where =
          '${size.width.toInt()}x${size.height.toInt()} ${locale.languageCode}';
      testWidgets('Get Started fits without scrolling at $where', (t) async {
        await _pump(t, size, locale);
        // Nothing scrolls at rest. The headline scroll view now exists only as
        // the backstop when even the minimum logo leaves the headline
        // overflowing (ruling, main agent, 10 Dec), so no scroll view at all
        // is the passing state; one that exists must have nothing to scroll.
        final views = find.byType(SingleChildScrollView);
        if (views.evaluate().isNotEmpty) {
          final scrollable = t.state<ScrollableState>(find.descendant(
              of: views, matching: find.byType(Scrollable)));
          expect(scrollable.position.maxScrollExtent, lessThanOrEqualTo(0.5),
              reason: 'the screen scrolls at rest: '
                  '${scrollable.position.maxScrollExtent.toStringAsFixed(1)} px');
        }

        // The legal line is a RichText; it must be wholly on screen.
        final legal = find.byType(RichText).last;
        final r = t.getRect(legal);
        expect(r.top, greaterThanOrEqualTo(-0.5), reason: 'legal line above the screen at $where');
        expect(r.bottom, lessThanOrEqualTo(size.height + 0.5),
            reason: 'legal line cut at the fold at $where: bottom '
                '${r.bottom.toStringAsFixed(1)} vs screen ${size.height}');
      });
    }
  }
}
