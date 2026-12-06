// INST-14: a poster bubble really spawns with no character chosen.
//
// Kept in its own file on purpose: BubbleLayer keeps process-wide spawn state
// (its keep-out registry and the "one bubble at a time" guard), so a spawn test
// that shares a process with other BubbleLayer tests cannot tell a real failure
// from leftover state. This file mounts the layer once, forces one spawn, and
// proves the bubble lands - with CharacterService in its default Classic state.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/widgets/bubble_layer.dart';

SeriesModel _series(String id) =>
    SeriesModel(id: id, slug: id, title: 'Title $id', coverImageUrl: 'c.jpg');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a bubble spawns in Classic mode', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    BubbleLayer.catalogueOverride = () async => [_series('s1')];
    BubbleLayer.claimOverride = () async => (coins: 1, balance: 31);
    BubbleLayer.openOverride = (_) {};

    final chars = CharacterService();
    await chars.ready;
    expect(chars.isClassic, isTrue,
        reason: 'this test is only meaningful in Classic mode');

    final key = GlobalKey<State<BubbleLayer>>();
    await tester.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
      value: chars,
      child: MaterialApp(
        home: Stack(children: [
          Positioned(
            top: 100,
            left: 0,
            right: 0,
            height: 300,
            child: BubbleLandingSlot(child: SizedBox.expand()),
          ),
          BubbleLayer(
            key: key,
            checkEvery: const Duration(hours: 1),
            spawnPercent: 100,
          ),
        ]),
      ),
    ));
    await tester.pump();

    await (key.currentState as dynamic).spawn(force: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));

    expect(find.byKey(const ValueKey('bubble-s1')), findsOneWidget,
        reason: 'no poster bubble appeared in Classic mode');

    BubbleLayer.catalogueOverride = null;
    BubbleLayer.claimOverride = null;
    BubbleLayer.openOverride = null;
  });
}
