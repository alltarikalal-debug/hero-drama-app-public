import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/services/episode_ads.dart';

/// Owner rule: one AdMob interstitial per episode, at a random moment inside
/// the episode, never at the start and never in the last part.
void main() {
  test('trigger second is random but always inside the allowed window', () {
    final rnd = math.Random(7);
    final seen = <int>{};
    for (var i = 0; i < 500; i++) {
      final t = EpisodeAds.pickTriggerSecond(60, rnd);
      seen.add(t);
      expect(t, greaterThanOrEqualTo(9)); // 15% of 60
      expect(t, lessThan(51)); // 85% of 60
    }
    expect(seen.length, greaterThan(10)); // genuinely random
  });
  test('short clips use the midpoint; empty gives none', () {
    expect(EpisodeAds.pickTriggerSecond(10, math.Random(1)), 5);
    expect(EpisodeAds.pickTriggerSecond(0, math.Random(1)), -1);
  });
  test('never earlier than the minimum seconds', () {
    final rnd = math.Random(3);
    for (var i = 0; i < 200; i++) {
      expect(EpisodeAds.pickTriggerSecond(30, rnd),
          greaterThanOrEqualTo(EpisodeAds.kEarliestSeconds));
    }
  });
}
