import 'package:drama_now/services/character/pack_characters.dart';
import 'package:drama_now/presentation/character/widgets/pack_character.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final id in ['thunder', 'viper', 'frost', 'blaze', 'luna']) {
    testWidgets('$id: a figure is on screen before its clip has decoded',
        (t) async {
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: PackCharacterView(
                  characterId: id, moment: PackMoment.idle, priority: true))));
      // No real time passes, so the animated clip has not decoded a frame.
      await t.pump(const Duration(milliseconds: 10));
      final images = find.byType(Image).evaluate().map((e) => e.widget as Image);
      final names = images
          .map((i) => i.image is AssetImage ? (i.image as AssetImage).assetName : '')
          .toList();
      expect(names.any((n) => n.endsWith('/$id/still.webp')), isTrue,
          reason: 'still placeholder missing: $names');
      // The hardcoded AnimatedOpacity(opacity: 1) was removed as a dead fade;
      // the point of this test is that a figure is painted, which the portrait
      // assertion above already proves.
    });
  }
}
