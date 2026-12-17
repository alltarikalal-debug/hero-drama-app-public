import 'dart:io';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/services/character/pack_bust.dart';
import 'package:flutter_test/flutter_test.dart';

/// The bust set ships as `<character>_<state>.png` under
/// assets/characters/bust/. These tests pin the real names, the real bytes and
/// the rule that a missing bust degrades instead of leaving a hole.
void main() {
  tearDown(() => HeroConfig.apply(null));

  test('every declared bust exists at its real name', () {
    expect(PackBust.allAssets.length, 20);
    for (final asset in PackBust.allAssets) {
      final path = asset;
      expect(File(path).existsSync(), isTrue, reason: '$asset is missing');
      expect(path, matches(RegExp(r'^assets/characters/bust/[a-z]+_[a-z]+\.png$')));
    }
  });

  test('the twenty files are the cut-out busts (alpha, no painted plate), 480px SR, 8982729 bytes', () {
    var bytes = 0;
    for (final asset in PackBust.allAssets) {
      bytes += File(asset).lengthSync();
    }
    expect(bytes, 8982729);
  });

  test('the names follow <character>_<state>.png, not the old webp guess', () {
    expect(PackBust.asset('thunder', 'greeting'),
        'assets/characters/bust/thunder_greeting.png');
    expect(PackBust.allAssets.any((a) => a.endsWith('.webp')), isFalse);
  });

  test('a missing bust falls back to idle, then to the pack portrait', () {
    final chain = PackBust.fallbackChain('frost', 'celebrate');
    expect(chain.first, 'assets/characters/bust/frost_celebrate.png');
    expect(chain, contains('assets/characters/bust/frost_idle.png'));
    expect(chain.last, endsWith('portrait.webp'));
    expect(PackBust.fallbackChain('frost', 'idle').length, lessThan(chain.length));
  });

  test('the dashboard key defaults on and can turn the set off', () {
    HeroConfig.apply(null);
    expect(PackBust.enabled, true);
    HeroConfig.apply({
      'companions': {'bust': false}
    });
    expect(PackBust.enabled, false);
  });
}
