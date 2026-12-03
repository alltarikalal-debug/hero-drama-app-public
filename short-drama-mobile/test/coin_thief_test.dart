import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/services/thief/coin_thief.dart';

class MemStore implements ThiefStore {
  final m = <String, String>{};
  @override
  String? read(String k) => m[k];
  @override
  Future<void> write(String k, String v) async => m[k] = v;
}

class MemLedger implements ThiefLedger {
  MemLedger(this.balance, {this.grantLimit});
  @override
  int balance;
  // When set, credits grant at most this much (caps/ceiling shrink the pay).
  int? grantLimit;
  final log = <String>[];
  @override
  Future<int> credit(int c, String s) async {
    final g = grantLimit == null ? c : (c < grantLimit! ? c : grantLimit!);
    balance += g;
    log.add('+$g $s');
    return g;
  }

  @override
  Future<int> debit(int c, String s) async {
    final taken = c > balance ? balance : c;
    balance -= taken;
    log.add('-$taken $s');
    return taken;
  }
}

DateTime d(int day, int h, [int m = 0]) => DateTime(2026, 12, day, h, m);
const cfg0 = ThiefConfig(freeVisits: 0, startDay: 1);

class Rig {
  Rig(int bal, {ThiefConfig cfg = cfg0, this.now}) {
    store = MemStore();
    ledger = MemLedger(bal);
    counter = PrefsEpisodeCounter(store, clock: () => now ?? DateTime.now());
    thief = CoinThief(store: store, ledger: ledger, episodes: counter, config: cfg);
  }
  late MemStore store;
  late MemLedger ledger;
  late PrefsEpisodeCounter counter;
  late CoinThief thief;
  DateTime? now;

  Future<ThiefState> at(DateTime t) async {
    now = t;
    return thief.onAppOpen(t);
  }

  /// Finish an episode with [played] of 100 s watched, then refresh.
  Future<ThiefState> ep(String id, DateTime t, {double played = 95}) async {
    now = t;
    await counter.record(episodeId: id, playedSeconds: played, runtimeSeconds: 100, now: t);
    return thief.refresh(t);
  }
}

void main() {
  final cfg = const ThiefConfig();
  test('spawn is deterministic and inside the allowed hours', () {
    for (var day = 1; day <= 28; day++) {
      final s = thiefSpawnAt(d(day, 0), cfg);
      expect(s, thiefSpawnAt(d(day, 12), cfg));
      expect(s.hour >= 18 && s.hour < 22, true);
    }
  });

  test('warning shows inside the hour before spawn, nothing earlier', () async {
    final r = Rig(100);
    final spawn = thiefSpawnAt(d(3, 0), cfg);
    expect((await r.at(spawn.subtract(const Duration(minutes: 30)))).phase, ThiefPhase.warning);
    expect((await r.at(spawn.subtract(const Duration(hours: 3)))).phase, ThiefPhase.none);
  });

  test('three distinct episodes win once; pays 50; reopen does not pay twice', () async {
    final r = Rig(100);
    final spawn = thiefSpawnAt(d(3, 0), cfg);
    var t = spawn.add(const Duration(minutes: 1));
    await r.at(t);
    await r.ep('a', t.add(const Duration(minutes: 2)));
    await r.ep('b', t.add(const Duration(minutes: 4)));
    final s = await r.ep('c', t.add(const Duration(minutes: 6)));
    expect(s.phase, ThiefPhase.protectedWin);
    expect(r.ledger.balance, 150);
    await r.at(t.add(const Duration(hours: 5)));
    expect(r.ledger.balance, 150);
    expect(r.thief.history().first.outcome, 'won');
  });

  test('card shows 2 of 3 today and the strike time', () async {
    final r = Rig(100);
    final t = thiefSpawnAt(d(3, 0), cfg).add(const Duration(minutes: 1));
    await r.at(t);
    await r.ep('a', t.add(const Duration(minutes: 2)));
    final s = await r.ep('b', t.add(const Duration(minutes: 4)));
    expect(s.phase, ThiefPhase.active);
    expect(s.progress, 2);
    expect(s.needed, 3);
    // E4: the deadline is anchored at spawn, not at first open after it.
    expect(s.strikeAt, thiefSpawnAt(d(3, 0), cfg).add(const Duration(hours: 2)));
  });

  test('the same episode three times, or a seek to the end, buys nothing', () async {
    final r = Rig(100);
    final t = thiefSpawnAt(d(3, 0), cfg).add(const Duration(minutes: 1));
    await r.at(t);
    await r.ep('a', t.add(const Duration(minutes: 1)));
    await r.ep('a', t.add(const Duration(minutes: 2)));
    await r.ep('a', t.add(const Duration(minutes: 3)));
    await r.ep('b', t.add(const Duration(minutes: 4)), played: 3);
    final s = await r.ep('c', t.add(const Duration(minutes: 5)), played: 20);
    expect(s.progress, 1);
    expect(r.ledger.balance, 100);
  });

  test('miss takes half, strike capped at 300, written once, readable line', () async {
    final r = Rig(200);
    final t = thiefSpawnAt(d(3, 0), cfg).add(const Duration(minutes: 1));
    await r.at(t);
    final after = t.add(const Duration(hours: 2, minutes: 1));
    expect((await r.at(after)).phase, ThiefPhase.robbed);
    await r.at(after.add(const Duration(minutes: 1)));
    expect(r.ledger.balance, 100);
    expect(r.ledger.log.length, 1);
    expect(r.thief.history().first.line, contains('took 100 coins'));
    expect(cfg.stealFor(2000), 300);
    expect(cfg.stealFor(600), 300);
    expect(cfg.stealFor(599), 299);
    expect(const ThiefConfig(stealCap: 0).stealFor(2000), 1000);
  });

  test('empty box is never robbed and a win pays the 20 consolation', () async {
    final r = Rig(5);
    expect(cfg.stealFor(5), 0);
    final t = thiefSpawnAt(d(3, 0), cfg).add(const Duration(minutes: 1));
    await r.at(t);
    await r.ep('a', t.add(const Duration(minutes: 1)));
    await r.ep('b', t.add(const Duration(minutes: 2)));
    await r.ep('c', t.add(const Duration(minutes: 3)));
    expect(r.ledger.balance, 25);
  });

  test('closed app: an unseen thief is dropped and never robs', () async {
    final r = Rig(100);
    await r.at(d(3, 9));
    final s = await r.at(d(4, 9));
    expect(r.ledger.balance, 100);
    expect(s.phase, ThiefPhase.none);
  });

  test('killed mid-quest, reopened next day: resolved as a miss once', () async {
    final r = Rig(100);
    final t = thiefSpawnAt(d(3, 0), cfg).add(const Duration(minutes: 1));
    await r.at(t);
    await r.ep('a', t.add(const Duration(minutes: 2)));
    await r.at(d(4, 9));
    expect(r.ledger.balance, 50);
  });

  test('episode finished after the deadline cannot buy the shield', () async {
    final r = Rig(100);
    final t = thiefSpawnAt(d(3, 0), cfg).add(const Duration(minutes: 1));
    await r.at(t);
    await r.ep('a', t.add(const Duration(minutes: 5)));
    await r.ep('b', t.add(const Duration(minutes: 10)));
    final late = t.add(const Duration(hours: 2, minutes: 5));
    final s = await r.ep('c', late);
    expect(s.phase, ThiefPhase.robbed);
    expect(r.ledger.balance, 50);
  });

  test('learning visits cost nothing', () async {
    final r = Rig(100, cfg: const ThiefConfig(freeVisits: 2, startDay: 1));
    final t = thiefSpawnAt(d(3, 0), cfg).add(const Duration(minutes: 1));
    await r.at(t);
    final s = await r.at(t.add(const Duration(hours: 2, minutes: 1)));
    expect(s.phase, ThiefPhase.spared);
    expect(r.ledger.balance, 100);
  });

  test('win-back: 25% of the strike returns on a win the next day, with its date', () async {
    final r = Rig(200);
    final t3 = thiefSpawnAt(d(3, 0), cfg).add(const Duration(minutes: 1));
    await r.at(t3);
    await r.at(t3.add(const Duration(hours: 2, minutes: 1))); // strike 100
    expect(r.ledger.balance, 100);
    final s = await r.at(d(4, 8));
    expect(s.refundAmount, 25);
    expect(s.refundDay, '2026-12-04');
    final t4 = thiefSpawnAt(d(4, 0), cfg).add(const Duration(minutes: 1));
    await r.at(t4);
    await r.ep('x', t4.add(const Duration(minutes: 1)));
    await r.ep('y', t4.add(const Duration(minutes: 2)));
    await r.ep('z', t4.add(const Duration(minutes: 3)));
    expect(r.ledger.balance, 100 + 50 + 25);
    final h = r.thief.history();
    expect(h.first.line, contains('won back'));
    expect(h.length, 2);
  });

  test('win-back is lost if the next day is also missed', () async {
    final r = Rig(200);
    final t3 = thiefSpawnAt(d(3, 0), cfg).add(const Duration(minutes: 1));
    await r.at(t3);
    await r.at(t3.add(const Duration(hours: 2, minutes: 1)));
    final t4 = thiefSpawnAt(d(4, 0), cfg).add(const Duration(minutes: 1));
    await r.at(t4);
    await r.at(d(5, 9));
    expect(r.thief.history().first.outcome, 'robbed');
    expect(r.ledger.balance, 50);
  });

  test('demand is 3 minus episodes already finished today, floor 1', () async {
    for (final pre in [0, 1, 2, 5]) {
      final r = Rig(100);
      final spawn = thiefSpawnAt(d(3, 0), cfg);
      await r.at(spawn.subtract(const Duration(hours: 5)));
      for (var k = 0; k < pre; k++) {
        await r.ep('pre$k', spawn.subtract(const Duration(hours: 4)));
      }
      final s = await r.at(spawn.add(const Duration(minutes: 1)));
      final need = pre >= 3 ? 1 : (pre == 2 ? 1 : 3 - pre);
      expect(s.phase, ThiefPhase.active);
      expect(s.progress, 0);
      expect(s.needed, need);
      // Finishing exactly the demanded number protects the box.
      ThiefState last = s;
      for (var k = 0; k < need; k++) {
        last = await r.ep('q$k', spawn.add(Duration(minutes: 2 + k)));
      }
      expect(last.phase, ThiefPhase.protectedWin);
    }
  });

  test('episodes finished before the thief arrived never count as progress', () async {
    final r = Rig(100);
    final spawn = thiefSpawnAt(d(3, 0), cfg);
    await r.at(spawn.subtract(const Duration(hours: 5)));
    for (final id in ['a', 'b']) {
      await r.ep(id, spawn.subtract(const Duration(hours: 4)));
    }
    final s = await r.at(spawn.add(const Duration(minutes: 1)));
    expect(s.needed, 1);
    expect(s.progress, 0);
    expect(r.ledger.balance, 100);
  });

  test('concurrent resolves settle the window once (E1)', () async {
    final r = Rig(100);
    final spawn = thiefSpawnAt(d(3, 0), cfg);
    await r.at(spawn.add(const Duration(minutes: 1)));
    final after = spawn.add(Duration(minutes: cfg.windowMinutes + 2));
    await Future.wait([
      r.thief.refresh(after),
      r.thief.refresh(after),
      r.thief.refresh(after),
    ]);
    expect(r.ledger.log.where((l) => l.startsWith('-')).length, 1,
        reason: 'the strike debited more than once');
    expect(r.ledger.balance, 50);
  });

  test('a capped win logs and shows only what the vault granted (E2)', () async {
    final r = Rig(100);
    r.ledger.grantLimit = 10;
    final spawn = thiefSpawnAt(d(3, 0), cfg);
    final t = spawn.add(const Duration(minutes: 1));
    await r.at(t);
    await r.ep('a', t.add(const Duration(minutes: 2)));
    await r.ep('b', t.add(const Duration(minutes: 4)));
    final s = await r.ep('c', t.add(const Duration(minutes: 6)));
    expect(s.phase, ThiefPhase.protectedWin);
    expect(s.amount, 10, reason: 'card must show the granted 10, not the 50 asked');
    expect(r.ledger.balance, 110);
    expect(r.thief.history().first.coins, 10,
        reason: 'history must show the granted 10, not the 50 asked');
  });

  test('the window is anchored at spawn, not at first open after it (E4)', () async {
    final r = Rig(100);
    final spawn = thiefSpawnAt(d(3, 0), cfg);
    final s = await r.at(spawn.add(const Duration(minutes: 10)));
    expect(s.phase, ThiefPhase.active);
    expect(s.remaining.inMinutes, cfg.windowMinutes - 10,
        reason: 'opening 10 minutes after spawn must not grant a full window');
  });

  test('a second strike adds to the waiting win-back (E5)', () async {
    final r = Rig(100);
    final spawn = thiefSpawnAt(d(3, 0), cfg);
    await r.at(spawn.add(const Duration(minutes: 1)));
    await r.thief.refresh(spawn.add(Duration(minutes: cfg.windowMinutes + 2)));
    // 100 -> strike 50 -> win-back 12 waiting; balance 50
    final spawn2 = thiefSpawnAt(d(4, 0), cfg);
    await r.at(spawn2.add(const Duration(minutes: 1)));
    await r.thief.refresh(spawn2.add(Duration(minutes: cfg.windowMinutes + 2)));
    // 50 -> strike 25 -> win-back 6 more: 12 + 6 waiting, nothing overwritten
    expect(r.store.read('ledger_thief_refund'), '18');
    expect(r.ledger.balance, 25);
  });

  test('a rewound clock opens no new quest day and pays no new win (E3)', () async {
    final r = Rig(100);
    final spawn = thiefSpawnAt(d(3, 0), cfg);
    await r.at(spawn.add(const Duration(minutes: 1)));
    await r.thief.refresh(spawn.add(Duration(minutes: cfg.windowMinutes + 2)));
    final settled = r.ledger.balance;
    final yesterday = thiefSpawnAt(d(2, 0), cfg).add(const Duration(minutes: 1));
    final s = await r.at(yesterday);
    expect(r.ledger.balance, settled,
        reason: 'rewinding the clock must not reopen the quest');
    expect(s.day, thiefDayKey(spawn));
  });

  test('dormant player and a brand-new install get a quiet day', () async {
    final r = Rig(100, cfg: const ThiefConfig(freeVisits: 0, startDay: 3));
    expect((await r.at(d(1, 20))).phase, ThiefPhase.none);
    expect(r.store.read(CoinThief.kState), 'dropped');
    final q = Rig(100);
    await q.at(d(3, 20));
    final back = await q.at(d(10, 20));
    expect(back.phase, ThiefPhase.none);
    expect(q.store.read(CoinThief.kState), 'dropped');
  });
}
