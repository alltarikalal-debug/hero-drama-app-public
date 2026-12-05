import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/arena/arena_fx.dart';
import 'package:drama_now/services/arena/arena_sound.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The reward for watching has to be a moment, and only for watching. These
/// tests lock the two rules that make that true: one moment per return from an
/// episode, and never one for a cheer or for the first load of the round.
void main() {
  test('a power moment is one shot', () {
    expect(ArenaPowerMoment.fire(), isFalse, reason: 'nothing armed');
    ArenaPowerMoment.arm();
    expect(ArenaPowerMoment.armed, isTrue);
    expect(ArenaPowerMoment.fire(), isTrue);
    expect(ArenaPowerMoment.armed, isFalse,
        reason: 'the first rise consumes it');
    expect(ArenaPowerMoment.fire(), isFalse, reason: 'a second rise is silent');
  });

  test('only a rise that follows an episode celebrates', () {
    final fx = ArenaFx();
    fx.size = const Size(300, 400);
    var celebrated = 0;
    fx.onPowerUp = (gain) => celebrated += gain;

    // Opening the round is the baseline, not a reward.
    fx.powerMe = 0.2;
    fx.tick(0.016);
    expect(celebrated, 0, reason: 'the first load fired a moment');

    // A cheer raises the bar with no episode behind it.
    fx.powerMe = 0.25;
    fx.tick(0.016);
    expect(celebrated, 0, reason: 'a cheer fired the power-up moment');

    // The viewer comes back from an episode.
    ArenaPowerMoment.arm();
    fx.powerMe = 0.35;
    fx.tick(0.016);
    expect(celebrated,
        ((0.35 - 0.25) * HeroConfig.arenaPowerCeiling).round(),
        reason: 'the episode earned nothing on the stage');
  });
}
