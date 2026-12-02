import 'package:drama_now/core/hero_config.dart';
import 'dart:async';
import 'offline_queue.dart';
import '../arena/arena_repository.dart';
import 'dart:convert';
import 'dart:math' as math;
import '../checkin_streak.dart';
import 'dart:typed_data';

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

class MockApi {
  MockApi._();
  static final MockApi instance = MockApi._();

  List<Map<String, dynamic>> _series = const [];
  Map<String, Map<String, dynamic>> _byId = const {};
  List<Map<String, dynamic>> _home = const [];
  final Map<String, dynamic> _raw = {};
  bool _loaded = false;
  final Map<String, String> _vtt = {};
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
  static const int kLanternCoinsPerDay = AppKnobs.lanternCoinsPerDay;
  // --- coin economy (one balance, every earn path credits it, every sink
  // debits it) -------------------------------------------------------------
  int _spent = 0; // total coins debited
  final Set<String> _tasksDone = {}; // starter task slugs claimed
  final Set<String> _unlocked = {}; // episode ids bought with coins
  final Set<String> _chestsClaimed = {};
  final Map<String, String> _missionClaims = {}; // slug -> day claimed
  String? _adDay;
  int _adCoinsToday = 0;
  String? _wheelDay;
  int _wheelSpinsUsed = 0;
  String? _dayCounters;
  final Set<String> _watchedToday = {}; // episode ids started today
  final Set<String> _likedToday = {};
  final Set<String> _sharedToday = {};
  int _watchSecondsToday = 0;
  int _watchClaimedToday = 0;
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
  void _credit(int amount, String type) {
    _ciBonus += amount;
    _ledger.add({
      'id': 'tx-${_ledger.length + 1}-${clock().millisecondsSinceEpoch}',
      'amount': amount,
      'type': type,
      'balanceAfter': _balance,
      'createdAt': clock().toUtc().toIso8601String(),
    });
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

  /// Snake's own daily counter; resets at HeroConfig.gameResetHour (local).
  void _rollSnakeDay() {
    final today = dayKey(clock().subtract(Duration(hours: HeroConfig.gameResetHour)));
    if (_snakeDay == today) return;
    _snakeDay = today;
    _snakeToday = 0;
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

  DateTime Function() clock = DateTime.now;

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
      _dayCounters = m['dayCounters'] as String?;
      _watchedToday.addAll(((m['watchedToday'] as List?) ?? const []).cast<String>());
      _likedToday.addAll(((m['likedToday'] as List?) ?? const []).cast<String>());
      _sharedToday.addAll(((m['sharedToday'] as List?) ?? const []).cast<String>());
      _watchSecondsToday = (m['watchSecondsToday'] as num?)?.toInt() ?? 0;
      _watchClaimedToday = (m['watchClaimedToday'] as num?)?.toInt() ?? 0;
      _referred = m['referred'] == true;
      _snakeDay = m['snakeDay'] as String?;
      _snakeToday = (m['snakeToday'] as num?)?.toInt() ?? 0;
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
            'dayCounters': _dayCounters,
            'watchedToday': _watchedToday.toList(),
            'likedToday': _likedToday.toList(),
            'sharedToday': _sharedToday.toList(),
            'watchSecondsToday': _watchSecondsToday,
            'watchClaimedToday': _watchClaimedToday,
            'referred': _referred,
            'snakeDay': _snakeDay,
            'snakeToday': _snakeToday,
          }));
    } catch (_) {}
  }

  /// Subtitle text for the offline sample (Arabic / English demo tracks).
  String? vttFor(String lang) => _vtt[lang];
  Future<void>? _loading;

  Future<void> ensureLoaded() => _loading ??= _load();

  Future<dynamic> _asset(String name) async =>
      jsonDecode(await rootBundle.loadString('assets/mock/$name.json'));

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

  Future<void> _loadInner() async {
    _series = ((await _asset('series')) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    _byId = {for (final s in _series) s['id'] as String: s};
    _home = ((await _asset('home')) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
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
    for (final l in ['ar', 'en']) {
      _vtt[l] = await rootBundle.loadString('assets/mock/sub_$l.vtt');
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
      'title': 'Episode $n',
      'description': localEpisodeAsset(id) != null
          ? 'Trial episode: bundled local file, plays offline.'
          : 'Demo video until the real episode file is uploaded.',
      'thumbnailUrl': null,
      'durationSeconds': 50,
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
    r['tasks'] = [
      for (final t in (_rewardsRaw['tasks'] as List))
        {
          ...Map<String, dynamic>.from(t as Map),
          'completed': _tasksDone.contains('${t['slug']}'),
          'progress': _tasksDone.contains('${t['slug']}') ? 1 : 0,
        }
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
      out = out
          .where((s) =>
              '${s['title']}'.toLowerCase().contains(q) ||
              '${s['titleAr'] ?? ''}'.toLowerCase().contains(q) ||
              '${s['titleEn'] ?? ''}'.toLowerCase().contains(q))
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

  /// Named collections built only from catalogue fields, so nothing on screen
  /// is invented. Each rail is (id, title, subtitle, series).
  List<(String, String, String, List<Map<String, dynamic>>)> _curatedRails() {
    int views(Map<String, dynamic> s) => (s['viewCount'] as num?)?.toInt() ?? 0;
    int eps(Map<String, dynamic> s) => (s['totalEpisodes'] as num?)?.toInt() ?? 0;
    List<Map<String, dynamic>> pick(bool Function(Map<String, dynamic>) test,
        {int n = 20, bool shortestFirst = false}) {
      final rows = _series.where(test).toList();
      rows.sort(shortestFirst
          ? (a, b) => eps(a).compareTo(eps(b))
          : (a, b) => views(b).compareTo(views(a)));
      return _take(rows, n);
    }

    final rails = <(String, String, String, List<Map<String, dynamic>>)>[];
    void add(String id, String title, String subtitle,
        List<Map<String, dynamic>> rows) {
      if (rows.isNotEmpty) rails.add((id, title, subtitle, rows));
    }

    add(
        'rail-trial',
        '试看试播集 / Trial set',
        'Bundled local episodes, plays offline',
        pick((s) => s['trialSet'] == true));
    add('rail-top10', 'Top 10 most watched', 'What everyone is on right now',
        pick((s) => true, n: 10));
    add('rail-one-night', 'Finishes in one night', '40 episodes or fewer',
        pick((s) => eps(s) > 0 && eps(s) <= 40, shortestFirst: true));
    add('rail-romance', 'Romance', 'The biggest shelf in the library',
        pick((s) => '${s['genreName']}' == 'Romance'));
    add('rail-family', 'Kids & family', 'Family-safe drama',
        pick((s) => '${s['genreName']}' == 'Kids / Family'));
    add('rail-epic', 'Epic runs', '150 episodes or more',
        pick((s) => eps(s) >= 150));
    return rails;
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
      if (p == '/auth/me' && method == 'PATCH') {
        // Offline mode: keep the profile edit locally so Edit profile works.
        final me = (_raw['me'] as Map)['user'] as Map;
        for (final e in data.entries) {
          me[e.key] = e.value;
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
        _lanternN += 1;
        _credit(1, 'lantern_coin');
        _save();
        return ok({'success': true, 'coins': 1, 'balance': _balance});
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
        _credit(c, 'daily_checkin');
        _save();
        streakFeed.value = _ciStreak;
        return ok({'coins': c, 'balance': _balance, 'streak': _ciStreak});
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
        final grant = math.min(amount, kAdCoinsPerDay - _adCoinsToday);
        _adCoinsToday += grant;
        _credit(grant, 'rewarded_ad');
        _save();
        return ok({'success': true, 'coins': grant, 'balance': _balance});
      }
      final taskM =
          RegExp(r'^/rewards/tasks/([^/]+)/complete$').firstMatch(p);
      if (taskM != null) {
        final slug = taskM.group(1)!;
        if (_tasksDone.contains(slug)) {
          return ok({'success': false, 'coins': 0, 'balance': _balance});
        }
        var coins = 5;
        for (final t in (_rewardsRaw['tasks'] as List)) {
          if ((t as Map)['slug'] == slug) {
            coins = (t['coins'] as num?)?.toInt() ?? 5;
          }
        }
        _tasksDone.add(slug);
        _credit(coins, 'task_$slug');
        _save();
        return ok({'success': true, 'coins': coins, 'balance': _balance});
      }
      if (p == '/rewards/wheel/spin') {
        _rollDay();
        final wheel = _rewardsRaw['wheel'] as Map;
        final free = (wheel['freeSpinsPerDay'] as num?)?.toInt() ?? 3;
        final cost = (wheel['extraSpinCost'] as num?)?.toInt() ?? 20;
        final left = math.max(0, free - _wheelSpinsUsed);
        var paid = false;
        if (left > 0) {
          _wheelSpinsUsed += 1;
        } else {
          if (_balance < cost) {
            return ok({
              'success': false,
              'code': 'INSUFFICIENT_COINS',
              'message': 'Need $cost coins, balance is $_balance',
              'balance': _balance
            });
          }
          _debit(cost, 'wheel_extra_spin');
          paid = true;
        }
        final segments =
            ((wheel['segments'] as List?) ?? const [2, 5, 10]).cast<num>();
        final idx = _rnd.nextInt(segments.length);
        final coins = segments[idx].toInt();
        if (coins > 0) _credit(coins, 'wheel_spin');
        _save();
        return ok({
          'success': true,
          'segmentIndex': idx,
          'coins': coins,
          'paidSpin': paid,
          'balance': _balance,
          'spinsLeft': math.max(0, free - _wheelSpinsUsed),
        });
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
        _chestsClaimed.add(id);
        _credit(coins, 'chest_$id');
        _save();
        return ok({'success': true, 'coins': coins, 'balance': _balance});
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
        _watchClaimedToday += coins;
        _credit(coins, 'watch_time');
        _save();
        return ok({'success': true, 'coins': coins, 'balance': _balance});
      }
      final missM =
          RegExp(r'^/rewards/missions/([^/]+)/claim$').firstMatch(p);
      if (missM != null) {
        _rollDay();
        final slug = missM.group(1)!;
        final today = dayKey(clock());
        final prog = _missionProgress(slug, _ciLast == today);
        if (prog < _missionTarget(slug) || _missionClaims[slug] == today) {
          return ok({'success': false, 'coins': 0, 'balance': _balance});
        }
        final coins = _missionCoins(slug);
        _missionClaims[slug] = today;
        _credit(coins, 'mission_$slug');
        _save();
        return ok({'success': true, 'coins': coins, 'balance': _balance});
      }
      if (p == '/auth/referral') {
        final code = '${data['code'] ?? ''}'.trim().toUpperCase();
        final mine = '${_rewardsRaw['referralCode'] ?? ''}'.toUpperCase();
        if (code.isEmpty || code == mine || _referred) {
          return ok({'success': false, 'coins': 0, 'balance': _balance});
        }
        _referred = true;
        _credit(kReferralCoins, 'referral');
        _save();
        return ok({'success': true, 'coins': kReferralCoins, 'balance': _balance});
      }
      if (p == '/content/share') {
        _rollDay();
        final sid = '${data['seriesId'] ?? ''}';
        if (sid.isNotEmpty) _sharedToday.add(sid);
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
        final maxScore = game == 'match3' ? (ms / 1000 * 10).floor() + 60 : (ms / 1000 * 2.5).floor() + 10;
        final valid = score <= maxScore;
        final raw = valid ? score ~/ ppc : 0;
        final grant = valid ? math.min(raw, math.max(0, cap - _snakeToday)) : 0;
        if (grant > 0) {
          _snakeToday += grant;
          _credit(grant, game);
          _save();
        }
        return ok({
          'success': valid,
          'coins': grant,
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
            id: 'me', name: 'You', charId: ('${query['meChar'] ?? ''}').isEmpty ? null : '${query['meChar']}',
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
        {
          // Offline demo sponsors (dashboard-managed on a real server).
          final area = '${query['area'] ?? ''}';
          const names = [
            'Zest Cola',
            'Nimbus Phone',
            'Lotus Tea',
            'Volt Sneakers',
            'Pearl Bank'
          ];
          final items = <Map<String, dynamic>>[
            for (var i = 1; i <= 5; i++)
              {
                'id': 'demo-sp-$i',
                'name': names[i - 1],
                'logoUrl': 'asset:assets/sponsors/sponsor_$i.png',
                'linkUrl': 'https://example.com/sponsor$i',
                'area': area,
                'sortOrder': i,
                'episodeNumber': null,
                'atSeconds': 2,
                'position': 'bottom-right',
              },
          ];
          final ep = int.tryParse('${query['episodeNumber'] ?? ''}') ?? 1;
          return ok({
            'sponsors':
                area == 'overlay' ? [items[(ep - 1) % items.length]] : items
          });
        }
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
        return ok({
          'countries': countries.toList()..sort(),
          'years': years.toList()..sort((a, b) => b.compareTo(a)),
          'genres': [
            for (final e in genres.entries) {'id': e.key, 'name': e.value}
          ],
        });
      case '/notifications':
        return ok(_raw['notifications']);
      case '/shorts':
        return ok(_raw['shorts']);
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
            // Curated rails, computed from catalogue fields (no invented data).
            for (final rail in _curatedRails())
              {
                'id': rail.$1,
                'title': rail.$2,
                'subtitle': rail.$3,
                'sectionType': 'series_carousel',
                'series': rail.$4,
              }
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
        'captionLanguages': ['ar', 'en'],
        // Demo blur segments (dashboard: Episodes > Blur segments).
        'blurSegments': [
          {'from': 3, 'to': 6, 'x': 0.1, 'y': 0.35, 'w': 0.8, 'h': 0.2, 'sigma': 14},
          {'from': 8, 'to': 10, 'sigma': 18},
        ],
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
    final cm = RegExp(r'^/episodes/[^/]+/captions/([a-z]+)$').firstMatch(path);
    if (cm != null) {
      final text = MockApi.instance.vttFor(cm.group(1)!);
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

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    await MockApi.instance.ensureLoaded();
    if ((baseOverride ?? RemoteConfigService.instance.apiBaseUrl).isEmpty) {
      return _mock(options)!;
    }
    try {
      final res = await _real.fetch(options, requestStream, cancelFuture);
      if (looksLikeApi(res.statusCode, res.headers) && options.extra['replay'] != true) {
        // The server is reachable: send anything that was queued while offline.
        unawaited(OfflineQueue.instance.length().then((n) => n > 0 ? OfflineQueue.instance.flush() : 0));
      }
      // A host that is not our API (static site, parked server, sleeping
      // free tier) answers 404/405/5xx or non-JSON. Serve the offline data
      // instead of a red error. Real API errors (JSON with data/error) pass.
      if (!looksLikeApi(res.statusCode, res.headers)) {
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
        if (canMock) return _mock(options)!;
      }
      return res;
    } on DioException catch (e) {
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
        return _mock(options)!;
      }
      rethrow;
    }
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
