import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('bubble payout lands on the shared ledger once per bubble id', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final before = (m.respond('GET', '/rewards/balance', {}) ??
        m.respond('GET', '/rewards', {}))!['data'];
    final b0 = (before['balance'] ?? before['coinBalance'] ?? 0) as num;
    final r1 = m.respond('POST', '/rewards/bubble', {},
        {'sourceId': 'b1', 'points': 100})!['data'];
    expect(r1['success'], true);
    expect(r1['coins'], 100);
    expect((r1['balance'] as num) - b0, 100);
    final r2 = m.respond('POST', '/rewards/bubble', {},
        {'sourceId': 'b1', 'points': 100})!['data'];
    expect(r2['duplicate'], true);
    expect(r2['coins'], 0);
    expect(r2['balance'], r1['balance']);
  });
}
