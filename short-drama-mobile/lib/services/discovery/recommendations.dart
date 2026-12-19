import '../../models/drama/series_model.dart';

/// Item 5: recommendations driven by what the viewer *finished*, not only by
/// what they opened.
///
/// Opening a series says very little - a thumbnail is cheap. Finishing one is
/// the strongest signal the app has without a server, so the taste profile here
/// is built from finished series only: their genres and tags. Everything is
/// local and pure, which is what the shipped offline build can actually do.
class Recommendations {
  Recommendations._();

  static const int genreWeight = 3;
  static const int tagWeight = 1;

  /// Series to suggest next, best first.
  ///
  /// Finished series are never suggested again. With nothing finished there is
  /// no profile, so the fallback is the catalogue's best rated - a row that is
  /// empty would be a row that does nothing.
  static List<SeriesModel> forYou(
    List<SeriesModel> all, {
    required Set<String> finishedIds,
    int limit = 10,
  }) {
    final candidates =
        all.where((s) => !finishedIds.contains(s.id)).toList();
    if (candidates.isEmpty) return const [];

    final genreWeightOf = <String, int>{};
    final tagWeightOf = <String, int>{};
    for (final s in all.where((s) => finishedIds.contains(s.id))) {
      final g = s.genreName;
      if (g != null && g.isNotEmpty) {
        genreWeightOf[g] = (genreWeightOf[g] ?? 0) + 1;
      }
      for (final t in s.tags) {
        tagWeightOf[t] = (tagWeightOf[t] ?? 0) + 1;
      }
    }

    int score(SeriesModel s) {
      var n = 0;
      final g = s.genreName;
      if (g != null) n += (genreWeightOf[g] ?? 0) * genreWeight;
      for (final t in s.tags) {
        n += (tagWeightOf[t] ?? 0) * tagWeight;
      }
      return n;
    }

    final ranked = List<SeriesModel>.of(candidates);
    ranked.sort((a, b) {
      final byScore = score(b).compareTo(score(a));
      if (byScore != 0) return byScore;
      final byRating = b.ratingAvg.compareTo(a.ratingAvg);
      // Views are gone from the API. Rating count, then the id, keeps the
      // order deterministic without a field that no longer arrives.
      return byRating != 0
          ? byRating
          : (b.ratingCount != a.ratingCount
              ? b.ratingCount.compareTo(a.ratingCount)
              : a.id.compareTo(b.id));
    });
    return ranked.take(limit).toList();
  }
}

/// The shelf's decision, pulled out of the widget so it can be tested: which
/// finished series is the anchor, and which series to show next.
///
/// [history] is the watch history in the app's own order (most recent first).
/// Only series the viewer actually FINISHED can be the anchor - a series that
/// was opened and abandoned is not something to recommend "because you
/// watched" it.
class RecommendationShelf {
  const RecommendationShelf({required this.anchor, required this.picks});
  final SeriesModel anchor;
  final List<SeriesModel> picks;
}

RecommendationShelf? shelfFromHistory({
  required List<SeriesModel> history,
  required Set<String> finishedIds,
  required List<SeriesModel> pool,
  int limit = 20,
}) {
  if (history.isEmpty || finishedIds.isEmpty) return null;
  SeriesModel? anchor;
  for (final s in history) {
    if (finishedIds.contains(s.id)) {
      anchor = s;
      break;
    }
  }
  if (anchor == null) return null;
  final picks = Recommendations.forYou(pool, finishedIds: finishedIds, limit: limit)
      .where((s) => s.id != anchor!.id)
      .toList();
  if (picks.isEmpty) return null;
  return RecommendationShelf(anchor: anchor, picks: picks);
}
