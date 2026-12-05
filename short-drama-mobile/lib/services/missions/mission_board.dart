import '../../core/zt.dart';
import '../checkin_streak.dart' show dayKey;
import 'mission_catalog.dart';
import 'watch_snapshot.dart';

/// Period key a mission's progress and its claim belong to.
///
/// The key IS the rollover: when local midnight (or Monday 00:00) passes, the
/// key changes, so the new period starts at zero progress and unclaimed, and
/// last period's claim can never block this one. Nothing has to be reset or
/// migrated at the boundary.
String periodKeyFor(MissionScope scope, DateTime now) {
  switch (scope) {
    case MissionScope.daily:
      return dayKey(now);
    case MissionScope.weekly:
      // Monday's date. ISO week numbers are not worth the edge cases at year
      // ends; the Monday that starts the week is unambiguous.
      final monday = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: now.weekday - 1));
      return 'W${dayKey(monday)}';
    case MissionScope.lifetime:
      return 'all';
  }
}

/// `missionId|period` — one claim per mission per period, enforced in prefs.
String claimKeyFor(MissionDef def, DateTime now) =>
    '${def.id}|${periodKeyFor(def.scope, now)}';

/// Next local midnight (daily rollover).
DateTime nextDailyReset(DateTime now) =>
    DateTime(now.year, now.month, now.day).add(const Duration(days: 1));

/// Next Monday 00:00 local (weekly rollover).
DateTime nextWeeklyReset(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final daysToMonday = (8 - now.weekday) % 7;
  return today.add(Duration(days: daysToMonday == 0 ? 7 : daysToMonday));
}

/// One mission as the player sees it right now.
class MissionStatus {
  const MissionStatus({
    required this.def,
    required this.progress,
    required this.claimed,
    required this.claimKey,
  });

  final MissionDef def;

  /// Raw progress; may exceed the target.
  final int progress;
  final bool claimed;
  final String claimKey;

  bool get complete => progress >= def.target;
  bool get claimable => complete && !claimed;

  /// Progress to show: never above the target, so a bar never overshoots.
  int get shownProgress => progress > def.target ? def.target : progress;

  /// 0..1 for the progress bar.
  double get fraction =>
      def.target <= 0 ? 1.0 : (progress / def.target).clamp(0.0, 1.0);

  /// "3/5", or "12/20 min" style is the caller's choice; this is the number.
  String get progressLabel => '$shownProgress/${def.target}';
}

/// The whole board for one moment.
class MissionBoard {
  const MissionBoard({
    required this.statuses,
    required this.now,
    required this.coinsEarnedToday,
  });

  final List<MissionStatus> statuses;
  final DateTime now;

  /// Mission coins already paid today (all scopes), from the ledger.
  final int coinsEarnedToday;

  List<MissionStatus> get daily => _scope(MissionScope.daily);
  List<MissionStatus> get weekly => _scope(MissionScope.weekly);
  List<MissionStatus> get lifetime => _scope(MissionScope.lifetime);

  List<MissionStatus> _scope(MissionScope scope) =>
      statuses.where((s) => s.def.scope == scope).toList(growable: false);

  int get dailyDone => daily.where((s) => s.claimed).length;

  /// Coins waiting behind a finished mission the player has not claimed.
  int get claimableCoins => statuses
      .where((s) => s.claimable)
      .fold(0, (sum, s) => sum + s.def.coins);

  int get claimableCount => statuses.where((s) => s.claimable).length;

  /// The unclaimed mission closest to its target: daily first, then weekly,
  /// then lifetime. The header says what this one needs next, because the
  /// point of the screen is the next episode, not the balance.
  MissionStatus? get nextUp {
    for (final scope in <List<MissionStatus>>[daily, weekly, lifetime]) {
      MissionStatus? best;
      var bestLeft = 1 << 30;
      for (final status in scope) {
        if (status.claimed || status.complete) continue;
        final left = status.def.target - status.progress;
        if (left < bestLeft) {
          bestLeft = left;
          best = status;
        }
      }
      if (best != null) return best;
    }
    return null;
  }

  Duration get untilDailyReset => nextDailyReset(now).difference(now);
  Duration get untilWeeklyReset => nextWeeklyReset(now).difference(now);

  /// "6h 12m" / "12m" / "resets now".
  String get dailyResetLabel => shortDuration(untilDailyReset);
  String get weeklyResetLabel => shortDuration(untilWeeklyReset);
}

/// Compact "2d 4h" / "6h 12m" / "12m" label, in the language the screen is
/// reading. English keeps the compact Latin form; Chinese gets 天 / 小时 / 分,
/// because a Chinese screen that says "11h 44m后重置" two lines above
/// "0/20 分钟" is two ways of writing a duration on one screen (audit 2).
String shortDuration(Duration d) {
  // Chinese breaks between any two characters, so a duration printed inside a
  // longer sentence splits across a line ("11小" / "时41分"). Zero-width joiners
  // were tried and the line breaker ignored them, so the rule is: print a
  // duration in a clause of its own, never mid-sentence. The missions header
  // does that - see missionsCoinsEarnedLine and missionsResetsIn.
  if (d.inMinutes <= 0) return zt('现在', 'now');
  if (d.inDays >= 1) {
    return zt('${d.inDays}天${d.inHours % 24}小时',
        '${d.inDays}d ${d.inHours % 24}h');
  }
  if (d.inHours >= 1) {
    return zt('${d.inHours}小时${d.inMinutes % 60}分',
        '${d.inHours}h ${d.inMinutes % 60}m');
  }
  return zt('${d.inMinutes}分钟', '${d.inMinutes}m');
}

/// Builds the board. Pure: the caller supplies the three scopes' snapshots and
/// the claim keys already paid.
MissionBoard buildBoard({
  required Map<MissionScope, WatchSnapshot> snapshots,
  required Set<String> claimedKeys,
  required DateTime now,
  int coinsEarnedToday = 0,
}) {
  final statuses = <MissionStatus>[];
  for (final def in kMissions) {
    final snapshot = snapshots[def.scope] ?? WatchSnapshot.empty;
    final key = claimKeyFor(def, now);
    statuses.add(MissionStatus(
      def: def,
      progress: progressFor(def.metric, snapshot),
      claimed: claimedKeys.contains(key),
      claimKey: key,
    ));
  }
  return MissionBoard(
    statuses: statuses,
    now: now,
    coinsEarnedToday: coinsEarnedToday,
  );
}
