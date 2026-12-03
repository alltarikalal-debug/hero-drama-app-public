import 'package:drama_now/core/app_navigator.dart';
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

  testWidgets('bubbles leave the moment a full-screen route covers the tabs',
      (t) async {
    BubbleLayer.catalogueOverride = () async => [_s('s9', 'https://example.test/c.jpg')];
    final key = GlobalKey<State<BubbleLayer>>();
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
    // On a browsing tab (unknown route reads as browsing) a bubble lands.
    currentRouteName = '/home';
    currentRoute.value = '/home';
    await (key.currentState as dynamic).spawn(force: true);
    await t.pump();
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.byKey(const ValueKey('bubble-s9')), findsOneWidget);
    // The first-run picker (or any non-browsing route) pushes above: the
    // bubble must go now, not on the next spawn tick.
    currentRouteName = 'interest_picker';
    currentRoute.value = 'interest_picker';
    await t.pump();
    await t.pump();
    expect(find.byKey(const ValueKey('bubble-s9')), findsNothing);
    currentRouteName = '/home';
    currentRoute.value = '/home';
  });

  testWidgets('a settled bubble leaves when its landing slot goes away',
      (t) async {
    // The CATEGORIES still: the bubble settled in Home's reserved banner
    // slot, the viewer switched tabs, the slot's rect stopped counting
    // (BubbleTabScope), and the bubble hung over the genre grid. No slot,
    // no bubble - also after landing.
    BubbleLayer.catalogueOverride =
        () async => [_s('s7', 'https://example.test/a.jpg')];
    BubbleLayer.claimOverride = () async => (coins: 1, balance: 31);
    final key = GlobalKey<State<BubbleLayer>>();
    Widget host(bool withSlot) => MaterialApp(
            home: Stack(children: [
          if (withSlot)
            const Positioned(
                top: 100,
                left: 0,
                right: 0,
                height: 300,
                child: BubbleLandingSlot(child: SizedBox.expand())),
          BubbleLayer(
              key: key,
              checkEvery: const Duration(hours: 1),
              spawnPercent: 100)
        ]));
    await t.pumpWidget(host(true));
    currentRouteName = '/home';
    currentRoute.value = '/home';
    await (key.currentState as dynamic).spawn(force: true);
    await t.pump();
    await t.pump(const Duration(seconds: 10)); // settle
    expect(find.byKey(const ValueKey('bubble-s7')), findsOneWidget);
    // Tab switch: the slot's screen is gone, the bubble must go with it.
    await t.pumpWidget(host(false));
    await t.pump();
    await t.pump();
    expect(find.byKey(const ValueKey('bubble-s7')), findsNothing);
    // Flush the settled-offer timer the settle path armed.
    await t.pump(const Duration(seconds: 6));
  });
}
