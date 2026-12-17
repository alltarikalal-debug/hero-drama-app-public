import 'dart:async';
import '../core/ads_config.dart';
import 'hero/hero_events.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'drama/drama_service.dart';
import 'player/playback_session.dart';
import 'consent/ad_consent.dart';

/// What a rewarded-ad attempt actually produced. The claim only runs on
/// [earned]; the other two get their own words in the UI.
enum RewardedAdOutcome {
  /// The user watched far enough to earn the reward.
  earned,

  /// The ad played and the user closed it before the reward point.
  dismissedEarly,

  /// No ad could be shown: ads off in this build, no ad unit id, the load
  /// failed twice, or the ad failed to open.
  unavailable,
}

class AdmobService {
  static final AdmobService _instance = AdmobService._internal();
  static AdmobService get instance => _instance;
  AdmobService._internal();

  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;
  bool _isInitialized = false;
  bool _isLoading = false;
  bool _isLoadingRewarded = false;
  Completer<bool>? _rewardedLoadCompleter;
  Completer<bool>? _loadCompleter;

  /// Remote Config's is_ad_enabled defaults to false when nothing is published,
  /// which silently killed all ads. Master switch now lives in AdsConfig.
  bool get isAdsEnabled => AdsConfig.enabled;

  /// All unit ids come from [AdsConfig], the single place to fill in.
  String get rewardedAdUnitId => AdsConfig.rewardedUnit;

  bool get isRewardedReady => _rewardedAd != null;

  String get interstitialAdUnitId => AdsConfig.interstitialUnit;

  String get bannerAdUnitId => AdsConfig.bannerUnit;

  bool get _hasAdUnitIds =>
      interstitialAdUnitId.isNotEmpty && bannerAdUnitId.isNotEmpty;

  Future<void> initialize() async {
    if (_isInitialized) return;
    if (!isAdsEnabled) {
      debugPrint('[AdMob] Ads disabled via Remote Config');
      return;
    }
    // No unit id, no SDK: the load paths already refuse to request an ad with an
    // empty id, but initialisation used to run regardless, so a config with ads
    // enabled and no ids started the SDK at launch to serve nothing. The guard
    // belongs here, where it stops the work rather than after it.
    if (interstitialAdUnitId.isEmpty && rewardedAdUnitId.isEmpty) {
      debugPrint('[AdMob] No ad unit ids configured: not initializing the SDK');
      return;
    }
    if (AdsConfig.isTest) {
      debugPrint('[AdMob] TEST ids in use: fill lib/core/ads_config.dart');
    }

    debugPrint('[AdMob] Initializing MobileAds SDK...');
    await MobileAds.instance.initialize();
    _isInitialized = true;
    debugPrint('[AdMob] SDK initialized');
    loadInterstitialAd();
    loadRewardedAd();
  }

  Future<bool> loadRewardedAd() async {
    if (!isAdsEnabled || rewardedAdUnitId.isEmpty) return Future.value(false);
    if (_rewardedAd != null) return Future.value(true);
    // A second caller joins the load already in flight. It used to be told
    // "false" immediately, which read as "no ad" while an ad was on its way —
    // and made the retry below look like a second failure.
    final inFlight = _rewardedLoadCompleter;
    if (_isLoadingRewarded && inFlight != null && !inFlight.isCompleted) {
      return inFlight.future;
    }

    _isLoadingRewarded = true;
    final completer = Completer<bool>();
    _rewardedLoadCompleter = completer;
    debugPrint('[AdMob] Loading rewarded ad...');
    RewardedAd.load(
      adUnitId: rewardedAdUnitId,
      request: await AdConsent.request(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _isLoadingRewarded = false;
          _rewardedLoadCompleter = null;
          debugPrint('[AdMob] Rewarded ad loaded');
          if (!completer.isCompleted) completer.complete(true);
        },
        onAdFailedToLoad: (error) {
          debugPrint('[AdMob] Rewarded failed to load: ${error.message}');
          _rewardedAd = null;
          _isLoadingRewarded = false;
          _rewardedLoadCompleter = null;
          if (!completer.isCompleted) completer.complete(false);
        },
      ),
    );
    return completer.future;
  }

  /// Shows a rewarded ad. The three outcomes used to be one `false`, which the
  /// UI could only answer with "ad not available": a user who closed the ad
  /// early was told ads were broken, and a load that failed once was a dead
  /// end. Loads on demand if not preloaded, and retries the load once.
  Future<RewardedAdOutcome> showRewardedAd({
    Duration timeout = const Duration(seconds: 12),
  }) async {
    if (!isAdsEnabled || rewardedAdUnitId.isEmpty) {
      return RewardedAdOutcome.unavailable;
    }
    // A rewarded ad is full-screen: the mini player must not keep playing
    // its audio behind it. It stays paused afterwards, the viewer's call.
    PlaybackSession.instance.pauseForAd();

    if (_rewardedAd == null) {
      var loaded = await loadRewardedAd().timeout(
        timeout,
        onTimeout: () => false,
      );
      if (!loaded) {
        // One retry. A rewarded load fails routinely on a cold start or a slow
        // network, and that first failure used to be the end of the path.
        loaded = await loadRewardedAd().timeout(
          timeout,
          onTimeout: () => false,
        );
      }
      if (!loaded || _rewardedAd == null) return RewardedAdOutcome.unavailable;
    }

    final ad = _rewardedAd!;
    _rewardedAd = null;
    var earned = false;
    final completer = Completer<RewardedAdOutcome>();

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => HeroEvents.adShown('rewarded'),
      onAdDismissedFullScreenContent: (ad) {
        if (earned) HeroEvents.adCompleted('rewarded');
        ad.dispose();
        loadRewardedAd();
        if (!completer.isCompleted) {
          completer.complete(earned
              ? RewardedAdOutcome.earned
              : RewardedAdOutcome.dismissedEarly);
        }
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('[AdMob] Rewarded failed to show: ${error.message}');
        ad.dispose();
        loadRewardedAd();
        if (!completer.isCompleted) {
          completer.complete(RewardedAdOutcome.unavailable);
        }
      },
    );

    // F6 client follow-up (C2 (f)): mint the server ad-session token as
    // the ad starts. The token's age is the server's dwell evidence and
    // DramaService.claimAdReward presents it once the reward is earned,
    // so it must be requested now — not at claim time. Fire-and-forget:
    // a failed mint only means the claim carries no token, which the
    // server refuses honestly rather than paying a bare claim.
    unawaited(DramaService.instance.beginAdSession());

    await ad.show(
      onUserEarnedReward: (ad, reward) {
        debugPrint('[AdMob] Reward earned: ${reward.amount}');
        earned = true;
      },
    );
    // The dismissal completer had no bound of its own, while the interstitial
    // path waits 8 seconds: an ad that never reported back left the claim
    // waiting on a spinner that could not resolve. Two minutes is the bound
    // the in-player ad already uses; past it the claim ends as unavailable,
    // which is the outcome the caller turns into a message.
    return boundDismissal(completer.future);
  }

  /// The bound on the ad's own dismissal report. Past it the claim ends as
  /// [RewardedAdOutcome.unavailable] instead of waiting on a spinner that can
  /// never resolve. Two minutes is the bound the in-player ad already uses.
  static const Duration rewardedDismissalBound = Duration(minutes: 2);

  /// [rewardedDismissalBound] applied to any report future. Kept separate from
  /// the SDK call so the bound itself can be asserted on a host with no ads.
  @visibleForTesting
  static Future<RewardedAdOutcome> boundDismissal(
    Future<RewardedAdOutcome> report, {
    Duration bound = rewardedDismissalBound,
  }) =>
      report.timeout(bound, onTimeout: () => RewardedAdOutcome.unavailable);

  Future<bool> loadInterstitialAd() async {
    if (!isAdsEnabled || !_hasAdUnitIds) return Future.value(false);
    if (_interstitialAd != null) return Future.value(true);
    if (_isLoading && _loadCompleter != null) return _loadCompleter!.future;

    _isLoading = true;
    _loadCompleter = Completer<bool>();
    final completer = _loadCompleter!;

    debugPrint('[AdMob] Loading interstitial ad...');
    InterstitialAd.load(
      adUnitId: interstitialAdUnitId,
      request: await AdConsent.request(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isLoading = false;
          debugPrint('[AdMob] Interstitial ad loaded successfully');
          if (!completer.isCompleted) completer.complete(true);
        },
        onAdFailedToLoad: (error) {
          debugPrint(
            '[AdMob] Interstitial failed to load: ${error.message} (code: ${error.code})',
          );
          _interstitialAd = null;
          _isLoading = false;
          if (!completer.isCompleted) completer.complete(false);
        },
      ),
    );

    return completer.future;
  }

  Future<bool> showInterstitialAd({
    VoidCallback? onDismissed,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    if (!isAdsEnabled || !_hasAdUnitIds) {
      onDismissed?.call();
      return false;
    }

    if (_interstitialAd == null) {
      debugPrint('[AdMob] Ad not ready, waiting for load...');
      final loaded = await loadInterstitialAd().timeout(
        timeout,
        onTimeout: () {
          debugPrint('[AdMob] Timed out waiting for ad to load');
          return false;
        },
      );
      if (!loaded || _interstitialAd == null) {
        debugPrint('[AdMob] Could not load ad in time, skipping');
        onDismissed?.call();
        return false;
      }
    }

    final completer = Completer<bool>();

    _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (ad) {
        debugPrint('[AdMob] Interstitial ad shown');
      },
      onAdDismissedFullScreenContent: (ad) {
        debugPrint('[AdMob] Interstitial ad dismissed');
        ad.dispose();
        _interstitialAd = null;
        loadInterstitialAd();
        onDismissed?.call();
        if (!completer.isCompleted) completer.complete(true);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('[AdMob] Interstitial failed to show: ${error.message}');
        ad.dispose();
        _interstitialAd = null;
        loadInterstitialAd();
        onDismissed?.call();
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    debugPrint('[AdMob] Showing interstitial ad...');
    await _interstitialAd!.show();
    return completer.future;
  }

  bool get isInterstitialReady => _interstitialAd != null;
}
