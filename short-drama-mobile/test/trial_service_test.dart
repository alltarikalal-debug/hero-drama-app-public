import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/trial_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a started trial counts down and then ends', () async {
    final svc = TrialService();
    final start = DateTime(2026, 12, 1, 2, 0);
    final s = await svc.start(now: start);
    expect(s.started, isTrue);
    expect(s.days, 7);
    expect(s.activeAt(start), isTrue);
    expect(s.daysLeftAt(start), 7);
    expect(s.daysLeftAt(start.add(const Duration(days: 2))), 5);
    expect(s.activeAt(start.add(const Duration(days: 6, hours: 23))), isTrue);
    expect(s.activeAt(start.add(const Duration(days: 8))), isFalse);
    expect(s.daysLeftAt(start.add(const Duration(days: 8))), 0);
  });

  test('starting twice does not extend the window', () async {
    final svc = TrialService();
    await svc.start(now: DateTime(2026, 12, 1, 2));
    final again = await svc.start(now: DateTime(2026, 12, 4, 2));
    expect(again.startedAt, DateTime(2026, 12, 1, 2));
  });

  test('an untouched install has no trial', () async {
    final svc = TrialService();
    final s = await svc.read();
    expect(s.started, isFalse);
    expect(s.activeAt(DateTime(2026, 12, 1)), isFalse);
  });

  test('clear forgets the window', () async {
    final svc = TrialService();
    await svc.start(now: DateTime(2026, 12, 1, 2));
    await svc.clear();
    expect((await svc.read()).started, isFalse);
  });
}
