import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/api/mock_api.dart';

/// E3: a rewound device clock must not reopen the per-day dedupes or the
/// daily ceiling. The coin day only ever moves forward.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a rewound clock reopens neither the dedupe nor the day', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    var now = DateTime(2026, 2, 10, 12);
    m.clock = () => now;
    await m.ensureLoaded();

    int bal() =>
        (m.respond('GET', '/me/coins', {})!['data']['balance'] as num).toInt();

    // Day 1: a daily reward pays once, and only once.
    expect(m.creditCoins(source: 'test', sourceId: 'src1', points: 25).granted,
        25);
    expect(m.creditCoins(source: 'test', sourceId: 'src1', points: 25).granted,
        0);
    final day1 = bal();

    // Day 2: the new day pays it again.
    now = DateTime(2026, 2, 11, 12);
    expect(m.creditCoins(source: 'test', sourceId: 'src1', points: 25).granted,
        25);
    final day2 = bal();
    expect(day2, day1 + 25);

    // Rewind to day 1: the day must not move backwards, so the day-2 dedupe
    // still refuses src1, while a fresh source still pays against day 2.
    now = DateTime(2026, 2, 10, 18);
    expect(m.creditCoins(source: 'test', sourceId: 'src1', points: 25).granted,
        0,
        reason: 'clock rewind reopened the per-day dedupe');
    expect(m.creditCoins(source: 'test', sourceId: 'src2', points: 25).granted,
        25);
    expect(bal(), day2 + 25);

    // A jump a week ahead and back still grants nothing twice.
    now = DateTime(2026, 2, 20, 9);
    expect(m.creditCoins(source: 'test', sourceId: 'src1', points: 25).granted,
        25);
    final day3 = bal();
    now = DateTime(2026, 2, 11, 20);
    expect(m.creditCoins(source: 'test', sourceId: 'src1', points: 25).granted,
        0,
        reason: 'clock rewind after a jump reopened the day');
    expect(bal(), day3);

    m.clock = DateTime.now;
  });
}
