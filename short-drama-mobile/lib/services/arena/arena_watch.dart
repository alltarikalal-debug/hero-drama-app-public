import '../../models/drama/series_model.dart';
import '../../models/drama/watch_history_model.dart';

/// Where the Arena's "Watch to power up" button takes the user: the series to
/// open and the 0-based episode index to start on.
class ArenaWatchPick {
  const ArenaWatchPick({required this.series, required this.startIndex});

  final SeriesModel series;
  final int startIndex;
}

/// The episode the Arena should open: the first entry of [history] that was
/// started and not finished, i.e. continue watching. Null when there is none,
/// and the caller falls back to the catalogue's first episode.
///
/// Pure, so the rule is unit-tested without a network. The button used to pop
/// to the shell, so nothing was ever watched and the power bar never moved
/// (owner report, 19:56).
ArenaWatchPick? arenaWatchPick(List<WatchHistoryEntry> history) {
  for (final e in history) {
    if (e.completed || e.episodeProgress <= 0) continue;
    return ArenaWatchPick(
      series: e.series,
      startIndex: e.episodeNumber > 0 ? e.episodeNumber - 1 : 0,
    );
  }
  return null;
}
