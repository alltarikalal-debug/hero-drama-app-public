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
    await t.tap(find.text('Hall of fame').first);
    for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 100)); }
    expect(find.textContaining('Hall of fame'), findsWidgets);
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
}
