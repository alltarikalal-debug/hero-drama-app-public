// The QA frame knob (QA_BUBBLE_FORCE) is for the visual lane only: it puts one
// bubble on the browsing tab that is up, at a fixed spot and a fixed phase of
// its fall, so the same frame can be shot on every tab.
//
// Run it with the define:
//   flutter test --dart-define=QA_BUBBLE_FORCE=pinned test/bubble_qa_force_test.dart
//   flutter test --dart-define=QA_BUBBLE_FORCE=fall test/bubble_qa_force_test.dart
// Without the define the cases skip: a normal build must not place bubbles.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/core/app_knobs.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/widgets/bubble_layer.dart';

SeriesModel _series(String id) => SeriesModel(
    id: id, slug: id, title: 'Title $id', coverImageUrl: 'c.jpg');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('phase mapping', () {
    expect(AppKnobs.bubbleQaForcePhase,
        AppKnobs.bubbleQaForce == 'fall' ? 0.45 : 1.0);
  });

  for (final width in <double>[320, 412]) {
    testWidgets('a forced bubble keeps out of every zone at ${width.toInt()}',
        (tester) async {
      if (!AppKnobs.bubbleQaForceOn) {
        markTestSkipped('needs --dart-define=QA_BUBBLE_FORCE');
        return;
      }
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1.0;
      SharedPreferences.setMockInitialValues(<String, Object>{});
      BubbleKeepOut.clear();
      // No reserved slot, and the upper band filled with the kind of content a
      // real tab has (cards, a chip row): the forced frame must not hide any of
      // it, exactly like a real spawn.
      final zones = <Rect>[
        Rect.fromLTRB(0, 56, width, 180),
        Rect.fromLTRB(0, 180, width, 300),
        Rect.fromLTRB(0, 300, width, 420),
      ];
      for (var i = 0; i < zones.length; i++) {
        BubbleKeepOut.register('zone$i', () => zones[i]);
      }
      BubbleLayer.catalogueOverride = () async => [_series('s1')];
      BubbleLayer.claimOverride = () async => (coins: 1, balance: 31);
      BubbleLayer.openOverride = (_) {};

      final key = GlobalKey<State<BubbleLayer>>();
      await tester.pumpWidget(MaterialApp(
        home: Stack(children: [
          const SizedBox.expand(),
          BubbleLayer(
              key: key,
              checkEvery: const Duration(hours: 1),
              spawnPercent: 100),
        ]),
      ));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1)); // the 600 ms auto-spawn

      final finder = find.byKey(const ValueKey('bubble-s1'));
      expect(finder, findsOneWidget, reason: 'the knob must place one bubble');
      final rect = tester.getRect(finder);
      for (final z in zones) {
        expect(rect.overlaps(z.inflate(8)), isFalse,
            reason: 'the frame must not hide content: $rect vs $z');
      }
      expect(rect.left, greaterThanOrEqualTo(10));
      expect(rect.right, lessThanOrEqualTo(width - 10));
    });
  }
}
