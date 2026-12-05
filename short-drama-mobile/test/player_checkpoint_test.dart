// INST-8: the player's watch-progress checkpoint contract.
//
// The player banks progress through WatchLog and nothing else (see
// episode_player_screen.dart: _queueCheckpoint/_runCheckpoint ->
// WatchLog.addPlayingSeconds / episodeFinished / seriesFinished). These tests
// pin what that seam is allowed to record, so a change in the player's
// checkpoint behaviour has to show up here:
//   - seconds only ever grow, never for a non-positive delta;
//   - per-day and lifetime totals agree, and days stay separate;
//   - an episode counts once per day, and only at >= 85% of its runtime;
//   - the late-evening peak window is 20:00-22:59 only;
//   - a series end is remembered once.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/checkin_streak.dart' show dayKey;
import 'package:drama_now/services/missions/watch_log.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final log = WatchLog.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  final morning = DateTime(2026, 12, 4, 9, 15);
  final evening = DateTime(2026, 12, 4, 20, 30);
  final nextDay = DateTime(2026, 12, 5, 9, 15);

  group('addPlayingSeconds', () {
    test('ignores a zero or negative delta', () async {
      await log.addPlayingSeconds(0, at: morning);
      await log.addPlayingSeconds(-30, at: morning);

      expect((await log.forDay(morning)).seconds, 0);
      expect((await log.lifetime()).seconds, 0);
    });

    test('accumulates per day and in the lifetime total', () async {
      await log.addPlayingSeconds(30, at: morning);
      await log.addPlayingSeconds(45, at: morning);

      expect((await log.forDay(morning)).seconds, 75);
      expect((await log.lifetime()).seconds, 75);
    });

    test('keeps days separate but adds both to the lifetime total', () async {
      await log.addPlayingSeconds(60, at: morning);
      await log.addPlayingSeconds(90, at: nextDay);

      expect((await log.forDay(morning)).seconds, 60);
      expect((await log.forDay(nextDay)).seconds, 90);
      expect((await log.lifetime()).seconds, 150);
      expect((await log.forDay(nextDay)).activeDayKeys, isEmpty);
    });

    test('the week view merges the days it covers', () async {
      await log.addPlayingSeconds(60, at: morning);
      await log.addPlayingSeconds(90, at: nextDay);

      expect((await log.forWeek(nextDay)).seconds, 150);
      expect((await log.forWeek(morning)).seconds, 60);
    });
  });

  group('episodeFinished', () {
    Future<bool> finish({
      String episodeId = 'ep-1',
      String seriesId = 'se-1',
      String worldId = 'w-1',
      int played = 100,
      int runtime = 100,
      bool seriesComplete = false,
      DateTime? at,
    }) =>
        log.episodeFinished(
          episodeId: episodeId,
          seriesId: seriesId,
          worldId: worldId,
          playedSeconds: played,
          runtimeSeconds: runtime,
          seriesComplete: seriesComplete,
          at: at ?? morning,
        );

    test('rejects empty ids and a non-positive runtime', () async {
      expect(await finish(episodeId: ''), isFalse);
      expect(await finish(seriesId: ''), isFalse);
      expect(await finish(runtime: 0), isFalse);
      expect((await log.forDay(morning)).episodeIds, isEmpty);
    });

    test('needs 85% of the runtime, not less', () async {
      expect(await finish(played: 84, runtime: 100), isFalse);
      expect((await log.forDay(morning)).episodeIds, isEmpty);

      expect(await finish(played: 85, runtime: 100), isTrue);
      expect((await log.forDay(morning)).episodeIds, ['ep-1']);
    });

    test('an episode counts once per day', () async {
      expect(await finish(), isTrue);
      expect(await finish(), isFalse);

      final day = await log.forDay(morning);
      expect(day.episodeIds, ['ep-1']);
      expect((await log.lifetime()).episodeIds.length, 1);
    });

    test('the same episode counts again on a new day', () async {
      expect(await finish(), isTrue);
      expect(await finish(at: nextDay), isTrue);

      expect((await log.forDay(morning)).episodeIds, ['ep-1']);
      expect((await log.forDay(nextDay)).episodeIds, ['ep-1']);
      expect((await log.lifetime()).episodeIds.length, 2);
    });

    test('only 20:00-22:59 counts toward the evening peak', () async {
      expect(await finish(episodeId: 'ep-morning', at: morning), isTrue);
      expect((await log.forDay(morning)).peakEpisodes, 0);

      expect(await finish(episodeId: 'ep-evening', at: evening), isTrue);
      expect((await log.forDay(evening)).peakEpisodes, 1);

      final at2300 = DateTime(2026, 12, 4, 23, 0);
      expect(await finish(episodeId: 'ep-late', at: at2300), isTrue);
      expect((await log.forDay(at2300)).peakEpisodes, 1);
    });

    test('a completed series is remembered once', () async {
      expect(await finish(episodeId: 'ep-a', seriesComplete: true), isTrue);
      expect(await finish(episodeId: 'ep-b', seriesComplete: true), isTrue);

      final day = await log.forDay(morning);
      expect(day.finishedSeriesIds, ['se-1']);
      expect((await log.lifetime()).finishedSeriesIds, ['se-1']);
    });

    test('an unfinished series is not recorded as finished', () async {
      expect(await finish(), isTrue);
      expect((await log.forDay(morning)).finishedSeriesIds, isEmpty);
    });

    test('the day remembers its own key once it holds an episode', () async {
      expect(await finish(), isTrue);
      expect((await log.forDay(morning)).activeDayKeys, [dayKey(morning)]);
    });
  });

  group('seriesFinished', () {
    test('records the series without inventing an episode', () async {
      await log.seriesFinished('se-9', at: morning);

      final day = await log.forDay(morning);
      expect(day.finishedSeriesIds, ['se-9']);
      expect(day.episodeIds, isEmpty);
      expect((await log.lifetime()).finishedSeriesIds, ['se-9']);
    });

    test('is idempotent and ignores an empty id', () async {
      await log.seriesFinished('se-9', at: morning);
      await log.seriesFinished('se-9', at: morning);
      await log.seriesFinished('', at: morning);

      expect((await log.forDay(morning)).finishedSeriesIds, ['se-9']);
    });
  });
}
