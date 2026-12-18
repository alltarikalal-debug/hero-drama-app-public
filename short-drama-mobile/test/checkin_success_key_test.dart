// The daily check-in is the one claim path that never says whether it paid.
//
// Every other claim route in the offline library answers with "success": true
// when it credited coins. /rewards/checkin answers with coins, balance and
// streak and nothing else, so DramaService.claimDailyCheckin - which reads
// data['success'] - reports a successful null on a check-in that did pay. The
// wallet moves and the screen is told nothing was paid, which is the difference
// between "you earned 10 coins" and "already claimed".

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/drama/drama_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
  });

  test('a paid check-in reports the coins it paid', () async {
    final service = DramaService.instance;
    final before = (await service.fetchCoinBalance()).requireValue;

    final paid = await service.claimDailyCheckin();

    final after = (await service.fetchCoinBalance()).requireValue;
    expect(after, greaterThan(before), reason: 'the wallet did not move');
    expect(paid.valueOrNull, isNotNull,
        reason: 'the check-in paid but the caller was told nothing was paid');
    expect(paid.valueOrNull, after - before,
        reason: 'the reported coins do not match what the wallet gained');
  });

  test('a second check-in on the same day reports nothing', () async {
    final service = DramaService.instance;
    await service.claimDailyCheckin();
    final afterFirst = (await service.fetchCoinBalance()).requireValue;

    final second = await service.claimDailyCheckin();

    expect((await service.fetchCoinBalance()).requireValue, afterFirst,
        reason: 'a second check-in paid again');
    expect(second.valueOrNull, isNull,
        reason: 'a refused check-in must not look like a paid one');
  });
}
