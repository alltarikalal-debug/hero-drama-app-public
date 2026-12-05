import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/hero_config.dart';
import '../checkin_streak.dart';
import 'arena_modes.dart';
import 'arena_social.dart';
import 'arena_watch_clock.dart';

/// The Ladder: a climb measured in episodes watched, never in matches won.
///
/// Pure rules plus one store. Nothing here can be raised by a tap: the input
/// is [ArenaWatchClock]'s verified watching and nothing else.
///
/// One base is stored per day and only one: raw verified milliseconds, the
/// peak-adjusted milliseconds the clock already keeps, and distinct episodes.
/// Points are computed from that base at read time, with the multiplier
/// applied here, never at write. Two consequences, both on purpose:
///
/// - "watching anywhere pays 1x" stays true, because a pre-multiplied total
///   would lose the difference between Arena watching and player watching;
/// - the clock's peak-adjusted ms can never be multiplied a second time,
///   because the base the ladder multiplies is the raw one.
class ArenaLadder {
  ArenaLadder._();

  /// Rungs a season. The top rung sits just under the Jade tier.
  static const int rungs = 15;

  /// Points a rung starts at: `6n(n+1) - 12`.
  ///
  /// The shape is the whole design: the gap between rung n and rung n+1 is
  /// exactly n episodes, so the next step is always a session-sized number
  /// (2, 3, 4 ... 15 episodes) and never a wall.
  static int rungStart(int n) {
    final r = n < 1 ? 1 : (n > rungs ? rungs : n);
    return 6 * r * (r + 1) - 12;
  }

  /// The rung a season score has reached, 1..[rungs].
  static int rungFor(int points) {
    var r = 1;
    for (var n = 2; n <= rungs; n++) {
      if (points >= rungStart(n)) {
        r = n;
      } else {
        break;
      }
    }
    return r;
  }

  /// What one finished episode is worth at the current settings: the episode
  /// point plus the minutes it takes. Used only to turn a rung's remaining
  /// points into an episode count for the panel.
  static int pointsPerEpisode({int minutesPerEpisode = 2}) =>
      HeroConfig.arenaPointsPerEpisode +
      HeroConfig.arenaPointsPerWatchMinute * minutesPerEpisode;

  /// Episodes still needed to reach the next rung. The number the panel shows,
  /// because a session is measured in episodes and never in points.
  static int episodesToNextRung(int points, {int minutesPerEpisode = 2}) {
    final r = rungFor(points);
    if (r >= rungs) return 0;
    final need = rungStart(r + 1) - points;
    if (need <= 0) return 0;
    final per = pointsPerEpisode(minutesPerEpisode: minutesPerEpisode);
    if (per <= 0) return rungs;
    return ((need + per - 1) ~/ per).clamp(1, rungs);
  }

  /// Division name for a score. The tiers stay as the outer bands; the rungs
  /// are the steps inside them.
  static String divisionFor(int points) => seasonTier(points);

  /// Next season starts this many rungs back: a short, visible climb instead
  /// of a 119-episode wall. Never below rung 1.
  static int softResetRung(int rung) => rung < 4 ? 1 : rung - 3;

  /// Three or more whole days away. The welcome-back discount keys off this.
  static bool isWelcomeBack({required DateTime? lastVisit, required DateTime now}) {
    if (lastVisit == null) return false;
    final today = DateTime(now.year, now.month, now.day);
    final last = DateTime(lastVisit.year, lastVisit.month, lastVisit.day);
    return today.difference(last).inDays >= 3;
  }
}

/// The Ladder's store: a per-day base copied from the watch clock, and the
/// season bookkeeping that goes with it.
///
/// The only writer of a ladder number is [capture], and it writes base, never
/// points. Every point the player sees comes out of [pointsOn] and
/// [seasonPointsOn].
class ArenaLadderLedger {
  ArenaLadderLedger(this._p);

  final SharedPreferences _p;

  static Future<ArenaLadderLedger> open() async =>
      ArenaLadderLedger(await SharedPreferences.getInstance());

  /// Attaches the ledger to the clock so a day of watching outside the Arena
  /// is captured before the clock's seven-day history drops it. Idempotent.
  static bool _attached = false;

  static void attach() {
    if (_attached) return;
    _attached = true;
    ArenaWatchClock.onPersist = () {
      // Fire and forget: a capture must never block a playback tick.
      ArenaLadderLedger.open().then((l) => l.capture()).catchError((_) {});
    };
  }

  static const String _kBase = 'ladder_base|';
  static const String _kRound = 'ladder_round|';
  static const String _kSeasonKey = 'ladder_season_key';
  static const String _kSeasonFinal = 'ladder_season_final';
  static const String _kStartRung = 'ladder_start_rung';
  static const String _kBestRung = 'ladder_best_rung';
  static const String _kPromoted = 'ladder_promoted_day';
  static const String _kVisit = 'ladder_last_visit';
  static const String _kWelcomed = 'ladder_welcomed_day';

  /// Copies the clock's per-day base into the ledger. Idempotent and cheap:
  /// it stores what the clock already holds and never a derived number.
  Future<void> capture({DateTime? now}) async {
    final t = now ?? DateTime.now();
    final clock = ArenaWatchClock.instance;
    await clock.ensureLoaded();
    for (final day in clock.historyDays()) {
      final raw = clock.rawMsOn(day);
      final adj = clock.adjMsOn(day);
      final views = clock.viewsOn(day);
      final prev = _base(day);
      if (raw <= prev[0] && adj <= prev[1] && views <= prev[2]) continue;
      await _p.setString(_kBase + day, '$raw,$adj,$views');
    }
    await _rollSeason(t);
    final points = seasonPointsOn(t);
    final rung = ArenaLadder.rungFor(points);
    final best = _p.getInt(_kBestRung) ?? 0;
    if (rung > best) {
      await _p.setInt(_kBestRung, rung);
      // Landing on rung 1 for the first time is where everyone starts, not a
      // promotion; only a real climb past the best rung so far is one.
      if (best > 0 || rung > 1) {
        await _p.setString(_kPromoted, dayKey(t));
      }
    }
  }

  /// Points one day's watching is worth, with the multiplier applied here.
  ///
  /// The peak factor is the clock's own adjusted/raw ratio, so the ladder
  /// never applies a factor the clock already applied. The round factor is
  /// the Arena's own multiplier for that day, set through [noteRoundFactor].
  int pointsOn(DateTime day) {
    final d = dayKey(day);
    final b = _base(d);
    final raw = b[0];
    final adj = b[1];
    final views = b[2];
    if (raw <= 0 && views <= 0) return 0;
    final ceiling = HeroConfig.arenaPeakMultiplier.toDouble();
    final peak = raw > 0 ? (adj / raw).clamp(1.0, ceiling <= 0 ? 1.0 : ceiling) : 1.0;
    final round = _roundFactor(d);
    final base = (raw ~/ 60000) * HeroConfig.arenaPointsPerWatchMinute +
        views * HeroConfig.arenaPointsPerEpisode;
    return (base * peak * round).round();
  }

  /// The season's score: the soft-reset head start plus every day of this
  /// season's watching. Watching from an earlier season never counts.
  int seasonPointsOn(DateTime now) {
    final start = ladderSeasonStart(now);
    var total = ArenaLadder.rungStart(startRung);
    for (var i = 0; i < kLadderSeasonDays; i++) {
      total += pointsOn(DateTime(start.year, start.month, start.day + i));
    }
    return total;
  }

  int get seasonPoints => seasonPointsOn(DateTime.now());

  int get rung => ArenaLadder.rungFor(seasonPoints);

  int get episodesToNextRung => ArenaLadder.episodesToNextRung(seasonPoints);

  int get bestRung => _p.getInt(_kBestRung) ?? 0;

  /// Rung this season started at, from the previous season's soft reset.
  int get startRung {
    final v = _p.getInt(_kStartRung) ?? 1;
    return v < 1 ? 1 : (v > ArenaLadder.rungs ? ArenaLadder.rungs : v);
  }

  /// Whether the player was promoted today, for the one line the lobby shows.
  bool promotedOn(DateTime now) => _p.getString(_kPromoted) == dayKey(now);

  /// True for the whole of a day that follows three or more days away.
  bool welcomeBackOn(DateTime now) {
    final last = _p.getInt(_kVisit);
    if (last == null) return false;
    if (_p.getString(_kWelcomed) == dayKey(now)) return true;
    return ArenaLadder.isWelcomeBack(
        lastVisit: DateTime.fromMillisecondsSinceEpoch(last), now: now);
  }

  Future<void> markVisit({DateTime? now}) async {
    final t = now ?? DateTime.now();
    if (welcomeBackOn(t)) await _p.setString(_kWelcomed, dayKey(t));
    await _p.setInt(_kVisit, t.millisecondsSinceEpoch);
  }

  /// The Arena's own multiplier for a day, applied at read. S4 sets it when a
  /// round settles: 1.0 for no round, higher for a comeback or a peak round.
  Future<void> noteRoundFactor(DateTime day, double factor) async {
    final f = factor < 1.0 ? 1.0 : (factor > 3.0 ? 3.0 : factor);
    final key = _kRound + dayKey(day);
    final prev = _roundFactor(dayKey(day));
    if (f <= prev) return;
    await _p.setString(key, f.toStringAsFixed(2));
  }

  double _roundFactor(String day) {
    final raw = _p.getString(_kRound + day);
    if (raw == null) return 1.0;
    final v = double.tryParse(raw);
    if (v == null || v < 1.0) return 1.0;
    return v > 3.0 ? 3.0 : v;
  }

  List<int> _base(String day) {
    final raw = _p.getString(_kBase + day);
    if (raw == null) return const <int>[0, 0, 0];
    final p = raw.split(',');
    if (p.length < 3) return const <int>[0, 0, 0];
    return <int>[
      int.tryParse(p[0]) ?? 0,
      int.tryParse(p[1]) ?? 0,
      int.tryParse(p[2]) ?? 0,
    ];
  }

  /// Finalises the previous season and opens the new one at its soft-reset
  /// rung. Idempotent within a season.
  Future<void> _rollSeason(DateTime now) async {
    final start = ladderSeasonStart(now);
    final key = 'season|${start.toIso8601String()}';
    final stored = _p.getString(_kSeasonKey);
    if (stored == key) return;
    // Forward only: a clock set backwards cannot re-open a season that has
    // already been finalised.
    if (stored != null) {
      final storedStart = DateTime.tryParse(stored.substring(7));
      if (storedStart != null && !start.isAfter(storedStart)) return;
    }
    if (stored != null) {
      final finalRung = _p.getInt(_kSeasonFinal) ?? 0;
      final ended = finalRung > 0 ? finalRung : _p.getInt(_kBestRung) ?? 1;
      final next = ArenaLadder.softResetRung(ended);
      await _p.setInt(_kStartRung, math.max(1, next));
    } else {
      await _p.setInt(_kStartRung, 1);
    }
    await _p.setString(_kSeasonKey, key);
    await _p.setInt(_kSeasonFinal, 0);
  }

  /// Records where this season ended. Called on the season's last capture;
  /// the next season reads it for its soft reset.
  Future<void> closeSeason(DateTime now) async {
    await _p.setInt(_kSeasonFinal, ArenaLadder.rungFor(seasonPointsOn(now)));
  }

  /// Test seam: forget everything the ledger holds.
  Future<void> resetForTest() async {
    final keys = _p.getKeys().where((k) =>
        k.startsWith(_kBase) ||
        k.startsWith(_kRound) ||
        k == _kSeasonKey ||
        k == _kSeasonFinal ||
        k == _kStartRung ||
        k == _kBestRung ||
        k == _kPromoted ||
        k == _kVisit ||
        k == _kWelcomed).toList();
    for (final k in keys) {
      await _p.remove(k);
    }
  }
}
