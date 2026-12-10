import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/hero_config.dart';
import '../checkin_streak.dart';
import '../missions/watch_log.dart';
import 'arena_social.dart';

/// Verified watch credit for one playback tick, in milliseconds.
///
/// Pure so the rule is unit-tested without a player. The rule is the whole
/// point of the Arena: power comes from playback and from nothing else.
///
/// - paused or backgrounded: nothing
/// - no forward progress (stalled, rewound): nothing
/// - a jump forward faster than the playback speed allows: nothing
/// - otherwise the wall time, divided by the playback speed
int verifiedWatchMs({
  required int wallMs,
  required int posDeltaMs,
  required bool playing,
  required bool foreground,
  required double speed,
}) {
  if (!playing || !foreground) return 0;
  if (wallMs <= 0 || posDeltaMs <= 0) return 0;
  final s = speed <= 0 ? 1.0 : speed;
  // A seek moves the position further than the clock plus the speed allows.
  if (posDeltaMs > wallMs * s * 1.5) return 0;
  final played = math.min(wallMs.toDouble(), posDeltaMs.toDouble());
  return (played / s).round();
}

/// Bonus seconds for finishing an episode: a share of its own runtime, so a
/// long episode pays more in absolute terms but the same share.
int completionBonusSeconds(int runtimeSeconds) {
  if (runtimeSeconds <= 0) return 0;
  final pct = HeroConfig.arenaCompletionBonusPct;
  final raw = (runtimeSeconds * pct / 100).round();
  return raw.clamp(
      HeroConfig.arenaCompletionBonusMinSec, HeroConfig.arenaCompletionBonusMaxSec);
}

/// The Arena's only source of truth: verified watch time.
///
/// Fed from the episode player's playback tick, kept per round and per day,
/// and read back as power (WP) and views. Everything is local and offline:
/// `SharedPreferences`, no network, no server. Nothing here can be raised by a
/// tap, a timer or a streak.
class ArenaWatchClock {
  ArenaWatchClock._();

  static final ArenaWatchClock instance = ArenaWatchClock._();

  /// Test seam: the day key, the round key and the peak window read this.
  static DateTime Function() clock = DateTime.now;

  /// Called after every write. The ladder ledger attaches here so a day of
  /// watching outside the Arena is still captured before the clock's
  /// seven-day history drops it.
  static void Function()? onPersist;

  static const String _kDay = 'awc_day';
  static const String _kRound = 'awc_round';
  static const String _kRoundMs = 'awc_round_ms';
  static const String _kRoundViews = 'awc_round_views';
  static const String _kRoundStart = 'awc_round_start';
  static const String _kDayMs = 'awc_day_ms';
  static const String _kDayViews = 'awc_day_views';
  static const String _kBonus = 'awc_bonus';
  static const String _kHist = 'awc_hist';
  static const String _kFlushed = 'awc_flushed_ms';

  static const List<String> _keys = [
    _kDay, _kRound, _kRoundMs, _kRoundViews, _kRoundStart, _kDayMs,
    _kDayViews, _kBonus, _kHist, _kFlushed,
  ];

  bool _loaded = false;
  String _day = '';
  String _round = '';
  int _roundMs = 0; // peak-adjusted verified ms this round
  int _roundViews = 0;
  int _roundStartMs = 0;
  int _dayMs = 0; // peak-adjusted verified ms today
  int _dayViews = 0;
  int _flushedMs = 0;

  // Per-session meter. In memory only: a session is one Arena visit, so it
  // must not survive a restart. It is the bar that keeps moving after the
  // round and day caps are hit, so a heavy viewer still feels every episode.
  int _sessionMs = 0;
  int _sessionViews = 0;
  // One credit per episode per visit: an episode feeds the visit bar once, and
  // replaying it in the same visit earns nothing more.
  String _sessionEp = '';
  final Set<String> _sessionSpent = <String>{};
  final Set<String> _bonusPaid = <String>{};
  Map<String, List<int>> _hist = <String, List<int>>{};

  // Last tick, for the delta.
  String _lastEp = '';
  int _lastPosMs = -1;
  int _lastAtMs = 0;

  bool get loaded => _loaded;

  /// Hydrates from disk. Safe to call on every screen open.
  Future<void> ensureLoaded() async {
    if (_loaded) return;
    final p = await SharedPreferences.getInstance();
    _day = p.getString(_kDay) ?? '';
    _round = p.getString(_kRound) ?? '';
    _roundMs = p.getInt(_kRoundMs) ?? 0;
    _roundViews = p.getInt(_kRoundViews) ?? 0;
    _roundStartMs = p.getInt(_kRoundStart) ?? 0;
    _dayMs = p.getInt(_kDayMs) ?? 0;
    _dayViews = p.getInt(_kDayViews) ?? 0;
    _flushedMs = p.getInt(_kFlushed) ?? 0;
    _bonusPaid
      ..clear()
      ..addAll(p.getStringList(_kBonus) ?? const <String>[]);
    try {
      final raw = p.getString(_kHist);
      if (raw != null) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        _hist = <String, List<int>>{
          for (final e in m.entries)
            e.key: [
              for (var i = 0; i < 3; i++)
                i < (e.value as List).length
                    ? ((e.value as List)[i] as num).toInt()
                    : 0
            ],
        };
      }
    } catch (_) {
      _hist = <String, List<int>>{};
    }
    _loaded = true;
    _roll(clock());
  }

  /// One playback tick. Called from the player's controller listener; it must
  /// stay synchronous and cheap.
  void onTick({
    required String episodeId,
    required String seriesId,
    required int positionMs,
    required int durationMs,
    required bool playing,
    required bool foreground,
    required double speed,
  }) {
    final now = clock();
    final nowMs = now.millisecondsSinceEpoch;
    if (!_loaded) {
      _lastAtMs = nowMs;
      return;
    }
    _roll(now);
    if (episodeId != _lastEp) {
      // A new episode (or the first tick): start the delta here.
      _lastEp = episodeId;
      _lastPosMs = positionMs;
      _lastAtMs = nowMs;
      return;
    }
    final lastAt = _lastAtMs;
    final lastPos = _lastPosMs;
    _lastAtMs = nowMs;
    _lastPosMs = positionMs;
    if (lastAt <= 0 || lastPos < 0) return;
    // A backward jump is a rewind or a replay, and either way this episode has
    // had its credit for the visit.
    if (positionMs < lastPos) _sessionSpent.add(episodeId);
    final ms = verifiedWatchMs(
      wallMs: nowMs - lastAt,
      posDeltaMs: positionMs - lastPos,
      playing: playing,
      foreground: foreground,
      speed: speed,
    );
    if (ms <= 0) return;
    _credit(ms, now, episodeId);
  }

  /// An episode reached its end. Pays the completion bonus once per episode
  /// per day, and counts one view.
  void onEpisodeComplete({
    required String episodeId,
    required String seriesId,
    required int runtimeSeconds,
    // Required on purpose: a caller that forgets it reopens the scrub hole,
    // and the guard belongs here at the door, not at the call site.
    required int playedSeconds,
  }) {
    if (!_loaded) return;
    // Seek-to-the-end earns nothing here either. Same floor as the missions
    // log, read from it rather than retyped, so the two cannot disagree.
    if (runtimeSeconds <= 0) return;
    if (playedSeconds * 100 < runtimeSeconds * WatchLog.finishFloorPct) return;
    final now = clock();
    _roll(now);
    final key = '$episodeId|$_day';
    if (!_bonusPaid.add(key)) return;
    final firstThisVisit = !_sessionSpent.contains(episodeId);
    _sessionSpent.add(episodeId);
    final mult = peakNow(now) ? HeroConfig.arenaPeakMultiplier : 1;
    final bonusMs = completionBonusSeconds(runtimeSeconds) * 1000 * mult;
    if (bonusMs > 0) {
      _roundMs += bonusMs;
      _dayMs += bonusMs;
      if (firstThisVisit) _sessionMs += bonusMs;
    }
    _roundViews += 1;
    _dayViews += 1;
    _bumpViews(dayKey(now));
    if (firstThisVisit) _sessionViews += 1;
    _persist();
  }

  /// The round clock starts at the first verified second, so leaving the
  /// Arena and coming back finds the same round running.
  void markRoundStart(DateTime at) {
    _roll(at);
    if (_roundStartMs > 0) return;
    _roundStartMs = at.millisecondsSinceEpoch;
    _persist();
  }

  /// When the current round started, or null when there is no round running
  /// in this slot. A start from an earlier slot never leaks into this one.
  DateTime? roundStartedAt() {
    if (_roundStartMs <= 0) return null;
    if (_round != roundKey(clock())) return null;
    return DateTime.fromMillisecondsSinceEpoch(_roundStartMs);
  }

  /// The most power one round can yield: every episode watched to the end, at
  /// the multiplier in force now, plus the completion bonus the clock pays.
  /// The power bar scales to this so a flawless round fills its track - the
  /// bar used to scale to arenaPowerCeiling (205) and a perfect round filled
  /// 8.3% of it.
  ///
  /// The first tick of each episode only starts the delta, so one second per
  /// episode is not credited; that is subtracted here so the scale matches
  /// what a perfect round actually pays.
  int roundPowerMax({DateTime? at}) {
    final now = at ?? clock();
    final mult = peakNow(now) ? HeroConfig.arenaPeakMultiplier : 1;
    final epSec = HeroConfig.arenaEpisodeMinutes * 60;
    final perEp = (epSec - 1 + completionBonusSeconds(epSec)) * mult;
    return HeroConfig.arenaEpisodesPerRound * perEp * HeroConfig.arenaWpPerMinute ~/ 60;
  }

  /// Watch power earned this round. Uncapped: the round is bounded by its
  /// episodes, not by a power ceiling, so there is nothing left to clamp.
  int wpThisRound([String? roundKeyOverride]) {
    final key = roundKeyOverride ?? _round;
    if (key != _round) return 0;
    return (_roundMs * HeroConfig.arenaWpPerMinute) ~/ 60000;
  }

  /// Views finished this round, capped at the round's own length.
  int viewsThisRound() =>
      math.min(_roundViews, HeroConfig.arenaEpisodesPerRound);

  /// True when this round has watched all the episodes it is made of.
  bool roundComplete() => rawViewsThisRound() >= HeroConfig.arenaEpisodesPerRound;

  /// Views finished this round, uncapped (for the result card's own line).
  int rawViewsThisRound() => _roundViews;

  int wpToday() => (_dayMs * HeroConfig.arenaWpPerMinute) ~/ 60000;

  int viewsToday() => _dayViews;

  /// Starts a visit to the Arena. The session meter resets; nothing else does.
  void beginSession() {
    _sessionMs = 0;
    _sessionViews = 0;
    _sessionEp = '';
    _sessionSpent.clear();
  }

  /// Power earned this visit, with its own small cap, independent of the
  /// round and the day. Only verified playback feeds it.
  int sessionWp() => math.min(
      (_sessionMs * HeroConfig.arenaWpPerMinute) ~/ 60000,
      HeroConfig.arenaSessionPowerCap);

  int sessionViews() => _sessionViews;

  /// Points this visit's session power is worth, paid through the shared pot.
  int sessionPoints() =>
      math.min(sessionWp() * HeroConfig.arenaPointsPerSessionWp,
          HeroConfig.arenaSessionPowerCap * HeroConfig.arenaPointsPerSessionWp);

  String get roundId => _round;
  String get dayId => _day;

  /// How fast this viewer earns power per minute of watching, over the last
  /// seven days: 1.0 at 1x, higher for someone who watches in the peak window.
  /// Used to pace the opponent, never to score the player.
  double pace7() {
    var raw = 0;
    var adj = 0;
    for (final e in _hist.values) {
      raw += e[0];
      adj += e[1];
    }
    if (raw < 60000) return 1.0;
    return (adj / raw).clamp(0.5, 3.0);
  }

  /// Verified raw milliseconds on [day], unmultiplied. Zero when the clock
  /// no longer holds that day.
  int rawMsOn(String day) {
    final e = _hist[day];
    return e == null || e.isEmpty ? 0 : e[0];
  }

  /// Peak-adjusted milliseconds on [day]. The ratio against [rawMsOn] is the
  /// factor the clock already applied, and the ladder reads it rather than
  /// storing a second one.
  int adjMsOn(String day) {
    final e = _hist[day];
    return e == null || e.length < 2 ? 0 : e[1];
  }

  /// Distinct episodes finished on [day], one credit each.
  int viewsOn(String day) {
    final e = _hist[day];
    return e == null || e.length < 3 ? 0 : e[2];
  }

  /// The days the history still holds, oldest first.
  List<String> historyDays() => _hist.keys.toList()..sort();

  /// Whether the current local hour is inside the peak window.
  static bool peakNow(DateTime now) {
    final a = HeroConfig.arenaPeakHourStart;
    final b = HeroConfig.arenaPeakHourEnd;
    return HeroConfig.arenaPeakMultiplier > 1 && a < b && now.hour >= a && now.hour < b;
  }

  void _credit(int ms, DateTime now, String episodeId) {
    final mult = peakNow(now) ? HeroConfig.arenaPeakMultiplier : 1;
    final adj = ms * mult;
    _roundMs += adj;
    _dayMs += adj;
    _sessionCredit(adj, episodeId);
    if (_roundStartMs == 0) _roundStartMs = now.millisecondsSinceEpoch;
    _bumpHistory(dayKey(now), ms, adj);
    _flushedMs += ms;
    // One write per ten seconds of watching, plus on completion and flush.
    if (_flushedMs >= 10000) {
      _flushedMs = 0;
      _persist();
    }
  }

  /// The visit bar's anti-farm rule. An episode feeds it once. Leaving it,
  /// finishing it, or jumping back inside it closes it, so a replay in the
  /// same visit adds nothing. Watching something else still moves the bar.
  void _sessionCredit(int adjMs, String episodeId) {
    if (episodeId != _sessionEp) {
      if (_sessionEp.isNotEmpty) _sessionSpent.add(_sessionEp);
      _sessionEp = episodeId;
    }
    if (_sessionSpent.contains(episodeId)) return;
    _sessionMs += adjMs;
  }

  /// Day and round keys, forward only: a clock set backwards cannot re-open
  /// yesterday's caps.
  void _roll(DateTime now) {
    var dirty = false;
    final d = dayKey(now);
    if (_day.isEmpty) {
      _day = d;
      dirty = true;
    } else if (d.compareTo(_day) > 0) {
      _day = d;
      _dayMs = 0;
      _dayViews = 0;
      _bonusPaid.clear();
      dirty = true;
    }
    final r = roundKey(now);
    if (_round != r) {
      _round = r;
      _roundMs = 0;
      _roundViews = 0;
      _roundStartMs = 0;
      dirty = true;
    }
    if (dirty) _persist();
  }

  /// The third slot is the day's distinct episodes. The ladder reads the
  /// history as its base: raw ms, peak-adjusted ms, views.
  void _bumpViews(String day) {
    final e = _hist.putIfAbsent(day, () => <int>[0, 0, 0]);
    while (e.length < 3) {
      e.add(0);
    }
    e[2] += 1;
  }

  void _bumpHistory(String day, int rawMs, int adjMs) {
    final e = _hist.putIfAbsent(day, () => <int>[0, 0, 0]);
    while (e.length < 3) {
      e.add(0);
    }
    e[0] += rawMs;
    e[1] += adjMs;
    if (_hist.length > 8) {
      final days = _hist.keys.toList()..sort();
      while (days.length > 7) {
        _hist.remove(days.removeAt(0));
      }
    }
  }

  /// Writes the tally. Called on completion, every ten seconds of watching,
  /// and from the player's dispose.
  Future<void> flush() => _persist();

  Future<void> _persist() async {
    if (!_loaded) return;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kDay, _day);
    await p.setString(_kRound, _round);
    await p.setInt(_kRoundMs, _roundMs);
    await p.setInt(_kRoundViews, _roundViews);
    await p.setInt(_kRoundStart, _roundStartMs);
    await p.setInt(_kDayMs, _dayMs);
    await p.setInt(_kDayViews, _dayViews);
    await p.setInt(_kFlushed, _flushedMs);
    await p.setStringList(_kBonus, _bonusPaid.toList());
    await p.setString(
        _kHist, jsonEncode(<String, List<int>>{for (final e in _hist.entries) e.key: e.value}));
    onPersist?.call();
  }

  /// Test seam: clears memory and the stored keys.
  Future<void> resetForTest() async {
    _loaded = false;
    _day = '';
    _round = '';
    _roundMs = 0;
    _roundViews = 0;
    _roundStartMs = 0;
    _dayMs = 0;
    _dayViews = 0;
    _flushedMs = 0;
    _sessionMs = 0;
    _sessionViews = 0;
    _sessionEp = '';
    _sessionSpent.clear();
    _bonusPaid.clear();
    _hist = <String, List<int>>{};
    _lastEp = '';
    _lastPosMs = -1;
    _lastAtMs = 0;
    clock = DateTime.now;
    final p = await SharedPreferences.getInstance();
    for (final k in _keys) {
      await p.remove(k);
    }
  }
}
