import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/api/mock_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  accessoryTests();
}

void accessoryTests() {
  test('accessory purchase debits the one real balance, insufficient does not debit', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final b0 = m.respond('GET', '/me/coins', {})!['data']['balance'] as int;
    final ok = m.respond('POST', '/accessories/purchase', {}, {'cost': 20})!['data'];
    expect(ok['success'], true);
    expect(ok['balance'], b0 - 20);
    expect(m.respond('GET', '/me/coins', {})!['data']['balance'], b0 - 20);
    final no = m.respond('POST', '/accessories/purchase', {}, {'cost': 900})!['data'];
    expect(no['success'], false);
    expect(no['code'], 'INSUFFICIENT_COINS');
    expect(m.respond('GET', '/me/coins', {})!['data']['balance'], b0 - 20);
  });
}
