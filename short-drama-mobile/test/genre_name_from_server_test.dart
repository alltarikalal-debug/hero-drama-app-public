// The Chinese name of a genre is the catalogue's, not the app's.
//
// The backend's genreJson sends it as `genreNameZh` (the genres table carries
// the column), the facets route and older payloads use `nameZh` / `name_zh`,
// and the app's built-in table is only the last resort for a genre the server
// has not translated. Before this, the app read only the two older keys, so
// every genre the dashboard added printed in English on the Chinese screen
// while the server was already sending the Chinese word.

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/genre_names.dart';
import 'package:drama_now/models/drama/genre_model.dart';

GenreModel genre(Map<String, dynamic> json) => GenreModel.fromJson(json);

void main() {
  group('the Chinese name comes from the payload', () {
    test('genreNameZh is what the backend sends today, and it is read', () {
      final g = genre({'id': 'genre-thriller', 'name': 'Thriller', 'genreNameZh': '悬疑'});
      expect(g.nameZh, '悬疑');
      expect(g.label(true), '悬疑');
      // The English screen keeps the catalogue's own word, never the Chinese.
      expect(g.label(false), 'Thriller');
    });

    test('a genre the app has never heard of still reads in Chinese', () {
      // The point of the change: nothing in the app names this genre.
      final g = genre({'id': 'genre-rebirth', 'name': 'Rebirth', 'genreNameZh': '重生'});
      expect(g.label(true), '重生');
      expect(genreZh.containsKey('Rebirth'), isFalse,
          reason: 'the app table must not be the source of this label');
    });

    test('the server wins over the built-in table', () {
      // Revenge is in the table as 复仇. If the catalogue says something else,
      // the catalogue is right.
      final g = genre({'id': 'genre-revenge', 'name': 'Revenge', 'genreNameZh': '复仇之怒'});
      expect(g.label(true), '复仇之怒');
    });

    test('the older keys still work, in order: name_zh, then nameZh', () {
      expect(genre({'id': 'g', 'name': 'Family', 'name_zh': '家庭'}).label(true), '家庭');
      expect(genre({'id': 'g', 'name': 'Family', 'nameZh': '家庭'}).label(true), '家庭');
      expect(
          genre({'id': 'g', 'name': 'Family', 'name_zh': '家庭', 'nameZh': '家'})
              .label(true),
          '家庭');
      expect(
          genre({
            'id': 'g',
            'name': 'Family',
            'genreNameZh': '家族',
            'name_zh': '家庭',
            'nameZh': '家'
          }).label(true),
          '家族');
    });

    test('an empty or blank Chinese name falls through to the table', () {
      expect(genre({'id': 'g', 'name': 'Romance', 'genreNameZh': ''}).label(true),
          '爱情');
      expect(
          genre({'id': 'g', 'name': 'Romance', 'genreNameZh': '   '}).label(true),
          '爱情');
      expect(genre({'id': 'g', 'name': 'Romance', 'genreNameZh': null}).label(true),
          '爱情');
    });

    test('with no Chinese anywhere, the table answers, then the English name', () {
      // Last resort, in order: the app's table, then the catalogue's own word.
      expect(genre({'id': 'g', 'name': 'Suspense'}).label(true), '悬疑');
      expect(genre({'id': 'g', 'name': 'Mafia'}).label(true), 'Mafia');
    });

    test('a facets-shaped payload (id and name only) is not broken by it', () {
      // GET /catalogue/facets sends no Chinese today; the label must still be a
      // word, never a blank chip.
      final g = genre({'id': 'genre-romance', 'name': 'Romance'});
      expect(g.nameZh, isNull);
      expect(g.label(true), '爱情');
      expect(g.label(false), 'Romance');
    });
  });
}
