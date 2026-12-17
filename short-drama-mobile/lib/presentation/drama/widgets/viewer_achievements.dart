import '../../../models/drama/watch_history_model.dart';

/// Approximate minutes watched from the per-series watch history: every
/// finished episode counts as its full length, plus the current position.
int watchedMinutes(List<WatchHistoryEntry> hist) {
  var seconds = 0;
  for (final h in hist) {
    final len = h.durationSeconds > 0 ? h.durationSeconds : 60;
    seconds += (h.episodeNumber > 1 ? (h.episodeNumber - 1) * len : 0) +
        h.positionSeconds;
  }
  return seconds ~/ 60;
}

/// (emoji, title, minutes needed)
const kWatchTimeAchievements = <(String, String, int)>[
  ('⏱️', 'Warm-up: 10 min watched', 10),
  ('📺', 'Hooked: 1 hour watched', 60),
  ('🌙', 'Night owl: 5 hours watched', 300),
  ('👑', 'Drama king: 24 hours watched', 1440),
];

List<(String, String, bool)> watchTimeAchievements(int minutes) => [
      for (final a in kWatchTimeAchievements) (a.$1, a.$2, minutes >= a.$3),
    ];
