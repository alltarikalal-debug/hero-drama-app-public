import 'arena_social.dart';

/// The Arena's Ladder and Groups rules. Pure and offline, like the rest of the
/// demo Arena: no network, no free text.

/// A Ladder season is four weeks, anchored to a fixed Monday so every device
/// and the demo data agree on where a season starts and ends.
const int kLadderSeasonDays = 28;
final DateTime kLadderSeasonEpoch = DateTime(2026, 1, 5);

/// First day of the season [now] falls in, at local midnight.
DateTime ladderSeasonStart(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final since = today.difference(kLadderSeasonEpoch).inDays;
  final back = since % kLadderSeasonDays;
  return today.subtract(Duration(days: back));
}

/// The day the season resets, exclusive.
DateTime ladderSeasonEnd(DateTime now) =>
    ladderSeasonStart(now).add(const Duration(days: kLadderSeasonDays));

/// Whole days left in the season, counting today: 28 on the first day, 1 on
/// the last, never 0 or negative.
int ladderDaysLeft(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final d = ladderSeasonEnd(now).difference(today).inDays;
  return d < 1 ? 1 : d;
}

/// Season points after a ladder round. Never negative.
int ladderPointsAfter({required int points, required int gain}) {
  final v = points + gain;
  return v < 0 ? 0 : v;
}

/// The group's episodes toward its goal: the house's week plus what the viewer
/// added, capped at the goal.
int groupEpisodesTowardGoal({required int houseEpisodes, required int mine}) {
  final v = houseEpisodes + (mine < 0 ? 0 : mine);
  if (v < 0) return 0;
  return v > TeaHouse.goal ? TeaHouse.goal : v;
}

/// 0..1 for the group progress bar.
double groupGoalFraction(int episodes) =>
    (episodes / TeaHouse.goal).clamp(0.0, 1.0);
