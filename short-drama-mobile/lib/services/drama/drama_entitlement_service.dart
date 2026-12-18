import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../qa/test_flags.dart';
import '../../models/drama/episode_model.dart';
import '../../models/drama/series_model.dart';
import '../../services/app_config_service.dart';
import '../../services/firebase/remote_config_service.dart';
import '../../services/marketing/marketing_event_names.dart';
import '../../providers/app/user_provider.dart';

/// How strictly playback is gated for non-VIP users (Firebase RC driven).
enum PremiumPlaybackMode {
  /// No paywall gate beyond per-episode VIP/coin locks.
  disabled,

  /// Only `isVipOnly` content requires VIP.
  premiumContentOnly,

  /// Every play action requires VIP.
  allPlayback,
}

/// The action needed to watch a locked episode.
enum EpisodeAccess {
  /// Playable now (free, unlocked, or VIP user).
  playable,

  /// Requires a VIP subscription (paywall).
  vipRequired,

  /// Can be unlocked by spending coins.
  coinLocked,
}

/// Central entitlement rules for DramaNow — toggled via Firebase Remote Config.
class DramaEntitlementService {
  DramaEntitlementService._();
  static final DramaEntitlementService instance = DramaEntitlementService._();

  PremiumPlaybackMode get playbackMode {
    // The backend is authoritative (it enforces this mode with 403s on
    // /playback): prefer the value from GET /config once loaded, and only
    // fall back to the Firebase Remote Config string before that.
    final backendRaw = AppConfigService.instance.isLoaded
        ? AppConfigService.instance.premiumPlaybackMode
        : '';
    final raw = (backendRaw.isNotEmpty
            ? backendRaw
            : RemoteConfigService.instance.premiumPlaybackMode)
        .trim()
        .toLowerCase();
    return switch (raw) {
      'all' || 'all_playback' => PremiumPlaybackMode.allPlayback,
      'premium' ||
      'premium_content' ||
      'premium_only' =>
        PremiumPlaybackMode.premiumContentOnly,
      _ => PremiumPlaybackMode.disabled,
    };
  }

  bool get showVipBadges => RemoteConfigService.instance.premiumShowProBadges;

  bool isEffectivelyVip(bool isVip) => TestFlags.forceProForTest || isVip;

  /// Whole-series VIP gate (used before opening a VIP-only series).
  bool requiresVipForSeries(SeriesModel series, bool isVip) {
    if (isEffectivelyVip(isVip)) return false;
    if (playbackMode == PremiumPlaybackMode.allPlayback) return true;
    return series.isVipOnly;
  }

  /// What is needed to watch [episode].
  EpisodeAccess accessFor(EpisodeModel episode, bool isVip) {
    if (isEffectivelyVip(isVip)) return EpisodeAccess.playable;
    if (episode.isUnlocked && playbackMode != PremiumPlaybackMode.allPlayback) {
      return EpisodeAccess.playable;
    }
    if (playbackMode == PremiumPlaybackMode.allPlayback) {
      return EpisodeAccess.vipRequired;
    }
    if (episode.isVipOnly) return EpisodeAccess.vipRequired;
    if (episode.coinCost > 0 && !episode.isUnlocked) {
      return EpisodeAccess.coinLocked;
    }
    return EpisodeAccess.playable;
  }

  bool shouldShowVipBadge({required bool isVipOnly, required bool isVip}) {
    if (!showVipBadges) return false;
    if (isEffectivelyVip(isVip)) return false;
    return isVipOnly;
  }

  /// A VIP-gated action asked for the paywall. There is no paywall in this
  /// build and nothing to sell, so this answers with the state that is already
  /// true: whether the viewer is VIP right now. A caller that gets false shows
  /// whatever lock message it already shows for a locked episode. It stays a
  /// method rather than being deleted so the three player call sites keep their
  /// shape and a future build with purchases has one place to put them back.
  Future<bool> presentPaywall(
    BuildContext context, {
    String trigger = PaywallTrigger.allPlayback,
  }) async {
    if (!context.mounted) return false;
    return isEffectivelyVip(context.read<UserProvider>().isPro);
  }

  bool hasPlayableVideo(EpisodeModel episode) =>
      (episode.videoUrl ?? '').trim().isNotEmpty;
}
