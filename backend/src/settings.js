'use strict';
const { validateHeroValues } = require('./hero_bounds');
/**
 * Server-side settings store (table `settings`, key/value JSON).
 * Seeded from the app's defaults (firebase/remote_config_initial.json +
 * lib/services/firebase/remote_config_service.dart + reward_models.dart),
 * with env vars as the pre-store fallback. Admin edits via
 * GET/PATCH /api/v1/admin/settings take effect at runtime immediately —
 * routes read through getSetting() on every request, never a cached copy.
 */
const { all, get, run } = require('./db');

// Rebalanced 2026-11-22 (CODE_READINESS item 4): the day-1 deterministic
// earnable total across ALL sources was ~340 coins vs 240 to clear a whole
// series, making coins decorative. New ladder + trimmed missions/tasks/
// chests/wheel land day-1 at ~155 (see docs/CODE_READINESS.md for the math).
const CHECKIN_DEFAULT = [10, 20, 15, 15, 20, 10, 30]; // kDailyCheckinRewards
const intEnv = (name, dflt) => { const v = parseInt(process.env[name] || '', 10); return Number.isFinite(v) ? v : dflt; };

const PLAYER_FLAGS = [
  'player_swipe_next_episode', 'player_double_tap_seek', 'player_long_press_2x',
  'player_edge_brightness_volume', 'player_speed_menu', 'player_quality_selector',
  'player_auto_next', 'player_binge_mode', 'player_pip', 'player_scrub_chapters',
  'player_skip_intro', 'player_lock_controls', 'player_sleep_timer', 'player_share_moment',
];

const DEFAULTS = {
  maintenance_mode: false,
  premium_playback_mode: 'premium_content', // remote_config_initial.json default
  ads_enabled: true, // remote_config `is_ad_enabled` default true
  welcome_coin_bonus: intEnv('WELCOME_COIN_BONUS', 30),
  episode_unlock_coin_cost: intEnv('EPISODE_UNLOCK_COIN_COST', 30),
  ad_reward_amount: intEnv('AD_REWARD_AMOUNT', 20), // remote_config_service.dart: rewarded ad coins default 20
  ad_daily_cap: intEnv('AD_DAILY_CAP', 5),
  checkin_amounts: CHECKIN_DEFAULT,
  // ---- Phase 2: addictive coin economy ----
  wheel_enabled: true,
  wheel_segments: [2, 5, 10, 15, 20, 30, 50, 0], // rebalanced: EV/spin ~13.3 (was ~22.5)
  wheel_weights: [20, 18, 15, 14, 12, 10, 6, 5],
  wheel_free_spins_per_day: 3,
  wheel_extra_spin_cost: 20,
  // Weekly offer: percent off the featured item's normal coin price. Clamped
  // where it is served so it can never reach 100 (an item must never be free).
  offer_discount_percent: 30,
  // F6 (economy hardening): paid spins were UNCAPPED and winnings were
  // multiplied by the raw event multiplier (admin events up to 100x), so at
  // any multiplier >= 2 a paid spin was positive-EV — an unbounded mint.
  // The wheel is three spins a day and no more (owner rule): paid extra spins
  // are gone, so this cap is 0 and the spin route has no paid branch.
  wheel_paid_spins_per_day: 0,
  wheel_max_payout_multiplier: 1, // wheel payouts use min(eventMultiplier, this); at 1 the wheel EV (~13.3) stays below the 20-coin paid-spin cost, so no event can make paid spins profitable
  ad_token_ttl_seconds: 600, // F6: lifetime of a rewarded-ad session token (see POST /rewards/ad/session)
  ad_min_watch_seconds: 15, // F6R: minimum age of an ad session token before it can be claimed — a rewarded ad cannot plausibly complete faster than this
  chests_enabled: true,
  // Nuclear audit, product values ruled on: the shipped ladder paid 15 at 3 episodes and 10
  // at 7, so a rational player claimed the first chest and ignored the second. Strictly
  // increasing now, and the daily total stays near the old 85 (96) so the economy does not
  // move under the episode unlock cost. Old: 15/10/20/40 = 85. New: 10/18/28/40 = 96.
  chest_milestones: [
    { threshold: 3, coins: 10 }, { threshold: 7, coins: 18 },
    { threshold: 12, coins: 28 }, { threshold: 20, coins: 40 },
  ],
  watch_time_enabled: true,
  watch_time_coins_per_block: 10,
  watch_time_block_minutes: 10,
  watch_time_daily_cap_coins: 100,
  missions_enabled: true,
  // Reward tasks whose condition nothing server-side can check (rate_app,
  // enable_notifications). Off by default: such a task is not offered and its claim
  // pays nothing. The owner turns this on to pay them on trust, and the tile then
  // says so in these words - never that the reward was verified.
  reward_honor_tasks: false,
  reward_honor_note: 'Paid on trust: nothing here can check this yet.',
  referrals_enabled: true,
  referral_bonus_referrer: 50,
  referral_bonus_referee: 50,
  // Anti-Sybil: max referral REWARDS one referrer can earn per (UTC) day.
  // A farm of fresh guest accounts can otherwise mint unlimited coins
  // (see security audit E6); the 24h referee window alone does not stop it.
  referral_daily_reward_cap: 10,
  checkin_level_bonus: 5, // extra coins per level above 1 on check-in
  checkin_streak_bonus: 2, // extra coins per streak day on check-in
  checkin_streak_cap: 7, // streak days counted toward the check-in bonus
  // Launch paywall frequency cap (client reads it from GET /config):
  // when true, the app shows the cold-start VIP paywall at most once per 24h.
  paywall_daily_cap: true,
  // Round 4: Shorts vertical feed (GET /shorts + the Shorts tab) and the
  // operator-editable maintenance banner text shown on the MaintenanceScreen.
  shorts_enabled: true,
  sponsors_enabled: true, // sponsor logo strips in the app
  promo_enabled: true, // timed promo banner (outside the player)
  promo_interval_seconds: 10,
  // ---- Free episodes / retention coins / interstitial / push (dashboard-controlled) ----
  free_episodes_count: 3, // first N episodes of every series are free; the rest unlock with coins or VIP
  // The WEBSITE's preview, and only the website's. Separate from the app's free
  // tier on purpose: on 19 December free_episodes_count was 10 and 408 episodes
  // carried isFree, so a site gate that read the app's numbers served most of
  // the catalogue from a browser. The site shows one episode per series; the
  // app keeps its own free tier untouched.
  web_preview_episodes: 1,
  watch_streak_bonus_pct_per_day: 5, // watch-time coins +5% per check-in streak day...
  watch_streak_bonus_cap_pct: 50, // ...up to +50%
  watch_level_bonus_pct_per_level: 2, // +2% per level above 1 (more watching = higher level = bigger payouts)
  interstitial_enabled: true, // one AdMob interstitial between episodes
  interstitial_every_episodes: 1, // show after every Nth episode change (1 = every episode, the shipped default)
  interstitial_min_gap_seconds: 0, // never more often than this (0 = no extra gap between episodes)
  admob_interstitial_android: '', // '' = Google TEST ad unit
  admob_interstitial_ios: '',
  watermark_enabled: true, // HERO DRAMA mark on the player (top-left)
  watermark_opacity_pct: 35,
  watermark_size_pct: 12,
  app_store_url: '',
  google_play_url: '',
  social_facebook: '',
  social_instagram: '',
  social_tiktok: '',
  social_youtube: '',
  social_x: '',
  social_telegram: '',
  onesignal_app_id: '',
  onesignal_rest_key: '', // server-side only, never sent to the app
  maintenance_message: '',
  // ---- Phase 2: player feature flags ----
  ...Object.fromEntries(PLAYER_FLAGS.map((k) => [k, true])),
  skip_intro_window_seconds: 90,
  skip_intro_to_seconds: 75,
  auto_next_countdown_seconds: 5,
  // ---- Phase 2: visual ----
  default_theme_preset: 6, // int 1..7
  confetti_enabled: true,
  haptics_enabled: true,
  accent_color_override: '', // '' or #RRGGBB
  // ---- Phase 2: captions & translation ----
  captions_enabled: true,
  caption_target_languages: ['ar', 'en'],
  // Legal pages editor: JSON object {values:{company,address,supportEmail,dmcaEmail,jurisdiction,effectiveDate}, pages:{slug:{en,zh}}}
  legal_json: '{}',
  // Public website (WS-WEB): the marketing copy and the contact/store fields the
  // site renders. JSON object {copy:{zh:{...},en:{...}}, social:{facebook,instagram},
  // company, phone, location, stores:{ios,android}}. The site falls back to its own
  // defaults (src/web/copy.js) for anything missing here, so this starts empty and
  // every field is optional. Edited from the dashboard's Website screen.
  web_site: '{}',
  // New-app (1.1) settings block: social links, login providers, price ladder, ad policy,
  // subscription split, snake economy, share, push types. JSON object edited in the dashboard
  // tab "Hero settings"; delivered to the app as GET /config -> hero.
  hero_json: '{}',
  exp_weather_enabled: true, exp_danmaku_enabled: true, exp_daily_hub_enabled: true,
  exp_danmaku_gap_seconds: 9, // seconds between flying comments (min 4)
  exp_watcher_seconds: '', // comma list of seconds (e.g. '20,60'); the character reacts at the next pause or end panel
  exp_featured_series_id: 0, // 0 = none; else series id shown as featured today
  exp_peak_hour: 0, // 0 = automatic (19-22), else 1-23 = start hour of the x2 points hour
  // ---- WS2 media library (defaults owned by src/features/media/settings.js) ----
  media_provider: 'r2', // 'r2' (any S3-compatible bucket) or 'local'
  media_cdn: 'origin', // origin|cloudflare|bunny|cloudfront|custom
  media_cdn_base_url: '',
  media_max_kilobytes: 4096,
  media_image_variants: { thumb: 320, card: 720, hero: 1600 },
  media_webp_quality: 78,
};
const PREMIUM_MODES = ['disabled', 'premium_content', 'all_playback'];
const BOOL_KEYS = new Set([
  'maintenance_mode', 'ads_enabled', 'wheel_enabled', 'chests_enabled',
  'watch_time_enabled', 'missions_enabled', 'referrals_enabled', 'reward_honor_tasks',
  'confetti_enabled', 'haptics_enabled', 'captions_enabled',
  'exp_weather_enabled', 'exp_danmaku_enabled', 'exp_daily_hub_enabled',
  'paywall_daily_cap', 'shorts_enabled', 'sponsors_enabled', 'promo_enabled', 'interstitial_enabled', 'watermark_enabled',
  ...PLAYER_FLAGS,
]);
const INT_KEYS = new Set([
  'exp_danmaku_gap_seconds', 'exp_peak_hour', 'exp_featured_series_id',
  'welcome_coin_bonus', 'episode_unlock_coin_cost', 'ad_reward_amount', 'ad_daily_cap',
  'wheel_free_spins_per_day', 'wheel_extra_spin_cost', 'wheel_paid_spins_per_day', 'offer_discount_percent', 'ad_token_ttl_seconds', 'ad_min_watch_seconds',
  'watch_time_coins_per_block', 'watch_time_block_minutes', 'watch_time_daily_cap_coins',
  'referral_bonus_referrer', 'referral_bonus_referee', 'referral_daily_reward_cap',
  'checkin_level_bonus', 'checkin_streak_bonus', 'checkin_streak_cap',
  'watermark_opacity_pct', 'watermark_size_pct', 'promo_interval_seconds', 'free_episodes_count', 'web_preview_episodes', 'watch_streak_bonus_pct_per_day', 'watch_streak_bonus_cap_pct', 'watch_level_bonus_pct_per_level', 'interstitial_every_episodes', 'interstitial_min_gap_seconds', 'skip_intro_window_seconds', 'skip_intro_to_seconds', 'auto_next_countdown_seconds',
]);

/**
 * Settings are read on every request, so they live in a process cache: load()
 * fills it at boot and updateSettings() refreshes it after the write.
 * getSettings()/getSetting() stay SYNCHRONOUS, which is why the hot call sites
 * in routes.js did not have to change when the database became async.
 */
let cache = { ...DEFAULTS };

async function ensureSettings() {
  for (const [k, v] of Object.entries(DEFAULTS)) {
    await run('INSERT IGNORE INTO settings(`key`,`value`) VALUES(?,?)', k, JSON.stringify(v));
  }
  // A database seeded before the ladder fix still holds the old numbers, because
  // INSERT OR IGNORE never overwrites. Migrate exactly the old default and nothing else, so
  // an operator who has set their own milestones keeps them.
  const OLD_CHEST = JSON.stringify([{ threshold: 3, coins: 15 }, { threshold: 7, coins: 10 }, { threshold: 12, coins: 20 }, { threshold: 20, coins: 40 }]);
  const curChest = await get('SELECT `value` FROM settings WHERE `key`=?', 'chest_milestones');
  if (curChest && curChest.value === OLD_CHEST) await run('UPDATE settings SET `value`=? WHERE `key`=?', JSON.stringify(DEFAULTS.chest_milestones), 'chest_milestones');
}

/** Boot step: seed any missing default, then fill the cache. */
async function load() {
  await ensureSettings();
  const out = { ...DEFAULTS };
  for (const row of await all('SELECT `key`, `value` FROM settings')) {
    // hasOwn, NOT `in`: a legacy 'constructor' row would otherwise shadow
    // Object.prototype.constructor on the returned settings object.
    if (Object.hasOwn(out, row.key)) { try { out[row.key] = JSON.parse(row.value); } catch { /* keep default */ } }
  }
  cache = out;
  return { ...cache };
}

function getSettings() { return { ...cache }; }
function getSetting(key) { return cache[key]; }

/** Validate + apply a partial patch. Returns {settings} or {error}. */
async function updateSettings(patch) {
  if (!patch || typeof patch !== 'object' || Array.isArray(patch)) return { error: 'Body must be an object' };
  const clean = {};
  for (const [k, v] of Object.entries(patch)) {
    // hasOwn, NOT `in`: `'__proto__' in {}` and `'constructor' in {}` are
    // true via the prototype chain, which let inherited keys into the store.
    if (!Object.hasOwn(DEFAULTS, k)) return { error: `Unknown setting: ${k}` };
    if (BOOL_KEYS.has(k)) {
      if (typeof v !== 'boolean') return { error: `${k} must be a boolean` };
      clean[k] = v;
    } else if (k === 'premium_playback_mode') {
      if (!PREMIUM_MODES.includes(v)) return { error: `premium_playback_mode must be one of ${PREMIUM_MODES.join('|')}` };
      clean[k] = v;
    } else if (k === 'app_store_url' || k === 'google_play_url' || k.startsWith('social_')) {
      if (typeof v !== 'string' || v.length > 300) return { error: `${k} must be a string (max 300 chars)` };
      const t = v.trim();
      if (t && !/^https:\/\/[^\s]+$/i.test(t)) return { error: `${k} must be an https:// URL or empty` };
      clean[k] = t;
    } else if (['admob_interstitial_android', 'admob_interstitial_ios', 'onesignal_app_id', 'onesignal_rest_key'].includes(k)) {
      if (typeof v !== 'string' || v.length > 200 || /\s/.test(v)) return { error: `${k} must be a string without spaces (max 200 chars)` };
      clean[k] = v;
    } else if (k === 'exp_watcher_seconds') {
      if (typeof v !== 'string' || !/^(\d{1,4}(,\d{1,4}){0,9})?$/.test(v.replace(/\s/g, ''))) return { error: 'exp_watcher_seconds must be comma separated seconds (max 10)' };
      clean[k] = v.replace(/\s/g, '');
    } else if (k === 'hero_json') {
      let o; try { o = typeof v === 'string' ? JSON.parse(v) : v; } catch { return { error: 'hero_json must be valid JSON' }; }
      if (!o || typeof o !== 'object' || Array.isArray(o)) return { error: 'hero_json must be a JSON object' };
      // Every bounded hero value is checked against the app's OWN bounds, taken from
      // hero_config.dart and kept in backend/src/hero_bounds.js (generated by
      // scripts/hero-bounds.mjs, guarded by check-wiring). The app clamps or falls back to
      // its default on a value outside those bounds, so a stored number nobody enforces is
      // a dashboard that reports success while the app runs a different number.
      // A cleared field (null / empty) removes the key so the app default applies again.
      const hero = validateHeroValues(o);
      if (hero.error) return { error: hero.error };
      const str = JSON.stringify(o);
      if (str.length > 20000) return { error: 'hero_json is too large (max 20 KB)' };
      clean[k] = str;
    } else if (k === 'web_site') {
      let o; try { o = typeof v === 'string' ? JSON.parse(v) : v; } catch { return { error: 'web_site must be valid JSON' }; }
      if (!o || typeof o !== 'object' || Array.isArray(o)) return { error: 'web_site must be a JSON object' };
      const str = JSON.stringify(o);
      if (str.length > 200000) return { error: 'web_site is too large (max 200 KB)' };
      clean[k] = str;
    } else if (k === 'legal_json') {
      let o; try { o = typeof v === 'string' ? JSON.parse(v) : v; } catch { return { error: 'legal_json must be valid JSON' }; }
      if (!o || typeof o !== 'object' || Array.isArray(o)) return { error: 'legal_json must be a JSON object' };
      const str = JSON.stringify(o);
      if (str.length > 300000) return { error: 'legal_json is too large (max 300 KB)' };
      clean[k] = str;
    } else if (k === 'maintenance_message') {
      if (typeof v !== 'string' || v.length > 200) return { error: 'maintenance_message must be a string of at most 200 characters' };
      clean[k] = v;
    } else if (k === 'reward_honor_note') {
      // Audience copy on an honor task's tile. It must be able to say the reward is on
      // trust; the length cap keeps it a sentence, not a paragraph.
      if (typeof v !== 'string' || v.length > 200) return { error: 'reward_honor_note must be a string of at most 200 characters' };
      clean[k] = v;
    } else if (k === 'checkin_amounts') {
      if (!Array.isArray(v) || v.length !== 7 || v.some((n) => !Number.isInteger(n) || n < 0 || n > 1e9)) return { error: 'checkin_amounts must be an array of 7 non-negative integers (each <= 1e9)' };
      clean[k] = v;
    } else if (k === 'wheel_segments' || k === 'wheel_weights') {
      if (!Array.isArray(v) || !v.length || v.some((n) => !Number.isInteger(n) || n < 0 || n > 1e9)) return { error: `${k} must be a non-empty array of non-negative integers (each <= 1e9)` };
      clean[k] = v;
    } else if (k === 'chest_milestones') {
      const bad = !Array.isArray(v) || v.some((ms) => !ms || typeof ms !== 'object' || !Number.isInteger(ms.threshold) || ms.threshold <= 0 || !Number.isInteger(ms.coins) || ms.coins < 0);
      if (bad) return { error: 'chest_milestones must be an array of {threshold: positive int, coins: non-negative int}' };
      const thresholds = v.map((ms) => ms.threshold);
      if (new Set(thresholds).size !== thresholds.length) return { error: 'chest_milestones thresholds must be unique (duplicate thresholds make chests unclaimable)' };
      clean[k] = v.map((ms) => ({ threshold: ms.threshold, coins: ms.coins }));
    } else if (k === 'watch_time_block_minutes') {
      const n = Number(v);
      if (!Number.isInteger(n) || n < 1 || n > 1e9) return { error: 'watch_time_block_minutes must be a positive integer (1..1e9)' };
      clean[k] = n;
    } else if (k === 'caption_target_languages') {
      // Capped + shaped: an unbounded list would auto-generate that many
      // caption tracks (and MT calls) per episode (see security audit C6).
      const LANG = /^[a-zA-Z]{2,3}(-[a-zA-Z0-9]{2,8})?$/;
      if (!Array.isArray(v) || v.length > 10 || v.some((s) => typeof s !== 'string' || !s || (s !== 'orig' && !LANG.test(s)))) return { error: 'caption_target_languages must be an array of at most 10 language codes' };
      clean[k] = v;
    } else if (k === 'default_theme_preset') {
      const n = Number(v);
      if (!Number.isInteger(n) || n < 1 || n > 7) return { error: 'default_theme_preset must be an integer 1..7' };
      clean[k] = n;
    } else if (k === 'accent_color_override') {
      if (typeof v !== 'string' || (v !== '' && !/^#[0-9a-fA-F]{6}$/.test(v))) return { error: "accent_color_override must be '' or #RRGGBB" };
      clean[k] = v;
    } else if (k === 'wheel_max_payout_multiplier') {
      const n = Number(v);
      if (!Number.isFinite(n) || n < 0 || n > 10) return { error: 'wheel_max_payout_multiplier must be a number between 0 and 10' };
      clean[k] = n;
    } else if (k.startsWith('media_')) {
      // The media stream owns these keys and their rules; the shared store only
      // carries them so one boot-time cache serves every consumer.
      const mediaSettings = require('./features/media/settings');
      const verdict = mediaSettings.validate(k, v);
      if (verdict.error) return verdict;
      clean[k] = verdict.value;
    } else if (INT_KEYS.has(k)) {
      const n = Number(v);
      // 1e20 etc. are "integers" to Number.isInteger but overflow SQLite
      // INTEGER storage and break coin math — cap every admin int at 1e9.
      if (!Number.isInteger(n) || n < 0 || n > 1e9) return { error: `${k} must be a non-negative integer (<= 1e9)` };
      clean[k] = n;
    } else { // numeric settings (fallback)
      const n = Number(v);
      if (!Number.isInteger(n) || n < 0 || n > 1e9) return { error: `${k} must be a non-negative integer (<= 1e9)` };
      clean[k] = n;
    }
  }
  // Cross-field validation: wheel geometry must stay consistent with the
  // effective (patched-or-current) counterpart, or the spin silently degrades
  // to uniform random.
  const effective = { ...getSettings(), ...clean };
  if (Array.isArray(effective.wheel_segments) && Array.isArray(effective.wheel_weights)) {
    if (effective.wheel_segments.length !== effective.wheel_weights.length)
      return { error: `wheel_weights length (${effective.wheel_weights.length}) must equal wheel_segments length (${effective.wheel_segments.length})` };
    if (effective.wheel_weights.reduce((a, b) => a + b, 0) <= 0)
      return { error: 'wheel_weights must sum to more than 0' };
  }
  for (const [k, v] of Object.entries(clean)) {
    await run('INSERT INTO settings(`key`,`value`) VALUES(?,?) ON DUPLICATE KEY UPDATE `value`=VALUES(`value`)', k, JSON.stringify(v));
  }
  await load();
  return { settings: getSettings() };
}

module.exports = { load, ensureSettings, getSettings, getSetting, updateSettings };
