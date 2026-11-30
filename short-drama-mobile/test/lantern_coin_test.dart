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
}
