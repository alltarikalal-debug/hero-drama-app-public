// The owner's ordering rule for the face, in his numbers: complete series lead
// it, the ones around ten episodes follow, and a series with three episodes or
// fewer is not on it at all - while staying in the catalogue, the search, the
// genre lists and its own page.
//
// Every case here is built from a series row, never from a list of slugs: the
// count the rule reads is the one the catalogue carries, so a series that gains
// episodes changes band on the next fetch with no code change.

import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/models/drama/content_type.dart';
import 'package:drama_now/models/drama/home_section_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/discovery/face_order.dart';

SeriesModel series(String slug,
    {int? episodes, int? declared, int? playable}) {
  return SeriesModel.fromJson({
    'id': 'id-$slug',
    'slug': slug,
    'title': slug,
    if (episodes != null) 'episodeCount': episodes,
    if (declared != null) 'totalEpisodes': declared,
    if (playable != null) 'playableEpisodeCount': playable,
  });
}

List<String> slugs(List<SeriesModel> items) =>
    [for (final s in items) s.slug];

void main() {
  group('face bands', () {
    test('40+ leads, then 10 to 39, then the rest, and 3 or fewer is gone', () {
      final face = orderFace([
        series('four', episodes: 4),
        series('seventy', episodes: 70),
        series('ten', episodes: 10),
        series('three', episodes: 3),
        series('fifty', episodes: 50),
        series('thirtynine', episodes: 39),
        series('nine', episodes: 9),
        series('forty', episodes: 40),
        series('none', episodes: 0),
      ]);
      expect(slugs(face.items),
          ['seventy', 'fifty', 'forty', 'ten', 'thirtynine', 'four', 'nine']);
      // The exclusion is reported, not implied: two series were kept off.
      expect(face.dropped, 2);
    });

    test('inside a band the order the shelf already had survives', () {
      final face = orderFace([
        series('a', episodes: 41),
        series('b', episodes: 40),
        series('c', episodes: 70),
        series('d', episodes: 12),
        series('e', episodes: 10),
      ]);
      // A plain sort would have reordered a/b by count. The rule does not: a
      // band is a group, and the tie-break is not ours to invent.
      expect(slugs(face.items), ['a', 'b', 'c', 'd', 'e']);
    });

    test('a declared-but-unuploaded series is ordered by its declared count',
        () {
      // No episode rows yet, 50 declared: it leads rather than being read as 0
      // and thrown off the face for being short when it is not.
      final face = orderFace([
        series('uploaded-ten', episodes: 10),
        series('declared-fifty', episodes: 0, declared: 50),
      ]);
      expect(slugs(face.items), ['declared-fifty', 'uploaded-ten']);
      expect(face.dropped, 0);
      expect(faceBand(series('declared-fifty', episodes: 0, declared: 50)), 0);
    });

    test('the row count wins over the declared total when both are present',
        () {
      // Declared 70, only 3 rows uploaded: it is a three-episode series on the
      // face today, whatever the dashboard promised.
      final face = orderFace([
        series('declared-seventy', episodes: 3, declared: 70),
        series('ten', episodes: 10),
      ]);
      expect(slugs(face.items), ['ten']);
      expect(face.dropped, 1);
    });

    test('exactly four episodes is on the face, exactly three is not', () {
      expect(faceEpisodeCount(series('four', episodes: 4)), 4);
      expect(orderFace([series('four', episodes: 4)]).items, hasLength(1));
      expect(orderFace([series('three', episodes: 3)]).items, isEmpty);
      expect(orderFace([series('three', episodes: 3)]).dropped, 1);
    });
  });

  group('refilling a shelf the rule emptied', () {
    test('a short shelf is topped up to the size the server sent', () async {
      final asks = <int>[];
      final filled = await fillFaceShelf(
        target: 10,
        have: [series('a', episodes: 50), series('b', episodes: 10)],
        fetch: (limit) async {
          asks.add(limit);
          return [
            for (var i = 0; i < 10; i++) series('p$i', episodes: 60 + i),
            series('a', episodes: 50), // already on the shelf
          ];
        },
      );
      expect(filled, hasLength(10));
      expect(asks, [20], reason: 'one pool of twice the target was enough');
      expect(slugs(filled).toSet().length, 10, reason: 'no duplicate ids');
      expect(filled.first.slug, 'a',
          reason: 'a 50-episode series still leads a band of 60s');
      expect(slugs(filled), contains('b'));
    });

    test('the pool doubles when one round is not enough, and stops when the '
        'source runs out', () async {
      final asks = <int>[];
      final filled = await fillFaceShelf(
        target: 10,
        have: [series('a', episodes: 50)],
        fetch: (limit) async {
          asks.add(limit);
          // A full page that is almost all three-episode series: one survivor
          // per round, so the shelf keeps asking. At 80 the source ends.
          if (limit >= 80) return [series('end', episodes: 20)];
          return [
            for (var i = 0; i < limit - 1; i++)
              series('short$limit-$i', episodes: 2),
            series('keep$limit', episodes: 20),
          ];
        },
      );
      expect(asks, [20, 40, 80],
          reason: 'the pool doubles, and a short page ends it');
      expect(slugs(filled), ['a', 'keep20', 'keep40', 'end'],
          reason: 'every keeper, in face order, and nothing that was filtered');
    });

    test('a whole shelf is not refilled at all', () async {
      var asked = 0;
      final have = [for (var i = 0; i < 10; i++) series('s$i', episodes: 40)];
      final filled = await fillFaceShelf(
        target: 10,
        have: have,
        fetch: (limit) async {
          asked++;
          return const [];
        },
      );
      expect(asked, 0);
      expect(filled, hasLength(10));
    });

    test('the refilled shelf is put back in face order', () async {
      final filled = await fillFaceShelf(
        target: 3,
        have: [series('small', episodes: 5)],
        fetch: (limit) async => [series('big', episodes: 70)],
      );
      expect(slugs(filled), ['big', 'small']);
    });
  });

  group('face sections', () {
    HomeSectionModel shelf(String id, SectionType type, List<SeriesModel> items) =>
        HomeSectionModel(
            id: id, slug: id, title: id, sectionType: type, items: items);

    test('every shelf is ordered and the drop is counted across the face', () {
      final face = orderFaceSections([
        shelf('for-you', SectionType.forYou,
            [series('three', episodes: 3), series('sixty', episodes: 60)]),
        shelf('hot', SectionType.hotGrid,
            [series('five', episodes: 5), series('two', episodes: 2)]),
      ]);
      expect(slugs(face.sections[0].items), ['sixty']);
      expect(slugs(face.sections[1].items), ['five']);
      expect(face.dropped, 2);
    });

    test('a shelf left with nothing keeps its place on the face', () {
      // The app drops an empty shelf at render time; the rule does not remove
      // the section itself, so the feed's own structure stays the server's.
      final face = orderFaceSections([
        shelf('for-you', SectionType.forYou, [series('three', episodes: 3)]),
      ]);
      expect(face.sections, hasLength(1));
      expect(face.sections.single.items, isEmpty);
      expect(face.dropped, 1);
    });

    test('a genre grid is a menu, not a shelf, and is untouched', () {
      final grid = shelf('genres', SectionType.genreGrid, const []);
      final face = orderFaceSections([grid]);
      expect(face.sections.single.id, 'genres');
      expect(face.sections.single.items, isEmpty);
      expect(face.dropped, 0);
    });
  });
}
