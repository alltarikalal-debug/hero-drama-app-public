// The onboarding first page: the copy is whole, the CTA is on screen, and the
// hero gives up the room to make that true.
//
// At 320 zh 200% the description ran to 535.0 while the pinned CTA started at
// 494.0, so the pill sliced its last line. The page is now a fixed-height
// column in which the copy is laid out at its natural height first and the
// hero takes the rest, down to a 96 dp floor - the floor is the only constant.
// onboarding_last_page_fit_test still holds the CTA's own guarantee; this file
// holds the copy's.
//
// The 96 dp hero floor has never been reached on any surface measured here, so
// it is a constant no mount has tested: if it ever bites it will bite on a
// device this file does not mount. Said plainly rather than left looking
// measured.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/variants/onboarding_variants.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

void main() {
  setUpAll(loadRenderFonts);

  const sizes = <Size>[Size(320, 568), Size(412, 915)];
  const scales = <double>[1.0, 1.5, 2.0];

  for (final size in sizes) {
    for (final scale in scales) {
      testWidgets('${size.width.toInt()}x${size.height.toInt()} zh ${scale}x: '
          'copy whole, CTA on screen', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.reset);
        await t.pumpWidget(Sizer(
          builder: (_, __, ___) => MediaQuery(
            data: MediaQueryData(
                size: size, textScaler: TextScaler.linear(scale)),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: const Locale('zh'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const Onboarding1Scaffold(),
            ),
          ),
        ));
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 200));
        }
        expect(t.takeException(), isNull);

        final l10n = lookupAppLocalizations(const Locale('zh'));
        final expected = <String>[
          l10n.onboardingPageWelcomeDesc,
          l10n.onboardingPageBiteSizedDesc,
          l10n.onboardingPageNeverMissDesc,
          l10n.onboardingPageEarnDesc,
        ];
        // All four pages, not only the first: page 1 being the tallest is
        // reasoning, and reasoning is what has been wrong all night. The check
        // is general - no paragraph may share pixels with the CTA label - and
        // each page has to be showing its own copy, or the loop could pass by
        // measuring page 1 four times.
        for (var page = 0; page < 4; page++) {
          expect(find.text(expected[page]), findsOneWidget,
              reason: 'page $page is not showing its own copy: expected '
                  '"${expected[page]}"');
          // The last page's button says "Get Started", not "Next".
          final cta = page < 3 ? l10n.playerNext : l10n.continueButton;
          final label = t.getRect(find.text(cta).first);
          expect(label.bottom, lessThanOrEqualTo(size.height + 0.5),
              reason: 'page $page: the CTA label is off the bottom: '
                  '${label.bottom.toStringAsFixed(1)} on ${size.height}');
          expect(label.top, greaterThanOrEqualTo(-0.5));
          for (final e in find.byType(Text).evaluate()) {
            final w = e.widget as Text;
            if (w.data == null || w.data == cta) continue;
            final r = t.getRect(find.byWidget(w));
            expect(r.overlaps(label), isFalse,
                reason: 'page $page: "${w.data}" '
                    '(${r.top.toStringAsFixed(1)}..${r.bottom.toStringAsFixed(1)}) '
                    'shares pixels with the CTA label '
                    '(${label.top.toStringAsFixed(1)}..'
                    '${label.bottom.toStringAsFixed(1)})');
          }
          if (page < 3) {
            await t.tap(find.text(cta).first);
            // Fixed pumps, not pumpAndSettle: the page indicator animates on
            // and off, so settling never settles.
            for (var i = 0; i < 5; i++) {
              await t.pump(const Duration(milliseconds: 150));
            }
          }
        }
      });
    }
  }
}
