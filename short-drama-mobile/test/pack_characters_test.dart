import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/services/character/pack_characters.dart';

/// The pack is only real if every clip it names is actually in the bundle.
/// These tests catch a missing file or a dashboard switch that stops working
/// before it turns into a blank space on a phone.
void main() {
  setUp(() => HeroConfig.apply(null));

  test('every declared clip and portrait exists in assets', () {
    final missing = <String>[];
    for (final path in PackCharacters.allAssetPaths) {
      if (!File(path).existsSync()) missing.add(path);
    }
    expect(missing, isEmpty, reason: 'missing pack assets: $missing');
  });

  test('five characters, each with every moment', () {
    expect(PackCharacters.all.map((c) => c.id).toSet(),
        {'thunder', 'viper', 'frost', 'blaze', 'luna'});
    for (final c in PackCharacters.all) {
      for (final m in PackMoment.values) {
        expect(c.clip(m), 'assets/characters/pack/${c.id}/${m.name}.webp');
      }
      expect(c.portrait, 'assets/characters/pack/${c.id}/portrait.webp');
    }
  });

  test('the pack is on by default and thunder is the default character', () {
    expect(PackCharacters.enabled, isTrue);
    expect(PackCharacters.active?.id, 'thunder');
    for (final m in PackMoment.values) {
      expect(PackCharacters.momentEnabled(m), isTrue);
    }
  });

  test('the dashboard can switch the pack off', () {
    HeroConfig.apply({
      'characters': {
        'pack': {'enabled': false}
      }
    });
    expect(PackCharacters.enabled, isFalse);
    expect(PackCharacters.active, isNull);
    expect(PackCharacters.momentEnabled(PackMoment.idle), isFalse);
  });

  test('the dashboard picks the character, a typo falls back to thunder', () {
    HeroConfig.apply({
      'characters': {
        'pack': {'character': 'luna'}
      }
    });
    expect(PackCharacters.active?.id, 'luna');

    HeroConfig.apply({
      'characters': {
        'pack': {'character': 'not-a-character'}
      }
    });
    expect(PackCharacters.active?.id, 'thunder');
  });

  test('a single moment can be switched off without touching the rest', () {
    HeroConfig.apply({
      'characters': {
        'pack': {
          'moments': {'sad': false}
        }
      }
    });
    expect(PackCharacters.momentEnabled(PackMoment.sad), isFalse);
    expect(PackCharacters.momentEnabled(PackMoment.idle), isTrue);
  });
}
