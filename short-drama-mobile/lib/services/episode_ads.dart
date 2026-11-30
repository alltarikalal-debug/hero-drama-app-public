import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'app_config_service.dart';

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

  int _changes = 0;
  DateTime? _lastShown;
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
    if (Platform.isAndroid) {
      return cfg.interstitialAndroidUnitId.isNotEmpty
          ? cfg.interstitialAndroidUnitId
          : _testAndroid;
    }
    return cfg.interstitialIosUnitId.isNotEmpty
        ? cfg.interstitialIosUnitId
        : _testIos;
  }

  Future<void> onEpisodeChanged({
    required VoidCallback pause,
    required VoidCallback resume,
  }) async {
    try {
      final cfg = AppConfigService.instance;
      _changes++;
      if (!(Platform.isAndroid || Platform.isIOS)) return;
      if (!shouldShow(
        changeCount: _changes,
        every: cfg.interstitialEveryEpisodes,
        now: DateTime.now(),
        lastShown: _lastShown,
        minGap: Duration(seconds: cfg.interstitialMinGapSeconds),
        showing: _showing,
        enabled: cfg.interstitialEnabled,
      )) {
        return;
      }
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
                _lastShown = DateTime.now();
                pause();
              },
              onAdDismissedFullScreenContent: (ad) {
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
