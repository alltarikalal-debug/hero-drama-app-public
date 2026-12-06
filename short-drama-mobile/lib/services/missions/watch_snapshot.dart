/// One scope of verified watch activity, already deduped, as the mission
/// system reads it.
///
/// Everything here comes from playback the app actually observed: episodes
/// that reached their end after 85% of their runtime had really played, and
/// seconds accumulated while the video was playing (never the player's
/// position, which a seek can move). Pure data, no Flutter, no prefs, so the
/// mission maths can be tested on its own.
class WatchSnapshot {
  const WatchSnapshot({
    this.seconds = 0,
    this.episodeIds = const <String>[],
    this.seriesIds = const <String>[],
    this.worldIds = const <String>[],
    this.peakEpisodes = 0,
    this.finishedSeriesIds = const <String>[],
    this.activeDayKeys = const <String>[],
  });

  /// Nothing watched in this scope.
  static const WatchSnapshot empty = WatchSnapshot();

  /// Playing seconds accumulated in the scope.
  final int seconds;

  /// Distinct episodes finished in the scope (deduped per episode per day by
  /// the log, so a re-watch on another day counts once per day).
  final List<String> episodeIds;

  /// Distinct series with at least one finished episode in the scope.
  final List<String> seriesIds;

  /// Distinct worlds the finished episodes were watched in. `classic` is a
  /// world too: Classic viewers earn the same missions.
  final List<String> worldIds;

  /// Episodes finished inside the 20:00-22:59 local window.
  final int peakEpisodes;

  /// Distinct series watched to their last episode in the scope.
  final List<String> finishedSeriesIds;

  /// Days in the scope that had at least one finished episode.
  final List<String> activeDayKeys;

  int get minutes => seconds ~/ 60;
  int get episodesFinished => episodeIds.length;
  int get distinctSeries => seriesIds.length;
  int get distinctWorlds => worldIds.length;
  int get seriesFinished => finishedSeriesIds.length;
  int get activeDays => activeDayKeys.length;

  /// Adds two scopes together (used to fold a week out of its days).
  WatchSnapshot merge(WatchSnapshot other) => WatchSnapshot(
        seconds: seconds + other.seconds,
        episodeIds: _union(episodeIds, other.episodeIds),
        seriesIds: _union(seriesIds, other.seriesIds),
        worldIds: _union(worldIds, other.worldIds),
        peakEpisodes: peakEpisodes + other.peakEpisodes,
        finishedSeriesIds: _union(finishedSeriesIds, other.finishedSeriesIds),
        activeDayKeys: _union(activeDayKeys, other.activeDayKeys),
      );

  static List<String> _union(List<String> a, List<String> b) {
    if (b.isEmpty) return a;
    if (a.isEmpty) return b;
    final seen = <String>{...a};
    final out = List<String>.of(a);
    for (final v in b) {
      if (seen.add(v)) out.add(v);
    }
    return out;
  }
}
