/// Daily check-in streak maths (offline mode, no accounts needed).
const kCheckinCoins = [10, 20, 15, 15, 20, 10, 30];

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? _parseDay(String? k) {
  if (k == null) return null;
  final p = k.split('-');
  if (p.length != 3) return null;
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

/// Whole days missed between [last] and [today] (0 when consecutive/same day).
int missedDays(String? last, DateTime today) {
  final l = _parseDay(last);
  if (l == null) return 0;
  final t = DateTime(today.year, today.month, today.day);
  final gap = t.difference(l).inDays;
  return gap <= 1 ? 0 : gap - 1;
}

/// Gentle streak: each missed day takes 2 days off instead of resetting to 0.
int dippedStreak(int streak, int missed) =>
    (streak - missed * 2).clamp(0, streak);

/// Streak after a check-in on [today] given the last check-in day [last].
int nextStreak(String? last, int streak, DateTime today) {
  if (last == dayKey(today)) return streak;
  final dipped = dippedStreak(streak, missedDays(last, today));
  return dipped + 1;
}

/// Day tile (1..7) for a given streak length.
int dayIndexFor(int streak) => ((streak < 1 ? 1 : streak) - 1) % 7 + 1;

/// The streak still shown: it dips by 2 per missed day, it never snaps to 0
/// unless it runs out.
int liveStreak(String? last, int streak, DateTime today) {
  if (last == null) return 0;
  if (last == dayKey(today)) return streak;
  return dippedStreak(streak, missedDays(last, today));
}
