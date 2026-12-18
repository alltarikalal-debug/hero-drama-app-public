import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/core/app_navigator.dart';
import 'package:drama_now/services/api/api_client.dart';
import 'package:drama_now/services/app_config_service.dart';
import 'package:drama_now/services/content_protection_service.dart';
import 'package:drama_now/services/luxury_settings_service.dart';
import 'package:drama_now/services/auth/auth_service.dart';
import 'package:drama_now/services/firebase/firebase_service.dart';
import 'package:drama_now/services/firebase/remote_config_service.dart';
import 'package:drama_now/services/onesignal_service.dart';
import 'package:drama_now/services/site_links_service.dart';
import 'qa/qa_boot.dart';

/// Runs the heavy app initialization exactly once, off the critical path that
/// blocks the first frame.
class AppBootstrap {
  AppBootstrap._();

  static Future<void>? _future;

  static Future<void> ensureInitialized() => _future ??= _run();

  /// Test hook: forget the memoized run.
  ///
  /// A Future is bound to the zone it was created in, and a widget test's
  /// fake-async zone stops pumping when the test ends. A second test that
  /// awaits the first test's memoized future therefore waits forever on a
  /// callback scheduled in a zone nobody drains. The QA route test mounts twice
  /// in one file, and its second mount sat on the first mount's future for the
  /// whole 45 s wait (build 50347395949: "QA load: bootstrap start", and
  /// nothing after it). Forgetting the memo gives each test its own run.
  @visibleForTesting
  static void resetForTest() => _future = null;

  static Future<void> _run() async {
    // Round 5: local luxury settings load first (cheap, on-device) —
    // haptics/wakelock/protection readers all consult the cache. Then
    // apply whole-app content protection if the user selected it.
    await LuxurySettingsService.instance.load();
    unawaited(ContentProtectionService.instance
        .applyAtStartup(LuxurySettingsService.instance.protectionLevel));

    // Round 4: any 503 MAINTENANCE response anywhere in the app routes to
    // the MaintenanceScreen (single global handling in ApiClient; the
    // latch there prevents stacks/loops).
    ApiClient.instance.onMaintenance = () {
      appNavigatorKey.currentState?.pushNamed('/maintenance');
    };

    unawaited(_clearCacheQuietly());

    // The social and store links the website's end card and the app's social
    // card both read. Fired and not awaited: the app draws its built-in links
    // first and repaints when the endpoint answers, so a slow or dead server
    // never holds a frame.
    unawaited(SiteLinksService.instance.load());

    try {
      await FirebaseService.initialize().timeout(const Duration(seconds: 5));
      debugPrint('✅ Firebase and Remote Config loaded');
    } catch (e) {
      debugPrint('❌ Failed to initialize Firebase: $e');
    }

    final rc = RemoteConfigService.instance;
    rc.logMissingConfigKeys();

    // The dashboard can hold the OneSignal App ID, so read the server config first (short wait).
    try {
      await AppConfigService.instance
          .load()
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
    try {
      await OneSignalService.initialize();
    } catch (e) {
      debugPrint('❌ OneSignal initialization failed: $e');
    }

    if (rc.isBackendConfigReady) {
      // Remote app config (feature flags etc.) — never blocks/breaks startup.
      unawaited(AppConfigService.instance.load());
      try {
        await AuthService.instance.initialize();
        // Gated auth: only ensure a session when one already exists —
        // a live Firebase user (initialize() already exchanged for it)
        // or a stored web refresh token the splash can restore. A truly
        // fresh install must reach the splash/login flow with NO
        // session; ensureAuthenticated() would otherwise silently
        // create an anonymous guest session on every cold start.
        final auth = AuthService.instance;
        // QA only: QA_GUEST_SESSION asks for a session on a fresh install, so a
        // run can reach the authenticated API without a login screen.
        final wantGuest = QaBoot.capture && QaBoot.guestSession;
        if (auth.currentUser != null || auth.hasStoredSession || wantGuest) {
          await auth.ensureAuthenticated();
          debugPrint('✅ Auth + web API session ready');
        } else {
          debugPrint(
            '🔐 No existing session — deferring to the login gate',
          );
        }
      } catch (e) {
        debugPrint('❌ Auth initialization failed: $e');
      }
    } else {
      debugPrint(
        '⚠️ Skipping API auth — set api_base_url in Firebase Remote Config',
      );
    }
  }

  /// Wipes the image disk cache once per installed version instead of on
  /// every launch. The intent was to drop art left over from an old build;
  /// doing it every start also threw away every poster, so the first Discover
  /// after each launch re-downloaded the whole feed.
  static const String _kCacheWipeVersion = 'cache_wipe_version_v1';

  static Future<void> _clearCacheQuietly() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final info = await PackageInfo.fromPlatform();
      final stamp = '${info.version}+${info.buildNumber}';
      if (prefs.getString(_kCacheWipeVersion) == stamp) return;
      debugPrint('Clearing app cache for $stamp');
      await prefs.setString(_kCacheWipeVersion, stamp);
      await DefaultCacheManager().emptyCache();
      debugPrint('Cache cleared');
    } catch (e) {
      debugPrint('Error clearing app cache: $e');
    }
  }

}
