import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/services/stamps.dart';

void main() {
  test('stamps come from real counters; none at the start', () {
    final s0 = computeStamps(const StampInput(episodes: 0, streak: 0, level: 1, visits: 0, accessoryXp: 0, seriesFinished: 0));
    expect(starsFor(s0), 0);
    final s = computeStamps(const StampInput(episodes: 12, streak: 3, level: 5, visits: 10, accessoryXp: 5, seriesFinished: 0));
    expect(s.firstWhere((e) => e.id == 'ten').earned, isTrue);
    expect(s.firstWhere((e) => e.id == 'fifty').earned, isFalse);
    expect(s.firstWhere((e) => e.id == 'streak3').earned, isTrue);
    expect(s.firstWhere((e) => e.id == 'streak7').earned, isFalse);
    expect(s.firstWhere((e) => e.id == 'finisher').earned, isFalse);
    expect(starsFor(s), 6);
  });
}
