import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/arena/arena_match_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/presentation/arena/arena_duel_stage.dart';
import 'package:drama_now/services/arena/arena_watch_clock.dart';

void main() {
  setUp(() => ArenaDuelStage.animate = false);
  tearDown(() => ArenaDuelStage.animate = true);

  testWidgets('the round has a clock, cheers are capped, and it ends in a result',
      (t) async {
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await t.pumpWidget(const MaterialApp(
        home: ArenaMatchScreen(
            opponentName: 'Frost',
            opponentPower: 0,
            modeTitle: 'Groups')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));

    // The header names the mode that started, and the round has a clock. The
    // title and the round line are separate rows now, so asserting them as one
    // joined string coupled this test to a separator the layout owns.
    expect(find.text('Groups'), findsOneWidget);
    expect(find.textContaining('Round 1 of'), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-round-clock')), findsOneWidget);

    // Three cheers, then no more.
    final cheer = HeroConfig.arenaEmotes().first;
    for (var i = 0; i < 4; i++) {
      final b = find.byKey(ValueKey('arena-cheer-$cheer'));
      if (b.evaluate().isNotEmpty) await t.tap(b);
      await t.pump();
    }
    // The counter became a limit line with a key: the words belong to the
    // design, the key is the contract. The node only renders once the cap is
    // spent, and the buttons go dead with it.
    expect(find.byKey(const ValueKey('arena-cheer-limit')), findsOneWidget);
    final cheerBtn = find.byKey(ValueKey('arena-cheer-$cheer'));
    expect(t.widget<OutlinedButton>(cheerBtn).onPressed, isNull,
        reason: 'a fourth cheer must not look live');

    // The round ends when its own episodes are watched: the episodes are the
    // clock now, so a round with no watching has nothing to settle and
    // advancing wall-clock time no longer ends it. Drive the clock, not the
    // calendar. The property under test is unchanged - the round ends in a
    // result, not a dead screen.
    await ArenaWatchClock.instance.ensureLoaded();
    for (var i = 0; i < HeroConfig.arenaEpisodesPerRound; i++) {
      ArenaWatchClock.instance.onEpisodeComplete(
          episodeId: 'ep$i', seriesId: 's1', runtimeSeconds: 75,
          playedSeconds: 75);
    }
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('arena-result')), findsOneWidget);
    // Cheers pay no power any more, but the three completed episodes pay the
    // completion bonus, so the player is ahead of a 0-power opponent and the
    // result reads VICTORY. The bar and the result still work.
    expect(find.byKey(const ValueKey('arena-result-coins')), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
  });
}
