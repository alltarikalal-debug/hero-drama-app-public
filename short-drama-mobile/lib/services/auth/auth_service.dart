import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:drama_now/services/firebase/remote_config_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'package:drama_now/models/user/user_model.dart';
import 'package:drama_now/services/api/api_client.dart';
import 'package:drama_now/services/api/api_exception.dart';
import 'package:drama_now/services/api/token_store.dart';
import 'package:drama_now/services/consent_sync_service.dart';
import 'package:drama_now/services/system/device_id_service.dart';
import 'package:drama_now/qa/qa_boot.dart';
import 'package:drama_now/services/guest_profile_store.dart';
import 'package:drama_now/services/marketing/marketing_analytics_service.dart';
import 'package:drama_now/services/marketing/marketing_funnel_events.dart';
import 'package:drama_now/services/onesignal_service.dart';

/// Firebase Auth + web JWT exchange.
/// Build-time flag for the admin dashboard's live preview only: lets the web
/// build take a local preview session (POST /auth/preview) instead of Firebase.
/// Never set by any shipping build (--dart-define=PREVIEW_AUTH=1 in the preview
/// build only).
const bool kPreviewAuth = bool.fromEnvironment('PREVIEW_AUTH');

class AuthService {
  static final AuthService _instance = AuthService._internal();
  static AuthService get instance => _instance;

  AuthService._internal();

  // Lazy binding: FirebaseAuth.instance is read on first use, not when the
  // singleton is constructed, so touching AuthService (for example
  // hasStoredSession, which only reads TokenStore) never requires Firebase.
  FirebaseAuth? _authInstance;
  FirebaseAuth get _auth => _authInstance ??= FirebaseAuth.instance;

  StreamSubscription<User?>? _authStateSubscription;
  bool _initialized = false;
  bool _handlingAuthChange = false;
  UserModel? _webProfile;
  String? _pendingRelinkFromUserId;

  /// Bumped after successful exchange so UI can rebuild.
  final ValueNotifier<int> authEpoch = ValueNotifier<int>(0);

  UserModel? get webProfile => _webProfile;

  String? consumePendingRelinkFromUserId() {
    final id = _pendingRelinkFromUserId;
    _pendingRelinkFromUserId = null;
    return id;
  }

  void _rememberGuestForRelink() {
    final oldWebId = TokenStore.instance.webUserId;
    if (oldWebId == null || oldWebId.isEmpty) return;
    _pendingRelinkFromUserId = oldWebId;
    unawaited(TokenStore.instance.setPendingRelinkFromUserId(oldWebId));
    // FIX-2 V5: capture the guest session's tokens NOW — they are still
    // the live TokenStore tokens at this moment, and the upcoming token
    // exchange will overwrite them with the signed-in account's tokens.
    // The backend relink endpoint requires one of these as proof of
    // ownership of the guest account.
    unawaited(TokenStore.instance.setPendingRelinkGuestProof(
      accessToken: TokenStore.instance.accessToken,
      refreshToken: TokenStore.instance.refreshToken,
    ));
  }

  User? get currentUser => _auth.currentUser;
  String? get currentUserId =>
      TokenStore.instance.webUserId ?? _auth.currentUser?.uid;
  String? get firebaseUid => _auth.currentUser?.uid;
  bool get isAuthenticated => _auth.currentUser != null;
  bool get isAnonymous => _auth.currentUser?.isAnonymous ?? true;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    // The stored session belongs to the server that issued it: load() drops
    // it when this build points at a different address.
    await TokenStore.instance
        .load(baseUrl: RemoteConfigService.instance.apiBaseUrl);
    await ApiClient.instance.primeContext();
    ApiClient.instance.onRefreshFailedReExchange =
        () => exchangeFirebaseToken(forceRefresh: true);

    User? previous = _auth.currentUser;
    if (previous != null) {
      await _onFirebaseUser(previous);
    }

    _authStateSubscription = _auth.authStateChanges().listen((user) async {
      if (_handlingAuthChange) return;
      if (user != null) {
        final wasAnonymous = previous?.isAnonymous ?? false;
        final previousFirebaseUid = previous?.uid;
        if (!user.isAnonymous &&
            wasAnonymous &&
            previousFirebaseUid != null &&
            previousFirebaseUid != user.uid) {
          _rememberGuestForRelink();
        }
        previous = user;
        await _onFirebaseUser(user);
      } else {
        previous = null;
        _webProfile = null;
        await TokenStore.instance.clear();
        ApiClient.instance.reset();
        authEpoch.value++;
      }
    });

    debugPrint('✅ Auth Service (Firebase + web exchange) initialized');
  }

  Future<void> dispose() async {
    await _authStateSubscription?.cancel();
    _authStateSubscription = null;
  }

  Future<bool> ensureAuthenticated() async {
    // A preview session has no Firebase app and never will, so asking Firebase
    // first only produced the error the user saw: "Anonymous sign-in error:
    // [core/no-app] No Firebase App" and then a guest path that failed for a
    // second reason. With PREVIEW_AUTH the preview session IS the session, so
    // it is taken directly.
    if (kPreviewAuth) return _offlineGuestSession();
    if (_auth.currentUser != null) {
      if (TokenStore.instance.accessToken == null) {
        return exchangeFirebaseToken();
      }
      return true;
    }
    final cred = await signInAnonymously();
    if (cred == null) {
      // Firebase cannot open an anonymous session here, so our own server
      // opens one for this device instead.
      if (await signInServerGuest()) return true;
      return _offlineGuestSession();
    }
    return true;
  }

  /// Offline library mode (no server address): accept any email/password
  /// locally instead of calling Firebase, because there is no backend to
  /// authenticate against and the owner must always be able to reach the
  /// bundled catalogue. Returns false when a real server is configured, so
  /// the normal Firebase path stays in charge.
  Future<bool> signInOffline({String? email, String? name}) async {
    if (!RemoteConfigService.instance.isMockMode && !kPreviewAuth) {
      return false;
    }
    return _offlineGuestSession();
  }

  /// Completes a session from the server's OAuth ticket exchange
  /// (POST /auth/oauth/exchange), same payload shape as /auth/firebase.
  Future<bool> completeOAuthSession(Map<String, dynamic> data) async {
    final tokens = data['tokens'] as Map<String, dynamic>;
    final profileJson = data['user'] as Map<String, dynamic>;
    await TokenStore.instance.save(
      accessToken: tokens['accessToken'] as String,
      refreshToken: tokens['refreshToken'] as String,
      webUserId: profileJson['id'] as String,
    );
    _webProfile = UserModel.fromApi(profileJson, firebaseUid: 'oauth');
    // Same reason as signInServerGuest: a session created mid-run has to tell
    // the profile provider, or it is not seen until the next launch.
    authEpoch.value++;
    return true;
  }

  /// A guest session from our own server.
  ///
  /// The way in when Firebase cannot open one. The shipped build's API key is
  /// denied by Identity Toolkit (403 on every endpoint, recaptchaParams
  /// included), so anonymous Firebase sign-in always fails and the app used to
  /// dead-end on the login screen. The device identifier is generated once and
  /// kept; POST /auth/guest finds or creates the user row behind it and returns
  /// the same {tokens, user} shape as /auth/firebase, so entitlements, progress
  /// and coins hang off this session exactly as they do off a Firebase one. The
  /// row is a real user (isGuest=1) and POST /auth/register upgrades it in
  /// place, so nothing is lost when the viewer later makes an account.
  Future<bool> signInServerGuest() async {
    if (RemoteConfigService.instance.isMockMode || kPreviewAuth) {
      return _offlineGuestSession();
    }
    try {
      String deviceId;
      try {
        deviceId = await DeviceIdService.instance.getDeviceId();
      } catch (e) {
        debugPrint('⚠️ No device id for a guest session: $e');
        return false;
      }
      // The key older builds sent: Android Build.ID, the same on every install of
      // that build. Sent once so the server can move the row it resolved to onto
      // this install's own key instead of leaving the coins behind. Null on other
      // platforms, and ignored by a server that does not know it.
      final legacyId = await DeviceIdService.instance.legacyDeviceId();
      final data = await ApiClient.instance.postUnauthenticated(
        '/auth/guest',
        data: {
          'deviceId': deviceId,
          if (legacyId != null && legacyId.isNotEmpty && legacyId != deviceId)
            'legacyDeviceId': legacyId,
        },
      );
      final tokens = data['tokens'] as Map<String, dynamic>;
      final profileJson = data['user'] as Map<String, dynamic>;
      await TokenStore.instance.save(
        accessToken: tokens['accessToken'] as String,
        refreshToken: tokens['refreshToken'] as String,
        webUserId: profileJson['id'] as String,
      );
      _webProfile = UserModel.fromApi(profileJson, firebaseUid: 'guest');
      debugPrint('✅ Guest session from the server uid=${profileJson['id']}');
      // QA trace, not a fix: the balance the server hands this guest at the door.
      // The chip is meant to show this number; tonight it shows 0.
      if (QaBoot.capture) {
        debugPrint('QA GUEST uid=${profileJson['id']} '
            'balance=${profileJson['coinBalance']}');
      }
      // A session was just created, and UserProvider is listening for exactly
      // this. Without the bump the profile is only loaded on the NEXT launch,
      // when the tokens are already on disk at construction time: the run on
      // 2026-12-19 showed the chip at 0 with a guest balance of 40, a bubble
      // that paid 1 (server balance 41) and applyCoinBalance still dropping it,
      // and then 58 on the chip after a force-stop and relaunch. Fixed for the
      // next launch is not fixed.
      authEpoch.value++;
      return true;
    } catch (e) {
      debugPrint('❌ Server guest session failed: $e');
      return false;
    }
  }

  /// Offline library mode (no server address): start a local guest session
  /// served by the bundled data when Firebase sign-in is unavailable.
  Future<bool> _offlineGuestSession() async {
    final mock = RemoteConfigService.instance.isMockMode;
    if (!mock && !kPreviewAuth) return false;
    try {
      final data = await ApiClient.instance.postUnauthenticated(
          mock ? '/auth/firebase' : '/auth/preview',
          data: mock ? {'idToken': 'offline'} : <String, dynamic>{});
      final tokens = data['tokens'] as Map<String, dynamic>;
      final profileJson = data['user'] as Map<String, dynamic>;
      await TokenStore.instance.save(
        accessToken: tokens['accessToken'] as String,
        refreshToken: tokens['refreshToken'] as String,
        webUserId: profileJson['id'] as String,
      );
      _webProfile = UserModel.fromApi(profileJson, firebaseUid: 'offline');
      return true;
    } catch (e) {
      debugPrint('Offline guest session failed: $e');
      return false;
    }
  }

  /// True when this session came from our own server rather than Firebase:
  /// no Firebase user, and the web profile we hold is a guest row.
  ///
  /// Read from state that survives a cold start, so the account sheet makes
  /// the same choice on the first launch after a restart as it did before it.
  /// Reads [_authInstance] directly instead of the [_auth] getter: asking for
  /// [FirebaseAuth.instance] is what throws in a build with no Firebase app,
  /// and a getter used by a widget must not be able to.
  bool get isServerGuest =>
      (_authInstance?.currentUser == null) &&
      (_webProfile?.isAnonymous ?? false);

  /// True while Google and Apple sign-in can actually work.
  ///
  /// False once this install has seen Firebase refuse to sign anyone in: the
  /// shipped key is denied by Identity Toolkit (403 on every endpoint), and a
  /// button whose only outcome is an error toast is worse than no button. It
  /// clears itself on the first Firebase sign-in that succeeds, so a fixed key
  /// restores both providers without a code change.
  bool get federatedSignInAvailable => !TokenStore.instance.firebaseRefused;

  /// Sign in to an account on our own server.
  ///
  /// The other half of [signInServerGuest]: the same `{tokens, user}` shape,
  /// saved the same way, so coins, unlocks and history follow the session
  /// exactly as they do after a Firebase exchange.
  Future<UserModel> signInServerEmail({
    required String email,
    required String password,
  }) async {
    final data = await ApiClient.instance.postUnauthenticated(
      '/auth/login',
      data: {'email': email.trim(), 'password': password},
    );
    return _adoptServerSession(data);
  }

  /// Create an account, or upgrade the guest row this device already has.
  ///
  /// With a server guest session the request carries that session's token and
  /// the backend upgrades the row in place - same id, same balance, same
  /// unlocks, same history (POST /auth/register -> store.upgradeGuest).
  /// Without one it creates a fresh account. Either way the progress the
  /// viewer already made survives, which is the whole point of the
  /// "Link account" row.
  Future<UserModel> registerServerEmail({
    required String email,
    required String password,
    String? name,
  }) async {
    String? deviceId;
    try {
      deviceId = await DeviceIdService.instance.getDeviceId();
    } catch (_) {}
    final body = <String, dynamic>{
      'email': email.trim(),
      'password': password,
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      if (deviceId != null) 'deviceId': deviceId,
    };
    final hasToken = (TokenStore.instance.accessToken ?? '').isNotEmpty;
    final data = hasToken
        ? await ApiClient.instance.post('/auth/register', data: body)
        : await ApiClient.instance
            .postUnauthenticated('/auth/register', data: body);
    return _adoptServerSession(data);
  }

  /// Take a `{tokens, user}` answer from our own server as the live session.
  Future<UserModel> _adoptServerSession(Map<String, dynamic> data) async {
    final tokens = data['tokens'] as Map<String, dynamic>;
    final profileJson = data['user'] as Map<String, dynamic>;
    await TokenStore.instance.save(
      accessToken: tokens['accessToken'] as String,
      refreshToken: tokens['refreshToken'] as String,
      webUserId: profileJson['id'] as String,
    );
    _webProfile = UserModel.fromApi(profileJson);
    authEpoch.value++;
    return _webProfile!;
  }

  /// Sign in with an email and password, on whichever door can answer.
  ///
  /// A server guest signs in on our own server: a Firebase sign-in would put a
  /// session in place that does not own the guest row, so the viewer's coins
  /// and history would be left behind. Every other session tries Firebase
  /// first, exactly as before, and falls back to our server only when Firebase
  /// could not answer at all - the shipped key is denied by Identity Toolkit
  /// (403 on every endpoint, recaptchaParams included), and without this the
  /// form was a dead end that looked like a wrong password.
  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (isServerGuest) {
      await signInServerEmail(email: email, password: password);
      return true;
    }
    try {
      final cred = await signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return cred != null;
    } catch (firebaseError) {
      try {
        await signInServerEmail(email: email, password: password);
        return true;
      } catch (serverError) {
        _rethrowAuthFailure(firebaseError, serverError);
      }
    }
  }

  /// Register with an email and password, on whichever door can answer.
  /// See [signInWithEmail] for why the guest and the fallback take the server.
  Future<bool> registerWithEmail({
    required String email,
    required String password,
    String? name,
  }) async {
    if (isServerGuest) {
      await registerServerEmail(email: email, password: password, name: name);
      return true;
    }
    try {
      final cred = await signUpWithEmailAndPassword(
        email: email,
        password: password,
        displayName: name,
      );
      return cred != null;
    } catch (firebaseError) {
      try {
        await registerServerEmail(email: email, password: password, name: name);
        return true;
      } catch (serverError) {
        _rethrowAuthFailure(firebaseError, serverError);
      }
    }
  }

  /// Which failure the viewer should hear.
  ///
  /// A wrong password is a wrong password on either door, so the Firebase
  /// sentence (already localized) wins there. For anything else the server's
  /// answer wins, because Firebase is the door that could not answer.
  Never _rethrowAuthFailure(Object firebaseError, Object serverError) {
    const credentialCodes = {
      'wrong-password',
      'invalid-credential',
      'user-not-found',
      'invalid-email',
      'email-already-in-use',
      'too-many-requests',
      'weak-password',
    };
    if (firebaseError is FirebaseAuthException &&
        credentialCodes.contains(firebaseError.code)) {
      Error.throwWithStackTrace(firebaseError, StackTrace.current);
    }
    Error.throwWithStackTrace(serverError, StackTrace.current);
  }

  Future<UserCredential?> signInAnonymously() async {
    try {
      debugPrint('🔐 Signing in anonymously with Firebase...');
      _handlingAuthChange = true;
      final cred = await _auth.signInAnonymously();
      await TokenStore.instance.setFirebaseRefused(false);
      await _onFirebaseUser(cred.user!);
      return cred;
    } catch (e) {
      debugPrint('❌ Anonymous sign-in error: $e');
      await _recordFirebaseRefusal(e);
      return null;
    } finally {
      _handlingAuthChange = false;
    }
  }

  /// True only for the one failure that means the shipped key cannot use
  /// Firebase at all: Identity Toolkit answering 403 / PERMISSION_DENIED on
  /// every endpoint.
  ///
  /// Everything else - a wrong password, a closed account picker, an offline
  /// phone, a throttled device - must leave the federated buttons alone,
  /// because those all work again on the next try. The narrow check is the
  /// whole point: a wide one hides a button that works.
  @visibleForTesting
  static bool isFirebasePermissionDenial(Object error) {
    if (error is FirebaseAuthException) {
      final code = error.code.toLowerCase();
      if (code.contains('permission')) return true;
      final msg = (error.message ?? '').toLowerCase();
      if (msg.contains('permission_denied') || msg.contains('permission denied')) {
        return true;
      }
      if (msg.contains('403') || msg.contains('code=403')) return true;
      return false;
    }
    final text = error.toString().toLowerCase();
    return text.contains('permission_denied') ||
        text.contains('permission denied') ||
        text.contains('403');
  }

  /// Remember that Firebase refused, but only when the refusal was the 403
  /// that hides Google and Apple for this install.
  Future<void> _recordFirebaseRefusal(Object error) async {
    if (!isFirebasePermissionDenial(error)) {
      debugPrint('auth: Firebase error is not a 403 / PERMISSION_DENIED, so '
          'the federated buttons stay. reason=$error');
      return;
    }
    debugPrint('auth: Firebase answered 403 / PERMISSION_DENIED, so Google and '
        'Apple are hidden for this install. reason=$error');
    await TokenStore.instance.setFirebaseRefused(true);
  }

  Future<bool> exchangeFirebaseToken({bool forceRefresh = false}) async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      final idToken = await user.getIdToken(forceRefresh);
      if (idToken == null || idToken.isEmpty) return false;

      String? deviceId;
      try {
        deviceId = await DeviceIdService.instance.getDeviceId();
      } catch (_) {}

      final data = await ApiClient.instance.postUnauthenticated(
        '/auth/firebase',
        data: {
          'idToken': idToken,
          if (deviceId != null) 'deviceId': deviceId,
        },
      );

      // FIX-2 V5: snapshot the pre-exchange session (the guest session,
      // when a relink is pending) before save() overwrites it — used as
      // a fallback proof source if no persisted proof was captured.
      final preSaveWebUserId = TokenStore.instance.webUserId;
      final preSaveAccessToken = TokenStore.instance.accessToken;
      final preSaveRefreshToken = TokenStore.instance.refreshToken;

      final tokens = data['tokens'] as Map<String, dynamic>;
      final profileJson = data['user'] as Map<String, dynamic>;
      final webUserId = profileJson['id'] as String;

      await TokenStore.instance.save(
        accessToken: tokens['accessToken'] as String,
        refreshToken: tokens['refreshToken'] as String,
        webUserId: webUserId,
      );

      _webProfile = UserModel.fromApi(profileJson, firebaseUid: user.uid);

      final pending = consumePendingRelinkFromUserId() ??
          await TokenStore.instance.consumePendingRelinkFromUserId();
      if (pending != null &&
          pending.isNotEmpty &&
          pending != webUserId &&
          !user.isAnonymous) {
        try {
          // FIX-2 V5: present the guest account's own credential as
          // ownership proof (persisted proof captured in
          // _rememberGuestForRelink, falling back to the pre-exchange
          // session snapshot when it belongs to the pending guest).
          var guestAccess =
              await TokenStore.instance.consumePendingRelinkGuestAccessToken();
          var guestRefresh =
              await TokenStore.instance.consumePendingRelinkGuestRefreshToken();
          if ((guestAccess == null || guestAccess.isEmpty) &&
              preSaveWebUserId == pending) {
            guestAccess = preSaveAccessToken;
          }
          if ((guestRefresh == null || guestRefresh.isEmpty) &&
              preSaveWebUserId == pending) {
            guestRefresh = preSaveRefreshToken;
          }
          await ApiClient.instance.post(
            '/auth/relink',
            data: {
              'guestUserId': pending,
              if (guestAccess != null && guestAccess.isNotEmpty)
                'guestAccessToken': guestAccess,
              if (guestRefresh != null && guestRefresh.isNotEmpty)
                'guestRefreshToken': guestRefresh,
            },
          );
          debugPrint('✅ Relinked guest $pending → $webUserId');
          // Refresh profile after merge
          await fetchMe();
        } catch (e) {
          debugPrint('⚠️ Relink failed: $e');
        }
      }

      // Round 4: sync the on-device consent record (if one exists) to the
      // account — best-effort, never blocks the exchange.
      unawaited(ConsentSyncService.syncIfPossible());

      unawaited(OneSignalService.syncUserSession(
        userId: webUserId,
        email: user.email,
        isPro: _webProfile?.isPro ?? false,
      ));
      MarketingAnalyticsService.instance.updateUserContext(
        isPro: _webProfile?.isPro ?? false,
        isAnonymous: user.isAnonymous,
      );

      if (user.isAnonymous) {
        await GuestProfileStore.displayNameFor(webUserId);
        await GuestProfileStore.avatarPathFor(webUserId);
      }

      authEpoch.value++;
      return true;
    } catch (e) {
      debugPrint('❌ Firebase token exchange failed: $e');
      return false;
    }
  }

  Future<void> _onFirebaseUser(User user) async {
    await exchangeFirebaseToken(forceRefresh: true);
  }

  /// Link current anonymous session when possible; otherwise sign in and relink web data.
  Future<UserCredential> _upgradeOrSignIn(AuthCredential credential) async {
    final current = _auth.currentUser;
    final wasAnonymous = current?.isAnonymous ?? false;

    if (wasAnonymous && current != null) {
      try {
        return await current.linkWithCredential(credential);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'credential-already-in-use' ||
            e.code == 'email-already-in-use' ||
            e.code == 'provider-already-linked') {
          _rememberGuestForRelink();
          // Drop anonymous Firebase user so we can sign in as the real account.
          try {
            await current.delete();
          } catch (_) {
            await _auth.signOut();
          }
          return _auth.signInWithCredential(credential);
        }
        rethrow;
      }
    }
    return _auth.signInWithCredential(credential);
  }

  /// Google via Firebase Auth native provider (uses `google-services.json` /
  /// `GoogleService-Info.plist` — no hardcoded Web client ID).
  Future<UserCredential> _upgradeOrSignInWithGoogle() async {
    final provider = GoogleAuthProvider()
      ..addScope('email')
      ..addScope('profile');

    final current = _auth.currentUser;
    final wasAnonymous = current?.isAnonymous ?? false;

    if (wasAnonymous && current != null) {
      try {
        return await current.linkWithProvider(provider);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'credential-already-in-use' ||
            e.code == 'email-already-in-use' ||
            e.code == 'provider-already-linked') {
          _rememberGuestForRelink();
          try {
            await current.delete();
          } catch (_) {
            await _auth.signOut();
          }
          return _auth.signInWithProvider(provider);
        }
        rethrow;
      }
    }
    return _auth.signInWithProvider(provider);
  }

  /// Human-readable reason the last Google/Apple attempt failed (null when it
  /// succeeded or the user just cancelled). The login screen shows it.
  String? lastSocialError;

  /// Localization key for [lastSocialError] when the failure came from a
  /// context-free path whose text must localize (guest sign-in). The login
  /// screen resolves the code through AppLocalizations and falls back to
  /// [lastSocialError] — the same message+code pattern F4 used for
  /// AuthActionException. Null for the Google/Apple paths, whose literals
  /// are shown as-is. Reset wherever [lastSocialError] is reset, so a stale
  /// guest code can never mask a later provider error.
  String? lastSocialErrorCode;

  Future<bool> signInWithGoogle() async {
    lastSocialError = null;
    lastSocialErrorCode = null;
    try {
      debugPrint('🔐 Google sign-in via Firebase Auth provider...');
      _handlingAuthChange = true;

      final wasAnonymous = _auth.currentUser?.isAnonymous ?? false;
      final cred = await _upgradeOrSignInWithGoogle();
      await _onFirebaseUser(cred.user!);

      if (wasAnonymous) {
        await MarketingFunnelEvents.trackSignUp('google');
        await MarketingFunnelEvents.trackAccountLinked('google');
      } else {
        await MarketingFunnelEvents.trackLogin('google');
      }
      debugPrint(
        '✅ Google sign-in OK uid=${cred.user?.uid} guest=${cred.user?.isAnonymous}',
      );
      return true;
    } on FirebaseAuthException catch (e) {
      // User closed the account picker / cancelled.
      if (e.code == 'web-context-cancelled' ||
          e.code == 'canceled' ||
          e.code == 'ERROR_CANCELLED' ||
          e.code == 'sign_in_canceled') {
        debugPrint('⚠️ Google sign-in cancelled');
        return false;
      }
      debugPrint('❌ Google sign-in error: $e');
      // 143: the viewer gets a plain sentence (localized at the screen); the
      // code and the fingerprint advice stay in the log.
      lastSocialErrorCode = 'authErrorGoogleFailed';
      lastSocialError = null;
      return false;
    } catch (e) {
      debugPrint('❌ Google sign-in error: $e');
      lastSocialErrorCode = 'authErrorGoogleNotSetUp';
      lastSocialError = null;
      return false;
    } finally {
      _handlingAuthChange = false;
    }
  }

  Future<bool> signInWithApple() async {
    lastSocialError = null;
    lastSocialErrorCode = null;
    if (defaultTargetPlatform == TargetPlatform.android) {
      debugPrint('auth: Apple sign-in on Android needs an Apple Developer '
          'Services ID');
      lastSocialErrorCode = 'authErrorAppleUnavailable';
      lastSocialError = null;
      return false;
    }
    try {
      _handlingAuthChange = true;
      final wasAnonymous = _auth.currentUser?.isAnonymous ?? false;

      final rawNonce = _generateNonce();
      final nonce = sha256.convert(utf8.encode(rawNonce)).toString();

      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: nonce,
      );

      final oauthCredential = OAuthProvider('apple.com').credential(
        idToken: appleCredential.identityToken,
        rawNonce: rawNonce,
        accessToken: appleCredential.authorizationCode,
      );

      final cred = await _upgradeOrSignIn(oauthCredential);
      await _onFirebaseUser(cred.user!);

      if (wasAnonymous) {
        await MarketingFunnelEvents.trackSignUp('apple');
        await MarketingFunnelEvents.trackAccountLinked('apple');
      } else {
        await MarketingFunnelEvents.trackLogin('apple');
      }
      return true;
    } catch (e) {
      debugPrint('❌ Apple sign-in error: $e');
      if (!(e is SignInWithAppleAuthorizationException &&
          e.code == AuthorizationErrorCode.canceled)) {
        lastSocialErrorCode = 'authErrorAppleFailed';
        lastSocialError = null;
      }
      return false;
    } finally {
      _handlingAuthChange = false;
    }
  }

  Future<UserCredential?> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  }) async {
    try {
      _handlingAuthChange = true;
      final credential = EmailAuthProvider.credential(
        email: email.trim(),
        password: password,
      );

      final cred = await _upgradeOrSignIn(credential);

      if (displayName != null && displayName.isNotEmpty) {
        await cred.user?.updateDisplayName(displayName);
        await cred.user?.reload();
      }

      await _onFirebaseUser(_auth.currentUser ?? cred.user!);
      await MarketingFunnelEvents.trackSignUp('email');
      return cred;
    } catch (e) {
      debugPrint('❌ Email sign-up error: $e');
      rethrow;
    } finally {
      _handlingAuthChange = false;
    }
  }

  Future<UserCredential?> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      _handlingAuthChange = true;
      final current = _auth.currentUser;
      final wasAnonymous = current?.isAnonymous ?? false;
      final credential = EmailAuthProvider.credential(
        email: email.trim(),
        password: password,
      );

      UserCredential cred;
      if (wasAnonymous && current != null) {
        // Prefer linking when this email isn't taken; otherwise switch + relink.
        try {
          cred = await current.linkWithCredential(credential);
        } on FirebaseAuthException catch (e) {
          if (e.code == 'email-already-in-use' ||
              e.code == 'credential-already-in-use' ||
              e.code == 'provider-already-linked') {
            _rememberGuestForRelink();
            try {
              await current.delete();
            } catch (_) {
              await _auth.signOut();
            }
            cred = await _auth.signInWithEmailAndPassword(
              email: email.trim(),
              password: password,
            );
          } else if (e.code == 'invalid-credential' ||
              e.code == 'wrong-password') {
            // Email exists with different password — standard sign-in path.
            _rememberGuestForRelink();
            try {
              await current.delete();
            } catch (_) {
              await _auth.signOut();
            }
            cred = await _auth.signInWithEmailAndPassword(
              email: email.trim(),
              password: password,
            );
          } else {
            rethrow;
          }
        }
      } else {
        cred = await _auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
      }

      await _onFirebaseUser(cred.user!);
      await MarketingFunnelEvents.trackLogin('email');
      return cred;
    } catch (e) {
      debugPrint('❌ Email sign-in error: $e');
      rethrow;
    } finally {
      _handlingAuthChange = false;
    }
  }

  Future<bool> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      return true;
    } catch (e) {
      debugPrint('❌ Password reset error: $e');
      return false;
    }
  }

  Future<void> signOut() async {
    await OneSignalService.clearUserSession();
    await TokenStore.instance.clear();
    ApiClient.instance.reset();
    _webProfile = null;
    await _auth.signOut();
    await signInAnonymously();
  }

  Future<bool> deleteAccount({String? password, UserModel? profile}) async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      try {
        await ApiClient.instance.delete('/auth/account');
      } catch (e) {
        debugPrint('⚠️ Web account delete failed: $e');
      }

      if (!user.isAnonymous &&
          password != null &&
          password.isNotEmpty &&
          user.email != null) {
        final cred = EmailAuthProvider.credential(
          email: user.email!,
          password: password,
        );
        await user.reauthenticateWithCredential(cred);
      }

      await user.delete();
      await TokenStore.instance.clear();
      ApiClient.instance.reset();
      _webProfile = null;
      await signInAnonymously();
      return true;
    } catch (e) {
      debugPrint('❌ Delete account error: $e');
      return false;
    }
  }

  /// Why the most recent [fetchMe] call failed, when it did. fetchMe
  /// deliberately swallows errors (callers want the cached profile), so
  /// this records the failure kind for callers that must distinguish a
  /// genuinely dead session (HTTP 401) from a merely unreachable server
  /// (transport error / 5xx) — see [restoreSession] (F1 fix: R9-C1).
  ApiException? _lastFetchMeError;

  Future<UserModel?> fetchMe() async {
    try {
      final data = await ApiClient.instance.get('/auth/me');
      final userJson = data['user'] as Map<String, dynamic>;
      _webProfile = UserModel.fromApi(
        userJson,
        firebaseUid: _auth.currentUser?.uid,
      );
      _lastFetchMeError = null;
      return _webProfile;
    } catch (e) {
      debugPrint('⚠️ fetchMe failed: $e');
      _lastFetchMeError =
          e is ApiException ? e : ApiException('HTTP_ERROR', '$e');
      return _webProfile;
    }
  }

  /// User-facing text for an auth failure.
  ///
  /// 143: these sentences used to be English developer text with the SHA-1,
  /// google-services.json and Firebase console steps in them, shown verbatim
  /// in the Chinese UI. The build internals now go to debugPrint only and the
  /// viewer gets a short sentence in their language. [l10n] is optional so a
  /// context-free caller still compiles; every screen passes it.
  String getAuthErrorMessage(Object error, [AppLocalizations? l10n]) {
    String t(String Function(AppLocalizations) pick, String fallback) =>
        l10n == null ? fallback : pick(l10n);
    if (error is PlatformException) {
      // Google Play Services ApiException: 10 = DEVELOPER_ERROR
      if (error.code == 'sign_in_failed' &&
          (error.message?.contains('10') ?? false)) {
        debugPrint('auth: Google Sign-In misconfigured (error 10); check the '
            'Web client ID from google-services.json and the debug SHA-1 in '
            'the Firebase console');
        return t((l) => l.authErrorGoogleMisconfigured,
            'Google sign-in is not available right now. Continue as Guest meanwhile.');
      }
      return error.message ?? error.code;
    }
    if (error is ApiException) {
      // Answers from our own auth routes (POST /auth/register, /auth/login,
      // /auth/guest). They carry codes, not Firebase's, so they are mapped
      // here or every server-side refusal reads as "Authentication failed".
      switch (error.code) {
        case 'EMAIL_TAKEN':
          return t((l) => l.authErrorEmailInUse,
              'An account already exists for this email.');
        case 'INVALID_CREDENTIALS':
          return t((l) => l.authErrorWrongPassword,
              'Incorrect email or password.');
        case 'TOO_MANY_REQUESTS':
          return t((l) => l.authErrorTooManyRequests,
              'Too many attempts. Try again later.');
        case 'VALIDATION':
          // The server's own sentence is the only one that names the rule
          // ("Password must be at least 8 characters"), so it is passed
          // through rather than flattened into a generic failure.
          return error.message;
        default:
          return t((l) => l.authErrorGeneric, error.message);
      }
    }
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'invalid-email':
          return t((l) => l.authErrorInvalidEmail, 'Invalid email address.');
        case 'user-disabled':
          return t((l) => l.authErrorUserDisabled, 'This account has been disabled.');
        case 'user-not-found':
          return t((l) => l.authErrorUserNotFound, 'No account found for this email.');
        case 'wrong-password':
        case 'invalid-credential':
          return t((l) => l.authErrorWrongPassword, 'Incorrect email or password.');
        case 'email-already-in-use':
          return t((l) => l.authErrorEmailInUse, 'An account already exists for this email.');
        case 'weak-password':
          return t((l) => l.authErrorWeakPassword, 'Password is too weak.');
        case 'too-many-requests':
          return t((l) => l.authErrorTooManyRequests, 'Too many attempts. Try again later.');
        case 'network-request-failed':
          return t((l) => l.authErrorNetwork, 'Network error. Check your connection.');
        case 'requires-recent-login':
          return t((l) => l.authErrorRecentLogin, 'Please sign in again to continue.');
        default:
          debugPrint('auth: unhandled FirebaseAuthException ${error.code}: '
              '${error.message}');
          return t((l) => l.authErrorGeneric,
              error.message ?? 'Authentication failed.');
      }
    }
    debugPrint('auth: unexpected auth error: $error');
    return t((l) => l.authErrorGeneric, 'Authentication failed.');
  }

  // ── Session restore / explicit sign-in gate (login flow) ──────────────
  // Added for the gated-auth flow: a fresh install must reach the login
  // screen with NO session instead of silently becoming a guest (see
  // bootstrap.dart). The methods below are additive; the existing
  // anonymous-first behaviour of [signOut]/[ensureAuthenticated] is
  // unchanged for their current callers.

  /// True when a web refresh token survived from a previous session.
  bool get hasStoredSession {
    final refresh = TokenStore.instance.refreshToken;
    return refresh != null && refresh.isNotEmpty;
  }

  /// Attempts to restore a previous web session.
  ///
  /// Returns false when there is no stored session. Otherwise asks the
  /// backend for the profile via [fetchMe] — [ApiClient] transparently
  /// refreshes the access token on a 401 (and falls back to a Firebase
  /// re-exchange), so an expired access token still restores.
  ///
  /// F1 fix (R9-C1): the stored tokens are cleared ONLY when the server
  /// itself rejected the session with a real 401. A network failure
  /// (offline, timeout, 5xx) keeps the credentials: one cold start in a
  /// tunnel must not wipe the session — for a guest it orphaned the
  /// whole server-side library (favourites, history, coins) forever.
  /// The user still lands on the login screen for this launch, and the
  /// next launch with connectivity retries the same stored session.
  ///
  /// F1 repair (T1 note 1): a 401 from /auth/me alone is NOT proof the
  /// session is dead — it only proves the ACCESS token was rejected. If
  /// connectivity drops before the interceptor's refresh/re-exchange can
  /// run, that 401 propagates with a still-valid refresh token behind it.
  /// Clearing therefore ALSO requires
  /// [ApiClient.refreshRejectedByServer]: during the recovery attempt the
  /// server ANSWERED the refresh request with a client-error rejection
  /// (400/401/403), i.e. it refused the refresh token itself. A transport
  /// failure or 5xx during recovery proves nothing and keeps the session.
  Future<bool> restoreSession() async {
    if (!hasStoredSession) return false;
    try {
      // fetchMe() swallows API errors and returns the cached profile
      // (null on a cold start), so capture whether THIS call produced a
      // fresh profile by clearing the cache first.
      _webProfile = null;
      final profile = await fetchMe();
      if (profile != null) return true;
    } catch (e) {
      debugPrint('⚠️ restoreSession failed: $e');
    }
    if (_lastFetchMeError?.statusCode == 401 &&
        ApiClient.instance.refreshRejectedByServer) {
      // The server answered and rejected the session twice over: the
      // access token at /auth/me, and the refresh token itself when the
      // interceptor tried to recover. It is genuinely dead, so clear it
      // instead of retrying it on every launch. Clearing loses nothing
      // even if the Firebase re-exchange also failed transiently: a later
      // successful exchange saves a fresh token pair over the cleared
      // store, and the Firebase session itself is stored separately.
      await TokenStore.instance.clear();
      ApiClient.instance.reset();
    } else {
      // Unreachable, transient, or unproven: a bare /auth/me 401 whose
      // recovery never proved the refresh token dead is not enough to
      // clear. Keep the stored session for the next launch; only this
      // launch falls through to the login gate.
      debugPrint(
          '⚠️ restoreSession: session not proven dead — keeping stored session');
    }
    _webProfile = null;
    return false;
  }

  /// Explicit guest entry from the login screen ("Continue as Guest").
  ///
  /// F1 fix (R6-C3): every failure path sets [lastSocialError], like the
  /// Google/Apple paths do — the login screen only shows an error when
  /// that field is set, so a failed guest sign-in used to be a dead
  /// button with no message and no way forward.
  ///
  /// F1 repair (T1 note 2): every failure path also sets
  /// [lastSocialErrorCode] to an AppLocalizations key, so the login screen
  /// shows the message in the interface language (en/zh/ar) instead of the
  /// English literal, which remains as the fallback.
  Future<bool> signInAsGuest() async {
    lastSocialError = null;
    lastSocialErrorCode = null;
    try {
      final cred = await signInAnonymously();
      if (cred == null) {
        // The server's own guest session first: it is the door that works
        // when Firebase's anonymous provider is denied, and it creates a real
        // user row rather than a local-only session.
        if (await signInServerGuest()) return true;
        final ok = await _offlineGuestSession();
        if (!ok) {
          lastSocialErrorCode = RemoteConfigService.instance.isMockMode
              ? 'guestSignInFailedRetry'
              : 'guestServerUnreachable';
          lastSocialError = RemoteConfigService.instance.isMockMode
              ? 'Guest sign-in failed. Please try again.'
              : 'Could not reach the server. Check your connection and try again.';
        }
        return ok;
      }
      // signInAnonymously already exchanges via _onFirebaseUser; make
      // sure the web session exists before reporting success.
      if (TokenStore.instance.accessToken == null) {
        final ok = await exchangeFirebaseToken();
        if (!ok) {
          lastSocialErrorCode = 'guestServerUnreachable';
          lastSocialError =
              'Could not reach the server. Check your connection and try again.';
        }
        return ok;
      }
      return true;
    } catch (e) {
      debugPrint('❌ Guest sign-in error: $e');
      lastSocialErrorCode = 'guestSignInFailedConnection';
      lastSocialError =
          'Guest sign-in failed. Check your connection and try again.';
      return false;
    }
  }

  /// Full sign-out that lands the user on the login screen.
  ///
  /// Unlike [signOut] (which immediately re-signs-in anonymously for its
  /// existing in-app callers), this revokes the session server-side and
  /// leaves the app with NO session at all.
  Future<void> signOutToLogin() async {
    // Best-effort server-side revocation of the whole refresh family.
    try {
      final refresh = TokenStore.instance.refreshToken;
      await ApiClient.instance.post(
        '/auth/logout',
        data: {
          if (refresh != null && refresh.isNotEmpty) 'refreshToken': refresh,
        },
      );
    } catch (e) {
      debugPrint('⚠️ /auth/logout failed (continuing local sign-out): $e');
    }
    try {
      await OneSignalService.clearUserSession();
    } catch (_) {}
    await TokenStore.instance.clear();
    ApiClient.instance.reset();
    _webProfile = null;
    try {
      await _auth.signOut();
    } catch (e) {
      debugPrint('⚠️ Firebase signOut failed: $e');
    }
    // Deliberately NO anonymous re-sign-in here — the login gate owns
    // the next session.
    authEpoch.value++;
  }

  String _generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => charset[random.nextInt(charset.length)])
        .join();
  }
}
