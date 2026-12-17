import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../presentation/pricing/widgets/animated_paywall_collage.dart';
import 'revenuecat_service.dart';

/// Preloads RevenueCat offerings during splash / onboarding so the paywall
/// opens instantly instead of waiting on network calls.
/// What the store has told us, or that it has not told us yet.
enum PaywallAvailability { none, unknown, available }

class PaywallPreloadService {
  PaywallPreloadService._();
  static final PaywallPreloadService instance = PaywallPreloadService._();

  Offering? _cachedOffering;
  bool _isPreloading = false;
  Future<void>? _preloadFuture;

  Offering? get cachedOffering => _cachedOffering;
  bool get hasCachedOffering => _cachedOffering != null;

  /// Whether the store returned anything at all to sell.
  ///
  /// One availability flag, derived from the offering itself: every upgrade
  /// entry point renders only when it is true. A paywall with no packages is
  /// a dead end, and there is no fallback price list anywhere on purpose -
  /// a price we invent is worse than no price.
  @visibleForTesting
  bool? debugHasOfferingOverride;

  /// Three states, because one bool collapsed two different facts.
  ///
  /// The defect this replaces: hasOffering was false whenever no offering was
  /// cached, which is equally true before the store has answered and when the
  /// store has answered that it has nothing. On a cold or offline start every
  /// upgrade control disappeared with no error and no way to ask again, and a
  /// network failure read as "nothing to sell".
  PaywallAvailability get availability {
    final override = debugHasOfferingOverride;
    if (override != null) {
      return override ? PaywallAvailability.available : PaywallAvailability.none;
    }
    // No key: this build has nothing to sell and never will, known
    // synchronously before any network call, so the controls do not flap.
    final keyOverride = debugHasKeyOverride;
    final hasKey = keyOverride ?? RevenueCatService.hasConfiguredKey;
    if (!hasKey) return PaywallAvailability.none;
    // Key present but no answer yet, or the last attempt failed: unknown, not
    // none. A timeout, an error or an offline device is not the store saying
    // it has nothing.
    if (!_answered) return PaywallAvailability.unknown;
    final o = _cachedOffering;
    final hasPackages = _answeredOnce ? _hasPackages : (o?.availablePackages.isNotEmpty ?? false);
    return hasPackages
        ? PaywallAvailability.available
        : PaywallAvailability.none;
  }

  bool _answeredOnce = false;
  bool _lastAttemptFailed = false;
  bool _hasPackages = false;

  /// Test seams for the derivation: the key check and the store's answer are
  /// the two inputs, and both are set here rather than faked through a real
  /// Offering.
  @visibleForTesting
  bool? debugHasKeyOverride;

  @visibleForTesting
  void debugRecordAnswer({required bool hasPackages}) {
    _answeredOnce = true;
    _lastAttemptFailed = false;
    _hasPackages = hasPackages;
    _publish();
  }

  @visibleForTesting
  void debugRecordFailure() {
    _lastAttemptFailed = true;
    _publish();
  }
  bool get _answered => _answeredOnce && !_lastAttemptFailed;

  /// For the call sites that only ask "may I show an upgrade control": true
  /// for available and for unknown. A viewer whose store has not answered yet
  /// must not be shown an app that offers nothing; the control resolves when
  /// tapped.
  bool get showsUpgradeControls => availability != PaywallAvailability.none;

  /// The old single-flag question, now derived: only an answered, non-empty
  /// offering counts as an offering.
  bool get hasOffering => availability == PaywallAvailability.available;

  /// Surfaces listen to this, so a late answer restores the controls without
  /// a restart.
  final ValueNotifier<PaywallAvailability> availabilityNotifier =
      ValueNotifier<PaywallAvailability>(PaywallAvailability.unknown);

  void _publish() => availabilityNotifier.value = availability;

  void setCachedOffering(Offering? offering) {
    _cachedOffering = offering;
  }

  /// Fetches and caches the current offering. Safe to call multiple times.
  Future<void> preload({bool forceRefresh = false}) {
    if (!forceRefresh && _cachedOffering != null) {
      return Future.value();
    }
    _preloadFuture ??= _doPreload(forceRefresh: forceRefresh);
    return _preloadFuture!.whenComplete(() => _preloadFuture = null);
  }

  Future<void> _doPreload({required bool forceRefresh}) async {
    if (_isPreloading) return;
    _isPreloading = true;
    // Warm the animated paywall background posters ahead of open.
    AnimatedPaywallCollage.precacheImages();
    try {
      final offering = await RevenueCatService.getOfferingWithPaywall(
        forceRefresh: forceRefresh,
        useCache: false,
      );
      _answeredOnce = true;
      _lastAttemptFailed = false;
      _hasPackages = offering?.availablePackages.isNotEmpty ?? false;
      _publish();
      if (offering != null) {
        _cachedOffering = offering;
        debugPrint('✅ Paywall offering preloaded');
      }
    } catch (e) {
      // An error, a timeout or an offline device is not the store saying it
      // has nothing to sell. The state stays unknown, so the controls stay and
      // resolve on a tap.
      _lastAttemptFailed = true;
      _publish();
      debugPrint('⚠️ PaywallPreloadService: $e');
    } finally {
      _isPreloading = false;
    }
  }

  /// Refreshes the cache in the background without blocking callers.
  void refreshInBackground() {
    preload(forceRefresh: true).ignore();
  }
}
