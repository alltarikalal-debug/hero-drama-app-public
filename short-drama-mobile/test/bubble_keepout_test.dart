import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/widgets/bubble_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

SeriesModel _s(String id) => SeriesModel(
    id: id, slug: id, title: 'Title $id', coverImageUrl: 'https://x.test/a.jpg');

void main() {
  setUp(() {
    BubbleKeepOut.clear();
    BubbleLayer.refusedNoSpot = 0;
    BubbleLayer.lastRefusalReason = '';
    BubbleLayer.catalogueOverride = () async => [_s('s1')];
    BubbleLayer.claimOverride = () async => (coins: 0, balance: 0);
  });

  tearDown(() {
    BubbleKeepOut.clear();
    BubbleLayer.catalogueOverride = null;
    BubbleLayer.claimOverride = null;
    BubbleLayer.openOverride = null;
  });

  test('the size cap holds at 320 wide and never leaves the safe band', () {
    expect(BubbleLayer.sizeFor(const Size(320, 640)), closeTo(86.4, 0.01));
    expect(BubbleLayer.sizeFor(const Size(411, 866)), 104);
    expect(BubbleLayer.sizeFor(const Size(200, 400)), 76);
    // the cap leaves room for the edge margins
    final s = BubbleLayer.sizeFor(const Size(320, 640));
    expect(s + BubbleLayer.kEdgeMargin * 2, lessThan(320));
  });

  // Owner-visible rule (2026-12-03): a bubble that has nowhere clean to land
  // waits instead of covering a CTA, a line of text or a card.
  testWidgets('a fully covered screen gets no bubble and logs why', (t) async {
    final key = GlobalKey<State<BubbleLayer>>();
    await t.pumpWidget(MaterialApp(
        home: Stack(children: [
      const Positioned.fill(
          child: BubbleKeepOutZone(child: SizedBox.expand())),
      BubbleLayer(
          key: key,
          checkEvery: const Duration(hours: 1),
          spawnPercent: 100),
    ])));
    await t.pump();
    final started = await (key.currentState as dynamic).spawn(force: true);
    await t.pump();
    expect(started, false, reason: 'nowhere clean to land, so it waits');
    expect(find.byKey(const ValueKey('bubble-s1')), findsNothing);
    // The refusal is silent in the UI, so it is counted and named here.
    expect(BubbleLayer.refusedNoSpot, 1);
    expect(BubbleLayer.lastRefusalReason, 'skip_no_free_spot');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('no bubble spawns or draws while a full-screen ad is up',
      (t) async {
    BubbleKeepOut.adShowing.value = true;
    addTearDown(() => BubbleKeepOut.adShowing.value = false);
    final key = GlobalKey<State<BubbleLayer>>();
    await t.pumpWidget(MaterialApp(
        home: Stack(children: [
      BubbleLayer(
          key: key,
          checkEvery: const Duration(hours: 1),
          spawnPercent: 100),
    ])));
    await t.pump();
    final started = await (key.currentState as dynamic).spawn(force: true);
    await t.pump();
    expect(started, false);
    expect(find.byKey(const ValueKey('bubble-s1')), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a screen that reserves a home still gets its bubble', (t) async {
    final key = GlobalKey<State<BubbleLayer>>();
    await t.pumpWidget(MaterialApp(
        home: Stack(children: [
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
    ])));
    await t.pump();
    final started = await (key.currentState as dynamic).spawn(force: true);
    await t.pump();
    await t.pump(const Duration(milliseconds: 1200));
    expect(started, true);
    expect(find.byKey(const ValueKey('bubble-s1')), findsOneWidget);
    // A reserved home must never be refused for want of a spot.
    expect(BubbleLayer.refusedNoSpot, 0);
    await t.pumpWidget(const SizedBox());
  });
}
