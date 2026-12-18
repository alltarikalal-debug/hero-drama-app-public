import 'dart:math' as math;

import 'package:flutter/foundation.dart';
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
/// How long the score route gets before the app stops caring about it.
///
/// The ledger has already paid the reward by then, so this is not a deadline
/// the player waits on: it is only how long the report may hang around.
const Duration kGameSubmitBound = Duration(seconds: 8);

class SnakeRepository {
  SnakeRepository._();

  static final SnakeRepository _singleton = SnakeRepository._();

  /// The app's one repository. A test swaps in a subclass here to make the
  /// score route hang or fail, which is how the card's "the ledger already
  /// answered" property is proved without a network.
  static SnakeRepository instance = _singleton;

  /// For a subclass in a test: the private constructor is not reachable there.
  @visibleForTesting
  SnakeRepository.forTest();

  /// Both games share this repository: same endpoint shape, same daily cap.
  String _kBest(String game) => '${game}_best';

  Future<int> best([String game = 'snake']) async => (await SharedPreferences.getInstance()).getInt(_kBest(game)) ?? 0;

  Future<void> _saveBest(String game, int score) async {
    final p = await SharedPreferences.getInstance();
    if (score > (p.getInt(_kBest(game)) ?? 0)) await p.setInt(_kBest(game), score);
  }

  // --- local ledger ------------------------------------------------------
  // Both games have to pay on a fresh install with no network: the score
  // routes exist only on an undeployed branch of the API, so "the server will
  // pay" was a promise nothing kept. The server still wins whenever it
  // answers; this ledger is what pays when it does not.
  // One balance for both games, or the header chip and the reward card
  // disagree the moment Snake and Match-3 have both paid. Per-game keys only
  // for the daily earned counters. The ledger_ prefix leaves room for Arena to
  // join as a second bucket without migrating live user data.
  static const String _kBalance = 'ledger_balance';
  /// What the server last told us the balance was, and how much of the local
  /// balance it has not seen. Nothing reads them yet; without them the first
  /// successful fetch looks to the player like losing coins.
  static const String _kServerBalance = 'ledger_server_balance';
  static const String _kPending = 'ledger_pending';
  String _kEarned(String game, String day) => 'ledger_earned_${game}_$day';

  /// WARNING before a server goes live: this overwrites ledger_balance with the
  /// server value, so every Coin Thief credit and debit (ledger_thief_*, see
  /// lib/services/thief) made locally is erased by the next reconcile unless
  /// the server has seen it. The thief must be re-applied after reconcile or
  /// moved server-side first.
  /// Takes the server's balance as the truth and clears the local credits it
  /// has already counted. Reconcile, never overwrite blindly: coins paid
  /// offline stay visible until the server has seen them.
  Future<void> reconcileServerBalance(int serverBalance) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kServerBalance, serverBalance);
    await p.setInt(_kPending, 0);
    await p.setInt(_kBalance, serverBalance);
  }

  /// Same plausibility ceiling as the server, so a run paid here is not
  /// rejected later when the real route comes up.
  static int _ceiling(String game, int ms) => game == 'match3'
      ? (ms / 1000 * 15).floor() + 60
      : (ms / 1000 * 4).floor() + 10;

  /// Pays a finished round from the local ledger. Called when the score
  /// route does not answer; public so a test can prove the offline path pays.
  Future<({int coins, int earned, int? balance, String? message})> payLocally(
      String game, int score, int durationMs) async {
    final p = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    var earned = p.getInt(_kEarned(game, today)) ?? 0;
    final cap = HeroConfig.gameDailyCapCoins;
    final ppc = HeroConfig.gamePointsPerCoin;
    final valid = score <= _ceiling(game, durationMs < 0 ? 0 : durationMs);
    final grant = valid
        ? math.min(score ~/ (ppc <= 0 ? 1 : ppc), math.max(0, cap - earned))
        : 0;
    if (grant <= 0) {
      // A zero grant has two different reasons and the player is owed the true
      // one. Both used to say "Daily coin cap reached", so a first game that
      // scored 0 on a fresh install told the player they had hit a coin cap
      // (run 47954207055, 02:41): the cap was untouched at 0 of 120 and the
      // real reason was that 0 points is not worth a coin.
      final wanted = score ~/ (ppc <= 0 ? 1 : ppc);
      final String message;
      if (!valid) {
        message = 'Score rejected as implausible.';
      } else if (wanted <= 0) {
        message = 'No coin yet: $ppc points earn 1 coin.';
      } else {
        message = 'Daily coin cap reached. Your score is saved.';
      }
      return (
        coins: 0,
        earned: earned,
        balance: p.getInt(_kBalance),
        message: message,
      );
    }
    earned += grant;
    final balance = (p.getInt(_kBalance) ?? 0) + grant;
    await p.setInt(_kEarned(game, today), earned);
    await p.setInt(_kBalance, balance);
    // Coins the server has not seen yet.
    await p.setInt(_kPending, (p.getInt(_kPending) ?? 0) + grant);
    return (coins: grant, earned: earned, balance: balance, message: null);
  }

  /// Posts a finished round.
  ///
  /// [payLocallyOnFailure] is what keeps a caller from paying twice: the game
  /// screens pay from the ledger themselves so the card resolves at once, then
  /// report behind it with this off. A report that fails then changes nothing.
  Future<SnakeReward> submit(int score, int durationMs,
      {String game = 'snake', bool payLocallyOnFailure = true}) async {
    await _saveBest(game, score);
    final ppc = HeroConfig.gamePointsPerCoin;
    final cap = HeroConfig.gameDailyCapCoins;
    try {
      final d = await ApiClient.instance
          .post('/games/$game/score', data: {'score': score, 'durationMs': durationMs});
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
      // No backend: pay from the local ledger rather than paying nothing.
      if (!payLocallyOnFailure) rethrow;
      final local = await payLocally(game, score, durationMs);
      return SnakeReward(
        credited: local.coins > 0,
        coins: local.coins,
        score: score,
        pointsPerCoin: ppc,
        dailyCap: cap,
        earnedToday: local.earned,
        balance: local.balance,
        message: local.message,
      );
    }
  }

  /// Coins earned today and the cap, for the pre-game strip. Null if unreachable.
  Future<({int earnedToday, int dailyCap, int pointsPerCoin})?> status({String game = 'snake'}) async {
    try {
      final d = await ApiClient.instance.get('/games/$game/status');
      return (
        earnedToday: (d['earnedToday'] as num?)?.toInt() ?? 0,
        dailyCap: (d['dailyCap'] as num?)?.toInt() ?? HeroConfig.gameDailyCapCoins,
        pointsPerCoin: (d['pointsPerCoin'] as num?)?.toInt() ?? HeroConfig.gamePointsPerCoin,
      );
    } catch (_) {
      // Offline: report today's local ledger instead of hiding the strip.
      final p = await SharedPreferences.getInstance();
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final earned = p.getInt(_kEarned(game, today)) ?? 0;
      return (
        earnedToday: earned,
        dailyCap: HeroConfig.gameDailyCapCoins,
        pointsPerCoin: HeroConfig.gamePointsPerCoin,
      );
    }
  }
}
