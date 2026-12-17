import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../core/ads_config.dart';
import '../core/hero_config.dart';
import 'app_config_service.dart';
import 'hero/hero_events.dart';
import 'player/playback_session.dart';
import 'consent/ad_consent.dart';

/// One sudden interstitial between episodes (YouTube style), one ad at a
/// time. Frequency and unit IDs come from the dashboard. Until real unit IDs
/// are set, Google's official TEST interstitial units are used.
/// Skippability is decided by the AdMob ad itself (policy: the user can close
/// it after its countdown); this code never forces or hides the close button.
class EpisodeAds {
  EpisodeAds._();
  static final EpisodeAds instance = EpisodeAds._();


  bool _showing = false;
  bool _sdkReady = false;
  /// When the last interstitial actually went up. The dashboard's minimum gap
  /// is measured from here.
  DateTime? _lastShownAt;

  /// Tests only: the test host is Linux, so pretend the platform can show ads.
  @visibleForTesting
  static bool? mobileOverrideForTest;

  /// Tests only: replaces the AdMob call so a test can watch the decision
  /// without an ad SDK on the host.
  @visibleForTesting
  static Future<void> Function({required VoidCallback pause, required VoidCallback resume})?
      showOverrideForTest;

  /// Tests only: replaces the SDK call itself, so the contract around the ad
  /// (pause while it is on screen, resume exactly once on every way out) can be
  /// exercised without an ad SDK on the host.
  @visibleForTesting
  static Future<void> Function({
    required VoidCallback onShown,
    required VoidCallback onDone,
  })? adRunForTest;

  /// The guard for an interstitial that is on screen and never reports that it
  /// closed. Past it the player resumes once and the viewer is told the ad did
  /// not arrive.
  ///
  /// It is deliberately not a cap on how long an interstitial is on screen: the
  /// AdMob SDK gives the app no way to bound that. The creative decides the
  /// length and AdMob policy gives the viewer the close control; nothing here
  /// can shorten it or extend it, so nothing here pretends to. A thirty-second
  /// cap would be a number in a config file that no ad ever obeyed.
  @visibleForTesting
  static Duration showBound = const Duration(minutes: 2);

  /// Tests only: which episodes have been marked as having had their ad.
  @visibleForTesting
  Set<String> get markedEpisodesForTest => _doneEpisodes;

  /// Tests only: forget every episode, the armed trigger and the last ad time.
  @visibleForTesting
  void resetForTest() {
    _doneEpisodes.clear();
    _armedEpisode = null;
    _triggerAtSec = -1;
    _lastShownAt = null;
  }
  bool get isShowing => _showing;

  /// Pure frequency rule (unit-tested): show on every Nth change, never
  /// closer than [minGap] to the previous ad, never while one is showing.
  static bool shouldShow({
    required int changeCount,
    required int every,
    required DateTime now,
    DateTime? lastShown,
    Duration minGap = Duration.zero,
    bool showing = false,
    bool enabled = true,
  }) {
    if (!enabled || showing || every < 1) return false;
    if (changeCount % every != 0) return false;
    if (lastShown != null && now.difference(lastShown) < minGap) return false;
    return true;
  }

  String get _unitId => AdsConfig.interstitialUnit;

  /// Whether this viewer may be shown an interstitial at all. Pure, so the
  /// rule is asserted directly instead of inferred from a hidden flag.
  static bool allowsInterstitial({required bool isVip}) => !isVip;

  // ---- Player ad rule (owner decision, Dec 1) --------------------------
  // Exactly ONE Google AdMob interstitial per episode, at a random moment
  // inside the episode, never at the very start and never in the last part.
  // No other ad is shown inside the player. Change the window here.
  static const double kEarliestFraction = 0.15;
  static const double kLatestFraction = 0.85;
  static const int kEarliestSeconds = 8;

  final Set<String> _doneEpisodes = {};

  /// True once an episode has been marked as having had its ad. Used by tests
  /// to prove an interstitial never got as far as being scheduled.
  @visibleForTesting
  bool hasMarkedAnyEpisodeForTest() => _doneEpisodes.isNotEmpty;
  String? _armedEpisode;
  int _triggerAtSec = -1;

  /// Random trigger second for an episode of [durationSec] seconds (pure,
  /// unit-tested). Short clips use the midpoint.
  static int pickTriggerSecond(int durationSec, math.Random rnd) {
    if (durationSec <= 0) return -1;
    if (durationSec < 20) return durationSec ~/ 2;
    final lo = math.max(kEarliestSeconds, (durationSec * kEarliestFraction).round());
    final hi = math.max(lo + 1, (durationSec * kLatestFraction).round());
    return lo + rnd.nextInt(hi - lo);
  }

  /// Called from the player's position ticks. Shows the single interstitial
  /// once the random moment is reached; at most once per episode.
  Future<void> onPosition({
    required String episodeId,
    required int positionSec,
    required int durationSec,
    required VoidCallback pause,
    required VoidCallback resume,
    VoidCallback? onUnavailable,
    int episodeNumber = 99,
    bool isVip = false,
  }) async {
    if (durationSec <= 0 || _doneEpisodes.contains(episodeId)) return;
    // A mini player is not the player: an interstitial belongs to the
    // full-screen episode, and firing one over the tab bar would interrupt
    // whatever the viewer moved on to.
    if (PlaybackSession.instance.isMini) return;
    // VIP is ad-free, the same way banners already are: no flag, no setting,
    // no dashboard value can put an interstitial in front of a paying viewer.
    // The first ad of a series still comes at episode ads.fromEpisode.
    if (!allowsInterstitial(isVip: isVip)) return;
    if (episodeNumber < HeroConfig.adsFromEpisode) return;
    if (_armedEpisode != episodeId) {
      _armedEpisode = episodeId;
      // 'mid' (default, owner's choice): one random moment inside the episode.
      // 'break': the natural break at the very end of the episode.
      _triggerAtSec = HeroConfig.adPlacement == 'break'
          ? math.max(1, durationSec - 2)
          : pickTriggerSecond(durationSec, math.Random());
    }
    if (positionSec < _triggerAtSec) return;
    // The dashboard's frequency controls decide whether this episode gets the
    // ad: one every `everyEpisodes` episodes, never closer than `minGapSeconds`
    // to the last one, never while one is showing. Same rule the unit tests
    // assert, so the live path and the rule cannot drift apart.
    final cfg = AppConfigService.instance;
    final now = DateTime.now();
    final allowed = shouldShow(
      changeCount: episodeNumber,
      every: cfg.interstitialEveryEpisodes,
      now: now,
      lastShown: _lastShownAt,
      minGap: Duration(seconds: cfg.interstitialMinGapSeconds),
      showing: _showing,
      enabled: cfg.interstitialEnabled,
    );
    if (!allowed) return;
    if (!(mobileOverrideForTest ?? (Platform.isAndroid || Platform.isIOS))) return;
    _doneEpisodes.add(episodeId);
    _lastShownAt = now;
    if (showOverrideForTest != null) {
      await showOverrideForTest!(pause: pause, resume: resume);
      return;
    }
    await _show(pause: pause, resume: resume, onUnavailable: onUnavailable);
  }

  Future<void> _show({
    required VoidCallback pause,
    required VoidCallback resume,
    VoidCallback? onUnavailable,
  }) async {
    // The player is paused from the moment the ad reports that it is on
    // screen, so every path out of here has to resume it, once, and say so
    // when the ad did not arrive: a throw from show() or an ad that never
    // reported left a paused player with nothing on screen and no message.
    var paused = false;
    var resumed = false;
    void resumeOnce() {
      if (resumed) return;
      resumed = true;
      if (paused) resume();
    }

    void giveUp() {
      if (!paused || resumed) return;
      resumeOnce();
      onUnavailable?.call();
    }

    try {
      _showing = true;
      await _runAd(
        onShown: () {
          paused = true;
          pause();
        },
        onDone: resumeOnce,
      ).timeout(showBound, onTimeout: () {});
      // The ad showed and never reported that it was over.
      giveUp();
    } catch (e) {
      debugPrint('[EpisodeAds] $e');
      giveUp();
    } finally {
      _showing = false;
    }
  }

  /// The ad itself, isolated so the contract around it can be tested without an
  /// ad SDK on the host. [onShown] fires when the ad is actually on screen;
  /// [onDone] fires when it is over, however it ended.
  Future<void> _runAd({
    required VoidCallback onShown,
    required VoidCallback onDone,
  }) async {
    final override = adRunForTest;
    if (override != null) return override(onShown: onShown, onDone: onDone);
    if (!_sdkReady) {
      await MobileAds.instance.initialize();
      _sdkReady = true;
    }
    final done = Completer<void>();
    await InterstitialAd.load(
      adUnitId: _unitId,
      request: await AdConsent.request(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdShowedFullScreenContent: (_) {
              HeroEvents.adShown('interstitial');
              onShown();
            },
            onAdDismissedFullScreenContent: (ad) {
              HeroEvents.adCompleted('interstitial');
              ad.dispose();
              onDone();
              if (!done.isCompleted) done.complete();
            },
            onAdFailedToShowFullScreenContent: (ad, e) {
              ad.dispose();
              onDone();
              if (!done.isCompleted) done.complete();
            },
          );
          ad.show();
        },
        onAdFailedToLoad: (e) {
          debugPrint('[EpisodeAds] load failed: ${e.message}');
          if (!done.isCompleted) done.complete();
        },
      ),
    );
    await done.future;
  }
}
