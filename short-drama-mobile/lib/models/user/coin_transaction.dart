import 'package:drama_now/core/zt.dart';

/// One row of `GET /me/transactions` — a single coin ledger entry.
class CoinTransaction {
  final String id;
  final int amount;
  final String type;
  final String? refId;
  final int balanceAfter;
  final DateTime createdAt;

  const CoinTransaction({
    required this.id,
    required this.amount,
    required this.type,
    this.refId,
    required this.balanceAfter,
    required this.createdAt,
  });

  factory CoinTransaction.fromJson(Map<String, dynamic> json) {
    return CoinTransaction(
      id: json['id'] as String,
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      type: (json['type'] as String?) ?? 'unknown',
      refId: json['refId'] as String?,
      balanceAfter: (json['balanceAfter'] as num?)?.toInt() ?? 0,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now().toUtc(),
    );
  }

  bool get isCredit => amount >= 0;

  /// The ledger's own vocabulary, in Chinese. One writer fills this table:
  /// grantCoins() in backend/src/routes.js, whose 22 literals are the set
  /// below. English stays the cleaned string, which is what the screen shows
  /// today.
  ///
  /// The two spends are labelled as spends: 购买装扮 and 转盘消耗, not as
  /// rewards, because a coin history that calls a purchase a reward misreads
  /// the balance.
  static const Map<String, String> _zh = {
    // Earn
    'welcome_bonus': '新人奖励',
    'referral': '邀请奖励',
    'relink_merge': '账号合并',
    'purchase': '充值',
    'checkin': '每日签到',
    'wheel': '转盘奖励',
    'chest': '宝箱奖励',
    'watch_time': '观看时长奖励',
    'mission': '任务奖励',
    'ad_reward': '广告奖励',
    'reward_task': '奖励任务',
    'lantern_coin': '灯笼奖励',
    'arena': '竞技场奖励',
    'thief_win': '防盗成功',
    'thief_winback': '追回金币',
    // Games pay under the game's own id, so the row reads the game's name.
    'snake': '贪吃蛇',
    'match3': '消消乐',
    // Spend
    'episode_unlock': '解锁剧集',
    'accessory': '购买装扮',
    'wheel_spin_cost': '转盘消耗',
    'thief_theft': '被偷',
    // Either sign
    'admin_adjust': '人工调整',
    // The model defaults a missing type to 'unknown'; keep it a word.
    'unknown': '其他',
  };

  /// Human-readable label for the raw backend [type] string, in the language
  /// of the screen: `watch_time` -> `Watch time` / 观看时长奖励,
  /// `EPISODE_UNLOCK` -> `Episode unlock` / 解锁剧集.
  ///
  /// A type the app has never seen keeps the cleaned English string in both
  /// languages, because a wrong label on a money screen is worse than a raw
  /// one.
  String get typeLabel {
    final zh = _zh[type.trim().toLowerCase()];
    if (ZT.code == 'zh' && zh != null) return zh;
    return _englishLabel();
  }

  String _englishLabel() {
    final cleaned = type.replaceAll('_', ' ').replaceAll('-', ' ').trim();
    if (cleaned.isEmpty) return zt('金币', 'Coins');
    final lower = cleaned.toLowerCase();
    return lower[0].toUpperCase() + lower.substring(1);
  }
}
