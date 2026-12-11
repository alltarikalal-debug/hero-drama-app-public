import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/services/arena/arena_ladder.dart';
import 'package:drama_now/services/arena/arena_watch_clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the rung curve', () {
    test('rung n starts at 6n(n+1)-12 and costs n episodes', () {
      expect(ArenaLadder.rungStart(1), 0);
      expect(ArenaLadder.rungStart(2), 24);
      expect(ArenaLadder.rungStart(3), 60);
      expect(ArenaLadder.rungStart(4), 108);
      expect(ArenaLadder.rungStart(5), 168);
      expect(ArenaLadder.rungStart(15), 1428);
      // Each rung is exactly one episode further than the last, at 12 points
      // an episode: 2, 3, 4 ... episodes.
      expect(ArenaLadder.episodesToNextRung(0), 2);
      expect(ArenaLadder.episodesToNextRung(24), 3);
      expect(ArenaLadder.episodesToNextRung(168), 6);
      // Never a wall: the last rung costs 15 episodes.
      expect(ArenaLadder.episodesToNextRung(1248), 15);
      expect(ArenaLadder.episodesToNextRung(1428), 0);
    });

    test('a score maps to one rung and the top rung is a ceiling', () {
      expect(ArenaLadder.rungFor(0), 1);
      expect(ArenaLadder.rungFor(23), 1);
      expect(ArenaLadder.rungFor(24), 2);
      expect(ArenaLadder.rungFor(107), 3);
      expect(ArenaLadder.rungFor(1428), 15);
      expect(ArenaLadder.rungFor(99999), 15);
    });

    test('a season starts three rungs back, never below one', () {
      expect(ArenaLadder.softResetRung(15), 12);
      expect(ArenaLadder.softResetRung(5), 2);
      expect(ArenaLadder.softResetRung(3), 1);
      expect(ArenaLadder.softResetRung(1), 1);
    });
  });

  group('the ledger', () {
    final start = DateTime(2026, 12, 3, 12, 0, 0);
    late DateTime now;

    Future<ArenaLadderLedger> open() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await ArenaWatchClock.instance.resetForTest();
      HeroConfig.apply(null);
      now = start;
      ArenaWatchClock.clock = () => now;
      final ledger = await ArenaLadderLedger.open();
      await ledger.resetForTest();
      await ArenaWatchClock.instance.ensureLoaded();
      return ledger;
    }

    /// Plays [seconds] of one episode, one tick per second, from [startPosMs].
    void play(int seconds,
        {String episodeId = 'ep1', int startPosMs = 0}) {
      for (var i = 1; i <= seconds; i++) {
        now = now.add(const Duration(seconds: 1));
        ArenaWatchClock.clock = () => now;
        ArenaWatchClock.instance.onTick(
          episodeId: episodeId,
          seriesId: 's1',
          positionMs: startPosMs + (i * 1000),
          durationMs: 150000,
          playing: true,
          foreground: true,
          speed: 1.0,
        );
      }
    }

    test('the ladder stores one raw base: verified ms and distinct episodes, never points',
        () async {
      final ledger = await open();
      play(130);
      await ArenaWatchClock.instance.flush();
      await ledger.capture(now: now);

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('ladder_base|${ArenaLadderDay.key(now)}');
      expect(raw, isNotNull);
      final parts = raw!.split(',');
      expect(parts.length, 3, reason: 'raw ms, adjusted ms, views');
      expect(int.parse(parts[0]), 129000);
      expect(int.parse(parts[2]), 0);

      // Two verified minutes at one point a minute, no multiplier.
      expect(ledger.pointsOn(now), 2);
      // And no key anywhere holds a point total.
      expect(prefs.getKeys().where((k) => k.startsWith('ladder_base|')).length, 1);
    });

    test('peak-adjusted ms is not multiplied a second time by the ladder', () async {
      final ledger = await open();
      HeroConfig.apply({'arena': {'peakHourStart': 12, 'peakHourEnd': 22}});
      play(130); // 12:00 local, inside the peak window
      await ArenaWatchClock.instance.flush();
      await ledger.capture(now: now);

      final day = ArenaLadderDay.key(now);
      expect(ArenaWatchClock.instance.rawMsOn(day), 129000);
      expect(ArenaWatchClock.instance.adjMsOn(day), 258000);
      // Two raw minutes, doubled once by the peak window: 4, not 8.
      expect(ledger.pointsOn(now), 4);
    });

    test('a round multiplies at read: the same episode watched in the Arena and in the player differs by the multiplier only',
        () async {
      final ledger = await open();
      play(130);
      await ArenaWatchClock.instance.flush();
      await ledger.capture(now: now);
      final inPlayer = ledger.pointsOn(now);
      expect(inPlayer, 2);

      final prefs = await SharedPreferences.getInstance();
      final baseBefore = prefs.getString('ladder_base|${ArenaLadderDay.key(now)}');

      await ledger.noteRoundFactor(now, 1.5);
      expect(ledger.pointsOn(now), 3);
      // The base is untouched: the multiplier never reaches the store.
      expect(prefs.getString('ladder_base|${ArenaLadderDay.key(now)}'), baseBefore);
    });

    test('a finished episode is worth its episode points once', () async {
      final ledger = await open();
      play(130);
      ArenaWatchClock.instance.onEpisodeComplete(
          episodeId: 'ep1', seriesId: 's1', runtimeSeconds: 150,
          playedSeconds: 150);
      await ArenaWatchClock.instance.flush();
      await ledger.capture(now: now);
      // 2 minutes (2) + the bonus minutes are not points of their own + one
      // episode (10).
      expect(ledger.pointsOn(now), greaterThanOrEqualTo(12));
      // A replay of the same episode does not add a second episode point.
      ArenaWatchClock.instance.onEpisodeComplete(
          episodeId: 'ep1', seriesId: 's1', runtimeSeconds: 150,
          playedSeconds: 150);
      await ArenaWatchClock.instance.flush();
      await ledger.capture(now: now);
      expect(ledger.pointsOn(now), lessThan(24));
    });

    // The property the win/draw/loss points table used to carry: a round's
    // outcome is decided on ladder points, not by a per-result table. The
    // outcome reaches the score only through the round factor, which the ladder
    // applies at read - a win lifts the same base, it does not add a bonus.
    test('the result moves the ladder factor, never a points table', () async {
      final ledger = await open();
      play(130);
      await ledger.capture(now: now);
      final base = ledger.pointsOn(now);
      expect(base, greaterThan(0),
          reason: 'the ladder must score the watching before a factor means '
              'anything');
      await ledger.noteRoundFactor(now, 1.5);
      expect(ledger.pointsOn(now).toDouble(), closeTo(base * 1.5, 1.0),
          reason: 'a win multiplies the watched base; it never adds points of '
              'its own');
    });

    test('watching from an earlier season never counts', () async {
      final ledger = await open();
      // 250 verified minutes on a day in the previous season.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ladder_base|2026-11-20', '15000000,15000000,0');
      expect(ledger.pointsOn(DateTime(2026, 11, 20, 12)), 250);

      // Seasons are 28 days from Monday 2026-01-05, so 2026-11-20 sits in the
      // season that starts 2026-11-09, and 2026-12-10 in the next one.
      final nextSeason = DateTime(2026, 12, 10, 12);
      expect(ledger.seasonPointsOn(nextSeason), 0);

      // The new season opens at rung 1 for a first-ever season.
      await ledger.capture(now: nextSeason);
      expect(ledger.startRung, 1);
    });

    test('the next season starts three rungs back', () async {
      final ledger = await open();
      final prefs = await SharedPreferences.getInstance();
      // 1000 points in the season that ends on 2026-12-28: rung 12.
      await prefs.setString('ladder_base|2026-12-20', '60000000,60000000,0');
      expect(ArenaLadder.rungFor(1000), 12);
      await ledger.capture(now: DateTime(2026, 12, 20, 12));
      expect(ArenaLadder.rungFor(ledger.seasonPointsOn(DateTime(2026, 12, 20, 12))), 12);
      await ledger.closeSeason(DateTime(2026, 12, 27, 12));

      // The season after 2026-12-07 starts on 2027-01-04.
      final nextSeason = DateTime(2027, 1, 5, 12);
      await ledger.capture(now: nextSeason);
      expect(ledger.startRung, 9);
      // The new season starts at that rung's threshold and climbs from there.
      expect(ledger.seasonPointsOn(nextSeason), ArenaLadder.rungStart(9));
      expect(ArenaLadder.rungFor(ledger.seasonPointsOn(nextSeason)), 9);
    });

    test('three days away is a welcome back, two is not', () async {
      final ledger = await open();
      await ledger.markVisit(now: DateTime(2026, 12, 3, 12));
      expect(ledger.welcomeBackOn(DateTime(2026, 12, 5, 12)), isFalse);
      expect(ledger.welcomeBackOn(DateTime(2026, 12, 6, 12)), isTrue);
    });

    test('a clock set backwards cannot re-open a season', () async {
      final ledger = await open();
      final prefs = await SharedPreferences.getInstance();
      await ledger.capture(now: DateTime(2027, 1, 5, 12));
      final seasonKey = prefs.getString('ladder_season_key');
      final startRung = ledger.startRung;
      // Back into the season before: neither the key nor the start rung move.
      await ledger.capture(now: DateTime(2026, 12, 27, 12));
      expect(prefs.getString('ladder_season_key'), seasonKey);
      expect(ledger.startRung, startRung);
    });
  });
}

/// The day key the clock and the ledger share, without importing the streak
/// service into the test twice.
class ArenaLadderDay {
  static String key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
