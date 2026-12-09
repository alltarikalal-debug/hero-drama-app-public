import 'dart:math' as math;

import '../../core/hero_config.dart';

/// A duel's result.
enum DuelOutcome { win, draw, loss }

/// A stable 32-bit seed from a string. `String.hashCode` is not guaranteed to
/// survive a restart, and the opponent has to be the same opponent when the
/// player comes back to the same round.
int _seedOf(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0x7fffffff;
  }
  return h;
}

/// The simulated opponent's watching pace, in power per minute.
///
/// It is a fraction of the player's own seven-day pace plus a jitter drawn
/// from the round slot and the opponent, so the target is fair for a new
/// account, keeps rising for a heavy viewer, and cannot be rerolled by
/// backing out of the round.
double opponentPace({
  required double myPace7,
  required String roundKey,
  required String opponentId,
}) {
  final r = math.Random(_seedOf('$roundKey|$opponentId'));
  final jitter = -0.15 + r.nextDouble() * 0.50; // [-0.15, +0.35]
  final v = myPace7 * HeroConfig.arenaOpponentPaceBase + jitter;
  return v.clamp(
      HeroConfig.arenaOpponentPaceFloor, HeroConfig.arenaOpponentPaceCeil);
}

/// The opponent's power at the whistle: the figure the lobby row shows and
/// the round walks up to.
///
/// Clamped below what the round can physically yield for the player, because
/// a round that cannot be won by watching is a round that teaches the player
/// to leave.
int opponentFinalPower({
  required double pace,
  required int roundMinutes,
  required bool peakNow,
}) {
  final mult = peakNow ? HeroConfig.arenaPeakMultiplier : 1;
  final maxMine = roundMinutes *
      mult *
      (100 + HeroConfig.arenaCompletionBonusPct) /
      100;
  final target = (pace * roundMinutes).round();
  final upper = math.min(
      (maxMine * 0.90).floor(), HeroConfig.arenaRoundPowerCap);
  return target.clamp(8, upper < 8 ? 8 : upper);
}

/// The opponent's power part-way through the round. Linear, so both bars move
/// for the whole round instead of the opponent's number appearing at the end.
int opponentPowerAt({
  required int finalPower,
  required int elapsedSec,
  required int roundSec,
}) {
  if (roundSec <= 0) return finalPower;
  final t = elapsedSec.clamp(0, roundSec);
  return (finalPower * t / roundSec).round().clamp(0, finalPower);
}

DuelOutcome duelOutcome({required int mine, required int theirs}) {
  if (mine > theirs) return DuelOutcome.win;
  if (mine == theirs) return DuelOutcome.draw;
  return DuelOutcome.loss;
}

/// Arena points for a result, paid through the shared games pot.
int pointsForOutcome(DuelOutcome outcome) {
  switch (outcome) {
    case DuelOutcome.win:
      return HeroConfig.arenaDuelWinPoints;
    case DuelOutcome.draw:
      return HeroConfig.arenaDuelDrawPoints;
    case DuelOutcome.loss:
      return HeroConfig.arenaDuelLossPoints;
  }
}

/// Season score for a result, in views.
int viewsForOutcome(DuelOutcome outcome) {
  switch (outcome) {
    case DuelOutcome.win:
      return HeroConfig.arenaDuelWinViews;
    case DuelOutcome.draw:
      return HeroConfig.arenaDuelDrawViews;
    case DuelOutcome.loss:
      return 0;
  }
}

/// Season score for a round: the views it counted (with the streak
/// multiplier) plus the result bonus.
int arenaScoreForRound({
  required int countedViews,
  required DuelOutcome outcome,
  double streakMultiplier = 1.0,
}) {
  final fromViews = (countedViews * streakMultiplier).floor();
  return fromViews + viewsForOutcome(outcome);
}

/// True while the player is far enough behind that the comeback surge should
/// be showing. The answer to a deficit is more watching, never leaving.
bool comebackActive({required int mine, required int theirs}) {
  if (theirs <= 0) return false;
  final deficit = theirs - mine;
  if (deficit <= 0) return false;
  return deficit * 100 >= theirs * HeroConfig.arenaComebackThresholdPct;
}

/// The Arena's multiplier for a settled round. Winning makes the same
/// watching worth more; it is never the only way to score, because the ladder
/// pays for the watching itself.
double arenaRoundFactor(DuelOutcome outcome) => switch (outcome) {
      DuelOutcome.win => 1.5,
      DuelOutcome.draw => 1.25,
      DuelOutcome.loss => 1.0,
    };
