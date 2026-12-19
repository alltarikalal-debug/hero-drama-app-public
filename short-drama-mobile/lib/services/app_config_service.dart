import 'package:flutter/foundation.dart';

import '../core/app_knobs.dart';
import '../core/hero_config.dart';
import '../presentation/legal/legal_config.dart';
import 'package:drama_now/services/api/api_client.dart';

/// Remote app configuration from `GET /api/v1/config` (public).
///
/// Loaded once at startup (fire-and-forget from bootstrap). Every getter
/// falls back to a safe default when the config has not loaded yet or the
/// request failed, so the player behaves exactly as before offline.
class AppConfigService {
  AppConfigService._();
  static final AppConfigService instance = AppConfigService._();

  Map<String, dynamic> _features = const {};
  Map<String, dynamic> _player = const {};
  Map<String, dynamic> _visual = const {};
  Map<String, dynamic> _economy = const {};
  bool _maintenanceMode = false;
  bool _paywallDailyCap = true;
  String? _maintenanceMessage;
  String _premiumPlaybackMode = '';
  Map<String, dynamic> _promo = const {};
  Map<String, dynamic> _ads = const {};
  Map<String, dynamic> _push = const {};
  Map<String, dynamic> _brand = const {};
  Map<String, dynamic> _exp = const {};
  Map<String, dynamic> _bubbles = const {};
  // Off by default: the preset phrases are not other people's reactions, and a
  // remote config that says nothing must not turn them on.
  bool get expDanmaku => (_exp['danmakuEnabled'] as bool?) ?? false;
  bool get expDailyHub => (_exp['dailyHubEnabled'] as bool?) ?? true;
  int get expDanmakuGapSeconds => ((_exp['danmakuGapSeconds'] as num?)?.toInt() ?? 9).clamp(4, 120);
  int? get expPeakHour {
    final h = (_exp['peakHour'] as num?)?.toInt() ?? 0;
    return h >= 1 && h <= 23 ? h : null;
  }

  int? get expFeaturedSeriesId {
    final h = (_exp['featuredSeriesId'] as num?)?.toInt() ?? 0;
    return h > 0 ? h : null;
  }

  List<int> get expWatcherSeconds {
    final w = _exp['watcherSeconds'];
    return w is List ? [for (final x in w) if (x is num && x > 0) x.toInt()] : const [];
  }

  bool _loaded = false;

  bool get isLoaded => _loaded;

  Future<void> load() async {
    try {
      final data = await ApiClient.instance.get('/config');
      _maintenanceMode = (data['maintenanceMode'] as bool?) ?? false;
      final msg = data['maintenanceMessage'];
      _maintenanceMessage = (msg is String && msg.isNotEmpty) ? msg : null;
      _premiumPlaybackMode = (data['premiumPlaybackMode'] as String?) ?? '';
      // Moved out of `features` to the root of the body.
      _paywallDailyCap = (data['paywallDailyCap'] as bool?) ?? true;
      final features = data['features'];
      if (features is Map) {
        _features = Map<String, dynamic>.from(features);
      }
      final player = data['player'];
      if (player is Map) _player = Map<String, dynamic>.from(player);
      final visual = data['visual'];
      if (visual is Map) _visual = Map<String, dynamic>.from(visual);
      final ads = data['ads'];
      if (ads is Map) _ads = Map<String, dynamic>.from(ads);
      final push = data['push'];
      if (push is Map) _push = Map<String, dynamic>.from(push);
      final exp = data['experience'];
      if (exp is Map) _exp = Map<String, dynamic>.from(exp);
      final bubbles = data['bubbles'];
      if (bubbles is Map) _bubbles = Map<String, dynamic>.from(bubbles);
      final brand = data['brand'];
      if (brand is Map) _brand = Map<String, dynamic>.from(brand);
      final promo = data['promo'];
      if (promo is Map) _promo = Map<String, dynamic>.from(promo);
      HeroConfig.apply(data['hero']);
      final economy = data['economy'];
      if (economy is Map) _economy = Map<String, dynamic>.from(economy);
      _loaded = true;
      try {
        final lg = await ApiClient.instance.get('/legal');
        LegalConfig.applyRemote(lg);
      } catch (_) {/* bundled legal text stays */}
    } catch (_) {
      // Keep defaults: all features ON.
    }
  }

  /// Feature flag lookup; defaults to ON when unknown / not loaded.
  bool feature(String key) {
    final v = _features[key];
    if (v is bool) return v;
    return true;
  }

  // ---- Interstitial ad (dashboard: App Settings) ----
  bool get interstitialEnabled =>
      (_ads['interstitialEnabled'] as bool?) ?? true;
  int get interstitialEveryEpisodes {
    // Shipped default: an ad on every episode (owner, 05:36). The dashboard
    // field stays, so raising it needs no rebuild.
    final n = (_ads['everyEpisodes'] as num?)?.toInt() ?? 1;
    return n < 1 ? 1 : n;
  }

  int get interstitialMinGapSeconds =>
      (_ads['minGapSeconds'] as num?)?.toInt() ?? 0;
  /// Test seam: apply a `visual` block without a network load.
  @visibleForTesting
  void applyVisualForTest(Map<String, dynamic> visual) =>
      _visual = Map<String, dynamic>.from(visual);

  /// Test seam: apply a `bubbles` block without a network load.
  @visibleForTesting
  void applyBubblesForTest(Map<String, dynamic> bubbles) =>
      _bubbles = Map<String, dynamic>.from(bubbles);

  /// Seconds between poster-bubble spawn rolls.
  ///
  /// `bubbles.checkSeconds` from GET /config, default 15, bounded 5 to 600 by
  /// the dashboard. The compile-time knob is the fallback, not the source: the
  /// app used to read only the knob, so the value he set in the dashboard never
  /// reached the phone.
  int get bubbleCheckSeconds {
    final v = _bubbles['checkSeconds'];
    final n = v is num ? v.toInt() : AppKnobs.bubbleCheckSeconds;
    if (n < 5) return 5;
    if (n > 600) return 600;
    return n;
  }

  /// Test seam: apply the root `paywallDailyCap` without a network load.
  @visibleForTesting
  void applyPaywallDailyCapForTest(bool on) => _paywallDailyCap = on;

  /// Test seam: apply a `features` block without a network load.
  @visibleForTesting
  void applyFeaturesForTest(Map<String, dynamic> features) =>
      _features = Map<String, dynamic>.from(features);

  /// Test seam: apply an `ads` block without a network load.
  @visibleForTesting
  void applyAdsForTest(Map<String, dynamic> ads) => _ads = Map<String, dynamic>.from(ads);

  /// Test seam: apply the `experiments` block without a network load, so a case
  /// can prove what the flag does when it is explicitly turned on.
  @visibleForTesting
  void applyExperimentsForTest(Map<String, dynamic> exp) =>
      _exp = Map<String, dynamic>.from(exp);

  String get interstitialAndroidUnitId =>
      '${_ads['androidUnitId'] ?? ''}'.trim();
  /// Unused on purpose: the app has no iOS ad-unit path yet (AdsConfig's build
  /// defines are Android only), so nothing calls this. Wiring it means adding
  /// an ADMOB_INTERSTITIAL_IOS define and an `_pick` step for iOS in AdsConfig.
  String get interstitialIosUnitId => '${_ads['iosUnitId'] ?? ''}'.trim();

  /// OneSignal App ID entered in the dashboard ('' when not set).
  String get oneSignalAppId => '${_push['oneSignalAppId'] ?? ''}'.trim();

  // ---- HERO DRAMA watermark on the player (dashboard: Visual & Theme) ----
  bool get brandWatermarkEnabled =>
      (_brand['watermarkEnabled'] as bool?) ?? true;
  double get brandWatermarkOpacity {
    final n = (_brand['watermarkOpacityPct'] as num?)?.toDouble() ?? 35;
    return (n.clamp(5, 100)) / 100.0;
  }

  /// Logo width as a fraction of screen width.
  double get brandWatermarkSize {
    final n = (_brand['watermarkSizePct'] as num?)?.toDouble() ?? 12;
    return (n.clamp(4, 40)) / 100.0;
  }

  bool get sponsorsEnabled => feature('sponsors');
  bool get promoEnabled => feature('promo');

  /// Seconds between promo banners (dashboard setting, default 10, min 5).
  int get promoIntervalSeconds {
    final v = _promo['intervalSeconds'];
    final n = v is num ? v.toInt() : 10;
    return n < 5 ? 5 : n;
  }

  bool get captionsEnabled => feature('captions');
  bool get maintenanceMode => _maintenanceMode;

  /// Operator-set banner text for the MaintenanceScreen (round 4), from
  /// GET /config `maintenanceMessage`; null when unset.
  String? get maintenanceMessage => _maintenanceMessage;

  /// Shorts vertical feed flag (round 4), GET /config `features.shorts`.
  bool get shortsEnabled => feature('shorts');

  /// Launch-paywall frequency cap (top-level `paywallDailyCap` in GET
  /// /config, no longer a `features` flag): defaults to ON when the config has
  /// not loaded or the request failed.
  bool get paywallDailyCap => _paywallDailyCap;

  /// `premium_playback_mode` from `GET /config` (`disabled` |
  /// `premium_content` | `all_playback`); '' when not loaded yet.
  String get premiumPlaybackMode => _premiumPlaybackMode;

  int get skipIntroWindowSeconds =>
      (_player['skipIntroWindowSeconds'] as num?)?.toInt() ?? 90;
  int get skipIntroToSeconds =>
      (_player['skipIntroToSeconds'] as num?)?.toInt() ?? 75;
  int get autoNextCountdownSeconds =>
      (_player['autoNextCountdownSeconds'] as num?)?.toInt() ?? 5;

  int get defaultThemePreset =>
      (_visual['defaultThemePreset'] as num?)?.toInt() ?? 6;
  bool get confettiEnabled => (_visual['confettiEnabled'] as bool?) ?? true;
  bool get hapticsEnabled => (_visual['hapticsEnabled'] as bool?) ?? true;

  String? get accentColorOverride {
    final v = _visual['accentColorOverride'];
    if (v is String && v.isNotEmpty) return v;
    return null;
  }

  int get episodeUnlockCoinCost =>
      (_economy['episodeUnlockCoinCost'] as num?)?.toInt() ?? 0;
  int get wheelFreeSpinsPerDay =>
      (_economy['wheelFreeSpinsPerDay'] as num?)?.toInt() ?? 0;

  /// Weekly offer discount, clamped the way the server clamps it: never 100, so
  /// the featured item is never free.
  int get weeklyOfferDiscountPercent {
    final raw = (_economy['offerDiscountPercent'] as num?)?.toInt() ?? 30;
    return raw.clamp(1, 90);
  }
}
