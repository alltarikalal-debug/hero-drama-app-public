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
    expect(BubbleLayer.sizeFor(const Size(320, 640)), closeTo(70.4, 0.01));
    expect(BubbleLayer.sizeFor(const Size(411, 866)), 80);
    expect(BubbleLayer.sizeFor(const Size(200, 400)), 56);
    // the cap leaves room for the edge margins
    final s = BubbleLayer.sizeFor(const Size(320, 640));
    expect(s + BubbleLayer.kEdgeMargin * 2, lessThan(320));
  });

  // Owner-visible rule (2026-12-03): with no bubble on screen the feature must
  // be able to fire. A screen where every lane is covered yields the least
  // covered lane instead of refusing forever; the spawn log says ok_yielded.
  testWidgets('a fully covered screen yields a lane instead of never firing',
      (t) async {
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
    expect(started, true, reason: 'a covered screen still gets its bubble');
    expect(find.byKey(const ValueKey('bubble-s1')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a clear screen still gets its bubble', (t) async {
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
    await t.pump(const Duration(milliseconds: 1200));
    expect(started, true);
    expect(find.byKey(const ValueKey('bubble-s1')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
