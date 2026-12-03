import 'package:shared_preferences/shared_preferences.dart';

/// First-run interests: the genres (and country, when the catalogue has more
/// than one) a new viewer picks before Discover. Stored locally, read by the
/// Discover feed. The picker is always skippable, so `done` is set on skip too
/// and the screen never comes back.
class InterestPrefs {
  InterestPrefs._();

  static const _kDone = 'interests_done';
  static const _kGenres = 'interests_genres';
  static const _kCountry = 'interests_country';

  static Future<bool> isDone() async =>
      (await SharedPreferences.getInstance()).getBool(_kDone) ?? false;

  static Future<List<String>> genres() async =>
      (await SharedPreferences.getInstance()).getStringList(_kGenres) ??
      const <String>[];

  static Future<String?> country() async =>
      (await SharedPreferences.getInstance()).getString(_kCountry);

  static Future<void> save(
      {required List<String> genres, String? country}) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_kGenres, genres);
    if (country == null || country.isEmpty) {
      await p.remove(_kCountry);
    } else {
      await p.setString(_kCountry, country);
    }
    await p.setBool(_kDone, true);
  }

  static Future<void> skip() async =>
      (await SharedPreferences.getInstance()).setBool(_kDone, true);
}
