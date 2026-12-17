import '../firebase/analytics_service.dart';

/// Product analytics events required for the HERO release. Every call is a
/// no-op (never throws) when Firebase is not configured: AnalyticsService
/// swallows errors and does nothing until initialised.
class HeroEvents {
  static void _log(String name, [Map<String, Object>? p]) {
    try {
      AnalyticsService.instance.logCustomEvent(name, parameters: p);
    } catch (_) {}
  }

  static void episodeStart(String seriesId, String episodeId, int number) =>
      _log('episode_start', {'series_id': seriesId, 'episode_id': episodeId, 'episode_number': number});
  static void episodeComplete(String seriesId, String episodeId, int number) =>
      _log('episode_complete', {'series_id': seriesId, 'episode_id': episodeId, 'episode_number': number});
  static void unlockAttempt(String episodeId, int cost) =>
      _log('unlock_attempt', {'episode_id': episodeId, 'coins': cost});
  static void unlockSuccess(String episodeId, int cost) =>
      _log('unlock_success', {'episode_id': episodeId, 'coins': cost});
  static void adShown(String type) => _log('ad_shown', {'ad_type': type});
  static void adCompleted(String type) => _log('ad_completed', {'ad_type': type});
  static void subscriptionScreenSeen(String trigger) =>
      _log('subscription_screen_seen', {'trigger': trigger});
  // `purchase` is logged by MarketingAnalyticsService (Firebase standard
  // purchase event) when a store purchase completes.
}
