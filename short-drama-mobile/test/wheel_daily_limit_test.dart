import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Owner report 4: the wheel let him spin more than three times in one day, and
/// the balance moved before the wheel stopped on the prize.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('three spins a day and the prize lands when the wheel stops', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();

    int bal() =>
        (m.respond('GET', '/me/coins', {})!['data']['balance'] as num).toInt();
    Map post(String p) => m.respond('POST', p, {})!['data'] as Map;

    // Three spins, each one paid out only when it settles.
    var paid = 0;
    for (var i = 1; i <= 3; i++) {
      final before = bal();
      final spin = post('/rewards/wheel/spin');
      expect(spin['success'], isTrue, reason: 'spin $i of the day is allowed');
      expect(spin['spinsLeft'], 3 - i);
      expect(bal(), before,
          reason: 'the prize is not in the balance while the wheel is turning');
      final settle = post('/rewards/wheel/settle');
      expect(settle['success'], isTrue);
      expect(settle['coins'], lessThanOrEqualTo(spin['coins'] as int));
      expect(bal(), before + (settle['coins'] as int),
          reason: 'the prize lands on settle, which the wheel calls when it '
              'stops on the segment');
      paid += settle['coins'] as int;
    }
    expect(paid, greaterThanOrEqualTo(0));

    // The fourth spin of the day is refused, and nothing is charged for it.
    final beforeFourth = bal();
    final fourth = post('/rewards/wheel/spin');
    expect(fourth['success'], isFalse,
        reason: 'three a day is the whole allowance');
    expect(fourth['code'], 'DAILY_LIMIT_REACHED');
    expect(fourth['spinsLeft'], 0);
    expect(bal(), beforeFourth,
        reason: 'no extra spin is bought past the daily limit');
    // And settling again pays nothing.
    expect(post('/rewards/wheel/settle')['coins'], 0);
    expect(bal(), beforeFourth);
  });
}
