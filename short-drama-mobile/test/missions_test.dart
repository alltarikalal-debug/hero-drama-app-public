import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/missions/mission_board.dart';
import 'package:drama_now/services/missions/mission_catalog.dart';
import 'package:drama_now/services/missions/watch_log.dart';
import 'package:drama_now/services/missions/watch_snapshot.dart';

/// Missions: the catalogue's shape, the progress maths, the rollover keys and
/// the watch seam's two rules (85% of runtime, one credit per episode a day).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('catalogue', () {
    test('twelve missions, five today, four this week, three long', () {
      expect(kMissions.length, 12);
      expect(kMissions.where((m) => m.scope == MissionScope.daily).length, 5);
      expect(kMissions.where((m) => m.scope == MissionScope.weekly).length, 4);
      expect(kMissions.where((m) => m.scope == MissionScope.lifetime).length, 3);
    });

    test('ids are unique and never empty', () {
      final ids = kMissions.map((m) => m.id).toSet();
      expect(ids.length, kMissions.length);
      expect(ids.every((id) => id.isNotEmpty), isTrue);
    });

    test('daily missions total 60 coins and stay under the games cap', () {
      final daily = kMissions
          .where((m) => m.scope == MissionScope.daily)
          .fold(0, (sum, m) => sum + m.coins);
      expect(daily, kDailyMissionCoins);
      expect(daily, 60);
      // The whole point of the ceiling: missions never dwarf the games.
      expect(kMissionDayCeiling, lessThan(120));
    });

    test('weekly and lifetime totals match their constants', () {
      final weekly = kMissions
          .where((m) => m.scope == MissionScope.weekly)
          .fold(0, (sum, m) => sum + m.coins);
      final lifetime = kMissions
          .where((m) => m.scope == MissionScope.lifetime)
          .fold(0, (sum, m) => sum + m.coins);
      expect(weekly, kWeeklyMissionCoins);
      expect(lifetime, kLifetimeMissionCoins);
    });

    test('every mission has a title, a one-line description and a target', () {
      for (final m in kMissions) {
        expect(m.title.trim(), isNotEmpty, reason: m.id);
        expect(m.description.trim(), isNotEmpty, reason: m.id);
        expect(m.description.contains('\n'), isFalse, reason: m.id);
        expect(m.target, greaterThan(0), reason: m.id);
        expect(m.coins, greaterThan(0), reason: m.id);
      }
    });
  });

  group('progress', () {
    test('each metric reads its own field', () {
      const snapshot = WatchSnapshot(
        seconds: 1250, // 20 minutes
        episodeIds: <String>['a', 'b', 'c'],
        seriesIds: <String>['s1', 's2'],
        worldIds: <String>['xuelian', 'classic'],
        peakEpisodes: 1,
        finishedSeriesIds: <String>['s1'],
        activeDayKeys: <String>['2026-12-01', '2026-12-03'],
      );
      expect(progressFor(MissionMetric.episodes, snapshot), 3);
      expect(progressFor(MissionMetric.minutes, snapshot), 20);
      expect(progressFor(MissionMetric.distinctSeries, snapshot), 2);
      expect(progressFor(MissionMetric.distinctWorlds, snapshot), 2);
      expect(progressFor(MissionMetric.peakEpisodes, snapshot), 1);
      expect(progressFor(MissionMetric.activeDays, snapshot), 2);
      expect(progressFor(MissionMetric.seriesFinished, snapshot), 1);
    });

    test('minutes come from accumulated seconds, floored', () {
      expect(const WatchSnapshot(seconds: 59).minutes, 0);
      expect(const WatchSnapshot(seconds: 60).minutes, 1);
      expect(const WatchSnapshot(seconds: 119).minutes, 1);
    });

    test('merge adds seconds and dedupes episodes, series and worlds', () {
      const a = WatchSnapshot(
        seconds: 600,
        episodeIds: <String>['a', 'b'],
        seriesIds: <String>['s1'],
        worldIds: <String>['classic'],
        peakEpisodes: 1,
        activeDayKeys: <String>['2026-12-01'],
      );
      const b = WatchSnapshot(
        seconds: 600,
        episodeIds: <String>['b', 'c'],
        seriesIds: <String>['s1', 's2'],
        worldIds: <String>['xuelian'],
        peakEpisodes: 2,
        activeDayKeys: <String>['2026-12-02'],
      );
      final merged = a.merge(b);
      expect(merged.seconds, 1200);
      expect(merged.minutes, 20);
      expect(merged.episodeIds, <String>['a', 'b', 'c']);
      expect(merged.seriesIds, <String>['s1', 's2']);
      expect(merged.worldIds, <String>['classic', 'xuelian']);
      expect(merged.peakEpisodes, 3);
      expect(merged.activeDays, 2);
    });
  });

  group('rollover keys', () {
    final thursday = DateTime(2026, 12, 3, 22, 30); // Dec 3 2026 is a Thursday

    test('daily key is the local date and changes at midnight', () {
      expect(periodKeyFor(MissionScope.daily, thursday), '2026-12-03');
      expect(periodKeyFor(MissionScope.daily, DateTime(2026, 12, 4, 0, 1)),
          '2026-12-04');
    });

    test('weekly key is the Monday that starts the week', () {
      expect(periodKeyFor(MissionScope.weekly, thursday), 'W2026-11-30');
      expect(periodKeyFor(MissionScope.weekly, DateTime(2026, 11, 30, 9)),
          'W2026-11-30');
      expect(periodKeyFor(MissionScope.weekly, DateTime(2026, 12, 7, 0, 5)),
          'W2026-12-07');
    });

    test('lifetime key never changes', () {
      expect(periodKeyFor(MissionScope.lifetime, thursday), 'all');
      expect(periodKeyFor(MissionScope.lifetime, DateTime(2030, 1, 1)), 'all');
    });

    test('a claim key is one per mission per period', () {
      final daily = kMissions.firstWhere((m) => m.scope == MissionScope.daily);
      expect(claimKeyFor(daily, thursday), '${daily.id}|2026-12-03');
      expect(claimKeyFor(daily, DateTime(2026, 12, 4)),
          '${daily.id}|2026-12-04');
    });

    test('reset times point at the next boundary', () {
      expect(nextDailyReset(thursday), DateTime(2026, 12, 4));
      expect(nextWeeklyReset(thursday), DateTime(2026, 12, 7));
      // On a Monday the weekly reset is the NEXT Monday, not today.
      expect(nextWeeklyReset(DateTime(2026, 11, 30, 8)), DateTime(2026, 12, 7));
    });
  });

  group('board', () {
    final now = DateTime(2026, 12, 3, 22, 30);

    test('progress, completion and claimability follow the snapshot', () {
      final board = buildBoard(
        snapshots: const <MissionScope, WatchSnapshot>{
          MissionScope.daily: WatchSnapshot(
            seconds: 1500, // 25 minutes
            episodeIds: <String>['e1', 'e2', 'e3'],
            seriesIds: <String>['s1', 's2'],
            worldIds: <String>['classic', 'xuelian'],
            peakEpisodes: 1,
          ),
          MissionScope.weekly: WatchSnapshot(),
          MissionScope.lifetime: WatchSnapshot(),
        },
        claimedKeys: <String>{'d_peak|2026-12-03'},
        now: now,
        coinsEarnedToday: 8,
      );

      final byId = <String, MissionStatus>{
        for (final s in board.statuses) s.def.id: s,
      };

      expect(byId['d_ep3']!.complete, isTrue);
      expect(byId['d_ep3']!.claimable, isTrue);
      expect(byId['d_min20']!.complete, isTrue); // 25 min >= 20
      expect(byId['d_series3']!.complete, isFalse); // only 2 series
      expect(byId['d_worlds2']!.complete, isTrue);
      expect(byId['d_peak']!.complete, isTrue);
      expect(byId['d_peak']!.claimable, isFalse); // already claimed
      expect(byId['w_ep15']!.complete, isFalse);

      expect(board.coinsEarnedToday, 8);
      expect(board.daily.length, 5);
      // d_ep3, d_min20 and d_worlds2 are finished and unclaimed;
      // d_series3 needs a third series and d_peak was already claimed.
      expect(board.claimableCount, 3);
      expect(board.claimableCoins, 15 + 12 + 13);
    });

    test('progress never overshoots the bar or the label', () {
      final board = buildBoard(
        snapshots: const <MissionScope, WatchSnapshot>{
          MissionScope.daily:
              WatchSnapshot(episodeIds: <String>['a', 'b', 'c', 'd', 'e']),
        },
        claimedKeys: const <String>{},
        now: now,
      );
      final three = board.daily.firstWhere((s) => s.def.id == 'd_ep3');
      expect(three.progress, 5);
      expect(three.shownProgress, 3);
      expect(three.fraction, 1.0);
      expect(three.progressLabel, '3/3');
    });

    test('a new period starts unclaimed with no progress', () {
      final board = buildBoard(
        snapshots: const <MissionScope, WatchSnapshot>{
          MissionScope.daily: WatchSnapshot(),
        },
        claimedKeys: <String>{'d_ep3|2026-12-02'}, // yesterday's claim
        now: now,
      );
      final three = board.daily.firstWhere((s) => s.def.id == 'd_ep3');
      expect(three.claimed, isFalse);
      expect(three.progress, 0);
    });

    test('nextUp points at the closest unclaimed step, daily first', () {
      final fresh = buildBoard(
        snapshots: const <MissionScope, WatchSnapshot>{
          MissionScope.daily: WatchSnapshot(),
        },
        claimedKeys: const <String>{},
        now: now,
      );
      // An empty day: one peak-hour episode is the shortest ask (1, not 3).
      expect(fresh.nextUp!.def.id, 'd_peak');

      final afterPeak = buildBoard(
        snapshots: const <MissionScope, WatchSnapshot>{
          MissionScope.daily: WatchSnapshot(),
        },
        claimedKeys: <String>{'d_peak|2026-12-03'},
        now: now,
      );
      // With the peak mission claimed, two worlds is the shortest ask left.
      expect(afterPeak.nextUp!.def.id, 'd_worlds2');
    });
  });

  group('short duration', () {
    test('reads as hours and minutes, not as a timestamp', () {
      expect(shortDuration(const Duration(minutes: 12)), '12m');
      expect(shortDuration(const Duration(hours: 6, minutes: 12)), '6h 12m');
      expect(shortDuration(const Duration(days: 3, hours: 4)), '3d 4h');
      expect(shortDuration(Duration.zero), 'now');
    });
  });

  group('watch seam', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    final at = DateTime(2026, 12, 3, 21, 10);

    test('an episode that played to the end is credited once', () async {
      final log = WatchLog.instance;
      final first = await log.episodeFinished(
        episodeId: 'ep1',
        seriesId: 's1',
        worldId: 'classic',
        playedSeconds: 900,
        runtimeSeconds: 1000,
        at: at,
      );
      expect(first, isTrue);
      final again = await log.episodeFinished(
        episodeId: 'ep1',
        seriesId: 's1',
        worldId: 'classic',
        playedSeconds: 900,
        runtimeSeconds: 1000,
        at: at,
      );
      expect(again, isFalse, reason: 'one credit per episode per day');

      final day = await log.forDay(at);
      expect(day.episodesFinished, 1);
      expect(day.peakEpisodes, 1, reason: '21:10 is inside the peak window');
    });

    test('seeking to the end earns nothing', () async {
      final log = WatchLog.instance;
      final credited = await log.episodeFinished(
        episodeId: 'ep2',
        seriesId: 's1',
        worldId: 'classic',
        playedSeconds: 20, // a seek, not a watch
        runtimeSeconds: 1000,
        at: at,
      );
      expect(credited, isFalse);
      final day = await log.forDay(at);
      expect(day.episodesFinished, 0);
    });

    test('85% is the line', () async {
      final log = WatchLog.instance;
      expect(
        await log.episodeFinished(
          episodeId: 'ep3',
          seriesId: 's1',
          worldId: 'classic',
          playedSeconds: 849,
          runtimeSeconds: 1000,
          at: at,
        ),
        isFalse,
      );
      expect(
        await log.episodeFinished(
          episodeId: 'ep3',
          seriesId: 's1',
          worldId: 'classic',
          playedSeconds: 850,
          runtimeSeconds: 1000,
          at: at,
        ),
        isTrue,
      );
    });

    test('played seconds accumulate into minutes for today and lifetime',
        () async {
      final log = WatchLog.instance;
      await log.addPlayingSeconds(600, at: at);
      await log.addPlayingSeconds(600, at: at);
      expect((await log.forDay(at)).minutes, 20);
      expect((await log.lifetime()).minutes, 20);
    });

    test('the week folds its days and keeps them distinct', () async {
      final log = WatchLog.instance;
      await log.episodeFinished(
        episodeId: 'ep1',
        seriesId: 's1',
        worldId: 'classic',
        playedSeconds: 900,
        runtimeSeconds: 1000,
        at: DateTime(2026, 11, 30, 20, 0), // Monday
      );
      await log.episodeFinished(
        episodeId: 'ep2',
        seriesId: 's1',
        worldId: 'xuelian',
        playedSeconds: 900,
        runtimeSeconds: 1000,
        at: DateTime(2026, 12, 2, 21, 0), // Wednesday
      );
      await log.episodeFinished(
        episodeId: 'ep3',
        seriesId: 's2',
        worldId: 'classic',
        playedSeconds: 900,
        runtimeSeconds: 1000,
        at: DateTime(2026, 12, 3, 9, 0), // Thursday, outside peak
      );

      final week = await log.forWeek(DateTime(2026, 12, 3, 22, 0));
      expect(week.episodesFinished, 3);
      expect(week.activeDays, 3);
      expect(week.distinctSeries, 2);
      expect(week.distinctWorlds, 2);
      expect(week.peakEpisodes, 2);
    });

    test('a series finished flag counts once even across days', () async {
      final log = WatchLog.instance;
      await log.seriesFinished('s9', at: DateTime(2026, 12, 1, 20, 0));
      await log.seriesFinished('s9', at: DateTime(2026, 12, 2, 20, 0));
      expect((await log.lifetime()).seriesFinished, 1);
    });
  });
}
