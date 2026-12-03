import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'checkin_streak.dart';

/// XP weights and curve. Defaults here; assets/config/levels.json overrides,
/// and app config / dashboard can override later via [LevelConfig.fromJson].
class LevelConfig {
  const LevelConfig({
    this.purchaseCoinSpent = 0.5,
    this.purchaseUsd = 40,
    this.accessoryGiftValue = 0.8,
    this.episodeWatched = 6,
    this.seriesFinished = 60,
    this.dailyVisit = 10,
    this.base = 100,
    this.growth = 1.35,
    this.maxLevel = 99,
  });

  final double purchaseCoinSpent, purchaseUsd, accessoryGiftValue;
  final double episodeWatched, seriesFinished, dailyVisit;
  final double base, growth;
  final int maxLevel;

  factory LevelConfig.fromJson(Map<String, dynamic> j) {
    final w = (j['weights'] as Map?)?.cast<String, dynamic>() ?? {};
    final c = (j['curve'] as Map?)?.cast<String, dynamic>() ?? {};
    double d(Map m, String k, double def) => (m[k] as num?)?.toDouble() ?? def;
    const D = LevelConfig();
    return LevelConfig(
      purchaseCoinSpent: d(w, 'purchaseCoinSpent', D.purchaseCoinSpent),
      purchaseUsd: d(w, 'purchaseUsd', D.purchaseUsd),
      accessoryGiftValue: d(w, 'accessoryGiftValue', D.accessoryGiftValue),
      episodeWatched: d(w, 'episodeWatched', D.episodeWatched),
      seriesFinished: d(w, 'seriesFinished', D.seriesFinished),
      dailyVisit: d(w, 'dailyVisit', D.dailyVisit),
      base: d(c, 'base', D.base),
      growth: d(c, 'growth', D.growth),
      maxLevel: (c['maxLevel'] as num?)?.toInt() ?? D.maxLevel,
    );
  }
}

class LevelBreakdown {
  const LevelBreakdown(this.purchases, this.accessories, this.watching,
      this.total, this.level, this.xpIntoLevel, this.xpForNext);
  final int purchases, accessories, watching, total, level, xpIntoLevel, xpForNext;
}

/// Real level from (a) store purchases, (b) accessory support, (c) watching.
class LevelService {
  LevelService({LevelConfig config = const LevelConfig()}) : _config = config;
  LevelConfig _config;
  LevelConfig get config => _config;

  Future<void> loadConfig() async {
    try {
      final s = await rootBundle.loadString('assets/config/levels.json');
      _config = LevelConfig.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {}
  }

  /// Cumulative XP needed to reach [level] (level 1 = 0).
  int xpToReach(int level) {
    var sum = 0.0;
    for (var n = 1; n < level; n++) {
      sum += _config.base * math.pow(_config.growth, n - 1);
    }
    return sum.round();
  }

  LevelBreakdown compute({
    int coinsSpent = 0,
    double usdSpent = 0,
    int accessoryGiftValue = 0,
    int episodesWatched = 0,
    int seriesFinished = 0,
    int dailyVisits = 0,
    int bonusXp = 0,
  }) {
    final p = (coinsSpent * _config.purchaseCoinSpent +
            usdSpent * _config.purchaseUsd)
        .round();
    final a = (accessoryGiftValue * _config.accessoryGiftValue).round();
    final w = (episodesWatched * _config.episodeWatched +
            seriesFinished * _config.seriesFinished +
            dailyVisits * _config.dailyVisit +
            bonusXp)
        .round();
    final total = p + a + w;
    var level = 1;
    while (level < _config.maxLevel && total >= xpToReach(level + 1)) {
      level++;
    }
    final floor = xpToReach(level);
    final next = level >= _config.maxLevel ? floor : xpToReach(level + 1);
    return LevelBreakdown(p, a, w, total, level, total - floor, next - floor);
  }

  // Local counters (stubbed purchase hook writes here).
  static const _kCoins = 'lvl_coins_spent', _kUsd = 'lvl_usd_x100',
      _kGift = 'lvl_gift_value', _kEps = 'lvl_eps', _kSeries = 'lvl_series';

  Future<void> _add(String k, int v) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(k, (p.getInt(k) ?? 0) + v);
  }

  /// Bonus XP (e.g. a tapped falling lantern). Capped per day against farming.
  /// Returns the XP actually granted (0 when the cap is reached).
  Future<int> recordBonusXp(int xp,
      {int dailyCap = 40, DateTime? now}) async {
    final p = await SharedPreferences.getInstance();
    final today = dayKey(now ?? DateTime.now());
    var used = p.getString('lvl_bonus_day') == today
        ? (p.getInt('lvl_bonus_today') ?? 0)
        : 0;
    final grant = xp.clamp(0, (dailyCap - used).clamp(0, dailyCap));
    if (grant <= 0) return 0;
    used += grant;
    await p.setString('lvl_bonus_day', today);
    await p.setInt('lvl_bonus_today', used);
    await p.setInt('lvl_bonus_xp', (p.getInt('lvl_bonus_xp') ?? 0) + grant);
    return grant;
  }

  Future<void> recordEpisodeWatched([DateTime? now]) async {
    await _add(_kEps, 1);
    final p = await SharedPreferences.getInstance();
    final today = dayKey(now ?? DateTime.now());
    final n = p.getString('lvl_eps_day') == today ? (p.getInt('lvl_eps_today') ?? 0) : 0;
    await p.setString('lvl_eps_day', today);
    await p.setInt('lvl_eps_today', n + 1);
  }

  /// Episodes finished today (local counter).
  Future<int> episodesToday([DateTime? now]) async {
    final p = await SharedPreferences.getInstance();
    return p.getString('lvl_eps_day') == dayKey(now ?? DateTime.now()) ? (p.getInt('lvl_eps_today') ?? 0) : 0;
  }
  Future<void> recordSeriesFinished() => _add(_kSeries, 1);

  /// STUB: real store purchases (RevenueCat) call this later with the USD value.
  Future<void> recordStorePurchase({int coins = 0, double usd = 0}) async {
    await _add(_kCoins, coins);
    await _add(_kUsd, (usd * 100).round());
  }

  /// Accessory bought/gifted for the character: counts as support.
  Future<void> recordAccessorySupport(int coinValue) =>
      _add(_kGift, coinValue);

  /// Counts one visit per calendar day and keeps the visit streak.
  /// Returns (visits, streak). Honest: a missed day resets the streak.
  Future<(int, int)> recordVisit([DateTime? now]) async {
    final p = await SharedPreferences.getInstance();
    final t = now ?? DateTime.now();
    final last = p.getString('lvl_last_day');
    final streak = p.getInt('lvl_streak') ?? 0;
    var visits = p.getInt('lvl_visits') ?? 0;
    if (last != dayKey(t)) {
      visits += 1;
      await p.setInt('lvl_visits', visits);
    }
    final ns = nextStreak(last, streak, t);
    await p.setInt('lvl_streak', ns);
    await p.setString('lvl_last_day', dayKey(t));
    return (visits, ns);
  }

  Future<int> streak() async {
    final p = await SharedPreferences.getInstance();
    return liveStreak(p.getString('lvl_last_day'), p.getInt('lvl_streak') ?? 0, DateTime.now());
  }

  Future<({int episodes, int series, int visits})> counters() async {
    final p = await SharedPreferences.getInstance();
    return (
      episodes: p.getInt(_kEps) ?? 0,
      series: p.getInt(_kSeries) ?? 0,
      visits: p.getInt('lvl_visits') ?? 0
    );
  }

  Future<LevelBreakdown> current({int dailyVisits = 0}) async {
    final p = await SharedPreferences.getInstance();
    dailyVisits = dailyVisits > 0 ? dailyVisits : (p.getInt('lvl_visits') ?? 0);
    return compute(
      coinsSpent: p.getInt(_kCoins) ?? 0,
      usdSpent: (p.getInt(_kUsd) ?? 0) / 100,
      accessoryGiftValue: p.getInt(_kGift) ?? 0,
      episodesWatched: p.getInt(_kEps) ?? 0,
      seriesFinished: p.getInt(_kSeries) ?? 0,
      dailyVisits: dailyVisits,
      bonusXp: p.getInt('lvl_bonus_xp') ?? 0,
    );
  }
}
