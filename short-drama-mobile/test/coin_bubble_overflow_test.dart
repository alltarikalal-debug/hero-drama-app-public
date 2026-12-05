// The coin bubble box must stay inside the screen margins. It used to overhang
// the right edge by 36dp at both 320 and 412, because the caption pill was
// wider than the ball and the Column right-aligns its children.
//
// Fix: the pill is clamped to the ball's width with an ellipsis, and the base
// position keeps a sway allowance so the +/-14dp bob never crosses the margin.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/coin_bubble.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/widgets/coin_bubble_layer.dart';

SeriesModel _series(String id) => SeriesModel(
      id: id,
      slug: id,
      title: 'Series $id',
      coverImageUrl: 'https://example.test/$id.jpg',
      totalEpisodes: 20,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  late CoinBubbleService svc;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    BubbleKeepOut.adShowing.value = false;
    now = DateTime(2026, 12, 5, 8, 0);
    svc = CoinBubbleService(
      clock: () => now,
      catalogue: () async => [_series('s1'), _series('s2')],
      rand: math.Random(7),
    );
  });

  for (final width in <double>[320, 412]) {
    for (final scale in <double>[1.0, 2.0]) {
      testWidgets(
          'coin bubble stays inside the margins at ${width.toInt()} x$scale',
          (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
                size: Size(width, 800),
                textScaler: TextScaler.linear(scale)),
            child: Stack(children: [
              const SizedBox.expand(),
              CoinBubbleLayer(
                  service: svc, checkEvery: const Duration(hours: 1)),
            ]),
          ),
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        now = now.add(const Duration(seconds: 46));
        await svc.tick();
        await tester.pump();
        await tester.pump(const Duration(seconds: 3)); // the fall has landed

        final finder = find.byKey(const ValueKey('coin-bubble'));
        expect(finder, findsOneWidget);
        // Walk the bob cycle: the box has to hold at every phase, not just the
        // one frame the pump happened to land on.
        for (var i = 0; i < 21; i++) {
          final rect = tester.getRect(finder);
          expect(rect.right, lessThanOrEqualTo(width - 14 + 0.5),
              reason: 'crossed the right margin: $rect at ${width.toInt()}');
          expect(rect.left, greaterThanOrEqualTo(10),
              reason: 'crossed the left margin: $rect');
          expect(rect.width, lessThanOrEqualTo(108.5),
              reason: 'the box is wider than the ball: $rect');
          await tester.pump(const Duration(milliseconds: 200));
        }
      });
    }
  }
}
