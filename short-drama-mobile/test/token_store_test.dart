// INST-8: TokenStore contract, driven through the real
// FlutterSecureStorage code path with the package's own in-memory test
// platform (FlutterSecureStorage.setMockInitialValues). No production seam
// is needed: TokenStore's const FlutterSecureStorage() talks to whatever
// platform instance is installed, so these tests exercise the shipping
// implementation, not a copy of it.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/api/token_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const accessKey = 'api_access_token';
  const refreshKey = 'api_refresh_token';
  const webUserIdKey = 'api_web_user_id';
  const prevWebUserIdKey = 'api_prev_web_user_id';
  const pendingGuestAccessKey = 'api_pending_relink_guest_access_token';
  const pendingGuestRefreshKey = 'api_pending_relink_guest_refresh_token';

  // Reads a key straight from the secure-storage backend, bypassing
  // TokenStore's in-memory fields, so a test can tell "the field is set"
  // apart from "the value was really persisted".
  Future<String?> backend(String key) =>
      const FlutterSecureStorage().read(key: key);

  Future<void> reset() async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    // Drop the singleton's cached fields so each test starts from a clean
    // read of the (empty) backend.
    await TokenStore.instance.load();
    expect(TokenStore.instance.accessToken, isNull);
    expect(TokenStore.instance.refreshToken, isNull);
    expect(TokenStore.instance.webUserId, isNull);
  }

  group('TokenStore session', () {
    test('load() reads the three stored keys into the getters', () async {
      await reset();
      FlutterSecureStorage.setMockInitialValues(<String, String>{
        accessKey: 'acc-1',
        refreshKey: 'ref-1',
        webUserIdKey: 'user-1',
      });

      await TokenStore.instance.load();

      expect(TokenStore.instance.accessToken, 'acc-1');
      expect(TokenStore.instance.refreshToken, 'ref-1');
      expect(TokenStore.instance.webUserId, 'user-1');
    });

    test('load() on an empty backend leaves every field null', () async {
      await reset();
      await TokenStore.instance.load();
      expect(TokenStore.instance.accessToken, isNull);
      expect(TokenStore.instance.refreshToken, isNull);
      expect(TokenStore.instance.webUserId, isNull);
    });

    test('save() writes all three keys to the backend and sets the getters',
        () async {
      await reset();

      await TokenStore.instance.save(
        accessToken: 'acc-2',
        refreshToken: 'ref-2',
        webUserId: 'user-2',
      );

      expect(TokenStore.instance.accessToken, 'acc-2');
      expect(TokenStore.instance.refreshToken, 'ref-2');
      expect(TokenStore.instance.webUserId, 'user-2');
      expect(await backend(accessKey), 'acc-2');
      expect(await backend(refreshKey), 'ref-2');
      expect(await backend(webUserIdKey), 'user-2');
    });

    test('a saved session survives a fresh load from the backend', () async {
      await reset();
      await TokenStore.instance.save(
        accessToken: 'acc-3',
        refreshToken: 'ref-3',
        webUserId: 'user-3',
      );

      await TokenStore.instance.load();

      expect(TokenStore.instance.accessToken, 'acc-3');
      expect(TokenStore.instance.refreshToken, 'ref-3');
      expect(TokenStore.instance.webUserId, 'user-3');
    });

    test('clear() wipes the session and remembers the previous web user id',
        () async {
      await reset();
      await TokenStore.instance.save(
        accessToken: 'acc-4',
        refreshToken: 'ref-4',
        webUserId: 'user-4',
      );

      await TokenStore.instance.clear();

      expect(TokenStore.instance.accessToken, isNull);
      expect(TokenStore.instance.refreshToken, isNull);
      expect(TokenStore.instance.webUserId, isNull);
      expect(await backend(accessKey), isNull);
      expect(await backend(refreshKey), isNull);
      expect(await backend(webUserIdKey), isNull);
      expect(await backend(prevWebUserIdKey), 'user-4');
    });

    test('clear() with no session writes no previous web user id', () async {
      await reset();
      await TokenStore.instance.clear();
      expect(await backend(prevWebUserIdKey), isNull);
    });
  });

  group('TokenStore relink bookkeeping', () {
    test('the previous web user id is consumed exactly once', () async {
      await reset();
      await TokenStore.instance.save(
        accessToken: 'acc-5',
        refreshToken: 'ref-5',
        webUserId: 'user-5',
      );
      await TokenStore.instance.clear();

      expect(await TokenStore.instance.consumePendingRelinkFromUserId(),
          'user-5');
      expect(await TokenStore.instance.consumePendingRelinkFromUserId(), isNull);
      expect(await backend(prevWebUserIdKey), isNull);
    });

    test('consume returns null when nothing was remembered', () async {
      await reset();
      expect(await TokenStore.instance.consumePendingRelinkFromUserId(), isNull);
    });

    test('setPendingRelinkFromUserId writes, and empty or null deletes',
        () async {
      await reset();

      await TokenStore.instance.setPendingRelinkFromUserId('user-6');
      expect(await backend(prevWebUserIdKey), 'user-6');

      await TokenStore.instance.setPendingRelinkFromUserId('');
      expect(await backend(prevWebUserIdKey), isNull);

      await TokenStore.instance.setPendingRelinkFromUserId('user-7');
      await TokenStore.instance.setPendingRelinkFromUserId(null);
      expect(await backend(prevWebUserIdKey), isNull);
    });

    test('guest relink proof tokens are stored and consumed once', () async {
      await reset();

      await TokenStore.instance.setPendingRelinkGuestProof(
        accessToken: 'guest-acc',
        refreshToken: 'guest-ref',
      );
      expect(await backend(pendingGuestAccessKey), 'guest-acc');
      expect(await backend(pendingGuestRefreshKey), 'guest-ref');

      expect(await TokenStore.instance.consumePendingRelinkGuestAccessToken(),
          'guest-acc');
      expect(
          await TokenStore.instance.consumePendingRelinkGuestAccessToken(), isNull);
      expect(await TokenStore.instance.consumePendingRelinkGuestRefreshToken(),
          'guest-ref');
      expect(await TokenStore.instance.consumePendingRelinkGuestRefreshToken(),
          isNull);
    });

    test('guest proof with empty or null values deletes the stored tokens',
        () async {
      await reset();
      await TokenStore.instance.setPendingRelinkGuestProof(
        accessToken: 'guest-acc-2',
        refreshToken: 'guest-ref-2',
      );

      await TokenStore.instance.setPendingRelinkGuestProof(
        accessToken: '',
        refreshToken: null,
      );

      expect(await backend(pendingGuestAccessKey), isNull);
      expect(await backend(pendingGuestRefreshKey), isNull);
    });

    test('load(baseUrl:) keeps the session when the server is the same',
        () async {
      await reset();
      await TokenStore.instance.save(
          accessToken: 'a1', refreshToken: 'r1', webUserId: 'u1');

      await TokenStore.instance.load(baseUrl: 'https://api.example.com');
      await TokenStore.instance.load(baseUrl: 'https://api.example.com');

      expect(TokenStore.instance.accessToken, 'a1');
      expect(await backend(accessKey), 'a1');
    });

    test('load(baseUrl:) drops every stored credential when the server changed',
        () async {
      await reset();
      await TokenStore.instance.load(baseUrl: 'https://old.example.com');
      await TokenStore.instance.save(
          accessToken: 'a1', refreshToken: 'r1', webUserId: 'u1');
      await TokenStore.instance
          .setPendingRelinkGuestProof(accessToken: 'ga', refreshToken: 'gr');
      await TokenStore.instance.setPendingRelinkFromUserId('u0');

      await TokenStore.instance.load(baseUrl: 'https://new.example.com');

      expect(TokenStore.instance.accessToken, isNull);
      expect(TokenStore.instance.refreshToken, isNull);
      expect(TokenStore.instance.webUserId, isNull);
      expect(await backend(accessKey), isNull);
      expect(await backend(refreshKey), isNull);
      expect(await backend(webUserIdKey), isNull);
      expect(await backend(prevWebUserIdKey), isNull);
      expect(await backend(pendingGuestAccessKey), isNull);
      expect(await backend(pendingGuestRefreshKey), isNull);
    });
  });

  group('TokenStore mock credentials', () {
    test('only the bundled mock literals are flagged', () {
      expect(TokenStore.isMockCredential('mock-access'), isTrue);
      expect(TokenStore.isMockCredential('mock-refresh'), isTrue);
      expect(TokenStore.isMockCredential('eyJhbGciOiJIUzI1NiJ9.real.sig'),
          isFalse);
      expect(TokenStore.isMockCredential(''), isFalse);
      expect(TokenStore.isMockCredential(null), isFalse);
      expect(TokenStore.isMockCredential('mock-access '), isFalse);
    });
  });
}
