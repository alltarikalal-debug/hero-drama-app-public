import '../../models/drama/series_model.dart';

/// Batch 2, item 3: what to offer when a series finishes.
///
/// The caller passes the catalogue's own genre list, already ordered by views.
/// The suggestion is the first entry that is not the series just finished.
/// Returns null when the catalogue offers nothing else, so the UI can stay
/// quiet instead of repeating the same series back to the viewer.
SeriesModel? pickNextSeries(List<SeriesModel> candidates, String finishedId) {
  for (final s in candidates) {
    if (s.id != finishedId) return s;
  }
  return null;
}
