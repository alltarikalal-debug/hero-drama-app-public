import 'package:flutter/foundation.dart';

/// Meta (Facebook) app events, dormant in this build.
///
/// v1 ships with no ads, no subscriptions and no Meta SDK, so nothing here
/// talks to Facebook: no initialization, no events, no advertiser tracking, no
/// user data. The class keeps its public shape on purpose - the marketing
/// funnel, the analytics service, the auth paths and the splash all call these
/// methods, and a build that removed the SDK and the callers at once would be
/// one large change with nothing to bisect if something broke.
///
/// What this file guarantees, and what a test can hold it to: no import of
/// `facebook_app_events`, and every method a no-op that returns normally.
///
/// To bring Meta back, restore the implementation from git history
/// (services/marketing/meta_app_events_service.dart before this commit) and put
/// `facebook_app_events` back in pubspec.yaml.
class MetaAppEventsService {
  static final MetaAppEventsService _instance = MetaAppEventsService._();
  static MetaAppEventsService get instance => _instance;

  MetaAppEventsService._();

  /// Always false: there is no SDK to initialize.
  bool get isInitialized => false;

  Future<void> initialize() async {
    if (kDebugMode) debugPrint('meta: dormant in this build, initialize() is a no-op');
  }

  Future<void> setCollectionEnabled(bool enabled) async {}

  Future<void> setAdvertiserTracking({required bool enabled}) async {}

  Future<void> setUserId(String? userId) async {}

  Future<void> setUserData({
    String? email,
    String? firstName,
    String? lastName,
  }) async {}

  Future<void> clearUser() async {}

  Future<void> trackEvent(
    String eventName, {
    Map<String, Object?>? params,
    bool isSubscriptionPurchase = false,
  }) async {}

  Future<void> flush() async {}
}
