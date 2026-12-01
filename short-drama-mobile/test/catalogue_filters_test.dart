import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/api/mock_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('catalogue filters and sort act on real fields', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();

    // Genre filter + most watched.
    final rom = m.respond('GET', '/series',
        {'genre': 'Romance', 'sort': 'views', 'limit': 20})!['data']['series']
        as List;
    expect(rom, isNotEmpty);
    expect(rom.every((s) => s['genreName'] == 'Romance'), true);
    for (var i = 1; i < rom.length; i++) {
      expect((rom[i - 1]['viewCount'] as num) >= (rom[i]['viewCount'] as num),
          true);
    }

    // Country filter (the catalogue stores it as `language`).
    final en = m.respond('GET', '/series', {'country': 'en', 'limit': 3})!['data']
        ['series'] as List;
    expect(en.length, 3);
    expect(en.every((s) => s['language'] == 'en'), true);

    // Year filter.
    final y = m.respond('GET', '/series', {'year': '2025', 'limit': 5})!['data']
        ['series'] as List;
    expect(y, isNotEmpty);
    expect(y.every((s) => '${s['releaseYear']}' == '2025'), true);

    // Sort by episode count ascending.
    final eps = m.respond('GET', '/series',
        {'sort': 'episodes', 'limit': 8})!['data']['series'] as List;
    for (var i = 1; i < eps.length; i++) {
      expect((eps[i - 1]['totalEpisodes'] as num) <=
          (eps[i]['totalEpisodes'] as num), true);
    }

    // An unknown filter value returns nothing rather than everything.
    final none = m.respond('GET', '/series',
        {'genre': 'no-such-genre', 'limit': 5})!['data']['series'] as List;
    expect(none, isEmpty);
  });

  test('curated rails come from catalogue fields and are never empty', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final sections = m.respond('GET', '/home', {})!['data']['sections'] as List;
    final rails = sections.where((s) => '${s['id']}'.startsWith('rail-')).toList();
    expect(rails.length, greaterThanOrEqualTo(4));
    for (final r in rails) {
      final series = r['series'] as List;
      expect(series, isNotEmpty, reason: '${r['id']} must not be an empty rail');
      expect('${r['title']}'.trim(), isNotEmpty);
    }
    final oneNight = rails.firstWhere((r) => r['id'] == 'rail-one-night');
    expect((oneNight['series'] as List).every((s) => (s['totalEpisodes'] as num) <= 40),
        true);
    final epic = rails.firstWhere((r) => r['id'] == 'rail-epic');
    expect((epic['series'] as List).every((s) => (s['totalEpisodes'] as num) >= 150),
        true);
  });
}
