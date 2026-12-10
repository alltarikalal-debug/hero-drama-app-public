import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/services/arena/arena_watch_clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('verifiedWatchMs', () {
    test('counts real playback at 1x', () {
      expect(
          verifiedWatchMs(
              wallMs: 1000,
              posDeltaMs: 1000,
              playing: true,
              foreground: true,
              speed: 1.0),
          1000);
    });

    test('halves the credit at 2x', () {
      expect(
          verifiedWatchMs(
              wallMs: 1000,
              posDeltaMs: 2000,
              playing: true,
              foreground: true,
              speed: 2.0),
          500);
    });

    test('paused, backgrounded and stalled earn nothing', () {
      expect(
          verifiedWatchMs(
              wallMs: 1000,
              posDeltaMs: 1000,
              playing: false,
              foreground: true,
              speed: 1.0),
          0);
      expect(
          verifiedWatchMs(
              wallMs: 1000,
              posDeltaMs: 1000,
              playing: true,
              foreground: false,
              speed: 1.0),
          0);
      expect(
          verifiedWatchMs(
              wallMs: 1000,
              posDeltaMs: 0,
              playing: true,
              foreground: true,
              speed: 1.0),
          0);
    });

    test('a forward seek earns nothing', () {
      // 20 s jumped in 1 s of wall time at 1x.
      expect(
          verifiedWatchMs(
              wallMs: 1000,
              posDeltaMs: 20000,
              playing: true,
              foreground: true,
              speed: 1.0),
          0);
    });
  });

  group('completionBonusSeconds', () {
    setUp(() => HeroConfig.apply(null));

    test('is half the runtime, inside the floor and ceiling', () {
      expect(completionBonusSeconds(150), 75);
      expect(completionBonusSeconds(10), 20); // floor
      expect(completionBonusSeconds(600), 90); // ceiling
      expect(completionBonusSeconds(0), 0);
    });

    test('follows the dashboard', () {
      HeroConfig.apply({
        'arena': {'completionBonusPct': 25, 'completionBonusMinSec': 5}
      });
      expect(completionBonusSeconds(150), 38);
      expect(completionBonusSeconds(4), 5);
    });
  });

  group('ArenaWatchClock', () {
    final start = DateTime(2026, 12, 3, 12, 0, 0);
    late DateTime now;

    Future<void> open() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await ArenaWatchClock.instance.resetForTest();
      HeroConfig.apply(null);
      now = start;
      ArenaWatchClock.clock = () => now;
      await ArenaWatchClock.instance.ensureLoaded();
    }

    /// Plays [seconds] of one episode, one tick per second.
    void play(int seconds,
        {String episodeId = 'ep1',
        bool playing = true,
        bool foreground = true,
        double speed = 1.0,
        int startPosMs = 0}) {
      for (var i = 1; i <= seconds; i++) {
        now = now.add(const Duration(seconds: 1));
        ArenaWatchClock.clock = () => now;
        ArenaWatchClock.instance.onTick(
          episodeId: episodeId,
          seriesId: 's1',
          positionMs: startPosMs + (i * 1000 * speed).round(),
          durationMs: 75000,
          playing: playing,
          foreground: foreground,
          speed: speed,
        );
      }
    }

    setUp(open);

    test('a watched minute is a point of power', () async {
      play(130);
      expect(ArenaWatchClock.instance.wpThisRound(), 2);
    });

    test('a paused minute earns nothing', () async {
      play(120, playing: false);
      expect(ArenaWatchClock.instance.wpThisRound(), 0);
      expect(ArenaWatchClock.instance.viewsToday(), 0);
    });

    test('a finished episode pays its bonus once per day', () async {
      ArenaWatchClock.instance.onEpisodeComplete(
          episodeId: 'ep1', seriesId: 's1', runtimeSeconds: 75,
          playedSeconds: 75);
      ArenaWatchClock.instance.onEpisodeComplete(
          episodeId: 'ep1', seriesId: 's1', runtimeSeconds: 75,
          playedSeconds: 75);
      expect(ArenaWatchClock.instance.viewsToday(), 1);
      // 37 s of bonus, under the 60 s a minute needs: no power yet.
      expect(ArenaWatchClock.instance.wpToday(), 0);
      play(60);
      expect(ArenaWatchClock.instance.wpToday(), 1);
    });

    // The round is bounded by its own episodes now. The old viewsPerRoundCap
    // (default 8) could never bind on a three-episode round, and a limit that
    // cannot bind is worse than no limit. The property is unchanged - views
    // credited in a round cannot exceed what the round is made of - only the
    // bound moved from a key to the round's length.
    test('views per round are capped at the round length', () async {
      HeroConfig.apply({'arena': {'episodesPerRound': 2}});
      for (var i = 0; i < 5; i++) {
        ArenaWatchClock.instance.onEpisodeComplete(
            episodeId: 'ep$i', seriesId: 's1', runtimeSeconds: 75,
          playedSeconds: 75);
      }
      expect(ArenaWatchClock.instance.rawViewsThisRound(), 5);
      expect(ArenaWatchClock.instance.viewsThisRound(), 2);
    });

    // roundPowerCap is retired with the 30-minute round: the opponent is a
    // fraction of the round's own yield, and a cap that cannot bind is worse
    // than no cap. arenaPowerCeiling is retired with it: the meter scales to
    // roundPowerMax(), which this file tests, and the bar it draws is asserted
    // in arena_power_ceiling_test.dart.

    test('the day rolls forward and clears the day tally', () async {
      play(120);
      expect(ArenaWatchClock.instance.wpToday(), 1);
      now = now.add(const Duration(days: 1));
      ArenaWatchClock.clock = () => now;
      play(1);
      expect(ArenaWatchClock.instance.viewsToday(), 0);
      expect(ArenaWatchClock.instance.wpToday(), 0);
    });

    test('a clock set backwards cannot re-open yesterday', () async {
      play(120);
      final day = ArenaWatchClock.instance.dayId;
      now = now.subtract(const Duration(days: 2));
      ArenaWatchClock.clock = () => now;
      play(1);
      expect(ArenaWatchClock.instance.dayId, day);
    });

    test('the round clock starts with the first watched second', () async {
      expect(ArenaWatchClock.instance.roundStartedAt(), isNull);
      play(10);
      expect(ArenaWatchClock.instance.roundStartedAt(), isNotNull);
    });

    test('pace7 is 1.0 with no history and follows the peak window', () async {
      expect(ArenaWatchClock.instance.pace7(), 1.0);
      HeroConfig.apply({'arena': {'peakHourStart': 12, 'peakHourEnd': 22}});
      play(120); // 12:00 local, inside the peak window
      expect(ArenaWatchClock.instance.pace7(), greaterThan(1.5));
    });

    test('the visit bar fills from watching an episode', () async {
      ArenaWatchClock.instance.beginSession();
      play(130);
      expect(ArenaWatchClock.instance.sessionWp(), 2);
      expect(ArenaWatchClock.instance.sessionViews(), 0);
    });

    test('replaying the same episode in one visit earns nothing', () async {
      ArenaWatchClock.instance.beginSession();
      play(130);
      expect(ArenaWatchClock.instance.sessionWp(), 2);
      // Same episode again from the top, same visit.
      play(130, startPosMs: 0);
      expect(ArenaWatchClock.instance.sessionWp(), 2);
      // The round tally is not the visit bar: the watching was real, and the
      // round and day caps already bound it.
      expect(ArenaWatchClock.instance.wpThisRound(), greaterThan(2));
    });

    test('a second episode still moves the bar', () async {
      ArenaWatchClock.instance.beginSession();
      play(130);
      final after = ArenaWatchClock.instance.sessionWp();
      play(130, episodeId: 'ep2');
      expect(ArenaWatchClock.instance.sessionWp(), greaterThan(after));
    });

    test('leaving an episode and coming back earns nothing more', () async {
      ArenaWatchClock.instance.beginSession();
      play(60);
      play(60, episodeId: 'ep2');
      final after = ArenaWatchClock.instance.sessionWp();
      expect(after, greaterThan(0));
      play(60); // back to ep1, which is already spent this visit
      expect(ArenaWatchClock.instance.sessionWp(), after);
    });

    test('a finished episode counts one view per visit', () async {
      ArenaWatchClock.instance.beginSession();
      ArenaWatchClock.instance.onEpisodeComplete(
          episodeId: 'ep1', seriesId: 's1', runtimeSeconds: 75,
          playedSeconds: 75);
      ArenaWatchClock.instance.onEpisodeComplete(
          episodeId: 'ep1', seriesId: 's1', runtimeSeconds: 75,
          playedSeconds: 75);
      expect(ArenaWatchClock.instance.sessionViews(), 1);
      // And its watch time no longer feeds the bar this visit.
      play(130);
      expect(ArenaWatchClock.instance.sessionWp(), 0);
    });

    test('a new visit opens the bar again', () async {
      ArenaWatchClock.instance.beginSession();
      play(130);
      expect(ArenaWatchClock.instance.sessionWp(), 2);
      ArenaWatchClock.instance.beginSession();
      expect(ArenaWatchClock.instance.sessionWp(), 0);
      play(130, episodeId: 'ep3');
      expect(ArenaWatchClock.instance.sessionWp(), 2);
    });
  });
}
