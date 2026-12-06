import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/level_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('visit streak: same day once, next day +1, a missed day resets', () async {
    SharedPreferences.setMockInitialValues({});
    final s = LevelService();
    final d1 = DateTime(2026, 11, 1, 9);
    expect(await s.recordVisit(d1), (1, 1));
    expect(await s.recordVisit(d1.add(const Duration(hours: 5))), (1, 1));
    expect(await s.recordVisit(DateTime(2026, 11, 2, 9)), (2, 2));
    expect(await s.recordVisit(DateTime(2026, 11, 5, 9)), (3, 1));
  });
  test('watching an episode adds XP', () async {
    SharedPreferences.setMockInitialValues({});
    final s = LevelService();
    final before = (await s.current()).total;
    await s.recordEpisodeWatched();
    expect((await s.current()).total, greaterThan(before));
  });
}
