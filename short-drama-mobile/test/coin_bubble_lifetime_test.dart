// The coin bubble used to have no on-screen life: it fell in and stayed until
// it was collected or until its six-hour drop expired, so a viewer saw the same
// 100-coin bubble hanging in the corner for hours. It now behaves like the
// series bubble: comes down, lands, rests for CoinBubbleConfig.restSeconds,
// then leaves. The drop itself is untouched - it stays collectable in the
// service for the full interval.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/core/coin_bubble_config.dart';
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

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Stack(children: [
        const SizedBox.expand(),
        CoinBubbleLayer(service: svc, checkEvery: const Duration(hours: 1)),
      ]),
    ));
    await tester.pump();
  }

  testWidgets('the coin bubble leaves after its rest window', (tester) async {
    await mount(tester);
    await tester.pump(const Duration(milliseconds: 100));

    // Past the 45 s first-drop delay.
    now = now.add(const Duration(seconds: 46));
    await svc.tick();
    await tester.pump();
    expect(find.byKey(const ValueKey('coin-bubble')), findsOneWidget,
        reason: 'the drop should be on screen');

    // Fall (2.6 s) plus the rest window, then the leave animation.
    await tester.pump(const Duration(seconds: 3));
    expect(find.byKey(const ValueKey('coin-bubble')), findsOneWidget,
        reason: 'resting, still inside its window');
    await tester.pump(Duration(seconds: CoinBubbleConfig.restSeconds + 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('coin-bubble')), findsNothing,
        reason: 'the bubble must go away once its window is over');
    expect(svc.current.value, isNotNull,
        reason: 'the drop stays collectable in the service');
  });

  testWidgets('a later drop shows again', (tester) async {
    await mount(tester);
    await tester.pump(const Duration(milliseconds: 100));
    now = now.add(const Duration(seconds: 46));
    await svc.tick();
    await tester.pump();
    expect(find.byKey(const ValueKey('coin-bubble')), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(Duration(seconds: CoinBubbleConfig.restSeconds + 2));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('coin-bubble')), findsNothing);

    // The next drop is due one interval after the last one.
    now = now.add(const Duration(hours: CoinBubbleConfig.intervalHours + 1));
    await svc.tick();
    await tester.pump();
    expect(find.byKey(const ValueKey('coin-bubble')), findsOneWidget,
        reason: 'a new drop must be drawn even though the last one left');
  });
}
