// INST-10: offline search must match the same fields the /search route says it
// matches.
//
// The route matches a query against the title in either language, the genre and
// the synopsis, then hands the result to _filtered(), which re-applies the
// query against the title fields only. A genre name or a word from a synopsis
// therefore finds its series in the route and loses it one line later: the
// offline build answers "no results" for a series it is holding.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/drama/drama_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = DramaService.instance;

  setUpAll(() async {
    await MockApi.instance.ensureLoaded();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  List<Map<String, dynamic>> catalogue() =>
      (MockApi.instance.respond('GET', '/series', {'limit': 1000})!['data']
              ['series'] as List)
          .cast<Map<String, dynamic>>();

  test('a genre name finds the series that carries it', () async {
    final wolf = catalogue().firstWhere((s) => s['genreName'] == 'Werewolf');
    final page = (await service.searchSeries('Werewolf')).requireValue;
    expect(page.series.map((s) => s.id), contains('${wolf['id']}'),
        reason: 'searching a genre name returned nothing for a series tagged '
            'with that genre');
  });

  test('a word from the synopsis finds the series', () async {
    final titles = catalogue()
        .expand((s) => [
              '${s['title'] ?? ''}',
              '${s['titleEn'] ?? ''}',
              '${s['titleZh'] ?? ''}',
            ])
        .join(' ')
        .toLowerCase();

    String? word;
    String? seriesId;
    for (final s in catalogue()) {
      for (final raw in '${s['synopsis'] ?? ''}'.split(RegExp(r'[^A-Za-z]+'))) {
        final w = raw.toLowerCase();
        if (w.length >= 6 && !titles.contains(w)) {
          word = w;
          seriesId = '${s['id']}';
          break;
        }
      }
      if (word != null) break;
    }
    expect(word, isNotNull, reason: 'no synopsis word to search for');

    final page = (await service.searchSeries(word!)).requireValue;
    expect(page.series.map((s) => s.id), contains(seriesId),
        reason: 'searching "$word" from the synopsis returned nothing');
  });
}
