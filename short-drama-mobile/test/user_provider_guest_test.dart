// The guest profile: a server guest has NO Firebase user.
//
// The owner reported on 2026-12-19 that his coin balance reads zero. The ledger
// is healthy; the phone is the problem. Firebase anonymous sign-in is refused
// ("Permission denied on the service"), the app falls back to our own guest
// route, and from then on UserProvider only loaded a profile when Firebase had
// a user. It never did, so `user` stayed null for the whole session and every
// balance that reads it rendered 0 (`user?.coinBalance ?? 0`).
//
// These three cases are the difference between fixing that for one launch and
// fixing it: with a stored session the profile loads, without one it stays
// empty (a build that has never signed in must not invent a user), and a credit
// moves the provider's balance with no Firebase user in sight.
//
// The bundled offline mock answers /auth/me here, exactly as it does in
// auth_session_restore_test.dart, so this file needs no server and no network.
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/api/token_store.dart';
import 'package:drama_now/services/auth/auth_service.dart';
import 'package:drama_now/services/firebase/remote_config_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // The bundled library answers /auth/me. A build that names a server no
    // longer falls back to it, so the test opts in the way a QA build does.
    RemoteConfigService.offlineBundleOverride = true;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  tearDownAll(() {
    RemoteConfigService.offlineBundleOverride = null;
  });

  Future<void> seedSession({String? refresh}) async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{
      if (refresh != null) 'api_refresh_token': refresh,
      if (refresh != null) 'api_access_token': 'acc-guest',
      if (refresh != null) 'api_web_user_id': 'user-guest',
    });
    await TokenStore.instance.load();
  }

  // The provider starts loading in its constructor and keeps the future to
  // itself, so the test drains the queue until it settles instead of guessing a
  // duration.
  Future<UserProvider> settle() async {
    final p = UserProvider();
    for (var i = 0; i < 400 && p.isLoading; i++) {
      await pumpEventQueue(times: 1);
    }
    return p;
  }

  int mockMeBalance() {
    final body = MockApi.instance.respond('GET', '/auth/me', const {});
    final user = (body!['data'] as Map)['user'] as Map;
    return (user['coinBalance'] as num).toInt();
  }

  test('a guest with a stored session loads the account profile', () async {
    await seedSession(refresh: 'refresh-guest');
    expect(AuthService.instance.hasStoredSession, isTrue,
        reason: 'the fixture has to give the provider a session to load');
    // The premise: there is no Firebase user, which is the whole defect.
    expect(AuthService.instance.currentUser, isNull,
        reason: 'this case is only meaningful for a guest with no Firebase user');

    final provider = await settle();

    expect(provider.user, isNotNull,
        reason: 'a server guest has no Firebase user, and its profile must load '
            'anyway: with a null profile every balance renders 0');
    expect(provider.user!.coinBalance, mockMeBalance(),
        reason: 'the profile must carry the balance /auth/me returns');
    expect(provider.isLoading, isFalse);
  });

  test('a guest with no stored session stays empty', () async {
    await seedSession();

    final provider = await settle();

    expect(provider.user, isNull,
        reason: 'a build that has never signed in must not invent a user');
    expect(provider.isLoading, isFalse);
  });

  test('applyCoinBalance moves the balance with no Firebase user', () async {
    await seedSession(refresh: 'refresh-guest');
    final provider = await settle();
    expect(provider.user, isNotNull);

    var notifications = 0;
    provider.addListener(() => notifications++);

    provider.applyCoinBalance(777);

    expect(provider.user!.coinBalance, 777,
        reason: 'a credit that lands while there is no Firebase user must still '
            'reach the profile, which is what the chip reads');
    expect(notifications, greaterThan(0),
        reason: 'a balance change that does not notify is a chip that never repaints');
  });
}
