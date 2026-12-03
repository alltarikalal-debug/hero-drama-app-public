import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/image_ads.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/widgets/bubble_layer.dart';
import 'package:drama_now/widgets/image_ad_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

SeriesModel _s(String id) => SeriesModel(
    id: id, slug: id, title: 'Title $id', coverImageUrl: 'https://x.test/a.jpg');

void main() {
  setUp(() {
    BubbleKeepOut.clear();
    BubbleKeepOut.adShowing.value = false;
    BubbleLayer.catalogueOverride = () async => [_s('s1')];
    BubbleLayer.claimOverride = () async => (coins: 0, balance: 0);
  });

  tearDown(() {
    BubbleKeepOut.clear();
    BubbleKeepOut.adShowing.value = false;
    BubbleLayer.catalogueOverride = null;
    BubbleLayer.claimOverride = null;
  });

  // Owner-visible rule: a bubble must never sit on an ad. Opening the image ad
  // has to remove a bubble that is already on screen, not just block new ones.
  testWidgets('opening the image ad removes a bubble already on screen',
      (t) async {
    final key = GlobalKey<State<BubbleLayer>>();
    late BuildContext pageCtx;
    await t.pumpWidget(MaterialApp(
      home: Builder(builder: (ctx) {
        pageCtx = ctx;
        return Stack(children: [
      Positioned(
          top: 100,
          left: 0,
          right: 0,
          height: 300,
          child: BubbleLandingSlot(child: SizedBox.expand())),
          BubbleLayer(
              key: key,
              checkEvery: const Duration(hours: 1),
              spawnPercent: 100),
        ]);
      }),
    ));
    await t.pump();
    await (key.currentState as dynamic).spawn(force: true);
    await t.pump();
    expect(find.byKey(const ValueKey('bubble-s1')), findsOneWidget);

    final shown = ImageAdOverlay.show(
        pageCtx,
        const ImageAd(id: 'ad1', imageUrl: 'https://x.test/ad.jpg', skipSeconds: 0));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(BubbleKeepOut.adShowing.value, isTrue,
        reason: 'the ad overlay must raise the ad flag');
    expect(find.byKey(const ValueKey('bubble-s1')), findsNothing,
        reason: 'a bubble must not be drawn over the ad');

    // Close it and the flag goes back down.
    final close = find.byKey(const ValueKey('image_ad_close'));
    if (close.evaluate().isNotEmpty) {
      await t.tap(close.first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(BubbleKeepOut.adShowing.value, isFalse);
    unawaited(shown);
    await t.pumpWidget(const SizedBox());
  });
}

void unawaited(Future<void> f) {}
