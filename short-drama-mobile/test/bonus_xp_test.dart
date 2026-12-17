import 'package:drama_now/services/level_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('bonus xp is capped per day and counted in the level', () async {
    SharedPreferences.setMockInitialValues({});
    final s = LevelService();
    final d = DateTime(2026, 5, 1);
    expect(await s.recordBonusXp(25, now: d), 25);
    expect(await s.recordBonusXp(25, now: d), 15); // cap 40
    expect(await s.recordBonusXp(25, now: d), 0);
    expect(await s.recordBonusXp(25, now: DateTime(2026, 5, 2)), 25);
    final b = await s.current();
    expect(b.watching, 65);
  });
}
