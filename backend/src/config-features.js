'use strict';
/**
 * GET /config `features` block.
 *
 * The app reads these keys by exact name: AppConfigService.feature('swipeNextEpisode')
 * is a plain map lookup that falls back to `true` when the key is absent. So a key
 * spelled differently here is not a broken screen — it is a flag the owner cannot turn
 * OFF, because the app reads the default instead of the setting. That is exactly what
 * the block was doing: it served snake_case (swipe_next_episode) while the app read
 * camelCase, so every multi-word flag was permanently ON whatever the dashboard said.
 *
 * Canonical keys are camelCase and are listed once, with the setting each one reads, so
 * the server block and the app's reads can be checked against the same list
 * (backend/test/config-feature-keys.mjs).
 *
 * Two snake_case keys ride along for one release (see LEGACY_FLAGS). A public response
 * with two names for one fact is a bridge, not a shape: delete them next release.
 */
const FEATURE_FLAGS = [
  ['swipeNextEpisode', 'player_swipe_next_episode'],
  ['doubleTapSeek', 'player_double_tap_seek'],
  ['longPress2x', 'player_long_press_2x'],
  ['edgeBrightnessVolume', 'player_edge_brightness_volume'],
  ['speedMenu', 'player_speed_menu'],
  ['qualitySelector', 'player_quality_selector'],
  ['autoNext', 'player_auto_next'],
  ['bingeMode', 'player_binge_mode'],
  ['pip', 'player_pip'],
  ['scrubChapters', 'player_scrub_chapters'],
  ['skipIntro', 'player_skip_intro'],
  ['lockControls', 'player_lock_controls'],
  ['sleepTimer', 'player_sleep_timer'],
  ['shareMoment', 'player_share_moment'],
  ['captions', 'captions_enabled'],
  ['wheel', 'wheel_enabled'],
  ['chests', 'chests_enabled'],
  ['missions', 'missions_enabled'],
  ['referrals', 'referrals_enabled'],
  ['watchTime', 'watch_time_enabled'],
  ['ads', 'ads_enabled'],
  ['shorts', 'shorts_enabled'],
  ['sponsors', 'sponsors_enabled'],
  ['promo', 'promo_enabled'],
  ['weatherEvents', 'exp_weather_enabled'],
];

// One release of compatibility: [old key, setting it reads]. Two keys only. The app
// reads camelCase everywhere, so these protect the paywall flag (whose canonical home
// is the root paywallDailyCap) and the weather layer's current key, and nothing else.
// DELETE THEM NEXT RELEASE.
const LEGACY_FLAGS = [
  ['paywall_daily_cap', 'paywall_daily_cap'],
  ['weather_events', 'exp_weather_enabled'],
];

/** The `features` object for GET /config, from the settings store. */
function featuresFromSettings(S) {
  const out = {};
  for (const [key, setting] of FEATURE_FLAGS) out[key] = !!S[setting];
  for (const [key, setting] of LEGACY_FLAGS) out[key] = !!S[setting];
  return out;
}

module.exports = { featuresFromSettings, FEATURE_FLAGS, LEGACY_FLAGS };
