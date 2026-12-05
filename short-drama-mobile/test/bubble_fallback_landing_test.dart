// muse/bubble-anywhere: a poster bubble must land on a browsing screen that
// reserves no landing slot, and it must never land inside a keep-out zone, the
// header band or the tab bar. Before this change the layer refused whenever no
// screen had reserved a home (BubbleLandingSlot), which is every screen in
// Classic mode - so Classic got no bubbles at all.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/widgets/bubble_layer.dart';

SeriesModel _series(String id) => SeriesModel(
    id: id, slug: id, title: 'Title $id', coverImageUrl: 'c.jpg');

/// The band a bubble may use: below the header, above the tab bar.
const double kHeaderBand = 56.0;

Future<GlobalKey<State<BubbleLayer>>> _mount(
  WidgetTester tester, {
  Widget? slot,
}) async {
  final chars = CharacterService();
  await chars.ready;
  final key = GlobalKey<State<BubbleLayer>>();
  await tester.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
    value: chars,
    child: MaterialApp(
      home: Stack(children: [
        if (slot != null) slot,
        BubbleLayer(
          key: key,
          checkEvery: const Duration(hours: 1),
          spawnPercent: 100,
        ),
      ]),
    ),
  ));
  await tester.pump();
  return key;
}

Future<bool> _spawn(WidgetTester tester, GlobalKey<State<BubbleLayer>> key) async {
  final started = await (key.currentState as dynamic).spawn(force: true) as bool;
  await tester.pump();
  await tester.pump(const Duration(seconds: 2)); // the fall is 1.8 s
  return started;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    BubbleKeepOut.clear();
    BubbleLayer.catalogueOverride = () async => [_series('s1')];
    BubbleLayer.claimOverride = () async => (coins: 1, balance: 31);
    BubbleLayer.openOverride = (_) {};
  });

  testWidgets('a bubble lands with no reserved slot, clear of the keep-outs',
      (tester) async {
    final chars = CharacterService();
    await chars.ready;
    expect(chars.isClassic, isTrue, reason: 'this is the Classic-mode case');
    // One zone over the upper part of the band; the rest is empty screen.
    const zone = Rect.fromLTWH(0, 40, 800, 160);
    BubbleKeepOut.register('test-zone', () => zone);

    final key = await _mount(tester);
    expect(await _spawn(tester, key), isTrue,
        reason: 'no screen reserved a slot, the layer must compute one');

    final finder = find.byKey(const ValueKey('bubble-s1'));
    expect(finder, findsOneWidget);
    final rect = tester.getRect(finder);
    expect(rect.overlaps(zone.inflate(8)), isFalse,
        reason: 'landed on a keep-out zone: $rect vs $zone');
    expect(rect.top, greaterThanOrEqualTo(kHeaderBand),
        reason: 'landed in the header band: $rect');
    expect(rect.bottom, lessThanOrEqualTo(600 * 0.62),
        reason: 'landed on the tab bar: $rect');
  });

  testWidgets('a reserved slot is still preferred when a screen provides one',
      (tester) async {
    const slotRect = Rect.fromLTWH(100, 200, 200, 200);
    final key = await _mount(
      tester,
      slot: const Positioned(
        top: 200,
        left: 100,
        width: 200,
        height: 200,
        child: BubbleLandingSlot(child: SizedBox.expand()),
      ),
    );
    expect(await _spawn(tester, key), isTrue);

    final rect = tester.getRect(find.byKey(const ValueKey('bubble-s1')));
    expect(slotRect.contains(rect.center), isTrue,
        reason: 'a reserved home must win over a computed spot: $rect');
  });

  testWidgets('a covered upper band moves the bubble lower, not onto content',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    // A screen like Home: cards and a chip row fill the upper band.
    final zones = <Rect>[
      const Rect.fromLTRB(0, 56, 320, 180),
      const Rect.fromLTRB(0, 180, 320, 300),
      const Rect.fromLTRB(0, 300, 320, 420),
    ];
    for (var i = 0; i < zones.length; i++) {
      BubbleKeepOut.register('zone$i', () => zones[i]);
    }
    final key = await _mount(tester);
    expect(await _spawn(tester, key), isTrue,
        reason: 'a clean spot exists lower down');
    final rect = tester.getRect(find.byKey(const ValueKey('bubble-s1')));
    for (final z in zones) {
      expect(rect.overlaps(z.inflate(8)), isFalse,
          reason: 'landed on content: $rect vs $z');
    }
    expect(rect.top, greaterThan(800 * 0.62 - 1),
        reason: 'it should have moved below the covered band: $rect');
    expect(rect.left, greaterThanOrEqualTo(10));
    expect(rect.right, lessThanOrEqualTo(320 - 10));
  });

  testWidgets('no bubble when every spot in the band is covered', (tester) async {
    BubbleKeepOut.register('wall', () => const Rect.fromLTRB(0, 40, 800, 400));
    final key = await _mount(tester);
    expect(await _spawn(tester, key), isFalse,
        reason: 'refusing beats covering what the viewer is reading');
    expect(find.byKey(const ValueKey('bubble-s1')), findsNothing);
  });

  testWidgets('the computed spot keeps clear of a zone that appears later',
      (tester) async {
    // A zone that only starts reporting a rect after the bubble landed, the way
    // a scrolled card does. The sweep must remove the bubble, not leave it on
    // top of the card.
    Rect? zone;
    BubbleKeepOut.register('late-zone', () => zone);
    final key = await _mount(tester);
    expect(await _spawn(tester, key), isTrue);
    final rect = tester.getRect(find.byKey(const ValueKey('bubble-s1')));
    zone = rect.inflate(4);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('bubble-s1')), findsNothing,
        reason: 'a bubble that ends up over a keep-out leaves');
  });
}
