// A settle that fails must not tell the viewer their round did not happen.
//
// _settle's catch is silent by design - "a failure must not trap the viewer" -
// and its failure mode used to be a card with no coins, no points and no pot,
// which reads as "this round never happened, try again". The configured rates
// cannot reach that state today (a round is ~128 coins against a 2400 ceiling,
// and creditCoins returns a grant with a reason rather than throwing), but the
// rates are config and the catch is code.
//
// The failure is injected by not mocking SharedPreferences: the settle's first
// step opens the social store, which throws, and the catch takes it from there.
// No product seam, no fake ledger, no state the app cannot enter.
import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/arena/arena_duel_stage.dart';
import 'package:drama_now/presentation/arena/arena_match_screen.dart';
import 'package:drama_now/services/arena/arena_watch_clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => ArenaDuelStage.animate = false);
  tearDown(() => ArenaDuelStage.animate = true);

  testWidgets('a failed settle shows the outcome and never the pot',
      (t) async {
    // The store opens normally; the coin door is the thing that fails. The
    // seam is the widget's own, so nothing static is mutated and no test-only
    // branch lives in the settle.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    HeroConfig.apply({'arena': {'episodesPerRound': 3}});
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);

    await ArenaWatchClock.instance.ensureLoaded();
    var now = DateTime(2026, 12, 7, 20);
    ArenaWatchClock.clock = () => now;
    for (var i = 0; i < 3; i++) {
      ArenaWatchClock.instance.onEpisodeComplete(
          episodeId: 'ep$i', seriesId: 's1', runtimeSeconds: 75,
          playedSeconds: 75);
    }

    await t.pumpWidget(MaterialApp(
        home: ArenaMatchScreen(
            opponentName: 'Frost',
            opponentPower: 0,
            modeTitle: 'Groups',
            credit: ({
              required String source,
              required String sourceId,
              required int points,
              required String type,
            }) =>
                throw StateError('the coin door is down'))));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 80));
    }
    await t.tap(find.byKey(const ValueKey('arena-match-watch')));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }

    // The outcome is known before the credit is, so it is on the card.
    expect(find.byKey(const ValueKey('arena-result')), findsOneWidget,
        reason: 'the result card must render even when the settle failed');
    final words = ['VICTORY', 'DEFEAT', 'DRAW'];
    expect(words.any((w) => find.text(w).evaluate().isNotEmpty), isTrue,
        reason: 'the card shows no outcome word at all');

    // Nothing that only a successful settle can produce.
    expect(find.byKey(const ValueKey('arena-result-coins')), findsNothing,
        reason: 'the card claims coins it never paid');
    // By key, not by copy: the pot line's words changed once already, and a
    // test that looks for a phrase goes quietly vacuous when the phrase does.
    expect(find.byKey(const ValueKey('arena-result-pot')), findsNothing,
        reason: 'the card shows the pot as if the round had settled');
    expect(find.byKey(const ValueKey('arena-result-points')), findsNothing,
        reason: 'the card claims a score the ladder never credited');

    // And the way to try again is still there.
    final cta = t.widget<FilledButton>(
        find.byKey(const ValueKey('arena-match-watch')));
    expect(cta.onPressed, isNotNull,
        reason: 'a failed settle must leave the viewer a way forward');

    await t.pump(const Duration(seconds: 2));
  });
}
