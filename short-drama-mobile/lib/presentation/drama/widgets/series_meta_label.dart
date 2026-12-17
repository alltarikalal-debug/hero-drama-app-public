import '../../../l10n/app_localizations.dart';
import '../../../models/drama/series_model.dart';

/// The episode half of a meta line, in one place.
///
/// Four call sites used to build it by hand: `'${series.totalEpisodes} EP'` in
/// the poster card, and `series.episodeLabel` in the ranking tile, the series
/// detail hero and the discover shelf, each with its own English fallback
/// word. Under zh that printed "3 EP" next to 狼人, on the same screen whose
/// chips were Chinese. l10n already carries the localised form
/// (posterEpisodeCount: "{count} 集" in zh), so every call site goes through
/// here and none of them builds the string itself.
///
/// A series with no episode count shows its status word instead, which is
/// localised on the same rule.
String seriesEpisodesLabel(AppLocalizations l10n, SeriesModel series) =>
    series.totalEpisodes > 0
        ? l10n.posterEpisodeCount(series.totalEpisodes)
        : (series.isCompleted
            ? l10n.seriesStatusCompleted
            : l10n.seriesStatusOngoing);
