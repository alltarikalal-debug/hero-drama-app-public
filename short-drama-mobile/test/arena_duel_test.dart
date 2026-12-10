import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/services/arena/arena_duel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => HeroConfig.apply(null));

  test('the opponent is a fraction of the round yield, inside a band', () {
    final k = opponentFraction(
        pace7: 1.0, roundKey: '2026-12-3-1', opponentId: 'Frost');
    expect(k, greaterThanOrEqualTo(0.55));
    expect(k, lessThanOrEqualTo(0.85));
  });

  test('the same slot and opponent always give the same fraction', () {
    expect(
        opponentFraction(pace7: 1.3, roundKey: 'slot', opponentId: 'Viper'),
        opponentFraction(pace7: 1.3, roundKey: 'slot', opponentId: 'Viper'));
    expect(
        opponentFraction(pace7: 1.3, roundKey: 'slot', opponentId: 'Viper'),
        isNot(opponentFraction(
            pace7: 1.3, roundKey: 'slot', opponentId: 'Luna')));
  });

  test('a heavier watcher faces the tougher half of the band, not a wider one',
      () {
    double mean(double pace7) {
      var sum = 0.0;
      for (var i = 0; i < 200; i++) {
        sum += opponentFraction(
            pace7: pace7, roundKey: 'slot-$i', opponentId: 'Frost');
      }
      return sum / 200;
    }

    expect(mean(2.0), greaterThan(mean(0.5)));
    for (final p in [0.5, 1.0, 2.0, 3.0]) {
      for (var i = 0; i < 200; i++) {
        final k =
            opponentFraction(pace7: p, roundKey: 'b-$i', opponentId: 'Luna');
        expect(k, inInclusiveRange(0.55, 0.85));
      }
    }
  });

  test('three episodes always win, two win only against a soft opponent', () {
    final yieldPower = HeroConfig.arenaEpisodeYieldPower;
    expect(yieldPower, closeTo(10.5, 0.001));
    final toughest = opponentFinalPower(k: 0.85, episodeYieldPower: yieldPower);
    expect(yieldPower.round(), greaterThan(toughest));
    final soft = opponentFinalPower(k: 0.55, episodeYieldPower: yieldPower);
    final twoEpisodes = (yieldPower * 2 / 3).round();
    expect(twoEpisodes, greaterThan(soft));
    expect(twoEpisodes, lessThan(toughest));
    expect((yieldPower / 3).round(), lessThan(soft));
  });

  test('the opponent bar walks to its final figure and stops there', () {
    expect(opponentPowerAt(finalPower: 30, progress: 0.0), 0);
    expect(opponentPowerAt(finalPower: 30, progress: 0.5), 15);
    expect(opponentPowerAt(finalPower: 30, progress: 1.0), 30);
    expect(opponentPowerAt(finalPower: 30, progress: 9.0), 30);
  });

  // The outcome decides the round; the ladder decides the score. There is no
  // per-result points table to assert here any more - the round's points are
  // what the ladder credited, asserted against the ladder in
  // arena_ladder_test ('the result moves the ladder factor, never a table').
  test('the outcome is decided by the power on the two bars', () {
    expect(duelOutcome(mine: 10, theirs: 9), DuelOutcome.win);
    expect(duelOutcome(mine: 10, theirs: 10), DuelOutcome.draw);
    expect(duelOutcome(mine: 9, theirs: 10), DuelOutcome.loss);
  });

  test('the comeback surge turns on only when genuinely behind', () {
    expect(comebackActive(mine: 10, theirs: 20), isTrue);
    expect(comebackActive(mine: 18, theirs: 20), isFalse);
    expect(comebackActive(mine: 0, theirs: 0), isFalse);
    expect(comebackActive(mine: 30, theirs: 10), isFalse);
  });
}
