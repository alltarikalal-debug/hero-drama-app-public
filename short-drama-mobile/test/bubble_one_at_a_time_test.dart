import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/widgets/bubble_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

SeriesModel _s(String id) =>
    SeriesModel(id: id, slug: id, title: 'Title $id', coverImageUrl: 'https://example.test/$id.jpg');

/// The owner's words, twice over: one bubble at a time. A second spawn while a
/// bubble is still on screen must be refused, so the layer can never show two
/// offers stacked on each other however often the roll fires.
void main() {
  testWidgets('a second bubble is refused while the first is on screen', (t) async {
    BubbleLayer.catalogueOverride = () async => [_s('s1'), _s('s2')];
    BubbleLayer.claimOverride = () async => (coins: 1, balance: 31);
    BubbleLayer.openOverride = (_) {};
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
    final state = key.currentState as dynamic;
    await state.spawn(force: true);
    await t.pump();
    await t.pump(const Duration(milliseconds: 1500));
    expect(_bubbles(), findsOneWidget, reason: 'first bubble landed');

    // A second roll while the first is still up: refused, not stacked.
    final second = await state.spawn(force: true) as bool;
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(second, isFalse, reason: 'the layer refused the second bubble');
    expect(_bubbles(), findsOneWidget, reason: 'still exactly one bubble on screen');
    // Run the whole life of that bubble before the test ends: rise 9 s, then
    // the 5 s offer window, then it is removed. The offer timer is armed by the
    // frame where the rise animation completes, so this has to advance in
    // frame-sized steps. One pump(20 s) does not work: it produces a single
    // frame at the end of the window, the rise completes on that frame, and the
    // offer timer is armed there and is still pending when the tree is disposed.
    // Both earlier CI failures were this, not the behaviour under test.
    for (var i = 0; i < 40 && _bubbles().evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
    expect(_bubbles(), findsNothing, reason: 'the bubble left after its offer window');
  });
}

Finder _bubbles() => find.byWidgetPredicate((w) {
      final k = w.key;
      return k is ValueKey<String> &&
          k.value.startsWith('bubble-') &&
          !k.value.startsWith('bubble-offer-');
    });
