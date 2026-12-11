import 'package:drama_now/services/engagement.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  watcherTests();
  test('peak hour doubles points, daily cap holds', () {
    final d = DateTime(2026, 11, 30);
    final h = peakHourFor(d);
    expect(h, inInclusiveRange(19, 22));
    expect(pointsMultiplier(DateTime(2026, 11, 30, h)), 2.0);
    expect(pointsMultiplier(DateTime(2026, 11, 30, h == 19 ? 20 : 19)), 1.0);
    expect(watchPoints(10, DateTime(2026, 11, 30, h)), 40);
    expect(watchPoints(10, DateTime(2026, 11, 30, 12)), 20);
    expect(watchPoints(100, DateTime(2026, 11, 30, 12), alreadyToday: 190), 10);
    expect(watchPoints(100, DateTime(2026, 11, 30, 12), alreadyToday: 200), 0);
    expect(peakHourFor(d, override: 21), 21);
  });
  test('surprise box is deterministic', () {
    final a = surpriseBox('s1');
    final b = surpriseBox('s1');
    expect(a.kind, b.kind);
    expect(a.amount, b.amount);
    expect(a.amount, greaterThan(0));
    expect(a.kind, "xp");
  });
  test('fortune is stable per day and picks a listed series', () {
    final d = DateTime(2026, 11, 30);
    final f1 = fortuneFor(d, ['a', 'b', 'c']);
    final f2 = fortuneFor(d, ['a', 'b', 'c']);
    expect(f1.text, f2.text);
    expect(['a', 'b', 'c'], contains(f1.seriesId));
    expect(fortuneFor(d, []).seriesId, isNull);
  });
  test('quest genre rotates weekly', () {
    final g = ['古装', '爱情', '复仇'];
    expect(questGenre(DateTime(2026, 1, 3), g), '古装');
    expect(questGenre(DateTime(2026, 1, 10), g), '爱情');
    expect(const Quest('古装', 3).done, isTrue);
    expect(const Quest('古装', 2).done, isFalse);
  });
  test('quiz matches the most voted character', () {
    expect(quizResult(['fengyu', 'huoling', 'fengyu', 'xuelian', 'fengyu']), 'fengyu');
    expect(quizResult(['jinlei', 'huoling']), 'jinlei');
    expect(kQuizQuestions.length, 5);
    for (final q in kQuizQuestions) {
      expect(q.$2.length, 5);
    }
  });
  test('danmaku stays sparse', () {
    expect(canShowDanmaku(0), isTrue);
    expect(canShowDanmaku(1), isTrue);
    expect(canShowDanmaku(2), isFalse);
    expect(kDanmakuPresets.length, greaterThan(5));
  });
}

void watcherTests() {
  test('watcher moment fires once per configured second', () {
    final fired = <int>{};
    expect(watcherMomentReached(5, [20, 60], fired), false);
    expect(watcherMomentReached(21, [20, 60], fired), true);
    expect(watcherMomentReached(25, [20, 60], fired), false);
    expect(watcherMomentReached(61, [20, 60], fired), true);
    expect(watcherMomentReached(5, [], <int>{}), false);
  });
}
