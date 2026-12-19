/// Every owner-tunable number in one place. To change a behaviour, edit the
/// value here and rebuild. Values that already come from the dashboard/server
/// (real ad unit IDs, interstitial on/off) still win when a server is set.
///
/// Where each knob is used:
///   imageAd*            -> offline demo image ads (mock_api.dart, '/image-ads')
///   freeEpisodes, episodeCoinCost, ... -> coin economy (mock_api.dart)
///   player interstitial -> EpisodeAds.kEarliestFraction / kLatestFraction /
///                          kEarliestSeconds (lib/services/episode_ads.dart)
///   screenshot block    -> LuxurySettingsService default protection level
///                          (lib/services/luxury_settings_service.dart, 2 = whole app)
class AppKnobs {
  AppKnobs._();

  // ---- Browsing image ad (the picture ad with an X) ----
  /// Seconds after one closes before it can come back while browsing Home.
  static const int imageAdRepeatSeconds = 40;

  /// Seconds before the close control can be used. It is on screen from the
  /// first frame either way; this is when it stops counting down and closes.
  /// 0 = usable immediately, which is what he asked for on Dec 10 2026: the
  /// picture ad is a pause, not a toll gate. The model clamps the server value
  /// to 0..this, so with this at 0 no creative can hold the screen at all.
  static const int imageAdSkipSeconds = 0;

  /// Max times per day each image ad can show.
  static const int imageAdHomeMaxPerDay = 200;
  static const int imageAdAppOpenMaxPerDay = 500;

  // ---- Coin economy ----
  static const int freeEpisodes = 3; // episodes 1..N are free
  static const int episodeCoinCost = 20; // price of each later episode
  /// Balance of a new user. Deliberately at least the cheapest accessory
  /// (assets/config/accessories.json: 250, Pearl Earrings) so the first shop
  /// visit is not always a broke screen; 250 also covers 12 episode unlocks
  /// at 20 each.
  static const int startingCoins = 250;
  static const int adCoinsPerDay = 200; // cap on rewarded-ad coins per day
  static const int referralCoins = 50; // referral code bonus (once)
  static const int lanternCoinsPerDay = 5; // lantern taps paying a coin per day

  // Poster bubbles (replaced the lantern). Bubbles show real catalogue posters.
  static const int bubbleCheckSeconds = _qa ? 5 : 15; // spawn roll interval
  static const int bubbleSpawnPercent = 100; // chance per roll
  /// Owner spec (2026-12-01, his own words): one bubble at a time. Three used
  /// to be allowed here on the strength of a "2026-12-02 spec" that is not in
  /// his messages; with a 15 s roll, a 9 s rise and a 5 s offer, three meant
  /// the layer could stack offers on top of each other, which contradicts the
  /// one-at-a-time instruction twice over. The layer still refuses to spawn when
  /// no lane is clear of the keep-out zones, so one is a ceiling, not a target.
  static const int bubbleMaxAtOnce = 1;
  static const int bubbleRiseSeconds = 9; // time to float across the screen
  /// Park the bubble mid-screen for an emulator recording that has to tap it
  /// blind. Off by default, including in QA builds: a pinned bubble ignores
  /// keep-out, so its stills do not show where the bubble really lands.
  /// Pins a bubble to the spot it landed on instead of animating it in, so a
  /// QA frame can be taken of a resting bubble. Mutable only so the pinned
  /// path can be exercised in a test; it is false in every shipped build
  /// unless both QA defines are set.
  static bool bubbleQaPinned =
      _qa && bool.fromEnvironment('QA_BUBBLE_PIN');
  static const int bubbleOfferSeconds = 5; // "Watch <title>" chip lifetime
  static const int bubbleCatalogueTtlSeconds = 120; // re-read posters this often
  static const bool _qa = bool.fromEnvironment('QA_CAPTURE');
}
