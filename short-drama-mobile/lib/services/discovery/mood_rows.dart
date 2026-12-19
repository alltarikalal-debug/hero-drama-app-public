import '../../models/drama/series_model.dart';

/// One intent row on Discover: a title the viewer reads and the series behind it.
class MoodRow {
  const MoodRow({required this.id, required this.series});
  final String id;
  final List<SeriesModel> series;
  bool get isEmpty => series.isEmpty;
}

/// Rows and filters built from the catalogue itself (items 6 and 7).
///
/// Pure and catalogue-driven on purpose: the bundled catalogue is all the app
/// has offline, so a row that depends on server-side personalisation would be
/// empty in the shipped build. Everything here is a rule over SeriesModel
/// fields, which is also what makes it testable without a widget tree.
class MoodRows {
  MoodRows._();

  /// Measured average episode length of the bundled catalogue (761 s over the
  /// ten trial episodes), the same figure HeroConfig uses for the arena rate.
  static const int averageEpisodeSeconds = 76;

  /// "Finish in an hour": the whole series fits inside an hour at the average
  /// episode length. A series with no episode count is never claimed to fit.
  static const int finishInAnHourMinutes = 60;

  static int estimatedMinutes(SeriesModel s) =>
      ((s.totalEpisodes * averageEpisodeSeconds) / 60).round();

  static List<SeriesModel> finishInAnHour(List<SeriesModel> all) {
    final out = all
        .where((s) => s.totalEpisodes > 0 && estimatedMinutes(s) <= finishInAnHourMinutes)
        .toList();
    out.sort((a, b) => estimatedMinutes(a).compareTo(estimatedMinutes(b)));
    return out;
  }

  /// "Start here": low commitment, high signal - the bundled trial sets and
  /// short runs, best rated first. A viewer who has never finished anything
  /// needs somewhere to begin, not the longest series in the catalogue.
  static const int startHereMaxEpisodes = 10;

  static List<SeriesModel> startHere(List<SeriesModel> all) {
    final out = all
        .where((s) => s.trialSet || (s.totalEpisodes > 0 && s.totalEpisodes <= startHereMaxEpisodes))
        .toList();
    out.sort((a, b) => b.ratingAvg.compareTo(a.ratingAvg));
    return out;
  }

  /// "Top ten": the catalogue's own ranking, falling back to views when the
  /// rank is not set for a series.
  static List<SeriesModel> topTen(List<SeriesModel> all) {
    final out = List<SeriesModel>.of(all);
    out.sort((a, b) {
      final r = b.rankScore.compareTo(a.rankScore);
      // Views are gone from the API; rating count then id, as above.
      return r != 0
          ? r
          : (b.ratingCount != a.ratingCount
              ? b.ratingCount.compareTo(a.ratingCount)
              : a.id.compareTo(b.id));
    });
    return out.take(10).toList();
  }

  /// The rows in the order Discover shows them. Empty rows are dropped so a
  /// heading is never drawn over nothing.
  static List<MoodRow> build(List<SeriesModel> all) => [
        MoodRow(id: 'finish_in_an_hour', series: finishInAnHour(all)),
        MoodRow(id: 'start_here', series: startHere(all)),
        MoodRow(id: 'top_ten', series: topTen(all)),
      ].where((r) => !r.isEmpty).toList();

  /// Item 7: duration, language and status filters. Null means "no constraint",
  /// and a language matches either the original track or a dub.
  static List<SeriesModel> filter(
    List<SeriesModel> all, {
    int? maxMinutes,
    int? minMinutes,
    String? language,
    bool? completed,
  }) {
    return all.where((s) {
      if (maxMinutes != null && estimatedMinutes(s) > maxMinutes) return false;
      if (minMinutes != null && estimatedMinutes(s) < minMinutes) return false;
      if (language != null && language.isNotEmpty) {
        final lang = language.toLowerCase();
        final matches = s.language.toLowerCase() == lang ||
            s.dubLanguages.any((d) => d.toLowerCase() == lang);
        if (!matches) return false;
      }
      if (completed != null && s.isCompleted != completed) return false;
      return true;
    }).toList();
  }
}
