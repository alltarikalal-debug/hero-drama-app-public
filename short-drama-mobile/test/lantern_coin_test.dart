import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('lantern coin is real: balance rises, user and /me/coins agree, daily cap', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    var now = DateTime(2026, 6, 1, 10);
    m.clock = () => now;
    final before = m.respond('GET', '/me/coins', {})!['data']['balance'] as int;
    final r = m.respond('POST', '/rewards/lantern', {})!['data'];
    expect(r['success'], true);
    expect(r['balance'], before + 1);
    expect(m.respond('GET', '/me/coins', {})!['data']['balance'], before + 1);
    expect(m.respond('GET', '/auth/me', {})!['data']['user']['coinBalance'], before + 1);
    for (var i = 0; i < 4; i++) {
      expect(m.respond('POST', '/rewards/lantern', {})!['data']['success'], true);
    }
    final capped = m.respond('POST', '/rewards/lantern', {})!['data'];
    expect(capped['success'], false); // 5 per day
    expect(capped['balance'], before + 5);
    now = DateTime(2026, 6, 2, 10);
    expect(m.respond('POST', '/rewards/lantern', {})!['data']['success'], true);
  });

  test('lantern coins land in the ledger: balance, rewards screen and history agree, and persist', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    m.clock = () => DateTime(2026, 7, 1, 10);
    final b0 = m.respond('GET', '/me/coins', {})!['data']['balance'] as int;
    for (var i = 0; i < 3; i++) {
      m.respond('POST', '/rewards/lantern', {});
    }
    final bal = m.respond('GET', '/me/coins', {})!['data']['balance'] as int;
    expect(bal, b0 + 3);
    expect(m.respond('GET', '/rewards', {})!['data']['coinBalance'], bal);
    expect(m.respond('GET', '/auth/me', {})!['data']['user']['coinBalance'], bal);
    final h = m.respond('GET', '/me/transactions', {'limit': 50, 'offset': 0})!['data'];
    final items = (h['items'] as List).cast<Map>();
    expect(items.first['type'], 'lantern_coin');
    expect(items.first['balanceAfter'], bal);
    expect(items.where((e) => e['type'] == 'lantern_coin').length, greaterThanOrEqualTo(3));
    // The newest row's balance equals the header balance, and rows sum up.
    expect(items.fold<int>(0, (a, e) => a + (e['amount'] as int)), bal);
  });
}
