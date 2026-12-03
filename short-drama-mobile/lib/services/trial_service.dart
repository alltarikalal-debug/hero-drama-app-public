import 'package:shared_preferences/shared_preferences.dart';

/// A trial window kept on this device.
///
/// It records when the trial was started and how long it lasts. It does NOT
/// grant store entitlements: subscription state still comes from the store
/// through the existing purchase flow. The screen that uses this says so.
class TrialState {
  const TrialState({this.startedAt, this.days = defaultDays});

  static const int defaultDays = 7;

  final DateTime? startedAt;
  final int days;

  bool get started => startedAt != null;

  DateTime? get endsAt =>
      startedAt == null ? null : startedAt!.add(Duration(days: days));

  bool activeAt(DateTime now) {
    final end = endsAt;
    return end != null && now.isBefore(end);
  }

  /// Whole days left, rounded up, 0 once the window is over.
  int daysLeftAt(DateTime now) {
    final end = endsAt;
    if (end == null) return 0;
    final left = end.difference(now);
    if (left.isNegative || left == Duration.zero) return 0;
    return (left.inMinutes / (60 * 24)).ceil();
  }
}

class TrialService {
  static const String _kStart = 'trial_start_v1';
  static const String _kDays = 'trial_days_v1';

  Future<TrialState> read() async {
    try {
      final p = await SharedPreferences.getInstance();
      final ms = p.getInt(_kStart);
      final days = p.getInt(_kDays) ?? TrialState.defaultDays;
      return TrialState(
          startedAt: ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms),
          days: days);
    } catch (_) {
      return const TrialState();
    }
  }

  /// Starts (or restarts) the window. Keeps the first start if one exists, so
  /// tapping twice cannot extend the trial.
  Future<TrialState> start({int days = TrialState.defaultDays, DateTime? now}) async {
    final current = await read();
    if (current.started) return current;
    final start = now ?? DateTime.now();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_kStart, start.millisecondsSinceEpoch);
      await p.setInt(_kDays, days);
    } catch (_) {}
    return TrialState(startedAt: start, days: days);
  }

  Future<void> clear() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_kStart);
      await p.remove(_kDays);
    } catch (_) {}
  }
}
