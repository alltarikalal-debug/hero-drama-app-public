import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../checkin_streak.dart' show dayKey;
import 'watch_snapshot.dart';

/// The one watch seam.
///
/// Missions read playback through this interface and nothing else, so when the
/// Arena's watch clock lands it implements the same three methods and the
/// missions keep working unchanged. The player is the only writer: seconds are
/// accumulated while the video is actually playing, and an episode only counts
/// once it has really played to its end.
abstract class WatchProgressSource {
  /// Activity for one calendar day.
  Future<WatchSnapshot> forDay(DateTime day);

  /// Activity for the week containing [day], Monday 00:00 to now.
  Future<WatchSnapshot> forWeek(DateTime day);

  /// Activity since install.
  Future<WatchSnapshot> lifetime();
}

/// Prefs-backed writer + the default [WatchProgressSource].
///
/// Storage is one JSON blob per day (`watch_day_YYYY-MM-DD`) plus a running
/// total (`watch_total_v1`), so a mission's progress survives a restart and a
/// period rollover needs no migration: the day key simply changes.
class WatchLog implements WatchProgressSource {
  WatchLog._();

  static final WatchLog instance = WatchLog._();

  /// The floor for "this episode really finished", as a percentage of its
  /// runtime. One number, read by the missions log and by the Arena watch
  /// clock, so the two can never disagree about what finished means.
  static const int finishFloorPct = 85;

  static const String _kDayPrefix = 'watch_day_';
  static const String _kTotal = 'watch_total_v1';
  static const String _kDays = 'watch_days_v1';

  /// Keep this many days of per-day history; the weekly missions need 7.
  static const int _keepDays = 45;

  /// Read side. Missions ask this, never the prefs directly, so the Arena can
  /// swap the source later with [useSource].
  WatchProgressSource _source = const PrefsWatchSource();

  WatchProgressSource get source => _source;

  void useSource(WatchProgressSource source) => _source = source;

  // --- writes (the player is the only caller) ------------------------------

  /// Adds seconds that really played. The player accumulates them itself: a
  /// pause, a stall or a backgrounded app earns nothing, and a seek moves the
  /// position without moving this.
  Future<void> addPlayingSeconds(int seconds, {DateTime? at}) async {
    if (seconds <= 0) return;
    final when = at ?? DateTime.now();
    final p = await SharedPreferences.getInstance();
    final day = _read(p, '$_kDayPrefix${dayKey(when)}');
    day['s'] = _int(day['s']) + seconds;
    await _write(p, '$_kDayPrefix${dayKey(when)}', day);
    final total = _read(p, _kTotal);
    total['s'] = _int(total['s']) + seconds;
    await _write(p, _kTotal, total);
    await _rememberDay(p, dayKey(when));
  }

  /// Credits one finished episode. Returns true only when it was newly
  /// counted: an episode counts once per day, and only when at least 85% of
  /// its runtime actually played, so seeking to the end earns nothing.
  Future<bool> episodeFinished({
    required String episodeId,
    required String seriesId,
    required String worldId,
    required int playedSeconds,
    required int runtimeSeconds,
    bool seriesComplete = false,
    DateTime? at,
  }) async {
    if (episodeId.isEmpty || seriesId.isEmpty) return false;
    if (runtimeSeconds <= 0) return false;
    if (playedSeconds * 100 < runtimeSeconds * finishFloorPct) return false;

    final when = at ?? DateTime.now();
    final key = dayKey(when);
    final p = await SharedPreferences.getInstance();

    final day = _read(p, '$_kDayPrefix$key');
    final episodes = _strings(day['e']);
    if (episodes.contains(episodeId)) return false;
    episodes.add(episodeId);
    day['e'] = episodes;
    day['se'] = _addUnique(_strings(day['se']), seriesId);
    day['w'] = _addUnique(_strings(day['w']), worldId);
    if (when.hour >= 20 && when.hour < 23) {
      day['p'] = _int(day['p']) + 1;
    }
    if (seriesComplete) {
      day['f'] = _addUnique(_strings(day['f']), seriesId);
    }
    await _write(p, '$_kDayPrefix$key', day);

    final total = _read(p, _kTotal);
    total['e'] = _int(total['e']) + 1;
    total['se'] = _addUnique(_strings(total['se']), seriesId);
    total['w'] = _addUnique(_strings(total['w']), worldId);
    if (when.hour >= 20 && when.hour < 23) {
      total['p'] = _int(total['p']) + 1;
    }
    if (seriesComplete) {
      total['f'] = _addUnique(_strings(total['f']), seriesId);
    }
    total['d'] = _addUnique(_strings(total['d']), key);
    await _write(p, _kTotal, total);

    await _rememberDay(p, key);
    return true;
  }

  /// Records that a series was watched to its last episode, for a series the
  /// player reached the end of without the episode-end path firing twice.
  Future<void> seriesFinished(String seriesId, {DateTime? at}) async {
    if (seriesId.isEmpty) return;
    final when = at ?? DateTime.now();
    final key = dayKey(when);
    final p = await SharedPreferences.getInstance();
    final day = _read(p, '$_kDayPrefix$key');
    day['f'] = _addUnique(_strings(day['f']), seriesId);
    await _write(p, '$_kDayPrefix$key', day);
    final total = _read(p, _kTotal);
    total['f'] = _addUnique(_strings(total['f']), seriesId);
    await _write(p, _kTotal, total);
  }

  // --- reads ---------------------------------------------------------------

  @override
  Future<WatchSnapshot> forDay(DateTime day) async {
    final p = await SharedPreferences.getInstance();
    final key = dayKey(day);
    return _snapshotOf(_read(p, '$_kDayPrefix$key'), activeDay: key);
  }

  @override
  Future<WatchSnapshot> forWeek(DateTime day) async {
    final p = await SharedPreferences.getInstance();
    final monday = DateTime(day.year, day.month, day.day)
        .subtract(Duration(days: day.weekday - 1));
    var snapshot = WatchSnapshot.empty;
    for (var i = 0; i < 7; i++) {
      final d = monday.add(Duration(days: i));
      if (d.isAfter(day)) break;
      final key = dayKey(d);
      snapshot =
          snapshot.merge(_snapshotOf(_read(p, '$_kDayPrefix$key'), activeDay: key));
    }
    return snapshot;
  }

  @override
  Future<WatchSnapshot> lifetime() async {
    final p = await SharedPreferences.getInstance();
    final total = _read(p, _kTotal);
    final finishedSeries = _strings(total['f']);
    return WatchSnapshot(
      seconds: _int(total['s']),
      // All-time episodes are a count, not a list: 100 finished episodes of
      // the same series must read as 100, not as one id.
      episodeIds: List<String>.generate(
          _int(total['e']), (i) => 'total-episode-$i',
          growable: false),
      seriesIds: _strings(total['se']),
      worldIds: _strings(total['w']),
      peakEpisodes: _int(total['p']),
      finishedSeriesIds: finishedSeries,
      activeDayKeys: _strings(total['d']),
    );
  }

  // --- storage helpers -----------------------------------------------------

  WatchSnapshot _snapshotOf(Map<String, dynamic> raw, {required String activeDay}) {
    final episodes = _strings(raw['e']);
    return WatchSnapshot(
      seconds: _int(raw['s']),
      episodeIds: episodes,
      seriesIds: _strings(raw['se']),
      worldIds: _strings(raw['w']),
      peakEpisodes: _int(raw['p']),
      finishedSeriesIds: _strings(raw['f']),
      activeDayKeys: episodes.isEmpty ? const <String>[] : <String>[activeDay],
    );
  }

  /// Remembers the day for pruning, and drops days older than [_keepDays].
  Future<void> _rememberDay(SharedPreferences p, String key) async {
    final days = _addUnique(_strings(p.getStringList(_kDays) ?? const []), key);
    if (days.length > _keepDays) {
      final cutoff = DateTime.now().subtract(const Duration(days: _keepDays));
      final kept = <String>[];
      for (final d in days) {
        final parsed = DateTime.tryParse(d);
        if (parsed == null) continue;
        if (parsed.isBefore(cutoff)) {
          await p.remove('$_kDayPrefix$d');
        } else {
          kept.add(d);
        }
      }
      await p.setStringList(_kDays, kept);
      return;
    }
    await p.setStringList(_kDays, days);
  }

  Map<String, dynamic> _read(SharedPreferences p, String key) {
    final raw = p.getString(key);
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // A truncated blob (killed mid-write) must read as "nothing watched",
      // never as a crash on the next tick.
    }
    return <String, dynamic>{};
  }

  Future<void> _write(
          SharedPreferences p, String key, Map<String, dynamic> value) =>
      p.setString(key, jsonEncode(value));

  static List<String> _strings(Object? v) =>
      v is List ? v.whereType<String>().toList() : <String>[];

  static int _int(Object? v) => v is num ? v.toInt() : 0;

  static List<String> _addUnique(List<String> list, String value) {
    if (list.contains(value)) return list;
    return <String>[...list, value];
  }
}

/// Default read side: the prefs log above.
class PrefsWatchSource implements WatchProgressSource {
  const PrefsWatchSource();

  @override
  Future<WatchSnapshot> forDay(DateTime day) => WatchLog.instance.forDay(day);

  @override
  Future<WatchSnapshot> forWeek(DateTime day) => WatchLog.instance.forWeek(day);

  @override
  Future<WatchSnapshot> lifetime() => WatchLog.instance.lifetime();
}
