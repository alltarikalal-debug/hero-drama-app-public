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
/// The share of the round's own yield the opponent is worth, in [0.55, 0.85].
///
/// The opponent is a fraction of what the round can yield, not a number of
/// minutes: that way the band keeps its shape when the round changes length,
/// instead of collapsing into a coin flip the way pace x minutes does once the
/// round is three episodes. The player's own pace decides where in the band it
/// sits, never how wide the band is.
double opponentFraction({
  required double pace7,
  required String roundKey,
  required String opponentId,
}) {
  final r = math.Random(_seedOf('$roundKey|$opponentId'));
  final jitter = -0.05 + r.nextDouble() * 0.15; // [-0.05, +0.10]
  final centre = 0.55 + 0.10 * pace7.clamp(0.5, 3.0);
  return (centre + jitter).clamp(0.55, 0.85);
}

/// The opponent's power at the whistle: the figure the lobby row shows and
/// the round walks up to.
///
/// Clamped below what the round can physically yield for the player, because
/// a round that cannot be won by watching is a round that teaches the player
/// to leave.
int opponentFinalPower({
  required double k,
  required double episodeYieldPower,
}) {
  final target = (episodeYieldPower * k).round();
  // Never below 1: an opponent worth nothing is not a match. Never above 85%
  // of the yield: the band already guarantees that, this is the backstop.
  return target.clamp(1, (episodeYieldPower * 0.85).round());
}

/// The opponent's power part-way through the round. Linear, so both bars move
/// for the whole round instead of the opponent's number appearing at the end.
int opponentPowerAt({
  required int finalPower,
  required double progress,
}) {
  final t = progress.clamp(0.0, 1.0);
  return (finalPower * t).round().clamp(0, finalPower);
}

DuelOutcome duelOutcome({required int mine, required int theirs}) {
  if (mine > theirs) return DuelOutcome.win;
  if (mine == theirs) return DuelOutcome.draw;
  return DuelOutcome.loss;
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
