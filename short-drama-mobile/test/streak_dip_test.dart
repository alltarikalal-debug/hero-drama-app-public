import 'package:drama_now/services/checkin_streak.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('streak dips by 2 per missed day, never below 0', () {
    expect(nextStreak('2026-05-01', 10, DateTime(2026, 5, 2)), 11);
    expect(nextStreak('2026-05-01', 10, DateTime(2026, 5, 4)), 7);
    expect(liveStreak('2026-05-01', 10, DateTime(2026, 5, 4)), 6);
    expect(liveStreak('2026-05-01', 3, DateTime(2026, 5, 20)), 0);
    expect(nextStreak('2026-05-01', 3, DateTime(2026, 5, 20)), 1);
  });
}
