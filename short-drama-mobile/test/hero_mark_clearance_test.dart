// Defect 128: on the featured hero card at 320 en the two-line title sat 2.9px
// below the poster mark's box, which reads as a collision. The earlier 10.6px
// was the Text box, not the glyph: 7.7px of it was leading above the cap.
//
// The mark is now sized from the card (0.17 of its height, 22-34dp), which puts
// 24dp at 320 and 31dp at 412. This pins the clearance in all four combos at a
// Text-box gap of at least 18px, which is 10px of visible air after that leading
// at the 320 English title's size. The rendered 320 en frame was looked at:
// /downloads/hero128_320_en.png.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/widgets/featured_hero_card.dart';

void main() {
  for (final w in const [320.0, 412.0]) {
    for (final lang in const ['zh', 'en']) {
      testWidgets('the mark clears the title on the banner at $w $lang',
          (t) async {
        t.view.physicalSize = Size(w, w * 1.7);
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final series = SeriesModel(
            id: 'h1',
            slug: 'h1',
            title: lang == 'zh'
                ? '我带着狼王双胞胎回来了'
                : 'I Returned with the Wolf King Twins',
            totalEpisodes: 60,
            coverImageUrl: 'asset:assets/posters/p0001.jpg');
        await t.pumpWidget(Sizer(
          builder: (_, __, ___) => MaterialApp(
            locale: Locale(lang),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: FeaturedHeroCard(series: series)),
          ),
        ));
        await t.pump(const Duration(milliseconds: 100));

        final logo = t.getRect(find.byKey(const ValueKey('poster-logo')));
        final title = t.getRect(find.text(series.title));
        final gap = title.top - logo.bottom;
        expect(logo.width, inInclusiveRange(22.0, 34.0));
        expect(gap, greaterThanOrEqualTo(18.0),
            reason: 'mark bottom ${logo.bottom} to title top ${title.top} at $w $lang');
      });
    }
  }
}
