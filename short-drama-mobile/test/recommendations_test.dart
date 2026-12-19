// Item 5: suggestions come from what the viewer finished.
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/discovery/recommendations.dart';

SeriesModel s(String id,
        {String? genre, List<String> tags = const [], double rating = 0, int ratings = 0}) =>
    SeriesModel(
      id: id,
      slug: id,
      title: id,
      genreName: genre,
      tags: tags,
      ratingAvg: rating,
      ratingCount: ratings,
      totalEpisodes: 20,
    );

void main() {
  test('a finished series steers the next suggestion by genre and tags', () {
    final finishedA = s('a', genre: 'Revenge', tags: ['comeback']);
    final finishedB = s('b', genre: 'Revenge', tags: ['family']);
    final similar = s('similar', genre: 'Revenge', tags: ['comeback'], rating: 6);
    final unrelated = s('unrelated', genre: 'Romance', tags: ['sweet'], rating: 9);
    final out = Recommendations.forYou(
      [finishedA, finishedB, similar, unrelated],
      finishedIds: {'a', 'b'},
    );
    expect(out.first.id, 'similar',
        reason: 'genre+tag overlap must beat a higher rating from an unrelated genre');
    expect(out.map((e) => e.id), isNot(contains('a')));
    expect(out.map((e) => e.id), isNot(contains('b')));
  });

  test('nothing finished falls back to the best rated, never to nothing', () {
    final a = s('a', rating: 7);
    final b = s('b', rating: 9);
    final out = Recommendations.forYou([a, b], finishedIds: const {});
    expect(out.map((e) => e.id), ['b', 'a']);
  });

  test('opening a series is not finishing it: no finished set, no steering', () {
    // The API only takes finished ids on purpose - there is no "opened" input
    // to accidentally pass instead.
    final a = s('a', genre: 'Revenge', rating: 5);
    final b = s('b', genre: 'Revenge', rating: 8);
    expect(Recommendations.forYou([a, b], finishedIds: const {}).first.id, 'b');
  });

  test('the limit is honoured and an empty catalogue stays empty', () {
    final many = [for (var i = 0; i < 15; i++) s('s$i', rating: i.toDouble())];
    expect(Recommendations.forYou(many, finishedIds: const {}, limit: 4).length, 4);
    expect(Recommendations.forYou(const [], finishedIds: const {}), isEmpty);
  });

  test('the shelf anchors on a finished series, not merely an opened one', () {
    final abandoned = s('abandoned', genre: 'Romance');
    final finished = s('finished', genre: 'Revenge', tags: ['comeback']);
    final similar = s('similar', genre: 'Revenge', tags: ['comeback']);
    final other = s('other', genre: 'Romance');
    final shelf = shelfFromHistory(
      history: [abandoned, finished],
      finishedIds: {'finished'},
      pool: [abandoned, finished, similar, other],
    );
    expect(shelf, isNotNull);
    expect(shelf!.anchor.id, 'finished',
        reason: 'the most recent FINISHED series is the anchor, not the abandoned one');
    expect(shelf.picks.map((e) => e.id), isNot(contains('finished')));
    expect(shelf.picks.first.id, 'similar');
  });

  test('nothing finished means no shelf at all', () {
    final only = s('only', genre: 'Revenge');
    expect(
      shelfFromHistory(history: [only], finishedIds: const {}, pool: [only]),
      isNull,
    );
    expect(
      shelfFromHistory(history: const [], finishedIds: {'x'}, pool: [only]),
      isNull,
    );
  });
}