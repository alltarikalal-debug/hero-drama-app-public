/// Daily check-in streak maths (offline mode, no accounts needed).
const kCheckinCoins = [10, 20, 15, 15, 20, 10, 30];

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Streak after a check-in on [today] given the last check-in day [last].
int nextStreak(String? last, int streak, DateTime today) {
  if (last == dayKey(today)) return streak;
  final y = DateTime(today.year, today.month, today.day - 1);
  if (last == dayKey(y) && streak > 0) return streak + 1;
  return 1;
}

/// Day tile (1..7) for a given streak length.
int dayIndexFor(int streak) => ((streak < 1 ? 1 : streak) - 1) % 7 + 1;

/// The streak still shown on screen: it resets if yesterday was missed.
int liveStreak(String? last, int streak, DateTime today) {
  if (last == null) return 0;
  if (last == dayKey(today)) return streak;
  final y = DateTime(today.year, today.month, today.day - 1);
  return last == dayKey(y) ? streak : 0;
}
