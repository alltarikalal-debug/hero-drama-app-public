import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/api/mock_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('catalogue filters and sort act on real fields', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();

    // Genre filter: the trial set's own genres, nothing invented.
    final were = m.respond('GET', '/series',
        {'genre': 'Werewolf', 'sort': 'views', 'limit': 20})!['data']['series']
        as List;
    expect(were, isNotEmpty);
    expect(were.every((s) => s['genreName'] == 'Werewolf'), true);

    // Country filter (the catalogue stores it as `language`).
    final en = m.respond('GET', '/series', {'country': 'en', 'limit': 3})!['data']
        ['series'] as List;
    expect(en, isNotEmpty);
    expect(en.every((s) => s['language'] == 'en'), true);

    // No release years exist in the trial set, so the filter returns nothing
    // instead of inventing a year.
    final y = m.respond('GET', '/series', {'year': '2025', 'limit': 5})!['data']
        ['series'] as List;
    expect(y, isEmpty);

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

  test('home shelves carry only real catalogue entries and are never empty',
      () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final catalogue = (m.respond('GET', '/series', {'limit': 1000})!['data']
            ['series'] as List)
        .map((s) => (s as Map)['id'])
        .toSet();
    final sections = m.respond('GET', '/home', {})!['data']['sections'] as List;
    // No invented shelves: the rails that ranked things that do not exist went
    // with the synthetic catalogue.
    expect(sections.where((s) => '${s['id']}'.startsWith('rail-')), isEmpty);
    for (final sec in sections) {
      final series = (sec as Map)['series'] as List;
      if ('${sec['sectionType']}' == 'genre_grid') continue;
      expect(series, isNotEmpty, reason: '${sec['id']} must not be empty');
      for (final x in series) {
        expect(x, isNotNull, reason: '${sec['id']} references a missing id');
        expect(catalogue.contains((x as Map)['id']), true);
      }
    }
  });
}
