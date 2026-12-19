import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';

import 'package:drama_now/models/user/user_model.dart';
import 'package:drama_now/qa/qa_boot.dart';
import 'package:drama_now/services/auth/auth_service.dart';
import 'package:drama_now/services/marketing/marketing_analytics_service.dart';
import 'package:drama_now/services/onesignal_service.dart';

/// User provider to manage app-wide user state.
class UserProvider extends ChangeNotifier {
  UserModel? _user;
  fb.User? _fbUser;
  bool _isLoading = true;
  bool _hasActiveSubscriptionRow = false;
  String? _activePlanId;

  UserModel? get user => _user;
  fb.User? get fbUser => _fbUser;

  /// Backward-compatible alias previously exposing auth user.
  fb.User? get sbUser => _fbUser;

  bool get isLoading => _isLoading;

  /// Sets the coin balance after a real credit (e.g. a lantern coin).
  void applyCoinBalance(int balance) {
    final u = _user;
    if (u == null) {
      // QA trace, not a fix: with no profile loaded the server's balance is
      // dropped on the floor here, and this is the line that says so.
      if (QaBoot.capture) {
        debugPrint('QA APPLYCOIN dropped: no user loaded, server said $balance');
      }
      return;
    }
    _user = u.copyWith(coinBalance: balance);
    notifyListeners();
  }
  bool get isAuthenticated => _fbUser != null;
  bool get isAnonymous => _fbUser?.isAnonymous ?? (_user?.isAnonymous ?? true);

  /// The signed-in user's id, or null when there is none — including the
  /// no-Firebase mode, where `AuthService.instance` itself throws
  /// [core/no-app] (its field initializer binds `FirebaseAuth.instance`).
  /// This getter is read from widget builds (the settings account row);
  /// the unguarded throw landed inside the settings list's unbounded
  /// column as a ~100,000 px-tall ErrorWidget — the solid red void of
  /// V2 audit D3. Guarded here, at the build-path read, so AuthService's
  /// construction-throw signal stays intact for the session-exit flow
  /// that deliberately relies on it (onboarding_flow_controller).
  String? get userId {
    try {
      return AuthService.instance.currentUserId;
    } catch (_) {
      return null;
    }
  }

  String? get activePlanId => _activePlanId;

  UserProvider() {
    _initialize();
  }

  /// Tests only: a provider holding a fixed profile, loading nothing.
  ///
  /// The coin chip reads the account through this provider, so a test has to be
  /// able to hand it one without Firebase, a server or the mock library. This
  /// exists because the chip used to take its number as a parameter, and a chip
  /// fed by the test is a chip the test can make look right with any number at
  /// all - including when the profile is empty, which is the case that broke.
  @visibleForTesting
  UserProvider.withProfile(UserModel? user)
      : _user = user,
        _isLoading = false;

  /// A session this app holds on our own server: a stored refresh token.
  ///
  /// A server guest has NO Firebase user (POST /auth/guest issues tokens and a
  /// user row, not a Firebase session), so every gate below that asked only
  /// "is there a Firebase user?" left the profile empty for guests and every
  /// balance that reads the profile rendered as 0.
  bool get _hasServerSession {
    try {
      return AuthService.instance.hasStoredSession;
    } catch (_) {
      return false;
    }
  }

  /// AuthService.currentUser reads FirebaseAuth.instance, which throws in a
  /// build with no Firebase app. A throwing getter here used to land in the
  /// outer catch and leave the provider empty with no other symptom.
  fb.User? get _firebaseUser {
    try {
      return AuthService.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  Future<void>? _backgroundRefreshFuture;
  bool _retrying = false;

  bool get isPro => (_user?.isPro ?? false) || _hasActiveSubscriptionRow;

  Future<void> _initialize() async {
    try {
      _isLoading = true;
      notifyListeners();

      // The epoch listener goes on FIRST, and the subscription below is
      // guarded on its own. Order is the whole fix: on a cold start the
      // subscription throws [core/no-app] because FirebaseAuth does not exist
      // yet, and when it was allowed to throw from here it took the epoch
      // listener down with it - so the one signal that says "a session exists
      // now" was never registered. Measured twice on the emulator, before and
      // after a retry that probed the wrong member: the guest session arrives
      // with balance=30 and the chip still renders 0 because nobody is
      // listening.
      AuthService.instance.authEpoch.addListener(_onAuthEpoch);

      try {
      AuthService.instance.authStateChanges.listen((fb.User? user) async {
        _fbUser = user;
        if (user != null) {
          await _loadUserData();
        } else if (_hasServerSession) {
          // Server guest: Firebase reports "no user" on every launch and this
          // branch used to wipe the profile the guest DOES have.
          await _loadUserData();
        } else {
          unawaited(OneSignalService.clearUserSession());
          _user = null;
          _activePlanId = null;
          _hasActiveSubscriptionRow = false;
          _isLoading = false;
          notifyListeners();
        }
      });
      } catch (e) {
        // No FirebaseAuth yet. The epoch listener above still fires when a
        // server session lands, and a Firebase user that appears later is
        // picked up by _onAuthEpoch too.
        debugPrint('⚠️ UserProvider: no auth-state stream yet ($e); the epoch '
            'listener is registered and will load the profile');
      }

      final currentUser = _firebaseUser;
      if (currentUser != null) {
        _fbUser = currentUser;
        await _loadUserData();
      } else if (_hasServerSession) {
        await _loadUserData();
      } else {
        if (QaBoot.capture) {
          debugPrint('QA USERPROVIDER no firebase user: user=${_user?.id} '
              'balance=${_user?.coinBalance} (a server guest has no firebase user)');
        }
        _isLoading = false;
        notifyListeners();
      }
    } catch (e) {
      // A cold start builds this provider before FirebaseService.initialize()
      // runs, and AuthService's own construction throws [core/no-app] until
      // then. The old code took that throw and stopped: no auth-state
      // subscription and no epoch listener, so the one signal that says "a
      // session exists now" was never registered and the provider stayed empty
      // for the whole process. Measured on the 19 December emulator run, on the
      // launch that CREATES the session:
      //   ✅ Guest session from the server uid=2c74c67f... balance=30
      //   QA CHIP account=0 renders=0
      //   QA APPLYCOIN dropped: no user loaded, server said 30
      // The server had the balance; the chip could not see it. Retrying is what
      // makes the launch that creates the session the launch that shows it.
      debugPrint('❌ Error initializing UserProvider: $e');
      _isLoading = false;
      notifyListeners();
      unawaited(_retryUntilAuthIsReady());
    }
  }

  /// Waits for AuthService to become constructible, then initialises for real.
  ///
  /// A delayed chain rather than a periodic timer on purpose: a timer that
  /// keeps firing makes a widget test's pumpAndSettle spin, and this provider is
  /// constructed by every test that mounts the shell.
  Future<void> _retryUntilAuthIsReady() async {
    if (_retrying) return;
    _retrying = true;
    try {
      for (var i = 0; i < 40; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        try {
          // Constructible only once Firebase exists; reading it is the probe.
          AuthService.instance.authEpoch;
        } catch (_) {
          continue;
        }
        await _initialize();
        return;
      }
      debugPrint('⚠️ UserProvider gave up waiting for Firebase; the profile '
          'stays empty until the next launch');
    } finally {
      _retrying = false;
    }
  }

  /// A session appeared (guest sign-in, OAuth, or a restored token). With no
  /// profile loaded yet this is a load, not a refresh: a refresh on an empty
  /// provider is how the first launch showed 0 while the server said 30.
  void _onAuthEpoch() {
    unawaited(() async {
      if (_user == null) {
        await _loadUserData();
      } else {
        await refreshUserInBackground();
      }
    }());
  }

  Future<void> _loadUserData(
      {bool syncProStatus = false, bool silent = false}) async {
    try {
      if (!silent) {
        _isLoading = true;
        notifyListeners();
      }

      _fbUser = _firebaseUser ?? _fbUser;
      _user = await AuthService.instance.fetchMe() ??
          AuthService.instance.webProfile;

      // No RevenueCat: there is no store purchase to cross-check against, so the
      // pro status is whatever the account row says. The parameter is kept so
      // callers do not have to change shape when purchases come back.

      _hasActiveSubscriptionRow = _user?.isPro ?? false;
      _activePlanId = null;

      if (_user != null) {
        unawaited(OneSignalService.syncUserSession(
          userId: _user!.id,
          email: _fbUser?.email,
          isPro: isPro,
        ));
        MarketingAnalyticsService.instance.updateUserContext(
          isPro: isPro,
          isAnonymous: _fbUser?.isAnonymous ?? _user!.isAnonymous,
        );
      }

      if (!silent) {
        _isLoading = false;
        notifyListeners();
      } else {
        notifyListeners();
      }
    } catch (e) {
      debugPrint('❌ Error loading user data: $e');
      if (!silent) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshUser({bool syncProStatus = false}) async {
    _fbUser = _firebaseUser ?? _fbUser;
    if (_fbUser != null || _hasServerSession) {
      await _loadUserData(syncProStatus: syncProStatus);
    }
  }

  Future<void> refreshUserInBackground({bool syncProStatus = false}) async {
    _fbUser = _firebaseUser ?? _fbUser;
    if (_fbUser == null && !_hasServerSession) return;
    _backgroundRefreshFuture ??=
        _loadUserData(syncProStatus: syncProStatus, silent: true);
    try {
      await _backgroundRefreshFuture;
    } finally {
      _backgroundRefreshFuture = null;
    }
  }

  Future<void> waitForBackgroundRefresh() async {
    if (_backgroundRefreshFuture != null) {
      await _backgroundRefreshFuture;
      return;
    }
    await refreshUserInBackground(syncProStatus: true);
  }

  /// Kept for call-site compatibility; profile refresh covers guest upgrades.
  void listenForMigrationComplete() {
    unawaited(refreshUserInBackground(syncProStatus: true));
  }

  Stream<UserModel?>? streamUser() {
    return null;
  }
}
