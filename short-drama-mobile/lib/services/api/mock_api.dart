import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/core/zt.dart';
import 'dart:async';
import 'offline_queue.dart';
import '../arena/arena_repository.dart';
import 'dart:convert';
import 'dart:math' as math;
import '../checkin_streak.dart';
import '../missions/mission_catalog.dart';
import '../time_service.dart';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'mock_payload_zh.dart';
import 'package:drama_now/services/language_service.dart';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/firebase/remote_config_service.dart';
import 'package:drama_now/core/app_knobs.dart';

/// Offline "mock data" mode.
///
/// The full library (series, genres, home sections, shorts, rewards) ships
/// inside the app as JSON assets captured from the real backend, so the app
/// shows content with no server. Every request goes to the real server when
/// `api_base_url` is set and reachable; otherwise it is answered from here.
const String kSampleVideoUrl = 'asset:assets/mock/sample.mp4';

/// The ten bundled trial episodes: the only entries that play real video, from
/// local assets with no network call. Everything else keeps the sample clip.
/// Keyed by the episode id the mock catalogue mints (`<seriesId>-ep<n>`).
const Map<String, String> kTrialEpisodeAssets = {
  'trial-wolf-king-twins-ep1': 'asset:assets/episodes/wolf-king-twins_ep01.mp4',
  'trial-wolf-king-twins-ep2': 'asset:assets/episodes/wolf-king-twins_ep02.mp4',
  'trial-wolf-king-twins-ep3': 'asset:assets/episodes/wolf-king-twins_ep03.mp4',
  'trial-war-god-ep1': 'asset:assets/episodes/war-god_ep01.mp4',
  'trial-war-god-ep2': 'asset:assets/episodes/war-god_ep02.mp4',
  'trial-war-god-ep3': 'asset:assets/episodes/war-god_ep03.mp4',
  'trial-xiaofubao-fujia-ep1': 'asset:assets/episodes/xiaofubao-fujia_ep01.mp4',
  'trial-xiaofubao-fujia-ep2': 'asset:assets/episodes/xiaofubao-fujia_ep02.mp4',
  'trial-xiaofubao-fujia-ep3': 'asset:assets/episodes/xiaofubao-fujia_ep03.mp4',
  // Source file is EP002: the series' EP001 was not usable, so the trial run
  // ships this one as its only episode.
  'trial-cthulhu-abyss-ep1': 'asset:assets/episodes/cthulhu-abyss_ep02.mp4',
};

/// The local file for an episode id, or null when it has no bundled video.
String? localEpisodeAsset(String episodeId) => kTrialEpisodeAssets[episodeId];

/// Episode number as a viewer reads it: 第3集 under zh, "Episode 3" otherwise.
/// A Chinese app never prints the English word with a number after it.
///
/// Takes the language the caller is drawing, falling back to the global for a
/// caller with no tree (the seasonTier shape). The mock catalogue does have a
/// source of its own - [_interfaceLang] resolved it before the first asset was
/// read - so it passes that rather than letting each episode title decide for
/// itself which language the app is in.
String mockEpisodeTitle(int n, {String? localeName}) =>
    (localeName ?? ZT.code) == 'zh' ? '第$n集' : 'Episode $n';

/// What this episode's video actually is, in the language asked for. Both
/// sentences are about the bundled files, so they belong with the trial
/// catalogue rather than in the payload overlay.
String mockEpisodeDescription(String episodeId, {String? localeName}) {
  final zh = (localeName ?? ZT.code) == 'zh';
  return localEpisodeAsset(episodeId) != null
      ? (zh ? '试看集：本地内置视频，可离线播放。' : 'Trial episode: bundled local file, plays offline.')
      : (zh ? '演示视频，正式剧集文件上传后替换。' : 'Demo video until the real episode file is uploaded.');
}

class MockApi {
  MockApi._();
  static final MockApi instance = MockApi._();

  List<Map<String, dynamic>> _series = const [];
  Map<String, Map<String, dynamic>> _byId = const {};
  List<Map<String, dynamic>> _home = const [];
  final Map<String, dynamic> _raw = {};
  bool _loaded = false;
  final Map<String, String> _epVtt = {};
  SharedPreferences? _prefs;
  // Local user state so favorites, history, comments and ratings work offline.
  final Set<String> _fav = {}, _liked = {}, _follow = {};
  final Map<String, Map<String, dynamic>> _hist = {}; // seriesId -> last watch
  final Map<String, Map<String, Map<String, dynamic>>> _prog =
      {}; // seriesId -> episodeId -> progress
  final Map<String, List<Map<String, dynamic>>> _comments = {};
  final Map<String, int> _ratings = {};
  String? _ciLast;
  int _ciStreak = 0, _ciBonus = 0;
  String? _lanternDay;
  int _lanternN = 0;
  final Set<String> _bubbleDone = {}; // coin bubble ids already paid
  static const int kLanternCoinsPerDay = AppKnobs.lanternCoinsPerDay;
  // --- coin economy (one balance, every earn path credits it, every sink
  // debits it) -------------------------------------------------------------
  int _spent = 0; // total coins debited
  final Set<String> _tasksDone = {}; // starter task slugs claimed
  final Set<String> _unlocked = {}; // episode ids bought with coins
  final Set<String> _chestsClaimed = {};
  final Map<String, String> _missionClaims = {}; // slug -> day claimed

  /// The unread count the bell draws, so reading a notification moves the
  /// badge without waiting for the screen to be reopened.
  static final ValueNotifier<int> unreadFeed = ValueNotifier<int>(0);

  int _unreadNow() {
    final raw = _raw['notifications'];
    if (raw is! Map || raw['items'] is! List) return 0;
    var n = 0;
    for (final e in raw['items'] as List) {
      final m = Map<String, dynamic>.from(e as Map);
      final id = '${m['id']}';
      final read = _readNotifs.contains(id) || m['readAt'] != null;
      if (!read) n++;
    }
    return n;
  }

  /// Notification ids the viewer has opened. The unread count is computed
  /// from the list and this set, never from a number in the payload: a static
  /// count meant reading a notification changed nothing.
  final Set<String> _readNotifs = {};
  String? _adDay;
  int _adCoinsToday = 0;
  String? _wheelDay;
  int _wheelSpinsUsed = 0;
  int _wheelPaidUsed = 0;
  /// The prize a resolved spin owes the player but has not paid yet: the wheel
  /// pays when it stops, not when the request returns (owner report 4).
  int _wheelPending = 0;
  String? _dayCounters;
  final Set<String> _watchedToday = {}; // episode ids started today
  final Set<String> _likedToday = {};
  final Set<String> _sharedToday = {};
  int _watchSecondsToday = 0;
  int _watchClaimedToday = 0;
  /// True once the app itself has written a notifications preference. The
  /// bundled user starts with notifications on, so only this write proves the
  /// player switched them on.
  bool _notifWritten = false;
  bool _referred = false;
  static const int kFreeEpisodes = AppKnobs.freeEpisodes;
  static const int kEpisodeCoinCost = AppKnobs.episodeCoinCost;
  static const int kAdCoinsPerDay = AppKnobs.adCoinsPerDay;
  static const int kReferralCoins = AppKnobs.referralCoins;
  final math.Random _rnd = math.Random();

  /// Live balance for UI chips (header pill). Null until the offline mock
  /// has loaded; real backends keep using the signed-in user's balance.
  static final ValueNotifier<int?> balanceFeed = ValueNotifier<int?>(null);

  int get _balance {
    final b = AppKnobs.startingCoins + _ciBonus - _spent;
    if (balanceFeed.value != b) {
      Future.microtask(() => balanceFeed.value = b);
    }
    return b;
  }
  // Coin ledger shown on the wallet history screen. Every credit goes through
  // _credit so the header, rewards screen and history share one balance.
  final List<Map<String, dynamic>> _ledger = [];
  /// Credits [amount] for [type] against the one balance and returns what the
  /// caps let through, which can be less than asked - or zero. The order is
  /// load-bearing: _ciBonus is bumped first and balanceAfter is read from
  /// _balance at append time, so every row keeps the balance it left behind.
  int _credit(int amount, String type) {
    final granted = _coinGrant(type, amount);
    if (granted <= 0) return 0;
    _ciBonus += granted;
    _ledger.add({
      'id': 'tx-${_ledger.length + 1}-${clock().millisecondsSinceEpoch}',
      'amount': granted,
      'type': type,
      'balanceAfter': _balance,
      'createdAt': clock().toUtc().toIso8601String(),
    });
    return granted;
  }

  void _debit(int amount, String type) {
    _spent += amount;
    _ledger.add({
      'id': 'tx-${_ledger.length + 1}-${clock().millisecondsSinceEpoch}',
      'amount': -amount,
      'type': type,
      'balanceAfter': _balance,
      'createdAt': clock().toUtc().toIso8601String(),
    });
  }

  String? _snakeDay;
  int _snakeToday = 0;

  /// The coin day for caps and the ceiling, rolled at
  /// [HeroConfig.coinResetHour] so the ceiling can move later without touching
  /// the reward routes' own midnight.
  void _rollCoinDay() {
    final today =
        dayKey(clock().subtract(Duration(hours: HeroConfig.coinResetHour)));
    if (_coinDay == today) return;
    _coinDay = today;
    _srcEarned.clear();
    _srcUnits.clear();
    _paidDay.clear();
  }

  /// The coin day the caps are counting. A caller that needs a once-a-day
  /// source id appends this instead of inventing its own date string.
  String get coinDayKey {
    _rollCoinDay();
    return _coinDay ?? '';
  }

  /// Which capped source a ledger [type] belongs to. Anything unrecognised is
  /// uncapped per source and only meets the daily ceiling, so a new reward
  /// route can never be blocked by a cap nobody wrote for it.
  static String _coinSourceFor(String type) {
    if (type.startsWith('arena')) return 'arena';
    if (type.startsWith('snake') || type.startsWith('match3')) return 'games';
    if (type.startsWith('game')) return 'games';
    if (type.startsWith('mission')) return 'mission';
    if (type.startsWith('thief')) return 'thief';
    if (type.startsWith('bubble') || type.startsWith('coin_bubble')) return 'bubble';
    if (type.startsWith('lantern')) return 'games';
    return 'other';
  }

  int get _coinTotal => _srcEarned.values.fold<int>(0, (a, b) => a + b);

  /// The one place a coin cap is applied. Every credit in the app passes here,
  /// so the per-source caps and the single daily ceiling cannot drift apart.
  int _coinGrant(String type, int amount) {
    if (amount <= 0) return 0;
    _rollCoinDay();
    final source = _coinSourceFor(type);
    var granted = amount;
    final cap = HeroConfig.coinSourceCap(source);
    if (cap > 0) {
      granted = math.min(granted, math.max(0, cap - (_srcEarned[source] ?? 0)));
    }
    granted =
        math.min(granted, math.max(0, HeroConfig.coinDailyCeiling - _coinTotal));
    if (granted <= 0) return 0;
    _srcEarned[source] = (_srcEarned[source] ?? 0) + granted;
    return granted;
  }

  /// The one balance, for features that must read it (the Thief decides what
  /// to steal from it). Same number the header chip shows.
  int get coinBalance => _balance;

  /// The one way to take coins away from outside this file. Never goes below
  /// zero; returns what was actually taken. Same ledger, same wallet history.
  int debitCoins(int amount, String type) {
    if (amount <= 0) return 0;
    final taken = math.min(amount, _balance);
    if (taken <= 0) return 0;
    _debit(taken, type);
    _save();
    return taken;
  }

  /// How many units a source has been paid for today. The Arena uses it to pay
  /// only the episodes it has not paid for yet.
  int coinsUnitsToday(String source) {
    _rollCoinDay();
    return _srcUnits[source] ?? 0;
  }

  /// Coins the shared games pot has paid today across Snake, Match-3 and
  /// the Arena together. The pot day rolls at [HeroConfig.gameResetHour],
  /// the same roll the game score routes use.
  int get gamePotEarnedToday {
    _rollSnakeDay();
    return _snakeToday;
  }

  /// The one way a feature outside this file adds coins: the caps, the daily
  /// ceiling and a per-[sourceId] dedupe, then the same balance and the same
  /// wallet history the reward routes write. Idempotent for a given sourceId.
  ///
  /// The caps are the calling source's own ([HeroConfig.coinSourceCap] /
  /// [HeroConfig.coinSourceMaxUnits], from `coins.sources.<source>`) plus the
  /// one daily ceiling ([HeroConfig.coinDailyCeiling]) across every source. A
  /// source whose `dailyCap` is 0 has no cap of its own and the ceiling is its
  /// only limit, which is the Arena's case: since 2026-12-07 the Arena pays for
  /// watching through its own two doors (`arena_episode`, `arena_minute`) at
  /// `coins.sources.arena` rates. It does not go through the games pot, and it
  /// never pays for match points.
  ({int requested, int granted, int balance, int totalToday, int ceiling,
      int sourceEarned, int sourceCap, String reason}) creditCoins({
    required String source,
    required String sourceId,
    required int points,
    int units = 1,
    String? type,
    bool daily = true,
  }) {
    // Sync on purpose: the reward routes run inside respond(), which cannot
    // await, and they credit through this same door. The vault is loaded at
    // app start through the API layer; a caller that can run before the first
    // request should await MockApi.instance.ensureLoaded() once.
    _rollCoinDay();
    final txType = type ?? '${source}_coin';
    final tag = '$source|$sourceId';
    final cap = HeroConfig.coinSourceCap(source);
    final maxUnits = HeroConfig.coinSourceMaxUnits(source);
    final ceiling = HeroConfig.coinDailyCeiling;
    final earnedBefore = _srcEarned[source] ?? 0;
    final hitsCeiling = _coinTotal + points > ceiling;

    final paid = daily ? _paidDay : _paidEver;
    var granted = 0;
    var reason = 'ok';
    if (paid.contains(tag)) {
      reason = 'duplicate';
    } else if (maxUnits > 0 && (_srcUnits[source] ?? 0) >= maxUnits) {
      reason = 'source_cap';
    } else {
      granted = _credit(points, txType);
      if (granted >= points) {
        reason = 'ok';
      } else if (hitsCeiling) {
        reason = 'daily_ceiling';
      } else {
        reason = 'source_cap';
      }
      if (granted > 0) {
        _srcUnits[source] = (_srcUnits[source] ?? 0) + units;
        paid.add(tag);
        if (!daily) {
          while (_paidEver.length > _paidEverMax) {
            _paidEver.remove(_paidEver.first);
          }
        }
      }
      _save();
    }
    return (
      requested: points,
      granted: granted,
      balance: _balance,
      totalToday: _coinTotal,
      ceiling: ceiling,
      sourceEarned: _srcEarned[source] ?? earnedBefore,
      sourceCap: cap,
      reason: reason,
    );
  }

  // Coin caps. Every ledger row belongs to a capped source, so the per-source
  // caps and the single daily ceiling are counted here, next to the balance
  // they limit. All of it rides mock_state: one state document, one balance,
  // one wallet history.
  String? _coinDay;
  final Map<String, int> _srcEarned = {};
  final Map<String, int> _srcUnits = {};
  final Set<String> _paidDay = {}; // ids paid today, cleared with the coin day
  final Set<String> _paidEver = {}; // ids that never pay twice (weekly, lifetime)
  static const int _paidEverMax = 300;

  /// Snake's own daily counter; resets at HeroConfig.gameResetHour (local).
  void _rollSnakeDay() {
    final today = dayKey(clock().subtract(Duration(hours: HeroConfig.gameResetHour)));
    if (_snakeDay == today) return;
    _snakeDay = today;
    _snakeToday = 0;
  }

  /// Pays the prize a resolved spin is holding and clears it. Returns what it
  /// paid, which is zero when nothing was pending.
  int _payPendingWheel() {
    final coins = _wheelPending;
    if (coins <= 0) {
      _wheelPending = 0;
      return 0;
    }
    _wheelPending = 0;
    return _credit(coins, 'wheel_spin');
  }

  /// Day-scoped counters reset at local midnight.
  void _rollDay() {
    final today = dayKey(clock());
    if (_dayCounters == today) return;
    _dayCounters = today;
    _adDay = today;
    _adCoinsToday = 0;
    _wheelDay = today;
    _wheelSpinsUsed = 0;
    _wheelPaidUsed = 0;
    _watchedToday.clear();
    _likedToday.clear();
    _sharedToday.clear();
    _watchSecondsToday = 0;
    _watchClaimedToday = 0;
  }

  Map<String, dynamic> get _rewardsRaw => _raw['rewards'] as Map<String, dynamic>;

  int _missionTarget(String slug) {
    for (final m in (_rewardsRaw['missions'] as List)) {
      if ((m as Map)['slug'] == slug) return (m['target'] as num).toInt();
    }
    return 1;
  }

  int _missionCoins(String slug) {
    for (final m in (_rewardsRaw['missions'] as List)) {
      if ((m as Map)['slug'] == slug) return (m['coins'] as num).toInt();
    }
    return 0;
  }

  int _missionProgress(String slug, bool checkedIn) {
    switch (slug) {
      case 'watch_3_episodes':
        return _watchedToday.length;
      case 'watch_15_minutes':
        return _watchSecondsToday ~/ 60;
      case 'like_3_series':
        return _likedToday.length;
      case 'share_1_series':
        return _sharedToday.length;
      case 'daily_checkin':
        return checkedIn ? 1 : 0;
      default:
        return 0;
    }
  }

  /// What the bundle can prove about a starter task from state it holds, or
  /// null when it cannot prove the condition at all.
  ///
  /// A null task is not offered and its claim pays nothing: a task whose
  /// condition nothing here can check is coins for a tap, which is what the
  /// owner reported when the starter block paid out without the action. Two
  /// conditions are outside the bundle by nature. The rate task is proven by
  /// a row the server writes when the store listing opens, and there is no
  /// such store here. The email task needs a real account, and the offline
  /// library only ever holds the demo guest, so it can never be met.
  int? _taskProgress(Map t) {
    switch ('${t['actionType'] ?? ''}') {
      case 'watch_episodes':
        // Episodes the bundle actually holds, counted from the catalogue, so
        // a made-up episode id in the watch history cannot inflate the count.
        final target = (t['target'] as num?)?.toInt() ?? 1;
        var catalogue = 0;
        var watched = 0;
        for (final s in _series) {
          final sid = '${s['id']}';
          final total = (s['totalEpisodes'] as num?)?.toInt() ?? 0;
          catalogue += total;
          final episodes = _prog[sid];
          if (episodes == null) continue;
          for (var n = 1; n <= total; n++) {
            if (episodes.containsKey('$sid-ep$n')) watched++;
          }
        }
        // A target the catalogue cannot reach is a condition that can never
        // be met, so it is not offered either.
        return target > catalogue ? null : watched;
      case 'collect_series':
        final target = (t['target'] as num?)?.toInt() ?? 1;
        if (target > _series.length) return null;
        var collected = 0;
        for (final s in _series) {
          if (_fav.contains('${s['id']}')) collected++;
        }
        return collected;
      case 'invite_friend':
        return _sharedToday.isEmpty ? 0 : 1;
      case 'enable_notifications':
        return _notifWritten ? 1 : 0;
      default:
        return null;
    }
  }

  int get _streakNow {
    _rollDay();
    final now = clock();
    final claimed = _ciLast == dayKey(now);
    return liveStreak(_ciLast, _ciStreak, now) + (claimed ? 0 : 0);
  }

  int _watchClaimable(int blockMinutes, int coinsPerBlock, int dailyCap) {
    final blocks = _watchSecondsToday ~/ (blockMinutes * 60);
    final raw = blocks * coinsPerBlock - _watchClaimedToday;
    final left = dailyCap - _watchClaimedToday;
    return math.max(0, math.min(raw, left));
  }

  /// Injectable clock. Defaults to the server-anchored [TimeService]
  /// (U4): every day boundary below — coin day, game day, check-in,
  /// missions, ad/wheel caps — rolls on server time, so moving the
  /// device clock cannot farm a fresh day. Tests may still inject a
  /// fixed clock.
  DateTime Function() clock = TimeService.nowAnchored;

  void _restore() {
    try {
      final raw = _prefs?.getString('mock_state');
      if (raw == null) return;
      final m = jsonDecode(raw) as Map<String, dynamic>;
      _fav.addAll(((m['fav'] as List?) ?? const []).cast<String>());
      _liked.addAll(((m['liked'] as List?) ?? const []).cast<String>());
      _follow.addAll(((m['follow'] as List?) ?? const []).cast<String>());
      ((m['hist'] as Map?) ?? const {})
          .forEach((k, v) => _hist['$k'] = Map<String, dynamic>.from(v as Map));
      ((m['prog'] as Map?) ?? const {}).forEach((k, v) {
        _prog['$k'] = {
          for (final e in (v as Map).entries)
            '${e.key}': Map<String, dynamic>.from(e.value as Map)
        };
      });
      ((m['comments'] as Map?) ?? const {}).forEach((k, v) {
        _comments['$k'] = [
          for (final c in (v as List)) Map<String, dynamic>.from(c as Map)
        ];
      });
      ((m['ratings'] as Map?) ?? const {})
          .forEach((k, v) => _ratings['$k'] = (v as num).toInt());
      _ciLast = m['ciLast'] as String?;
      _ciStreak = (m['ciStreak'] as num?)?.toInt() ?? 0;
      _ciBonus = (m['ciBonus'] as num?)?.toInt() ?? 0;
      _lanternDay = m['lanternDay'] as String?;
      _lanternN = (m['lanternN'] as num?)?.toInt() ?? 0;
      _bubbleDone.addAll([for (final e in (m['bubbleDone'] as List? ?? const [])) '$e']);
      _ledger
        ..clear()
        ..addAll([for (final e in (m['ledger'] as List? ?? const [])) Map<String, dynamic>.from(e as Map)]);
      _spent = (m['spent'] as num?)?.toInt() ?? 0;
      balanceFeed.value = _balance;
      _tasksDone.addAll(((m['tasksDone'] as List?) ?? const []).cast<String>());
      _unlocked.addAll(((m['unlocked'] as List?) ?? const []).cast<String>());
      _chestsClaimed
          .addAll(((m['chestsClaimed'] as List?) ?? const []).cast<String>());
      ((m['missionClaims'] as Map?) ?? const {})
          .forEach((k, v) => _missionClaims['$k'] = '$v');
      _adDay = m['adDay'] as String?;
      _adCoinsToday = (m['adCoinsToday'] as num?)?.toInt() ?? 0;
      _wheelDay = m['wheelDay'] as String?;
      _wheelSpinsUsed = (m['wheelSpinsUsed'] as num?)?.toInt() ?? 0;
      _wheelPaidUsed = (m['wheelPaidUsed'] as num?)?.toInt() ?? 0;
      _wheelPending = (m['wheelPending'] as num?)?.toInt() ?? 0;
      _dayCounters = m['dayCounters'] as String?;
      _watchedToday.addAll(((m['watchedToday'] as List?) ?? const []).cast<String>());
      _likedToday.addAll(((m['likedToday'] as List?) ?? const []).cast<String>());
      _sharedToday.addAll(((m['sharedToday'] as List?) ?? const []).cast<String>());
      _watchSecondsToday = (m['watchSecondsToday'] as num?)?.toInt() ?? 0;
      _watchClaimedToday = (m['watchClaimedToday'] as num?)?.toInt() ?? 0;
      _notifWritten = m['notifWritten'] == true;
      _readNotifs.addAll(((m['readNotifs'] as List?) ?? const []).cast<String>());
      _referred = m['referred'] == true;
      _snakeDay = m['snakeDay'] as String?;
      _snakeToday = (m['snakeToday'] as num?)?.toInt() ?? 0;
      _coinDay = m['coinDay'] as String?;
      ((m['srcEarned'] as Map?) ?? const {})
          .forEach((k, v) => _srcEarned['$k'] = (v as num?)?.toInt() ?? 0);
      ((m['srcUnits'] as Map?) ?? const {})
          .forEach((k, v) => _srcUnits['$k'] = (v as num?)?.toInt() ?? 0);
      _paidDay.addAll(((m['paidDay'] as List?) ?? const []).cast<String>());
      _paidEver.addAll(((m['paidEver'] as List?) ?? const []).cast<String>());
    } catch (_) {}
  }

  void _save() {
    try {
      _prefs?.setString(
          'mock_state',
          jsonEncode({
            'fav': _fav.toList(),
            'liked': _liked.toList(),
            'follow': _follow.toList(),
            'hist': _hist,
            'prog': _prog,
            'comments': _comments,
            'ratings': _ratings,
            'ciLast': _ciLast,
            'ciStreak': _ciStreak,
            'ciBonus': _ciBonus,
            'lanternDay': _lanternDay,
            'lanternN': _lanternN,
            'bubbleDone': _bubbleDone.toList(),
            'ledger': _ledger,
            'spent': _spent,
            'tasksDone': _tasksDone.toList(),
            'unlocked': _unlocked.toList(),
            'chestsClaimed': _chestsClaimed.toList(),
            'missionClaims': _missionClaims,
            'adDay': _adDay,
            'adCoinsToday': _adCoinsToday,
            'wheelDay': _wheelDay,
            'wheelSpinsUsed': _wheelSpinsUsed,
            'wheelPaidUsed': _wheelPaidUsed,
            'wheelPending': _wheelPending,
            'dayCounters': _dayCounters,
            'watchedToday': _watchedToday.toList(),
            'likedToday': _likedToday.toList(),
            'sharedToday': _sharedToday.toList(),
            'watchSecondsToday': _watchSecondsToday,
            'watchClaimedToday': _watchClaimedToday,
            'notifWritten': _notifWritten,
            'readNotifs': _readNotifs.toList(),
            'referred': _referred,
            'snakeDay': _snakeDay,
            'snakeToday': _snakeToday,
            'coinDay': _coinDay,
            'srcEarned': _srcEarned,
            'srcUnits': _srcUnits,
            'paidDay': _paidDay.toList(),
            'paidEver': _paidEver.toList(),
          }));
    } catch (_) {}
  }

  /// Subtitle text for the offline sample (Arabic / English demo tracks).
  /// Kept as the fallback for episodes with no bundled per-episode track.

  /// Real per-episode subtitle text for a bundled trial episode, keyed
  /// `'<episodeId>:<lang>'` in [_epVtt]. Falls back to the generic offline
  /// demo track when the episode has no track of its own.
  /// The track for this episode and language, or null when none was
  /// uploaded. There is deliberately no app-wide fallback: a shared demo file
  /// used to stand in for every episode without its own, which put text like
  /// "Demo subtitles: this is where the series subtitles appear" on screen in
  /// a viewer's caption track. An episode either has captions or it does not.
  /// In production the missing ones arrive through the dashboard upload path,
  /// which already exists; an episode with no track is not a bug here.
  String? vttForEpisode(String episodeId, String lang) =>
      _epVtt['$episodeId:$lang'];

  /// The caption languages this episode can actually serve: the tracks bundled
  /// for the episode itself, plus the languages the generic fallback track
  /// exists in. A language with no file behind it is never offered, because a
  /// viewer who picks it gets nothing and the failure is silent.
  List<String> captionLangsFor(String episodeId) {
    final out = <String>{};
    final prefix = '$episodeId:';
    for (final k in _epVtt.keys) {
      if (k.startsWith(prefix)) out.add(k.substring(prefix.length));
    }
    final list = out.toList()..sort();
    return list;
  }
  Future<void>? _loading;

  /// Whether the bundled payload has finished loading. Read by the QA route
  /// test, which has to say whether a screen that never appeared was waiting on
  /// the catalogue or on something after it: "not mounted" on its own names no
  /// step.
  bool get loaded => _loaded;

  Future<void> ensureLoaded() => _loading ??= _load();

  /// Payload overrides by asset name ('notifications', 'series', 'home', ...).
  ///
  /// A caller that needs a payload of a known shape - a preview build, or a
  /// test that has to know how many rows are unread - sets one before
  /// [ensureLoaded]. The app sets none, so the bundled asset is what ships;
  /// this is an injection point, not a test branch: nothing here knows what a
  /// test is. The payload is deep-copied on read because the loader localizes
  /// it in place, and a caller's literal must not come back translated.
  static final Map<String, dynamic> _payloadOverrides = {};

  static void overridePayload(String name, dynamic payload) =>
      _payloadOverrides[name] = payload;

  static void clearPayloadOverrides() => _payloadOverrides.clear();

  Future<dynamic> _asset(String name) async {
    final override = _payloadOverrides[name];
    if (override != null) return jsonDecode(jsonEncode(override));
    return jsonDecode(await rootBundle.loadString('assets/mock/$name.json'));
  }

  Future<void> _load() async {
    try {
      await _loadInner();
      debugPrint('MOCK: loaded ${_series.length} series, ${_home.length} home sections');
    } catch (e, st) {
      // A single unreadable asset used to kill the whole offline library for
      // the session with nothing but empty screens. Log it and allow a retry.
      debugPrint('MOCK LOAD FAILED: $e');
      debugPrint('$st');
      _loading = null;
      rethrow;
    }
  }

  /// The interface language the loaded payload speaks. Set once per load, from
  /// the same resolver the payload overlay uses, so an episode title and the
  /// shelf above it can never disagree.
  String _lang = 'en';

  Future<void> _loadInner() async {
    // The language the payload should speak, resolved before the first asset
    // is read so nothing renders English for a frame and then swaps.
    final lang = await _interfaceLang();
    _lang = lang;
    _series = ((await _asset('series')) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    localizePayloadFor(_series, lang);
    _byId = {for (final s in _series) s['id'] as String: s};
    _home = ((await _asset('home')) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    localizePayloadFor(_home, lang);
    for (final n in [
      'config',
      'genres',
      'rewards',
      'notifications',
      'shorts',
      'me',
      'auth'
    ]) {
      _raw[n] = await _asset(n);
    }
    // The catalogue's copy is not the app's copy: genre names and the
    // notification list carry strings straight into the UI, so they take the
    // same Chinese overlay the catalogue does. Rewards is absent on purpose:
    // rewards.json ships English only, and the board's copy is mapped by slug
    // in widgets/reward_task_copy.dart, so there is nothing here to overlay.
    for (final n in const ['genres', 'notifications']) {
      localizePayloadFor(_raw[n], lang);
    }
    try {
      final raw = await rootBundle
          .loadString('assets/config/episode_durations.json');
      _durations = {
        for (final e in (jsonDecode(raw) as Map).entries)
          '${e.key}': (e.value as num).toDouble()
      };
    } catch (_) {
      // No durations file: _secondsFor falls back to the sample clip.
    }
    // Real subtitle tracks for the bundled trial episodes, one file per
    // episode and language under assets/mock/subs/. There is no app-wide
    // fallback track: an episode with no file here offers no caption
    // languages at all, and the player hides its CC control for it.
    for (final epId in kTrialEpisodeAssets.keys) {
      for (final l in const ['ar', 'en', 'zh']) {
        try {
          _epVtt['$epId:$l'] =
              await rootBundle.loadString('assets/mock/subs/${epId}_$l.vtt');
        } catch (_) {}
      }
    }
    try {
      _prefs = await SharedPreferences.getInstance();
      _restore();
      final saved = _prefs?.getString('mock_me_user_v1');
      if (saved != null) {
        ((_raw['me'] as Map)['user'] as Map)
            .addAll((jsonDecode(saved) as Map).cast<String, dynamic>());
      }
    } catch (_) {}
    _loaded = true;
  }

  /// The interface language the bundled payload should speak.
  ///
  /// Read from the same place `LocaleProvider` reads it at startup, through the
  /// same resolver, so the catalogue can never come up in a different language
  /// from the app's own copy: the saved pick wins, then the device's language,
  /// and anything the interface does not speak falls back to English.
  Future<String> _interfaceLang() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('app_locale');
      if (saved != null &&
          LanguageService.supportedLanguages.containsKey(saved)) {
        return LanguageService.interfaceLanguageFor(saved);
      }
    } catch (_) {
      // No preferences available (a test binding without a store): fall
      // through to the device language.
    }
    try {
      final device = ui.PlatformDispatcher.instance.locale.languageCode;
      if (LanguageService.supportedLanguages.containsKey(device)) {
        return LanguageService.interfaceLanguageFor(device);
      }
    } catch (_) {}
    return 'en';
  }

  /// Real lengths of the bundled files, keyed by file name without `.mp4`.
  /// Generated by scripts/gen_episode_durations.py; empty until it loads, and
  /// the sample clip stands in for anything missing.
  static Map<String, double> _durations = const {};

  /// The measured length of an episode's own file. Keyed by file rather than by
  /// episode id, so a new trial episode needs one line in
  /// [kTrialEpisodeAssets] and nothing else.
  static double _secondsFor(String episodeId) {
    final asset = localEpisodeAsset(episodeId);
    final key =
        asset == null ? 'sample' : asset.split('/').last.replaceAll('.mp4', '');
    return _durations[key] ?? _durations['sample'] ?? 50;
  }

  Map<String, dynamic> _episode(String seriesId, [int n = 1]) {
    final id = '$seriesId-ep$n';
    final free = n <= HeroConfig.freeEpisodes;
    final total = ((_byId[seriesId]?['totalEpisodes'] as num?)?.toInt() ?? 1).clamp(1, 1000);
    final price = HeroConfig.episodePrice(n, total);
    return {
      'id': id,
      'seriesId': seriesId,
      'seasonId': '$seriesId-s1',
      'seasonNumber': 1,
      'episodeNumber': n,
      'title': mockEpisodeTitle(n, localeName: _lang),
      'description': mockEpisodeDescription(id, localeName: _lang),
      'thumbnailUrl': null,
      // Measured, not invented: the bundled files are 75 s, one is 86 s, and
      // this used to say 50 for all of them.
      'durationSeconds': _secondsFor(id).round(),
      'isFree': free,
      'coinCost': free ? 0 : price,
      'isVipOnly': false,
      'isUnlocked': free || _unlocked.contains(id),
      'publishedAt': '2026-11-29T00:00:00.000Z',
      'viewCount': 0,
      'sortOrder': n,
    };
  }

  List<Map<String, dynamic>> _episodes(String seriesId) {
    final total = ((_byId[seriesId]?['totalEpisodes'] as num?)?.toInt() ?? 1)
        .clamp(1, 1000);
    return [for (var n = 1; n <= total; n++) _episode(seriesId, n)];
  }

  Map<String, dynamic> _rewardsNow() {
    _rollDay();
    final now = clock();
    final claimed = _ciLast == dayKey(now);
    final streak = liveStreak(_ciLast, _ciStreak, now);
    streakFeed.value = streak;
    final idx = claimed ? dayIndexFor(_ciStreak) : dayIndexFor(streak + 1);
    final r = Map<String, dynamic>.from(_rewardsRaw);
    r['coinBalance'] = _balance;
    r['claimedToday'] = claimed;
    r['currentDay'] = idx;
    r['currentStreak'] = streak;
    r['days'] = [
      for (var i = 1; i <= 7; i++)
        {
          'dayIndex': i,
          'coins': kCheckinCoins[i - 1],
          'claimed': claimed ? i <= idx : i < idx,
          'isToday': i == idx,
        }
    ];
    // Starter tasks: one-shot, each pays once and stays completed.
    //
    // Only what the bundle can prove is offered. A task whose condition
    // nothing here can check is coins for a tap - the owner's report - so it
    // is left out of the list rather than paid blind.
    r['tasks'] = [
      for (final Map t in (_rewardsRaw['tasks'] as List))
        if (_taskProgress(t) != null)
          () {
            final task = Map<String, dynamic>.from(t);
            final slug = '${task['slug']}';
            final target = (task['target'] as num?)?.toInt() ?? 1;
            final done = _tasksDone.contains(slug);
            final progress = _taskProgress(task) ?? 0;
            return {
              ...task,
              'completed': done || progress >= target,
              'progress': done ? target : progress,
            };
          }()
    ];
    // Daily missions: progress comes from real activity today.
    r['missions'] = [
      for (final m in (_rewardsRaw['missions'] as List))
        () {
          final slug = '${(m as Map)['slug']}';
          final prog = _missionProgress(slug, claimed);
          final target = (m['target'] as num?)?.toInt() ?? 1;
          return {
            ...Map<String, dynamic>.from(m),
            'progress': prog,
            'completed': prog >= target,
            'claimed': _missionClaims[slug] == dayKey(now),
          };
        }()
    ];
    final wheel = Map<String, dynamic>.from(_rewardsRaw['wheel'] as Map);
    final free = (wheel['freeSpinsPerDay'] as num?)?.toInt() ?? 3;
    wheel['spinsLeft'] = math.max(0, free - _wheelSpinsUsed);
    // D18: the same two fields the backend serves, so the mock cannot show a
    // paid spin the route would refuse.
    wheel['paidSpinsPerDay'] = (wheel['paidSpinsPerDay'] as num?)?.toInt() ?? 0;
    wheel['paidUsed'] = _wheelPaidUsed;
    wheel['extraSpinCost'] = (wheel['extraSpinCost'] as num?)?.toInt() ?? 0;
    r['wheel'] = wheel;
    // Chests unlock on the check-in streak and pay once.
    r['chests'] = [
      for (final c in (_rewardsRaw['chests'] as List))
        {
          ...Map<String, dynamic>.from(c as Map),
          'unlocked': streak >= ((c['threshold'] as num?)?.toInt() ?? 1),
          'claimed': _chestsClaimed.contains('${c['id']}'),
        }
    ];
    final wt = Map<String, dynamic>.from(_rewardsRaw['watchTime'] as Map);
    final block = (wt['blockMinutes'] as num?)?.toInt() ?? 10;
    final per = (wt['coinsPerBlock'] as num?)?.toInt() ?? 10;
    final cap = (wt['dailyCapCoins'] as num?)?.toInt() ?? 100;
    wt['minutesToday'] = _watchSecondsToday ~/ 60;
    wt['claimedCoinsToday'] = _watchClaimedToday;
    wt['claimableCoins'] = _watchClaimable(block, per, cap);
    r['watchTime'] = wt;
    r['hasReferred'] = _referred;
    return r;
  }

  /// Country / genre / year filters and a sort, applied to any series list.
  /// Every parameter is optional; an unknown or empty value means "no filter".
  /// Country reads the catalogue's `language`/`country` field, which is what
  /// the dashboard stores today.
  List<Map<String, dynamic>> _filtered(
      Iterable<Map<String, dynamic>> rows, Map<String, dynamic> query, int n) {
    var out = rows.toList();
    final q = '${query['q'] ?? ''}'.toLowerCase().trim();
    if (q.isNotEmpty) {
      // Same field list as the /search route above: a query that matched a
      // genre or a word from the synopsis must survive this pass, or the
      // offline build answers "no results" for a series it is holding.
      out = out
          .where((s) =>
              '${s['title']}'.toLowerCase().contains(q) ||
              '${s['titleAr'] ?? ''}'.toLowerCase().contains(q) ||
              '${s['titleEn'] ?? ''}'.toLowerCase().contains(q) ||
              '${s['titleZh'] ?? ''}'.toLowerCase().contains(q) ||
              '${s['genreName'] ?? ''}'.toLowerCase().contains(q) ||
              '${s['synopsis']}'.toLowerCase().contains(q))
          .toList();
    }
    final country = '${query['country'] ?? ''}'.toLowerCase().trim();
    if (country.isNotEmpty) {
      out = out
          .where((s) =>
              '${s['country'] ?? s['language'] ?? ''}'.toLowerCase() == country)
          .toList();
    }
    final genre = '${query['genre'] ?? ''}'.toLowerCase().trim();
    if (genre.isNotEmpty) {
      out = out
          .where((s) =>
              '${s['genreId'] ?? ''}'.toLowerCase() == genre ||
              '${s['genreName'] ?? ''}'.toLowerCase() == genre)
          .toList();
    }
    final year = '${query['year'] ?? ''}'.trim();
    if (year.isNotEmpty) {
      out = out.where((s) => '${s['releaseYear'] ?? ''}' == year).toList();
    }
    final sort = '${query['sort'] ?? ''}'.toLowerCase().trim();
    int views(Map<String, dynamic> s) => (s['viewCount'] as num?)?.toInt() ?? 0;
    switch (sort) {
      case 'views':
      case 'most_watched':
        out.sort((a, b) => views(b).compareTo(views(a)));
        break;
      case 'newest':
        out.sort((a, b) {
          final c = ((b['releaseYear'] as num?)?.toInt() ?? 0)
              .compareTo((a['releaseYear'] as num?)?.toInt() ?? 0);
          return c != 0 ? c : views(b).compareTo(views(a));
        });
        break;
      case 'completed':
        out.sort((a, b) {
          final c = (b['isCompleted'] == true ? 1 : 0)
              .compareTo(a['isCompleted'] == true ? 1 : 0);
          return c != 0 ? c : views(b).compareTo(views(a));
        });
        break;
      case 'episodes':
        out.sort((a, b) => ((a['totalEpisodes'] as num?)?.toInt() ?? 0)
            .compareTo((b['totalEpisodes'] as num?)?.toInt() ?? 0));
        break;
    }
    return _take(out, n);
  }

  /// Live day-streak for the header chip, so a check-in updates it at once.
  static final ValueNotifier<int?> streakFeed = ValueNotifier<int?>(null);

  List<Map<String, dynamic>> _take(Iterable<Map<String, dynamic>> it, int n) =>
      it.take(n).toList();

  /// Returns the JSON body for [method] [path], or null when unknown.
  Map<String, dynamic>? respond(
      String method, String path, Map<String, dynamic> query,
      [Map<String, dynamic> data = const {}]) {
    if (!_loaded) return null;
    final p = path.startsWith('/') ? path : '/$path';
    Map<String, dynamic> ok(Object data) => {'data': data};
    if (method != 'GET') {
      if (p == '/auth/firebase' ||
          p == '/auth/refresh' ||
          p == '/auth/relink' ||
          p == '/auth/login' ||
          p == '/auth/register') {
        // Offline library: there is no server to check credentials against,
        // so any email/password opens the bundled catalogue. Without this the
        // login screen was a dead end in mock mode.
        return ok(_raw['auth']);
      }
      if (p == '/auth/logout') return ok({'ok': true});
      if (method == 'DELETE' && p == '/me/library/history') {
        // Clear-all history: shelf rows + per-episode progress, mirroring
        // the server route.
        _hist.clear();
        _prog.clear();
        _save();
        return ok({'success': true});
      }
      if (method == 'DELETE' && p.startsWith('/me/library/history/')) {
        final sid = p.substring('/me/library/history/'.length);
        if (!sid.startsWith('series/')) {
          _hist.remove(sid);
          _prog.remove(sid);
          _save();
          return ok({'success': true});
        }
      }
      if (p == '/auth/me' && method == 'PATCH') {
        // Offline mode: keep the profile edit locally so Edit profile works.
        final me = (_raw['me'] as Map)['user'] as Map;
        for (final e in data.entries) {
          me[e.key] = e.value;
        }
        if (data.containsKey('notificationsEnabled')) {
          // The app writes this only from its own toggle and permission flow,
          // so the write is the evidence the notifications task can check.
          _notifWritten = data['notificationsEnabled'] == true;
        }
        if (data['name'] != null) me['displayName'] = data['name'];
        if (data['image'] != null) me['photoUrl'] = data['image'];
        me['updatedAt'] = DateTime.now().toUtc().toIso8601String();
        try {
          _prefs?.setString('mock_me_user_v1', jsonEncode(me));
        } catch (_) {}
        return ok({'user': me});
      }
      if (p == '/accessories/purchase') {
        // Companion accessory: a sink on the one real balance.
        final cost = int.tryParse('${data['cost'] ?? query['cost'] ?? ''}') ?? 0;
        if (cost <= 0) return ok({'success': false, 'code': 'BAD_REQUEST'});
        if (_balance < cost) {
          return ok({
            'success': false,
            'code': 'INSUFFICIENT_COINS',
            'message': 'Need $cost coins, balance is $_balance',
            'balance': _balance,
            'cost': cost
          });
        }
        _debit(cost, 'accessory');
        _save();
        return ok({'success': true, 'coins': cost, 'balance': _balance});
      }
      if (p == '/rewards/lantern') {
        final today = dayKey(clock());
        if (_lanternDay != today) {
          _lanternDay = today;
          _lanternN = 0;
        }
        if (_lanternN >= kLanternCoinsPerDay) {
          return ok({'success': false, 'coins': 0, 'balance': _balance, 'capped': true});
        }
        final paid = _credit(1, 'lantern_coin');
        if (paid > 0) _lanternN += 1;
        _save();
        return ok({'success': true, 'coins': paid, 'balance': _balance});
      }
      if (p == '/rewards/bubble') {
        // Coin bubble: one payout per bubble id, through the one coin door
        // (caps, daily ceiling, dedupe). _bubbleDone stays as a second lock.
        final sid = '${data['sourceId']}';
        final pts = (data['points'] as num?)?.toInt() ?? 0;
        if (sid.isEmpty || sid == 'null' || pts <= 0 || _bubbleDone.contains(sid)) {
          return ok({'success': true, 'coins': 0, 'balance': _balance, 'duplicate': true});
        }
        final grant = creditCoins(
          source: 'bubble',
          sourceId: sid,
          points: pts,
          type: 'coin_bubble',
          daily: false,
        );
        if (grant.granted > 0) {
          _bubbleDone.add(sid);
          _save();
        }
        return ok({
          'success': grant.granted > 0,
          'coins': grant.granted,
          'balance': grant.balance,
          'reason': grant.reason,
        });
      }
      if (p == '/rewards/checkin') {
        final now = clock();
        if (_ciLast == dayKey(now)) {
          return ok({
            'coins': 0,
            'balance': _balance,
            'alreadyClaimed': true,
            'streak': _ciStreak
          });
        }
        _ciStreak = nextStreak(_ciLast, _ciStreak, now);
        _ciLast = dayKey(now);
        final c = kCheckinCoins[dayIndexFor(_ciStreak) - 1];
        final paid = _credit(c, 'daily_checkin');
        _save();
        streakFeed.value = _ciStreak;
        // The other claim routes answer with "success": true; this one used to
        // omit it, so DramaService.claimDailyCheckin read a paid check-in as
        // "nothing paid". The refused branch below stays without the key on
        // purpose: a second tap must not look like a payment.
        return ok({
          'success': true,
          'coins': paid,
          'balance': _balance,
          'streak': _ciStreak
        });
      }
      final sm =
          RegExp(r'^/series/([^/]+)/(favorite|like|follow|rate|comments)$')
              .firstMatch(p);
      if (sm != null) {
        final id = sm.group(1)!;
        switch (sm.group(2)) {
          case 'favorite':
            data['add'] == false ? _fav.remove(id) : _fav.add(id);
            _save();
            return ok({'success': true});
          case 'like':
            data['like'] == false ? _liked.remove(id) : _liked.add(id);
            if (data['like'] != false) {
              _rollDay();
              _likedToday.add(id);
            }
            _save();
            return ok(
                {'success': true, 'likeCount': _liked.contains(id) ? 1 : 0});
          case 'follow':
            data['follow'] == false ? _follow.remove(id) : _follow.add(id);
            _save();
            return ok({'success': true});
          case 'rate':
            final st = ((data['stars'] as num?)?.toInt() ?? 0).clamp(0, 5);
            _ratings[id] = st;
            _save();
            return ok(
                {'myRating': st, 'ratingAvg': st.toDouble(), 'ratingCount': 1});
          case 'comments':
            final body = '${data['body'] ?? ''}'.trim();
            if (body.isNotEmpty) {
              (_comments[id] ??= []).insert(0, {
                'id': 'c${DateTime.now().microsecondsSinceEpoch}',
                'body': body,
                'userName': 'You',
                'mine': true,
                'createdAt': DateTime.now().toUtc().toIso8601String(),
              });
              _save();
            }
            return ok({'comment': null});
        }
      }
      if (p.startsWith('/comments/') && method == 'DELETE') {
        final cid = p.substring('/comments/'.length);
        for (final l in _comments.values) {
          l.removeWhere((c) => c['id'] == cid);
        }
        _save();
        return ok({'ok': true});
      }
      if (p == '/me/watch-history') {
        final sid = '${data['seriesId'] ?? ''}';
        if (sid.isNotEmpty) {
          final epId =
              '${data['episodeId'] ?? '$sid-ep${data['episodeNumber'] ?? 1}'}';
          final row = {
            'episodeId': epId,
            'episodeNumber': data['episodeNumber'] ?? 1,
            'positionSeconds': data['positionSeconds'] ?? 0,
            'durationSeconds': data['durationSeconds'] ?? 0,
            'completed': data['completed'] == true,
            'watchedAt': DateTime.now().toUtc().toIso8601String(),
          };
          _hist[sid] = row;
          final old = _prog[sid]?[epId];
          // Watch-time and mission progress come from real playback.
          _rollDay();
          _watchedToday.add(epId);
          final prev = (old?['positionSeconds'] as num?)?.toInt() ?? 0;
          final nowPos = (row['positionSeconds'] as num?)?.toInt() ?? 0;
          final delta = nowPos - prev;
          _watchSecondsToday +=
              delta > 0 && delta < 3600 ? delta : (delta >= 3600 ? 0 : 0);
          (_prog[sid] ??= {})[epId] = {
            ...row,
            'completed': row['completed'] == true || old?['completed'] == true,
          };
          _save();
        }
        return ok({'ok': true});
      }
      // --- coin economy: earn -------------------------------------------
      if (p == '/rewards/ad/session') {
        // F6 client follow-up (C2 (f)): the real server mints a single-use
        // HMAC token here, and the claim must present it after the minimum
        // dwell. The mock mirrors the response shape so the client flow
        // runs end-to-end offline; the mock claim below stays amount-based
        // and ignores the token (the local economy is non-authoritative).
        return ok({
          'success': true,
          'adToken': 'mock-ad-token',
          'expiresAt': DateTime.now()
                  .add(const Duration(minutes: 10))
                  .millisecondsSinceEpoch ~/
              1000,
        });
      }
      if (p == '/rewards/ad') {
        _rollDay();
        final amount = (data['amount'] as num?)?.toInt() ?? 5;
        if (_adCoinsToday >= kAdCoinsPerDay) {
          return ok({
            'success': false,
            'coins': 0,
            'balance': _balance,
            'capped': true
          });
        }
        final asked = math.min(amount, kAdCoinsPerDay - _adCoinsToday);
        final paid = _credit(asked, 'rewarded_ad');
        _adCoinsToday += paid;
        _save();
        if (paid <= 0) {
          return ok({
            'success': false,
            'coins': 0,
            'balance': _balance,
            'capped': true
          });
        }
        return ok({'success': true, 'coins': paid, 'balance': _balance});
      }
      final taskM =
          RegExp(r'^/rewards/tasks/([^/]+)/complete$').firstMatch(p);
      if (taskM != null) {
        final slug = taskM.group(1)!;
        if (_tasksDone.contains(slug)) {
          return ok({'success': false, 'coins': 0, 'balance': _balance});
        }
        Map? task;
        for (final t in (_rewardsRaw['tasks'] as List)) {
          if ('${(t as Map)['slug']}' == slug) task = t;
        }
        final progress = task == null ? null : _taskProgress(task);
        final target = (task?['target'] as num?)?.toInt() ?? 1;
        if (task == null || progress == null) {
          // Nothing here can prove this task's condition, so the claim pays
          // nothing even if a screen somewhere still offers it.
          return ok({
            'success': false,
            'coins': 0,
            'balance': _balance,
            'reason': 'unverifiable'
          });
        }
        if (progress < target) {
          return ok({
            'success': false,
            'coins': 0,
            'balance': _balance,
            'reason': 'TASK_NOT_DONE'
          });
        }
        final coins = (task['coins'] as num?)?.toInt() ?? 5;
        final paid = _credit(coins, 'task_$slug');
        if (paid > 0) _tasksDone.add(slug);
        _save();
        return ok({'success': true, 'coins': paid, 'balance': _balance});
      }
      if (p == '/rewards/wheel/spin') {
        _rollDay();
        // A spin that resolved but was never settled (the app closed mid-spin)
        // still pays, and it pays before the next spin is judged.
        _payPendingWheel();
        final wheel = _rewardsRaw['wheel'] as Map;
        final free = (wheel['freeSpinsPerDay'] as num?)?.toInt() ?? 3;
        // The day's limit is the whole allowance: three spins, free. There is
        // no paid extra spin behind it (owner rule, confirmed). Before this,
        // the fourth spin bought another one for coins, so the "daily limit"
        // was not a limit at all (owner report 4).
        final cost = (wheel['extraSpinCost'] as num?)?.toInt() ?? 0;
        final paidPerDay = (wheel['paidSpinsPerDay'] as num?)?.toInt() ?? 0;
        // D18: past the free allowance the paid door decides, in coins only.
        // Shut by default (paidPerDay 0) so the mock refuses as it always did.
        var paid = false;
        if (_wheelSpinsUsed >= free) {
          if (paidPerDay <= 0 || _wheelPaidUsed >= paidPerDay || cost <= 0) {
            _save();
            return ok({
              'success': false,
              'code': 'DAILY_LIMIT_REACHED',
              'message': 'No spins left today',
              'coins': 0,
              'balance': _balance,
              'spinsLeft': 0,
              'paidSpinsLeft': 0,
            });
          }
          if (_balance < cost) {
            _save();
            return ok({
              'success': false,
              'code': 'INSUFFICIENT_COINS',
              'message': 'You need ${cost - _balance} more coins for an extra spin',
              'coins': 0,
              'balance': _balance,
              'spinsLeft': 0,
              'paidSpinsLeft': paidPerDay - _wheelPaidUsed,
              'extraSpinCost': cost,
            });
          }
          paid = true;
        }
        if (paid) {
          // The debit and the held prize are one step: nothing is charged
          // unless the prize is held, and the prize is held only when charged.
          // The balance is derived (starting + credited - spent), so the debit
          // is the spend and its ledger row, in that order, one step.
          _debit(cost, 'wheel_extra_spin');
          _wheelPaidUsed += 1;
        } else {
          _wheelSpinsUsed += 1;
        }
        final segments =
            ((wheel['segments'] as List?) ?? const [2, 5, 10]).cast<num>();
        final idx = _rnd.nextInt(segments.length);
        final coins = segments[idx].toInt();
        // Held, not paid: the prize lands on /rewards/wheel/settle, which the
        // wheel calls when it stops on the segment.
        _wheelPending = coins > 0 ? coins : 0;
        _save();
        return ok({
          'success': true,
          'segmentIndex': idx,
          'coins': coins,
          'balance': _balance,
          'spinsLeft': math.max(0, free - _wheelSpinsUsed),
          'paid': paid,
          'extraSpinCost': cost,
          'paidSpinsLeft': paidPerDay > 0
              ? math.max(0, paidPerDay - _wheelPaidUsed)
              : 0,
        });
      }
      if (p == '/rewards/wheel/settle') {
        final coins = _payPendingWheel();
        _save();
        return ok({'success': true, 'coins': coins, 'balance': _balance});
      }
      final chestM = RegExp(r'^/rewards/chests/([^/]+)/claim$').firstMatch(p);
      if (chestM != null) {
        final id = chestM.group(1)!;
        Map? def;
        for (final c in (_rewardsRaw['chests'] as List)) {
          if ((c as Map)['id'] == id) def = c;
        }
        if (def == null) return ok({'success': false, 'coins': 0});
        final streak = _streakNow;
        if (streak < ((def['threshold'] as num?)?.toInt() ?? 1) ||
            _chestsClaimed.contains(id)) {
          return ok({'success': false, 'coins': 0, 'balance': _balance});
        }
        final coins = (def['coins'] as num?)?.toInt() ?? 0;
        final paid = _credit(coins, 'chest_$id');
        if (paid > 0) _chestsClaimed.add(id);
        _save();
        return ok({'success': true, 'coins': paid, 'balance': _balance});
      }
      if (p == '/rewards/watch-time/claim') {
        _rollDay();
        final wt = _rewardsRaw['watchTime'] as Map;
        final block = (wt['blockMinutes'] as num?)?.toInt() ?? 10;
        final per = (wt['coinsPerBlock'] as num?)?.toInt() ?? 10;
        final cap = (wt['dailyCapCoins'] as num?)?.toInt() ?? 100;
        final coins = _watchClaimable(block, per, cap);
        if (coins <= 0) {
          return ok({'success': false, 'coins': 0, 'balance': _balance});
        }
        final paid = _credit(coins, 'watch_time');
        _watchClaimedToday += paid;
        _save();
        return ok({'success': true, 'coins': paid, 'balance': _balance});
      }
      final missM =
          RegExp(r'^/rewards/missions/([^/]+)/claim$').firstMatch(p);
      if (missM != null) {
        _rollDay();
        final slug = missM.group(1)!;
        final today = dayKey(clock());
        // The missions board claims with its own claim key and payout, the way
        // it did when this route was /missions/claim; the catalogue path below
        // serves callers that only name the slug. Same guards either way, so a
        // board claim and a slug claim can never pay one mission twice.
        final key = '${data['key'] ?? ''}';
        if (key.isNotEmpty) {
          // The board's missions come from the client catalogue, not from the
          // bundle. The payout is read from that catalogue, never from the
          // request, so a claim can only pay what the mission is worth. The
          // old path paid the amount the caller named, up to 60, against any
          // key it invented. The period is the client's, because the board
          // builds its dates from its own clock; the daily ceiling in
          // creditCoins is the backstop on how much can be paid in a day.
          MissionDef? mission;
          for (final d in kMissions) {
            if (d.id == slug) mission = d;
          }
          if (mission == null) {
            return ok({
              'success': false,
              'coins': 0,
              'balance': _balance,
              'reason': 'unverifiable'
            });
          }
          final claimKey = '$slug|${data['period'] ?? ''}';
          if (_missionClaims.containsKey(claimKey)) {
            return ok({
              'success': false,
              'coins': 0,
              'balance': _balance,
              'reason': 'duplicate'
            });
          }
          final grant = creditCoins(
            source: 'mission',
            sourceId: claimKey,
            points: mission.coins,
            daily: mission.scope == MissionScope.daily,
            type: 'mission_$slug',
          );
          if (grant.granted > 0) {
            _missionClaims[claimKey] = today;
            // The rewards payload reports a mission as claimed by slug, so a
            // paid board mission has to be visible there too.
            _missionClaims[slug] = today;
            _save();
          }
          return ok({
            'success': grant.granted > 0,
            'coins': grant.granted,
            'balance': grant.balance,
            'reason': grant.reason
          });
        }
        final prog = _missionProgress(slug, _ciLast == today);
        if (prog < _missionTarget(slug) || _missionClaims[slug] == today) {
          return ok({'success': false, 'coins': 0, 'balance': _balance});
        }
        final coins = _missionCoins(slug);
        // The same source key the new missions board uses, so the two boards
        // can never pay one mission twice: whichever claims second is a
        // duplicate here, whichever the order.
        final grant = creditCoins(
          source: 'mission',
          sourceId: '$slug|$coinDayKey',
          points: coins,
          type: 'mission_$slug',
        );
        if (grant.granted > 0) {
          _missionClaims[slug] = today;
          _save();
        }
        return ok({
          'success': grant.granted > 0,
          'coins': grant.granted,
          'balance': _balance
        });
      }
      if (p == '/notifications/read') {
        // The client sends {'ids': [...]}; a bare {'id': ...} is accepted too,
        // and an empty body means the whole list was read.
        final ids = <String>[];
        final rawIds = data['ids'];
        if (rawIds is List) {
          for (final e in rawIds) {
            final v = '$e'.trim();
            if (v.isNotEmpty) ids.add(v);
          }
        }
        final one = '${data['id'] ?? ''}'.trim();
        if (one.isNotEmpty) ids.add(one);
        if (ids.isNotEmpty) {
          _readNotifs.addAll(ids);
        } else {
          final raw = _raw['notifications'];
          if (raw is Map && raw['items'] is List) {
            for (final e in raw['items'] as List) {
              final n = Map<String, dynamic>.from(e as Map);
              final nid = '${n['id'] ?? ''}'.trim();
              if (nid.isNotEmpty) _readNotifs.add(nid);
            }
          }
        }
        _save();
        unreadFeed.value = _unreadNow();
        return ok({'ok': true, 'unread': unreadFeed.value});
      }
      // Watch missions (lib/services/missions). The client decides a mission is
      // finished from verified playback; this route owns the once-per-period
      // guard and the payment. The payment is creditCoins, the one door, so
      // the caps, the daily ceiling, the wallet history and the header balance
      // all see it. sourceId is `slug|period`: the day for dailies (cleared
      // with the coin day), the week for weeklies and `all` for lifetime
      // (kept in _paidEver). _missionClaims is a second lock for the case where
      // _paidEver evicts an old id.
      if (p == '/auth/referral') {
        final code = '${data['code'] ?? ''}'.trim().toUpperCase();
        final mine = '${_rewardsRaw['referralCode'] ?? ''}'.toUpperCase();
        // Each refusal carries its own cause; the card used to show "Invalid
        // referral code" for all of them (defect 163).
        if (_referred) {
          return ok({
            'success': false,
            'code': 'ALREADY_REFERRED',
            'coins': 0,
            'balance': _balance
          });
        }
        // A code that is not a code reads as invalid whatever the window says.
        if (code.isEmpty || code == mine) {
          return ok({
            'success': false,
            'code': 'INVALID_CODE',
            'coins': 0,
            'balance': _balance
          });
        }
        final applyByRaw = _rewardsRaw['referralApplyBy'];
        final applyBy =
            applyByRaw == null ? null : DateTime.tryParse('$applyByRaw');
        if (applyBy != null && clock().isAfter(applyBy)) {
          return ok({
            'success': false,
            'code': 'REFERRAL_WINDOW_CLOSED',
            'coins': 0,
            'balance': _balance
          });
        }
        final paid = _credit(kReferralCoins, 'referral');
        // The account has referred even when a cap paid nothing: leaving the
        // flag down kept the card in its "enter a code" state and invited the
        // tap that produced the wrong message.
        _referred = true;
        _save();
        return ok({'success': true, 'coins': paid, 'balance': _balance});
      }
      if (p == '/content/share') {
        _rollDay();
        final sid = '${data['seriesId'] ?? ''}';
        // Only a series the bundle holds counts as a share: an invented id
        // would otherwise stand in for the invite task's condition.
        if (sid.isNotEmpty && _byId.containsKey(sid)) _sharedToday.add(sid);
        _save();
        return ok({'success': true});
      }
      // --- Snake: score -> coins through the real balance + ledger -------
      if (p == '/games/snake/score' || p == '/games/match3/score') {
        final game = p == '/games/match3/score' ? 'match3' : 'snake';
        _rollSnakeDay();
        final score = ((data['score'] as num?)?.toInt() ?? 0).clamp(0, 1000000);
        final ms = ((data['durationMs'] as num?)?.toInt() ?? 0).clamp(0, 86400000);
        final ppc = HeroConfig.gamePointsPerCoin;
        final cap = HeroConfig.gameDailyCapCoins;
        // Plausibility: a lantern is 5 points and takes time to reach.
        final maxScore = game == 'match3' ? (ms / 1000 * 40).floor() + 200 : (ms / 1000 * 10).floor() + 10;
        final valid = score <= maxScore;
        final raw = valid ? score ~/ ppc : 0;
        final grant = valid ? math.min(raw, math.max(0, cap - _snakeToday)) : 0;
        var paid = 0;
        if (grant > 0) {
          paid = _credit(grant, game);
          _snakeToday += paid;
          _save();
        }
        return ok({
          'success': valid,
          'coins': paid,
          'balance': _balance,
          'pointsPerCoin': ppc,
          'dailyCap': cap,
          'earnedToday': _snakeToday,
          'capped': _snakeToday >= cap,
          if (!valid) 'message': 'Score rejected as implausible.',
        });
      }
      // --- coin economy: spend ------------------------------------------
      final unlockM = RegExp(r'^/episodes/([^/]+)/unlock$').firstMatch(p);
      if (unlockM != null) {
        final epId = unlockM.group(1)!;
        final m = RegExp(r'^(.*)-ep(\d+)$').firstMatch(epId);
        if (m == null) return ok({'success': false, 'code': 'NOT_FOUND'});
        final n = int.tryParse(m.group(2)!) ?? 1;
        final sid = m.group(1)!;
        final total = ((_byId[sid]?['totalEpisodes'] as num?)?.toInt() ?? 1).clamp(1, 1000);
        final cost = HeroConfig.episodePrice(n, total);
        if (n <= HeroConfig.freeEpisodes || _unlocked.contains(epId)) {
          return ok({'success': true, 'alreadyUnlocked': true, 'balance': _balance});
        }
        // Strict sequential unlocking: episode n needs episode n-1 first,
        // even with enough coins (setting unlock.sequential).
        if (HeroConfig.sequentialUnlock && n - 1 > HeroConfig.freeEpisodes && !_unlocked.contains('$sid-ep${n - 1}')) {
          return ok({
            'success': false,
            'code': 'PREVIOUS_LOCKED',
            'message': 'Unlock episode ${n - 1} first.',
            'needEpisode': n - 1,
            'balance': _balance,
            'cost': cost
          });
        }
        if (_balance < cost) {
          return ok({
            'success': false,
            'code': 'INSUFFICIENT_COINS',
            'message': 'Need $cost coins, balance is $_balance',
            'balance': _balance,
            'cost': cost
          });
        }
        _debit(cost, 'episode_unlock');
        _unlocked.add(epId);
        _save();
        return ok({
          'success': true,
          'coins': cost,
          'balance': _balance,
          'isUnlocked': true
        });
      }
      return ok({'ok': true});
    }
    final limit = int.tryParse('${query['limit'] ?? ''}') ?? 40;
    switch (p) {
      case '/arena/standing':
        {
          // Isolated local data layer, server response shape.
          final tab = ArenaTab.values.firstWhere((t) => t.name == '${query['tab']}', orElse: () => ArenaTab.weekly);
          final lvl = int.tryParse('${query['meLevel'] ?? 1}') ?? 1;
          final w = int.tryParse('${query['meWatching'] ?? 0}') ?? 0;
          final me = ArenaPlayer(
            // No English word in the payload: the row prints the interface's
            // own word for "you" when isMe is set.
            id: 'me', name: '', charId: ('${query['meChar'] ?? ''}').isEmpty ? null : '${query['meChar']}',
            level: lvl, bond: w % 101, country: '${query['meCountry'] ?? 'EG'}', weeklyPoints: w, isMe: true);
          final st = LocalArenaRepository.rank(tab, '${query['charId'] ?? ''}'.isEmpty ? null : '${query['charId']}', me);
          return ok({
            'top': [for (final p in st.top) p.toJson()],
            'me': st.me.toJson(),
            'myRank': st.myRank,
            'total': st.total,
          });
        }
      case '/games/snake/status':
      case '/games/match3/status':
        _rollSnakeDay();
        return ok({
          'earnedToday': _snakeToday,
          'dailyCap': HeroConfig.gameDailyCapCoins,
          'pointsPerCoin': HeroConfig.gamePointsPerCoin,
        });
      case '/config':
        return ok(_raw['config']);
      case '/image-ads':
        {
          // Offline demo ad: one of the user's own posters, closable after 15 s.
          final pl = '${query['placement'] ?? ''}';
          if (pl == 'home') {
            // Demo repeating card: 15 s after it is closed it can come back
            // while the user browses Home (dashboard: "Repeat every N seconds").
            return ok({
              'ads': [
                {
                  'id': 'demo-ad-2',
                  'title': 'Demo repeating image ad',
                  'imageUrl': 'asset:assets/posters/p0002.jpg',
                  'linkUrl': '',
                  'skipSeconds': AppKnobs.imageAdSkipSeconds,
                  'placement': 'home',
                  'everyN': 1,
                  // QA walkthrough builds show no browsing ad at all: a
                  // clickable overlay fights the automation, and a mis-aimed
                  // tap leaves the app through the ad's link. The ad gets its
                  // own dedicated QA run. Shipping keeps the dashboard cap.
                  'maxPerDay': const bool.fromEnvironment('QA_CAPTURE') ? 0 : AppKnobs.imageAdHomeMaxPerDay,
                  // QA walkthrough builds only (--dart-define=QA_CAPTURE=true)
                  // park the repeat so every tab can be toured.
                  'repeatSeconds': const bool.fromEnvironment('QA_CAPTURE') ? 3600 : AppKnobs.imageAdRepeatSeconds,
                }
              ]
            });
          }
          if (pl != 'app_open') return ok({'ads': []});
          return ok({
            'ads': [
              {
                'id': 'demo-ad-1',
                'title': 'Demo image ad',
                'imageUrl': 'asset:assets/posters/p0001.jpg',
                'linkUrl': '',
                'skipSeconds': AppKnobs.imageAdSkipSeconds,
                'placement': 'app_open',
                'everyN': 1,
                // Demo build: the cap used to be 1/day and survived APK updates
                // (SharedPreferences), so a re-install over an older build never
                // showed the ad again. A real server sets this from the dashboard.
                'maxPerDay': const bool.fromEnvironment('QA_CAPTURE') ? 1 : AppKnobs.imageAdAppOpenMaxPerDay,
              }
            ]
          });
        }
      case '/legal':
        return ok({'values': {}, 'pages': {}});
      case '/sponsors':
        // The offline demo ships no sponsors, on purpose. A sponsor strip is a
        // paid, dashboard-managed placement, and the five brands that used to
        // live here (ZEST, NIMBUS, LOTUS, VOLT, PEARL, each with a bundled logo
        // asset) were invented: a paying user was being shown sponsors the app
        // does not have. With no data the strip renders nothing at all, and a
        // real server fills it.
        return ok({'sponsors': <Map<String, dynamic>>[]});
      case '/categories':
        return ok(_raw['genres']);
      case '/auth/me':
        final meMap = Map<String, dynamic>.from(_raw['me'] as Map);
        final u = Map<String, dynamic>.from(meMap['user'] as Map);
        u['coinBalance'] = _balance;
        meMap['user'] = u;
        return ok(meMap);
      case '/me/transactions':
        {
          final all = [
            for (final e in _ledger.reversed) e,
            {
              // The opening balance, whatever the knob says: a hardcoded 30
              // here made the wallet history disagree with the real balance.
              'id': 'tx-welcome',
              'amount': AppKnobs.startingCoins,
              'type': 'welcome_bonus',
              'balanceAfter': AppKnobs.startingCoins,
              'createdAt': '2026-01-01T00:00:00Z',
            }
          ];
          final off = int.tryParse('${query['offset'] ?? 0}') ?? 0;
          final lim = int.tryParse('${query['limit'] ?? 50}') ?? 50;
          return ok({
            'items': all.skip(off).take(lim).toList(),
            'total': all.length,
          });
        }
      case '/me/coins':
        return ok({'balance': _balance});
      case '/rewards':
        return ok(_rewardsNow());
      case '/catalogue/facets':
        // What the catalogue can actually answer for filters and the
        // first-run interest picker. Computed, never invented.
        final countries = <String>{};
        final years = <String>{};
        final genres = <String, String>{};
        for (final s in _series) {
          final c = '${s['country'] ?? s['language'] ?? ''}'.trim();
          if (c.isNotEmpty) countries.add(c);
          final y = '${s['releaseYear'] ?? ''}'.trim();
          if (y.isNotEmpty) years.add(y);
          final gid = '${s['genreId'] ?? ''}'.trim();
          final gname = '${s['genreName'] ?? ''}'.trim();
          if (gid.isNotEmpty && gname.isNotEmpty) genres[gid] = gname;
        }
        // The genre table carries the Chinese name for each genre; the facets
        // are rebuilt from each series' English genreName, so without this the
        // Chinese picker and the Discover filters printed "Werewolf, Revenge,
        // Kids / Family, Suspense" on a Chinese screen while the home chips
        // said 狼人, 复仇, 亲子, 悬疑.
        final zhById = <String, String>{};
        final genreRows = _raw['genres'];
        if (genreRows is List) {
          for (final g in genreRows.whereType<Map>()) {
            final id = '${g['id'] ?? ''}'.trim();
            final cn = '${g['nameZh'] ?? ''}'.trim();
            if (id.isNotEmpty && cn.isNotEmpty) zhById[id] = cn;
          }
        }
        return ok({
          'countries': countries.toList()..sort(),
          'years': years.toList()..sort((a, b) => b.compareTo(a)),
          'genres': [
            for (final e in genres.entries)
              {
                'id': e.key,
                'name': e.value,
                if (zhById.containsKey(e.key)) 'nameZh': zhById[e.key],
              }
          ],
        });
      case '/notifications':
        {
          final raw = _raw['notifications'];
          final items = raw is Map && raw['items'] is List
              ? [for (final e in raw['items'] as List) Map<String, dynamic>.from(e as Map)]
              : <Map<String, dynamic>>[];
          var unread = 0;
          for (final n in items) {
            if (_readNotifs.contains('${n['id']}')) {
              n['readAt'] = n['readAt'] ?? '2026-01-01T00:00:00.000Z';
            }
            if (n['readAt'] == null) unread++;
          }
          return ok({'items': items, 'unread': unread});
        }
      case '/shorts':
        {
          final raw = _raw['shorts'];
          final has = raw is Map && raw['items'] is List && (raw['items'] as List).isNotEmpty;
          if (has) return ok(raw);
          // Trial build: shorts.json ships empty, so Retry reloaded the same
          // empty page forever. Serve the ten bundled trial episodes as the
          // feed instead; playback still resolves through /playback.
          final items = <Map<String, dynamic>>[];
          for (final id in kTrialEpisodeAssets.keys) {
            final m = RegExp(r'^(.*)-ep(\d+)$').firstMatch(id);
            if (m == null) continue;
            final sid = m.group(1)!;
            final s = _byId[sid];
            if (s == null) continue;
            final ep = _episode(sid, int.parse(m.group(2)!));
            items.add({
              ...ep,
              'seriesTitle': s['titleEn'] ?? s['title'],
              'posterUrl': s['coverImageUrl'],
              'videoUrl': kTrialEpisodeAssets[id],
            });
          }
          return ok({'items': items, 'nextCursor': null});
        }
      case '/home':
        return ok({
          'sections': [
            for (final s in _home)
              {
                for (final e in s.entries)
                  if (e.key != 'ids') e.key: e.value,
                'series': [
                  for (final id in (s['ids'] as List)) _byId[id as String]
                ]
              },
          ]
        });
      case '/for-you':
      case '/discover':
        return ok({'series': _take(_series, limit)});
      case '/search':
        // Offline mirror of the server's /search: same matching (including
        // Chinese titles), same sort keys, same suggestion list, so the app
        // behaves identically with and without a connection.
        final q = '${query['q'] ?? ''}'.toLowerCase().trim();
        final matched = _series
            .where((s) =>
                '${s['title']}'.toLowerCase().contains(q) ||
                '${s['titleAr'] ?? ''}'.toLowerCase().contains(q) ||
                '${s['titleEn'] ?? ''}'.toLowerCase().contains(q) ||
                '${s['titleZh'] ?? ''}'.toLowerCase().contains(q) ||
                '${s['genreName'] ?? ''}'.toLowerCase().contains(q) ||
                '${s['synopsis']}'.toLowerCase().contains(q))
            .toList();
        final sorts = HeroConfig.searchSorts;
        var sort = '${query['sort'] ?? HeroConfig.searchDefaultSort}';
        if (!sorts.contains(sort)) sort = 'relevance';
        num n(dynamic v) => v is num ? v : 0;
        if (sort == 'newest') {
          matched.sort((a, b) => '${b['createdAt'] ?? ''}'
              .compareTo('${a['createdAt'] ?? ''}'));
        } else if (sort == 'rating') {
          matched.sort((a, b) => n(b['ratingAvg']).compareTo(n(a['ratingAvg'])));
        } else if (sort == 'views') {
          matched.sort((a, b) => n(b['viewCount']).compareTo(n(a['viewCount'])));
        }
        final suggestions = <String>[];
        if (HeroConfig.searchSuggestionsEnabled && q.isNotEmpty) {
          for (final s in matched) {
            if (suggestions.length >= HeroConfig.searchMaxSuggestions) break;
            final label = [s['titleZh'], s['title'], s['titleEn']]
                .map((e) => '${e ?? ''}')
                .firstWhere((t) => t.toLowerCase().contains(q),
                    orElse: () => '');
            if (label.isEmpty || suggestions.contains(label)) continue;
            suggestions.add(label);
          }
        }
        return ok({
          'series': _filtered(matched, query, limit),
          'sort': sort,
          'sorts': sorts,
          'suggestions': suggestions,
        });
    }
    if (p.startsWith('/series/')) {
      final parts = p.split('/'); // ['', 'series', id, ...]
      final id = parts[2];
      final s = _byId[id];
      if (parts.length == 3) {
        if (s == null) return null;
        final i = _series.indexOf(s);
        return ok({
          'series': s,
          'cast': [],
          'related': _take(_series.skip(i + 1), 6),
          'isFavorite': _fav.contains(id),
          'isFollowing': _follow.contains(id),
          'isLiked': _liked.contains(id),
          if (_hist[id] != null)
            'resumeEpisodeNumber': _hist[id]!['episodeNumber'],
          if (_hist[id] != null) 'resumeEpisodeId': _hist[id]!['episodeId'],
        });
      }
      if (parts[3] == 'episodes') return ok({'episodes': _episodes(id)});
      if (parts[3] == 'comments') return ok({'items': _comments[id] ?? []});
      if (parts[3] == 'my-rating') return ok({'myRating': _ratings[id] ?? 0});
    }
    if (p.startsWith('/episodes/') && p.endsWith('/playback')) {
      final epId = p.substring('/episodes/'.length,
          p.length - '/playback'.length);
      final local = localEpisodeAsset(epId) ?? kSampleVideoUrl;
      return ok({
        'videoUrl': local,
        'qualities': [
          {'label': '720p', 'url': local}
        ],
        'captionLanguages': captionLangsFor(epId),
        // No demo blur segments: a blurred square at the start looked like
        // a bug. The dashboard's blurSegments feature still works for real data.
      });
    }
    if (p.startsWith('/genres/')) {
      // Genre browsing: only that genre's series (the dashboard's genre rows).
      final gid = p.substring('/genres/'.length).split('/').first;
      final rows = _series
          .where((s) => s['genreId'] == gid || s['genre'] == gid)
          .toList();
      return ok({'series': _filtered(rows, query, limit)});
    }
    if (p.startsWith('/series')) {
      return ok({'series': _filtered(_series, query, limit)});
    }
    if (p == '/me/library/my-list') {
      return ok({
        'series': [
          for (final id in _fav)
            if (_byId[id] != null) _byId[id]
        ]
      });
    }
    if (p.startsWith('/me/library/history/series/')) {
      final sid = p.substring('/me/library/history/series/'.length);
      return ok({'episodes': (_prog[sid] ?? {}).values.toList()});
    }
    if (p == '/me/library/history' || p == '/me/library/continue') {
      final rows = [
        for (final e in _hist.entries)
          if (_byId[e.key] != null &&
              (p == '/me/library/history' || e.value['completed'] != true))
            {...e.value, 'series': _byId[e.key]}
      ]..sort((a, b) => '${b['watchedAt']}'.compareTo('${a['watchedAt']}'));
      return ok({'history': rows.take(limit).toList()});
    }
    if (p == '/user/orders') return ok({'orders': []});
    return null;
  }
}

/// Wraps the real HTTP adapter. With no server address, or when the server
/// cannot be reached, requests are answered by [MockApi].
class FallbackAdapter implements HttpClientAdapter {
  FallbackAdapter(this._real);
  final HttpClientAdapter _real;

  /// Tests only: pretend a real server address is configured.
  static String? baseOverride;

  @override
  void close({bool force = false}) => _real.close(force: force);

  ResponseBody? _mock(RequestOptions o) {
    final path = o.path.startsWith('http')
        ? Uri.parse(o.path).path.replaceFirst('/api/v1', '')
        : o.path;
    final cm =
        RegExp(r'^/episodes/([^/]+)/captions/([a-z]+)$').firstMatch(path);
    if (cm != null) {
      final text = MockApi.instance.vttForEpisode(cm.group(1)!, cm.group(2)!);
      if (text != null) {
        return ResponseBody.fromBytes(
          Uint8List.fromList(utf8.encode(text)),
          200,
          headers: {
            Headers.contentTypeHeader: ['text/vtt']
          },
        );
      }
    }
    final data = o.data is Map
        ? Map<String, dynamic>.from(o.data as Map)
        : <String, dynamic>{};
    final body = MockApi.instance
        .respond(o.method.toUpperCase(), path, o.queryParameters, data);
    final status = body == null ? 404 : 200;
    final map = body ??
        {
          'error': {
            'code': 'NOT_FOUND',
            'message': 'Offline library: no data for $path'
          }
        };
    return ResponseBody.fromBytes(
      Uint8List.fromList(utf8.encode(jsonEncode(map))),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json']
      },
    );
  }

  /// Auth endpoints carry the account itself. When a real server is
  /// configured they must NEVER be answered by the offline mock: a
  /// fabricated demo profile (GET /auth/me) silently swaps the signed-in
  /// user for the bundled demo identity, and a fabricated token pair
  /// (POST /auth/refresh) overwrites the real JWT credentials
  /// (F1 fixes: R15-C1, R15-C2). Content endpoints keep the offline
  /// fallback; auth requests fail honestly instead.
  static bool _isAuthPath(String rawPath) {
    final path = rawPath.startsWith('http')
        ? Uri.parse(rawPath).path.replaceFirst('/api/v1', '')
        : rawPath;
    return path == '/auth' || path.startsWith('/auth/');
  }

  /// Whether the bundled library has already failed to load once. Logged once,
  /// not per request.
  bool _mockUnavailable = false;

  /// The bundled library's answer, or null when it cannot load.
  ///
  /// The fallback is what needs the library, not the request. Loading it first
  /// meant a missing or corrupt mock asset threw out of fetch before the real
  /// adapter was reached: Dio wrapped it as a DioException with no status, and
  /// the caller saw "Request failed" with nothing on the wire. The preview
  /// build strips assets/mock, so that was every request there; the same code
  /// runs in the release APK, where one damaged asset would take out every
  /// network call on a user's device.
  Future<ResponseBody?> _mockIfAvailable(RequestOptions o) async {
    try {
      await MockApi.instance.ensureLoaded();
    } catch (_) {
      if (!_mockUnavailable) {
        _mockUnavailable = true;
        debugPrint('[FallbackAdapter] the bundled library is unavailable; '
            'requests go to the configured server only');
      }
      return null;
    }
    return _mock(o);
  }

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    // Whether bundled data may answer at all. Only an explicit offline build
    // (OFFLINE_BUNDLE=true, see remote_config_service.dart) may. In a build
    // that names a server, a failed request must fail: answering it from the
    // bundle is what made a dead backend look like a working app.
    final offline = RemoteConfigService.instance.isOfflineBundle;
    // No server configured: the bundled library IS the answer, so it has to
    // load, and its failure is the caller's failure.
    if ((baseOverride ?? RemoteConfigService.instance.apiBaseUrl).isEmpty) {
      if (!offline) {
        // android/app/build.gradle refuses a build with no API_BASE_URL, so
        // this is a bypassed guard (a stale build, or a platform the guard does
        // not cover). Say so instead of serving bundled data as the server's.
        return ResponseBody.fromBytes(
          Uint8List.fromList(utf8.encode(jsonEncode({
            'error': {
              'code': 'NO_API_BASE_URL',
              'message': 'This build has no API_BASE_URL and is not an offline bundle.',
            }
          }))),
          503,
          headers: {
            Headers.contentTypeHeader: ['application/json']
          },
        );
      }
      await MockApi.instance.ensureLoaded();
      return _mock(options)!;
    }
    // A server IS configured from here on: auth requests are exempt from
    // every mock substitution below (see _isAuthPath).
    final authPath = _isAuthPath(options.path);
    try {
      final res = await _real.fetch(options, requestStream, cancelFuture);
      if (looksLikeApi(res.statusCode, res.headers) && options.extra['replay'] != true) {
        // The server is reachable: send anything that was queued while offline.
        unawaited(OfflineQueue.instance.length().then((n) => n > 0 ? OfflineQueue.instance.flush() : 0));
      }
      // A host that is not our API (static site, parked server, sleeping free
      // tier) answers non-JSON. Serve the offline data instead of a red error.
      // A 404/405/5xx *in JSON* is our server answering and refusing: that is
      // an error the caller must see, never a bundled success (D7 - a wrong
      // route looked like a paid claim because the bundle answered for it).
      if (!looksLikeApi(res.statusCode, res.headers) && !_isJson(res.headers)) {
        // Load the offline library before asking whether it has an answer.
        // respond() returns null on an unloaded instance, so the question was
        // being asked before the thing that answers it existed: every content
        // path read as "no answer" and a wrong host's 404 html was surfaced as
        // a DioException instead of the offline data (fallback_405, gate
        // 47731655134). The load belongs here, where the fallback is what needs
        // it, and nowhere earlier: it must never gate the real request.
        try {
          await MockApi.instance.ensureLoaded();
        } catch (_) {
          // No library means no fallback: the server's own answer is the
          // honest one, and the branch below surfaces it.
        }
        final canMock = MockApi.instance.respond(
                options.method.toUpperCase(),
                options.path.startsWith('http')
                    ? Uri.parse(options.path).path.replaceFirst('/api/v1', '')
                    : options.path,
                options.queryParameters,
                options.data is Map
                    ? Map<String, dynamic>.from(options.data as Map)
                    : <String, dynamic>{}) !=
            null;
        // Auth paths keep the real (failed) response: substituting the
        // demo identity/tokens here is R15-C1/R15-C2.
        if (canMock && !authPath && offline) {
          final m = await _mockIfAvailable(options);
          if (m != null) return m;
        }
      }
      if (!looksLikeApi(res.statusCode, res.headers)) {
        debugPrint('[FallbackAdapter] ${options.method} ${options.path} -> '
            '${res.statusCode} from the configured server; surfacing the server '
            'error instead of bundled data');
      }
      return res;
    } on DioException catch (e) {
      // Auth paths fail honestly when the server is unreachable — never
      // mock-answered (R15-C1/R15-C2).
      if (authPath) rethrow;
      final t = e.type;
      if (t == DioExceptionType.connectionError ||
          t == DioExceptionType.connectionTimeout ||
          t == DioExceptionType.receiveTimeout ||
          t == DioExceptionType.sendTimeout) {
        if (options.extra['replay'] == true) rethrow; // queue replay: stay queued
        final path = options.path.startsWith('http')
            ? Uri.parse(options.path).path.replaceFirst('/api/v1', '')
            : options.path;
        if (OfflineQueue.replayable(options.method, path)) {
          unawaited(OfflineQueue.instance.add(options.method, path, options.data));
        }
        // Queued for replay above either way; only an offline build answers
        // the call from the bundle. A real build surfaces the failure so the
        // screen can say "no connection" instead of showing bundled data.
        if (offline) {
          final m = await _mockIfAvailable(options);
          if (m != null) return m;
        }
        rethrow;
      }
      rethrow;
    }
  }

  /// True when the response carries a JSON content type.
  static bool _isJson(Map<String, List<String>> headers) {
    final ct = (headers[Headers.contentTypeHeader] ?? const <String>[])
        .join(',')
        .toLowerCase();
    return ct.contains('json');
  }

  /// True when the response looks like it came from our JSON API.
  /// 404/405/5xx, or a non-JSON content type, means "wrong host".
  static bool looksLikeApi(int? status, Map<String, List<String>> headers) {
    final code = status ?? 0;
    if (code == 404 || code == 405 || code >= 500) return false;
    final ct = (headers[Headers.contentTypeHeader] ?? const <String>[])
        .join(',')
        .toLowerCase();
    return ct.contains('json');
  }
}
