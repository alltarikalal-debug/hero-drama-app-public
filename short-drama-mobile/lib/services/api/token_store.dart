import 'package:flutter/foundation.dart'
    show kIsWeb, visibleForTesting, debugPrint;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists web API JWT pair and Prisma user id.
class TokenStore {
  TokenStore._();
  static final TokenStore instance = TokenStore._();

  static const _accessKey = 'api_access_token';
  static const _refreshKey = 'api_refresh_token';
  static const _webUserIdKey = 'api_web_user_id';
  static const _prevWebUserIdKey = 'api_prev_web_user_id';
  static const _pendingRelinkGuestAccessKey =
      'api_pending_relink_guest_access_token';
  static const _pendingRelinkGuestRefreshKey =
      'api_pending_relink_guest_refresh_token';

  /// Which server issued the stored session. A token minted by server A is
  /// meaningless to server B (different signing key, different user table), so
  /// a build that points somewhere new must not start life holding the old
  /// server's credentials and then fail every request with 401.
  static const _baseUrlKey = 'api_base_url_owner';

  /// Set when this install has seen Firebase refuse to sign anyone in.
  ///
  /// The shipped build's key is denied by Identity Toolkit (403 on every
  /// endpoint, recaptchaParams included), so the Google and Apple buttons can
  /// only produce an error. Remembering the refusal is what lets the sign-in
  /// screens stop offering them, across a restart, without guessing. Cleared
  /// again the moment a Firebase sign-in succeeds.
  static const _firebaseRefusedKey = 'auth_firebase_refused';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  /// Where the token pair is kept.
  ///
  /// On the web it goes to shared_preferences, which is localStorage in a
  /// browser, because that is where the record that DOES survive a document
  /// load already lives: the onboarding flag. The web build was losing its
  /// session on every reload while keeping that flag, which is what a
  /// secure-storage write that does not come back looks like - and a session
  /// is the same kind of record as the flag, so it is kept in the same place.
  /// Native builds keep secure storage: there the platform keystore is the
  /// right store, and this changes nothing for them.
  ///
  /// Tests set this directly; kIsWeb is false under flutter test.
  static bool usePreferences = kIsWeb;

  Future<String?> _read({required String key}) async {
    if (usePreferences) {
      final p = await SharedPreferences.getInstance();
      return p.getString(key);
    }
    return _storage.read(key: key);
  }

  Future<void> _write({required String key, required String value}) async {
    if (usePreferences) {
      final p = await SharedPreferences.getInstance();
      await p.setString(key, value);
      return;
    }
    await _storage.write(key: key, value: value);
  }

  Future<void> _delete({required String key}) async {
    if (usePreferences) {
      final p = await SharedPreferences.getInstance();
      await p.remove(key);
      return;
    }
    await _storage.delete(key: key);
  }

  String? _accessToken;
  String? _refreshToken;
  String? _webUserId;

  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;
  String? get webUserId => _webUserId;

  /// True when [token] is one of the bundled offline library's literal
  /// credentials (assets/mock/auth.json: "mock-access" / "mock-refresh").
  /// Only the on-device mock transport ever mints those values — a real
  /// backend never issues them — so a response carrying one was answered
  /// by the mock layer, and its token pair must never overwrite a real
  /// session's stored credentials (F1 fix: R15-C2).
  static bool isMockCredential(String? token) =>
      token == 'mock-access' || token == 'mock-refresh';

  /// Test seam: forget the in-memory copy so the next [load] has to come from
  /// the store. That is what a document reload does, and without it a test can
  /// only prove the write or the read, never that a reload keeps the session.
  @visibleForTesting
  void debugForgetInMemory() {
    _accessToken = null;
    _refreshToken = null;
    _webUserId = null;
  }

  /// Loads the stored session.
  ///
  /// [baseUrl] is the address this build talks to. When it differs from the
  /// address that stored the session, the stored session is dropped before
  /// anything reads it: the old tokens cannot work here, and half a session is
  /// worse than none. Omitting [baseUrl] keeps the old behaviour (used by
  /// tests that do not care which server is configured).
  Future<void> load({String? baseUrl}) async {
    if (baseUrl != null) {
      final current = baseUrl.trim().isEmpty ? 'offline' : baseUrl.trim();
      final owner = await _read(key: _baseUrlKey);
      if (owner != null && owner != current) {
        await _forgetForNewServer();
      }
      if (owner != current) {
        await _write(key: _baseUrlKey, value: current);
      }
    }
    _accessToken = await _read(key: _accessKey);
    _refreshToken = await _read(key: _refreshKey);
    _webUserId = await _read(key: _webUserIdKey);
    _firebaseRefused = (await _read(key: _firebaseRefusedKey)) == '1';
  }

  /// True once this install has seen Firebase refuse a sign-in.
  bool get firebaseRefused => _firebaseRefused;
  bool _firebaseRefused = false;

  /// Test seam: set the flag in memory, with no storage behind it.
  @visibleForTesting
  void setFirebaseRefusedForTest(bool refused) => _firebaseRefused = refused;

  Future<void> setFirebaseRefused(bool refused) async {
    if (_firebaseRefused == refused) return;
    _firebaseRefused = refused;
    if (refused) {
      await _write(key: _firebaseRefusedKey, value: '1');
    } else {
      await _delete(key: _firebaseRefusedKey);
    }
  }

  Future<void> save({
    required String accessToken,
    required String refreshToken,
    required String webUserId,
  }) async {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    _webUserId = webUserId;
    await Future.wait([
      _write(key: _accessKey, value: accessToken),
      _write(key: _refreshKey, value: refreshToken),
      _write(key: _webUserIdKey, value: webUserId),
    ]);
  }

  /// Drops every stored credential after the base URL changed.
  ///
  /// This is deliberately not [clear]: clear() remembers the old web user id
  /// so a Firebase re-exchange can relink a guest account. That id belongs to
  /// the previous server, so carrying it across would relink a guest that does
  /// not exist on this one.
  Future<void> _forgetForNewServer() async {
    _accessToken = null;
    _refreshToken = null;
    _webUserId = null;
    await Future.wait([
      _delete(key: _accessKey),
      _delete(key: _refreshKey),
      _delete(key: _webUserIdKey),
      _delete(key: _prevWebUserIdKey),
      _delete(key: _pendingRelinkGuestAccessKey),
      _delete(key: _pendingRelinkGuestRefreshKey),
    ]);
    debugPrint('[TokenStore] base URL changed — stored session dropped');
  }

  Future<void> clear() async {
    final previous = _webUserId;
    _accessToken = null;
    _refreshToken = null;
    _webUserId = null;
    await Future.wait([
      _delete(key: _accessKey),
      _delete(key: _refreshKey),
      _delete(key: _webUserIdKey),
    ]);
    if (previous != null && previous.isNotEmpty) {
      await _write(key: _prevWebUserIdKey, value: previous);
    }
  }

  /// Guest web user id pending relink after Firebase UID change.
  Future<String?> consumePendingRelinkFromUserId() async {
    final id = await _read(key: _prevWebUserIdKey);
    if (id != null) {
      await _delete(key: _prevWebUserIdKey);
    }
    return id;
  }

  /// FIX-2 V5: guest session tokens captured at the moment the guest
  /// identity is remembered for relink, so the backend relink call can
  /// prove ownership of the guest account. Persisted (secure storage)
  /// because the token exchange overwrites the live session tokens and
  /// the relink may happen on a later exchange.
  Future<void> setPendingRelinkGuestProof({
    String? accessToken,
    String? refreshToken,
  }) async {
    await Future.wait([
      if (accessToken != null && accessToken.isNotEmpty)
        _write(key: _pendingRelinkGuestAccessKey, value: accessToken)
      else
        _delete(key: _pendingRelinkGuestAccessKey),
      if (refreshToken != null && refreshToken.isNotEmpty)
        _write(key: _pendingRelinkGuestRefreshKey, value: refreshToken)
      else
        _delete(key: _pendingRelinkGuestRefreshKey),
    ]);
  }

  Future<String?> consumePendingRelinkGuestAccessToken() async {
    final v = await _read(key: _pendingRelinkGuestAccessKey);
    if (v != null) await _delete(key: _pendingRelinkGuestAccessKey);
    return v;
  }

  Future<String?> consumePendingRelinkGuestRefreshToken() async {
    final v = await _read(key: _pendingRelinkGuestRefreshKey);
    if (v != null) await _delete(key: _pendingRelinkGuestRefreshKey);
    return v;
  }

  Future<void> setPendingRelinkFromUserId(String? userId) async {
    if (userId == null || userId.isEmpty) {
      await _delete(key: _prevWebUserIdKey);
      return;
    }
    await _write(key: _prevWebUserIdKey, value: userId);
  }
}
