import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/services/thief/thief_runtime.dart';

void main() {
  test('defaults match the approved numbers', () {
    HeroConfig.apply(null);
    final c = ThiefRuntime.fromHero();
    expect(c.reward, 50);
    expect(c.consolation, 20);
    expect(c.minToSteal, 20);
    expect(c.stealPercent, 50);
    expect(c.stealCap, 300);
    expect(c.freeVisits, 2);
    expect(c.startDay, 3);
    expect(c.comebackPercent, 25);
    expect(c.windowMinutes, 120);
    expect(c.episodesNeeded, 3);
    expect(c.completeFraction, 0.85);
    expect(c.spawnFromHour, 18);
    expect(c.spawnToHour, 22);
  });

  test('dashboard keys override, a typo falls back to the default', () {
    HeroConfig.apply({
      'thief': {'reward': 80, 'stealCap': 0, 'stealPercent': 'abc', 'spawnToHour': 10}
    });
    final c = ThiefRuntime.fromHero();
    expect(c.reward, 80);
    expect(c.stealCap, 0);
    expect(c.stealFor(2000), 1000);
    expect(c.stealPercent, 50);
    expect(c.spawnToHour, 22);
    HeroConfig.apply(null);
  });
}
