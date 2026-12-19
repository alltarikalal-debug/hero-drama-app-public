import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/series_model.dart';

void main() {
  group('EpisodeModel.fromJson', () {
    test('parses a full payload', () {
      final ep = EpisodeModel.fromJson({
        'id': 'ep-1',
        'seriesId': 'sr-1',
        'seasonId': 'sn-1',
        'seasonNumber': 2,
        'episodeNumber': 7,
        'title': 'The Reveal',
        'description': 'Things happen',
        'thumbnailUrl': 'https://example.com/t.jpg',
        'durationSeconds': 95,
        'isFree': false,
        'coinCost': 30,
        'isVipOnly': true,
        'isUnlocked': false,
        'publishedAt': '2026-01-15T10:00:00.000Z',
        // Retired by the API: the parser must ignore them, not trip on them.
        'viewCount': 1234,
        'sortOrder': 3,
      });
      expect(ep.id, 'ep-1');
      expect(ep.seriesId, 'sr-1');
      expect(ep.seasonNumber, 2);
      expect(ep.episodeNumber, 7);
      expect(ep.title, 'The Reveal');
      expect(ep.durationSeconds, 95);
      expect(ep.isFree, isFalse);
      expect(ep.coinCost, 30);
      expect(ep.isVipOnly, isTrue);
      expect(ep.isUnlocked, isFalse);
      expect(ep.isLocked, isTrue);
      expect(ep.publishedAt, isNotNull);
    });

    test('applies defaults for a minimal payload', () {
      final ep = EpisodeModel.fromJson({
        'id': 'ep-2',
        'seriesId': 'sr-1',
        'episodeNumber': 1,
      });
      expect(ep.seasonNumber, 1);
      expect(ep.isFree, isTrue);
      expect(ep.coinCost, 0);
      expect(ep.isVipOnly, isFalse);
      // Register item 55: silence about the lock is not permission to play.
      // This used to default to isFree (and isFree to true), so a minimal
      // payload unlocked everything. The entitlement service still plays a
      // zero-cost episode; a priced one now reads locked.
      expect(ep.isUnlocked, isFalse);
      expect(ep.displayTitle, 'Episode 1');
      expect(ep.durationLabel, '00:00');
    });

    test('paid episode without explicit unlock reads as locked', () {
      final ep = EpisodeModel.fromJson({
        'id': 'ep-3',
        'seriesId': 'sr-1',
        'episodeNumber': 5,
        'isFree': false,
        'coinCost': 20,
      });
      expect(ep.isUnlocked, isFalse);
      expect(ep.isLocked, isTrue);
    });

    test('durationLabel formats mm:ss', () {
      final ep = EpisodeModel.fromJson({
        'id': 'ep-4',
        'seriesId': 'sr-1',
        'episodeNumber': 1,
        'durationSeconds': 84,
      });
      expect(ep.durationLabel, '01:24');
    });

    test('displayTitle prefers provided title', () {
      final ep = EpisodeModel.fromJson({
        'id': 'ep-5',
        'seriesId': 'sr-1',
        'episodeNumber': 9,
        'title': 'Finale',
      });
      expect(ep.displayTitle, 'Finale');
    });
  });

  group('SeriesModel.fromJson', () {
    test('parses nested genre and tag objects', () {
      final s = SeriesModel.fromJson({
        'id': 'sr-1',
        'slug': 'my-drama',
        'title': 'My Drama',
        'synopsis': 'A story',
        'Genre': {'name': 'Romance'},
        'SeriesTag': [
          {'tag': 'sweet'},
          {'tag': 'ceo'},
        ],
        'totalEpisodes': 40,
        'totalSeasons': 1,
        'language': 'zh',
        'dubLanguages': ['en', 'ar'],
        'viewCount': 999,
      });
      expect(s.id, 'sr-1');
      expect(s.title, 'My Drama');
      expect(s.genreName, 'Romance');
      expect(s.tags, ['sweet', 'ceo']);
      expect(s.totalEpisodes, 40);
      expect(s.dubLanguages, ['en', 'ar']);
    });

    test('parses flat genreName and string tags', () {
      final s = SeriesModel.fromJson({
        'id': 'sr-2',
        'title': 'Flat',
        'genreName': 'Revenge',
        'tags': ['urban', ''],
      });
      expect(s.genreName, 'Revenge');
      expect(s.tags, ['urban']); // empty strings dropped
      expect(s.language, 'en'); // default
      expect(s.totalSeasons, 1); // default
    });

    test('rewrites legacy media URLs onto the CDN', () {
      final s = SeriesModel.fromJson({
        'id': 'sr-3',
        'title': 'Legacy',
        'coverImageUrl':
            'https://pub-2ca1e220b7d244b9886dced560404a04.r2.dev/covers/a.jpg',
      });
      expect(
        s.coverImageUrl,
        'https://content.morningstarcode.com/covers/a.jpg',
      );
    });

    test('leaves unrelated URLs untouched', () {
      final s = SeriesModel.fromJson({
        'id': 'sr-4',
        'title': 'Plain',
        'coverImageUrl': 'https://images.unsplash.com/photo-1',
      });
      expect(s.coverImageUrl, 'https://images.unsplash.com/photo-1');
    });
  });

  group('SeriesModel cover state', () {
    // Muse is importing series that have episodes and no art. The server sends
    // hasCover and incomplete so a tile can draw the deliberate placeholder
    // instead of the broken-image fallback, which reads as a broken app rather
    // than as art that has not arrived.
    test('hasCover and incomplete are read when the payload carries them', () {
      final s = SeriesModel.fromJson({
        'id': 'series-r2-900',
        'slug': 'no-art-yet',
        'title': 'No Art Yet',
        'coverImageUrl': null,
        'hasCover': false,
        'incomplete': true,
      });
      expect(s.hasCover, isFalse);
      expect(s.incomplete, isTrue);
      expect(s.needsPlaceholderArt, isTrue);
    });

    test('an older payload with a cover behaves as it always did', () {
      final s = SeriesModel.fromJson({
        'id': 'series-r2-427',
        'slug': 'billionaire',
        'title': 'Billionaire',
        'coverImageUrl': 'https://media.example/poster.jpg',
      });
      expect(s.hasCover, isTrue, reason: 'derived from the URL when the field is absent');
      expect(s.incomplete, isFalse);
      expect(s.needsPlaceholderArt, isFalse);
    });

    // The trap this pins: `incomplete` is true for 85 of the 100 rows in a
    // discover page, because it means "no cover OR no playable episode" and the
    // metadata-only catalogue has no episodes. A tile that read it would badge
    // most of the catalogue as coming soon. Art state comes from hasCover only.
    test('a covered series with no episodes does not ask for placeholder art', () {
      final s = SeriesModel.fromJson({
        'id': 'series-site-106',
        'slug': 'metadata-only-with-art',
        'title': 'Metadata Only',
        'coverImageUrl': 'https://media.example/poster.jpg',
        'hasCover': true,
        'incomplete': true,
      });
      expect(s.hasCover, isTrue);
      expect(s.incomplete, isTrue, reason: 'still parsed, still internal');
      expect(s.needsPlaceholderArt, isFalse,
          reason: 'incomplete must never drive the art state');
    });

    test('a payload with neither cover nor hero still asks for the placeholder', () {
      final s = SeriesModel.fromJson({
        'id': 'series-r2-901',
        'slug': 'bare',
        'title': 'Bare',
      });
      expect(s.hasCover, isFalse);
      expect(s.posterUrl, isNull);
      expect(s.needsPlaceholderArt, isTrue);
    });
  });
}
