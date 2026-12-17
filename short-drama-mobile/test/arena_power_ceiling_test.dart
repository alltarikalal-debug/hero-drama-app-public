// The meter that shows earned power has to be fillable, and nothing may clamp
// it with a number that never occurs.
//
// Two defects lived here. The bar scaled to arenaPowerCeiling (205) while a
// flawless round paid 17, so a perfect round filled 8.3% of the track: a number
// that reads as broken rather than as hard. And the ceiling that did that was
// also the stage's and the fx's denominator, so the power-up moment reported a
// share of 205 too. The ceiling is retired; one scale - what this round can
// yield - is used by the bar, the fighters' glow and the moment.
//
// Both tests assert against values computed from the config, never against a
// string on screen: the ceiling number is deliberately not printed anywhere
// (it read as a target), so a test looking for "205" would be a test of a word.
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

  testWidgets('the retired power ceiling cannot clamp the power bar', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // A dashboard config that still carries the retired key, set low enough to
    // bind if anything read it: 400 s at 10 a minute is 66 earned.
    HeroConfig.apply({
      'arena': {'wpPerMinute': 10, 'powerCeiling': 20, 'episodesPerRound': 3}
    });

    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);

    await ArenaWatchClock.instance.ensureLoaded();
    var now = DateTime(2026, 12, 7, 20);
    ArenaWatchClock.clock = () => now;
    for (var i = 1; i <= 400; i++) {
      now = now.add(const Duration(seconds: 1));
      ArenaWatchClock.instance.onTick(
        episodeId: 'ep1',
        seriesId: 's1',
        positionMs: i * 1000,
        durationMs: 600000,
        playing: true,
        foreground: true,
        speed: 1.0,
      );
    }
    final earned = ArenaWatchClock.instance.wpThisRound();
    // The clock really is over the old ceiling, so a pass here means nothing
    // clamped it rather than that nothing was earned.
    expect(earned, greaterThan(20));

    await t.pumpWidget(const MaterialApp(
        home: ArenaMatchScreen(
            opponentName: 'Frost',
            opponentPower: 0,
            modeTitle: 'Groups')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1200));

    final labelRow = find
        .ancestor(of: find.text('My power'), matching: find.byType(Row))
        .first;
    final values = find
        .descendant(of: labelRow, matching: find.byType(Text))
        .evaluate()
        .map((e) => (e.widget as Text).data)
        .whereType<String>()
        .where((d) => d != 'My power')
        .toList();
    expect(values, isNotEmpty, reason: 'the power row shows no number');
    expect(int.parse(values.first), earned,
        reason: 'the bar shows ${values.first} for $earned earned power: '
            'something clamped it');

    await t.pump(const Duration(seconds: 2));
  });

  test('a flawless round fills the bar it is drawn on', () {
    // The test above applies a rate of 10; HeroConfig is static, so this one
    // starts from the shipped defaults explicitly.
    HeroConfig.apply(<String, Object>{});
    // Every episode watched to the end, at the peak window, on the shipped
    // defaults - the round a player gets for doing everything right.
    final now = DateTime(2026, 12, 7, 20);
    final epSec = HeroConfig.arenaEpisodeMinutes * 60;
    final max = ArenaWatchClock.instance.roundPowerMax(at: now);
    final perfect = HeroConfig.arenaEpisodesPerRound *
        ((epSec - 1 + completionBonusSeconds(epSec)) *
            HeroConfig.arenaPeakMultiplier) *
        HeroConfig.arenaWpPerMinute ~/
        60;
    expect(perfect, greaterThanOrEqualTo(max),
        reason: 'a perfect round pays $perfect against a track of $max: the '
            'meter cannot be filled');
    expect(max, greaterThan(0),
        reason: 'a track of zero divides every bar by zero');
  });
}
