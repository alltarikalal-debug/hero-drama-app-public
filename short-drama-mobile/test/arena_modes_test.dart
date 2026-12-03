import 'package:drama_now/presentation/arena/arena_match_screen.dart';
import 'package:drama_now/presentation/arena/arena_duel_stage.dart';
import 'package:drama_now/services/arena/arena_modes.dart';
import 'package:drama_now/services/arena/arena_social.dart';
import 'package:drama_now/widgets/pack_character.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a ladder season is four weeks from a Monday', () {
    final start = ladderSeasonStart(DateTime(2026, 1, 20, 15, 30));
    expect(start.weekday, DateTime.monday);
    expect(start, DateTime(2026, 1, 5));
    expect(ladderSeasonEnd(DateTime(2026, 1, 20)), DateTime(2026, 2, 2));
    expect(ladderDaysLeft(DateTime(2026, 1, 5)), 28);
    expect(ladderDaysLeft(DateTime(2026, 1, 20)), 13);
    // The last day still reads 1, never 0.
    expect(ladderDaysLeft(DateTime(2026, 2, 1)), 1);
    // And the next season starts the day after.
    expect(ladderSeasonStart(DateTime(2026, 2, 2)), DateTime(2026, 2, 2));
  });

  test('season points add up and never go negative', () {
    expect(ladderPointsAfter(points: 120, gain: 35), 155);
    expect(ladderPointsAfter(points: 0, gain: 0), 0);
    expect(seasonTier(0), 'Bronze');
    expect(seasonTier(1500), 'Jade');
  });

  test('the group goal counts the house week plus mine and stops at 500', () {
    expect(groupEpisodesTowardGoal(houseEpisodes: 310, mine: 4), 314);
    expect(groupEpisodesTowardGoal(houseEpisodes: 495, mine: 40), 500);
    expect(groupEpisodesTowardGoal(houseEpisodes: 310, mine: -5), 310);
    expect(groupGoalFraction(250), 0.5);
    expect(groupGoalFraction(900), 1.0);
  });

  testWidgets('a ladder round shows the season card', (t) async {
    ArenaDuelStage.animate = false;
    addTearDown(() => ArenaDuelStage.animate = true);
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{'soc_season': 320});
    await t.pumpWidget(const MaterialApp(
        home: ArenaMatchScreen(
            opponentName: 'Frost',
            opponentPower: 5,
            modeTitle: 'Ladder',
            modeId: 'ladder')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('arena-ladder-card')), findsOneWidget);
    expect(find.textContaining('320 pts'), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-ladder-days')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-group-card')), findsNothing);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('a group round shows the goal bar with my episodes in it',
      (t) async {
    ArenaDuelStage.animate = false;
    addTearDown(() => ArenaDuelStage.animate = true);
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await t.pumpWidget(const MaterialApp(
        home: ArenaMatchScreen(
            opponentName: 'Frost',
            opponentPower: 5,
            modeTitle: 'Groups',
            modeId: 'groups')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('arena-group-bar')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-group-count')), findsOneWidget);
    expect(find.textContaining('/500 episodes'), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-ladder-card')), findsNothing);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('a challenge round shows neither card', (t) async {
    ArenaDuelStage.animate = false;
    addTearDown(() => ArenaDuelStage.animate = true);
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await t.pumpWidget(const MaterialApp(
        home: ArenaMatchScreen(opponentName: 'Frost', opponentPower: 5)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('arena-ladder-card')), findsNothing);
    expect(find.byKey(const ValueKey('arena-group-card')), findsNothing);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('both fighters play their idle art, not the portrait fallback',
      (t) async {
    ArenaDuelStage.animate = false;
    addTearDown(() => ArenaDuelStage.animate = true);
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await t.pumpWidget(const MaterialApp(
        home: ArenaMatchScreen(
            opponentName: 'Frost', opponentPower: 5, opponentCharId: 'frost')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final views = t
        .widgetList<PackCharacterView>(find.byType(PackCharacterView))
        .where((v) {
      final k = v.key;
      return k is ValueKey && '$k'.contains('match-');
    }).toList();
    expect(views.length, greaterThanOrEqualTo(2),
        reason: 'the match shows two fighters');
    // One view may hold the single animation slot; the opponent used to fall
    // back to the still portrait, a wide crop drawn in a tall box, and showed a
    // cropped face with a fringe.
    expect(views.every((v) => v.parallelAnimation), isTrue,
        reason: 'a fighter in the match is left on the portrait fallback');
    await t.pump(const Duration(seconds: 2));
  });
}
