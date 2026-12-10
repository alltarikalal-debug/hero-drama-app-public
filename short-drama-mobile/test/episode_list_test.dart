// INST-10 Wave 1, batch 1: Episodes.
//
// The episode list behind the player and the detail page: an episode knows its
// own number, its own length and whether it is locked; the list a series
// serves is as long as the series says it is and is numbered from 1; and the
// trial catalogue stays inside the free window, so no bundled episode is
// offered as a paid one.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/drama/drama_service.dart';

EpisodeModel _episode(Map<String, dynamic> extra) => EpisodeModel.fromJson({
      'id': 's1-ep1',
      'seriesId': 's1',
      'episodeNumber': 1,
      ...extra,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = DramaService.instance;

  setUpAll(() async {
    await MockApi.instance.ensureLoaded();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('an episode', () {
    test('falls back to its number when it has no title', () {
      expect(_episode({'title': 'The Trap'}).displayTitle, 'The Trap');
      expect(_episode({'title': ''}).displayTitle, 'Episode 1');
      expect(_episode({'episodeNumber': 7}).displayTitle, 'Episode 7');
    });

    test('reports its length as mm:ss with the minutes padded', () {
      expect(_episode({'durationSeconds': 84}).durationLabel, '01:24');
      expect(_episode({'durationSeconds': 5}).durationLabel, '00:05');
      expect(_episode({'durationSeconds': 600}).durationLabel, '10:00');
      expect(_episode({}).durationLabel, '00:00');
    });

    test('is locked exactly when it is not unlocked', () {
      expect(_episode({'isUnlocked': true}).isLocked, isFalse);
      expect(_episode({'isUnlocked': false}).isLocked, isTrue);
    });

    test('inherits free when the server omits isUnlocked', () {
      expect(_episode({'isFree': true}).isUnlocked, isTrue);
      expect(_episode({'isFree': false}).isUnlocked, isFalse);
      expect(_episode({'isFree': false, 'isUnlocked': true}).isUnlocked, isTrue,
          reason: 'an explicit unlock must beat the free flag');
    });

    test('copyWith changes only what it is given', () {
      final locked = _episode({
        'title': 'Held',
        'coinCost': 30,
        'isFree': false,
        'isUnlocked': false,
        'durationSeconds': 75,
      });
      final unlocked = locked.copyWith(isUnlocked: true);
      expect(unlocked.id, locked.id);
      expect(unlocked.title, locked.title);
      expect(unlocked.coinCost, locked.coinCost);
      expect(unlocked.durationSeconds, locked.durationSeconds);
      expect(unlocked.isUnlocked, isTrue);
      expect(locked.isUnlocked, isFalse, reason: 'copyWith must not mutate');
    });
  });

  group('the list a series serves', () {
    test('is as long as the series says, numbered from 1, ids unique',
        () async {
      final catalogue = (MockApi.instance.respond('GET', '/series',
              {'limit': 1000})!['data']['series'] as List)
          .cast<Map<String, dynamic>>();
      expect(catalogue, isNotEmpty);
      for (final s in catalogue) {
        final id = '${s['id']}';
        final total = (s['totalEpisodes'] as num).toInt();
        final episodes = (await service.fetchEpisodes(id)).requireValue;
        expect(episodes.length, total, reason: '$id episode count');
        expect(episodes.map((e) => e.episodeNumber).toList(),
            [for (var i = 1; i <= total; i++) i],
            reason: '$id numbering');
        expect(episodes.map((e) => e.id).toSet().length, total);
        expect(episodes.map((e) => e.id).toList(),
            [for (var i = 1; i <= total; i++) '$id-ep$i']);
      }
    });

    test('every bundled trial episode is inside the free window', () async {
      final catalogue = (MockApi.instance.respond('GET', '/series',
              {'limit': 1000})!['data']['series'] as List)
          .cast<Map<String, dynamic>>();
      for (final s in catalogue) {
        if (s['trialSet'] != true) continue;
        final episodes =
            (await service.fetchEpisodes('${s['id']}')).requireValue;
        expect(HeroConfig.freeEpisodes >= episodes.length, isTrue,
            reason: '${s['id']} has more episodes than the free window');
        for (final e in episodes) {
          expect(e.isFree, isTrue, reason: '${e.id} is offered as paid');
          expect(e.isUnlocked, isTrue, reason: '${e.id} is locked');
          expect(e.coinCost, 0);
        }
      }
    });

    test('the price ladder only starts charging above the free window', () {
      expect(HeroConfig.episodePrice(1, 60), 0);
      expect(HeroConfig.episodePrice(HeroConfig.freeEpisodes, 60), 0);
      expect(HeroConfig.episodePrice(HeroConfig.freeEpisodes + 1, 60),
          greaterThan(0));
      // A long series ends cheaper than its peak, not more expensive: the price
      // is positional among paid episodes, so episode 60 of 60 is the last
      // entry of the ladder (45), never a repeated peak.
      expect(HeroConfig.episodePrice(60, 60), 45);
    });

    test('every episode carries a real length', () async {
      final catalogue = (MockApi.instance.respond('GET', '/series',
              {'limit': 1000})!['data']['series'] as List)
          .cast<Map<String, dynamic>>();
      for (final s in catalogue) {
        final episodes =
            (await service.fetchEpisodes('${s['id']}')).requireValue;
        for (final e in episodes) {
          expect(e.durationSeconds, isNotNull, reason: '${e.id} has no length');
          expect(e.durationSeconds! > 0, isTrue,
              reason: '${e.id} reports a zero length');
          expect(e.durationLabel, isNot('00:00'));
        }
      }
    });
  });
}
