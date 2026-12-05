import 'dart:math' as math;

import 'package:drama_now/core/coin_bubble_config.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/coin_bubble.dart';
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:drama_now/widgets/coin_bubble_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

SeriesModel _s(String id) => SeriesModel.fromJson({
      'id': id,
      'slug': id,
      'title': 'T$id',
      'totalEpisodes': 5,
    });

class _Env {
  _Env({List<String> ids = const ['a', 'b', 'c']}) {
    now = DateTime(2026, 12, 3, 10, 0);
    credits = [];
    failNext = false;
    this.ids = ids;
  }
  late DateTime now;
  late List<Map<String, Object>> credits;
  late bool failNext;
  late List<String> ids;

  CoinBubbleService make() => CoinBubbleService(
        clock: () => now,
        catalogue: () async => [for (final i in ids) _s(i)],
        rand: math.Random(7),
        credit: ({required source, required sourceId, required points, units = 0}) async {
          if (failNext) {
            failNext = false;
            return null;
          }
          credits.add({'source': source, 'id': sourceId, 'points': points, 'units': units});
          return CoinGrant(requested: points, granted: points, balance: 500);
        },
      );
}

Future<CoinBubble> _drop(CoinBubbleService s, _Env e) async {
  await s.init();
  e.now = e.now.add(const Duration(seconds: CoinBubbleConfig.firstDropDelaySeconds + 1));
  await s.tick();
  return s.current.value!;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('config: 100 coins, 4 a day, 6 hours', () {
    expect(CoinBubbleConfig.reward, 100);
    expect(CoinBubbleConfig.maxPerDay, 4);
    expect(CoinBubbleConfig.intervalHours, 6);
  });

  test('no coin until the episode completes; then exactly one grant', () async {
    final e = _Env();
    final s = e.make();
    final b = await _drop(s, e);
    expect(e.credits, isEmpty, reason: 'dropping and showing pays nothing');
    // completion without opening the episode through the bubble: nothing
    expect(await s.onEpisodeComplete(seriesId: b.seriesId, episodeNumber: b.episodeNumber), isFalse);
    s.beginWatch(b);
    // scrubbed to the end straight away: nothing
    expect(await s.onEpisodeComplete(seriesId: b.seriesId, episodeNumber: b.episodeNumber), isFalse);
    expect(e.credits, isEmpty);
    // wrong episode: nothing
    e.now = e.now.add(const Duration(seconds: 40));
    expect(await s.onEpisodeComplete(seriesId: b.seriesId, episodeNumber: b.episodeNumber + 1), isFalse);
    expect(await s.onEpisodeComplete(seriesId: b.seriesId, episodeNumber: b.episodeNumber), isTrue);
    expect(e.credits, hasLength(1));
    expect(e.credits.single, {'source': 'bubble', 'id': b.id, 'points': 100, 'units': 1});
    expect(s.current.value, isNull, reason: 'a collected bubble never renders');
    expect(s.result.value!.message, '+100 coins');
    // same session, second completion: nothing
    s.beginWatch(b);
    expect(await s.onEpisodeComplete(seriesId: b.seriesId, episodeNumber: b.episodeNumber), isFalse);
    expect(e.credits, hasLength(1));
  });

  test('relaunch does not award again', () async {
    final e = _Env();
    final s1 = e.make();
    final b = await _drop(s1, e);
    s1.beginWatch(b);
    e.now = e.now.add(const Duration(seconds: 60));
    await s1.onEpisodeComplete(seriesId: b.seriesId, episodeNumber: b.episodeNumber);
    expect(e.credits, hasLength(1));
    // app restart: a new service over the same prefs
    final s2 = e.make();
    await s2.init();
    await s2.tick();
    expect(s2.current.value, isNull);
    s2.beginWatch(b);
    expect(await s2.onEpisodeComplete(seriesId: b.seriesId, episodeNumber: b.episodeNumber), isFalse);
    expect(e.credits, hasLength(1));
  });

  test('a credit that fails is retried once, never twice', () async {
    final e = _Env();
    final s1 = e.make();
    final b = await _drop(s1, e);
    s1.beginWatch(b);
    e.now = e.now.add(const Duration(seconds: 60));
    e.failNext = true;
    await s1.onEpisodeComplete(seriesId: b.seriesId, episodeNumber: b.episodeNumber);
    expect(e.credits, isEmpty);
    expect(s1.current.value, isNull, reason: 'claimed, not shown again');
    final s2 = e.make(); // relaunch before the retry
    await s2.init();
    await s2.tick();
    expect(e.credits, hasLength(1));
    await s2.tick();
    final s3 = e.make();
    await s3.init();
    await s3.tick();
    expect(e.credits, hasLength(1));
  });

  test('one bubble at a time: next drop at 6 hours replaces the old one', () async {
    final e = _Env();
    final s = e.make();
    final b1 = await _drop(s, e);
    e.now = e.now.add(const Duration(hours: 5, minutes: 59));
    await s.tick();
    expect(s.current.value!.id, b1.id);
    e.now = e.now.add(const Duration(minutes: 2));
    await s.tick();
    expect(s.current.value, isNotNull);
    expect(s.current.value!.id, isNot(b1.id));
  });

  test('an untaken bubble is gone after expiry when nothing is due', () async {
    final e = _Env();
    final s = e.make();
    final b = await _drop(s, e);
    e.now = DateTime.fromMillisecondsSinceEpoch(b.dropAt)
        .add(const Duration(hours: 6, seconds: 1));
    await s.tick();
    expect(s.current.value!.id, isNot(b.id));
  });

  test('four a day from midnight, and the next day pays again', () async {
    final e = _Env();
    e.now = DateTime(2026, 12, 3, 0, 0);
    final s = e.make();
    await s.init();
    e.now = e.now.add(const Duration(seconds: 50));
    await s.tick();
    var paid = 0;
    for (var i = 0; i < 5; i++) {
      final b = s.current.value!;
      s.beginWatch(b);
      e.now = e.now.add(const Duration(seconds: 60));
      if (await s.onEpisodeComplete(seriesId: b.seriesId, episodeNumber: b.episodeNumber)) paid++;
      e.now = DateTime.fromMillisecondsSinceEpoch(b.dropAt).add(const Duration(hours: 6));
      await s.tick();
    }
    expect(paid, 5, reason: 'the 5th drop is on the next calendar day');
    expect(e.credits.length, 5);
    expect(e.credits.map((c) => c['id']).toSet(), hasLength(5));
  });

  test('catalogue randomiser cycles every series before any repeat', () {
    final ids = [for (var i = 0; i < 172; i++) 's$i'];
    final r = math.Random(3);
    var seen = <String>[];
    String? last;
    final picks = <String>[];
    for (var i = 0; i < 172; i++) {
      final p = CoinBubbleService.pickSeries(ids, seen, last, r);
      seen = p.seen;
      last = p.id;
      picks.add(p.id);
    }
    expect(picks.toSet(), hasLength(172));
    // next cycle starts fresh and does not repeat the last pick first
    final next = CoinBubbleService.pickSeries(ids, seen, last, r);
    expect(next.id, isNot(last));
    expect(next.seen, hasLength(1));
  });

  test('notification only when the app was not opened in the last 3 hours', () {
    final n = DateTime(2026, 12, 3, 12);
    expect(CoinBubbleService.notifyAllowed(n, n.subtract(const Duration(hours: 2))), isFalse);
    expect(CoinBubbleService.notifyAllowed(n, n.subtract(const Duration(hours: 3))), isTrue);
    expect(CoinBubbleService.notifyAllowed(n, null), isTrue);
  });

  test('toast copy comes from the grant', () {
    expect(const CoinBubbleResult(CoinGrant(requested: 100, granted: 100)).message, '+100 coins');
    expect(
        const CoinBubbleResult(CoinGrant(requested: 100, granted: 40, reason: 'daily_ceiling')).message,
        '+40 of 100 coins · daily max reached');
    expect(const CoinBubbleResult(CoinGrant(requested: 100, granted: 0, reason: 'duplicate')).message, isNull);
  });

  testWidgets('bubble shows its label before any tap and reserves a keep-out band', (t) async {
    final e = _Env();
    final s = e.make();
    await t.runAsync(() async => _drop(s, e));
    BubbleKeepOut.clear();
    await t.pumpWidget(MaterialApp(
        home: Stack(children: [
      CoinBubbleLayer(service: s, checkEvery: const Duration(hours: 1)),
    ])));
    final sem = t.ensureSemantics();
    await t.pump();
    await t.pump(const Duration(seconds: 3));
    expect(find.text('100 coins · finish the episode'), findsOneWidget);
    expect(find.bySemanticsLabel('100 coin bubble, collect by finishing this episode'),
        findsOneWidget);
    expect(BubbleKeepOut.zones, isNotEmpty);
    sem.dispose();
    await t.pumpWidget(const SizedBox());
    BubbleKeepOut.clear();
  });
}
