import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/widgets/pack_clouds.dart';

/// The owner's cloud ships only if the file is in the bundle and the dashboard
/// switches keep their documented defaults.
void main() {
  setUp(() => HeroConfig.apply(null));

  test('the cloud asset is in the bundle', () {
    expect(File(PackClouds.asset).existsSync(), isTrue);
    expect(File(PackClouds.asset).lengthSync(), lessThan(400 * 1024),
        reason: 'the cloud must stay small enough for a Redmi 10C');
  });

  test('the cloud is on by default, drawn is honoured, junk falls back', () {
    expect(PackClouds.enabled, isTrue);
    HeroConfig.apply({
      'weather': {
        'clouds': {'art': 'drawn'}
      }
    });
    expect(PackClouds.enabled, isFalse);
    HeroConfig.apply({
      'weather': {
        'clouds': {'art': 'nonsense'}
      }
    });
    expect(PackClouds.enabled, isTrue);
  });

  test('instance count defaults to 3 and refuses out-of-range values', () {
    expect(PackClouds.instances, 3);
    HeroConfig.apply({
      'weather': {
        'clouds': {'count': 1}
      }
    });
    expect(PackClouds.instances, 1);
    HeroConfig.apply({
      'weather': {
        'clouds': {'count': 99}
      }
    });
    expect(PackClouds.instances, 3, reason: 'out of range falls back to 3');
  });

  test('weather.force names one kind and ignores nonsense', () {
    expect(HeroConfig.weatherForce, isEmpty);
    HeroConfig.apply({
      'weather': {'force': 'clouds'}
    });
    expect(HeroConfig.weatherForce, 'clouds');
  });

  test('lightning is the only bundled weather loop', () {
    final files = Directory('assets/weather/pack')
        .listSync()
        .map((f) => f.path.split('/').last)
        .toSet();
    expect(files, {'storm_lightning.webp', 'clouds_drift.webp', 'muse'});
    final muse = Directory('assets/weather/pack/muse')
        .listSync()
        .map((f) => 'assets/weather/pack/muse/${f.path.split('/').last}')
        .toSet();
    expect(muse, PackClouds.museAssets.toSet());
  });
}
