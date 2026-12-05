import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../core/hero_config.dart';
import 'app_config_service.dart';
import 'hero/hero_events.dart';

/// One sudden interstitial between episodes (YouTube style), one ad at a
/// time. Frequency and unit IDs come from the dashboard. Until real unit IDs
/// are set, Google's official TEST interstitial units are used.
/// Skippability is decided by the AdMob ad itself (policy: the user can close
/// it after its countdown); this code never forces or hides the close button.
class EpisodeAds {
  EpisodeAds._();
  static final EpisodeAds instance = EpisodeAds._();

  static const _testAndroid = 'ca-app-pub-3940256099942544/1033173712';
  static const _testIos = 'ca-app-pub-3940256099942544/4411468910';

  bool _showing = false;
  bool _sdkReady = false;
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

  String get _unitId {
    final cfg = AppConfigService.instance;
    if (HeroConfig.interstitialUnit.isNotEmpty) return HeroConfig.interstitialUnit;
    if (Platform.isAndroid) {
      return cfg.interstitialAndroidUnitId.isNotEmpty
          ? cfg.interstitialAndroidUnitId
          : _testAndroid;
    }
    return cfg.interstitialIosUnitId.isNotEmpty
        ? cfg.interstitialIosUnitId
        : _testIos;
  }

  // ---- Player ad rule (owner decision, Dec 1) --------------------------
  // Exactly ONE Google AdMob interstitial per episode, at a random moment
  // inside the episode, never at the very start and never in the last part.
  // No other ad is shown inside the player. Change the window here.
  static const double kEarliestFraction = 0.15;
  static const double kLatestFraction = 0.85;
  static const int kEarliestSeconds = 8;

  final Set<String> _doneEpisodes = {};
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
    int episodeNumber = 99,
    bool isVip = false,
  }) async {
    if (durationSec <= 0 || _doneEpisodes.contains(episodeId)) return;
    // Policy (dashboard: Hero settings > Ads): VIP never sees ads, and the
    // first ad of a series comes at episode ads.fromEpisode (default 3).
    if (isVip && HeroConfig.subNoAds) return;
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
    if (_showing || !AppConfigService.instance.interstitialEnabled) return;
    if (!(Platform.isAndroid || Platform.isIOS)) return;
    _doneEpisodes.add(episodeId);
    await _show(pause: pause, resume: resume);
  }

  Future<void> _show({
    required VoidCallback pause,
    required VoidCallback resume,
  }) async {
    try {
      _showing = true;
      if (!_sdkReady) {
        await MobileAds.instance.initialize();
        _sdkReady = true;
      }
      final done = Completer<void>();
      await InterstitialAd.load(
        adUnitId: _unitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdShowedFullScreenContent: (_) {
                HeroEvents.adShown('interstitial');
                pause();
              },
              onAdDismissedFullScreenContent: (ad) {
                HeroEvents.adCompleted('interstitial');
                ad.dispose();
                resume();
                if (!done.isCompleted) done.complete();
              },
              onAdFailedToShowFullScreenContent: (ad, e) {
                ad.dispose();
                resume();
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
      await done.future.timeout(const Duration(minutes: 2), onTimeout: () {});
    } catch (e) {
      debugPrint('[EpisodeAds] $e');
    } finally {
      _showing = false;
    }
  }
}
