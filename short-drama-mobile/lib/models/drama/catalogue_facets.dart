import 'genre_model.dart';

/// The filter values the bundled catalogue can actually answer.
class CatalogueFacets {
  final List<String> countries;
  final List<String> years;
  final List<GenreModel> genres;

  const CatalogueFacets({
    required this.countries,
    required this.years,
    required this.genres,
  });

  factory CatalogueFacets.fromJson(Map<String, dynamic> json) {
    List<String> strs(Object? v) =>
        (v is List) ? v.map((e) => '$e').where((e) => e.isNotEmpty).toList() : const [];
    final rawGenres = json['genres'];
    return CatalogueFacets(
      countries: strs(json['countries']),
      years: strs(json['years']),
      genres: rawGenres is List
          ? rawGenres
              .whereType<Map>()
              .map((e) => GenreModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}
