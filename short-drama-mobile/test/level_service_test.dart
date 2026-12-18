import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/services/level_service.dart';

void main() {
  test('level grows with xp and breakdown sums', () {
    final s = LevelService();
    final a = s.compute();
    expect(a.level, 1);
    final b = s.compute(coinsSpent: 1000, episodesWatched: 50, accessoryGiftValue: 500);
    expect(b.total, b.purchases + b.accessories + b.watching);
    expect(b.level, greaterThan(1));
  });
}
