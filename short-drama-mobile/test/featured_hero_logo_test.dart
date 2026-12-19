// The owner's rule: the HERO DRAMA mark shows on every place a poster appears,
// and the app draws it as an overlay, never baked into the art. The featured
// banner is the largest poster on the home screen and the one surface that had
// no mark at all, so this test pins it there.
//
// It asserts presence and that the mark is a sibling of the art rather than a
// child of the drifting Transform: a logo riding that layer would swim and grow
// with the breath. Geometry against the title and CTA is checked by looking at
// the rendered frames, not here - a rect assertion would pass on a frame that
// looks wrong.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/widgets/featured_hero_card.dart';

void main() {
  testWidgets('the featured banner draws the poster mark', (t) async {
    t.view.physicalSize = const Size(320, 544);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);

    final series = SeriesModel(
        id: 'h1', slug: 'h1', title: 'I Returned with the Wolf King Twins',
        totalEpisodes: 60, coverImageUrl: 'asset:assets/posters/p0001.jpg');

    await t.pumpWidget(Sizer(
      builder: (_, __, ___) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FeaturedHeroCard(series: series)),
      ),
    ));
    await t.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const ValueKey('poster-logo')), findsOneWidget,
        reason: 'the featured banner is a poster surface and must carry the mark');

    // The mark is not inside the animated art layer.
    final logoTransformAncestors = find
        .ancestor(
            of: find.byKey(const ValueKey('poster-logo')),
            matching: find.byType(Transform))
        .evaluate()
        .length;
    expect(logoTransformAncestors, 0,
        reason: 'the mark must sit on the card, not on the drifting art');
  });
}
