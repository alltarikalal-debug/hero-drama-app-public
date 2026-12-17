import 'package:drama_now/services/arena/arena_watch_clock.dart';
import 'package:drama_now/services/arena/arena_ladder.dart';
import 'package:drama_now/services/missions/watch_log.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A scrubbed episode must not count as finished - anywhere.
///
/// The player's end handler fires at `pos >= dur - 1`, which a scrubber can
/// reach. The missions log has always refused it; the Arena clock now refuses
/// it at the door, and this proves the counter, the completion bonus power and
/// the ladder award all stay put.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('three scrubbed episodes move nothing', () async {
    await ArenaWatchClock.instance.ensureLoaded();
    final ledger = await ArenaLadderLedger.open();
    await ledger.capture();

    final viewsBefore = ArenaWatchClock.instance.rawViewsThisRound();
    final wpBefore = ArenaWatchClock.instance.wpThisRound();
    final pointsBefore = ledger.seasonPoints;

    // 100-second runtime, 5 seconds played: a scrub to the end.
    for (final id in ['ep-a', 'ep-b', 'ep-c']) {
      ArenaWatchClock.instance.onEpisodeComplete(
        episodeId: id,
        seriesId: 'series-1',
        runtimeSeconds: 100,
        playedSeconds: 5,
      );
    }

    expect(ArenaWatchClock.instance.rawViewsThisRound(), viewsBefore,
        reason: 'a scrubbed episode counted as a view');
    expect(ArenaWatchClock.instance.wpThisRound(), wpBefore,
        reason: 'a scrubbed episode paid completion power');
    await ledger.capture();
    expect(ledger.seasonPoints, pointsBefore,
        reason: 'a scrubbed episode moved the ladder');
  });

  test('a real finish still counts, once', () async {
    await ArenaWatchClock.instance.ensureLoaded();
    final viewsBefore = ArenaWatchClock.instance.rawViewsThisRound();
    final wpBefore = ArenaWatchClock.instance.wpThisRound();

    ArenaWatchClock.instance.onEpisodeComplete(
      episodeId: 'ep-real',
      seriesId: 'series-1',
      runtimeSeconds: 100,
      playedSeconds: WatchLog.finishFloorPct, // exactly at the floor
    );
    expect(ArenaWatchClock.instance.rawViewsThisRound(), viewsBefore + 1,
        reason: 'a finished episode did not count');
    expect(ArenaWatchClock.instance.wpThisRound() >= wpBefore, isTrue,
        reason: 'a finished episode paid less power than before');

    // The same episode again in the same day is not a second view.
    ArenaWatchClock.instance.onEpisodeComplete(
      episodeId: 'ep-real',
      seriesId: 'series-1',
      runtimeSeconds: 100,
      playedSeconds: 100,
    );
    expect(ArenaWatchClock.instance.rawViewsThisRound(), viewsBefore + 1,
        reason: 'one episode counted twice');
  });

  test('one second under the floor does not count', () async {
    await ArenaWatchClock.instance.ensureLoaded();
    final viewsBefore = ArenaWatchClock.instance.rawViewsThisRound();
    ArenaWatchClock.instance.onEpisodeComplete(
      episodeId: 'ep-edge',
      seriesId: 'series-1',
      runtimeSeconds: 100,
      playedSeconds: WatchLog.finishFloorPct - 1,
    );
    expect(ArenaWatchClock.instance.rawViewsThisRound(), viewsBefore,
        reason: 'the floor is off by one');
  });
}
