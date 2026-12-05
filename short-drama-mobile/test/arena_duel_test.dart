import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/services/arena/arena_duel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => HeroConfig.apply(null));

  test('the opponent paces under the player, inside a band', () {
    final p = opponentPace(
        myPace7: 1.0, roundKey: '2026-12-3-1', opponentId: 'Frost');
    expect(p, greaterThanOrEqualTo(HeroConfig.arenaOpponentPaceFloor));
    expect(p, lessThanOrEqualTo(HeroConfig.arenaOpponentPaceCeil));
    expect(p, lessThan(1.0));
  });

  test('the same slot and opponent always give the same pace', () {
    final a =
        opponentPace(myPace7: 1.3, roundKey: 'slot', opponentId: 'Viper');
    final b =
        opponentPace(myPace7: 1.3, roundKey: 'slot', opponentId: 'Viper');
    expect(a, b);
    final c =
        opponentPace(myPace7: 1.3, roundKey: 'slot', opponentId: 'Luna');
    expect((a - c).abs() > 0, isTrue);
  });

  test('a new account faces a target it can reach by watching', () {
    // 0.75 power a minute over 30 minutes.
    expect(
        opponentFinalPower(pace: 0.75, roundMinutes: 30, peakNow: false), 23);
  });

  test('a heavy viewer is never handed an impossible target', () {
    // 1.9 x 30 = 57 would be unwinnable at 1x; it clamps to 0.9 of the 45 a
    // full round can yield.
    final f =
        opponentFinalPower(pace: 1.90, roundMinutes: 30, peakNow: false);
    expect(f, lessThanOrEqualTo(40));
    expect(f, greaterThanOrEqualTo(8));
  });

  test('the opponent bar walks to its final figure and stops there', () {
    expect(opponentPowerAt(finalPower: 30, elapsedSec: 0, roundSec: 1800), 0);
    expect(opponentPowerAt(finalPower: 30, elapsedSec: 900, roundSec: 1800),
        15);
    expect(opponentPowerAt(finalPower: 30, elapsedSec: 1800, roundSec: 1800),
        30);
    expect(
        opponentPowerAt(finalPower: 30, elapsedSec: 9999, roundSec: 1800), 30);
  });

  test('outcomes, and what each pays', () {
    expect(duelOutcome(mine: 10, theirs: 9), DuelOutcome.win);
    expect(duelOutcome(mine: 10, theirs: 10), DuelOutcome.draw);
    expect(duelOutcome(mine: 9, theirs: 10), DuelOutcome.loss);
    expect(pointsForOutcome(DuelOutcome.win), HeroConfig.arenaDuelWinPoints);
    expect(pointsForOutcome(DuelOutcome.loss),
        HeroConfig.arenaDuelLossPoints);
    expect(viewsForOutcome(DuelOutcome.win), HeroConfig.arenaDuelWinViews);
    expect(viewsForOutcome(DuelOutcome.loss), 0);
  });

  test('a round scores its counted views plus the result', () {
    expect(arenaScoreForRound(countedViews: 8, outcome: DuelOutcome.win), 11);
    expect(
        arenaScoreForRound(
            countedViews: 8,
            outcome: DuelOutcome.draw,
            streakMultiplier: 1.5),
        13);
    expect(
        arenaScoreForRound(countedViews: 0, outcome: DuelOutcome.loss), 0);
  });

  test('the comeback surge turns on only when genuinely behind', () {
    expect(comebackActive(mine: 10, theirs: 20), isTrue);
    expect(comebackActive(mine: 18, theirs: 20), isFalse);
    expect(comebackActive(mine: 0, theirs: 0), isFalse);
    expect(comebackActive(mine: 30, theirs: 10), isFalse);
  });
}
