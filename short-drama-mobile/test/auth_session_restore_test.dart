// INST-8: AuthService session restore and the explicit login gate.
//
// What these tests pin (fdb27f9):
//   - hasStoredSession is exactly "a non-empty stored refresh token".
//   - restoreSession returns false with no stored session and touches nothing.
//   - restoreSession never wipes a stored session unless the SERVER proved it
//     dead (a 401 at /auth/me AND a client-error rejection of the refresh).
//     The bundled offline mock answers /auth/me, so a stored session restores
//     here; what is pinned is that the attempt never clears the credentials.
//   - signOutToLogin always ends with no local session, even when the
//     server-side revocation fails.
//
// The 401-plus-rejected-refresh branch needs a scriptable HTTP transport.
// ApiClient is a private singleton with no injection point, so that branch is
// not pinned here; it is reported, not faked.

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/api/token_store.dart';
import 'package:drama_now/services/auth/auth_service.dart';
import 'package:drama_now/services/firebase/remote_config_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late bool firebaseReady = false;

  setUpAll(() async {
    // This file walks the bundled library: the restore it pins succeeds because
    // the offline mock answers /auth/me. A build that names a server no longer
    // falls back to the bundle, so the build under test has to opt in, exactly
    // as a QA build does with OFFLINE_BUNDLE=true.
    RemoteConfigService.offlineBundleOverride = true;
    // firebase_core 4.x talks Pigeon; the package's own test helper installs a
    // mock host API so a default app can exist without a platform channel.
    setupFirebaseCoreMocks();
    try {
      await Firebase.initializeApp();
      firebaseReady = true;
    } catch (_) {
      firebaseReady = false;
    }
  });

  tearDownAll(() {
    RemoteConfigService.offlineBundleOverride = null;
  });

  Future<void> resetStore({String? refresh}) async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{
      if (refresh != null) 'api_refresh_token': refresh,
      if (refresh != null) 'api_access_token': 'acc-from-disk',
      if (refresh != null) 'api_web_user_id': 'user-from-disk',
    });
    await TokenStore.instance.load();
  }

  group('hasStoredSession', () {
    test('is true only for a non-empty stored refresh token', () async {
      expect(firebaseReady, isTrue,
          reason: 'Firebase must initialise for AuthService to construct');

      await resetStore();
      expect(AuthService.instance.hasStoredSession, isFalse);

      await resetStore(refresh: 'refresh-1');
      expect(AuthService.instance.hasStoredSession, isTrue);

      await resetStore(refresh: '');
      expect(AuthService.instance.hasStoredSession, isFalse);
    });
  });

  group('restoreSession', () {
    test('with no stored session it returns false and clears nothing',
        () async {
      await resetStore();

      final restored = await AuthService.instance.restoreSession();

      expect(restored, isFalse);
      expect(TokenStore.instance.accessToken, isNull);
      expect(TokenStore.instance.refreshToken, isNull);
      expect(await const FlutterSecureStorage().read(key: 'api_access_token'),
          isNull);
    });

    test('a stored session restores and keeps its tokens', () async {
      await resetStore(refresh: 'refresh-keep');

      // The bundled offline mock answers /auth/me, so the restore succeeds.
      // The point pinned here is the other half: a restore never clears the
      // stored credentials (F1 R9-C1 - clearing needs proof the server
      // rejected the refresh token, which a success is not).
      final restored = await AuthService.instance.restoreSession();

      expect(restored, isTrue);
      expect(TokenStore.instance.refreshToken, 'refresh-keep');
      expect(TokenStore.instance.accessToken, 'acc-from-disk');
      expect(TokenStore.instance.webUserId, 'user-from-disk');
      expect(AuthService.instance.hasStoredSession, isTrue);
      expect(
          await const FlutterSecureStorage().read(key: 'api_refresh_token'),
          'refresh-keep');
    });
  });

  group('signOutToLogin', () {
    test('ends with no local session even when revocation fails', () async {
      await resetStore(refresh: 'refresh-bye');
      expect(AuthService.instance.hasStoredSession, isTrue);

      await AuthService.instance.signOutToLogin();

      expect(TokenStore.instance.accessToken, isNull);
      expect(TokenStore.instance.refreshToken, isNull);
      expect(TokenStore.instance.webUserId, isNull);
      expect(AuthService.instance.hasStoredSession, isFalse);
      expect(await const FlutterSecureStorage().read(key: 'api_access_token'),
          isNull);
    });
  });
}
