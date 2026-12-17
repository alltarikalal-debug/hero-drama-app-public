import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/widgets/bubble_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

SeriesModel _s(String id, String url) => SeriesModel(
    id: id, slug: id, title: 'Title $id', coverImageUrl: url);

void main() {
  testWidgets('bubble uses the live catalogue poster, pays a coin, offers the series',
      (t) async {
    var cover = 'https://example.test/a.jpg';
    var coins = 0;
    SeriesModel? opened;
    BubbleLayer.catalogueOverride = () async => [_s('s1', cover)];
    BubbleLayer.claimOverride = () async {
      coins++;
      return (coins: 1, balance: 30 + coins);
    };
    BubbleLayer.openOverride = (s) => opened = s;
    final key = GlobalKey<State<BubbleLayer>>();
    // A bubble only lands where a screen reserves a home for it, so the test
    // screen reserves one (Home's decorative banner does the same).
    await t.pumpWidget(MaterialApp(
        home: Stack(children: [
      Positioned(
          top: 100,
          left: 0,
          right: 0,
          height: 300,
          child: BubbleLandingSlot(child: SizedBox.expand())),
      BubbleLayer(key: key, checkEvery: const Duration(hours: 1), spawnPercent: 100)
    ])));
    // spawn one
    await (key.currentState as dynamic).spawn(force: true);
    await t.pump();
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.byKey(const ValueKey('bubble-s1')), findsOneWidget);
    // the poster URL shown is the catalogue's current one (not a copy)
    expect(
        find.byWidgetPredicate((w) =>
            w.runtimeType.toString() == 'TileImage' &&
            (w as dynamic).imageUrl == cover),
        findsOneWidget);
    await t.tap(find.byKey(const ValueKey('bubble-s1')));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 1000));
    expect(coins, 1);
    expect(find.byKey(const ValueKey('bubble-offer-s1')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('bubble-offer-s1')));
    expect(opened?.id, 's1');
    await t.pump(const Duration(seconds: 6));

    // change the poster in the catalogue: the next bubble shows the new one
    cover = 'https://example.test/b.jpg';
    (key.currentState as dynamic).debugForgetCatalogue();
    await (key.currentState as dynamic).spawn(force: true);
    await t.pump();
    await t.pump(const Duration(milliseconds: 1500));
    expect(
        find.byWidgetPredicate((w) =>
            w.runtimeType.toString() == 'TileImage' &&
            (w as dynamic).imageUrl == cover),
        findsOneWidget);
    await t.pumpWidget(const SizedBox());
    BubbleLayer.catalogueOverride = null;
    BubbleLayer.claimOverride = null;
    BubbleLayer.openOverride = null;
  });
}
