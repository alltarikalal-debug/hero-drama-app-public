// Coin Thief: pure state machine. No Flutter, no I/O, no clock of its own.
// Persistence, the coin ledger, the episode counter and the reminder are all
// injected, so this file is testable with plain Dart and cannot reach a
// server. Resolves on app open and on episode finish only, never in the
// background. Every coin movement leaves a readable line in the history.

import 'dart:convert';

/// Dashboard-tunable numbers. Map each to a HeroConfig key under thief.*.
class ThiefConfig {
  const ThiefConfig({
    this.enabled = true,
    this.windowMinutes = 120,
    this.warnMinutes = 60,
    this.spawnFromHour = 18,
    this.spawnToHour = 22,
    this.episodesNeeded = 3,
    this.completeFraction = 0.85,
    this.reward = 50,
    this.consolation = 20,
    this.minToSteal = 20,
    this.stealPercent = 50,
    // Bound on one strike. 0 = no cap. The strike and the games earn cap are
    // in the same range on purpose: a full games day pays 120
    // (HeroConfig.gameDailyCapCoins) and a strike at 300 is 150 at a 300
    // balance. If the coin earn cap ever rises, move this with it.
    this.stealCap = 300,
    this.freeVisits = 2,
    this.startDay = 3,
    this.dormantDays = 3,
    this.comebackPercent = 25,
  });

  final bool enabled;
  final int windowMinutes, warnMinutes, spawnFromHour, spawnToHour;
  final int episodesNeeded;
  final double completeFraction;
  final int reward, consolation, minToSteal, stealPercent, stealCap;
  final int freeVisits, startDay, dormantDays, comebackPercent;

  /// Episodes asked of a player who already finished [base] episodes today:
  /// the quest minus what they watched, never less than 1. Only episodes
  /// finished after the thief arrived count toward it.
  int requiredFor(int base) {
    final r = episodesNeeded - base;
    return r < 1 ? 1 : r;
  }

  /// Coins taken on a miss for [balance]. 0 means nothing is stolen.
  int stealFor(int balance) {
    if (balance < minToSteal) return 0;
    final s = balance * stealPercent ~/ 100;
    return (stealCap > 0 && s > stealCap) ? stealCap : s;
  }
}

/// The single local ledger (ledger_balance). Implemented over SharedPreferences.
abstract class ThiefLedger {
  int get balance;
  /// Credits up to [coins]; returns what was actually granted. Caps, the
  /// daily ceiling and per-day dedupe can all shrink it, and the card and the
  /// history must show the granted figure, never the asked one.
  Future<int> credit(int coins, String source);
  /// Debits up to [coins]; returns what was actually taken.
  Future<int> debit(int coins, String source);
}

/// The largest day key this install has seen. The thief's day never moves
/// backwards: winding the device clock back must not open a fresh quest day
/// (a rewind would otherwise pay a new win every time).
const kThiefDayMax = 'ledger_thief_day_max';

/// Today's key, clamped to [kThiefDayMax]; persists the advance. Shares the
/// store with the episode counter so the quest and the count agree.
Future<String> thiefMonotonicDay(ThiefStore store, DateTime now) async {
  final today = thiefDayKey(now);
  final maxSeen = store.read(kThiefDayMax) ?? '';
  if (today.compareTo(maxSeen) >= 0) {
    if (today != maxSeen) await store.write(kThiefDayMax, today);
    return today;
  }
  return maxSeen;
}

abstract class ThiefStore {
  String? read(String key);
  Future<void> write(String key, String value);
}

/// THE SEAM. The quest reads one number and nothing else from playback.
/// Tonight: [PrefsEpisodeCounter] (player completion event plus a verified
/// played-seconds check, deduped by episodeId|day). Later: the Arena watch
/// clock implements the same read and the counter is deleted.
abstract class ThiefEpisodeSource {
  int episodesFinishedToday();
}

/// Local reminder. Tonight [NoopReminder]. When flutter_local_notifications
/// lands, an implementation schedules at [at] and cancels on [cancel]. It is
/// a reminder only: it never resolves anything.
abstract class ThiefReminder {
  Future<void> schedule(DateTime at, String day);
  Future<void> cancel();
}

class NoopReminder implements ThiefReminder {
  const NoopReminder();
  @override
  Future<void> schedule(DateTime at, String day) async {}
  @override
  Future<void> cancel() async {}
}

String thiefDayKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

/// Tonight's source: one credit per episode per day, only if the episode was
/// really played for [fraction] of its runtime (player passes played seconds
/// accumulated while isPlaying, so a seek to the end earns nothing).
class PrefsEpisodeCounter implements ThiefEpisodeSource {
  PrefsEpisodeCounter(this.store, {this.fraction = 0.85, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;
  static const kEps = 'ledger_thief_eps'; // JSON {"day":"..","ids":[..],"t":[ms..]}
  final ThiefStore store;
  final double fraction;
  final DateTime Function() _clock;

  Map<String, dynamic> _load(String day) {
    try {
      final m = jsonDecode(store.read(kEps) ?? '{}') as Map<String, dynamic>;
      if (m['day'] == day) return m;
    } catch (_) {}
    return {'day': day, 'ids': <dynamic>[], 't': <dynamic>[]};
  }

  /// Returns true when this call added a new credited episode.
  Future<bool> record({
    required String episodeId,
    required double playedSeconds,
    required double runtimeSeconds,
    DateTime? now,
  }) async {
    final t = now ?? _clock();
    if (runtimeSeconds <= 0 || playedSeconds < runtimeSeconds * fraction) return false;
    // Same monotonic day as the quest: a rewound clock must not reopen the
    // per-episode dedupe either.
    final day = await thiefMonotonicDay(store, t);
    final m = _load(day);
    final ids = (m['ids'] as List).map((e) => '$e').toList();
    if (ids.contains('$episodeId|$day')) return false;
    ids.add('$episodeId|$day');
    final ts = (m['t'] as List).map((e) => (e as num).toInt()).toList()..add(t.millisecondsSinceEpoch);
    await store.write(kEps, jsonEncode({'day': day, 'ids': ids, 't': ts}));
    return true;
  }

  @override
  int episodesFinishedToday() {
    final today = thiefDayKey(_clock());
    final maxSeen = store.read(kThiefDayMax) ?? '';
    final day = today.compareTo(maxSeen) >= 0 ? today : maxSeen;
    return (_load(day)['ids'] as List).length;
  }
}

DateTime thiefSpawnAt(DateTime day, ThiefConfig c) {
  var h = 17;
  for (final u in thiefDayKey(day).codeUnits) {
    h = (h * 31 + u) & 0x7fffffff;
  }
  final span = (c.spawnToHour - c.spawnFromHour) * 60;
  final m = span <= 0 ? 0 : h % span;
  return DateTime(day.year, day.month, day.day, c.spawnFromHour).add(Duration(minutes: m));
}

enum ThiefPhase { none, warning, active, protectedWin, robbed, spared }

class ThiefState {
  const ThiefState({
    required this.phase,
    this.day = '',
    this.progress = 0,
    this.needed = 3,
    this.remaining = Duration.zero,
    this.untilSpawn = Duration.zero,
    this.strikeAt,
    this.spawnAt,
    this.amount = 0,
    this.free = false,
    this.refundAmount = 0,
    this.refundDay = '',
  });
  final ThiefPhase phase;
  final String day;
  final int progress, needed; // card text: "$progress of $needed today"
  final Duration remaining; // while active
  final Duration untilSpawn; // while warning
  final DateTime? strikeAt; // active: when the thief strikes, shown on the card
  final DateTime? spawnAt;
  final int amount; // coins won or stolen today
  final bool free; // learning visit: a miss costs nothing
  final int refundAmount; // win-back waiting for a win on [refundDay]
  final String refundDay;
}

/// One readable line of history. Nothing moves coins without one.
class ThiefLogEntry {
  const ThiefLogEntry(this.day, this.outcome, this.coins, this.refund, this.balanceAfter);
  final String day, outcome; // won | robbed | spared
  final int coins, refund, balanceAfter;

  String get line {
    switch (outcome) {
      case 'won':
        return '$day  You protected your coin box: +$coins coins'
            '${refund > 0 ? ' and +$refund won back' : ''}. Balance $balanceAfter.';
      case 'robbed':
        return '$day  The thief took $coins coins. Balance $balanceAfter.';
      default:
        return '$day  The thief found nothing to take. Balance $balanceAfter.';
    }
  }
}

class CoinThief {
  CoinThief({
    required this.store,
    required this.ledger,
    required this.episodes,
    this.config = const ThiefConfig(),
    this.reminder = const NoopReminder(),
  });

  final ThiefStore store;
  final ThiefLedger ledger;
  final ThiefEpisodeSource episodes;
  final ThiefReminder reminder;
  ThiefConfig config;

  static const kDay = 'ledger_thief_day';
  static const kState = 'ledger_thief_state'; // armed|active|won|robbed|spared|dropped
  static const kStart = 'ledger_thief_start'; // ms window opened
  static const kSeen = 'ledger_thief_seen'; // best progress seen inside the window
  static const kBase = 'ledger_thief_base'; // episodes already finished today at window start
  static const kAmount = 'ledger_thief_amount';
  static const kVisits = 'ledger_thief_visits';
  static const kStolenTotal = 'ledger_thief_stolen_total';
  static const kLog = 'ledger_thief_log';
  static const kLastOpen = 'ledger_thief_last_open';
  static const kFirstOpen = 'ledger_thief_first_open';
  static const kRefund = 'ledger_thief_refund'; // coins waiting
  static const kRefundDay = 'ledger_thief_refund_day'; // the one day it can be won

  int _i(String k) => int.tryParse(store.read(k) ?? '') ?? 0;
  String _s(String k, [String d = '']) => store.read(k) ?? d;

  Future<ThiefState> onAppOpen(DateTime now) async {
    if (!config.enabled) return const ThiefState(phase: ThiefPhase.none);
    final ms = now.millisecondsSinceEpoch;
    if (_i(kFirstOpen) == 0) await store.write(kFirstOpen, '$ms');
    final lastOpen = _i(kLastOpen);
    final dormant = lastOpen != 0 && ms - lastOpen > config.dormantDays * 86400000;
    await store.write(kLastOpen, '$ms');

    final today = await thiefMonotonicDay(store, now);
    final stored = _s(kDay);
    if (stored != today) {
      // A quest the player saw and left unfinished resolves now. Win first
      // (episodes may have been counted), then strike.
      if (_s(kState) == 'active') await _resolveExpired(now, forceExpired: true);
      final ageDays = (ms - _i(kFirstOpen)) ~/ 86400000;
      final ok = ageDays + 1 >= config.startDay && !dormant;
      await store.write(kDay, today);
      await store.write(kState, ok ? 'armed' : 'dropped');
      await store.write(kStart, '0');
      await store.write(kSeen, '0');
      await store.write(kBase, '0');
      await store.write(kAmount, '0');
      if (ok) {
        final spawn = thiefSpawnAt(now, config);
        final warnAt = spawn.subtract(Duration(minutes: config.warnMinutes));
        if (warnAt.isAfter(now)) await reminder.schedule(warnAt, today);
      }
    }
    return refresh(now);
  }

  /// Call on resume, when the card is shown, and right after an episode is
  /// recorded. Reads one number from [episodes].
  Future<ThiefState> refresh(DateTime now) async {
    if (!config.enabled) return const ThiefState(phase: ThiefPhase.none);
    final day = _s(kDay);
    final spawn = thiefSpawnAt(now, config);
    final free = _i(kVisits) < config.freeVisits;
    if (_s(kState) == 'armed') {
      if (now.isBefore(spawn)) {
        final until = spawn.difference(now);
        return ThiefState(
          phase: until <= Duration(minutes: config.warnMinutes) ? ThiefPhase.warning : ThiefPhase.none,
          day: day, untilSpawn: until, spawnAt: spawn, free: free, needed: config.episodesNeeded,
          refundAmount: _refundFor(day), refundDay: _s(kRefundDay));
      }
      await store.write(kState, 'active');
      // The window opens at SPAWN, not when the app next notices: anchoring
      // at open time pushed the deadline past the midnight day roll, so a
      // 23:50 open resolved against the wrong day (tester E4).
      await store.write(kStart, '${spawn.millisecondsSinceEpoch}');
      await store.write(kSeen, '0');
      await store.write(kBase, '${_count()}');
    }
    if (_s(kState) == 'active') {
      final started = DateTime.fromMillisecondsSinceEpoch(_i(kStart));
      final end = started.add(Duration(minutes: config.windowMinutes));
      if (now.isBefore(end)) {
        final need = config.requiredFor(_i(kBase));
        final c = _count() - _i(kBase);
        if (c > _i(kSeen)) await store.write(kSeen, '$c');
        if (c >= need) {
          await _guarded(() => _win(now));
        } else {
          return ThiefState(
            phase: ThiefPhase.active, day: day, progress: c < 0 ? 0 : c, needed: need,
            remaining: end.difference(now), strikeAt: end, spawnAt: spawn, free: free,
            refundAmount: _refundFor(day), refundDay: _s(kRefundDay));
        }
      } else {
        await _resolveExpired(now);
      }
    }
    final amt = _i(kAmount);
    switch (_s(kState)) {
      case 'won':
        return ThiefState(phase: ThiefPhase.protectedWin, day: day, amount: amt, needed: config.episodesNeeded);
      case 'robbed':
        return ThiefState(phase: ThiefPhase.robbed, day: day, amount: amt, needed: config.episodesNeeded,
            refundAmount: _i(kRefund), refundDay: _s(kRefundDay));
      case 'spared':
        return ThiefState(phase: ThiefPhase.spared, day: day, amount: amt, needed: config.episodesNeeded);
      default:
        return ThiefState(phase: ThiefPhase.none, day: day, needed: config.episodesNeeded);
    }
  }

  int _count() => episodes.episodesFinishedToday();

  int _refundFor(String day) => _s(kRefundDay) == day ? _i(kRefund) : 0;

  /// Window ended. Uses the count seen INSIDE the window, so an episode
  /// finished after the deadline cannot buy the shield. Win first, then strike.
  Future<void> _resolveExpired(DateTime now, {bool forceExpired = false}) async {
    await _guarded(() async {
      if (_i(kSeen) >= config.requiredFor(_i(kBase))) {
        await _win(now);
      } else {
        await _miss(now);
      }
    });
  }

  /// Single-isolate re-entry guard: a resume and an episode-end refresh can
  /// both arrive while the first resolution is still awaiting; without this
  /// both read 'active' and the strike debits twice (tester E1).
  bool _resolving = false;

  Future<void> _guarded(Future<void> Function() f) async {
    if (_resolving) return;
    _resolving = true;
    try {
      await f();
    } finally {
      _resolving = false;
    }
  }

  Future<void> _win(DateTime now) async {
    final day = _s(kDay);
    final empty = ledger.balance < config.minToSteal;
    final pay = empty ? config.consolation : config.reward;
    // Caps or the daily ceiling can shrink the grant; card and history show
    // what the vault actually paid, never the asked figure (tester E2).
    final granted = await ledger.credit(pay, 'thief_win:$day');
    var back = 0;
    if (_s(kRefundDay) == day && _i(kRefund) > 0) {
      back = await ledger.credit(_i(kRefund), 'thief_winback:$day');
    }
    await store.write(kRefund, '0');
    await store.write(kRefundDay, '');
    await store.write(kState, 'won');
    await store.write(kAmount, '${granted + back}');
    await _log(ThiefLogEntry(day, 'won', granted, back, ledger.balance));
    await reminder.cancel();
  }

  Future<void> _miss(DateTime now) async {
    final day = _s(kDay);
    final free = _i(kVisits) < config.freeVisits;
    final want = free ? 0 : config.stealFor(ledger.balance);
    // Record what the vault actually took (a thin balance debits less).
    final take = want > 0 ? await ledger.debit(want, 'thief_theft:$day') : 0;
    if (take > 0) {
      await store.write(kStolenTotal, '${_i(kStolenTotal) + take}');
      final back = take * config.comebackPercent ~/ 100;
      if (back > 0) {
        final next = DateTime.parse('${day}T12:00:00').add(const Duration(days: 1));
        // A second robbery ADDS to the waiting win-back instead of silently
        // overwriting the first (tester E5); the window always moves to the
        // day after the latest strike.
        await store.write(kRefund, '${_i(kRefund) + back}');
        await store.write(kRefundDay, thiefDayKey(next));
      }
    }
    await store.write(kState, take > 0 ? 'robbed' : 'spared');
    await store.write(kAmount, '$take');
    await _log(ThiefLogEntry(day, take > 0 ? 'robbed' : 'spared', take, 0, ledger.balance));
    await reminder.cancel();
  }

  Future<void> _log(ThiefLogEntry e) async {
    await store.write(kVisits, '${_i(kVisits) + 1}');
    final log = (jsonDecode(_s(kLog, '[]')) as List).toList();
    log.add({'d': e.day, 'o': e.outcome, 'c': e.coins, 'r': e.refund, 'b': e.balanceAfter});
    while (log.length > 14) {
      log.removeAt(0);
    }
    await store.write(kLog, jsonEncode(log));
  }

  /// Newest first. This is the record the player can read.
  List<ThiefLogEntry> history() {
    try {
      final log = (jsonDecode(_s(kLog, '[]')) as List).cast<Map<String, dynamic>>();
      return log.reversed
          .map((m) => ThiefLogEntry('${m['d']}', '${m['o']}', (m['c'] as num).toInt(),
              (m['r'] as num).toInt(), (m['b'] as num).toInt()))
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
