// The card tells the player the true reason nothing was paid.
//
// Run 47954207055: the first game on a fresh install scored 0 and the card said
// "Daily coin cap reached. Your score is saved." The cap was untouched at 0 of
// 120. The zero grant had one cause - 0 points is not worth a coin - and the
// message was chosen from whether the score was plausible, not from why the
// grant was zero, so every below-one-coin round was blamed on the cap.
import 'package:drama_now/services/snake/snake_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a score worth no coin is not blamed on the daily cap', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final r = await SnakeRepository.instance.payLocally('snake', 0, 4000);
    expect(r.coins, 0);
    expect(r.message, isNot(contains('cap')),
        reason: 'nothing was paid because 0 points is worth no coin and the cap '
            'was untouched, so the card must not say the cap was reached: '
            '${r.message}');
    expect(r.message, contains('points earn 1 coin'));
  });

  test('a used-up cap still says the cap', () async {
    final day = DateTime.now().toIso8601String().substring(0, 10);
    SharedPreferences.setMockInitialValues(
        <String, Object>{'ledger_earned_snake_$day': 120});
    final r = await SnakeRepository.instance.payLocally('snake', 150, 60000);
    expect(r.coins, 0);
    expect(r.message, contains('Daily coin cap reached'));
  });
}
