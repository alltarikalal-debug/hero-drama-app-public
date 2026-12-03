/// Every owner-tunable number in one place. To change a behaviour, edit the
/// value here and rebuild. Values that already come from the dashboard/server
/// (real ad unit IDs, interstitial on/off) still win when a server is set.
///
/// Where each knob is used:
///   imageAd*            -> offline demo image ads (mock_api.dart, '/image-ads')
///   freeEpisodes, startingCoins, ...  -> coin economy (mock_api.dart)
///   episode prices                    -> HeroConfig.episodePrice (unlock
///                                        ladder), nowhere else
///   player interstitial -> EpisodeAds.kEarliestFraction / kLatestFraction /
///                          kEarliestSeconds (lib/services/episode_ads.dart)
///   screenshot block    -> LuxurySettingsService default protection level
///                          (lib/services/luxury_settings_service.dart, 2 = whole app)
class AppKnobs {
  AppKnobs._();

  // ---- Browsing image ad (the picture ad with an X) ----
  /// Seconds after one closes before it can come back while browsing Home.
  static const int imageAdRepeatSeconds = 40;

  /// Seconds before the close X appears. 0 = the X is there from the first second.
  static const int imageAdSkipSeconds = 0;

  /// Max times per day each image ad can show.
  static const int imageAdHomeMaxPerDay = 200;
  static const int imageAdAppOpenMaxPerDay = 500;

  // ---- Coin economy ----
  static const int freeEpisodes = 3; // episodes 1..N are free
  /// Balance of a new user. Deliberately at least the cheapest accessory
  /// (assets/config/accessories.json: 250, Pearl Earrings) so the first shop
  /// visit is not always a broke screen; 250 also reaches the first locked
  /// episodes on the unlock ladder (45 for episode 4 of a 10-episode series).
  static const int startingCoins = 250;
  static const int adCoinsPerDay = 200; // cap on rewarded-ad coins per day
  static const int referralCoins = 50; // referral code bonus (once)
  static const int lanternCoinsPerDay = 5; // lantern taps paying a coin per day

  // Poster bubbles (replaced the lantern). Bubbles show real catalogue posters.
  static const int bubbleCheckSeconds = _qa ? 5 : 15; // spawn roll interval
  static const int bubbleSpawnPercent = 100; // chance per roll
  /// Owner spec (2026-12-02): up to three bubbles at once, never more. The
  /// layer also refuses to spawn one when no lane is clear of the keep-out
  /// zones, so three is a ceiling, not a target.
  static const int bubbleMaxAtOnce = 3;
  static const int bubbleRiseSeconds = 9; // time to float across the screen
  /// Park the bubble mid-screen for an emulator recording that has to tap it
  /// blind. Off by default, including in QA builds: a pinned bubble ignores
  /// keep-out, so its stills do not show where the bubble really lands.
  static const bool bubbleQaPinned =
      _qa && bool.fromEnvironment('QA_BUBBLE_PIN');
  static const int bubbleOfferSeconds = 5; // "Watch <title>" chip lifetime
  static const int bubbleCatalogueTtlSeconds = 120; // re-read posters this often
  static const bool _qa = bool.fromEnvironment('QA_CAPTURE');
}
