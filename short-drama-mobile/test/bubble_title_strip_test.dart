// The bubble's title strip is two lines now, in a fixed two-line box, and the
// ball must not move between a long title, a short one and a Chinese one, at
// 320 and 412 logical pixels wide. The ball itself is unchanged: 27% of the
// width clamped to 76-104.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/widgets/bubble_layer.dart';

const _titles = <String, String>{
  'long': 'The CEO\'s Secret Bride Returns After Five Years',
  'short': 'Love',
  'chinese': '岁岁安安，人间清欢第二季',
};

SeriesModel _series(String id, String title) => SeriesModel(
    id: id, slug: id, title: title, coverImageUrl: 'c.jpg');

Future<Rect> _bubbleRect(
    WidgetTester tester, double width, String title) async {
  // Unmount the previous tree first: pumping a same-shaped tree reuses the
  // landing slot's State, so initState would not run again and the slot would
  // stay unregistered after the clear below.
  await tester.pumpWidget(const SizedBox());
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1.0;
  SharedPreferences.setMockInitialValues(<String, Object>{});
  BubbleKeepOut.clear();
  BubbleLayer.catalogueOverride = () async => [_series('s1', title)];
  BubbleLayer.claimOverride = () async => (coins: 1, balance: 31);
  BubbleLayer.openOverride = (_) {};

  final chars = CharacterService();
  await chars.ready;
  final key = GlobalKey<State<BubbleLayer>>();
  await tester.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
    value: chars,
    child: MaterialApp(
      home: Stack(children: [
        const Positioned(
          top: 200,
          left: 0,
          right: 0,
          height: 300,
          child: BubbleLandingSlot(child: SizedBox.expand()),
        ),
        BubbleLayer(
            key: key,
            checkEvery: const Duration(hours: 1),
            spawnPercent: 100),
      ]),
    ),
  ));
  await tester.pump();
  await (key.currentState as dynamic).spawn(force: true);
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
  return tester.getRect(find.byKey(const ValueKey('bubble-s1')));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final width in <double>[320, 412]) {
    testWidgets('ball does not move between titles at ${width.toInt()}',
        (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final long = await _bubbleRect(tester, width, _titles['long']!);
      final short = await _bubbleRect(tester, width, _titles['short']!);
      final zh = await _bubbleRect(tester, width, _titles['chinese']!);

      // The ball may sway a few pixels sideways (the layer's resting drift);
      // what must not move is its height, its size and its landing spot.
      for (final other in <Rect>[short, zh]) {
        expect(other.top, closeTo(long.top, 0.01),
            reason: 'the ball must not move up or down');
        expect(other.width, closeTo(long.width, 0.01),
            reason: 'the ball must not resize');
        expect(other.height, closeTo(long.height, 0.01),
            reason: 'the strip must not resize');
        // The resting drift is +/-3 either side of the landing spot, so two
        // runs can sit up to 6 apart sideways and no further.
        expect((other.left - long.left).abs(), lessThanOrEqualTo(6.5),
            reason: 'only the resting sway may differ sideways');
      }

      final expected = BubbleLayer.sizeFor(Size(width, 800));
      expect(long.width, closeTo(expected, 0.01),
          reason: 'ball diameter unchanged');
      expect(long.height, closeTo(expected + BubbleLayer.kLabelHeight, 0.01),
          reason: 'the strip is a fixed two-line box');
    });
  }

  testWidgets('the strip is two lines with an ellipsis', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _bubbleRect(tester, 320, _titles['long']!);
    final text = tester.widget<Text>(find.text(_titles['long']!));
    expect(text.maxLines, 2);
    expect(text.overflow, TextOverflow.ellipsis);
  });
}
