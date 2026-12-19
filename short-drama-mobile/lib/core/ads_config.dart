import '../services/app_config_service.dart';
import 'hero_config.dart';

/// THE ONE PLACE for the AdMob account. Every ad call reads from here.
///
/// Each value resolves in this order:
///   1. the dashboard value (HeroConfig, `hero.ads.*`) when non-empty, so the
///      owner can add his ids live, with no new build;
///   2. the older App Settings > Ads unit field (`GET /config` -> `ads.*`) when
///      the Hero form is empty, so a value typed there is not ignored;
///   3. the --dart-define value baked at build time;
///   4. Google's public TEST id.
/// [isTest] is true only when something fell all the way through to a test id.
///
/// The native app id (manifest) is a build-time value: android/app/build.gradle
/// reads the same ADMOB_APP_ID_ANDROID define. The dashboard cannot change the
/// manifest, so [appId] only reports what the build carries.
class AdsConfig {
  const AdsConfig._();

  /// Master switch. (Remote Config's is_ad_enabled defaults to false when
  /// nothing is published, which silently disabled all ads.)
  static const bool enabled = true;

  // ---- Google TEST ids (public, from Google's AdMob docs) -------------
  static const String testAppId = 'ca-app-pub-3940256099942544~3347511713';
  static const String testInterstitial = 'ca-app-pub-3940256099942544/1033173712';
  static const String testRewarded = 'ca-app-pub-3940256099942544/5224354917';
  static const String testBanner = 'ca-app-pub-3940256099942544/6300978111';

  // ---- Build-time ids (--dart-define). Empty = not set. ---------------
  static const String _buildApp = String.fromEnvironment('ADMOB_APP_ID_ANDROID');
  static const String _buildInterstitial = String.fromEnvironment('ADMOB_INTERSTITIAL_ANDROID');
  static const String _buildRewarded = String.fromEnvironment('ADMOB_REWARDED_ANDROID');
  static const String _buildBanner = String.fromEnvironment('ADMOB_BANNER_ANDROID');

  static String _pick(String dashboard, String build, String test, {String legacy = ''}) {
    final d = dashboard.trim();
    if (d.isNotEmpty) return d;
    final l = legacy.trim();
    if (l.isNotEmpty) return l;
    final b = build.trim();
    return b.isNotEmpty ? b : test;
  }

  static String get appId => _pick('', _buildApp, testAppId);
  static String get interstitialUnit => _pick(
      HeroConfig.interstitialUnit,
      _buildInterstitial,
      testInterstitial,
      legacy: AppConfigService.instance.interstitialAndroidUnitId);
  static String get rewardedUnit =>
      _pick(HeroConfig.rewardedUnit, _buildRewarded, testRewarded);
  static String get bannerUnit => _pick(HeroConfig.bannerUnit, _buildBanner, testBanner);

  /// True while any id is still a Google test id.
  static bool get isTest =>
      appId == testAppId ||
      interstitialUnit == testInterstitial ||
      rewardedUnit == testRewarded ||
      bannerUnit == testBanner;
}
