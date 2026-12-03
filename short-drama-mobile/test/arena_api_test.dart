import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/arena/arena_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('arena standing comes through the API layer in server shape (offline)', () async {
    SharedPreferences.setMockInitialValues({});
    await MockApi.instance.ensureLoaded();
    final r = MockApi.instance.respond('GET', '/arena/standing', {'tab': 'weekly', 'meLevel': 5, 'meWatching': 900, 'meCountry': 'EG'});
    final d = r!['data'] as Map;
    expect((d['top'] as List).length, 61);
    expect((d['me'] as Map)['isMe'], true);
    expect(d['myRank'], 1);
    final repo = ApiArenaRepository();
    final st = await repo.standing(ArenaTab.weekly);
    expect(st.total, greaterThan(50));
  });
}
