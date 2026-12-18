// INST-14: the series poster bubbles belong to every viewer.
//
// The owner asked for the poster bubble in Classic mode and in any-character
// mode alike. Before this, the layer was mounted only when a character was
// chosen, on the assumption that the bubbles were part of the Worlds layer.
//
// The finding these tests rest on: BubbleLayer reads the catalogue and its
// landing slots, never the character. Its only tie to the character system is
// CharacterPeek.visible, which pauses bubbles while a character overlay is on
// screen. So Classic needs no neutral default - it needs the layer mounted.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/widgets/bubble_layer.dart';
import 'package:drama_now/widgets/poster_bubbles.dart';

SeriesModel _series(String id) =>
    SeriesModel(id: id, slug: id, title: 'Title $id', coverImageUrl: 'c.jpg');

Widget _host(CharacterService chars, Widget child) =>
    ChangeNotifierProvider<CharacterService>.value(
      value: chars,
      child: MaterialApp(home: Scaffold(body: child)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    BubbleLayer.catalogueOverride = () async => [_series('s1')];
    BubbleLayer.claimOverride = () async => (coins: 1, balance: 31);
    BubbleLayer.openOverride = (_) {};
  });

  tearDown(() {
    BubbleLayer.catalogueOverride = null;
    BubbleLayer.claimOverride = null;
    BubbleLayer.openOverride = null;
  });

  testWidgets('Classic mode mounts the poster bubble layer', (tester) async {
    final chars = CharacterService();
    await chars.ready;
    expect(chars.isClassic, isTrue, reason: 'this is the Classic case');

    await tester.pumpWidget(_host(chars, const PosterBubbles()));
    await tester.pump();

    expect(find.byType(BubbleLayer), findsOneWidget,
        reason: 'Classic mode still has no poster bubbles');
  });

  testWidgets('a chosen character still mounts it', (tester) async {
    final id = CharacterService.all.first.id;
    SharedPreferences.setMockInitialValues(<String, Object>{
      'character_choice_v1': id,
    });
    final chars = CharacterService();
    await chars.ready;
    expect(chars.isClassic, isFalse, reason: 'this is the Worlds case');

    await tester.pumpWidget(_host(chars, const PosterBubbles()));
    await tester.pump();

    expect(find.byType(BubbleLayer), findsOneWidget);
  });
}
