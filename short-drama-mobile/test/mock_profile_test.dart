import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/guest_profile_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Edit profile offline: PATCH /auth/me returns a user and persists name + avatar', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final r = m.respond('PATCH', '/auth/me',
        {}, {'name': 'Hero Fan', 'image': GuestProfileStore.avatarAssetPaths.first});
    expect(r, isNotNull, reason: 'used to be null -> red error toast');
    final u = r!['data']['user'];
    expect(u['displayName'], 'Hero Fan');
    expect(u['photoUrl'], GuestProfileStore.avatarAssetPaths.first);
    final me = m.respond('GET', '/auth/me', {})!['data']['user'];
    expect(me['displayName'], 'Hero Fan');
  });
  test('avatar choices are Hero cast art and the Hero logo only', () {
    for (final p in GuestProfileStore.avatarAssetPaths) {
      expect(p.startsWith('assets/characters/') || p == 'assets/images/hero_logo.png', isTrue);
    }
  });
}
