import 'dart:async';

import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/models/drama/watch_history_model.dart';
import 'package:drama_now/presentation/arena/arena_duel_stage.dart';
import 'package:drama_now/presentation/arena/arena_match_screen.dart';
import 'package:drama_now/services/arena/arena_sound.dart';
import 'package:drama_now/services/arena/arena_watch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

SeriesModel _series(String id) =>
    SeriesModel(id: id, slug: id, title: id, totalEpisodes: 12);

void main() {
  test('the Arena opens the episode the viewer left part-watched', () {
    final pick = arenaWatchPick([
      // Finished: not where the viewer stopped.
      WatchHistoryEntry(
          series: _series('a'),
          episodeNumber: 9,
          positionSeconds: 600,
          durationSeconds: 600,
          completed: true),
      WatchHistoryEntry(
          series: _series('b'),
          episodeNumber: 3,
          positionSeconds: 120,
          durationSeconds: 600),
    ]);
    expect(pick, isNotNull);
    expect(pick!.series.id, 'b');
    expect(pick.startIndex, 2, reason: 'episode 3 is index 2');
  });

  test('nothing part-watched falls back to the catalogue', () {
    expect(arenaWatchPick(const []), isNull);
    expect(
        arenaWatchPick([
          WatchHistoryEntry(
              series: _series('a'),
              episodeNumber: 1,
              positionSeconds: 0,
              durationSeconds: 600)
        ]),
        isNull);
  });

  testWidgets('Watch to power up opens the player instead of the shell',
      (t) async {
    ArenaDuelStage.animate = false;
    addTearDown(() => ArenaDuelStage.animate = true);
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    var opened = 0;
    final gate = Completer<bool>();
    await t.pumpWidget(MaterialApp(
        home: ArenaMatchScreen(
            opponentName: 'Frost',
            opponentPower: 5,
            watchOpener: (ctx) {
              opened++;
              return gate.future;
            })));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));

    await t.ensureVisible(find.byKey(const ValueKey('arena-match-watch')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('arena-match-watch')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(opened, 1, reason: 'the button opens a player, it does not pop out');

    // A second tap while the player is still opening does not open another.
    await t.ensureVisible(find.byKey(const ValueKey('arena-match-watch')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('arena-match-watch')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(opened, 1);
    gate.complete(true);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('a failed Watch to power up leaves the arena music alone',
      (t) async {
    ArenaDuelStage.animate = false;
    addTearDown(() => ArenaDuelStage.animate = true);
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // The lobby (or the Arena hub) underneath already holds the ambient bed.
    ArenaSound.instance.ambientEnter('thunder');
    final before = ArenaSound.instance.ambientRefs;
    await t.pumpWidget(MaterialApp(
        home: ArenaMatchScreen(
            opponentName: 'Frost',
            opponentPower: 5,
            watchOpener: (ctx) async => false)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await t.ensureVisible(find.byKey(const ValueKey('arena-match-watch')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('arena-match-watch')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    // The failed opener pops the match, and its dispose leaves once; the button
    // must not have left on top of that, or the arena music dies under the
    // screens still on screen.
    expect(ArenaSound.instance.ambientRefs, greaterThanOrEqualTo(before),
        reason: 'the failed path took the ambient bed away');
    expect(ArenaSound.instance.playerSilence, 0,
        reason: 'the failed path left the player silence layer on');
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('the arena bed is silenced while the player is open',
      (t) async {
    ArenaDuelStage.animate = false;
    addTearDown(() => ArenaDuelStage.animate = true);
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // The normal path: hub, lobby and match each hold one ambient ref, so the
    // bed would keep playing under the video if the player only left one.
    ArenaSound.instance.ambientEnter('thunder');
    ArenaSound.instance.ambientEnter('thunder');
    final gate = Completer<bool>();
    int silenceWhileOpen = -1;
    await t.pumpWidget(MaterialApp(
        home: ArenaMatchScreen(
            opponentName: 'Frost',
            opponentPower: 5,
            watchOpener: (ctx) {
              silenceWhileOpen = ArenaSound.instance.playerSilence;
              return gate.future;
            })));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await t.ensureVisible(find.byKey(const ValueKey('arena-match-watch')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('arena-match-watch')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(silenceWhileOpen, 1,
        reason: 'the player opened with the arena bed still playing');
    expect(ArenaSound.instance.ambientRefs, greaterThanOrEqualTo(2),
        reason: 'the hub and lobby refs are still held while the player runs');
    expect(ArenaSound.instance.ambientWanted, isNotNull,
        reason: 'silencing the bed threw away the bed the screens still want');
    gate.complete(true);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(ArenaSound.instance.playerSilence, 0,
        reason: 'the bed never came back after the player closed');
    expect(ArenaSound.instance.ambientWanted, isNotNull,
        reason: 'no bed is wanted after the player closed');
    await t.pump(const Duration(seconds: 2));
  });
}
