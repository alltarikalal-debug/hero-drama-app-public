import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/presentation/arena/arena_social_screen.dart';
import 'package:drama_now/services/arena/arena_social.dart';

void main() {
  duoTests();
  test('power is capped', () {
    expect(challengePower(minutes: 999, episodes: 99, streak: 99), 300);
    expect(challengePower(minutes: 10, episodes: 2, streak: 3), 26);
  });
  test('tiers and rounds', () {
    expect(seasonTier(0), 'Bronze');
    expect(seasonTier(1600), 'Jade');
    expect(roundIndex(DateTime(2026, 1, 1, 17)), 2);
    expect(opponentPower('k'), opponentPower('k'));
  });
  test('store: friend needs mutual follow, daily emote once', () async {
    SharedPreferences.setMockInitialValues({});
    final s = await ArenaSocialStore.open();
    final ps = seedSocialPlayers();
    final mutual = ps.firstWhere((p) => p.followsMe);
    final oneWay = ps.firstWhere((p) => !p.followsMe);
    await s.toggleFollow(mutual.id);
    await s.toggleFollow(oneWay.id);
    expect(s.isFriend(mutual), true);
    expect(s.isFriend(oneWay), false);
    final d = DateTime(2026, 5, 5);
    expect(await s.sendEmote(mutual.id, d), true);
    expect(await s.sendEmote(mutual.id, d), false);
    expect(await s.sendEmote(mutual.id, d.add(const Duration(days: 1))), true);
    expect(await s.sendGift(mutual.id, d), true);
    expect(await s.sendGift(mutual.id, d), false);
  });
  testWidgets('social screen renders four tabs', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      await t.pumpWidget(const MaterialApp(home: ArenaSocialScreen()));
      await Future.delayed(const Duration(seconds: 2));
    });
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Friends'), findsWidgets);
    expect(find.text('Arena').first, findsOneWidget);
    await t.tap(find.text('Arena').first);
    for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 100)); }
    expect(find.textContaining('VS'), findsOneWidget);
    await t.tap(find.text('Tea house'));
    for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 100)); }
    expect(find.textContaining('Red Lantern Tea House'), findsOneWidget);
    await t.tap(find.text('Fame').first);
    for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 100)); }
    expect(find.textContaining('Fame'), findsWidgets);
    await t.pump(const Duration(seconds: 3));
  });
}

void duoTests() {
  test('duo needs an episode today and afternoon', () {
    expect(duoReady(myEpisodesToday: 0, now: DateTime(2026, 1, 1, 15)), false);
    expect(duoReady(myEpisodesToday: 1, now: DateTime(2026, 1, 1, 9)), false);
    expect(duoReady(myEpisodesToday: 1, now: DateTime(2026, 1, 1, 15)), true);
    expect(duoPartner(DateTime(2026, 3, 3)).id, duoPartner(DateTime(2026, 3, 3)).id);
  });

  // The fourth tab is "Fame", not "Hall of fame", because the long label cut
  // mid-word at the shipped scale. Above 1.5 the row scrolls instead of
  // squeezing, so the fourth tab has to be reachable by scrolling.
  testWidgets('at 200 percent the tab row scrolls and Fame is reachable',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await t.pumpWidget(const MediaQuery(
        data: MediaQueryData(
            size: Size(320, 568), textScaler: TextScaler.linear(2.0)),
        child: MaterialApp(home: ArenaSocialScreen()),
      ));
      await Future.delayed(const Duration(seconds: 2));
    });
    await t.pump(const Duration(seconds: 1));

    final bar = t.widget<TabBar>(find.byType(TabBar));
    expect(bar.isScrollable, isTrue,
        reason: 'the tab row is not scrollable at 200 percent');

    final fame = find.text('Fame').first;
    expect(fame, findsOneWidget, reason: 'the fourth tab is not built');
    final before = t.getTopLeft(fame).dx;
    expect(before, greaterThan(320.0),
        reason: 'Fame already sits at $before on a 320 wide screen, so this is not measuring a scroll');

    // The row is longer than one drag at 200 percent: keep dragging the way a
    // viewer would until the fourth tab is in view.
    var after = before;
    for (var i = 0; i < 5 && after >= 320.0; i++) {
      await t.drag(find.byType(TabBar), const Offset(-300, 0));
      await t.pumpAndSettle();
      after = t.getTopLeft(find.text('Fame').first).dx;
    }
    expect(after, lessThan(before),
        reason: 'dragging the row moved Fame from $before to $after');
    expect(after, lessThan(320.0),
        reason: 'Fame is still off screen at $after');
  });
}
