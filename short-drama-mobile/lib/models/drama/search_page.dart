import 'series_model.dart';

/// One /search response: ranked series, the suggestion labels for the query
/// box, and the sort the server actually applied.
class SearchPage {
  const SearchPage({
    required this.series,
    this.suggestions = const [],
    this.sort = 'relevance',
  });

  final List<SeriesModel> series;
  final List<String> suggestions;
  final String sort;
}
