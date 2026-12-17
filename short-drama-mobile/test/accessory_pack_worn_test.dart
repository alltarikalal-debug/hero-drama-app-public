// ignore_for_file: avoid_print
// The proof that the pack path wears what the user equipped.
//
// Today this is RED, and that is the point: `AnimatedCharacter.build` hands any
// pack id to PackCharacterView and returns before the accessory layer exists,
// so a crown bought, owned and equipped is never drawn. The store's own preview
// goes through the same widget, so the user cannot see it anywhere.
//
// The assertion is structural on purpose. A pixel diff cannot carry it: the
// pack clips animate, and two captures of the same still config differ by a
// third of the frame. What can be asserted is that the layer exists and points
// at the right art for the equipped item.
import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/character/widgets/character_companion.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => HeroConfig.apply(null));

  testWidgets('a pack-path companion wears the crown that is equipped on him',
      (t) async {
    HeroConfig.apply({
      'characters': {
        'pack': {'enabled': true}
      }
    });
    SharedPreferences.setMockInitialValues({
      'acc_owned': ['blaze:crown'],
    });
    final acc = AccessoryService();
    await acc.ready;
    await acc.equipOwned('blaze', acc.catalog.firstWhere((e) => e.id == 'crown'));
    expect(acc.equippedItems('blaze').map((e) => e.id), contains('crown'),
        reason: 'the item is equipped; the question is whether it is drawn');

    final blaze = CharacterService.all.firstWhere((c) => c.id == 'blaze');
    await t.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AccessoryService>.value(value: acc),
        ChangeNotifierProvider<CharacterService>(
            create: (_) => CharacterService()),
      ],
      child: MaterialApp(
        home: Center(
          child: SizedBox(
            width: 320,
            height: 580,
            child: AnimatedCharacter(
                character: blaze, pose: 'idle', height: 540, glow: false),
          ),
        ),
      ),
    ));
    await _settle(t);

    final worn = find.byWidgetPredicate((w) =>
        w is Image &&
        w.image is AssetImage &&
        (w.image as AssetImage).assetName.startsWith('assets/accessories/'));
    expect(worn, findsWidgets,
        reason: 'the pack path draws no accessory layer at all, so an equipped '
            'item is invisible on the companion and in the shop preview');

    // The watch-party lobby asks for the body alone (accessories: false).
    // This half cannot fail on the tree before the layer exists - there was
    // nothing to draw - so it guards against the layer ignoring the flag; it is
    // not evidence of the defect above.
    await t.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AccessoryService>.value(value: acc),
        ChangeNotifierProvider<CharacterService>(
            create: (_) => CharacterService()),
      ],
      child: MaterialApp(
        home: Center(
          child: SizedBox(
            width: 320,
            height: 580,
            child: AnimatedCharacter(
                character: blaze,
                pose: 'idle',
                height: 540,
                glow: false,
                accessories: false),
          ),
        ),
      ),
    ));
    await _settle(t);
    expect(worn, findsNothing,
        reason: 'the caller asked for the body alone; the layer ignored it');
  });
}
