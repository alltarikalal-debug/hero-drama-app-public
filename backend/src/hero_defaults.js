'use strict';
// Server-side mirror of every default in the app's HeroConfig
// (short-drama-mobile/lib/core/hero_config.dart). It is the one list the
// dashboard form, GET /config -> heroEffective and the admin wiring report all
// read, so "what does the app do when a key is missing" has one answer.
// scripts/check-wiring.mjs fails if a key in hero_config.dart is not listed
// here or has no field in the dashboard form: that is how drift is caught.
// The app never depends on this file: it carries the same defaults itself and
// runs with no server at all.
const HERO_DEFAULTS = {
  social: { facebook: 'https://www.facebook.com/profile.php?id=1340333599167943', instagram: 'https://www.instagram.com/heroapp2026/' },
  login: { guestEnabled: true, emailEnabled: true, googleEnabled: true, appleEnabled: false, wechatEnabled: false, qqEnabled: false, weiboEnabled: false, douyinEnabled: false, wechatAppId: '', qqAppId: '', weiboAppId: '', douyinAppId: '' },
  search: { enabledSorts: ['relevance', 'newest', 'rating', 'views'], defaultSort: 'relevance', suggestionsEnabled: true, maxSuggestions: 6 },
  network: { slowSeconds: 8, retryLabel: 'Retry' },
  paywall: { offerEndsAt: '', socialProof: '' },
  unlock: { freeEpisodes: 3, sequential: true, ladder: [{ upToPct: 33, price: 30 }, { upToPct: 66, price: 45 }, { upToPct: 90, price: 60 }, { upToPct: 100, price: 45 }] },
  ads: { fromEpisode: 3, placement: 'mid', bannerUnit: '', interstitialUnit: '', rewardedUnit: '', rewardedCoins: 20, rewardedDailyAds: 5, imageMaxPerSession: 1, imageMinGapMinutes: 10 },
  subscription: { noAds: true, unlockAll: true, hdQuality: true, bonusCoinsMultiplier: true, vipOnly: false },
  snake: { enabled: true, pointsPerCoin: 15, dailyCapCoins: 120, resetHour: 0 },
  rewards: { lanternCoinsPerDay: 5 },
  // bubbleNotify (enabled / cadenceHours / quietHours) was advertised here and in
  // heroEffective, but the feature is parked: nothing in the app reads it and the
  // dashboard control is gone. The server keeps its own inline defaults in
  // bubbleNotifyCfg() so the parked endpoint still answers, but the config the app
  // receives no longer offers three settings nobody can set and nothing consumes.
  // Poster-bubble roll interval. Parallel to the app constant it replaces,
  // AppKnobs.bubbleCheckSeconds (app_knobs.dart:41, 15 s, 5 s in QA builds).
  // The app does not read this key yet: until it does, the compile-time 15 wins.
  bubbles: { checkSeconds: 15 },
  worlds: { classicOnTop: true },
  share: { baseUrl: 'https://www.herodramaapp.com', text: 'Watch this on HERO Drama' },
  weather: { art: 'pack', clouds: { art: 'pack', count: 3 }, fog: { enabled: false }, force: '' },
  characters: { pack: { enabled: true, character: 'thunder', moments: {} } },
  companions: { bust: true },
  arena: {
    enabled: true, roundsPerDay: 3, roundMinutes: 30, episodesPerRound: 3, episodeMinutes: 2, powerCeiling: 205, pointsPerWatchMinute: 1, pointsPerEpisode: 10, pointsPerStreakDay: 5,
    peakHourStart: 19, peakHourEnd: 22, peakMultiplier: 2, modes: { challenge: true, ladder: true, groups: true }, schoolStandings: 'ranks',
    seasonWeeks: 4, resetWeekday: 1, groupsMax: 1, groupGoalEpisodes: 500, demoPlayers: 60, tasteQuiz: true,
    emotes: ['加油', '好看', '佩服'], fighters: { thunder: 'Thunder', viper: 'Viper', frost: 'Frost', blaze: 'Blaze', luna: 'Luna' },
    // F7 arena scoring, duel and session keys the app's HeroConfig reads (defaults are the app's own).
    arenaPointsPerView: 3, cheerPower: 0, cheersPerRound: 3, comebackMultiplierPct: 125, comebackThresholdPct: 25, completionBonusMaxSec: 90, completionBonusMinSec: 20, completionBonusPct: 50, dailyPowerCap: 180, duelDrawPoints: 10, duelDrawViews: 1, duelLossPoints: 0, duelWinPoints: 30, duelWinViews: 3, pointsPerSessionWp: 2, roundPowerCap: 60, sessionPowerCap: 20, streakMinViews: 5, viewsPerRoundCap: 8, wpPerMinute: 1,
  },
  arenaVisuals: { backdrop: true, sigils: true },
  coins: { resetHour: 0, targetHours: 8, sources: { bubble: { dailyCap: 400, maxUnits: 4 }, thief: { dailyCap: 300, maxUnits: 0 }, mission: { dailyCap: 400, maxUnits: 12 }, games: { dailyCap: 120, maxUnits: 0 }, arena: { coinsPerWatchMinute: 20, coinsPerEpisode: 40, coinsPerStreakDay: 20, averageEpisodeSeconds: 76, dailyCap: 0, maxUnits: 0 } } },
  thief: { comebackPercent: 25, completePercent: 85, consolation: 20, dormantDays: 3, enabled: true, episodesNeeded: 3, freeVisits: 2, minToSteal: 20, spawnFromHour: 18, spawnToHour: 22, startDay: 3, reward: 50, stealCap: 300, stealPercent: 50, warnMinutes: 60, windowMinutes: 120 },
  push: { appId: '', newEpisode: true, streakReminder: true, coinsReady: true },
};
function merge(base, over) {
  if (Array.isArray(base) || typeof base !== 'object' || base === null) return over === undefined ? base : over;
  const out = {};
  for (const k of Object.keys(base)) out[k] = merge(base[k], over && typeof over === 'object' ? over[k] : undefined);
  if (over && typeof over === 'object' && !Array.isArray(over)) for (const k of Object.keys(over)) if (!(k in out)) out[k] = over[k];
  return out;
}
const heroEffective = (stored) => merge(HERO_DEFAULTS, stored && typeof stored === 'object' ? stored : {});
module.exports = { HERO_DEFAULTS, heroEffective };
