import 'package:shared_preferences/shared_preferences.dart';

import '../../core/hero_config.dart';
import '../api/api_client.dart';

/// Outcome of posting a finished Snake round.
class SnakeReward {
  const SnakeReward({
    required this.credited,
    required this.coins,
    required this.score,
    required this.pointsPerCoin,
    required this.dailyCap,
    required this.earnedToday,
    this.balance,
    this.message,
  });

  /// False when the reward could not be recorded (API unreachable).
  final bool credited;
  final int coins;
  final int score;
  final int pointsPerCoin;
  final int dailyCap;
  final int earnedToday;
  final int? balance;
  final String? message;

  int get remainingToday => (dailyCap - earnedToday).clamp(0, 1 << 30);
  bool get capped => remainingToday == 0;
}

/// All Snake network access lives here (one layer, no screen calls a URL).
/// POST /games/snake/score  {score, durationMs}
/// GET  /games/snake/status
class SnakeRepository {
  SnakeRepository._();
  static final SnakeRepository instance = SnakeRepository._();

  static const _kBest = 'snake_best';

  Future<int> best() async => (await SharedPreferences.getInstance()).getInt(_kBest) ?? 0;

  Future<void> _saveBest(int score) async {
    final p = await SharedPreferences.getInstance();
    if (score > (p.getInt(_kBest) ?? 0)) await p.setInt(_kBest, score);
  }

  Future<SnakeReward> submit(int score, int durationMs) async {
    await _saveBest(score);
    final ppc = HeroConfig.snakePointsPerCoin;
    final cap = HeroConfig.snakeDailyCapCoins;
    try {
      final d = await ApiClient.instance
          .post('/games/snake/score', data: {'score': score, 'durationMs': durationMs});
      int i(String k, int dflt) => (d[k] as num?)?.toInt() ?? dflt;
      return SnakeReward(
        credited: d['success'] != false,
        coins: i('coins', 0),
        score: score,
        pointsPerCoin: i('pointsPerCoin', ppc),
        dailyCap: i('dailyCap', cap),
        earnedToday: i('earnedToday', 0),
        balance: (d['balance'] as num?)?.toInt(),
        message: d['message'] as String?,
      );
    } catch (_) {
      return SnakeReward(
        credited: false,
        coins: 0,
        score: score,
        pointsPerCoin: ppc,
        dailyCap: cap,
        earnedToday: 0,
        message: 'Crediting is unavailable right now. Your score is kept on this device.',
      );
    }
  }

  /// Coins earned today and the cap, for the pre-game strip. Null if unreachable.
  Future<({int earnedToday, int dailyCap, int pointsPerCoin})?> status() async {
    try {
      final d = await ApiClient.instance.get('/games/snake/status');
      return (
        earnedToday: (d['earnedToday'] as num?)?.toInt() ?? 0,
        dailyCap: (d['dailyCap'] as num?)?.toInt() ?? HeroConfig.snakeDailyCapCoins,
        pointsPerCoin: (d['pointsPerCoin'] as num?)?.toInt() ?? HeroConfig.snakePointsPerCoin,
      );
    } catch (_) {
      return null;
    }
  }
}
