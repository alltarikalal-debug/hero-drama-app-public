// ignore_for_file: avoid_print
// The crown canvas is drawn over the body frame, not beside it.
//
// "An Image with accessory art is in the tree" is not the claim; the placement
// claim is the one that matters. The crown art is a 1024x1536 canvas aligned to
// the body frame, so it can only land on the head if its Image occupies exactly
// the box the body is drawn in. This asserts that box, at 320 dp, for an
// equipped crown on the pack path.
//
// The placement numbers themselves (the crown's opaque box against the top of
// the head on every frame of the idle clip) are measured from the shipped art:
// blaze's crown is 51 px tall in a 1536 px canvas, sits at 0.096..0.130 of the
// body height, and his idle clip's head reaches 0.072, so it is inside the
// skull on the high frames. The other four kits straddle the head top on all
// twelve frames. That gate needs a multi-frame webp decode, which hangs the
// test runner today; it is not in the suite yet and the numbers are in the
// report instead of hidden behind a test that cannot run.
import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/character/widgets/character_companion.dart';
import 'package:drama_now/presentation/character/widgets/pack_accessories.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the crown is laid over the body frame, not beside it',
      (t) async {
    HeroConfig.apply({
      'characters': {
        'pack': {'enabled': true}
      }
    });
    SharedPreferences.setMockInitialValues({
      'acc_owned': ['blaze:crown']
    });
    final acc = AccessoryService();
    await acc.ready;
    await acc.equipOwned('blaze', acc.catalog.firstWhere((e) => e.id == 'crown'));
    final blaze = CharacterService.all.firstWhere((c) => c.id == 'blaze');
    await t.pumpWidget(MultiProvider(providers: [
      ChangeNotifierProvider<AccessoryService>.value(value: acc),
      ChangeNotifierProvider<CharacterService>(
          create: (_) => CharacterService()),
    ], child: MaterialApp(home: Center(child: SizedBox(width: 320, height: 580, child: AnimatedCharacter(character: blaze, pose: 'idle', height: 540, glow: false))))));
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await t.pump(const Duration(milliseconds: 60));
    }
    final crownImage = find.byWidgetPredicate((w) =>
        w is Image &&
        w.image is AssetImage &&
        (w.image as AssetImage).assetName.endsWith('crown_full.webp'));
    expect(crownImage, findsOneWidget,
        reason: 'the equipped crown is not drawn at all');
    final body = t.getRect(find.byType(PackAccessoryLayers));
    final crown = t.getRect(crownImage);
    HeroConfig.apply(null);
    expect(
        (crown.left - body.left).abs() < 0.5 &&
            (crown.top - body.top).abs() < 0.5 &&
            (crown.width - body.width).abs() < 0.5 &&
            (crown.height - body.height).abs() < 0.5,
        isTrue,
        reason: 'the crown canvas is drawn at $crown, not over the body box '
            '$body: its placement has no relation to the frame it is worn on');
  });
}
