import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/api/mock_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('offline mock inbox has an image notification with a target', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final items = (m.respond('GET', '/notifications', {})!['data']['items'] as List);
    final withImage = items.where((e) => (e['imageUrl'] ?? '').toString().isNotEmpty).toList();
    expect(withImage, isNotEmpty);
    expect(withImage.first['payload']['deepLink'], isNotEmpty);
  });

}
