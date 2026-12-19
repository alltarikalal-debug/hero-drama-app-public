'use strict';
const crypto = require('node:crypto');
const { all, get, run, tx } = require('./db');
const { THUMBS_DIR } = require('./paths');
const fs = require('node:fs');
const path = require('node:path');
const auth = require('./auth');
const settings = require('./settings');
const captions = require('./captions');
// WS3: publication windows and SEO live in the content feature module, so the
// catalogue queries below read the rule from ONE place instead of repeating it.
const { publishSql, publishState } = require('./features/content/publish');
const { classifyRelationship, logLine } = require('./features/content/relationship-gate');
const { parseSeo } = require('./features/content/seo');
const { createPlaybackHls } = require('./features/playback/hls');
// HLS playback: additive fields on GET /episodes/:id/playback plus the signed
// manifest/segment endpoint. Construction is inert — it opens no storage
// connection and starts no work until it is asked for something — so an
// install with no transcodes behaves exactly as it did before.
const playbackHls = createPlaybackHls({ get, all, run, dialect: 'mysql' });
const searchRank = require('./search_rank');
const heroDefaults = require('./hero_defaults');
const { HERO_BOUNDS } = require('./hero_bounds');
const clock = require('./clock');
const { featuresFromSettings } = require('./config-features');
const { priceOf } = require('./accessory_prices');
const APP_VERSION = '1.2.0+50'; // the app build this API is wired to; scripts/check-wiring.mjs compares it with pubspec.yaml
// Runtime economy values come from the settings store (admin-editable);
// these helpers read live on every call so PATCH /admin/settings applies instantly.
const sWelcome = () => settings.getSetting('welcome_coin_bonus');
const sUnlockCost = () => settings.getSetting('episode_unlock_coin_cost');
// Rewarded-ad rules: hero_json ads.rewardedDailyAds / ads.rewardedCoins win when set; the older Economy settings are the fallback.
const heroAd = (k) => { try { const v = (JSON.parse(settings.getSetting('hero_json') || '{}').ads || {})[k]; return Number.isInteger(v) && v >= 0 ? v : null; } catch { return null; } };
const sAdCap = () => { const h = heroAd('rewardedDailyAds'); return h !== null ? h : settings.getSetting('ad_daily_cap'); };
const sAdAmount = () => { const h = heroAd('rewardedCoins'); return h !== null ? h : settings.getSetting('ad_reward_amount'); };
const sCheckin = () => settings.getSetting('checkin_amounts');
const ADMIN_TOKEN = process.env.ADMIN_TOKEN || 'dev-admin-token-change-me';
const now = () => new Date().toISOString();
// Reward "today" is the SERVER-LOCAL calendar day (set the server TZ env,
// e.g. TZ=Africa/Cairo, in production). It used to be the UTC date, which
// rolled every daily mechanic over mid-morning for the UTC+8 audience.
const today = () => { const d = new Date(); const p = (n) => String(n).padStart(2, '0'); return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`; };
const utcToday = () => new Date().toISOString().slice(0, 10);
const J = (v) => { try { return JSON.parse(v || '[]'); } catch { return []; } };
// Escape the LIKE wildcards (\, %, _) in user input so they match
// literally; paired with ESCAPE '\' in the SQL. Without this, a query
// like q=% becomes the pattern '%%%' and matches every row (C1 S1).
const likeEscape = (s) => String(s).replace(/[\\%_]/g, (c) => '\\' + c);

// Blur segments: [{from,to,x,y,w,h,sigma}] seconds + fractions of the frame.
function cleanBlur(v) {
  if (!Array.isArray(v)) return [];
  const n = (x, d) => (typeof x === 'number' && isFinite(x) ? x : d);
  const c = (x, lo, hi) => Math.min(hi, Math.max(lo, x));
  return v.slice(0, 50).map((b) => ({ from: n(b && b.from, -1), to: n(b && b.to, -1), x: c(n(b && b.x, 0), 0, 1), y: c(n(b && b.y, 0), 0, 1), w: c(n(b && b.w, 1), 0.01, 1), h: c(n(b && b.h, 1), 0.01, 1), sigma: c(n(b && b.sigma, 14), 2, 40) })).filter((b) => b.from >= 0 && b.to > b.from);
}
function parseBlur(raw) { try { return raw ? cleanBlur(JSON.parse(raw)) : []; } catch { return []; } }

// Response envelope + CORS headers live in src/http.js (WS0): one
// implementation, shared by this file and every feature module. The wire
// format and the headers are unchanged, including X-Server-Time-Ms.
const { ok, err, send } = require('./http');
const extensions = require('./extensions');
// ---- Signed playback URLs (CODE_READINESS item 3) ----
// When PLAYBACK_SIGNING_SECRET is set, playback responses additionally carry
// an expiring HMAC token binding episode+user+expiry. A CDN or reverse
// proxy in front of the media files should require ?exp=&sig= and validate
// it against GET /api/v1/playback/verify (or recompute the same HMAC —
// SHA-256 over `${episodeId}.${userId}.${exp}`, base64url — at the edge).
const playbackSecret = () => process.env.PLAYBACK_SIGNING_SECRET || '';
function playbackSig(episodeId, userId, exp) {
  return crypto.createHmac('sha256', playbackSecret()).update(`${episodeId}.${userId}.${exp}`).digest('base64url');
}
// ---- Rewarded-ad session tokens (F6) ----
// POST /rewards/ad used to pay out on a bare authenticated POST — no proof
// of anything, so the full daily allowance was scriptable in five calls.
// A claim now requires a single-use session token: the client requests one
// when the ad starts (POST /rewards/ad/session) and presents it on claim.
// The token is an HMAC over (userId, claim day, slot, issued-at, expiry) where the
// slot is the claim's ordinal for the day — after a successful claim the
// day's count advances, the slot no longer matches, and the same token can
// never be redeemed twice. Tokens also die at the day boundary or after
// ad_token_ttl_seconds, whichever comes first. This proves the client went
// through the server-issued ad flow; ad-network SSV would be stronger
// still and can supersede the session step if an SSV-capable network is
// integrated later.
// F6R (C1 repair): the HMAC secret no longer falls back to a published
// constant (fail closed — see adTokenSecret), and the token carries its
// issued-at instant: a claim is rejected while the token is younger than
// ad_min_watch_seconds, because a rewarded ad cannot plausibly complete
// faster than that. Every payout is thus bound to real elapsed time —
// the same wall-clock principle as the watch-credit budget.
const AD_PUBLISHED_DEV_SECRET = 'dev-only-change-me-jwt-secret';
function adTokenSecret() {
  const s = process.env.JWT_SECRET;
  if (!s || s === AD_PUBLISHED_DEV_SECRET) {
    // F6R (C1 repair): FAIL CLOSED. The old fallback signed tokens with a
    // constant printed in this repo, so in any deployment that forgot
    // JWT_SECRET the tokens were forgeable by anyone — the misconfigured
    // case is exactly the one that needed protection. Refuse to issue or
    // verify, and say so loudly in the log on every attempt.
    console.error('[SECURITY] rewarded-ad tokens DISABLED: JWT_SECRET is unset or still the published dev default. Set a real JWT_SECRET to enable ad rewards.');
    return null;
  }
  return s;
}
function adToken(userId, day, slot, iat, exp) {
  const secret = adTokenSecret();
  if (!secret) return null;
  const payload = `${userId}.${day}.${slot}.${iat}.${exp}`;
  return payload + '.' + crypto.createHmac('sha256', secret).update(payload).digest('base64url');
}
function verifyAdToken(token, userId) {
  const secret = adTokenSecret();
  if (!secret) return null;
  if (typeof token !== 'string') return null;
  const parts = token.split('.');
  if (parts.length !== 6) return null;
  const [uid, day, slotRaw, iatRaw, expRaw, sig] = parts;
  if (uid !== userId) return null;
  const expect = crypto.createHmac('sha256', secret).update(`${uid}.${day}.${slotRaw}.${iatRaw}.${expRaw}`).digest('base64url');
  const a = Buffer.from(sig); const b = Buffer.from(expect);
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) return null;
  const slot = parseInt(slotRaw, 10); const iat = parseInt(iatRaw, 10); const exp = parseInt(expRaw, 10);
  if (!Number.isInteger(slot) || slot < 1 || !Number.isInteger(iat) || iat < 1 || !Number.isInteger(exp)) return null;
  if (day !== today() || exp < Math.floor(clock.nowMs() / 1000)) return null;
  return { slot, iat };
}
// ---- serializers (exact app model fields) ----
// ---- Phase 2 helpers: XP/levels, streaks, events, missions, daily events ----
const referralCodeFor = (id) => 'HD' + crypto.createHash('sha256').update(String(id)).digest('hex').slice(0, 10).toUpperCase();
/** VIP is effective only while the subscription has not expired. */
const isPro = (u) => !!u && !!u.isPro && !(u.subscriptionExpirationDate && u.subscriptionExpirationDate < now());
const xpForLevel = (L) => 100 * (L - 1) * (L - 1);
function levelFromXp(xp) { let L = 1; while (xpForLevel(L + 1) <= (xp || 0)) L++; return L; }
async function awardXp(userId, n) { if (n) await run('UPDATE users SET xp=COALESCE(xp,0)+? WHERE id=?', n, userId); }
function dateShift(isoDate, days) { const d = new Date(isoDate + 'T00:00:00Z'); d.setUTCDate(d.getUTCDate() + days); return d.toISOString().slice(0, 10); }
async function checkinDateSet(userId) { return new Set((await all('SELECT claimDate FROM checkins WHERE userId=?', userId)).map((r) => r.claimDate)); }
function dayDiff(a, b) { return Math.round((Date.parse(a + 'T00:00:00Z') - Date.parse(b + 'T00:00:00Z')) / 86400e3); }
/**
 * Streak run anchored at `endDate`, WITH the 1-day grace (CODE_READINESS
 * item 5): walking backwards, a single missed day inside the run is
 * forgiven — it pauses the streak instead of resetting it, and the missed
 * day does NOT count toward the streak length. A second missed day ends
 * the run. Returns {streak (claimed days only), gapUsed}.
 */
async function streakRun(userId, endDate) {
  const set = await checkinDateSet(userId);
  let streak = 0; let gapUsed = false; let d = endDate;
  while (true) {
    if (set.has(d)) { streak++; d = dateShift(d, -1); continue; }
    // A missing day consumes the grace only when the run RESUMES after it
    // (a claimed day exists on the far side). A missing day that simply
    // ends the run is its start boundary — no grace spent there.
    if (!gapUsed && streak > 0 && set.has(dateShift(d, -1))) { gapUsed = true; d = dateShift(d, -1); continue; }
    break;
  }
  return { streak, gapUsed };
}
async function lastClaimDate(userId) { const r = await get('SELECT MAX(claimDate) d FROM checkins WHERE userId=?', userId); return r ? r.d : null; }
/**
 * Full streak status for today. The run stays ALIVE while at most one day
 * has been missed since the last claim (gap = full days between the last
 * claim and today: 0 claimed today, 1 claimed yesterday, 2 = exactly one
 * missed day). Missing 2+ days (gap >= 3) resets the streak to 0.
 *  - graceAvailable: the streak is alive and the user still has their one
 *    free miss unused (an internal gap not yet consumed and gap <= 1).
 *  - streakAtRisk: the streak dies if the user does not check in today
 *    (the grace is already consumed, or today is the last grace day).
 */
async function streakStatus(userId) {
  const t = today();
  const last = await lastClaimDate(userId);
  if (!last) return { streak: 0, alive: false, gapUsed: false, daysSinceLastClaim: null, graceAvailable: false, streakAtRisk: false, claimedToday: false };
  const gap = dayDiff(t, last);
  const run = await streakRun(userId, last);
  const alive = gap <= 2 && run.streak > 0;
  return {
    streak: alive ? run.streak : 0,
    alive,
    gapUsed: run.gapUsed,
    daysSinceLastClaim: gap,
    graceAvailable: alive && !run.gapUsed && gap <= 1,
    streakAtRisk: alive && gap !== 0 && (gap >= 2 || run.gapUsed),
    claimedToday: gap === 0,
  };
}
async function currentStreak(userId) { return (await streakStatus(userId)).streak; }
/** Streak (claimed days) as it stood before today's check-in — the ladder position base. */
async function streakBeforeToday(userId) {
  const last = await lastClaimDate(userId);
  if (!last) return 0;
  const gap = dayDiff(today(), last);
  if (gap < 1 || gap > 2) return 0; // claimed today (guarded by caller) or 2+ days missed -> reset
  return (await streakRun(userId, last)).streak;
}
async function activeEvent() {
  const t = now();
  // NULL bounds are open-ended (an event with no end date must still fire).
  return (await get('SELECT * FROM events WHERE active=1 AND (startsAt IS NULL OR startsAt<=?) AND (endsAt IS NULL OR endsAt>=?) ORDER BY multiplier DESC LIMIT 1', t, t)) || null;
}
async function eventMultiplier() { const e = await activeEvent(); return e ? e.multiplier : 1; }
async function bumpDailyEvent(userId, metric, n = 1) {
  await run('INSERT INTO user_daily_events(userId,eventDate,metric,count) VALUES(?,?,?,?) ON DUPLICATE KEY UPDATE count=count+VALUES(count)', userId, today(), metric, n);
}
async function dailyEventCount(userId, metric) { const r = await get('SELECT count FROM user_daily_events WHERE userId=? AND eventDate=? AND metric=?', userId, today(), metric); return r ? r.count : 0; }
async function missionProgress(userId, mission) {
  if (mission.metric === 'watch_episodes') return (await get('SELECT COUNT(DISTINCT episodeId) c FROM watch_events WHERE userId=? AND eventDate=?', userId, today())).c;
  if (mission.metric === 'watch_minutes') { const r = await get('SELECT seconds FROM watch_time_daily WHERE userId=? AND watchDate=?', userId, today()); return r ? Math.floor(r.seconds / 60) : 0; }
  if (mission.metric === 'likes' || mission.metric === 'shares') return await dailyEventCount(userId, mission.metric);
  if (mission.metric === 'checkin') return (await get('SELECT 1 x FROM checkins WHERE userId=? AND claimDate=?', userId, today())) ? 1 : 0;
  return 0;
}
// Retention multiplier: loyal viewers earn more per watched block. +X% per check-in streak day
// (capped) plus +Y% per level above 1 (levels come from XP = more watching).
async function retentionBonusPct(userId) {
  try {
    const streak = (await streakRun(userId, today())).streak || 0;
    const u = await get('SELECT xp FROM users WHERE id=?', userId);
    const level = levelFromXp(u ? u.xp : 0);
    const streakPct = Math.min(settings.getSetting('watch_streak_bonus_cap_pct'), streak * settings.getSetting('watch_streak_bonus_pct_per_day'));
    return Math.max(0, streakPct + Math.max(0, level - 1) * settings.getSetting('watch_level_bonus_pct_per_level'));
  } catch { return 0; }
}
async function watchTimeState(userId) {
  const row = await get('SELECT * FROM watch_time_daily WHERE userId=? AND watchDate=?', userId, today());
  const seconds = row ? row.seconds : 0; const blocksClaimed = row ? row.blocksClaimed : 0;
  const paidCoins = row ? (row.paidCoins || 0) : 0;
  const perBlock = settings.getSetting('watch_time_coins_per_block');
  const blockMinutes = settings.getSetting('watch_time_block_minutes');
  const cap = settings.getSetting('watch_time_daily_cap_coins');
  const minutesToday = Math.floor(seconds / 60);
  const totalBlocks = blockMinutes > 0 ? Math.floor(minutesToday / blockMinutes) : 0;
  const unclaimedBlocks = Math.max(0, totalBlocks - blocksClaimed);
  // The daily cap is enforced on ACTUAL coins paid today (paidCoins), so an
  // event multiplier can never push payouts past the cap, and sub-1x
  // multipliers never burn unclaimed blocks.
  const bonusPct = await retentionBonusPct(userId);
  const claimableCoins = Math.max(0, Math.min(Math.round(unclaimedBlocks * perBlock * (await eventMultiplier()) * (1 + bonusPct / 100)), cap - paidCoins));
  return { bonusPct, seconds, blocksClaimed, paidCoins, minutesToday, totalBlocks, unclaimedBlocks, alreadyPaid: paidCoins, claimableCoins, perBlock, blockMinutes, cap };
}

function userJson(u) {
  const xp = u.xp || 0;
  // Round 4: the synced consent record (PATCH /auth/me 'consent'), parsed
  // back out of its JSON column; null until the app syncs one.
  let consent = null;
  if (u.consentJson) { try { consent = JSON.parse(u.consentJson); } catch { consent = null; } }
  // The viewer's own object. One name per fact (name, image, isGuest, isPro) and
  // nothing the audience has no use for: no firebaseUid, no device row, no build
  // metadata. The operator's copy is adminUserJson below.
  return { id: u.id, email: u.email, name: u.name, image: u.image,
    isGuest: !!u.isGuest, isPro: isPro(u),
    coinBalance: u.coinBalance, autoplayNext: !!u.autoplayNext, videoQuality: u.videoQuality || 'auto',
    notificationsEnabled: u.notificationsEnabled == null ? true : !!u.notificationsEnabled,
    subscriptionExpirationDate: u.subscriptionExpirationDate, locale: u.locale,
    referralCode: u.referralCode || referralCodeFor(u.id), xp, level: levelFromXp(xp), consent,
    createdAt: u.createdAt, linkedAt: u.linkedAt || u.updatedAt };
}
/**
 * The operator's copy of a user: the audience object plus what the dashboard draws.
 * Kept apart so a public response can never carry it by accident.
 */
function adminUserJson(u) {
  return { ...userJson(u), firebaseUid: u.firebaseUid, displayName: u.name, photoUrl: u.image,
    deviceId: u.deviceId, isAnonymous: !!u.isGuest, isVip: isPro(u), platform: u.platform,
    appVersion: u.appVersion, updatedAt: u.updatedAt };
}
// Validates (by magic bytes) and stores an uploaded JPEG/PNG/WebP in the thumbs folder.
async function broadcastNow({ title, text, deepLink, imageUrl }) {
  const t = now(); let inbox = 0;
  const payloadJson = deepLink ? JSON.stringify({ deepLink, ...(deepLink.startsWith('series:') ? { contentId: deepLink.slice(7) } : {}) }) : null;
  for (const u of await all('SELECT id FROM users')) { await run('INSERT INTO notifications(id,userId,type,title,body,imageUrl,payload,createdAt) VALUES(?,?,?,?,?,?,?,?)', await auth.uid(), u.id, 'broadcast', title, text, imageUrl || null, payloadJson, t); inbox++; }
      const S = settings.getSettings(); const appId = S.onesignal_app_id || process.env.ONESIGNAL_APP_ID || ''; const key = S.onesignal_rest_key || process.env.ONESIGNAL_API_KEY || '';
      let push;
      if (!appId || !key) push = { sent: false, reason: 'OneSignal App ID / REST API key not set yet (App Settings). The message was added to every user\'s in-app inbox only.' };
      else {
        try {
          const payload = { app_id: appId, included_segments: ['Total Subscriptions'], headings: { en: title }, contents: { en: text }, data: deepLink ? { deepLink } : {}, android_sound: 'default', priority: 10 };
          if (imageUrl) { payload.large_icon = imageUrl; payload.big_picture = imageUrl; }
          const r = await fetch((process.env.ONESIGNAL_API_URL || 'https://api.onesignal.com/notifications') + '?c=push', { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: 'Key ' + key }, body: JSON.stringify(payload), signal: AbortSignal.timeout(15000) });
          const j = await r.json().catch(() => ({}));
          push = r.ok ? { sent: true, id: j.id || null, recipients: j.recipients ?? null } : { sent: false, reason: 'OneSignal refused: ' + (JSON.stringify(j.errors || j).slice(0, 200)) };
        } catch (e) { push = { sent: false, reason: 'Could not reach OneSignal: ' + e.message }; }
      }
      await run('INSERT INTO push_log(id,title,body,deepLink,imageUrl,inboxCount,pushSent,detail,createdAt) VALUES(?,?,?,?,?,?,?,?,?)', await auth.uid(), title, text, deepLink || null, imageUrl || null, inbox, push.sent ? 1 : 0, JSON.stringify(push), t);
  return { inbox, push };
}

// ---------- COIN BUBBLE NOTIFICATIONS (server foundation, PARKED: hero.bubbleNotify.enabled defaults to false) ----------
// Owner spec (22:04, Dec 3): a coin bubble drops every 6 hours; a notification is wanted at drop time only if the app was NOT opened in the last 3 hours;
// at most 4 a day. With the flag off nothing runs, nothing is written, and the endpoint answers empty. No push provider is called and the app never reads this yet.
const bubbleNotifyCfg = () => {
  const c = Object.assign({ enabled: false, cadenceHours: 6, quietHours: 3 }, heroCfg().bubbleNotify || {});
  const i = (v, d, lo, hi) => (Number.isInteger(v) && v >= lo && v <= hi ? v : d);
  return { enabled: c.enabled === true, cadenceHours: i(c.cadenceHours, 6, 1, 24), quietHours: i(c.quietHours, 3, 0, 24) };
};
const BUBBLE_TICK_WINDOW_MS = 15 * 60000; // a slot is only evaluated within 15 min of its start, so a late tick never fires a stale notification
async function bubbleEnsureTable() {
  await run('CREATE TABLE IF NOT EXISTS bubble_notifications(id TEXT PRIMARY KEY, userId TEXT NOT NULL, slot TEXT NOT NULL, dueAt TEXT NOT NULL, status TEXT NOT NULL, createdAt TEXT NOT NULL, UNIQUE(userId, slot))');
}
/** Works out which users are due a coin-bubble notification for the current slot and records them. No-op when the flag is off. */
async function runBubbleNotifyJob() {
  const c = bubbleNotifyCfg();
  if (!c.enabled) return { ran: false };
  const d = new Date(); const slotIdx = Math.floor(d.getHours() / c.cadenceHours);
  const slotStart = new Date(d.getFullYear(), d.getMonth(), d.getDate(), slotIdx * c.cadenceHours, 0, 0, 0);
  if (d - slotStart > BUBBLE_TICK_WINDOW_MS) return { ran: false, reason: 'outside slot start window' };
  await bubbleEnsureTable();
  const slot = today() + '#' + slotIdx; const dueAt = slotStart.toISOString();
  const quietSince = new Date(slotStart.getTime() - c.quietHours * 3600e3).toISOString();
  const users = await all("SELECT u.id id, COALESCE((SELECT MAX(lastSeenAt) FROM user_devices v WHERE v.userId=u.id), u.updatedAt) seen FROM users u WHERE COALESCE(u.notificationsEnabled,1)=1 AND NOT EXISTS (SELECT 1 FROM bubble_notifications b WHERE b.userId=u.id AND b.slot=?)", slot);
  let due = 0, suppressed = 0;
  await tx(async q => { for (const u of users) {
    const recent = u.seen && u.seen > quietSince; // opened the app inside the quiet window before the drop: no notification
    await q.run('INSERT IGNORE INTO bubble_notifications(id,userId,slot,dueAt,status,createdAt) VALUES(?,?,?,?,?,?)', await auth.uid(), u.id, slot, dueAt, recent ? 'suppressed' : 'due', now());
    recent ? suppressed++ : due++;
  } });
  return { ran: true, slot, due, suppressed };
}
/** Sends scheduled pushes whose time has come. Called every 30 s from server.js. */
async function runScheduledPush() {
  const due = await all("SELECT * FROM scheduled_push WHERE status='pending' AND sendAt <= ? ORDER BY sendAt LIMIT 5", now());
  for (const d of due) {
    await run("UPDATE scheduled_push SET status='sending' WHERE id=?", d.id);
    try {
      const r = await broadcastNow({ title: d.title, text: d.body, deepLink: d.deepLink || '', imageUrl: d.imageUrl || '' });
      await run("UPDATE scheduled_push SET status='sent', detail=? WHERE id=?", JSON.stringify(r.push), d.id);
    } catch (e) { await run("UPDATE scheduled_push SET status='failed', detail=? WHERE id=?", String(e.message).slice(0, 200), d.id); }
  }
  try { await runBubbleNotifyJob(); } catch (e) { console.error('[bubble] job failed', e && e.message); }
}
const AD_PLACEMENTS = ['app_open', 'home', 'episode_end', 'between_episodes'];
function imageAdJson(a) {
  return { id: a.id, title: a.title, imageUrl: a.imageUrl, linkUrl: a.linkUrl || '', skipSeconds: a.skipSeconds, placement: a.placement, everyN: a.everyN, maxPerDay: a.maxPerDay, repeatSeconds: a.repeatSeconds || 0, sortOrder: a.sortOrder, active: !!a.active };
}
function saveImage(dataBase64, prefix) {
  const mm = /^(?:data:image\/(?:jpeg|png|webp);base64,)?([A-Za-z0-9+/=\s]+)$/.exec(String(dataBase64 || ''));
  if (!mm) return { error: 'dataBase64 must be a base64 JPEG, PNG or WebP image' };
  const buf = Buffer.from(mm[1], 'base64');
  const kind = buf.length > 12 && buf[0] === 0xff && buf[1] === 0xd8 ? 'jpg'
    : buf.length > 12 && buf.slice(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) ? 'png'
    : buf.length > 12 && buf.slice(0, 4).toString() === 'RIFF' && buf.slice(8, 12).toString() === 'WEBP' ? 'webp' : null;
  if (!kind) return { error: 'File is not a JPEG, PNG or WebP image' };
  if (buf.length > 3.5e6) return { error: 'Image is too large (max 3.5MB)' };
  fs.mkdirSync(THUMBS_DIR, { recursive: true });
  const name = prefix.replace(/[^A-Za-z0-9_-]/g, '') + '-' + Date.now().toString(36) + '.' + kind;
  fs.writeFileSync(path.join(THUMBS_DIR, name), buf);
  return { url: '/thumbs/' + name };
}
function sponsorJson(s) { return { id: s.id, name: s.name, logoUrl: absUrl(s.logoUrl), linkUrl: s.linkUrl || null, area: s.area, seriesId: s.seriesId || null, sortOrder: s.sortOrder, active: !!s.active, showInPlayer: !!s.showInPlayer, body: s.body || null, episodeNumber: s.episodeNumber || null, atSeconds: s.atSeconds || 0, position: s.position || 'bottom-right', durationSeconds: 3 }; }
function genreJson(g) { return { id: g.id, slug: g.slug, name: g.name, genreNameZh: g.genreNameZh || null, description: g.description, iconUrl: g.iconUrl, colorHex: g.colorHex, sortOrder: g.sortOrder }; }
const PUBLIC_BASE = (process.env.PUBLIC_BASE_URL || process.env.RENDER_EXTERNAL_URL || '').replace(/\/$/, '');
const absUrl = (u) => (u && u.startsWith('/') && PUBLIC_BASE ? PUBLIC_BASE + u : u);
// F8 (R12 C1/C2/H1): a series is PLAYABLE only when at least one of its
// episodes carries a real hosted video URL. Series imported from the content
// shards arrive metadata-only (every shard videoUrl is empty until a hosting
// step fills it); they stay in the DB and in the admin views, but every public
// catalogue surface filters them out with this fragment so the app never
// presents a series the viewer cannot actually play.
// REPAIR (C1): "playable" must mean the same thing everywhere in this file,
// and playback resolves a dub's URL when the episode itself has none — so an
// episode counts as having media when it carries a hosted videoUrl OR at
// least one dub row with a hosted URL. (Before, the definitions looked only
// at episodes.videoUrl: dub-only series were suppressed from every catalogue
// surface while their episodes could in fact stream via ?lang=.)
const EPISODE_MEDIA_SQL = "(pe.videoUrl IS NOT NULL AND TRIM(pe.videoUrl) <> '' OR EXISTS (SELECT 1 FROM episode_dubs pd WHERE pd.episodeId = pe.id AND pd.videoUrl IS NOT NULL AND TRIM(pd.videoUrl) <> ''))";
const playableSqlFor = (ref) => `EXISTS (SELECT 1 FROM episodes pe WHERE pe.seriesId = ${ref} AND ${EPISODE_MEDIA_SQL})`;
const PLAYABLE_SQL = playableSqlFor('series.id');

// C4 (scale audit): the ranking path rebuilt the full ranked id list from the
// catalogue on every request. Cache it behind a version stamp that the series
// and episode write paths bump, with a short TTL so a write path we do not own
// (the catalog import script, a manual SQL fix) still refreshes within a minute.
const CATALOGUE_CACHE_TTL_MS = 60 * 1000;
const rankIdCache = { stamp: null, at: 0, order: null };
// Bounds on the search candidate sets: a broad query must not pull the whole
// catalogue into JS. Both sit far above any page the app asks for.
const SEARCH_LIKE_CAP = 300;
const SEARCH_LIGHT_CAP = 2000;
// C5 (hard candidate bound). Before this, the fuzzy pass hydrated every
// pinyin/fuzzy hit in the light scan and ranked them all, so the bound was the
// scan size: at the 2,000-series launch target SEARCH_LIGHT_CAP stopped capping
// anything and one broad query pulled the whole catalogue into JS and read it
// back row by row. Now the light projection carries the fields the ranker
// reads, fuzzy candidates are ranked straight from it, only the requested page
// is hydrated, and the fuzzy pool has its own cap. Peak work is bounded by
// these three numbers plus the page size, not by catalogue size.
const SEARCH_FUZZY_CAP = 200;
const SEARCH_LIGHT_COLS = 'id, title, titleAr, titleEn, titleZh, tags, synopsis, synopsisAr, synopsisZh, viewCount, ratingAvg, ratingCount, createdAt';
async function catalogueStamp() {
  const r = await get("SELECT `value` FROM meta WHERE `key`='catalogue_version'");
  return r ? r.value : '0';
}
async function bumpCatalogue() {
  await run("INSERT INTO meta(`key`,`value`) VALUES('catalogue_version',?) ON DUPLICATE KEY UPDATE `value`=VALUES(`value`)", Date.now() + ':' + crypto.randomUUID());
}
async function rankedIds() {
  const stamp = await catalogueStamp();
  const fresh = rankIdCache.order && rankIdCache.stamp === stamp && (Date.now() - rankIdCache.at) < CATALOGUE_CACHE_TTL_MS;
  if (!fresh) {
    rankIdCache.order = (await all(`SELECT id FROM series WHERE ${publishSql('series')} ORDER BY rankScore DESC`)).map((r) => r.id);
    rankIdCache.stamp = stamp;
    rankIdCache.at = Date.now();
  }
  return rankIdCache.order;
}
const playableCount = async seriesId => (await get("SELECT COUNT(*) c FROM episodes WHERE seriesId=? AND ((videoUrl IS NOT NULL AND TRIM(videoUrl) <> '') OR EXISTS (SELECT 1 FROM episode_dubs d WHERE d.episodeId = episodes.id AND d.videoUrl IS NOT NULL AND TRIM(d.videoUrl) <> ''))", seriesId)).c;
const episodeHasMedia = async e => !!((e.videoUrl && String(e.videoUrl).trim()) || (e.id && (await get("SELECT 1 x FROM episode_dubs WHERE episodeId=? AND videoUrl IS NOT NULL AND TRIM(videoUrl) <> '' LIMIT 1", e.id))));
// C5 (scale audit): seriesJson used to run two queries per row (playable count
// and genre lookup), so a 500-row list cost about 1000 queries. A caller that
// renders a list can build the context once for the whole page instead.
async function seriesJsonContext(rows) {
  const ids = rows.map((r) => r.id);
  const playable = new Map();
  const genres = new Map();
  const episodeCounts = new Map();
  if (ids.length) {
    const marks = ids.map(() => '?').join(',');
    const counts = await all(`SELECT e.seriesId sid, COUNT(*) c FROM episodes e WHERE e.seriesId IN (${marks}) AND ((e.videoUrl IS NOT NULL AND TRIM(e.videoUrl) <> '') OR EXISTS (SELECT 1 FROM episode_dubs d WHERE d.episodeId = e.id AND d.videoUrl IS NOT NULL AND TRIM(d.videoUrl) <> '')) GROUP BY e.seriesId`, ...ids);
    for (const r of counts) playable.set(r.sid, r.c);
  }
  // Nuclear audit D-A6: totalEpisodes is what the series is declared to have and
  // can legitimately run ahead of what is uploaded, so it is never derived. The
  // row count travels beside it as episodeCount, batched like playable, so the
  // dashboard can show both and flag the gap instead of the drift staying silent.
  if (ids.length) {
    const marks2 = ids.map(() => '?').join(',');
    for (const r of await all(`SELECT seriesId sid, COUNT(*) c FROM episodes WHERE seriesId IN (${marks2}) GROUP BY seriesId`, ...ids)) episodeCounts.set(r.sid, r.c);
  }
  const genreIds = Array.from(new Set(rows.map((r) => r.genreId).filter(Boolean)));
  if (genreIds.length) {
    const marks = genreIds.map(() => '?').join(',');
    for (const g of await all(`SELECT * FROM genres WHERE id IN (${marks})`, ...genreIds)) genres.set(g.id, g);
  }
  return { playable, genres, episodeCounts };
}
async function seriesJson(s, ctx) {
  const pub = publishState(s);
  const g = ctx && ctx.genres ? (ctx.genres.get(s.genreId) || null) : (s.genreId ? await get('SELECT * FROM genres WHERE id=?', s.genreId) : null);
  const playable = ctx && ctx.playable ? (ctx.playable.get(s.id) || 0) : await playableCount(s.id);
  // incomplete: true when the series is missing the thing that makes it look
  // finished on a shelf - a cover, or any playable episode. It is additive: a
  // client that ignores it behaves exactly as before.
  const hasCover = !!(s.coverImageUrl && String(s.coverImageUrl).trim());
  const incomplete = !hasCover || playable === 0;
  return { id: s.id, slug: s.slug, title: s.title, synopsis: s.synopsis, tagline: s.tagline, coverImageUrl: absUrl(s.coverImageUrl), heroImageUrl: absUrl(s.heroImageUrl),
    hasCover, incomplete,
    // A still taken from the series' own first episode, kept apart from the
    // real cover: the flag says which one this is, so a client can show the
    // art and still tell the difference, and a real cover replaces it plainly.
    trailerUrl: s.trailerUrl, gradientStart: s.gradientStart, gradientEnd: s.gradientEnd, genreId: s.genreId,
    genre: g ? genreJson(g) : null, genreName: g ? g.name : null, releaseYear: s.releaseYear, totalEpisodes: s.totalEpisodes, totalSeasons: s.totalSeasons,
    language: s.language || 'en', dubLanguages: await J(s.dubLanguages), isVipOnly: !!s.isVipOnly, isExclusive: !!s.isExclusive, isNew: !!s.isNew, isHot: !!s.isHot,
    isCompleted: !!s.isCompleted, isDubbed: !!s.isDubbed, likeCount: s.likeCount, ratingAvg: s.ratingAvg, ratingCount: s.ratingCount,
    rankScore: s.rankScore, isFeatured: !!s.isFeatured, sortOrder: s.sortOrder, tags: await J(s.tags),
    episodeCount: ctx && ctx.episodeCounts ? (ctx.episodeCounts.get(s.id) || 0) : (await get('SELECT COUNT(*) c FROM episodes WHERE seriesId=?', s.id)).c,
    titleAr: s.titleAr || null, titleEn: s.titleEn || null, titleZh: s.titleZh || null, synopsisAr: s.synopsisAr || null, synopsisEn: s.synopsisEn || null, synopsisZh: s.synopsisZh || null, country: s.country || null,
    // WS3: additive keys only — every existing key keeps its name and type.
    // burnedInLanguage: the language already burned into the picture ('en',
    // 'tr', 'ru'), or null when the frame is clean. The player reads it twice:
    // an English burn means our English track must not draw on top of it, and
    // any burn means the caption band moves up to clear the strip. A series
    // with no flag keeps exactly the payload and the layout it has today.
    burnedInLanguage: s.burnedInLanguage || null,
    // The one fact from the publish window a viewer can infer anyway: the day a live
    // series went out. The window itself (unpublishedAt, the scheduled/expired reason)
    // stays on the operator's copy. Absent for a series that is not live.
    ...(pub.visible && pub.publishedAt ? { publishedAt: pub.publishedAt } : {}) };
}
/**
 * The operator's copy of a series: the audience object plus the catalogue bookkeeping
 * the dashboard draws (views, the publish window, the SEO fields). Kept apart so none
 * of it can reach a viewer's screen.
 */
async function adminSeriesJson(s, ctx) {
  return { ...(await seriesJson(s, ctx)), viewCount: s.viewCount, posterGeneratedUrl: absUrl(s.posterGeneratedUrl),
    posterIsGenerated: !!s.posterIsGenerated, releaseYearDefaulted: !!s.releaseYearDefaulted,
    srtSubtitleCount: s.srtSubtitleCount || 0, seo: parseSeo(s), publishing: publishState(s) };
}

// ---- App 1.1 dashboard settings (hero_json) ----
const heroCfg = () => { try { const o = JSON.parse(settings.getSetting('hero_json') || '{}'); return o && typeof o === 'object' ? o : {}; } catch { return {}; } };
// Owner's ladder, in his own numbers: after the free episodes, the first three
// paid episodes cost 45, the next three 60, and every paid episode after that
// 45. It is positional, not a percentage of the series, and it slides with the
// free count so the first paid episode is always the first price in the list.
// Editable from the dashboard as an ordered list of prices for paid episodes;
// when the list runs out the last price repeats.
const HERO_PAID_PRICES = [45, 45, 45, 60, 60, 60, 45];
const heroFree = () => { const n = (heroCfg().unlock || {}).freeEpisodes; return Number.isInteger(n) && n >= 0 ? n : settings.getSetting('free_episodes_count'); };
const heroSequential = () => (heroCfg().unlock || {}).sequential !== false;
// Price of an episode: its own explicit price wins; else the position ladder (hero.unlock.ladder).
function heroPaidPrices() {
  const raw = (heroCfg().unlock || {}).ladder;
  if (!Array.isArray(raw) || !raw.length) return HERO_PAID_PRICES;
  // Numbers are the current shape. {price} objects are the old percentage-band
  // rows, still read in order so an untouched dashboard keeps working.
  const out = raw
    .map((x) => (typeof x === 'number' ? x : (x && Number.isFinite(x.price) ? x.price : null)))
    .filter((x) => Number.isFinite(x) && x >= 0);
  return out.length ? out : HERO_PAID_PRICES;
}
// Price of the nth paid episode: positional, repeating the last price once the
// list runs out. A long series must not keep paying the peak price.
function epPrice(e, total) {
  if (e.coinCost != null && e.coinCost > 0) return e.coinCost;
  const n = e.episodeNumber || 0;
  const free = heroFree();
  if (n <= free) return 0;
  const prices = heroPaidPrices();
  const pos = n - free; // 1 for the first paid episode
  return prices[Math.min(pos - 1, prices.length - 1)];
}
const seriesTotal = async seriesId => { const r = await get('SELECT totalEpisodes FROM series WHERE id=?', seriesId); return r ? r.totalEpisodes : 0; };
// First N episodes of every series are free (dashboard: free_episodes_count); isFree still wins per episode.
const isFreeEp = (e) => !!e.isFree || (e.episodeNumber || 0) <= heroFree();
async function episodeJson(e, user, seriesRow) {
  // isUnlocked must mirror the playback gate EXACTLY: an episode the server
  // would refuse to play (403) must never serialize as unlocked — the client
  // renders its lock from !isUnlocked. (USER_EVALUATION J2: the VIP-only
  // series' seeded ep1-2 carry isFree=1 and came back isUnlocked=true for
  // non-VIP users while GET playback returned 403 VIP_REQUIRED.)
  const premiumMode = settings.getSetting('premium_playback_mode');
  // F8: an episode with no hosted video can never play (playback answers
  // 404 VIDEO_NOT_AVAILABLE), so it must never serialize as unlocked either.
  // REPAIR (C1): media includes dubs — playback serves a dub's URL when the
  // episode itself has none, so a dub-only episode IS playable and may
  // serialize as unlocked under the normal gates below.
  const hasVideo = await episodeHasMedia(e);
  let unlocked;
  if (!hasVideo) {
    unlocked = false;
  } else if (premiumMode === 'all_playback' && !isPro(user)) {
    unlocked = false; // playback currently requires VIP for everything
  } else {
    const s = seriesRow !== undefined ? seriesRow
      : (e.seriesId ? await get('SELECT isVipOnly FROM series WHERE id=?', e.seriesId) : null);
    const vipGate = premiumMode !== 'disabled' && !!(e.isVipOnly || (s && s.isVipOnly));
    if (vipGate) unlocked = isPro(user); // passing the VIP gate also skips the coin gate in playback
    else unlocked = isFreeEp(e) || !!(user && (await get('SELECT 1 x FROM episode_unlocks WHERE userId=? AND episodeId=?', user.id, e.id)));
  }
  return { id: e.id, seriesId: e.seriesId, seasonId: e.seasonId, seasonNumber: e.seasonNumber, episodeNumber: e.episodeNumber, title: e.title,
    description: e.description, thumbnailUrl: absUrl(e.thumbnailUrl), durationSeconds: e.durationSeconds, isFree: isFreeEp(e), coinCost: isFreeEp(e) ? 0 : epPrice(e, seriesRow && seriesRow.totalEpisodes !== undefined ? seriesRow.totalEpisodes : await seriesTotal(e.seriesId)),
    isVipOnly: !!e.isVipOnly, isUnlocked: !!unlocked, publishedAt: e.publishedAt };
}
async function grantCoins(userId, amount, type, refId) {
  await run('UPDATE users SET coinBalance=coinBalance+? WHERE id=?', amount, userId);
  const u = await get('SELECT coinBalance FROM users WHERE id=?', userId);
  await run('INSERT INTO coin_transactions(id,userId,amount,type,refId,balanceAfter,createdAt) VALUES(?,?,?,?,?,?,?)', await auth.uid(), userId, amount, type, refId || null, u.coinBalance, now());
  return u.coinBalance;
}
// ---- Round 4: orders / purchase history ----
// The exact shape PurchaseHistoryScreen parses: it reads data.orders[], and
// per order: id (string), paymentMethod ?? paymentProvider, planId from
// subscriptionPlanId ?? type ?? coinPackageId, status (paid -> active),
// createdAt, revenueCatTransactionId. `type` is deliberately NOT emitted:
// the screen's planId fallback order would shadow coinPackageId with the
// literal string 'coins'. `kind` carries the same information safely.
function orderJson(o) {
  return { id: o.id, userId: o.userId, paymentProvider: o.provider,
    productId: o.productId, kind: o.kind,
    subscriptionPlanId: o.kind === 'vip' ? o.productId : null,
    coinPackageId: o.kind === 'coins' ? o.productId : null,
    amountCents: o.amountCents || 0, currency: o.currency || 'USD',
    status: o.status, revenueCatTransactionId: o.revenueCatTransactionId || null,
    periodEnd: o.periodEnd || null,
    createdAt: o.createdAt };
}
/**
 * Apply an order's entitlement through the EXISTING economy paths — this is
 * the single place orders turn into value, shared by the RevenueCat webhook
 * and the admin manual-order endpoint (no duplicate economy logic):
 *  - vip:   users.isPro + subscriptionExpirationDate (the same columns the
 *           admin VIP grant and isPro() read). Expiry comes from the store
 *           event when known, else +30 days.
 *  - coins: grantCoins() with type 'purchase' (ledger-visible, capped paths
 *           untouched). The coin amount is encoded in the product id
 *           (e.g. 'coins_500'); a coin product without an amount grants 0
 *           and is only recorded.
 */
/**
 * FIX-2 V4: canonical product catalog — the ONLY product ids the app
 * actually sells. Evidence: backend suites 6/7 and the admin manual-order
 * flow use exactly coins_100 / coins_300 / coins_500 and vip_weekly /
 * vip_monthly / vip_yearly; the Flutter client resolves subscription
 * packages dynamically from RevenueCat offerings by period (weekly /
 * monthly / yearly) and coin packs are sold through RevenueCat, not
 * Remote Config (see remote_config_service.dart topUpProductIdList).
 * A webhook product_id outside this catalog grants NOTHING.
 */
const PRODUCT_CATALOG = Object.freeze({
  coins_100: { kind: 'coins', coins: 100 },
  coins_300: { kind: 'coins', coins: 300 },
  coins_500: { kind: 'coins', coins: 500 },
  vip_weekly: { kind: 'vip', coins: 0 },
  vip_monthly: { kind: 'vip', coins: 0 },
  vip_yearly: { kind: 'vip', coins: 0 },
});
/** Sanitize a money amount: negative / non-finite / non-numeric -> 0, capped. */
function sanitizeAmountCents(v) {
  const n = typeof v === 'number' ? v : Number(v);
  if (!Number.isFinite(n) || n < 0) return 0;
  return Math.min(Math.round(n), 1e9);
}
async function applyOrderEntitlement(order, { vipExpiresAt = null } = {}) {
  if (order.kind === 'coins') {
    // FIX-2 V4: grant EXACTLY the catalog amount for a known coin product;
    // an unknown coin product grants 0 (never parse arbitrary trailing
    // digits — 'coins_999999999' previously minted 999,999,999 coins).
    const entry = PRODUCT_CATALOG[String(order.productId || '')];
    const coins = entry && entry.kind === 'coins' ? entry.coins : 0;
    if (coins > 0) await grantCoins(order.userId, coins, 'purchase', order.id);
    return;
  }
  const exp = vipExpiresAt || new Date(Date.now() + 30 * 86400e3).toISOString();
  await run('UPDATE users SET isPro=1, subscriptionExpirationDate=? WHERE id=?', exp, order.userId);
}
/** Insert an order row and apply its entitlement atomically. */
async function recordOrder(
  { userId, provider, productId, kind, amountCents = 0, currency = 'USD', status = 'paid', revenueCatTransactionId = null, vipExpiresAt = null }
) {
  // SIM-B F2 support: VIP orders expose the real period end. It is the
  // store event's expiration when known; for a PAID order without one
  // (admin manual grants) it is the expiry applyOrderEntitlement will
  // actually apply (+30 days), computed here so both stay identical.
  const periodEnd = kind === 'vip'
    ? (vipExpiresAt || (status === 'paid' ? new Date(Date.now() + 30 * 86400e3).toISOString() : null))
    : null;
  const order = { id: await auth.uid(), userId, provider, productId, kind, amountCents: sanitizeAmountCents(amountCents), currency, status, revenueCatTransactionId, periodEnd, createdAt: now() };
  await tx(async q => {
    await q.run('INSERT INTO orders(id,userId,provider,productId,kind,amountCents,currency,status,revenueCatTransactionId,periodEnd,createdAt) VALUES(?,?,?,?,?,?,?,?,?,?,?)',
      order.id, order.userId, order.provider, order.productId, order.kind, order.amountCents, order.currency, order.status, order.revenueCatTransactionId, order.periodEnd, order.createdAt);
    if (status === 'paid') await applyOrderEntitlement(order, { vipExpiresAt: periodEnd });
  });
  return order;
}
// ---- Round 4: personalized "For You" ranking (GET /home section) ----
/**
 * Rank series for one user from data that already exists: genre affinity
 * from episode_progress (completed weighs most), watch_history, favorites,
 * follows and likes (user_series). Ordering is affinity DESC, then the
 * global popularity order (rankScore, viewCount). Series the user has
 * COMPLETED (every episode has a completed episode_progress row) are
 * excluded. A user with no signals — and every guest/anonymous caller —
 * gets the plain trending order (the pre-round-4 behaviour).
 */
async function forYouSeries(user, max = 10) {
  const trending = async () => await all(`SELECT * FROM series WHERE ${publishSql('series')} ORDER BY rankScore DESC, viewCount DESC LIMIT ?`, max);
  if (!user) return await trending();
  const affinity = new Map(); // genreId -> weight
  const bump = (genreId, w) => { if (genreId) affinity.set(genreId, (affinity.get(genreId) || 0) + w); };
  for (const r of await all(`SELECT sr.genreId g, COUNT(*) c, SUM(ep.completed) done FROM episode_progress ep
      JOIN episodes e ON e.id=ep.episodeId JOIN series sr ON sr.id=e.seriesId
      WHERE ep.userId=? GROUP BY sr.id`, user.id))
    bump(r.g, r.c + 2 * (r.done || 0));
  for (const r of await all('SELECT sr.genreId g FROM watch_history wh JOIN series sr ON sr.id=wh.seriesId WHERE wh.userId=?', user.id)) bump(r.g, 1);
  for (const r of await all('SELECT sr.genreId g, us.favorite, us.following, us.liked FROM user_series us JOIN series sr ON sr.id=us.seriesId WHERE us.userId=?', user.id))
    bump(r.g, (r.favorite ? 2 : 0) + (r.following ? 2 : 0) + (r.liked ? 1 : 0));
  if (!affinity.size) return await trending();
  const completed = new Set((await all(`SELECT ep.seriesId sid FROM episode_progress ep WHERE ep.userId=? AND ep.completed=1
      GROUP BY ep.seriesId HAVING COUNT(DISTINCT ep.episodeId) >= (SELECT COUNT(*) FROM episodes e WHERE e.seriesId=ep.seriesId)`, user.id)).map((r) => r.sid));
  return (await all(`SELECT * FROM series WHERE ${publishSql('series')}`))
    .filter((s) => !completed.has(s.id))
    .sort((a, b) => ((affinity.get(b.genreId) || 0) - (affinity.get(a.genreId) || 0))
      || (b.rankScore - a.rankScore) || (b.viewCount - a.viewCount))
    .slice(0, max);
}
async function touchDevice(req, user) {
  const platform = req.headers['x-platform'], appVersion = req.headers['x-app-version'], locale = req.headers['x-locale'], deviceId = req.headers['x-device-id'];
  if (!user) return;
  if (platform || appVersion || locale || deviceId) {
    await run('UPDATE users SET platform=COALESCE(?,platform), appVersion=COALESCE(?,appVersion), locale=COALESCE(?,locale), deviceId=COALESCE(?,deviceId), updatedAt=? WHERE id=?',
      platform || null, appVersion || null, locale || null, deviceId || null, now(), user.id);
    if (deviceId) await run(`INSERT INTO user_devices(userId,deviceId,platform,appVersion,locale,lastSeenAt) VALUES(?,?,?,?,?,?)
      ON DUPLICATE KEY UPDATE platform=VALUES(platform), appVersion=VALUES(appVersion), locale=VALUES(locale), lastSeenAt=VALUES(lastSeenAt)`,
      user.id, deviceId, platform || null, appVersion || null, locale || null, now());
  }
}
async function requireAuth(req, res) {
  const m = /^Bearer\s+(.+)$/i.exec(req.headers.authorization || '');
  const p = m && (await auth.verify(m[1]));
  if (!p || p.type !== 'access') { err(res, 401, 'UNAUTHORIZED', 'Missing or invalid access token'); return null; }
  const user = await get('SELECT * FROM users WHERE id=?', p.sub);
  if (!user) { err(res, 401, 'UNAUTHORIZED', 'User not found'); return null; }
  await touchDevice(req, user);
  return await get('SELECT * FROM users WHERE id=?', user.id);
}
async function optionalAuth(req) {
  const m = /^Bearer\s+(.+)$/i.exec(req.headers.authorization || '');
  const p = m && (await auth.verify(m[1]));
  return p && p.type === 'access' ? await get('SELECT * FROM users WHERE id=?', p.sub) : null;
}
async function taskProgress(userId, t) {
  // watch_episodes counts distinct EPISODES actually watched (watch_events),
  // matching the identically-named mission metric — it previously counted
  // distinct series, which contradicted the task titles and the mission.
  if (t.actionType === 'watch_episodes') return (await get('SELECT COUNT(DISTINCT episodeId) c FROM watch_events WHERE userId=?', userId)).c;
  if (t.actionType === 'collect_series') return (await get('SELECT COUNT(*) c FROM user_series WHERE userId=? AND favorite=1', userId)).c;
  const done = await get('SELECT 1 x FROM user_reward_tasks WHERE userId=? AND slug=?', userId, t.slug);
  return done ? t.target : 0;
}
/**
 * What a one-shot reward task actually requires, read from state the server
 * holds. A starter task used to be `eligible: true` by construction and its
 * claim paid on a bare POST, so rate_app / invite_friend / enable_notifications
 * were free coins for anyone with an account (owner report 2026-12-06).
 *
 * Every branch reads a record the server itself wrote:
 *   connect_email        the account carries a linked, non-guest email
 *   invite_friend        the account has shared at least one series (share_events)
 *   watch_episodes /     the counted progress reached the target
 *   collect_series
 *   rate_app /           NOTHING server-side can check these, so they pay nothing and
 *   enable_notifications are not offered unless the owner sets reward_honor_tasks
 *                        (honor mode, and the tile says so in plain words).
 */
async function taskCondition(user, t) {
  const isMilestone = t.actionType === 'watch_episodes' || t.actionType === 'collect_series';
  if (isMilestone) {
    const progress = await taskProgress(user.id, t);
    return progress >= t.target
      ? { met: true, progress }
      : { met: false, progress, code: 'TASK_INCOMPLETE', message: `Reach ${t.target} to claim this task` };
  }
  if (t.slug === 'connect_email') {
    const okEmail = !user.isGuest && !!user.email;
    return okEmail
      ? { met: true }
      : { met: false, code: 'EMAIL_LINK_REQUIRED', message: 'Connect an email to your account before claiming this task' };
  }
  if (t.slug === 'invite_friend') {
    const shared = (await get('SELECT COUNT(*) c FROM share_events WHERE userId=?', user.id)).c;
    return shared > 0
      ? { met: true }
      : { met: false, code: 'TASK_NOT_DONE', message: 'Share a series with a friend before claiming this task' };
  }
  if (t.slug === 'rate_app' || t.slug === 'enable_notifications') {
    // Nothing in this database can check a store rating or a notification switch: the
    // evidence row is the app's word with a timestamp, and a client that posts it pays
    // itself. So these tasks pay nothing and are not offered unless the owner turns
    // reward_honor_tasks on, in which case the tile says the reward is on trust.
    const unverifiable = { unverifiable: true };
    if (!settings.getSetting('reward_honor_tasks')) {
      return { ...unverifiable, met: false, code: 'TASK_UNVERIFIABLE', message: 'This task cannot be verified yet, so it pays nothing' };
    }
    return { ...unverifiable, met: true, honor: true };
  }
  // A one-shot task with no condition we can read from state pays nothing, and it is not
  // offered either: an actionType added later without a check here is the same bug as
  // rate_app, so it takes the same path (hidden unless the owner offers honor tasks).
  return { met: false, code: 'TASK_UNVERIFIABLE', message: 'This task has no claim path yet', unverifiable: true };
}

/** Every per-user table that holds account state (used by relink + deletion). */
const USER_TABLES = ['refresh_tokens', 'user_devices', 'user_series', 'watch_history', 'episode_progress', 'episode_unlocks', 'coin_transactions', 'checkins', 'user_reward_tasks', 'reward_task_evidence', 'ad_rewards', 'notifications', 'wheel_spins', 'chest_claims', 'watch_time_daily', 'watch_events', 'watch_progress', 'share_events', 'user_daily_events', 'mission_claims', 'orders', 'arena_settlements', 'arena_ladder_rounds', 'arena_social_settlements', 'arena_house_members', 'arena_matches', 'thief_state', 'thief_log', 'series_comments', 'series_ratings'];
async function deleteUserRows(userId) { for (const t of USER_TABLES) await run(`DELETE FROM ${t} WHERE userId=?`, userId); }

async function rewardsState(user) {
  const claimedToday = !!(await get('SELECT 1 x FROM checkins WHERE userId=? AND claimDate=?', user.id, today()));
  // The 7-day ladder follows the streak WITH the 1-day grace (streakStatus):
  // one missed day pauses it, 2+ missed days restart it at Day 1 — it
  // previously advanced on lifetime claim count, so a broken streak never
  // reset the ladder.
  const streakNow = await currentStreak(user.id);
  const cyclePos = claimedToday ? (streakNow - 1) % 7 : streakNow % 7; // days of this cycle already claimed before today
  const currentDay = cyclePos + 1;
  const days = sCheckin().map((coins, i) => ({
    dayIndex: i + 1, coins,
    claimed: (i + 1) <= cyclePos || (claimedToday && i + 1 === currentDay),
    isToday: i + 1 === currentDay,
  }));
  const tasks = await Promise.all(
    await Promise.all((await all('SELECT * FROM reward_tasks WHERE COALESCE(active,1)=1 ORDER BY sortOrder')).map(async t => {
      const completed = !!(await get('SELECT 1 x FROM user_reward_tasks WHERE userId=? AND slug=?', user.id, t.slug));
      const progress = completed ? t.target : await taskProgress(user.id, t);
      // The button follows the same condition the claim handler enforces, so a
      // task that would be refused is never offered as claimable.
      const cond = await taskCondition(user, t);
      const eligible = !completed && cond.met;
      // An honor task is the one kind this server cannot check: it carries honor:true and
      // the owner's plain-words note on its description, so its tile never reads as
      // verified. It is left out of the list entirely while honor mode is off.
      const unverifiable = cond.unverifiable === true;
      const honorTask = unverifiable && settings.getSetting('reward_honor_tasks') === true;
      const note = String(settings.getSetting('reward_honor_note') || '').trim();
      const description = honorTask && note ? [t.description, note].filter(Boolean).join(' ') : t.description;
      return { slug: t.slug, title: t.title, description, coins: t.coins, actionType: t.actionType, sortOrder: t.sortOrder, completed, progress, target: t.target, eligible, honor: honorTask, unverifiable };
    }))
  );
  // A task the server cannot check is not offered at all unless the owner offered it on
  // purpose. Offering coins for a tap is the bug this list exists to prevent.
  const offeredTasks = tasks
    .filter((t) => !t.unverifiable || settings.getSetting('reward_honor_tasks') === true)
    .map(({ unverifiable, ...rest }) => rest);
  // ---- Phase 2 extensions (existing fields above are unchanged) ----
  const fresh = (await get('SELECT * FROM users WHERE id=?', user.id)) || user;
  const xp = fresh.xp || 0; const level = levelFromXp(xp);
  const spinRow = await get('SELECT * FROM wheel_spins WHERE userId=? AND spinDate=?', user.id, today());
  const freePerDay = settings.getSetting('wheel_free_spins_per_day');
  const spinsLeft = Math.max(0, freePerDay - (spinRow ? spinRow.freeUsed : 0));
  const distinctToday = (await get('SELECT COUNT(DISTINCT episodeId) c FROM watch_events WHERE userId=? AND eventDate=?', user.id, today())).c;
  const chests = await Promise.all(await Promise.all(settings.getSetting('chest_milestones').map(async ms => ({
    id: 'chest_' + ms.threshold,
    threshold: ms.threshold,
    coins: ms.coins,
    claimed: !!(await get('SELECT 1 x FROM chest_claims WHERE userId=? AND chestDate=? AND threshold=?', user.id, today(), ms.threshold)),
    unlocked: distinctToday >= ms.threshold
  }))));
  const wt = await watchTimeState(user.id);
  const missions = settings.getSetting('missions_enabled')
    ? await Promise.all(
    await Promise.all((await all('SELECT * FROM missions WHERE COALESCE(active,1)=1 ORDER BY sortOrder')).map(async ms => {
        const progress = await missionProgress(user.id, ms);
        return { slug: ms.slug, title: ms.title, description: ms.description, coins: ms.coins, progress, target: ms.target,
          completed: progress >= ms.target,
          claimed: !!(await get('SELECT 1 x FROM mission_claims WHERE userId=? AND slug=? AND claimDate=?', user.id, ms.slug, today())) };
      }))
  ) : [];
  const ev = await activeEvent();
  const streakInfo = await streakStatus(user.id);
  return { coinBalance: fresh.coinBalance, claimedToday, currentDay, days, tasks: offeredTasks,
    // Streak grace (item 5): the app warns when streakAtRisk is true and can
    // advertise the free miss while graceAvailable is true.
    graceAvailable: streakInfo.graceAvailable, streakAtRisk: streakInfo.streakAtRisk,
    daysSinceLastClaim: streakInfo.daysSinceLastClaim,
    // D18: the app asks what an extra spin costs and how many paid spins are
    // left today, so the price on the button and the price taken on the spin
    // route come from the same settings.
    wheel: { enabled: !!settings.getSetting('wheel_enabled'), spinsLeft, freeSpinsPerDay: freePerDay, segments: settings.getSetting('wheel_segments'),
      extraSpinCost: settings.getSetting('wheel_extra_spin_cost'),
      paidSpinsPerDay: settings.getSetting('wheel_paid_spins_per_day'),
      paidUsed: spinRow ? (spinRow.paidUsed || 0) : 0 },
    chests, watchTime: { enabled: !!settings.getSetting('watch_time_enabled'), minutesToday: wt.minutesToday, coinsPerBlock: wt.perBlock, blockMinutes: wt.blockMinutes, claimableCoins: wt.claimableCoins, claimedCoinsToday: wt.alreadyPaid, dailyCapCoins: wt.cap },
    missions, currentStreak: await currentStreak(user.id), xp, level, nextLevelXp: 100 * level * level,
    activeEvent: ev ? { name: ev.name, multiplier: ev.multiplier, endsAt: ev.endsAt } : null,
    referralCode: fresh.referralCode || referralCodeFor(user.id),
    // Round 2: the 24h apply-window used to be invisible until POST
    // /auth/referral failed with REFERRAL_WINDOW_CLOSED. Surface the
    // deadline (account creation + 24h) so the app can show it up front.
    referralApplyBy: fresh.createdAt && Number.isFinite(Date.parse(fresh.createdAt))
      ? new Date(Date.parse(fresh.createdAt) + 24 * 3600e3).toISOString() : null,
    hasReferred: !!fresh.referredBy };
}

async function handle(req, res, url, body) {
  const p = url.pathname.replace(/^\/api\/v1/, '');
  const q = url.searchParams;
  const rawLimit = parseInt(q.get('limit') || '40', 10);
  const limit = Number.isFinite(rawLimit) ? Math.max(1, Math.min(rawLimit, 100)) : 40; // clamp: a negative LIMIT in SQLite means "no limit"
  // Paging for the public list endpoints: ?offset= walks the catalogue.
  const pageOffset = (params) => {
    const raw = parseInt(params.get('offset') || '0', 10);
    return Number.isFinite(raw) ? Math.max(0, Math.min(raw, 100000)) : 0;
  };
  // ---------- PUBLIC SITE LINKS (no auth) ----------
  // The website's end card asks for this once on load and uses the URLs for its
  // store badges and social icons. Only https is ever returned, so a bad row in
  // the settings table cannot turn an icon into a javascript: or http: link.
  if (req.method === 'GET' && p === '/site/links') {
    const S = settings.getSettings();
    const clean = (v) => {
      const t = typeof v === 'string' ? v.trim() : '';
      return /^https:\/\/[^\s]+$/i.test(t) ? t : null;
    };
    return ok(res, {
      appStore: clean(S.app_store_url),
      googlePlay: clean(S.google_play_url),
      // The site renders an icon only for a network that has a URL, so an empty
      // slot shows nothing rather than a dead link.
      social: {
        facebook: clean(S.social_facebook),
        instagram: clean(S.social_instagram),
        tiktok: clean(S.social_tiktok),
        youtube: clean(S.social_youtube),
        x: clean(S.social_x),
        telegram: clean(S.social_telegram),
      },
    });
  }
  // ---------- PUBLIC APP CONFIG (no auth; EXEMPT from maintenance — the app needs it to know maintenance is on) ----------
  if (req.method === 'GET' && p === '/config') {
    const S = settings.getSettings();
    return ok(res, {
      maintenanceMode: !!S.maintenance_mode, premiumPlaybackMode: S.premium_playback_mode,
      maintenanceMessage: S.maintenance_message ? String(S.maintenance_message) : null,
      paywallDailyCap: !!S.paywall_daily_cap,
      // camelCase, because the app looks these up by exact name and falls back to
      // true: a snake_case key here is a flag the owner cannot turn off. The two
      // legacy keys ride along for one release (see src/config-features.js).
      features: featuresFromSettings(S),
      promo: { intervalSeconds: Math.max(5, S.promo_interval_seconds || 10) },
      freeEpisodes: S.free_episodes_count,
      ads: { interstitialEnabled: !!S.interstitial_enabled, everyEpisodes: Math.max(1, S.interstitial_every_episodes), minGapSeconds: S.interstitial_min_gap_seconds, androidUnitId: S.admob_interstitial_android || '', iosUnitId: S.admob_interstitial_ios || '' },
      push: { oneSignalAppId: S.onesignal_app_id || '' },
      brand: { watermarkEnabled: !!S.watermark_enabled, watermarkOpacityPct: Math.min(100, Math.max(5, S.watermark_opacity_pct)), watermarkSizePct: Math.min(40, Math.max(4, S.watermark_size_pct)) },
      player: { skipIntroWindowSeconds: S.skip_intro_window_seconds, skipIntroToSeconds: S.skip_intro_to_seconds, autoNextCountdownSeconds: S.auto_next_countdown_seconds },
      visual: { defaultThemePreset: S.default_theme_preset, confettiEnabled: !!S.confetti_enabled, hapticsEnabled: !!S.haptics_enabled, accentColorOverride: S.accent_color_override },
      experience: { weatherEnabled: !!S.exp_weather_enabled, danmakuEnabled: !!S.exp_danmaku_enabled, dailyHubEnabled: !!S.exp_daily_hub_enabled, danmakuGapSeconds: Math.max(4, S.exp_danmaku_gap_seconds || 9), peakHour: Math.min(23, Math.max(0, S.exp_peak_hour || 0)), featuredSeriesId: Math.max(0, S.exp_featured_series_id || 0), watcherSeconds: String(S.exp_watcher_seconds || '').split(',').map(Number).filter(n => Number.isInteger(n) && n > 0).slice(0, 10) },
      // offerDiscountPercent is clamped here: the app must never be told a
      // discount that could reach 100 and make the featured item free.
      economy: { episodeUnlockCoinCost: S.episode_unlock_coin_cost, wheelFreeSpinsPerDay: S.wheel_free_spins_per_day, offerDiscountPercent: Math.min(90, Math.max(1, Number.isFinite(S.offer_discount_percent) ? S.offer_discount_percent : 30)) },
      hero: heroCfg(),
      // Additive: every hero key with the value the app will actually use (stored value over the app default).
      heroEffective: heroDefaults.heroEffective(heroCfg()),
      appVersion: APP_VERSION,
    });
  }
  // ---------- REVENUECAT WEBHOOK (Round 4; server-to-server, no user auth) ----------
  // Exempt from the maintenance gate on purpose: purchases must keep
  // recording while the app is down, and RevenueCat retries non-2xx.
  // Auth is the shared secret: when REVENUECAT_WEBHOOK_SECRET is set, the
  // caller must present it either as `Authorization: Bearer <secret>`
  // (RevenueCat's own webhook auth scheme) or as an HMAC-SHA256 hex
  // signature of the raw body in `x-webhook-signature`. When the secret is
  // UNSET the endpoint accepts ONLY in dev auth mode (AUTH_DEV_MODE=1 /
  // FIREBASE_AUTH_DEV=1) — a production deploy without the secret gets 503
  // WEBHOOK_NOT_CONFIGURED instead of an open entitlement-minting endpoint.
  if (req.method === 'POST' && p === '/webhooks/revenuecat') {
    const secret = process.env.REVENUECAT_WEBHOOK_SECRET || '';
    if (secret) {
      const bearer = /^Bearer\s+(.+)$/i.exec(req.headers.authorization || '');
      const sigHex = String(req.headers['x-webhook-signature'] || '');
      const expectSig = crypto.createHmac('sha256', secret).update(req.rawBody || '').digest('hex');
      const eq = (a, b) => { const ba = Buffer.from(String(a)); const bb = Buffer.from(String(b)); return ba.length === bb.length && crypto.timingSafeEqual(ba, bb); };
      if (!((bearer && eq(bearer[1], secret)) || (sigHex && eq(sigHex, expectSig))))
        return err(res, 401, 'INVALID_SIGNATURE', 'Webhook signature verification failed');
    } else {
      // D-A9 follow-up: with no secret, dev auth mode used to be the only gate,
      // so a staging box started from the dev env file minted VIP from anywhere.
      // Now the unsigned path also requires the call to arrive on the loopback
      // interface with no proxy forwarding headers, which is what local tests and
      // the bundle generator do; anything else gets 503 like a production deploy.
      const ra = String((req.socket && req.socket.remoteAddress) || '');
      const loopback = ra === '127.0.0.1' || ra === '::1' || ra === '::ffff:127.0.0.1';
      const proxied = !!(req.headers['x-forwarded-for'] || req.headers['x-real-ip'] || req.headers['forwarded']);
      if ((await auth.firebaseAuthMode()) !== 'dev' || !loopback || proxied)
        return err(res, 503, 'WEBHOOK_NOT_CONFIGURED', 'REVENUECAT_WEBHOOK_SECRET is not set');
    }
    const ev = (body && typeof body === 'object' && body.event && typeof body.event === 'object') ? body.event : body;
    const rcUserId = ev.app_user_id || ev.original_app_user_id || null;
    const productId = ev.product_id || null;
    const txId = ev.transaction_id || ev.original_transaction_id || ev.id || null;
    const type = String(ev.type || 'INITIAL_PURCHASE').toUpperCase();
    const target = rcUserId ? await get('SELECT * FROM users WHERE id=?', rcUserId) : null;
    if (!target || !productId) return ok(res, { received: true, applied: false, reason: !target ? 'unknown_user' : 'missing_product' });
    // FIX-2 V4: unknown product_id -> NO entitlement and NO order row,
    // mirroring the unknown_user / missing_product path above (200,
    // applied:false). This stops a valid-secret delivery for e.g.
    // 'coins_999999999' from minting arbitrary coins.
    const catalogEntry = PRODUCT_CATALOG[String(productId)];
    if (!catalogEntry) return ok(res, { received: true, applied: false, reason: 'unknown_product' });
    // Idempotency: RevenueCat retries deliveries; a transaction id may be
    // recorded exactly once, so a retry can never re-grant coins/VIP time.
    if (txId && (await get('SELECT 1 x FROM orders WHERE revenueCatTransactionId=?', txId)))
      return ok(res, { received: true, applied: false, duplicate: true });
    // SIM-B F1: classification is by PRODUCT, not by what the delivery
    // happens to carry — a coin product (coins_<n>) delivered WITH
    // entitlement_ids is still a coin purchase, never a VIP grant.
    const kind = catalogEntry.kind;
    // FIX-2 V4: sanitize the amount — a negative, non-finite or
    // non-numeric price must never persist as amountCents (previously
    // price:-99999 persisted amountCents:-9999900). Malformed amounts
    // clamp to 0; the entitlement for a legitimate catalog event is
    // unchanged.
    let amountCents = (typeof ev.price_in_pence === 'number' && Number.isFinite(ev.price_in_pence)) ? sanitizeAmountCents(ev.price_in_pence)
      : ((typeof ev.price === 'number' && Number.isFinite(ev.price)) ? sanitizeAmountCents(ev.price * 100) : 0);
    let currency = typeof ev.currency === 'string' && ev.currency ? ev.currency : 'USD';
    const expiresAt = Number.isFinite(ev.expiration_at_ms) ? new Date(ev.expiration_at_ms).toISOString() : null;
    // SIM-B F4: consumables have no lifecycle — an EXPIRATION/CANCELLATION
    // for a coin product must not mint a bogus order row or apply anything.
    if ((type === 'EXPIRATION' || type === 'CANCELLATION') && kind === 'coins')
      return ok(res, { received: true, applied: false, reason: 'consumable_lifecycle_event_ignored' });
    // SIM-B F5b: lifecycle events often carry no price — inherit
    // amount/currency from the user's most recent PAID order for the
    // same product so the recorded row is not a misleading 0/USD.
    if ((type === 'EXPIRATION' || type === 'CANCELLATION') && !Number.isFinite(ev.price_in_pence) && !Number.isFinite(ev.price)) {
      const prev = await get("SELECT amountCents, currency FROM orders WHERE userId=? AND productId=? AND status='paid' ORDER BY createdAt DESC, id DESC LIMIT 1", target.id, productId);
      if (prev) { amountCents = prev.amountCents || 0; currency = prev.currency || currency; }
    }
    if (type === 'EXPIRATION') {
      // Subscription lapsed: record it and let isPro() lapse the access by
      // pinning the expiry at the event's expiration time.
      const order = await recordOrder({ userId: target.id, provider: 'revenuecat', productId, kind, amountCents, currency, status: 'expired', revenueCatTransactionId: txId, vipExpiresAt: expiresAt });
      if (kind === 'vip') await run('UPDATE users SET subscriptionExpirationDate=? WHERE id=?', expiresAt || now(), target.id);
      return ok(res, { received: true, applied: true, orderId: order.id });
    }
    if (type === 'CANCELLATION' || type === 'BILLING_ISSUE') {
      // Access continues until expiry on a cancellation — record only.
      const order = await recordOrder({ userId: target.id, provider: 'revenuecat', productId, kind, amountCents, currency, status: 'cancelled', revenueCatTransactionId: txId, vipExpiresAt: expiresAt });
      return ok(res, { received: true, applied: false, orderId: order.id });
    }
    const order = await recordOrder({ userId: target.id, provider: 'revenuecat', productId, kind, amountCents, currency, status: 'paid', revenueCatTransactionId: txId, vipExpiresAt: expiresAt });
    return ok(res, { received: true, applied: true, orderId: order.id });
  }
  // ---------- MAINTENANCE MODE (settings store; admin API is a separate handler and stays up) ----------
  if (settings.getSetting('maintenance_mode')) {
    // SIM-C Bug 6 (polish): surface the configured maintenance_message in
    // the 503 body when set; the gate's status/code are unchanged.
    const maintMsg = settings.getSetting('maintenance_message');
    return err(res, 503, 'MAINTENANCE', maintMsg ? String(maintMsg) : 'HERO DRAMA is temporarily down for maintenance. Please try again soon!');
  }
  // ---------- PLAYBACK TOKEN VERIFY (public: a CDN/reverse proxy calls this; the HMAC is the credential) ----------
  if (req.method === 'GET' && p === '/playback/verify') {
    if (!playbackSecret()) return err(res, 404, 'NOT_FOUND', 'Playback signing is not enabled');
    const episodeId = q.get('episodeId') || ''; const userId = q.get('userId') || '';
    const exp = parseInt(q.get('exp') || '0', 10); const sig = q.get('sig') || '';
    const expect = Buffer.from(playbackSig(episodeId, userId, exp));
    const given = Buffer.from(sig);
    const valid = given.length === expect.length && crypto.timingSafeEqual(given, expect)
      && Number.isInteger(exp) && exp > Math.floor(Date.now() / 1000);
    if (!valid) return err(res, 403, 'INVALID_SIGNATURE', 'Playback token is invalid or expired');
    return ok(res, { valid: true, episodeId, userId, exp });
  }
  // ---------- SIGNED HLS MANIFEST + SEGMENTS ----------
  // Public on purpose, exactly like /playback/verify above and like the MP4
  // files behind a CDN: the per-viewer signature on the URL IS the credential,
  // and a player fetching a segment does not carry a bearer token. Registered
  // before the auth gate so segment requests are not rejected for lacking one.
  if (req.method === 'GET' && p.startsWith('/playback/hls/')) return playbackHls.handle(req, res, url);
  // ---------- CN OAUTH (WeChat / QQ / Weibo / Douyin) ----------
  // Wired, NOT verified against the real providers. Needs, per provider, env
  // OAUTH_<WECHAT|QQ|WEIBO|DOUYIN>_SECRET (and the public app id from the dashboard
  // Hero settings login.<provider>AppId or env OAUTH_<P>_APP_ID). Without them the
  // callback redirects to the app with error=not_configured (no fake success).
  let om; if (req.method === 'GET' && (om = /^\/auth\/oauth\/(wechat|qq|weibo|douyin)\/callback$/.exec(p))) {
    const prov = om[1]; const PU = prov.toUpperCase();
    const appBack = (qs) => { res.writeHead(302, { Location: 'com.shortdrama.watch://login-callback?provider=' + prov + '&' + qs }); return res.end(); };
    const appId = process.env['OAUTH_' + PU + '_APP_ID'] || ((heroCfg().login || {})[prov + 'AppId']) || '';
    const secret = process.env['OAUTH_' + PU + '_SECRET'] || '';
    const code = q.get('code');
    if (!appId || !secret) return appBack('error=not_configured');
    if (!code) return appBack('error=cancelled');
    const base = process.env.PUBLIC_API_BASE || ((req.headers['x-forwarded-proto'] || 'https') + '://' + req.headers.host);
    const redirectUri = base.replace(/\/+$/, '') + '/api/v1/auth/oauth/' + prov + '/callback';
    const J = async (u, init) => { const r = await fetch(u, init); const t = await r.text(); try { return JSON.parse(t); } catch { return Object.fromEntries(new URLSearchParams(t)); } };
    let openid = null, name = null, image = null;
    try {
      if (prov === 'wechat') {
        const t = await J('https://api.weixin.qq.com/sns/oauth2/access_token?' + new URLSearchParams({ appid: appId, secret, code, grant_type: 'authorization_code' }));
        openid = t.unionid || t.openid;
        if (t.access_token && t.openid) { const u = await J('https://api.weixin.qq.com/sns/userinfo?' + new URLSearchParams({ access_token: t.access_token, openid: t.openid })); name = u.nickname; image = u.headimgurl; }
      } else if (prov === 'qq') {
        const t = await J('https://graph.qq.com/oauth2.0/token?' + new URLSearchParams({ grant_type: 'authorization_code', client_id: appId, client_secret: secret, code, redirect_uri: redirectUri, fmt: 'json' }));
        if (t.access_token) {
          const me = await J('https://graph.qq.com/oauth2.0/me?' + new URLSearchParams({ access_token: t.access_token, fmt: 'json' }));
          openid = me.openid;
          if (openid) { const u = await J('https://graph.qq.com/user/get_user_info?' + new URLSearchParams({ access_token: t.access_token, oauth_consumer_key: appId, openid })); name = u.nickname; image = u.figureurl_qq_1; }
        }
      } else if (prov === 'weibo') {
        const t = await J('https://api.weibo.com/oauth2/access_token', { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: new URLSearchParams({ client_id: appId, client_secret: secret, grant_type: 'authorization_code', code, redirect_uri: redirectUri }) });
        openid = t.uid;
        if (t.access_token && t.uid) { const u = await J('https://api.weibo.com/2/users/show.json?' + new URLSearchParams({ access_token: t.access_token, uid: t.uid })); name = u.screen_name; image = u.avatar_large; }
      } else {
        const t = await J('https://open.douyin.com/oauth/access_token/', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ client_key: appId, client_secret: secret, code, grant_type: 'authorization_code' }) });
        openid = t.data && t.data.open_id;
      }
    } catch (e) { console.error('[oauth] exchange failed', prov, e && e.message); return appBack('error=exchange_failed'); }
    if (!openid) return appBack('error=exchange_failed');
    global.__oauthTickets = global.__oauthTickets || new Map();
    const ticket = await auth.uid();
    global.__oauthTickets.set(ticket, { prov, openid: String(openid), name: name || null, image: image || null, exp: Date.now() + 120000 });
    return appBack('ticket=' + ticket);
  }
  if (req.method === 'POST' && p === '/auth/oauth/exchange') {
    const tk = global.__oauthTickets && global.__oauthTickets.get(body && body.ticket);
    if (!tk || tk.exp < Date.now() || tk.prov !== body.provider) return err(res, 401, 'INVALID_TICKET', 'Sign-in ticket is invalid or expired');
    global.__oauthTickets.delete(body.ticket);
    const fuid = 'oauth:' + tk.prov + ':' + tk.openid;
    let user = await get('SELECT * FROM users WHERE firebaseUid=?', fuid);
    if (!user) {
      const id = await auth.uid(); const t = now();
      await run('INSERT INTO users(id,firebaseUid,email,name,image,deviceId,isGuest,coinBalance,createdAt,updatedAt,linkedAt,referralCode,xp) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)',
        id, fuid, null, tk.name, tk.image, body.deviceId || null, 0, 0, t, t, t, referralCodeFor(id), 0);
      await grantCoins(id, sWelcome(), 'welcome_bonus', null);
      user = await get('SELECT * FROM users WHERE id=?', id);
    }
    await touchDevice(req, user); user = await get('SELECT * FROM users WHERE id=?', user.id);
    return ok(res, { tokens: await auth.issueTokens(user.id), user: userJson(user) });
  }
  // ---------- AUTH ----------
  // Dashboard preview sign-in: a DEVELOPMENT affordance, off unless PREVIEW_AUTH_ENABLED is
  // explicitly set. The dashboard hosts the real app in a phone frame and every sign-in path
  // in the app is Firebase, which the web build has no Firebase app for. With the flag on,
  // this issues an ORDINARY session for one fixed demo user: same token shape, same expiry,
  // same middleware, so every screen behaves as it does for a real user. With the flag off
  // it answers exactly what an unknown path answers, so a server without the flag does not
  // have this route at all. It is never a user-facing sign-in.
  const previewAuthEnabled = () => /^(1|true|yes)$/i.test(String(process.env.PREVIEW_AUTH_ENABLED || ''));
  const PREVIEW_USER_ID = 'user-preview-demo';
  if (req.method === 'POST' && p === '/auth/preview') {
    if (!previewAuthEnabled()) return err(res, 404, 'NOT_FOUND', `No route ${req.method} ${p}`);
    let pu = await get('SELECT * FROM users WHERE id=?', PREVIEW_USER_ID);
    if (!pu) {
      const t = now();
      await run('INSERT INTO users(id,firebaseUid,email,name,image,deviceId,isGuest,coinBalance,createdAt,updatedAt,linkedAt) VALUES(?,?,?,?,?,?,?,?,?,?,?)',
        PREVIEW_USER_ID, 'preview:demo', 'preview@local', 'Preview Demo (dashboard)', null, null, 1, 0, t, t, t);
      await grantCoins(PREVIEW_USER_ID, sWelcome(), 'welcome_bonus', null);
      pu = await get('SELECT * FROM users WHERE id=?', PREVIEW_USER_ID);
    }
    const previewTokens = await auth.issueTokens(PREVIEW_USER_ID);
    return ok(res, { tokens: previewTokens, user: userJson(pu), preview: true });
  }
  if (req.method === 'POST' && p === '/auth/firebase') {
    // Mode gate (auth.firebaseAuthMode): real RS256 verification when
    // FIREBASE_PROJECT_ID is set; explicit dev mode only via AUTH_DEV_MODE=1
    // (or legacy FIREBASE_AUTH_DEV=1); otherwise 501 like production.
    const authMode = await auth.firebaseAuthMode();
    if (authMode === 'none') return err(res, 501, 'AUTH_NOT_CONFIGURED', 'Firebase verification not configured (set FIREBASE_PROJECT_ID, or AUTH_DEV_MODE=1 for local dev)');
    if (!body.idToken) return err(res, 400, 'VALIDATION', 'idToken is required');
    // FIX-1 V2: a non-string idToken is an invalid token, never a 500.
    if (typeof body.idToken !== 'string') return err(res, 401, 'INVALID_TOKEN', 'Firebase ID token could not be verified');
    let claims;
    if (authMode === 'dev') {
      claims = await auth.devDecodeFirebaseToken(body.idToken);
    } else {
      try { claims = await auth.verifyFirebaseIdToken(body.idToken); }
      catch (e) { console.error('[auth] Firebase verification error', e); claims = null; }
      if (!claims) return err(res, 401, 'INVALID_TOKEN', 'Firebase ID token could not be verified');
    }
    let user = await get('SELECT * FROM users WHERE firebaseUid=?', claims.firebaseUid);
    if (!user) {
      const id = await auth.uid(); const t = now();
      await run('INSERT INTO users(id,firebaseUid,email,name,image,deviceId,isGuest,coinBalance,createdAt,updatedAt,linkedAt,referralCode,xp) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)',
        id, claims.firebaseUid, claims.email, claims.name, claims.picture, body.deviceId || null, claims.email ? 0 : 1, 0, t, t, t, referralCodeFor(id), 0);
      const welcome = sWelcome();
      await grantCoins(id, welcome, 'welcome_bonus', null);
      await run('INSERT INTO notifications(id,userId,type,title,body,createdAt) VALUES(?,?,?,?,?,?)', await auth.uid(), id, 'welcome', 'Welcome to HERO DRAMA!', `You received ${welcome} free coins. Start watching now!`, t);
      user = await get('SELECT * FROM users WHERE id=?', id);
    } else {
      // Returning user: refresh profile fields from the fresh token's claims
      // (a guest who has since verified an email must not stay isGuest=1).
      // SIM-C Bug 1: the claim name only FILLS an empty stored name — it
      // must never overwrite a name the user set via PATCH /auth/me.
      await run("UPDATE users SET email=COALESCE(?,email), name=CASE WHEN name IS NULL OR TRIM(name)='' THEN COALESCE(?,name) ELSE name END, image=COALESCE(?,image), isGuest=?, deviceId=COALESCE(?,deviceId), linkedAt=? WHERE id=?",
        claims.email, claims.name, claims.picture, claims.email ? 0 : user.isGuest, body.deviceId || null, now(), user.id);
    }
    await touchDevice(req, user); user = await get('SELECT * FROM users WHERE id=?', user.id);
    return ok(res, { tokens: await auth.issueTokens(user.id), user: userJson(user) });
  }
  if (req.method === 'POST' && p === '/auth/refresh') {
    if (!body.refreshToken) return err(res, 400, 'VALIDATION', 'refreshToken is required');
    // Check the user still exists BEFORE rotating (rotation consumes the old
    // token; a vanished user previously crashed this handler to a 500).
    const pre = await auth.verify(body.refreshToken);
    if (!pre || pre.type !== 'refresh' || !(await get('SELECT 1 x FROM users WHERE id=?', pre.sub)))
      return err(res, 401, 'INVALID_REFRESH', 'Invalid or revoked refresh token');
    const tokens = await auth.rotateRefresh(body.refreshToken);
    if (!tokens) return err(res, 401, 'INVALID_REFRESH', 'Invalid or revoked refresh token');
    const payload = await auth.verify(tokens.accessToken);
    const user = await get('SELECT * FROM users WHERE id=?', payload.sub);
    if (!user) return err(res, 401, 'INVALID_REFRESH', 'Invalid or revoked refresh token');
    return ok(res, { tokens, user: userJson(user) });
  }
  // all routes below need auth except public catalog GETs (still accept optional auth)
  // WS4 (accounts): these six POSTs exist so a person can create a session in
  // the first place, so they cannot require one. The list is exact paths, not a
  // prefix: /auth/relink and the rest still require a token.
  const PUBLIC_POST = ['/auth/register', '/auth/login', '/auth/guest', '/auth/password/forgot', '/auth/password/reset', '/auth/email/verify', '/auth/email/verify/resend'];
  const PUBLIC = req.method === 'GET' && ['/categories', '/discover', '/for-you', '/search', '/home', '/shorts', '/sponsors', '/legal', '/image-ads', '/locales', '/countries', '/faqs', '/footer-links', '/site/links'].includes(p) || (req.method === 'GET' && /^\/genres\/[^/]+\/series$/.test(p)) || (req.method === 'GET' && /^\/series\/[^/]+$/.test(p)) || (req.method === 'GET' && /^\/series\/[^/]+\/episodes$/.test(p))
    || (req.method === 'GET' && /^\/pages\/[^/]+$/.test(p))
    || (req.method === 'GET' && /^\/series\/[^/]+\/translations$/.test(p))
    // WS2: the media file route serves posters, thumbnails, logos and CMS images
    // to a client that has no token yet (a home screen renders before sign-in).
    // Video is refused inside the route itself; playback signs its own URLs.
    || (req.method === 'GET' && /^\/media\/file\/.+$/.test(p))
    // WS9 (launch page): a visitor with no account can sign up, and the page can
    // count a view, without a token. Exact paths and patterns only - nothing else
    // under /api/v1/ becomes public by this.
    || (req.method === 'POST' && ['/interest', '/events/view', '/events/series-click'].includes(p))
    || (req.method === 'GET' && /^\/watch\/[^/]+\/first(\.mp4)?$/.test(p))
    // The per-episode stream. Public at this gate only so the free preview can
    // be fetched from a browser; the route itself refuses every episode past
    // the free ones without a session and an unlock (features/growth/routes.js).
    || (req.method === 'GET' && /^\/watch\/[^/]+\/\d+\/(video\.mp4|[a-z]{2,3}(?:-[a-z0-9]{2,8})?\.vtt)$/i.test(p))
    || (req.method === 'GET' && p === '/stats/public');
  const PUBLIC_FINAL = PUBLIC || (req.method === 'POST' && PUBLIC_POST.includes(p));
  let user = PUBLIC_FINAL ? await optionalAuth(req) : await requireAuth(req, res);
  if (!PUBLIC_FINAL && !user) return;
  if (req.method === 'POST' && p === '/auth/relink') {
    // Nuclear audit: an object here reached the SQLite binder and threw a 500
    // (node:sqlite reads a plain object as a named-parameter bag). A wrong-typed id is
    // a client error, not a server fault.
    if (body.guestUserId !== undefined && body.guestUserId !== null && typeof body.guestUserId !== 'string')
      return err(res, 400, 'VALIDATION', 'guestUserId must be a string');
    const guestId = body.guestUserId;
    if (!guestId || guestId === user.id) return ok(res, { success: true });
    const guest = await get('SELECT * FROM users WHERE id=?', guestId);
    if (!guest) return ok(res, { success: true }); // already merged/deleted — idempotent
    // Only ANONYMOUS guest accounts may be merged away. Previously ANY account
    // id could be merged+deleted by any logged-in user (account takeover).
    if (!guest.isGuest) return err(res, 403, 'INVALID_GUEST', 'Only a guest account can be merged into your account');
    // FIX-2 V5: ownership proof — the caller must present a valid
    // credential belonging to the GUEST account (its access token in
    // guestAccessToken, or its refresh token in guestRefreshToken).
    // Previously knowing/guessing a guest UUID alone was enough to merge
    // and DELETE that account. The Flutter client still holds the guest
    // session's tokens in TokenStore when relink is called (captured in
    // AuthService._rememberGuestForRelink before the token exchange
    // overwrites them), so the legitimate flow can always supply this.
    {
      let proved = false;
      const at = typeof body.guestAccessToken === 'string' ? body.guestAccessToken : null;
      if (at) { const pl = await auth.verify(at); if (pl && pl.type === 'access' && pl.sub === guestId) proved = true; }
      if (!proved) {
        const rt = typeof body.guestRefreshToken === 'string' ? body.guestRefreshToken : null;
        if (rt) {
          const pl = await auth.verify(rt);
          if (pl && pl.type === 'refresh' && pl.sub === guestId) {
            const row = await get('SELECT revoked, expiresAt FROM refresh_tokens WHERE tokenHash=?', await auth.hash(rt));
            if (row && !row.revoked && row.expiresAt > now()) proved = true;
          }
        }
      }
      if (!proved) return err(res, 403, 'GUEST_OWNERSHIP_REQUIRED', 'Relink requires a valid credential belonging to the guest account');
    }
    // The whole merge is ONE transaction: previously the coin grant ran before
    // an unguarded watch_history UPDATE that could throw on a PK conflict,
    // leaving the guest alive — and every client retry granted the coins again.
    await tx(async q => {
      // Conflict-safe moves: rows that would collide with the primary
      // account's own rows are dropped with the guest (primary wins).
      // MySQL refuses an UPDATE whose subquery reads its own target table, so
      // the collision check is done from the rows themselves, inside this
      // transaction, instead of with a self-referencing subquery.
      const keyOf = (r, keys) => JSON.stringify(keys.map((k) => String(r[k])));
      const moveKeyed = async (table, keys) => {
        const cols = keys.join(', ');
        const mine = new Set((await q.all(`SELECT ${cols} FROM ${table} WHERE userId=?`, user.id))
          .map((r) => keyOf(r, keys)));
        const theirs = await q.all(`SELECT ${cols} FROM ${table} WHERE userId=?`, guestId);
        for (const r of theirs) {
          if (mine.has(keyOf(r, keys))) continue;
          const where = keys.map((k) => `${k}=?`).join(' AND ');
          await q.run(`UPDATE ${table} SET userId=? WHERE userId=? AND ${where}`,
            user.id, guestId, ...keys.map((k) => r[k]));
        }
      };
      await moveKeyed('watch_history', ['seriesId']);
      await moveKeyed('episode_progress', ['episodeId']);
      await moveKeyed('user_series', ['seriesId']);
      await moveKeyed('episode_unlocks', ['episodeId']);
      await moveKeyed('checkins', ['claimDate']);
      await moveKeyed('ad_rewards', ['claimDate']);
      await moveKeyed('wheel_spins', ['spinDate']);
      await moveKeyed('watch_time_daily', ['watchDate']);
      await moveKeyed('user_reward_tasks', ['slug']);
      await moveKeyed('chest_claims', ['chestDate', 'threshold']);
      await moveKeyed('watch_events', ['episodeId', 'eventDate']);
      await moveKeyed('watch_progress', ['episodeId', 'eventDate']);
      await moveKeyed('share_events', ['seriesId', 'eventDate']);
      await moveKeyed('user_daily_events', ['eventDate', 'metric']);
      await moveKeyed('mission_claims', ['slug', 'claimDate']);
      await q.run('UPDATE notifications SET userId=? WHERE userId=?', user.id, guestId);
      // Scalar state: XP adds up; VIP carries over; referral parent carries if unset.
      await q.run('UPDATE users SET xp=COALESCE(xp,0)+? WHERE id=?', guest.xp || 0, user.id);
      if (guest.isPro && !user.isPro) await q.run('UPDATE users SET isPro=1, subscriptionExpirationDate=COALESCE(subscriptionExpirationDate,?) WHERE id=?', guest.subscriptionExpirationDate, user.id);
      if (!user.referredBy && guest.referredBy) await q.run('UPDATE users SET referredBy=? WHERE id=?', guest.referredBy, user.id);
      if (guest.coinBalance > 0) await grantCoins(user.id, guest.coinBalance, 'relink_merge', guestId);
      await deleteUserRows(guestId);
      await q.run('DELETE FROM users WHERE id=?', guestId);
    });
    return ok(res, { success: true });
  }
  if (req.method === 'GET' && p === '/auth/me') return ok(res, { user: userJson(user) });
  if (req.method === 'POST' && p === '/auth/logout') {
    // Family revocation: EVERY refresh token this user holds (all sessions /
    // devices) is revoked, not just the one optionally named in the body.
    // Access tokens are stateless and simply expire on their own (<= 1h).
    await run('UPDATE refresh_tokens SET revoked=1 WHERE userId=?', user.id);
    return ok(res, { success: true });
  }
  if (req.method === 'PATCH' && p === '/auth/me') {
    // Strict allow-list patch of the CALLER's own profile (user is always the
    // authenticated caller — there is no id parameter to abuse).
    const ALLOWED = ['name', 'image', 'autoplayNext', 'videoQuality', 'locale', 'notificationsEnabled', 'consent'];
    const keys = Object.keys(body || {});
    for (const k of keys) if (!ALLOWED.includes(k)) return err(res, 400, 'BAD_FIELD', `Unknown field: ${k}`);
    if (!keys.length) return err(res, 400, 'VALIDATION', 'At least one field is required');
    const bad = (msg) => err(res, 400, 'VALIDATION', msg);
    const sets = {}; // column -> value
    if (body.name !== undefined) {
      if (typeof body.name !== 'string') return bad('name must be a string');
      const v = body.name.trim();
      if (v.length < 1 || v.length > 60) return bad('name must be 1-60 characters');
      sets.name = v;
    }
    if (body.image !== undefined) {
      if (typeof body.image !== 'string' || body.image.length > 500) return bad('image must be a string of at most 500 characters');
      sets.image = body.image;
    }
    if (body.autoplayNext !== undefined) {
      if (typeof body.autoplayNext !== 'boolean') return bad('autoplayNext must be a boolean');
      sets.autoplayNext = body.autoplayNext ? 1 : 0;
    }
    if (body.videoQuality !== undefined) {
      if (!['auto', '1080p', '720p', '480p', '360p'].includes(body.videoQuality)) return bad('videoQuality must be one of auto|1080p|720p|480p|360p');
      sets.videoQuality = body.videoQuality;
    }
    if (body.locale !== undefined) {
      if (typeof body.locale !== 'string' || body.locale.length < 2 || body.locale.length > 10) return bad('locale must be a string of 2-10 characters');
      sets.locale = body.locale;
    }
    if (body.notificationsEnabled !== undefined) {
      if (typeof body.notificationsEnabled !== 'boolean') return bad('notificationsEnabled must be a boolean');
      sets.notificationsEnabled = body.notificationsEnabled ? 1 : 0;
    }
    if (body.consent !== undefined) {
      // Round 4: the app's local consent record (version + timestamp +
      // granular choices from the consent chain), synced for signed-in
      // users. Stored verbatim as JSON after strict shape validation.
      const c = body.consent;
      if (!c || typeof c !== 'object' || Array.isArray(c)) return bad('consent must be an object');
      if (!Number.isInteger(c.version) || c.version < 1 || c.version > 1000) return bad('consent.version must be an integer 1..1000');
      if (typeof c.analytics !== 'boolean' || typeof c.profiling !== 'boolean') return bad('consent.analytics and consent.profiling must be booleans');
      if (c.updatedAt !== undefined && (typeof c.updatedAt !== 'string' || c.updatedAt.length > 40)) return bad('consent.updatedAt must be an ISO timestamp string');
      sets.consentJson = JSON.stringify({ version: c.version, analytics: c.analytics, profiling: c.profiling, updatedAt: c.updatedAt || now() });
    }
    const cols = Object.keys(sets);
    await run(`UPDATE users SET ${cols.map((c) => c + '=?').join(',')}, updatedAt=? WHERE id=?`, ...cols.map((c) => sets[c]), now(), user.id);
    return ok(res, { user: userJson(await get('SELECT * FROM users WHERE id=?', user.id)) });
  }
  if (req.method === 'GET' && p === '/me/transactions') {
    const rawTxLimit = parseInt(q.get('limit') || '50', 10);
    const txLimit = Number.isFinite(rawTxLimit) ? Math.max(1, Math.min(rawTxLimit, 100)) : 50;
    const rawTxOffset = parseInt(q.get('offset') || '0', 10);
    const txOffset = Number.isFinite(rawTxOffset) ? Math.max(0, rawTxOffset) : 0;
    const total = (await get('SELECT COUNT(*) c FROM coin_transactions WHERE userId=?', user.id)).c;
    const items = (await all('SELECT * FROM coin_transactions WHERE userId=? ORDER BY createdAt DESC, id DESC LIMIT ? OFFSET ?', user.id, txLimit, txOffset))
      .map((t) => ({ id: t.id, amount: t.amount, type: t.type, refId: t.refId, balanceAfter: t.balanceAfter, createdAt: t.createdAt }));
    return ok(res, { items, total });
  }
  if (req.method === 'GET' && p === '/user/orders') {
    // Round 4: purchase history for PurchaseHistoryScreen — caller-only,
    // newest-first, paged like /me/transactions. The list key is `orders`
    // (that is what the screen reads), items use orderJson's exact shape.
    const rawOLimit = parseInt(q.get('limit') || '50', 10);
    const oLimit = Number.isFinite(rawOLimit) ? Math.max(1, Math.min(rawOLimit, 100)) : 50;
    const rawOOffset = parseInt(q.get('offset') || '0', 10);
    const oOffset = Number.isFinite(rawOOffset) ? Math.max(0, rawOOffset) : 0;
    const total = (await get('SELECT COUNT(*) c FROM orders WHERE userId=?', user.id)).c;
    const orders = (await all('SELECT * FROM orders WHERE userId=? ORDER BY createdAt DESC, id DESC LIMIT ? OFFSET ?', user.id, oLimit, oOffset)).map(orderJson);
    return ok(res, { orders, total });
  }
  if (req.method === 'POST' && p === '/auth/referral') {
    if (!settings.getSetting('referrals_enabled')) return err(res, 403, 'FEATURE_DISABLED', 'Referrals are disabled');
    if (user.referredBy) return err(res, 409, 'ALREADY_REFERRED', 'A referral code was already applied to this account');
    // Referrals are a new-user incentive: accounts older than 24h can no
    // longer apply a code (previously any two aged accounts could refer each
    // other retroactively and both collect).
    if (Date.now() - Date.parse(user.createdAt) > 24 * 3600e3) return err(res, 403, 'REFERRAL_WINDOW_CLOSED', 'Referral codes can only be applied within 24 hours of sign-up');
    const code = String(body.code || '').trim().toUpperCase();
    const ownCode = user.referralCode || referralCodeFor(user.id);
    if (!code || code === ownCode) return err(res, 400, 'INVALID_CODE', 'Invalid referral code');
    const referrer = await get('SELECT * FROM users WHERE referralCode=?', code);
    if (!referrer || referrer.id === user.id) return err(res, 400, 'INVALID_CODE', 'Invalid referral code');
    // Anti-Sybil daily cap: without it, a farm of fresh guest accounts each
    // applying this code (and merging their bonuses back via relink) mints
    // unlimited coins for the referrer (security audit E6). The cap counts
    // 'referral' grants paid to this referrer today (UTC); the once-ever
    // referee grant is over-counted by at most 1, which is acceptable.
    const cap = settings.getSetting('referral_daily_reward_cap');
    const earnedToday = (await get("SELECT COUNT(*) c FROM coin_transactions WHERE userId=? AND type='referral' AND SUBSTRING(createdAt,1,10)=?", referrer.id, utcToday())).c;
    if (earnedToday >= cap) return err(res, 429, 'REFERRAL_DAILY_CAP', 'This referral code has reached its daily reward limit — try again tomorrow');
    const refereeBonus = settings.getSetting('referral_bonus_referee');
    const balance = await tx(async q => {
      await q.run('UPDATE users SET referredBy=? WHERE id=?', referrer.id, user.id);
      await grantCoins(referrer.id, settings.getSetting('referral_bonus_referrer'), 'referral', user.id);
      return await grantCoins(user.id, refereeBonus, 'referral', referrer.id);
    });
    return ok(res, { success: true, coins: refereeBonus, balance });
  }
  if (req.method === 'DELETE' && p === '/auth/account') {
    // Full erasure: previously only refresh_tokens + the user row were
    // deleted, orphaning history, transactions, notifications and all
    // economy state forever.
    // Nuclear audit: series_comments and series_ratings were missing from
    // USER_TABLES, so a deleted account's comments stayed on the series page and its
    // stars stayed in the average. Ratings are denormalised onto series.ratingAvg /
    // ratingCount (see POST /series/:id/rate), so the affected series are recomputed
    // here - otherwise the count on screen disagrees with the rows behind it.
    await tx(async q => {
      const rated = (await q.all('SELECT DISTINCT seriesId FROM series_ratings WHERE userId=?', user.id)).map((r) => r.seriesId);
      await deleteUserRows(user.id);
      await q.run('DELETE FROM users WHERE id=?', user.id);
      for (const sid of rated) {
        const agg = await q.get('SELECT AVG(stars) a, COUNT(*) n FROM series_ratings WHERE seriesId=?', sid);
        await q.run('UPDATE series SET ratingAvg=?, ratingCount=? WHERE id=?', agg.n ? Math.round(agg.a * 10) / 10 : 0, agg.n, sid);
      }
    });
    return ok(res, { success: true });
  }
  // ---------- CATALOG ----------
  // Sponsors strip: area=home -> sponsors for the home screen; area=series&seriesId=X -> that series page.
  if (req.method === 'GET' && p === '/sponsors') {
    const area = q.get('area') || 'home', sid = q.get('seriesId') || '';
    const rows = (await all('SELECT * FROM sponsors WHERE active=1 ORDER BY sortOrder, name')).filter((s) =>
      area === 'overlay' ? s.area === 'overlay' && (!s.seriesId || s.seriesId === sid) && (!s.episodeNumber || String(s.episodeNumber) === (q.get('episodeNumber') || '')) : s.area === 'overlay' ? false : area === 'promo' ? s.area === 'promo' && (!s.seriesId || !sid || s.seriesId === sid) : s.area === 'promo' ? false : area === 'player' ? !!s.showInPlayer && (!s.seriesId || s.seriesId === sid) : area === 'series' ? (s.area === 'series' || s.area === 'both') && (!s.seriesId || s.seriesId === sid) : (s.area === 'home' || s.area === 'both'));
    return ok(res, { sponsors: rows.map(sponsorJson) });
  }
  // Image ads (dashboard-managed): placement = app_open | home | episode_end | between_episodes.
  if (req.method === 'GET' && p === '/image-ads') {
    const pl = q.get('placement') || '';
    const rows = (await all('SELECT * FROM image_ads WHERE active=1 AND imageUrl IS NOT NULL ORDER BY sortOrder, createdAt')).filter((a) => !pl || a.placement === pl);
    return ok(res, { ads: rows.map(imageAdJson) });
  }
  // Legal pages: placeholder values + page overrides edited in the dashboard. Public on purpose (store review needs it).
  if (req.method === 'GET' && p === '/legal') {
    let o = {}; try { o = JSON.parse(settings.getSetting('legal_json') || '{}'); } catch { o = {}; }
    return ok(res, { values: (o && o.values) || {}, pages: (o && o.pages) || {} });
  }
  // A genre row with no published series behind it drew a chip that opened an
  // empty list - Mafia, at 12:06, with nothing tagged. The facets endpoint
  // already answers this way; the chips answer it the same way now, so a stray
  // genre row can never become a chip the viewer can tap and find nothing in.
  if (req.method === 'GET' && p === '/categories') {
    const visible = publishSql('s');
    return ok(res, { genres: (await all(`SELECT * FROM genres WHERE id IN (SELECT DISTINCT s.genreId FROM series s WHERE s.genreId IS NOT NULL AND ${visible}) ORDER BY sortOrder`)).map(genreJson) });
  }
  let m;
  if (req.method === 'GET' && (m = /^\/genres\/([^/]+)\/series$/.exec(p))) {
    // Genre sort chips: the client sends ?sort= (views / newest /
    // episodes - see _SortChips in discover_content.dart) and until now it
    // was never read, so every order silently fell back to catalogue
    // order and the chips did nothing. Unknown/absent = catalogue order.
    // F16 hand-merge: F8's PLAYABLE_SQL filter applies here too, so a
    // genre list cannot surface unplayable series.
    const gid = decodeURIComponent(m[1]);
    const gSort = String(q.get('sort') || '');
    const gOrder = gSort === 'views'
      ? 'viewCount DESC, sortOrder'
      : gSort === 'newest'
        ? 'releaseYear DESC, createdAt DESC, sortOrder'
        : gSort === 'episodes'
          ? 'totalEpisodes ASC, sortOrder'
          : 'sortOrder';
    // Wiring (C1): the catalogue is far bigger than one page, so the list must
    // page. total/limit/offset/hasMore let a client walk it and stop.
    const gOffset = pageOffset(q);
    const gTotal = Number(((await get(`SELECT COUNT(*) AS c FROM series WHERE genreId=? AND ${publishSql('series')}`, gid)) || {}).c) || 0;
    const gRows = await all(`SELECT * FROM series WHERE genreId=? AND ${publishSql('series')} ORDER BY ${gOrder} LIMIT ? OFFSET ?`, gid, limit, gOffset);
    return ok(res, { series: await Promise.all(gRows.map(seriesJson)), total: gTotal, limit, offset: gOffset, hasMore: gOffset + gRows.length < gTotal });
  }
  if (req.method === 'GET' && p === '/discover') {
    const f = q.get('filter') || 'popular';
    const order = f === 'latest' ? 'releaseYear DESC, createdAt DESC' : f === 'ranking' ? 'rankScore DESC' : 'viewCount DESC';
    // Wiring (C1): paging for the same reason as the genre list above; the
    // total counts playable series so hasMore cannot promise unplayable rows.
    const dOffset = pageOffset(q);
    const dTotal = Number(((await get(`SELECT COUNT(*) AS c FROM series WHERE ${publishSql('series')}`)) || {}).c) || 0;
    const rows = await all(`SELECT * FROM series WHERE ${publishSql('series')} ORDER BY ${order} LIMIT ? OFFSET ?`, limit, dOffset);
    const page = { total: dTotal, limit, offset: dOffset, hasMore: dOffset + rows.length < dTotal };
    if (f !== 'ranking') return ok(res, { ...page, series: await Promise.all(rows.map(seriesJson)) });
    // Ranking responses gain rankDelta vs the stored daily snapshot
    // (prevIndex - currentIndex; positive = moved up). First ever = all 0.
    const fullOrder = await rankedIds();
    let snap = null;
    const snapRow = await get("SELECT `value` FROM meta WHERE `key`='rank_snapshot'");
    if (snapRow) { try { snap = JSON.parse(snapRow.value); } catch { snap = null; } }
    const prevOrder = snap && Array.isArray(snap.order) ? snap.order : [];
    const series = await Promise.all(await Promise.all(rows.map(async s => {
      const cur = fullOrder.indexOf(s.id);
      const prev = prevOrder.indexOf(s.id);
      return { ...(await seriesJson(s)), rankDelta: prev >= 0 && cur >= 0 ? prev - cur : 0 };
    })));
    if (!snap || snap.date !== today()) {
      await run("INSERT INTO meta(`key`,`value`) VALUES('rank_snapshot',?) ON DUPLICATE KEY UPDATE `value`=VALUES(`value`)", JSON.stringify({ date: today(), order: fullOrder }));
    }
    return ok(res, { ...page, series });
  }
  if (req.method === 'GET' && p === '/for-you')
    // SIM-C Bug 2: same personalized logic as GET /home's For You section
    // (affinity-ranked, completed excluded; guests get trending fallback).
    return ok(res, { series: await Promise.all((await forYouSeries(user, limit)).map(seriesJson)) });
  if (req.method === 'GET' && p === '/search') {
    // U4 ranked search (search_rank.js): weighted field tiers (exact
    // title > titleZh > prefix > substring), pinyin matching for Chinese
    // titles, and edit-distance typo tolerance. The LIKE pass below is
    // only the first candidate source now; pinyin/fuzzy candidates are
    // gathered from a light title projection and hydrated, then the union
    // is ranked in JS. Sort options and the suggestion list are dashboard
    // settings (hero.search), with the defaults below. The response adds
    // total/hasMore and honours ?offset= alongside the existing ?limit=.
    const rawQ = String(q.get('q') || '').trim();
    // C4b (scale audit): an empty q is browse, not search. It used to go
    // through the LIKE pass and the ranking pool, so the candidate cap decided
    // how much of the catalogue it could reach and total was the size of that
    // pool. It is a plain paged query now, with its own COUNT: total is the
    // real number of playable series, paging walks all of them, and nothing
    // here is ranked. Non-empty queries are unchanged.
    if (!rawQ) {
      const hsB = heroCfg().search || {};
      const ALL_B = ['relevance', 'newest', 'rating', 'views'];
      const enabledB = Array.isArray(hsB.enabledSorts)
        ? hsB.enabledSorts
        : (typeof hsB.enabledSorts === 'string' ? hsB.enabledSorts.split(',') : []);
      const sortsB = enabledB.map((x) => String(x).trim()).filter((x) => ALL_B.includes(x));
      const allowedB = sortsB.length ? sortsB : ALL_B;
      let sortB = String(q.get('sort') || hsB.defaultSort || 'relevance');
      if (!ALL_B.includes(sortB) || !allowedB.includes(sortB)) sortB = 'relevance';
      const orderB = sortB === 'newest'
        ? 'releaseYear DESC, createdAt DESC'
        : sortB === 'rating'
          ? 'ratingAvg DESC, ratingCount DESC'
          : sortB === 'views'
            ? 'viewCount DESC'
            : 'rankScore DESC';
      const offsetB = Math.max(parseInt(q.get('offset') || '0', 10) || 0, 0);
      const totalB = (await get(`SELECT COUNT(*) c FROM series WHERE ${publishSql('series')}`)).c;
      const rowsB = await all(`SELECT * FROM series WHERE ${publishSql('series')} ORDER BY ${orderB} LIMIT ? OFFSET ?`, limit, offsetB);
      return ok(res, { series: await Promise.all(rowsB.map(seriesJson)), sort: sortB, sorts: allowedB, suggestions: [], total: totalB, hasMore: offsetB + rowsB.length < totalB, candidatesCapped: false });
    }
    const term = '%' + likeEscape(rawQ) + '%';
    const needle = searchRank.normalizeText(rawQ);
    const pq = searchRank.pinyinQueryOf(rawQ);
    // C1 repair (S1): a non-empty query carrying no searchable content
    // (only LIKE wildcards / punctuation — q=%, q=_, q=\) normalizes to
    // an empty needle and must match NOTHING, never the whole
    // catalogue. A truly empty q keeps the browse behaviour below.
    const junkQuery = rawQ.length > 0 && !needle && !pq;
    const byId = new Map();
    const likeRows = junkQuery ? [] : await all(`SELECT * FROM series WHERE (title LIKE ? OR titleAr LIKE ? OR titleEn LIKE ? OR titleZh LIKE ? OR synopsis LIKE ? OR synopsisAr LIKE ? OR synopsisZh LIKE ? OR tags LIKE ?) AND ${publishSql('series')} LIMIT ?`, term, term, term, term, term, term, term, term, SEARCH_LIKE_CAP + 1);
    // C5: ask for one row past the cap, so "the cap was reached" means rows
    // were really left out. It used to be `length >= cap`, which calls an
    // exact-cap result capped and, at catalogue scale, makes every query look
    // partial. A capped candidate set must not report its own size as the
    // result total, which is what candidatesCapped is for.
    const likeCapped = likeRows.length > SEARCH_LIKE_CAP;
    if (likeCapped) likeRows.length = SEARCH_LIKE_CAP;
    for (const s of likeRows) byId.set(s.id, s);
    const tierCache = new Map();
    const tier = (s) => {
      let t = tierCache.get(s.id);
      if (t === undefined) {
        // Browse (genuinely empty q): every gathered row is an equal
        // hit. tierOf itself refuses an empty needle, so no query can
        // ever be scored tier-0 through an empty needle again.
        t = needle ? searchRank.tierOf(s, needle, pq) : 0;
        tierCache.set(s.id, t);
      }
      return t;
    };
    const num = (v) => (typeof v === 'number' && isFinite(v) ? v : 0);
    // Sort settings are read before the candidate pool is built: the pool is
    // cut with the request's own order below, so this block moved up from
    // where it used to sit (after the pool, before the ranking).
    const hs = heroCfg().search || {};
    const ALL_SORTS = ['relevance', 'newest', 'rating', 'views'];
    const enabledRaw = Array.isArray(hs.enabledSorts)
      ? hs.enabledSorts
      : (typeof hs.enabledSorts === 'string' ? hs.enabledSorts.split(',') : []);
    const enabled = enabledRaw.map((x) => String(x).trim()).filter((x) => ALL_SORTS.includes(x));
    const sorts = enabled.length ? enabled : ALL_SORTS;
    let sort = String(q.get('sort') || hs.defaultSort || 'relevance');
    if (!ALL_SORTS.includes(sort) || !sorts.includes(sort)) sort = 'relevance';
    // C5: when the fuzzy pool has to be cut, keep the candidates the request's
    // own order would rank first, so a sort=views page is not built from
    // candidates that were chosen for relevance. Ties fall back to tier, and
    // the caller breaks an exact tie on id.
    const candidateOrder = (a, b) => {
      if (sort === 'newest') return String(b.createdAt || '').localeCompare(String(a.createdAt || '')) || (tier(a) - tier(b));
      if (sort === 'rating') return (num(b.ratingAvg) - num(a.ratingAvg)) || (num(b.ratingCount) - num(a.ratingCount)) || (tier(a) - tier(b));
      if (sort === 'views') return (num(b.viewCount) - num(a.viewCount)) || (tier(a) - tier(b));
      return (tier(a) - tier(b)) ||
        (num(b.viewCount) - num(a.viewCount)) ||
        (num(b.ratingAvg) - num(a.ratingAvg)) ||
        (num(b.ratingCount) - num(a.ratingCount));
    };
    let lightCapped = false;
    let fuzzyCapped = false;
    // Total number of fuzzy/pinyin candidates found, before the pool cap cuts
    // them. It is a floor for `total` below, never a count of the catalogue.
    let fuzzyHitTotal = 0;
    // Ids that are in the pool as light projection rows rather than full rows.
    // Only these need hydrating, and only for the page that is returned.
    const lightIds = new Set();
    if (needle && (pq || searchRank.fuzzyBudget(needle) > 0)) {
      const light = await all(`SELECT ${SEARCH_LIGHT_COLS} FROM series WHERE ${publishSql('series')} LIMIT ?`, SEARCH_LIGHT_CAP + 1);
      // Same one-past-the-cap probe as the LIKE pass: a scan that covered the
      // whole catalogue is complete, not capped, even when the catalogue is
      // exactly the cap size.
      lightCapped = light.length > SEARCH_LIGHT_CAP;
      if (lightCapped) light.length = SEARCH_LIGHT_CAP;
      const budget = searchRank.fuzzyBudget(needle);
      const extra = [];
      for (const s of light) {
        if (byId.has(s.id)) continue;
        if (searchRank.pinyinHit(s, pq) || searchRank.fuzzyTitleHit(s, needle, budget)) {
          extra.push(s);
        }
      }
      // C5: keep the best SEARCH_FUZZY_CAP fuzzy candidates and rank them from
      // the light rows. candidateOrder is the request's own order, so the kept
      // candidates are the ones that order would have put first. Below the cap
      // the scan order is kept, which is what the pool order was before this
      // change.
      fuzzyHitTotal = extra.length;
      if (extra.length > SEARCH_FUZZY_CAP) {
        extra.sort((a, b) => candidateOrder(a, b) || String(a.id).localeCompare(String(b.id)));
        extra.length = SEARCH_FUZZY_CAP;
        fuzzyCapped = true;
      }
      for (const s of extra) {
        byId.set(s.id, s);
        lightIds.add(s.id);
      }
    }
    const matched = Array.from(byId.values()).filter((s) => tier(s) >= 0);
    const ranked = matched.slice().sort((a, b) => {
      if (sort === 'newest') return String(b.createdAt || '').localeCompare(String(a.createdAt || ''));
      if (sort === 'rating') return (num(b.ratingAvg) - num(a.ratingAvg)) || (num(b.ratingCount) - num(a.ratingCount));
      if (sort === 'views') return num(b.viewCount) - num(a.viewCount);
      return searchRank.compareRelevance(tier(a), tier(b), a, b);
    });
    // Suggestions: the titles that actually matched, best tier first.
    // Capped by hero.search.maxSuggestions (default 6); switched off with
    // hero.search.suggestionsEnabled = false. Pinyin/fuzzy-only matches
    // fall back to the display title (their label cannot contain the
    // latin needle by construction).
    let suggestions = [];
    if (hs.suggestionsEnabled !== false && rawQ) {
      const capRaw = Number.isInteger(hs.maxSuggestions) ? hs.maxSuggestions : 6;
      const cap = Math.min(Math.max(capRaw, 0), 20);
      const seen = new Set();
      const rawNeedle = rawQ.toLowerCase();
      for (const s of ranked) {
        if (suggestions.length >= cap) break;
        const label = [s.titleZh, s.title, s.titleEn].find((t) => t && String(t).toLowerCase().includes(rawNeedle)) || s.titleZh || s.title || s.titleEn;
        if (!label || seen.has(label)) continue;
        seen.add(label);
        suggestions.push(label);
      }
    }
    const offset = Math.max(parseInt(q.get('offset') || '0', 10) || 0, 0);
    // C4 (corrected): when a candidate query was capped, count the LIKE
    // universe for real instead of passing the capped candidate count off as
    // the total. Fuzzy-only matches cannot be counted without the scan that
    // was just capped, so the total is the larger of the two and
    // candidatesCapped marks the number as a floor rather than a census.
    // C5: the fuzzy candidates found before the pool cap are added to the LIKE
    // hits (they are disjoint: a row already in the LIKE pass is never counted
    // as a fuzzy candidate). Otherwise a query that only reaches the fuzzy pass
    // would report the 200-candidate pool as its total. Still a floor.
    const candidatesCapped = likeCapped || lightCapped || fuzzyCapped;
    const likeTotal = async () => junkQuery ? 0 : (await get(`SELECT COUNT(*) c FROM series WHERE (title LIKE ? OR titleAr LIKE ? OR titleEn LIKE ? OR titleZh LIKE ? OR synopsis LIKE ? OR synopsisAr LIKE ? OR synopsisZh LIKE ? OR tags LIKE ?) AND ${publishSql('series')}`, term, term, term, term, term, term, term, term)).c;
    const total = candidatesCapped
      ? Math.max(await likeTotal(), ranked.length, fuzzyHitTotal + likeRows.length)
      : ranked.length;
    // hasMore must describe rows that can actually be served: past the capped
    // candidate list there is nothing left to page through even though the
    // true total is larger, and candidatesCapped already says so.
    const pageable = candidatesCapped ? Math.min(total, ranked.length) : total;
    // C5: hydrate the page, not the pool. Fuzzy candidates were ranked from the
    // light projection, so the rows the client gets are the same full rows it
    // got before; at most `limit` (100) of them are read back instead of every
    // candidate. A row that fails the playable filter on read-back (only
    // possible if the catalogue changed inside this request) keeps its light
    // row so the page length and hasMore stay consistent.
    const page = ranked.slice(offset, offset + limit);
    if (lightIds.size) {
      const need = page.filter((s) => lightIds.has(s.id));
      if (need.length) {
        const marks = need.map(() => '?').join(',');
        const full = new Map((await all(`SELECT * FROM series WHERE id IN (${marks}) AND ${publishSql('series')}`, ...need.map((s) => s.id))).map((r) => [r.id, r]));
        for (let i = 0; i < page.length; i++) {
          const f = full.get(page[i].id);
          if (f) page[i] = f;
        }
      }
    }
    return ok(res, { series: await Promise.all(page.map(seriesJson)), sort, sorts, suggestions, total, hasMore: offset + limit < pageable, candidatesCapped });
  }
  if (req.method === 'GET' && p === '/home') {
    // Honor the app's ?locale= when sections exist for it; fall back to 'en'.
    const loc = q.get('locale');
    // The text of a shelf is the row's, in the viewer's language. zh reads
    // titleZh / subtitleZh and falls back to the English columns; every other
    // language reads the English and falls back the other way, so a shelf that
    // only has one language still reads as words rather than as a blank row.
    const zhUi = String(loc || '').toLowerCase().startsWith('zh');
    const shelfText = (en, cn) => {
      const a = (en == null ? '' : String(en)).trim();
      const b = (cn == null ? '' : String(cn)).trim();
      return (zhUi ? (b || a) : (a || b)) || null;
    };
    let sectionRows = loc ? await all('SELECT * FROM home_sections WHERE locale=? ORDER BY sortOrder', loc) : await all('SELECT * FROM home_sections ORDER BY sortOrder');
    if (loc && !sectionRows.length) sectionRows = await all("SELECT * FROM home_sections WHERE locale='en' ORDER BY sortOrder");
    const sections = await Promise.all(await Promise.all(sectionRows.map(async s => ({
      id: s.id,
      slug: s.slug,
      title: shelfText(s.title, s.titleZh),
      subtitle: shelfText(s.subtitle, s.subtitleZh),
      sectionType: s.sectionType,
      sortOrder: s.sortOrder,
      series: (await all(`SELECT sr.* FROM home_section_items i JOIN series sr ON sr.id=i.seriesId WHERE i.sectionId=? AND ${publishSql('sr')} ORDER BY i.sortOrder`, s.id)).map(seriesJson)
    }))));
    // Round 4: the "For You" section is COMPUTED per user (forYouSeries),
    // never stored in home_section_items. A seeded 'for_you' row gets its
    // items replaced; on catalogs seeded before round 4 (no such row) a
    // synthetic section is spliced in right after the hero so the client
    // always receives it.
    // Its text comes from its own row like every other shelf's does. The two
    // literals below are the last resort for a database whose for_you row was
    // deleted, not the source: migration 0071 creates the row with both
    // languages, and a shelf whose text lives in code can never be translated.
    const forYouRow = await get("SELECT * FROM home_sections WHERE sectionType='for_you' ORDER BY sortOrder LIMIT 1");
    const forYou = {
      id: (forYouRow && forYouRow.id) || 'for-you',
      slug: (forYouRow && forYouRow.slug) || 'for-you',
      title: shelfText(forYouRow && forYouRow.title, forYouRow && forYouRow.titleZh) || (zhUi ? '为你推荐' : 'For You'),
      subtitle: shelfText(forYouRow && forYouRow.subtitle, forYouRow && forYouRow.subtitleZh) || (zhUi ? '按你的口味挑的' : 'Picked from your taste'),
      sectionType: 'for_you',
      sortOrder: (forYouRow && forYouRow.sortOrder) || 2,
      series: await Promise.all((await forYouSeries(user, 10)).map(seriesJson)),
    };
    const existing = sections.findIndex((s) => s.sectionType === 'for_you');
    if (existing >= 0) sections[existing] = { ...sections[existing], series: forYou.series };
    else sections.splice(Math.min(1, sections.length), 0, forYou);
    // Nuclear audit: a shelf with no playable series is a blank row the app has
    // to render, and the server already knows the count. The one exception is
    // the genre grid, whose content is the genre list rather than its items: it
    // stays even when empty, or the category chips vanish with it. The app
    // iterates the list and switches on sectionType (content_type.dart), so a
    // missing section is never a missing key.
    const visible = sections.filter((s) => s.series.length > 0 || s.sectionType === 'genre_grid');
    return ok(res, { sections: visible });
  }
  if (req.method === 'GET' && p === '/shorts') {
    // Round 4: vertical Shorts feed — one item per episode (teaser-length
    // clips), ordered by series popularity then episode views, with an
    // opaque offset cursor. `videoUrl` is the stored media ref; the client
    // resolves the entitlement-checked stream via GET /episodes/:id/playback
    // before playing (locked episodes serialize isUnlocked=false via
    // episodeJson, exactly like the episode list).
    if (!settings.getSetting('shorts_enabled')) return ok(res, { items: [], nextCursor: null });
    let offset = 0;
    const cur = q.get('cursor');
    if (cur) { const n = parseInt(Buffer.from(cur, 'base64url').toString('utf8'), 10); if (Number.isFinite(n) && n > 0) offset = Math.min(n, Number.MAX_SAFE_INTEGER); }
    // FIX-1 V3: the clamp above keeps a garbage-but-decodable huge cursor
    // (e.g. base64url of a 20-digit number) inside the safe-integer / int64
    // range SQLite can bind as OFFSET — it previously threw a datatype
    // mismatch -> 500. A clamped offset is past the end of the feed, so the
    // result is a clean 200 empty page. Legitimate cursors are small and
    // pass through byte-identical.
    const rows = await all(`SELECT e.*, sr.title sTitle, sr.coverImageUrl sCover, sr.likeCount sLikes, sr.isVipOnly sVip
      FROM episodes e JOIN series sr ON sr.id=e.seriesId
      WHERE (e.videoUrl IS NOT NULL AND TRIM(e.videoUrl) <> '' OR EXISTS (SELECT 1 FROM episode_dubs pd WHERE pd.episodeId = e.id AND pd.videoUrl IS NOT NULL AND TRIM(pd.videoUrl) <> ''))
        AND ${publishSql('sr')}
      ORDER BY sr.rankScore DESC, e.viewCount DESC, e.id ASC LIMIT ? OFFSET ?`, limit + 1, offset);
    const hasMore = rows.length > limit;
    const page = hasMore ? rows.slice(0, limit) : rows;
    const items = await Promise.all(await Promise.all(page.map(async e => {
      const sRow = await get('SELECT * FROM series WHERE id=?', e.seriesId);
      const ej = await episodeJson(e, user, sRow);
      // FIX-3: mirror episode-list hygiene — episodeJson never exposes a
      // stream URL, so a locked item (isUnlocked:false, playback 403) must
      // not carry one here either; otherwise any non-stock client could
      // bypass the entitlement by reading videoUrl directly. Unlocked
      // items keep their videoUrl byte-identical.
      return { ...ej,
        seriesTitle: e.sTitle, posterUrl: e.sCover, likeCount: e.sLikes,
        videoUrl: ej.isUnlocked ? (absUrl(e.videoUrl) || null) : null };
    })));
    const nextCursor = hasMore ? Buffer.from(String(offset + page.length), 'utf8').toString('base64url') : null;
    return ok(res, { items, nextCursor });
  }
  if (req.method === 'GET' && (m = /^\/series\/([^/]+)$/.exec(p))) {
    const seriesKey = decodeURIComponent(m[1]);
    let s = await get('SELECT * FROM series WHERE id=? OR slug=?', seriesKey, seriesKey);
    // A client that only knows a position can still address a series: the
    // imported catalogue names rows series-site-<poster number>, and sortOrder
    // is the catalogue order, so a bare number tries both before giving up.
    if (!s && /^[0-9]+$/.test(seriesKey)) {
      s = await get('SELECT * FROM series WHERE id=? OR sortOrder=?', 'series-site-' + seriesKey, Number(seriesKey));
    }
    if (!s || !publishState(s).visible) return err(res, 404, 'NOT_FOUND', 'Series not found');
    const cast = (await all('SELECT c.*, p.slug pslug, p.name pname, p.gender pgender, p.imageUrl pimg FROM cast_members c JOIN persons p ON p.id=c.personId WHERE c.seriesId=? ORDER BY c.sortOrder', s.id))
      .map((c) => ({ id: c.id, characterName: c.characterName, sortOrder: c.sortOrder, personId: c.personId, person: { id: c.personId, slug: c.pslug, name: c.pname, gender: c.pgender, imageUrl: c.pimg }, personSlug: c.pslug, personName: c.pname, personGender: c.pgender, personImageUrl: c.pimg }));
    const related = await Promise.all((await all(`SELECT * FROM series WHERE genreId=? AND id!=? AND ${publishSql('series')} ORDER BY rankScore DESC LIMIT 6`, s.genreId, s.id)).map(seriesJson));
    const us = user ? await get('SELECT * FROM user_series WHERE userId=? AND seriesId=?', user.id, s.id) : null;
    const hist = user ? await get('SELECT * FROM watch_history WHERE userId=? AND seriesId=?', user.id, s.id) : null;
    // SIM-C Bug 5: a COMPLETED final episode is not a useful resume point
    // — restart the series at its first episode instead. Intent for the
    // other cases (documented): a completed NON-final episode keeps the
    // pre-existing behaviour (resumeEpisodeId stays that episode, as the
    // handler has always returned hist.episodeId verbatim), and a partial
    // episode resumes in place.
    let resumeEpisodeId = hist ? hist.episodeId : null;
    let resumeEpisodeNumber = hist ? hist.episodeNumber : null;
    if (hist && hist.episodeId && user) {
      const prog = await get('SELECT completed FROM episode_progress WHERE userId=? AND episodeId=?', user.id, hist.episodeId);
      const candidateCompleted = !!(hist.completed || (prog && prog.completed));
      if (candidateCompleted) {
        const eps = await all('SELECT id, episodeNumber FROM episodes WHERE seriesId=? ORDER BY episodeNumber', s.id);
        if (eps.length && eps[eps.length - 1].id === hist.episodeId) {
          resumeEpisodeId = eps[0].id;
          resumeEpisodeNumber = eps[0].episodeNumber;
        }
      }
    }
    return ok(res, { series: await seriesJson(s), cast, related, isFavorite: !!(us && us.favorite), isFollowing: !!(us && us.following), isLiked: !!(us && us.liked), resumeEpisodeNumber, resumeEpisodeId });
  }
  if (req.method === 'GET' && (m = /^\/series\/([^/]+)\/episodes$/.exec(p))) {
    const seriesKey = decodeURIComponent(m[1]);
    let s = await get('SELECT * FROM series WHERE id=? OR slug=?', seriesKey, seriesKey);
    // A client that only knows a position can still address a series: the
    // imported catalogue names rows series-site-<poster number>, and sortOrder
    // is the catalogue order, so a bare number tries both before giving up.
    if (!s && /^[0-9]+$/.test(seriesKey)) {
      s = await get('SELECT * FROM series WHERE id=? OR sortOrder=?', 'series-site-' + seriesKey, Number(seriesKey));
    }
    if (!s || !publishState(s).visible) return err(res, 404, 'NOT_FOUND', 'Series not found');
    return ok(res, { episodes: await Promise.all(
      await Promise.all((await all('SELECT * FROM episodes WHERE seriesId=? ORDER BY episodeNumber', s.id)).map(async e => await episodeJson(e, user, s)))
    ) });
  }
  if (req.method === 'GET' && (m = /^\/episodes\/([^/]+)\/playback$/.exec(p))) {
    const e = await get('SELECT * FROM episodes WHERE id=?', decodeURIComponent(m[1]));
    if (!e) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    const s = await get('SELECT * FROM series WHERE id=?', e.seriesId);
    if (!s || !publishState(s).visible) return err(res, 404, 'NOT_FOUND', 'Series not found');
    // REPAIR (C1): playability is checked BEFORE every entitlement gate —
    // an episode with nothing to stream (no hosted videoUrl and no dub)
    // answers an honest 404 instead of hiding behind the pay gates, where
    // it previously surfaced only after the user had paid to unlock it.
    if (!(await episodeHasMedia(e))) return err(res, 404, 'VIDEO_NOT_AVAILABLE', 'This episode has no hosted video yet');
    // premium_playback_mode (settings): disabled = premium gating off (coin unlocks still apply);
    // premium_content = VIP-only content requires VIP (default, pre-settings behavior);
    // all_playback = every playback, even free episodes, requires an active VIP subscription.
    const premiumMode = settings.getSetting('premium_playback_mode');
    if (premiumMode === 'all_playback' && !isPro(user)) return err(res, 403, 'VIP_REQUIRED', 'Playback currently requires an active VIP subscription');
    const vipGate = premiumMode !== 'disabled' && (e.isVipOnly || (s && s.isVipOnly));
    if (vipGate && !isPro(user)) return err(res, 403, 'VIP_REQUIRED', 'This episode requires VIP');
    if (!isFreeEp(e) && !vipGate && !(await get('SELECT 1 x FROM episode_unlocks WHERE userId=? AND episodeId=?', user.id, e.id)))
      return err(res, 403, 'EPISODE_LOCKED', 'Unlock this episode with coins first');
    const lang = q.get('lang');
    const dub = lang ? await get('SELECT * FROM episode_dubs WHERE episodeId=? AND lang=?', e.id, lang) : null;
    const resolvedUrl = absUrl(dub ? dub.videoUrl : e.videoUrl);
    // F8: metadata-only episodes (imported before a hosting step filled their
    // videoUrl) have nothing to stream — answer honestly instead of handing
    // the player a null URL and a ladder of null qualities.
    if (!resolvedUrl) return err(res, 404, 'VIDEO_NOT_AVAILABLE', 'This episode has no hosted video yet');
    // Quality ladder: all entries currently point at the resolved videoUrl/dub URL —
    // real per-quality transcodes plug in here when a transcoder is added.
    // Only renditions that exist are labelled. With no measured ladder the file
    // IS the source, so the payload carries exactly one entry - no 720p/480p/360p
    // label pointing at bytes that are not that rendition. qualityUrls may be the
    // old {label: url} object or an ordered [{label, url}] list; whatever exists is
    // emitted in order, so a real ladder later needs no code change here.
    let qualities = [{ label: 'source', url: resolvedUrl }];
    try {
      const qm = e.qualityUrls ? JSON.parse(e.qualityUrls) : null;
      const order = ['1080p', '720p', '540p', '480p', '360p', '240p'];
      let real = [];
      if (Array.isArray(qm)) {
        real = qm.filter((x) => x && typeof x.label === 'string' && typeof x.url === 'string' && /^https?:\/\//i.test(x.url)).map((x) => ({ label: x.label, url: x.url }));
      } else if (qm && typeof qm === 'object') {
        real = order.filter((l) => typeof qm[l] === 'string' && /^https?:\/\//i.test(qm[l])).map((label) => ({ label, url: qm[label] }));
      }
      if (real.length) qualities = real;
    } catch { /* keep the single honest entry */ }
    const out = { videoUrl: resolvedUrl, qualities, captionLanguages: await captions.readyLanguages(e.id), blurSegments: parseBlur(e.blurSegments) };
    // HLS is additive: the key appears only when a transcode has been
    // published for this episode. When it is absent the client keeps playing
    // `videoUrl` exactly as today. Nothing is transcoded on this request.
    const hls = await playbackHls.payloadFor(e, user);
    if (hls) out.hls = hls;
    if (playbackSecret()) {
      const ttl = parseInt(process.env.PLAYBACK_URL_TTL_SECONDS || '3600', 10) || 3600;
      const exp = Math.floor(Date.now() / 1000) + ttl;
      const sig = playbackSig(e.id, user.id, exp);
      out.playbackToken = { exp, sig };
      out.signedVideoUrl = `${resolvedUrl}${resolvedUrl.includes('?') ? '&' : '?'}exp=${exp}&sig=${sig}`;
    }
    // F6/F6R: watch-accrual anchor. POST /me/watch-history credits
    // against a per-USER daily budget anchored at the day's earliest
    // anchor (see there), so record when the server handed out the
    // episode.
    await run('INSERT INTO watch_progress(userId,episodeId,eventDate,maxPosition,anchorMs) VALUES(?,?,?,0,?) ON DUPLICATE KEY UPDATE anchorMs=VALUES(anchorMs)', user.id, e.id, today(), clock.nowMs());
    return ok(res, out);
  }
  // ---------- CAPTIONS (raw WebVTT is NOT the JSON envelope — the player fetches it raw) ----------
  if (req.method === 'GET' && (m = /^\/episodes\/([^/]+)\/captions(?:\/([^/]+))?$/.exec(p))) {
    const epId = decodeURIComponent(m[1]); const capLang = m[2] ? decodeURIComponent(m[2]) : null;
    const e = await get('SELECT * FROM episodes WHERE id=?', epId);
    if (!e) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    // Caption TEXT is the episode's full dialogue: it is gated by the same
    // entitlement as playback (previously any logged-in user could read the
    // subtitles of locked/VIP episodes they had not unlocked).
    const capSeries = await get('SELECT * FROM series WHERE id=?', e.seriesId);
    const capMode = settings.getSetting('premium_playback_mode');
    const capVipGate = capMode !== 'disabled' && (e.isVipOnly || (capSeries && capSeries.isVipOnly));
    let capEntitled;
    if (capMode === 'all_playback') capEntitled = isPro(user);
    else if (capVipGate) capEntitled = isPro(user);
    else if (isFreeEp(e)) capEntitled = true;
    else capEntitled = !!(await get('SELECT 1 x FROM episode_unlocks WHERE userId=? AND episodeId=?', user.id, e.id));
    if (!capEntitled) {
      if (!capLang) return ok(res, { languages: [] });
      return err(res, 403, capVipGate || capMode === 'all_playback' ? 'VIP_REQUIRED' : 'EPISODE_LOCKED', 'Unlock this episode to view its captions');
    }
    if (!capLang) {
      const languages = settings.getSetting('captions_enabled')
        ? (await all("SELECT lang, source, status FROM caption_tracks WHERE episodeId=? AND status='ready' AND isLive=1 ORDER BY lang", epId)).map((t) => ({ lang: t.lang, source: t.source, status: t.status }))
        : [];
      return ok(res, { languages });
    }
    // One live track per language: an upload the admin has not made live is a
    // kept version, not the track the player gets.
    // Only the published version is served. An upload the admin has not made
    // live, or a track that was unpublished in the editor, is kept in the
    // dashboard and must never reach a viewer: ordering by isLive alone still
    // returned the newest unpublished row.
    const track = settings.getSetting('captions_enabled')
      ? await get("SELECT * FROM caption_tracks WHERE episodeId=? AND lang=? AND status='ready' AND isLive=1 ORDER BY createdAt DESC LIMIT 1", epId, capLang) : null;
    if (!track || !track.vtt) return err(res, 404, 'NOT_FOUND', 'Caption track not found');
    res.writeHead(200, { 'Content-Type': 'text/vtt; charset=utf-8', 'Access-Control-Allow-Origin': '*' });
    return res.end(track.vtt);
  }
  if (req.method === 'POST' && (m = /^\/episodes\/([^/]+)\/unlock$/.exec(p))) {
    const e = await get('SELECT * FROM episodes WHERE id=?', decodeURIComponent(m[1]));
    if (!e) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    // REPAIR (C1): never sell an unlock for an episode that can never
    // play. Playability is checked before the VIP gate, before the free /
    // already-unlocked short-circuits and — above all — before any coin
    // charge: a metadata-only episode (no hosted videoUrl, no dub) gets
    // the same honest 404 playback gives, and no coins move.
    if (!(await episodeHasMedia(e))) return err(res, 404, 'VIDEO_NOT_AVAILABLE', 'This episode has no hosted video yet — it cannot be unlocked');
    // SIM-A F1: the VIP gate comes FIRST — before the isFree / already-
    // unlocked short-circuit — exactly as playback checks it. Previously
    // a free+VIP-only episode short-circuited to {success:true} here
    // while playback still refused it with 403 VIP_REQUIRED.
    const unlockSeries = await get('SELECT * FROM series WHERE id=?', e.seriesId);
    const unlockMode = settings.getSetting('premium_playback_mode');
    const unlockVipGate = unlockMode === 'all_playback' || (unlockMode !== 'disabled' && (e.isVipOnly || (unlockSeries && unlockSeries.isVipOnly)));
    if (unlockVipGate && !isPro(user)) return err(res, 403, 'VIP_REQUIRED', 'This episode requires VIP — coins cannot unlock it');
    // FIX-2 F7: a current VIP subscriber must never be charged for a
    // VIP-gated episode — playback checks the VIP gate BEFORE any coin
    // unlock row, so a paid row would grant zero value (and stays useless
    // after VIP lapses). Respond as already-accessible via VIP, charged 0,
    // and create NO unlock row. (True VIP gate only: premium mode not
    // disabled AND episode/series isVipOnly — in all_playback-only or
    // disabled modes a coin row still carries real value, so the normal
    // charge path below is unchanged there.)
    const trueVipGate = unlockMode !== 'disabled' && (e.isVipOnly || (unlockSeries && unlockSeries.isVipOnly));
    if (trueVipGate && isPro(user)) return ok(res, { success: true, coins: 0, balance: user.coinBalance, accessVia: 'vip', alreadyAccessible: true });
    if (isFreeEp(e) || (await get('SELECT 1 x FROM episode_unlocks WHERE userId=? AND episodeId=?', user.id, e.id))) return ok(res, { success: true, coins: 0, balance: user.coinBalance });
    // Never sell an unlock playback will still refuse: VIP-gated content
    // requires VIP regardless of coin unlocks (mirrors the playback gate).
    // An episode's own price wins ONLY when explicitly set (> 0); coinCost=0
    // in the DB means "unset" and falls back to the global setting.
    const cost = epPrice(e, await seriesTotal(e.seriesId)) || sUnlockCost();
    // Strict sequential unlocking (hero.unlock.sequential, default on): episode n needs n-1 unlocked first.
    if (heroSequential() && !isPro(user) && (e.episodeNumber || 1) - 1 > heroFree()) {
      const prev = await get('SELECT id FROM episodes WHERE seriesId=? AND episodeNumber=?', e.seriesId, e.episodeNumber - 1);
      if (prev && !(await get('SELECT 1 x FROM episode_unlocks WHERE userId=? AND episodeId=?', user.id, prev.id)))
        return err(res, 409, 'PREVIOUS_LOCKED', `Unlock episode ${e.episodeNumber - 1} first`);
    }
    if (user.coinBalance < cost) return err(res, 402, 'INSUFFICIENT_COINS', `Need ${cost} coins, balance is ${user.coinBalance}`);
    // The charge follows the row, not the other way round. Insert first and let
    // the unique key decide: the request that creates the unlock pays, and a
    // concurrent duplicate inserts nothing, so one episode can never cost twice.
    // Doing it this way needs no refund branch at all.
    const created = await tx(async q => {
      const ins = await q.run('INSERT IGNORE INTO episode_unlocks(userId,episodeId,createdAt) VALUES(?,?,?)', user.id, e.id, now());
      const made = !!(ins && ((ins.affectedRows !== undefined && ins.affectedRows === 1) || (ins.rowsAffected !== undefined && ins.rowsAffected === 1)));
      if (made) await grantCoins(user.id, -cost, 'episode_unlock', e.id);
      return made;
    });
    const after = await get('SELECT coinBalance FROM users WHERE id=?', user.id);
    if (!created) return ok(res, { success: true, coins: 0, balance: after.coinBalance });
    return ok(res, { success: true, coins: cost, balance: after.coinBalance });
  }
  // ---------- SNAKE (app 1.1): score -> coins through the real balance + ledger, daily cap from settings ----------
  const snakeCfg = () => { const c = heroCfg().snake || {}; const i = (v, d, lo, hi) => (Number.isInteger(v) && v >= lo && v <= hi ? v : d); return { enabled: c.enabled !== false, ppc: i(c.pointsPerCoin, 15, 1, 100000), cap: i(c.dailyCapCoins, 120, 0, 100000), resetHour: i(c.resetHour, 0, 0, 23) }; };
  const snakeDayStartIso = (resetHour) => { const t = new Date(Date.now() - resetHour * 3600e3); return new Date(Date.UTC(t.getUTCFullYear(), t.getUTCMonth(), t.getUTCDate()) + resetHour * 3600e3).toISOString(); };
  // F7: 'arena' joins the SAME counter — the pot is ONE 120/day cap across
  // Snake + Match-3 + Arena (docs/HERO_SETTINGS.md, snake block), never a
  // second pot for the Arena.
  const snakeEarned = async (uid, cfg) => { const r = await get("SELECT COALESCE(SUM(amount),0) s FROM coin_transactions WHERE userId=? AND type IN ('snake','match3','arena') AND createdAt>=?", uid, snakeDayStartIso(cfg.resetHour)); return r ? r.s : 0; };
  if (req.method === 'GET' && (p === '/games/snake/status' || p === '/games/match3/status')) {
    const c = snakeCfg();
    return ok(res, { earnedToday: await snakeEarned(user.id, c), dailyCap: c.cap, pointsPerCoin: c.ppc, enabled: c.enabled });
  }
  if (req.method === 'POST' && (p === '/games/snake/score' || p === '/games/match3/score')) {
    const game = p === '/games/match3/score' ? 'match3' : 'snake';
    const c = snakeCfg();
    if (!c.enabled) return ok(res, { success: false, coins: 0, message: 'The game is switched off.' });
    // Nuclear audit: a wrong-typed score was silently read as 0 (an object answered
    // success:true with no coins), and a numeric string was parsed and then rejected as
    // implausible. Both are now a validation error, so the caller learns the field is wrong
    // instead of getting a plausible-looking 200. The app sends integers.
    const rawScore = body && body.score;
    const rawMs = body && body.durationMs;
    if (typeof rawScore !== 'number' || !Number.isFinite(rawScore)) return err(res, 400, 'VALIDATION', 'score must be a number');
    if (rawMs !== undefined && (typeof rawMs !== 'number' || !Number.isFinite(rawMs))) return err(res, 400, 'VALIDATION', 'durationMs must be a number');
    const score = Math.max(0, Math.min(1000000, Math.floor(rawScore)));
    const ms = Math.max(0, Math.min(86400000, Math.floor(rawMs || 0)));
    // Ceilings mirror the app's own plausibility check (mock_api.dart, the
    // offline path that pays coins on the device): snake 10 pts/s + 10,
    // match3 40 pts/s + 200. One truth for the app mock, the Node build
    // (backend/) and the Workers build (server/), so a run that pays offline
    // is never rejected online. The real money guard is the daily cap
    // (hero.snake.dailyCapCoins), not this check.
    const valid = game === 'match3' ? score <= Math.floor(ms / 1000 * 40) + 200 : score <= Math.floor(ms / 1000 * 10) + 10;
    const earned = await snakeEarned(user.id, c);
    const grant = valid ? Math.min(Math.floor(score / c.ppc), Math.max(0, c.cap - earned)) : 0;
    let balance = user.coinBalance;
    if (grant > 0) balance = await tx(async q => await grantCoins(user.id, grant, game, null));
    return ok(res, { success: valid, coins: grant, balance, pointsPerCoin: c.ppc, dailyCap: c.cap, earnedToday: earned + grant, capped: earned + grant >= c.cap, ...(valid ? {} : { message: 'Score rejected as implausible.' }) });
  }
  // ---------- LANTERN / ACCESSORIES / FACETS / ARENA (wired to the app's own calls; additive) ----------
  // Lantern coin: one coin per tap through the real balance + ledger, capped per UTC day by hero.rewards.lanternCoinsPerDay (default 5 = AppKnobs.lanternCoinsPerDay).
  if (req.method === 'POST' && p === '/rewards/lantern') {
    const rw = heroCfg().rewards || {};
    const cap = Number.isInteger(rw.lanternCoinsPerDay) && rw.lanternCoinsPerDay >= 0 && rw.lanternCoinsPerDay <= 1000 ? rw.lanternCoinsPerDay : 5;
    // The cap is counted from the ledger rows that were actually paid; the slot row below is
    // the uniqueness guard, not a second count (counting both would halve the cap).
    const n = (await get("SELECT COUNT(*) c FROM coin_transactions WHERE userId=? AND type='lantern_coin' AND SUBSTRING(createdAt,1,10)=?", user.id, utcToday())).c;
    if (n >= cap) return ok(res, { success: false, coins: 0, balance: user.coinBalance, capped: true });
    // Nuclear audit: the cap above is a count before the write. A partial unique index
    // (db.js: idx_lantern_daily) now makes a sixth lantern row impossible, so a race across
    // processes loses here instead of minting a sixth coin, and it answers capped like the
    // check above rather than 500.
    let balance = null;
    try {
      balance = await tx(async q => {
        await q.run('INSERT INTO lantern_claims(userId,claimDate,slot,createdAt) VALUES(?,?,?,?)', user.id, utcToday(), n + 1, now());
        return await grantCoins(user.id, 1, 'lantern_coin', null);
      });
    } catch (e) {
      if (/UNIQUE|PRIMARY/i.test(String(e && e.message))) return ok(res, { success: false, coins: 0, balance: user.coinBalance, capped: true });
      throw e;
    }
    return ok(res, { success: true, coins: 1, balance });
  }
  // Coin bubble: the floating bubble's payout. The app posts {sourceId, points}
  // and expects {success, coins, balance, duplicate}. The bubble id is the
  // idempotency key (one payout per bubble, through the one coin door), and the
  // client's points are bounded: a bubble pays at most 5 coins, and at most 40
  // bubbles pay per UTC day, so a scripted client cannot mint coins.
  if (req.method === 'POST' && p === '/rewards/bubble') {
    const sourceId = String((body && body.sourceId) || '').slice(0, 80);
    const pts = parseInt(body && body.points, 10);
    if (!sourceId) return err(res, 400, 'VALIDATION', 'sourceId is required');
    if (!Number.isFinite(pts) || pts <= 0) return ok(res, { success: true, coins: 0, balance: user.coinBalance, duplicate: true });
    if (await get("SELECT 1 x FROM coin_transactions WHERE userId=? AND type='bubble' AND refId=?", user.id, sourceId))
      return ok(res, { success: true, coins: 0, balance: user.coinBalance, duplicate: true });
    const paidToday = (await get("SELECT COUNT(*) c FROM coin_transactions WHERE userId=? AND type='bubble' AND SUBSTRING(createdAt,1,10)=?", user.id, utcToday())).c;
    if (paidToday >= 40) return ok(res, { success: false, coins: 0, balance: user.coinBalance, reason: 'daily_ceiling' });
    const coins = Math.min(pts, 5);
    const balance = await tx(async q => await grantCoins(user.id, coins, 'bubble', sourceId));
    return ok(res, { success: true, coins, balance, duplicate: false });
  }
  // Companion accessory: a coin sink on the one real balance. The price comes
  // from the server's own catalogue (src/accessory_prices.js), never from the
  // request: this endpoint used to charge parseInt(body.cost), so a 250-coin
  // item cost whatever the caller said, and a client could create value out of
  // nothing. Ownership is the ledger row itself (type 'accessory', refId =
  // itemId), written in the same transaction as the debit, so a second purchase
  // is refused and a reinstall keeps what was bought.
  if (req.method === 'POST' && p === '/accessories/purchase') {
    const itemId = String((body && body.itemId) || '').slice(0, 64);
    const price = priceOf(itemId);
    if (!itemId || price === null) {
      return err(res, 404, 'UNKNOWN_ITEM', `No such accessory: ${itemId || '(none)'}`);
    }
    // The body's cost is ignored entirely. It is still accepted on the wire so a
    // client on an older catalogue does not break, and the response carries the
    // price that was actually charged.
    //
    // Everything money-relevant happens inside one transaction, in this order:
    // the conditional debit takes the row lock first, then ownership is read
    // under that lock, so two taps in flight cannot both pass an ownership check
    // made outside it, and a refusal rolls the debit back. A check that runs
    // before the lock is a check that can be wrong.
    const refuse = (code) => { const e = new Error(code); e.refuse = code; return e; };
    let spend;
    try {
      spend = await tx(async q => {
        const upd = await q.run(
          'UPDATE users SET coinBalance=coinBalance-? WHERE id=? AND coinBalance>=?',
          price, user.id, price);
        if (!upd || upd.affectedRows !== 1) throw refuse('INSUFFICIENT_COINS');
        const owned = await q.get(
          "SELECT id FROM coin_transactions WHERE userId=? AND type='accessory' AND refId=? LIMIT 1",
          user.id, itemId);
        if (owned) throw refuse('ALREADY_OWNED');
        const fresh = await q.get('SELECT coinBalance FROM users WHERE id=?', user.id);
        await q.run(
          'INSERT INTO coin_transactions(id,userId,amount,type,refId,balanceAfter,createdAt) VALUES(?,?,?,?,?,?,?)',
          await auth.uid(), user.id, -price, 'accessory', itemId, fresh.coinBalance, now());
        return fresh.coinBalance;
      });
    } catch (e) {
      if (e && e.refuse === 'ALREADY_OWNED') {
        return err(res, 409, 'ALREADY_OWNED', 'This accessory is already on this account');
      }
      if (e && e.refuse === 'INSUFFICIENT_COINS') {
        const fresh = await get('SELECT coinBalance FROM users WHERE id=?', user.id);
        return err(res, 402, 'INSUFFICIENT_COINS',
          `Need ${price} coins, balance is ${fresh ? fresh.coinBalance : 0}`);
      }
      throw e;
    }
    return ok(res, { success: true, coins: price, balance: spend, cost: price, itemId });
  }
  // What the catalogue can actually answer for filters and the interest picker: computed, never invented.
  //
  // countries comes from series.country (ISO 3166 alpha-2), NOT from series.language:
  // a field labelled country that answered "zh" and "ar" put a language code under a
  // country heading in the interest picker. A series with no country is simply not
  // offered — null means "unknown", and an unknown country is not a filter value.
  // genres is limited to genres at least one series actually uses, for the same reason.
  if (req.method === 'GET' && p === '/catalogue/facets') {
    const visible = publishSql('s');
    const countries = (await all(`SELECT DISTINCT s.country v FROM series s WHERE s.country IS NOT NULL AND TRIM(s.country)<>'' AND ${visible} ORDER BY s.country`)).map((r) => r.v);
    const years = (await all(`SELECT DISTINCT s.releaseYear v FROM series s WHERE s.releaseYear IS NOT NULL AND ${visible} ORDER BY s.releaseYear DESC`)).map((r) => String(r.v));
    const genres = (await all(`SELECT * FROM genres WHERE id IN (SELECT DISTINCT s.genreId FROM series s WHERE s.genreId IS NOT NULL AND ${visible}) ORDER BY sortOrder, name`)).map((g) => ({ id: g.id, name: g.name, genreNameZh: g.genreNameZh || null }));
    return ok(res, { countries, years, genres });
  }
  // Due coin-bubble notifications for this user. Parked: empty unless hero.bubbleNotify.enabled is true. Nothing in the app calls it yet.
  if (req.method === 'GET' && p === '/notifications/bubble-due') {
    if (!bubbleNotifyCfg().enabled) return ok(res, { enabled: false, items: [] });
    await bubbleEnsureTable();
    return ok(res, { enabled: true, items: await all("SELECT id, slot, dueAt FROM bubble_notifications WHERE userId=? AND status='due' AND dueAt<=? ORDER BY dueAt DESC LIMIT 10", user.id, now()) });
  }
  // ---------- ARENA (F7): the server backend that R4-C2 found missing ----------
  // Matchmaking is against the seeded cast ONLY, and every cast row is
  // labelled `simulated: true` (hero_config pins arenaOpponents to the
  // constant 'seeded'; nothing here is or implies live PvP). The settlement
  // contract is the one the F5 client batch pinned:
  //  - points = outcome points (win 30 / draw 10 / loss 0) + 3 per counted
  //    view, converted through the SHARED games pot (snakeCfg: 15 pts = 1
  //    coin, ONE 120/day cap across Snake + Match-3 + Arena — snakeEarned
  //    above now counts type 'arena' too), never a private Arena pot;
  //  - the ladder factor (win x1.5 / draw x1.25 / loss x1.0) is recorded
  //    exactly once per (user, roundKey) and can never stack;
  //  - a match settle and a social-challenge settle are independent facts
  //    in separate tables — neither gates or consumes the other (R4-H2);
  //  - sourceId ('arena-round:<roundKey>') is the idempotency key: a repeat
  //    settle returns the original result and pays nothing twice.
  // F7R (C1 repair): dealing an opponent ISSUES a server-side match
  // (arena_matches, with the opponent's final power and an engagement
  // baseline pinned at deal time), and settlement derives EVERYTHING
  // money-relevant from server records — the issued match, and credited
  // watch seconds (the F6R per-user wall-clock budget) earned after
  // issuance. The client's declared outcome / countedViews are accepted
  // for contract compatibility and ignored.
  const arenaCfg = () => {
    const c = heroCfg().arena || {};
    const i = (v, d, lo, hi) => (Number.isInteger(v) && v >= lo && v <= hi ? v : d);
    const f = (v, d, lo, hi) => (typeof v === 'number' && Number.isFinite(v) && v >= lo && v <= hi ? v : d);
    return {
      enabled: c.enabled !== false,
      // The Ladder's own rates (arena_ladder.dart pointsOn): a whole watch minute and a
      // finished episode are what score a round. The per-result controls that used to price
      // it are deleted, not defaulted: nothing read them but the settle.
      pointsPerWatchMinute: i(c.pointsPerWatchMinute, 1, 0, 1000),
      pointsPerEpisode: i(c.pointsPerEpisode, 10, 0, 10000),
      viewsPerRoundCap: i(c.viewsPerRoundCap, 8, 0, 100),
      paceBase: f(c.opponentPaceBase, 0.60, 0, 2),
      paceFloor: f(c.opponentPaceFloor, 0.55, 0.1, 5),
      paceCeil: f(c.opponentPaceCeil, 1.90, 0.1, 5),
      socialXp: i(c.socialChallengeXp, 20, 0, 10000),
      // F7R: duel-derivation keys — the same hero `arena` keys the
      // client's views engine reads (hero_config.dart defaults/clamps),
      // so the server recomputes the duel with the client's own numbers.
      // The round the app plays: hero_config.dart states the round in episodes, not minutes
      // ("There is no roundMinutes any more"). The opponent is sized from these.
      episodesPerRound: i(c.episodesPerRound, 3, 1, 20),
      episodeMinutes: i(c.episodeMinutes, 2, 1, 240),
      wpPerMinute: i(c.wpPerMinute, 1, 0, 10),
      roundPowerCap: i(c.roundPowerCap, 60, 0, 100000),
      completionBonusPct: i(c.completionBonusPct, 50, 0, 200),
      // The completion bonus is part of what a round can yield, so the ceiling the
      // opponent has to stay under needs it too.
      completionBonusMaxSec: i(c.completionBonusMaxSec, 90, 0, 600),
      peakMultiplier: i(c.peakMultiplier, 2, 1, 10),
      peakHourStart: i(c.peakHourStart, 19, 0, 23),
      peakHourEnd: i(c.peakHourEnd, 22, 0, 24),
    };
  };
  // The Arena's coin door: the app's own two rates, read from the same keys the app reads
  // (hero_config.dart coinArenaCoinsPerMinute / coinArenaCoinsPerEpisode, from
  // coins.sources.arena). dailyCap 0 means what it means in the app: the source has no cap of
  // its own and the one daily ceiling is the only limit.
  const arenaCoinSrc = () => {
    const a = ((heroCfg().coins || {}).sources || {}).arena || {};
    const i = (v, d, lo, hi) => (Number.isInteger(v) && v >= lo && v <= hi ? v : d);
    return { coinsPerWatchMinute: i(a.coinsPerWatchMinute, 20, 0, 10000), coinsPerEpisode: i(a.coinsPerEpisode, 40, 0, 100000), dailyCap: i(a.dailyCap, 0, 0, 1000000000) };
  };
  // The app's one daily ceiling, fixed in hero_config.dart:635 and stated read-only on the
  // dashboard. The server's ledger only knows the Arena's own rows, so this bounds the Arena's
  // share at the same number rather than inventing a second one.
  const ARENA_DAILY_CEILING = 2400;
  // The Arena's own coin rows today, on the coin day the app rolls (coins.resetHour), so the
  // ceiling above is counted over exactly what these two doors paid.
  const arenaCoinsToday = async uid => {
    const c = heroCfg().coins || {};
    const h = Number.isInteger(c.resetHour) && c.resetHour >= 0 && c.resetHour <= 23 ? c.resetHour : 0;
    const r = await get("SELECT COALESCE(SUM(amount),0) s FROM coin_transactions WHERE userId=? AND type IN ('arena_episode','arena_minute') AND createdAt>=?", uid, snakeDayStartIso(h));
    return r ? r.s : 0;
  };
  // The seeded cast: same names, countries and falling formulas as the
  // client's LocalArenaRepository._seed (60 players, weeklyPoints
  // 900 - 14i - jitter, level 95-i, bond 100-i). The PRNG is the server's
  // own (mulberry32, seed 42), so this is the server's deterministic cast —
  // the shape and the honest 'simulated' labelling are what the client
  // contract fixes, not Dart's exact Random(42) sequence.
  const ARENA_CAST_NAMES = ['Kairo', 'Layla', 'Yassine', 'Omar', 'Rami', 'Sara', 'Hana', 'Ali', 'Mona', 'Zaid', 'Noor', 'Karim', 'Dina', 'Tariq', 'Lina', 'Sami', 'Maya', 'Adel', 'Reem', 'Fadi', 'Aya', 'Hadi', 'Salma', 'Walid', 'Jana', 'Ziad', 'Rana', 'Bassem', 'Lubna', 'Ehab', 'Nada', 'Majid', 'Dalia', 'Hazem', 'Yara', 'Nabil', 'Farah', 'Idris', 'Mira', 'Osama'];
  const ARENA_CAST_COUNTRIES = ['EG', 'SA', 'AE', 'US', 'BR', 'IN', 'ID', 'TR', 'FR', 'DE', 'JP', 'KR', 'MX', 'NG', 'MA', 'CN', 'JO', 'DZ'];
  const ARENA_CAST_CHARS = ['thunder', 'viper', 'frost', 'blaze', 'luna'];
  const mulberry32 = (a) => () => { a |= 0; a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  const arenaCast = (() => {
    const r = mulberry32(42);
    const cast = [];
    for (let i = 0; i < 60; i++) {
      const charId = ARENA_CAST_CHARS[Math.floor(r() * ARENA_CAST_CHARS.length)];
      const weeklyPoints = 900 - i * 14 - Math.floor(r() * 6);
      const country = ARENA_CAST_COUNTRIES[Math.floor(r() * ARENA_CAST_COUNTRIES.length)];
      cast.push({ id: 'p' + i, name: ARENA_CAST_NAMES[i % ARENA_CAST_NAMES.length], charId, level: Math.min(99, Math.max(8, 95 - i)), bond: Math.min(100, Math.max(0, 100 - i)), country, weeklyPoints, simulated: true });
    }
    return cast;
  })();
  const fnv1a = (s) => { let h = 0x811c9dc5; for (let k = 0; k < s.length; k++) { h ^= s.charCodeAt(k); h = Math.imul(h, 0x01000193); } return h >>> 0; };
  // Round slots are the client's: three 8-hour rounds a day, key
  // 'y-m-d-slot' with UNPADDED month/day (arena_social.dart roundKey).
  const arenaRoundKey = (d) => `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}-${Math.floor(d.getHours() / 8)}`;
  const arenaRoundKeyValid = (key) => {
    if (typeof key !== 'string' || !/^\d{4}-\d{1,2}-\d{1,2}-[0-2]$/.test(key)) return false;
    const n = new Date();
    // Current slot, or the immediately previous one (a match that started
    // there may settle just past the boundary). Anything older is rejected:
    // the server clock, not the client, decides which rounds are live.
    return key === arenaRoundKey(n) || key === arenaRoundKey(new Date(n.getTime() - 8 * 3600e3));
  };
  // THE rank formula — the single server-side replacement for the three
  // incompatible device-local formulas R4-H6 found (leaderboard
  // level*1000+bond, ladder episodes-watched, hall-of-fame power*6):
  //   ladderPoints(round) = round((outcomePoints + pointsPerView*views) * factor)
  //   weekly score  = SUM(ladderPoints) settled this server-local week (Mon 00:00)
  //   overall score = SUM(ladderPoints) all-time
  // Every board (weekly / overall / per-character) sorts by this one number.
  const arenaWeekStart = () => { const d = new Date(); return new Date(d.getFullYear(), d.getMonth(), d.getDate() - ((d.getDay() + 6) % 7)); };
  const arenaWeekStartIso = () => arenaWeekStart().toISOString();
  const arenaWeekStartDate = () => { const m = arenaWeekStart(); const p2 = (n) => String(n).padStart(2, '0'); return `${m.getFullYear()}-${p2(m.getMonth() + 1)}-${p2(m.getDate())}`; };
  const arenaScore = async (uid, sinceIso) => { const r = sinceIso ? await get('SELECT COALESCE(SUM(ladderPoints),0) s FROM arena_ladder_rounds WHERE userId=? AND settledAt>=?', uid, sinceIso) : await get('SELECT COALESCE(SUM(ladderPoints),0) s FROM arena_ladder_rounds WHERE userId=?', uid); return r ? r.s : 0; };
  const arenaUserChar = async uid => { const r = await get('SELECT charId FROM arena_settlements WHERE userId=? AND charId IS NOT NULL ORDER BY createdAt DESC, id DESC LIMIT 1', uid); return r ? r.charId : null; };
  // F7R: server-side engagement — the ONLY inputs settlement and the
  // Coin Thief trust. Credited seconds are the F6R per-user wall-clock
  // budget recorded in watch_progress (see POST /me/watch-history): they
  // can never exceed real elapsed time, so a position a client merely
  // CLAIMS earns nothing anywhere in the Arena or the Thief.
  const WATCH_FINISHED_FRACTION = 0.85;
  const arenaCreditedTotal = async (uid, day) => { const r = await get('SELECT COALESCE(SUM(creditedSeconds),0) s FROM watch_progress WHERE userId=? AND eventDate=?', uid, day); return r ? r.s : 0; };
  // An episode is FINISHED when its credited seconds reach the given
  // fraction of its real stored duration — the server's finished
  // standard (the Coin Thief's completeFraction; the Arena uses
  // WATCH_FINISHED_FRACTION, the same 0.85, so both games agree on what
  // "watched" means).
  const creditedFinishedCount = async (uid, day, frac) => { const r = await get('SELECT COUNT(DISTINCT wp.episodeId) n FROM watch_progress wp JOIN episodes e ON e.id = wp.episodeId WHERE wp.userId=? AND wp.eventDate=? AND e.durationSeconds > 0 AND wp.creditedSeconds >= e.durationSeconds * ?', uid, day, frac); return r ? r.n : 0; };
  const arenaPeakNow = (c) => { if (c.peakHourEnd <= c.peakHourStart) return false; const h = new Date().getHours(); return h >= c.peakHourStart && h < c.peakHourEnd; };
  // The client's opponentFinalPower (arena_duel.dart), computed by the
  // server at issuance and pinned on the match record: the opponent's
  // power at the whistle, from the server's own pace for that opponent.
  const arenaOpponentFinalPower = (c, pace, peak) => {
    const mult = peak ? c.peakMultiplier : 1;
    // Sized for the round the app actually plays: episodesPerRound x episodeMinutes of
    // content. roundMinutes (30) was the pre-episode round, and sizing from it made the
    // dealt opponent unreachable once the app moved to episodes: at the defaults it came out
    // at 17-38 power against the 6 a round of 3 x 2 minutes can yield.
    const roundMins = c.episodesPerRound * c.episodeMinutes;
    const maxMine = roundMins * mult * (100 + c.completionBonusPct) / 100;
    const target = Math.round(pace * roundMins);
    // The floor was a constant 8, written when a round was 30 minutes. Scaled with the round
    // it is round(6 x 8/30) = 2 at the defaults, which keeps it inert: a constant floor above
    // the lowest pace makes every opponent identical and takes the peak window out of the
    // ladder, which is how an unwinnable round hid in the first place.
    const floor = Math.max(1, Math.round(roundMins * 8 / 30));
    // The dealt opponent must stay strictly below what the round can yield, in
    // every window: the settle wins only on strictly greater power, so an
    // opponent equal to the ceiling can be drawn at best, never beaten. At the
    // defaults the ceiling is ceil(3 x (2 + 90/60)) = 11 and the peak bound
    // reached exactly 11, which made the heaviest viewer's evening round
    // unwinnable by rule rather than hard (Main, Dec 9 2026: clamp the peak
    // bound to the ceiling minus one).
    const ceiling = Math.ceil(c.episodesPerRound * (c.episodeMinutes + c.completionBonusMaxSec / 60));
    const upper = Math.min(Math.floor(maxMine * 0.9), c.roundPowerCap, ceiling - 1);
    const hi = upper < floor ? floor : upper;
    return Math.min(Math.max(target, floor), hi);
  };
  // Engagement earned AFTER a match was issued, from the credited-watch
  // ledger, against the baselines snapshotted into the match row at deal
  // time. A settle can land the day after issuance (slot 2 -> slot 0
  // past midnight): the issuance day's rows are final by then, so its
  // delta is (final - base) plus everything credited on the settle day.
  const arenaEngagementSince = async (uid, match) => {
    const day = today();
    let credited = (await arenaCreditedTotal(uid, match.issueDay)) - match.baseCredited;
    let finished = (await creditedFinishedCount(uid, match.issueDay, WATCH_FINISHED_FRACTION)) - match.baseFinished;
    if (day !== match.issueDay) { credited += await arenaCreditedTotal(uid, day); finished += await creditedFinishedCount(uid, day, WATCH_FINISHED_FRACTION); }
    return { credited: Math.max(0, credited), finished: Math.max(0, finished) };
  };
  const arenaUserCountry = (u) => { const m = /[-_]([A-Za-z]{2})(?:$|[^A-Za-z])/.exec(u.locale || ''); return m ? m[1].toUpperCase() : 'EG'; };
  const arenaTier = (points) => (points >= 1500 ? 'Jade' : points >= 800 ? 'Gold' : points >= 300 ? 'Silver' : 'Bronze');

  // ---------- ARENA REAL-USER MATCHMAKING ----------
  // Two real players in the same round and the same bands are paired; the seeded
  // cast is dealt only when nobody is waiting. The honesty rules are structural:
  //  - pairKind ('real' | 'simulated') is written on every match row and returned
  //    in every payload, so no client can read one as the other;
  //  - a real pair pins NO power: each side's power is derived at settle time from
  //    that side's own credited watch (watch_progress), so nothing is claimed;
  //  - the fallback happens at deal time only, and a real match whose round has
  //    closed resolves from the ledger (arenaSweepRealMatches), never by a claim
  //    and never by quietly becoming a simulated match.
  const arenaFirstName = (n, fb) => (String(n || '').trim().split(/\s+/)[0] || fb);
  const ARENA_PAIR_LEVEL_BAND = 15;
  const ARENA_PAIR_PACE_RATIO = 2.0;
  let arenaQueueReady = false;
  const arenaQueueEnsure = async () => {
    if (arenaQueueReady) return;
    await run('CREATE TABLE IF NOT EXISTS arena_queue(userId VARCHAR(64) PRIMARY KEY, roundKey VARCHAR(191) NOT NULL, level INT NOT NULL DEFAULT 1, pace DOUBLE NOT NULL DEFAULT 1, joinedAt TEXT NOT NULL, KEY idx_arena_queue_round (roundKey, level))');
    // A player waiting in a round that can no longer pair is not waiting.
    await run('DELETE FROM arena_queue WHERE roundKey NOT IN (?,?)', arenaRoundKey(new Date()), arenaRoundKey(new Date(Date.now() - 8 * 3600e3)));
    arenaQueueReady = true;
  };
  const arenaQueueLeave = async (uid) => { await run('DELETE FROM arena_queue WHERE userId=?', uid); };
  // The round's arithmetic lives in one place so a settled round and a swept round
  // can never disagree about what the round was worth.
  const arenaScoreRound = (ac, eng, opponentPower) => {
    const views = Math.max(0, Math.min(ac.viewsPerRoundCap, eng.finished));
    const myPower = Math.min(Math.floor(eng.credited * ac.wpPerMinute / 60), ac.roundPowerCap);
    const outcome = myPower > opponentPower ? 'win' : myPower === opponentPower ? 'draw' : 'loss';
    const factor = outcome === 'win' ? 1.5 : outcome === 'draw' ? 1.25 : 1.0;
    const minutes = Math.floor(eng.credited / 60);
    const peak = arenaPeakNow(ac) ? ac.peakMultiplier : 1;
    const points = minutes * ac.pointsPerWatchMinute + views * ac.pointsPerEpisode;
    const ladderPoints = Math.round(points * peak * factor);
    return { views, myPower, outcome, factor, minutes, peak, points, ladderPoints };
  };
  // A real opponent's power is their own credited watch since the pair was issued,
  // read from their side's match row. Not a claim, and not a pinned number.
  const arenaRealOpponentPower = async (ac, match) => {
    if (match.pairKind !== 'real' || !match.opponentUserId) return match.finalPower;
    const theirs = await get('SELECT * FROM arena_matches WHERE userId=? AND roundKey=? AND opponentId=?', match.opponentUserId, match.roundKey, match.userId);
    if (!theirs) return 0;
    const eng = await arenaEngagementSince(match.opponentUserId, theirs);
    return Math.min(Math.floor(eng.credited * ac.wpPerMinute / 60), ac.roundPowerCap);
  };
  const arenaPairReal = async (u, roundKey, pace, issueDay, baseCredited, baseFinished) => {
    await arenaQueueEnsure();
    const myLevel = levelFromXp(u.xp || 0);
    await run('INSERT INTO arena_queue(userId,roundKey,level,pace,joinedAt) VALUES(?,?,?,?,?) ON DUPLICATE KEY UPDATE roundKey=VALUES(roundKey), level=VALUES(level), pace=VALUES(pace), joinedAt=VALUES(joinedAt)', u.id, roundKey, myLevel, pace, now());
    const cands = await all('SELECT * FROM arena_queue WHERE roundKey=? AND userId<>? AND ABS(level-?)<=? AND pace BETWEEN ? AND ? ORDER BY ABS(level-?) ASC, joinedAt ASC LIMIT 5', roundKey, u.id, myLevel, ARENA_PAIR_LEVEL_BAND, pace / ARENA_PAIR_PACE_RATIO, pace * ARENA_PAIR_PACE_RATIO, myLevel);
    for (const c of cands) {
      const other = await tx(async q => {
        // Claim: exactly one request may take a waiting player out of the queue.
        const claim = await q.run('DELETE FROM arena_queue WHERE userId=? AND roundKey=?', c.userId, roundKey);
        if (!claim.affectedRows) return null;
        const ou = await q.get('SELECT * FROM users WHERE id=?', c.userId);
        if (!ou) return null;
        const oDay = today();
        const oCredited = await arenaCreditedTotal(ou.id, oDay);
        const oFinished = await creditedFinishedCount(ou.id, oDay, WATCH_FINISHED_FRACTION);
        await q.run('INSERT IGNORE INTO arena_matches(id,userId,roundKey,opponentId,opponentUserId,pairState,pairKind,pace,finalPower,issueDay,baseCredited,baseFinished,issuedAt) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)', 'am_' + fnv1a(u.id + '|' + roundKey + '|' + ou.id).toString(16), u.id, roundKey, ou.id, ou.id, 'paired', 'real', c.pace, 0, issueDay, baseCredited, baseFinished, now());
        await q.run('INSERT IGNORE INTO arena_matches(id,userId,roundKey,opponentId,opponentUserId,pairState,pairKind,pace,finalPower,issueDay,baseCredited,baseFinished,issuedAt) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)', 'am_' + fnv1a(ou.id + '|' + roundKey + '|' + u.id).toString(16), ou.id, roundKey, u.id, u.id, 'paired', 'real', pace, 0, oDay, oCredited, oFinished, now());
        return ou;
      });
      if (other) {
        await arenaQueueLeave(u.id);
        return { id: other.id, name: arenaFirstName(other.name, 'Player'), charId: null, level: levelFromXp(other.xp || 0), bond: 0, country: arenaUserCountry(other), weeklyPoints: await arenaScore(other.id, arenaWeekStartIso()), isMe: false, simulated: false, real: true };
      }
    }
    return null;
  };
  // Round end, resolved from the ledger. A real match whose round has closed and
  // which the player never settled is settled here from both sides' credited watch.
  // Idempotent through the same (user, sourceId) settlement key and the
  // (user, roundKey) ladder key the live settle uses.
  const arenaSweepRealMatches = async (u) => {
    const cur = arenaRoundKey(new Date());
    const prev = arenaRoundKey(new Date(Date.now() - 8 * 3600e3));
    const open = await all("SELECT * FROM arena_matches WHERE userId=? AND pairKind='real' AND settledAt IS NULL", u.id);
    for (const m of open) {
      if (m.roundKey === cur || m.roundKey === prev) continue;
      const ac = arenaCfg();
      const sourceId = 'arena-round:' + m.roundKey;
      const eng = await arenaEngagementSince(u.id, m);
      const theirPower = await arenaRealOpponentPower(ac, m);
      const r = arenaScoreRound(ac, eng, theirPower);
      const src = arenaCoinSrc();
      const coinDoors = { episodes: r.views * src.coinsPerEpisode, minutes: r.minutes * src.coinsPerWatchMinute };
      let coins = 0;
      await tx(async q => {
        if (await q.get('SELECT 1 x FROM arena_settlements WHERE userId=? AND sourceId=?', u.id, sourceId)) {
          await q.run("UPDATE arena_matches SET pairState='settled', settledSourceId=?, settledAt=? WHERE id=?", sourceId, now(), m.id);
          return;
        }
        const left = Math.max(0, ARENA_DAILY_CEILING - (await arenaCoinsToday(u.id)));
        coins = Math.min(coinDoors.episodes + coinDoors.minutes, left);
        await q.run('INSERT INTO arena_settlements(id,userId,sourceId,roundKey,outcome,countedViews,points,factor,ladderPoints,coins,opponentId,charId,mode,createdAt) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)', await auth.uid(), u.id, sourceId, m.roundKey, r.outcome, r.views, r.points, r.factor, r.ladderPoints, coins, m.opponentId, null, 'ladder', now());
        await q.run("UPDATE arena_matches SET pairState='settled', settledSourceId=?, settledAt=? WHERE id=?", sourceId, now(), m.id);
        await q.run('INSERT IGNORE INTO arena_ladder_rounds(userId,roundKey,factor,outcome,ladderPoints,settledAt) VALUES(?,?,?,?,?,?)', u.id, m.roundKey, r.factor, r.outcome, r.ladderPoints, now());
      });
      await arenaQueueLeave(u.id);
      if (coins > 0) {
        const payEpisodes = Math.min(coins, coinDoors.episodes);
        const payMinutes = coins - payEpisodes;
        if (payEpisodes > 0) await grantCoins(u.id, payEpisodes, 'arena_episode', sourceId + ':ep');
        if (payMinutes > 0) await grantCoins(u.id, payMinutes, 'arena_minute', sourceId + ':min');
      }
    }
  };
  if (req.method === 'GET' && p === '/arena/standing') {
    const ac = arenaCfg();
    const tab = ['weekly', 'overall', 'character'].includes(q.get('tab')) ? q.get('tab') : 'weekly';
    const charId = q.get('charId') || null;
    const weekIso = arenaWeekStartIso();
    const scoreOf = async uid => tab === 'overall' ? await arenaScore(uid, null) : await arenaScore(uid, weekIso);
    // Only the first name leaves the server (the patch's privacy rule, and
    // what the app's board renders); the full name stays in the database.
    const firstName = (n, fb) => (String(n || '').trim().split(/\s+/)[0] || fb);
    const meRow = async (u, score) => ({
      id: u.id,
      name: firstName(u.name, 'You'),
      charId: await arenaUserChar(u.id),
      level: levelFromXp(u.xp || 0),
      bond: Math.min(100, (await get('SELECT COUNT(*) c FROM arena_ladder_rounds WHERE userId=?', u.id)).c),
      country: arenaUserCountry(u),
      weeklyPoints: score,
      isMe: true,
      simulated: false
    });
    if (!ac.enabled) return ok(res, { top: [], me: await meRow(user, 0), myRank: 0, total: 0, tab, disabled: true, enabled: false });
    const rows = [];
    for (const cst of arenaCast) {
      if (tab === 'character' && charId && cst.charId !== charId) continue;
      rows.push({ id: cst.id, name: cst.name, charId: cst.charId, level: cst.level, bond: cst.bond, country: cst.country, weeklyPoints: tab === 'overall' ? cst.weeklyPoints * 4 : cst.weeklyPoints, isMe: false, simulated: true });
    }
    // Real players: everyone with at least one settled ladder round joins
    // the same board, ranked by the same formula — no separate real board.
    for (const u of await all('SELECT DISTINCT u.* FROM users u JOIN arena_ladder_rounds l ON l.userId = u.id')) {
      const uChar = await arenaUserChar(u.id);
      if (tab === 'character' && charId && uChar !== charId && u.id !== user.id) continue;
      if (u.id === user.id) rows.push(await meRow(u, await scoreOf(u.id)));
      else rows.push({ id: u.id, name: firstName(u.name, 'Viewer'), charId: uChar, level: levelFromXp(u.xp || 0), bond: Math.min(100, (await get('SELECT COUNT(*) c FROM arena_ladder_rounds WHERE userId=?', u.id)).c), country: arenaUserCountry(u), weeklyPoints: await scoreOf(u.id), isMe: false, simulated: false });
    }
    if (!rows.some((r) => r.isMe)) rows.push(await meRow(user, await scoreOf(user.id)));
    rows.sort((a, b) => (b.weeklyPoints - a.weeklyPoints) || (a.id < b.id ? -1 : 1));
    const me = rows.find((r) => r.isMe);
    // A rank must never be a position among invented people. `myRank` counts only
    // real players; the mixed board's position is reported separately, under a
    // name that says what it is, so nothing downstream can read it as a real rank.
    const realRows = rows.filter((r) => !r.simulated);
    const myRank = realRows.indexOf(me) + 1;
    const boardRank = rows.indexOf(me) + 1;
    return ok(res, {
      top: rows, me, myRank, myRealTotal: realRows.length, rankScope: 'real',
      boardRank, simulatedBoardRank: boardRank, total: rows.length, realTotal: realRows.length,
      tab, source: 'server', simulatedOpponents: true,
      seasonTier: arenaTier(me.weeklyPoints), enabled: true
    });
  }
  if (req.method === 'GET' && p === '/arena/opponents') {
    const ac = arenaCfg();
    if (!ac.enabled) return ok(res, { roundKey: arenaRoundKey(new Date()), simulated: true, pairKind: 'simulated', opponents: [], disabled: true });
    const roundKey = q.get('roundKey') || arenaRoundKey(new Date());
    if (!arenaRoundKeyValid(roundKey)) return err(res, 400, 'VALIDATION', 'roundKey must be the current or previous round slot');
    // Rounds that have closed resolve from the ledger before a new one is dealt.
    await arenaSweepRealMatches(user);
    // A player who was paired by someone else since their last visit gets that
    // real match back, never a fresh cast deal on top of it.
    {
      const mine = await get("SELECT * FROM arena_matches WHERE userId=? AND roundKey=? AND pairKind='real' AND settledAt IS NULL ORDER BY issuedAt DESC LIMIT 1", user.id, roundKey);
      if (mine) {
        const ou = mine.opponentUserId ? await get('SELECT * FROM users WHERE id=?', mine.opponentUserId) : null;
        if (ou) return ok(res, { roundKey, simulated: false, matched: 'real', pairKind: 'real', resumed: true, opponents: [{ id: ou.id, name: arenaFirstName(ou.name, 'Player'), charId: null, level: levelFromXp(ou.xp || 0), bond: 0, country: arenaUserCountry(ou), weeklyPoints: await arenaScore(ou.id, arenaWeekStartIso()), isMe: false, simulated: false, real: true }] });
      }
    }
    // Real matchmaking first: a waiting player in the same round and the same
    // bands is paired with this one, and both sides get their own match row.
    {
      const since0 = new Date(Date.now() - 7 * 86400e3).toISOString().slice(0, 10);
      const w0 = await get('SELECT COALESCE(SUM(seconds),0) s FROM watch_time_daily WHERE userId=? AND watchDate>=?', user.id, since0);
      const pace0 = ((w0 ? w0.s : 0) / 60) / (7 * 45);
      const day0 = today();
      const bc0 = await arenaCreditedTotal(user.id, day0);
      const bf0 = await creditedFinishedCount(user.id, day0, WATCH_FINISHED_FRACTION);
      const real = await arenaPairReal(user, roundKey, pace0, day0, bc0, bf0);
      if (real) return ok(res, { roundKey, simulated: false, matched: 'real', pairKind: 'real', opponents: [real] });
    }
    // Nobody waiting: the seeded cast, exactly as before, labelled simulated at
    // payload level and on every row. This is the only place a simulated opponent
    // is dealt - never mid-match, never as a silent downgrade.
    // Matchmaking: three cast opponents for this player + slot,
    // deterministic (backing out and re-entering can never reroll them).
    // Pace follows the client's opponentPace shape — myPace7 * base +
    // jitter [-0.15, +0.35], clamped to [floor, ceil] — with myPace7 read
    // from the server's own watch ledger (watch_time_daily, last 7 days),
    // normalised so ~45 watched minutes a day ≈ 1.0, the band the client
    // watch clock produces. The in-match power walk itself stays the
    // client's verified-playback clock, as shipped.
    const since = new Date(Date.now() - 7 * 86400e3).toISOString().slice(0, 10);
    const w = await get('SELECT COALESCE(SUM(seconds),0) s FROM watch_time_daily WHERE userId=? AND watchDate>=?', user.id, since);
    const pace7 = ((w ? w.s : 0) / 60) / (7 * 45);
    const base = fnv1a(user.id + '|' + roundKey);
    const picked = [];
    for (let k = 0; picked.length < 3 && k < 120; k++) {
      const cst = arenaCast[(base + k * 17) % arenaCast.length];
      if (picked.some((o) => o.id === cst.id)) continue;
      const jitter = -0.15 + (fnv1a(roundKey + '|' + cst.id) % 1000) / 1000 * 0.5;
      const pace = Math.min(ac.paceCeil, Math.max(ac.paceFloor, pace7 * ac.paceBase + jitter));
      picked.push({ id: cst.id, name: cst.name, charId: cst.charId, level: cst.level, bond: cst.bond, country: cst.country, weeklyPoints: cst.weeklyPoints, isMe: false, simulated: true, pace: Math.round(pace * 100) / 100 });
    }
    // F7R: DEALING IS ISSUANCE. The dealt opponents are recorded as
    // server-issued matches bound to (user, roundKey, opponentId), each
    // pinning the opponent's final power (server formula, server pace)
    // and an engagement baseline from the credited-watch ledger.
    // Settlement later accepts ONLY an issued match and counts only
    // engagement earned after this instant. Re-dealing is idempotent
    // (INSERT OR IGNORE on the same deterministic opponents) and can
    // never reroll an opponent or re-baseline a match.
    const issueDay = today();
    const baseCredited = await arenaCreditedTotal(user.id, issueDay);
    const baseFinished = await creditedFinishedCount(user.id, issueDay, WATCH_FINISHED_FRACTION);
    const peakNow = arenaPeakNow(ac);
    await tx(async q => {
      for (const o of picked) {
        await q.run('INSERT IGNORE INTO arena_matches(id,userId,roundKey,opponentId,pace,finalPower,issueDay,baseCredited,baseFinished,issuedAt) VALUES(?,?,?,?,?,?,?,?,?,?)',
          'am_' + fnv1a(user.id + '|' + roundKey + '|' + o.id).toString(16), user.id, roundKey, o.id, o.pace, arenaOpponentFinalPower(ac, o.pace, peakNow), issueDay, baseCredited, baseFinished, now());
      }
    });
    // Still waiting: a player who arrives later in this round pairs with us and
    // the real match is picked up on the next visit (the resume branch above).
    return ok(res, { roundKey, simulated: true, matched: 'simulated', pairKind: 'simulated', waiting: true, opponents: picked });
  }
  if (req.method === 'POST' && p === '/arena/matches/settle') {
    const ac = arenaCfg();
    if (!ac.enabled) return ok(res, { success: false, coins: 0, message: 'The arena is switched off.' });
    if (typeof body.roundKey !== 'string' || typeof body.sourceId !== 'string')
      return err(res, 400, 'VALIDATION', 'roundKey and sourceId are required strings');
    if (typeof body.opponentId !== 'string' || !body.opponentId)
      return err(res, 400, 'VALIDATION', 'opponentId is required: only a server-issued match can settle');
    if (!arenaRoundKeyValid(body.roundKey)) return err(res, 400, 'VALIDATION', 'roundKey must be the current or previous round slot');
    if (body.sourceId !== 'arena-round:' + body.roundKey || body.sourceId.length > 80)
      return err(res, 400, 'VALIDATION', 'sourceId must be arena-round:<roundKey>');
    if (body.outcome !== undefined && body.outcome !== null && !['win', 'draw', 'loss'].includes(body.outcome)) return err(res, 400, 'VALIDATION', 'outcome must be win|draw|loss');
    if (body.countedViews !== undefined && body.countedViews !== null && (typeof body.countedViews !== 'number' || !Number.isFinite(body.countedViews)))
      return err(res, 400, 'VALIDATION', 'countedViews must be a number');
    // F7R (C1 repair): NOTHING money-relevant is taken from the request
    // body any more. The declared outcome / countedViews are accepted
    // for contract compatibility and IGNORED — the server derives both
    // from its own records:
    //  - the match must have been ISSUED by GET /arena/opponents for
    //    this (user, roundKey, opponentId); no issued match, no settle;
    //  - views = episodes finished since issuance, finished meaning
    //    creditedSeconds >= 85% of the episode's real duration (the
    //    server's finished standard; credited seconds are the F6R
    //    per-user wall-clock budget, so a claimed position earns
    //    nothing);
    //  - my power = credited watch minutes since issuance x wpPerMinute
    //    (capped at roundPowerCap), and the outcome is the client's own
    //    duelOutcome(mine, theirs) against the opponent final power the
    //    server pinned at issuance.
    // Points, factor, shared-pot conversion and the ladder record then
    // follow the F5 contract exactly as before.
    const charId = typeof body.charId === 'string' && ARENA_CAST_CHARS.includes(body.charId) ? body.charId : null;
    const mode = ['ladder', 'groups', 'challenge'].includes(body.mode) ? body.mode : null;
    const result = await tx(async q => {
      const match = await q.get('SELECT * FROM arena_matches WHERE userId=? AND roundKey=? AND opponentId=?', user.id, body.roundKey, body.opponentId);
      if (!match) return { rejected: 'MATCH_NOT_ISSUED' };
      // Idempotency is per MATCH, never per round slot. Keying it on sourceId
      // (arena-round:<roundKey>) made a second duel in the same slot answer with the
      // FIRST duel's outcome, points and coins: a bar showing one thing and a
      // settlement row saying another. Settling the same match again repeats that
      // match's own row; a different match is decided on its own below.
      if (match.settledAt) {
        const dup = await q.get('SELECT * FROM arena_settlements WHERE userId=? AND roundKey=? AND opponentId=?', user.id, match.roundKey, match.opponentId);
        if (dup) {
          const lr = await q.get('SELECT * FROM arena_ladder_rounds WHERE userId=? AND roundKey=?', user.id, dup.roundKey);
          return { duplicate: true, outcome: dup.outcome, countedViews: dup.countedViews, points: dup.points, coins: dup.coins, ladderPoints: lr ? lr.ladderPoints : dup.ladderPoints, factor: dup.factor, balance: user.coinBalance, coinsToday: await arenaCoinsToday(user.id), ceiling: ARENA_DAILY_CEILING };
        }
        return { rejected: 'MATCH_ALREADY_SETTLED' };
      }
      // One duel settles per round slot: the ladder factor lands once (the
      // (userId, roundKey) row) and the round's coins are paid once. A second match in
      // the same slot is refused with its own code, so a client is never handed
      // another duel's outcome as if it were this one's.
      const roundDuel = await q.get('SELECT * FROM arena_settlements WHERE userId=? AND roundKey=?', user.id, body.roundKey);
      if (roundDuel) return { rejected: 'ROUND_ALREADY_SETTLED' };
      const eng = await arenaEngagementSince(user.id, match);
      // A real opponent's power is their own credited watch, never a pinned number.
      const opponentPower = await arenaRealOpponentPower(ac, match);
      const scored = arenaScoreRound(ac, eng, opponentPower);
      const views = scored.views, myPower = scored.myPower, outcome = scored.outcome, factor = scored.factor;
      // THE LADDER SCORES THE ROUND. arena_ladder.dart pointsOn: whole watch minutes at
      // arena.pointsPerWatchMinute plus finished episodes at arena.pointsPerEpisode, times the
      // peak window and the round's factor. It pays for watching: the outcome multiplies what
      // was watched, it is not a prize of its own, and there is no per-result constant left to
      // tune.
      const minutes = scored.minutes;
      const peak = scored.peak;
      const points = scored.points;
      const ladderPoints = scored.ladderPoints;
      // COINS: the Arena is a views engine and pays for watching, never for match points
      // (owner, Dec 7 2026: it was moved off match points onto the watch rates through the
      // one coin door, and creditGamePotPoints was deleted with it). Two doors, the app's own
      // (arena_match_screen.dart:330-380, both through creditCoins): finished episodes at
      // coins.sources.arena.coinsPerEpisode and watch minutes at coinsPerWatchMinute. No
      // per-source cap; the app's one daily ceiling is the only limit, mirrored here because
      // the ledger this server can see is its own.
      const src = arenaCoinSrc();
      const coinDoors = { episodes: views * src.coinsPerEpisode, minutes: minutes * src.coinsPerWatchMinute };
      const ceilingLeft = Math.max(0, ARENA_DAILY_CEILING - (await arenaCoinsToday(user.id)));
      const coins = Math.min(coinDoors.episodes + coinDoors.minutes, ceilingLeft);
      await q.run('INSERT INTO arena_settlements(id,userId,sourceId,roundKey,outcome,countedViews,points,factor,ladderPoints,coins,opponentId,charId,mode,createdAt) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
        await auth.uid(), user.id, body.sourceId, body.roundKey, outcome, views, points, factor, ladderPoints, coins, match.opponentId, charId, mode, now());
      await q.run("UPDATE arena_matches SET pairState='settled', settledSourceId=?, settledAt=? WHERE id=?", body.sourceId, now(), match.id);
      // The ladder factor lands exactly once per round slot: INSERT OR
      // IGNORE on the (userId, roundKey) PK, and the stored row is the
      // authority the response reads back.
      await q.run('INSERT IGNORE INTO arena_ladder_rounds(userId,roundKey,factor,outcome,ladderPoints,settledAt) VALUES(?,?,?,?,?,?)', user.id, body.roundKey, factor, outcome, ladderPoints, now());
      const lr = await q.get('SELECT * FROM arena_ladder_rounds WHERE userId=? AND roundKey=?', user.id, body.roundKey);
      let balance = user.coinBalance;
      if (coins > 0) {
        // Door for door, the same two types the app's wallet writes, and the ceiling is
        // already applied to the total, so the split can only pay what was granted.
        const payEpisodes = Math.min(coins, coinDoors.episodes);
        const payMinutes = coins - payEpisodes;
        if (payEpisodes > 0) balance = await grantCoins(user.id, payEpisodes, 'arena_episode', body.sourceId + ':ep');
        if (payMinutes > 0) balance = await grantCoins(user.id, payMinutes, 'arena_minute', body.sourceId + ':min');
      }
      return { duplicate: false, pairKind: match.pairKind || 'simulated', outcome, countedViews: views, episodes: views, minutes, peak, myPower, opponentPower, points, coinDoors, coins, ladderPoints: lr ? lr.ladderPoints : ladderPoints, factor: lr ? lr.factor : factor, balance, coinsToday: (await arenaCoinsToday(user.id)) + coins, ceiling: ARENA_DAILY_CEILING };
    });
    // A settled round is over for this player: they are no longer waiting to pair.
    if (result && !result.rejected) await arenaQueueLeave(user.id);
    if (result.rejected === 'MATCH_NOT_ISSUED') return err(res, 409, 'MATCH_NOT_ISSUED', 'No match against this opponent was issued for this round');
    if (result.rejected === 'ROUND_ALREADY_SETTLED') return err(res, 409, 'ROUND_ALREADY_SETTLED', 'This round already settled a duel; the next round starts at the next slot');
    if (result.rejected) return err(res, 409, result.rejected, 'This match has already been settled');
    return ok(res, { success: true, ...result });
  }
  if (req.method === 'POST' && p === '/arena/social/settle') {
    const ac = arenaCfg();
    if (!ac.enabled) return ok(res, { success: false, xpAwarded: 0, message: 'The arena is switched off.' });
    if (typeof body.roundKey !== 'string') return err(res, 400, 'VALIDATION', 'roundKey is required');
    if (!arenaRoundKeyValid(body.roundKey)) return err(res, 400, 'VALIDATION', 'roundKey must be the current or previous round slot');
    const sourceId = typeof body.sourceId === 'string' ? body.sourceId.slice(0, 80) : null;
    // XP only, exactly like the client's social settle (+20 XP) — and a
    // fully independent fact: this table shares no marker with the match
    // settlement, so settling the challenge can never consume the match's
    // ladder factor or round (R4-H2), nor the reverse.
    const done = await tx(async q => {
      const ins = await q.run('INSERT IGNORE INTO arena_social_settlements(userId,roundKey,sourceId,xp,settledAt) VALUES(?,?,?,?,?)', user.id, body.roundKey, sourceId, ac.socialXp, now());
      if (ins.affectedRows > 0) { await awardXp(user.id, ac.socialXp); return { duplicate: false, xpAwarded: ac.socialXp }; }
      return { duplicate: true, xpAwarded: 0 };
    });
    const fresh = await get('SELECT xp FROM users WHERE id=?', user.id);
    return ok(res, { success: true, ...done, xp: fresh ? fresh.xp || 0 : 0, level: levelFromXp(fresh ? fresh.xp || 0 : 0) });
  }
  // Tea houses: the four seeded houses from the client (arena_social.dart),
  // labelled simulated; membership is REAL (one per user, GDD Q7) and the
  // pooled weekly episodes count real members' server-verified watch events.
  const ARENA_HOUSES = [
    { id: 't1', emblem: '🏮', name: 'Red Lantern Tea House', members: 24, weeklyEpisodes: 310 },
    { id: 't2', emblem: '🌙', name: 'Moonlit Tea House', members: 18, weeklyEpisodes: 220 },
    { id: 't3', emblem: '🍃', name: 'Breeze Tea House', members: 27, weeklyEpisodes: 405 },
    { id: 't4', emblem: '❄️', name: 'Snow Ridge Tea House', members: 12, weeklyEpisodes: 140 },
  ];
  if (req.method === 'GET' && p === '/arena/houses') {
    const wk = arenaWeekStartDate();
    const houses = await Promise.all(await Promise.all(ARENA_HOUSES.map(async h => {
      const rm = (await get('SELECT COUNT(*) c FROM arena_house_members WHERE houseId=?', h.id)).c;
      const re = (await get('SELECT COUNT(DISTINCT we.episodeId) c FROM watch_events we JOIN arena_house_members hm ON hm.userId = we.userId WHERE hm.houseId=? AND we.eventDate>=?', h.id, wk)).c;
      // The seeded social proof stays (an empty screen is worse), but it may never
      // sit under a name that means real. `members` and `weeklyEpisodes` are the
      // real, server-counted numbers; the seeded ones are named for what they are.
      return {
        id: h.id, emblem: h.emblem, name: h.name,
        members: rm, weeklyEpisodes: re,
        simulated: true, goal: 500,
        simulatedMembers: h.members, simulatedWeeklyEpisodes: h.weeklyEpisodes,
        realMembers: rm, realWeeklyEpisodes: re
      };
    })));
    const mine = await get('SELECT houseId FROM arena_house_members WHERE userId=?', user.id);
    return ok(res, { houses, myHouseId: mine ? mine.houseId : null });
  }
  if (req.method === 'POST' && p === '/arena/houses/join') {
    // Nuclear audit: a missing houseId used to mean "leave your house", so a client that
    // forgot the field silently removed the user from it. Leaving is now explicit: null.
    if (!body || !('houseId' in body)) return err(res, 400, 'VALIDATION', 'houseId is required (send null to leave your house)');
    const houseId = body.houseId === null ? null : body.houseId;
    if (houseId !== null && !ARENA_HOUSES.some((h) => h.id === houseId)) return err(res, 400, 'VALIDATION', 'houseId must be one of t1|t2|t3|t4 or null');
    if (houseId === null) await run('DELETE FROM arena_house_members WHERE userId=?', user.id);
    else await run('INSERT INTO arena_house_members(userId,houseId,joinedAt) VALUES(?,?,?) ON DUPLICATE KEY UPDATE houseId=VALUES(houseId), joinedAt=VALUES(joinedAt)', user.id, houseId, now());
    return ok(res, { success: true, myHouseId: houseId });
  }
  // ---------- COIN THIEF (F7): server-authoritative state machine ----------
  // A faithful port of the client machine (coin_thief.dart) with three
  // substitutions that make it authoritative: the clock is the SERVER's
  // (spawn instants derive from the server-local day), the balance is the
  // server ledger's (grantCoins, types thief_win / thief_winback /
  // thief_theft), and episode progress is counted from watch_progress —
  // episodes whose CREDITED seconds (the F6R per-user wall-clock budget)
  // reach >= completeFraction of their real stored duration. A claimed
  // position never counts: only time the server itself metered.
  // Resolution is lazy on read, exactly like the
  // client resolves on app open / episode finish; nothing runs in the
  // background and no client timestamp is ever trusted.
  const thiefCfg = () => {
    const c = heroCfg().thief || {};
    const i = (v, d, lo, hi) => (Number.isInteger(v) && v >= lo && v <= hi ? v : d);
    const cfg = {
      enabled: c.enabled !== false,
      windowMinutes: i(c.windowMinutes, 120, 30, 480),
      warnMinutes: i(c.warnMinutes, 60, 0, 240),
      spawnFromHour: i(c.spawnFromHour, 18, 0, 23),
      spawnToHour: i(c.spawnToHour, 22, 1, 24),
      episodesNeeded: i(c.episodesNeeded, 3, 1, 10),
      completeFraction: i(c.completePercent, 85, 50, 100) / 100,
      reward: i(c.reward, 50, 0, 500),
      consolation: i(c.consolation, 20, 0, 200),
      minToSteal: i(c.minToSteal, 20, 0, 10000),
      stealPercent: i(c.stealPercent, 50, 0, 100),
      stealCap: i(c.stealCap, 300, 0, 100000),
      freeVisits: i(c.freeVisits, 2, 0, 10),
      startDay: i(c.startDay, 3, 1, 30),
      dormantDays: i(c.dormantDays, 3, 1, 30),
      comebackPercent: i(c.comebackPercent, 25, 0, 100),
    };
    if (cfg.spawnToHour <= cfg.spawnFromHour) cfg.spawnToHour = 22; // hero_config.dart forces the same reading
    return cfg;
  };
  // Deterministic spawn instant, the client's thiefSpawnAt algorithm
  // replicated operation-for-operation (h = 17; h = h*31 + codeUnit,
  // masked to 31 bits; minute = h mod the spawn span).
  const thiefSpawnMs = (dayKey, c) => {
    let h = 17;
    for (let k = 0; k < dayKey.length; k++) h = (Math.imul(h, 31) + dayKey.charCodeAt(k)) & 0x7fffffff;
    const span = (c.spawnToHour - c.spawnFromHour) * 60;
    const m = span <= 0 ? 0 : h % span;
    const parts = dayKey.split('-').map(Number);
    return new Date(parts[0], parts[1] - 1, parts[2], c.spawnFromHour, 0, 0, 0).getTime() + m * 60000;
  };
  // F7R: finished = CREDITED seconds at >= completeFraction of the
  // real duration (F6R accounting), never the client-reported position
  // high-water mark — an instant full-position POST earns ~0 credited
  // seconds and finishes nothing.
  const thiefFinishedToday = async (uid, c) => await creditedFinishedCount(uid, today(), c.completeFraction);
  const thiefStealFor = (balance, c) => { if (balance < c.minToSteal) return 0; const s = Math.floor(balance * c.stealPercent / 100); return c.stealCap > 0 && s > c.stealCap ? c.stealCap : s; };
  const thiefRequiredFor = (base, c) => Math.max(1, c.episodesNeeded - base);
  const thiefRow = async uid => {
    let row = await get('SELECT * FROM thief_state WHERE userId=?', uid);
    if (!row) { await run('INSERT INTO thief_state(userId, firstOpenMs, updatedAt) VALUES(?,?,?)', uid, Date.now(), now()); row = await get('SELECT * FROM thief_state WHERE userId=?', uid); }
    return row;
  };
  const thiefSave = async (uid, fields) => { const keys = Object.keys(fields); await run(`UPDATE thief_state SET ${keys.map((k) => k + '=?').join(',')}, updatedAt=? WHERE userId=?`, ...keys.map((k) => fields[k]), now(), uid); };
  const thiefLog = async (uid, day, outcome, coins, refund, balanceAfter) => await run('INSERT INTO thief_log(id,userId,dayKey,outcome,coins,refund,balanceAfter,createdAt) VALUES(?,?,?,?,?,?,?,?)', await auth.uid(), uid, day, outcome, coins, refund, balanceAfter, now());
  const thiefLine = (e) => (e.outcome === 'won'
    ? `${e.dayKey}  You protected your coin box: +${e.coins} coins${e.refund > 0 ? ` and +${e.refund} won back` : ''}. Balance ${e.balanceAfter}.`
    : e.outcome === 'robbed' ? `${e.dayKey}  The thief took ${e.coins} coins. Balance ${e.balanceAfter}.`
      : e.outcome === 'winback_expired' ? `${e.dayKey}  A win-back of ${e.refund} coins expired unclaimed. Balance ${e.balanceAfter}.`
        : `${e.dayKey}  The thief found nothing to take. Balance ${e.balanceAfter}.`);
  // Win/miss run INSIDE the caller's transaction and read the balance fresh
  // (the `user` snapshot from auth time may be stale by resolution time).
  const thiefWin = async (uid, row, c) => {
    const u = await get('SELECT coinBalance FROM users WHERE id=?', uid);
    const pay = u.coinBalance < c.minToSteal ? c.consolation : c.reward;
    let balance = await grantCoins(uid, pay, 'thief_win', row.dayKey);
    let back = 0;
    if (row.refundDay === row.dayKey && row.refundCoins > 0) { back = row.refundCoins; balance = await grantCoins(uid, back, 'thief_winback', row.dayKey); }
    await thiefSave(uid, { state: 'won', amount: pay + back, refundCoins: 0, refundDay: '', visits: row.visits + 1 });
    await thiefLog(uid, row.dayKey, 'won', pay, back, balance);
  };
  const thiefMiss = async (uid, row, c) => {
    const free = row.visits < c.freeVisits;
    const u = await get('SELECT coinBalance FROM users WHERE id=?', uid);
    // F7R: the steal basis was FROZEN at activation (strikeBase, computed
    // by thiefStealFor from the balance the server ledger showed when
    // the window opened), so coins spent after the warning cannot shrink
    // the percentage the thief takes — the dodge C1 flagged. The take
    // never exceeds what the ledger actually holds at resolution.
    const take = free ? 0 : Math.min(row.strikeBase || 0, u.coinBalance);
    let balance = u.coinBalance;
    const fields = { state: take > 0 ? 'robbed' : 'spared', amount: take, visits: row.visits + 1 };
    // A win-back queued for THIS day dies with a miss: it was winnable
    // only by winning today. It is expired explicitly — logged when a
    // new theft supersedes it, cleared in the save otherwise — never
    // silently stranded on the row (C1 F7 defect 5, second half).
    const refundDying = row.refundDay === row.dayKey && row.refundCoins > 0;
    if (take > 0) {
      if (refundDying) await thiefLog(uid, row.dayKey, 'winback_expired', 0, row.refundCoins, u.coinBalance);
      balance = await grantCoins(uid, -take, 'thief_theft', row.dayKey);
      fields.stolenTotal = row.stolenTotal + take;
      const back = Math.floor(take * c.comebackPercent / 100);
      if (back > 0) { fields.refundCoins = back; fields.refundDay = dateShift(row.dayKey, 1); }
      else if (refundDying) { fields.refundCoins = 0; fields.refundDay = ''; }
    } else if (refundDying) { fields.refundCoins = 0; fields.refundDay = ''; }
    await thiefSave(uid, fields);
    await thiefLog(uid, row.dayKey, take > 0 ? 'robbed' : 'spared', take, 0, balance);
  };
  const thiefEvaluate = async uid => {
    const c = thiefCfg();
    if (!c.enabled) return { enabled: false, phase: 'none' };
    return await tx(async q => {
      let row = await thiefRow(uid);
      const nowMs = Date.now();
      const day = today();
      if (row.dayKey !== day) {
        // Day rollover: a quest left active yesterday resolves FIRST, on
        // the best progress seen inside its window (win before strike) —
        // then today is armed or dropped by age + dormancy.
        if (row.state === 'active' && row.dayKey) {
          if (row.seenCount >= thiefRequiredFor(row.baseCount, c)) await thiefWin(uid, row, c); else await thiefMiss(uid, row, c);
          row = await thiefRow(uid);
        }
        // F7R: a win-back is winnable ONLY by winning on its own day. If
        // that day has fully passed unclaimed (dormant day, dropped
        // quest, a loss already resolved above), expire it EXPLICITLY —
        // logged in thief_log — instead of leaving it stranded on the
        // row forever.
        if (row.refundCoins > 0 && row.refundDay && row.refundDay < day) {
          const u0 = await q.get('SELECT coinBalance FROM users WHERE id=?', uid);
          await thiefLog(uid, row.refundDay, 'winback_expired', 0, row.refundCoins, u0 ? u0.coinBalance : 0);
          await thiefSave(uid, { refundCoins: 0, refundDay: '' });
          row = await thiefRow(uid);
        }
        const ageDays = Math.floor((nowMs - (row.firstOpenMs || nowMs)) / 86400000);
        const dormant = row.lastOpenMs > 0 && nowMs - row.lastOpenMs > c.dormantDays * 86400000;
        const okDay = ageDays + 1 >= c.startDay && !dormant;
        await thiefSave(uid, { dayKey: day, state: okDay ? 'armed' : 'dropped', windowStartMs: 0, baseCount: 0, seenCount: 0, amount: 0, strikeBase: 0, lastOpenMs: nowMs });
        row = await thiefRow(uid);
      } else {
        await thiefSave(uid, { lastOpenMs: nowMs });
        row = await thiefRow(uid);
      }
      const spawnMs = thiefSpawnMs(day, c);
      const balance = async () => { const u = await q.get('SELECT coinBalance FROM users WHERE id=?', uid); return u ? u.coinBalance : 0; };
      const base = { enabled: true, day, free: row.visits < c.freeVisits, refundAmount: row.refundDay === day ? row.refundCoins : 0, refundDay: row.refundDay || '', spawnAt: new Date(spawnMs).toISOString() };
      if (row.state === 'armed') {
        if (nowMs < spawnMs) {
          const untilSec = Math.ceil((spawnMs - nowMs) / 1000);
          return { ...base, phase: untilSec <= c.warnMinutes * 60 ? 'warning' : 'none', progress: 0, needed: c.episodesNeeded, untilSpawnSeconds: untilSec, balance: await balance() };
        }
        // Activation: the window opens at THIS read (the client's refresh
        // does the same), and the base count snapshots what was already
        // finished today — only episodes finished after arrival count.
        // F7R: the strike basis freezes HERE too (thiefStealFor on the
        // current server balance): what the thief will take is decided
        // by the ledger at arrival, not by whatever balance a warned
        // user manages to spend down to before the window closes.
        await thiefSave(uid, { state: 'active', windowStartMs: nowMs, baseCount: await thiefFinishedToday(uid, c), seenCount: 0, strikeBase: thiefStealFor(await balance(), c) });
        row = await thiefRow(uid);
      }
      if (row.state === 'active') {
        const endMs = row.windowStartMs + c.windowMinutes * 60000;
        const need = thiefRequiredFor(row.baseCount, c);
        if (nowMs < endMs) {
          const progress = Math.max(0, (await thiefFinishedToday(uid, c)) - row.baseCount);
          if (progress > row.seenCount) { await thiefSave(uid, { seenCount: progress }); row = await thiefRow(uid); }
          if (progress >= need) {
            await thiefWin(uid, row, c);
            row = await thiefRow(uid);
          } else {
            return { ...base, phase: 'active', progress, needed: need, remainingSeconds: Math.ceil((endMs - nowMs) / 1000), strikeAt: new Date(endMs).toISOString(), balance: await balance() };
          }
        } else {
          // Window over: resolve on the SEEN count, so an episode finished
          // after the deadline cannot buy the shield. Win first, then strike.
          if (row.seenCount >= need) await thiefWin(uid, row, c); else await thiefMiss(uid, row, c);
          row = await thiefRow(uid);
        }
      }
      switch (row.state) {
        case 'won': return { ...base, phase: 'protectedWin', amount: row.amount, needed: c.episodesNeeded, balance: await balance() };
        case 'robbed': return { ...base, phase: 'robbed', amount: row.amount, needed: c.episodesNeeded, refundAmount: row.refundCoins, refundDay: row.refundDay || '', balance: await balance() };
        case 'spared': return { ...base, phase: 'spared', amount: row.amount, needed: c.episodesNeeded, balance: await balance() };
        default: return { ...base, phase: 'none', progress: 0, needed: c.episodesNeeded, balance: await balance() };
      }
    });
  };
  // The door the client calls on open, on resume and when the card shows. The
  // machine above resolves lazily on read, so this one call IS the settle: it
  // rolls the day, arms or drops the quest, opens the window, pays a win,
  // strikes a miss, and answers the state with the account balance it just
  // wrote. Without this route the machine was unreachable - the client ran its
  // own copy over a device-local ledger, so a win or a theft moved coins the
  // account never saw.
  //
  // POST, not GET: the call can move coins, and a route that pays must not be
  // something a crawler or a prefetch can fire.
  if (req.method === 'POST' && p === '/thief/state') {
    const st = await thiefEvaluate(user.id);
    const rows = await all('SELECT dayKey, outcome, coins, refund, balanceAfter FROM thief_log WHERE userId=? ORDER BY createdAt DESC LIMIT 14', user.id);
    return ok(res, {
      ...st,
      history: rows.map((r) => ({ day: r.dayKey, outcome: r.outcome, coins: r.coins, refund: r.refund, balanceAfter: r.balanceAfter })),
    });
  }
  // ---------- COMMENTS + RATINGS ----------
  if (req.method === 'GET' && (m = /^\/series\/([^/]+)\/comments$/.exec(p))) {
    const s = await get('SELECT id FROM series WHERE id=? OR slug=?', decodeURIComponent(m[1]), decodeURIComponent(m[1]));
    if (!s) return err(res, 404, 'NOT_FOUND', 'Series not found');
    const items = (await all('SELECT c.id, c.body, c.createdAt, c.userId, u.name FROM series_comments c LEFT JOIN users u ON u.id=c.userId WHERE c.seriesId=? ORDER BY c.createdAt DESC LIMIT 100', s.id))
      .map((c) => ({ id: c.id, body: c.body, createdAt: c.createdAt, userName: c.name || 'Viewer', mine: !!user && c.userId === user.id }));
    return ok(res, { items });
  }
  if (req.method === 'POST' && (m = /^\/series\/([^/]+)\/comments$/.exec(p))) {
    const s = await get('SELECT id FROM series WHERE id=? OR slug=?', decodeURIComponent(m[1]), decodeURIComponent(m[1]));
    if (!s) return err(res, 404, 'NOT_FOUND', 'Series not found');
    const text = typeof body.body === 'string' ? body.body.trim() : '';
    if (text.length < 1 || text.length > 500) return err(res, 400, 'VALIDATION', 'Comment must be 1-500 characters');
    const recent = await get("SELECT COUNT(*) n FROM series_comments WHERE userId=? AND createdAt > ?", user.id, new Date(Date.now() - 60000).toISOString());
    if (recent && recent.n >= 5) return err(res, 429, 'RATE_LIMITED', 'Too many comments, try again in a minute');
    const id = await auth.uid();
    await run('INSERT INTO series_comments(id,seriesId,userId,body,createdAt) VALUES(?,?,?,?,?)', id, s.id, user.id, text, now());
    return ok(res, { success: true, comment: { id, body: text, createdAt: now(), userName: user.name || 'Viewer', mine: true } }, 201);
  }
  if (req.method === 'DELETE' && (m = /^\/comments\/([^/]+)$/.exec(p))) {
    const c = await get('SELECT * FROM series_comments WHERE id=?', decodeURIComponent(m[1]));
    if (!c || c.userId !== user.id) return err(res, 404, 'NOT_FOUND', 'Comment not found');
    await run('DELETE FROM series_comments WHERE id=?', c.id);
    return ok(res, { success: true });
  }
  if (req.method === 'POST' && (m = /^\/series\/([^/]+)\/rate$/.exec(p))) {
    const s = await get('SELECT id FROM series WHERE id=? OR slug=?', decodeURIComponent(m[1]), decodeURIComponent(m[1]));
    if (!s) return err(res, 404, 'NOT_FOUND', 'Series not found');
    const stars = body.stars;
    if (!Number.isInteger(stars) || stars < 1 || stars > 5) return err(res, 400, 'VALIDATION', 'stars must be an integer 1-5');
    await run('INSERT INTO series_ratings(userId,seriesId,stars,updatedAt) VALUES(?,?,?,?) ON DUPLICATE KEY UPDATE stars=VALUES(stars), updatedAt=VALUES(updatedAt)', user.id, s.id, stars, now());
    const agg = await get('SELECT AVG(stars) a, COUNT(*) n FROM series_ratings WHERE seriesId=?', s.id);
    const avg = Math.round(agg.a * 10) / 10;
    await run('UPDATE series SET ratingAvg=?, ratingCount=? WHERE id=?', avg, agg.n, s.id);
    return ok(res, { success: true, ratingAvg: avg, ratingCount: agg.n, myRating: stars });
  }
  if (req.method === 'GET' && (m = /^\/series\/([^/]+)\/my-rating$/.exec(p))) {
    const s = await get('SELECT id FROM series WHERE id=? OR slug=?', decodeURIComponent(m[1]), decodeURIComponent(m[1]));
    if (!s) return err(res, 404, 'NOT_FOUND', 'Series not found');
    const r = await get('SELECT stars FROM series_ratings WHERE userId=? AND seriesId=?', user.id, s.id);
    return ok(res, { myRating: r ? r.stars : 0 });
  }
  // ---------- SOCIAL ----------
  for (const [action, field, key] of [['like', 'liked', 'like'], ['favorite', 'favorite', 'add'], ['follow', 'following', 'follow']]) {
    if (req.method === 'POST' && (m = new RegExp(`^/series/([^/]+)/${action}$`).exec(p))) {
      const s = await get('SELECT * FROM series WHERE id=? OR slug=?', decodeURIComponent(m[1]), decodeURIComponent(m[1]));
      if (!s) return err(res, 404, 'NOT_FOUND', 'Series not found');
      // FIX-1 V6: strict boolean semantics — only a real JSON true/false
      // is accepted (the Flutter client always sends Dart bools for like /
      // add / follow). Previously `body[key] !== false` treated 0, null and
      // "false" as a LIKE. Anything else is a clean 400, state unchanged.
      if (body[key] !== true && body[key] !== false) return err(res, 400, 'VALIDATION', `${key} must be a boolean`);
      const want = body[key];
      // Only an actual state TRANSITION moves counters/mission progress —
      // previously every repeat like:true POST inflated likeCount and the
      // daily 'likes' mission counter.
      const prevRow = await get(`SELECT ${field} v FROM user_series WHERE userId=? AND seriesId=?`, user.id, s.id);
      const prev = !!(prevRow && prevRow.v);
      await run(`INSERT INTO user_series(userId,seriesId,${field}) VALUES(?,?,?) ON DUPLICATE KEY UPDATE ${field}=VALUES(${field})`, user.id, s.id, want ? 1 : 0);
      if (action === 'like' && want !== prev) { await run('UPDATE series SET likeCount=GREATEST(0,likeCount+?) WHERE id=?', want ? 1 : -1, s.id); if (want) await bumpDailyEvent(user.id, 'likes'); }
      const fresh = await get('SELECT * FROM series WHERE id=?', s.id);
      return ok(res, { success: true, likeCount: fresh.likeCount });
    }
  }
  // REPAIR (C1): the personal-library surfaces apply the SAME playability
  // filter as the public catalogue — a metadata-only series must not sit
  // in My List / History / Continue Watching as a permanently unplayable
  // entry. (It reappears automatically once a hosting step makes any of
  // its episodes playable; the underlying favourite/history rows are kept.)
  // Nuclear audit D-A15/D-A16: all three reads page now. total/limit/offset/
  // hasMore are new keys; `series` and `history` keep their shape and order, so
  // nothing the app reads today changes. Before this, history and continue cut
  // silently at the limit with no total, and ?offset= was ignored, so a user
  // past the first page could never reach the rest.
  if (req.method === 'GET' && p === '/me/library/my-list') {
    const mlOffset = pageOffset(q);
    const mlTotal = (await get(`SELECT COUNT(*) c FROM user_series u JOIN series sr ON sr.id=u.seriesId WHERE u.userId=? AND u.favorite=1 AND ${playableSqlFor('sr.id')} AND ${publishSql('sr')}`, user.id)).c;
    const mlRows = await all(`SELECT sr.* FROM user_series u JOIN series sr ON sr.id=u.seriesId WHERE u.userId=? AND u.favorite=1 AND ${playableSqlFor('sr.id')} AND ${publishSql('sr')} ORDER BY sr.sortOrder, sr.id LIMIT ? OFFSET ?`, user.id, limit, mlOffset);
    return ok(res, { series: await Promise.all(mlRows.map(seriesJson)), total: mlTotal, limit, offset: mlOffset, hasMore: mlOffset + mlRows.length < mlTotal });
  }
  const histJson = async h => { const s = await get('SELECT * FROM series WHERE id=?', h.seriesId); return s ? { series: await seriesJson(s), episodeId: h.episodeId, episodeNumber: h.episodeNumber, positionSeconds: h.positionSeconds, durationSeconds: h.durationSeconds, completed: !!h.completed, watchedAt: h.watchedAt } : null; };
  // D-A17 (owner ruling): history is a record of what happened, so it no longer
  // hides a series whose episodes have since been pulled; continue keeps the
  // playability filter, because a resume row for something that cannot play is a
  // dead end. total counts the rows that actually render (the series row still has
  // to exist for histJson to describe it).
  if (req.method === 'GET' && p === '/me/library/history') {
    const hOffset = pageOffset(q);
    const hWhere = 'w.userId=? AND EXISTS (SELECT 1 FROM series s WHERE s.id = w.seriesId)';
    const hTotal = (await get(`SELECT COUNT(*) c FROM watch_history w WHERE ${hWhere}`, user.id)).c;
    const hRows = (await Promise.all((await all(`SELECT w.* FROM watch_history w WHERE ${hWhere} ORDER BY w.watchedAt DESC LIMIT ? OFFSET ?`, user.id, limit, hOffset)).map(histJson))).filter(Boolean);
    return ok(res, { history: hRows, total: hTotal, limit, offset: hOffset, hasMore: hOffset + hRows.length < hTotal });
  }
  if (req.method === 'GET' && p === '/me/library/continue') {
    const cOffset = pageOffset(q);
    const cWhere = `w.userId=? AND w.completed=0 AND ${publishSql('s')} AND EXISTS (SELECT 1 FROM episodes pe WHERE pe.seriesId = w.seriesId AND ${EPISODE_MEDIA_SQL})`;
    const cFrom = `FROM watch_history w JOIN series s ON s.id=w.seriesId WHERE ${cWhere}`;
    const cTotal = (await get(`SELECT COUNT(*) c ${cFrom}`, user.id)).c;
    const cRows = (await Promise.all((await all(`SELECT w.* ${cFrom} ORDER BY w.watchedAt DESC LIMIT ? OFFSET ?`, user.id, limit, cOffset)).map(histJson))).filter(Boolean);
    return ok(res, { history: cRows, total: cTotal, limit, offset: cOffset, hasMore: cOffset + cRows.length < cTotal });
  }
  // Round 2 (S5): per-episode progress for ONE series — watched checkmarks +
  // per-episode resume positions in the player. Additive: watch_history
  // above keeps its one-row-per-series shape for Continue Watching.
  if (req.method === 'GET' && (m = /^\/me\/library\/history\/series\/([^/]+)$/.exec(p))) {
    const sid = decodeURIComponent(m[1]);
    const rows = await all('SELECT episodeId, episodeNumber, positionSeconds, durationSeconds, completed FROM episode_progress WHERE userId=? AND seriesId=? ORDER BY episodeNumber', user.id, sid);
    return ok(res, { episodes: rows.map((r) => ({ episodeId: r.episodeId, episodeNumber: r.episodeNumber, positionSeconds: r.positionSeconds, durationSeconds: r.durationSeconds, completed: !!r.completed })) });
  }
  if (req.method === 'DELETE' && p === '/me/library/history') {
    // Clear-all: the per-series shelf rows AND the per-episode progress
    // behind them, so cleared checkmarks/resume positions do not resurrect
    // inside the player.
    await run('DELETE FROM watch_history WHERE userId=?', user.id);
    await run('DELETE FROM episode_progress WHERE userId=?', user.id);
    return ok(res, { success: true });
  }
  if (req.method === 'DELETE' && (m = /^\/me\/library\/history\/([^/]+)$/.exec(p))) {
    // Per-item remove. Idempotent: removing an absent row is still success.
    const sid = decodeURIComponent(m[1]);
    await run('DELETE FROM watch_history WHERE userId=? AND seriesId=?', user.id, sid);
    await run('DELETE FROM episode_progress WHERE userId=? AND seriesId=?', user.id, sid);
    return ok(res, { success: true });
  }
  if (req.method === 'POST' && p === '/me/watch-history') {
    // FIX-1 V1: type-validate every body field BEFORE it is bound into a
    // query — node:sqlite throws TypeError binding arrays/objects, which
    // used to surface as a 500. Invalid types get a clean 400 VALIDATION.
    if (typeof body.seriesId !== 'string' || !body.seriesId) return err(res, 400, 'VALIDATION', 'seriesId is required and must be a string');
    if (body.episodeId !== undefined && body.episodeId !== null && (typeof body.episodeId !== 'string' || !body.episodeId))
      return err(res, 400, 'VALIDATION', 'episodeId must be a non-empty string');
    for (const f of ['episodeNumber', 'positionSeconds', 'durationSeconds']) {
      if (body[f] !== undefined && body[f] !== null && (typeof body[f] !== 'number' || !Number.isFinite(body[f])))
        return err(res, 400, 'VALIDATION', `${f} must be a number`);
    }
    // Watch accrual is SERVER-VERIFIED: the series/episode must exist and
    // belong together, positions are clamped to the episode's real stored
    // duration, and accrual uses a per-episode daily HIGH-WATER MARK — so
    // seek-back loops, episode-switch posts and invented durations/ids earn
    // nothing. (Previously the client-supplied durationSeconds and position
    // were trusted verbatim and a watch_event was recorded for ANY post.)
    // F6 adds the missing half: credited seconds are bounded by elapsed
    // server wall-clock time (see the accrual block below) — the high-water
    // mark alone still let one POST bank a whole episode instantly.
    const seriesRow = await get('SELECT * FROM series WHERE id=?', body.seriesId);
    if (!seriesRow) return err(res, 404, 'NOT_FOUND', 'Series not found');
    let ep = null;
    if (body.episodeId) {
      ep = await get('SELECT * FROM episodes WHERE id=?', body.episodeId);
      if (!ep || ep.seriesId !== body.seriesId) return err(res, 400, 'VALIDATION', 'episodeId does not belong to seriesId');
    }
    const epDur = ep ? (ep.durationSeconds || 0) : 0;
    const maxPos = epDur > 0 ? epDur : Math.max(0, body.durationSeconds || 0);
    const reported = Math.max(0, Math.min(body.positionSeconds || 0, maxPos));
    let delta = 0;
    if (ep) {
      // F6R: PER-USER WATCH-CREDIT BUDGET (repairs the C1-audit FAIL of
      // F6). F6 bounded credit per (episode, report): the allowance
      // chained off lastReportMs, which every POST rewrites, so the +15s
      // grace was re-earned on EVERY report (two rapid POSTs credited
      // 30s and crossed the watch_events threshold with zero watching),
      // and each episode carried its own playback anchor, so N episodes
      // reported "in parallel" multiplied the same wall-clock seconds
      // N-fold. The budget is now per USER per day, derived from the
      // day's watch_progress rows:
      //   allowance = floor(elapsed since the day's FIRST anchor)
      //             + WATCH_GRACE_SECONDS (once per user per day)
      //             - SUM(creditedSeconds over ALL episodes today)
      // Credited seconds can therefore never exceed server wall-clock
      // elapsed since the session's first anchor plus one bounded
      // grace, no matter how the reports are split across episodes or
      // POSTs. Deliberate trade-off: credit is 1x wall-clock, so a
      // 2x-speed viewer earns watch-time at the rate time actually
      // passed for them; position credit beyond elapsed time is
      // precisely the farm being closed. The high-water mark still
      // advances by the full reported delta, so seeking ahead banks
      // nothing and a skipped span can never be earned later.
      const WATCH_GRACE_SECONDS = 15;
      const nowMs = clock.nowMs();
      const hw = await get('SELECT * FROM watch_progress WHERE userId=? AND episodeId=? AND eventDate=?', user.id, ep.id, today());
      const prevMax = hw ? hw.maxPosition : 0;
      delta = Math.max(0, reported - prevMax);
      const agg = await get(`SELECT COALESCE(SUM(creditedSeconds),0) AS creditedTotal,
        MIN(NULLIF(CASE WHEN anchorMs>0 AND lastReportMs>0 THEN LEAST(anchorMs,lastReportMs) WHEN anchorMs>0 THEN anchorMs ELSE lastReportMs END, 0)) AS firstAnchorMs
        FROM watch_progress WHERE userId=? AND eventDate=?`, user.id, today());
      const creditedTotal = agg ? agg.creditedTotal || 0 : 0;
      const firstAnchorMs = agg && agg.firstAnchorMs ? agg.firstAnchorMs : nowMs;
      const elapsedSec = Math.max(0, (nowMs - firstAnchorMs) / 1000);
      const allowance = Math.max(0, Math.floor(elapsedSec) + WATCH_GRACE_SECONDS - creditedTotal);
      const credited = Math.min(delta, allowance);
      await run('INSERT INTO watch_progress(userId,episodeId,eventDate,maxPosition,lastReportMs,creditedSeconds) VALUES(?,?,?,?,?,?) ON DUPLICATE KEY UPDATE maxPosition=GREATEST(maxPosition, VALUES(maxPosition)), lastReportMs=VALUES(lastReportMs), creditedSeconds=creditedSeconds+VALUES(creditedSeconds)',
        user.id, ep.id, today(), reported, nowMs, credited);
      if (credited > 0) {
        await run('INSERT INTO watch_time_daily(userId,watchDate,seconds,blocksClaimed) VALUES(?,?,?,0) ON DUPLICATE KEY UPDATE seconds=seconds+VALUES(seconds)', user.id, today(), credited);
        // Chest/mission credit requires a genuinely watched slice of the
        // episode (>= 30 credited seconds today), not a touched episode —
        // previously any delta > 0 inserted the watch_event.
        const totalCredited = (hw ? hw.creditedSeconds || 0 : 0) + credited;
        if (totalCredited >= 30) await run('INSERT IGNORE INTO watch_events(userId,episodeId,eventDate) VALUES(?,?,?)', user.id, ep.id, today());
      }
    }
    if (body.completed && body.episodeId) {
      // +5 XP the first time this episode is completed today (per-episode
      // daily marker) — but ONLY on credited watch time. C2 LOW: the flag
      // alone is client-asserted, and six zero-watch POSTs with
      // completed:true banked +30 XP; coins were already immune because
      // they pay out of credited seconds only. The gate is the same
      // "genuinely watched" bar the watch_events insert above uses:
      // >= 30 credited seconds for this episode today (the accrual block
      // has already run, so watch_progress holds the post-credit state;
      // a zero-watch claim banks at most the one-off 15s grace and never
      // reaches the bar). The daily marker is bumped only when XP is
      // actually awarded, so an early fake completion cannot burn the
      // marker and deny a later genuine completion its XP.
      const wpRow = await get('SELECT creditedSeconds FROM watch_progress WHERE userId=? AND episodeId=? AND eventDate=?', user.id, body.episodeId, today());
      const creditedToday = wpRow ? wpRow.creditedSeconds || 0 : 0;
      if (creditedToday >= 30) {
        const marker = 'completed:' + body.episodeId;
        if (!(await dailyEventCount(user.id, marker))) { await bumpDailyEvent(user.id, marker); await awardXp(user.id, 5); }
      }
    }
    await run(`INSERT INTO watch_history(userId,seriesId,episodeId,episodeNumber,positionSeconds,durationSeconds,completed,watchedAt) VALUES(?,?,?,?,?,?,?,?)
      ON DUPLICATE KEY UPDATE episodeId=VALUES(episodeId), episodeNumber=VALUES(episodeNumber), positionSeconds=VALUES(positionSeconds), durationSeconds=VALUES(durationSeconds), completed=VALUES(completed), watchedAt=VALUES(watchedAt)`,
      user.id, body.seriesId, body.episodeId || null, body.episodeNumber || 1, reported, epDur || body.durationSeconds || 0, body.completed ? 1 : 0, now());
    if (ep) {
      // Round 2 (S5): per-episode progress alongside the per-series row.
      // Position follows the latest (clamped) report, like watch_history;
      // `completed` is STICKY (MAX) — a finished episode keeps its watched
      // checkmark even if a later progress post for it arrives without the
      // flag (the client ORs it, this is the server-side backstop).
      await run(`INSERT INTO episode_progress(userId,episodeId,seriesId,episodeNumber,positionSeconds,durationSeconds,completed,updatedAt) VALUES(?,?,?,?,?,?,?,?)
        ON DUPLICATE KEY UPDATE seriesId=VALUES(seriesId), episodeNumber=VALUES(episodeNumber), positionSeconds=VALUES(positionSeconds), durationSeconds=VALUES(durationSeconds), completed=GREATEST(completed, VALUES(completed)), updatedAt=VALUES(updatedAt)`,
        user.id, ep.id, body.seriesId, body.episodeNumber || ep.episodeNumber || 1, reported, epDur || body.durationSeconds || 0, body.completed ? 1 : 0, now());
    }
    return ok(res, { success: true });
  }
  if (req.method === 'POST' && p === '/content/share') {
    // Mission progress counts at most ONE share per series per day, and the
    // series must exist (previously a bare POST farmed the shares mission).
    // Nuclear audit: seriesId went straight into the bind, so an object in the
    // field reached SQLite and came back 500 INTERNAL ("Provided value cannot be
    // bound to SQLite parameter 1"). A client mistake is a 400 naming the field.
    const sid = typeof body.seriesId === 'string' || typeof body.seriesId === 'number' ? String(body.seriesId) : '';
    if (!sid) return err(res, 400, 'VALIDATION', 'A valid seriesId is required');
    if (!(await get('SELECT 1 x FROM series WHERE id=? OR slug=?', sid, sid))) return err(res, 400, 'VALIDATION', 'A valid seriesId is required');
    const srow = await get('SELECT id FROM series WHERE id=? OR slug=?', sid, sid);
    const ins = await run('INSERT IGNORE INTO share_events(userId,seriesId,eventDate) VALUES(?,?,?)', user.id, srow.id, today());
    if (ins.affectedRows > 0) await bumpDailyEvent(user.id, 'shares');
    return ok(res, { success: true });
  }
  if (req.method === 'POST' && p === '/content/view') {
    // Nuclear audit: same bind hazard as /content/share — an object in id or type
    // reached SQLite. Only a real string id is accepted, and only the two known types.
    if (body.type !== 'series' && body.type !== 'episode') return err(res, 400, 'VALIDATION', 'type must be series or episode');
    if (typeof body.id !== 'string' && typeof body.id !== 'number') return err(res, 400, 'VALIDATION', 'id is required');
    const viewId = String(body.id);
    if (body.type === 'series') await run('UPDATE series SET viewCount=viewCount+1 WHERE id=?', viewId);
    if (body.type === 'episode') await run('UPDATE episodes SET viewCount=viewCount+1 WHERE id=?', viewId);
    return ok(res, { success: true });
  }
  // ---------- COINS / REWARDS ----------
  if (req.method === 'GET' && p === '/me/coins') return ok(res, { balance: user.coinBalance });
  if (req.method === 'GET' && p === '/rewards') return ok(res, await rewardsState(user));
  if (req.method === 'POST' && p === '/rewards/checkin') {
    if (await get('SELECT 1 x FROM checkins WHERE userId=? AND claimDate=?', user.id, today())) return ok(res, { success: false, coins: 0 });
    // The ladder day follows the streak WITH the 1-day grace (see
    // streakStatus): missing exactly one day pauses the ladder, missing
    // 2+ restarts it at Day 1 instead of advancing on lifetime count.
    const streakBefore = await streakBeforeToday(user.id);
    const dayIndex = (streakBefore % 7) + 1;
    // Payout: round((base + (level-1)*levelBonus + min(streak, streakCap)*streakBonus) * eventMultiplier)
    const level = levelFromXp(user.xp || 0);
    const coins = Math.round((sCheckin()[dayIndex - 1]
      + (level - 1) * settings.getSetting('checkin_level_bonus')
      + Math.min(streakBefore, settings.getSetting('checkin_streak_cap')) * settings.getSetting('checkin_streak_bonus')) * (await eventMultiplier()));
    // The pre-check above cannot hold under parallel requests: the insert is the
    // only real lock, and checkins is PRIMARY KEY (userId, claimDate). A losing
    // request used to surface the duplicate-key error as a 500, so a user
    // double-tapping the button saw a failed check-in. The duplicate is the
    // normal "already claimed today" answer, so it returns that shape instead.
    try {
      await tx(async q => {
        await q.run('INSERT INTO checkins(userId,claimDate,dayIndex,coins,createdAt) VALUES(?,?,?,?,?)', user.id, today(), dayIndex, coins, now());
        await grantCoins(user.id, coins, 'checkin', String(dayIndex));
        await bumpDailyEvent(user.id, 'checkin');
        await awardXp(user.id, 10);
      });
    } catch (e) {
      const msg = String((e && (e.code || e.errno || e.message)) || '');
      const dup = /ER_DUP_ENTRY|1062|UNIQUE|PRIMARY|Duplicate entry/i.test(msg);
      const deadlock = /ER_LOCK_DEADLOCK|1213|ER_LOCK_WAIT_TIMEOUT|1205/i.test(msg);
      if (dup) return ok(res, { success: false, coins: 0 });
      if (deadlock) return err(res, 409, 'CHECKIN_BUSY', 'Another check-in is being saved; try again.');
      throw e;
    }
    return ok(res, { success: true, coins });
  }
  // ---------- PHASE 2: WHEEL / CHESTS / WATCH-TIME / MISSIONS ----------
  // The wheel gives a free allowance per day (wheel_free_spins_per_day) and,
  // when the owner turns it on, paid extra spins past that allowance in COINS
  // only: no money, no currency, no store path anywhere behind this route.
  // wheel_paid_spins_per_day caps the paid spins per day and is 0 by default,
  // so the shipped behaviour is exactly what it was: the fourth call is
  // refused, never sold. The door exists because the dashboard offers both
  // knobs and a field that saves and is never read is the defect; it is shut
  // by default because the owner's rule is a free allowance and nothing sold
  // behind it unless he raises the field himself.
  if (req.method === 'POST' && p === '/rewards/wheel/spin') {
    if (!settings.getSetting('wheel_enabled')) return err(res, 403, 'FEATURE_DISABLED', 'The reward wheel is disabled');
    const freePerDay = settings.getSetting('wheel_free_spins_per_day');
    const extraCost = settings.getSetting('wheel_extra_spin_cost');
    const paidPerDay = settings.getSetting('wheel_paid_spins_per_day');
    const row = await get('SELECT * FROM wheel_spins WHERE userId=? AND spinDate=?', user.id, today());
    const freeUsed = row ? row.freeUsed : 0;
    const paidUsed = row ? (row.paidUsed || 0) : 0;
    const balanceNow = (await get('SELECT coinBalance FROM users WHERE id=?', user.id)).coinBalance;
    // Past the free allowance the paid door decides, and every way it can stay
    // shut is a refusal the app can show: off (0), used up for today, not
    // priced, or short of coins. Nothing is charged on any of them.
    let paid = false;
    if (freeUsed >= freePerDay) {
      if (!(paidPerDay > 0)) return err(res, 429, 'DAILY_LIMIT_REACHED', 'No spins left today');
      if (paidUsed >= paidPerDay) return err(res, 429, 'DAILY_LIMIT_REACHED', 'No spins left today');
      if (!(extraCost > 0)) return err(res, 403, 'PAID_SPIN_NOT_PRICED', 'Extra spins are not priced');
      if (balanceNow < extraCost) return err(res, 402, 'INSUFFICIENT_COINS', `You need ${extraCost - balanceNow} more coins for an extra spin`);
      paid = true;
    }
    const segments = settings.getSetting('wheel_segments');
    const weights = settings.getSetting('wheel_weights');
    let segmentIndex = 0;
    if (Array.isArray(weights) && weights.length === segments.length && weights.reduce((a, b) => a + b, 0) > 0) {
      let r = Math.random() * weights.reduce((a, b) => a + b, 0);
      for (let i = 0; i < weights.length; i++) { r -= weights[i]; if (r < 0) { segmentIndex = i; break; } segmentIndex = i; }
    } else segmentIndex = Math.floor(Math.random() * segments.length);
    // F6: payouts use a CLAMPED multiplier — min(active event multiplier,
    // wheel_max_payout_multiplier) — so no admin event can inflate the wheel.
    const payoutMult = Math.min(await eventMultiplier(), settings.getSetting('wheel_max_payout_multiplier'));
    const coins = Math.round((segments[segmentIndex] || 0) * payoutMult);
    // The spin is consumed now; the prize is HELD, not paid. The wheel settles
    // it when it stops on the segment (POST /rewards/wheel/settle), so the
    // balance does not move while the wheel is still turning.
    const balance = await tx(async q => {
      if (paid) {
        // The debit and the held prize are one record in one transaction: a
        // paid spin that never settles cannot cost the coins without also
        // holding the prize it bought, and a debit that fails rolls the whole
        // spin back so the coins stay put.
        const debit = await q.run('UPDATE users SET coinBalance=coinBalance-? WHERE id=? AND coinBalance>=?', extraCost, user.id, extraCost);
        if (!debit || debit.affectedRows !== 1) throw new Error('WHEEL_DEBIT_FAILED');
        const afterDebit = (await q.get('SELECT coinBalance FROM users WHERE id=?', user.id)).coinBalance;
        await q.run('INSERT INTO coin_transactions(id,userId,amount,type,refId,balanceAfter,createdAt) VALUES(?,?,?,?,?,?,?)',
          await auth.uid(), user.id, -extraCost, 'wheel_spin', 'extra_spin', afterDebit, now());
        await q.run('INSERT INTO wheel_spins(userId,spinDate,freeUsed,totalSpins,paidUsed,pendingCoins) VALUES(?,?,0,1,1,?) ON DUPLICATE KEY UPDATE totalSpins=totalSpins+1, paidUsed=paidUsed+1, pendingCoins=pendingCoins+?',
          user.id, today(), coins, coins);
        await awardXp(user.id, 2);
        return afterDebit;
      }
      await q.run('INSERT INTO wheel_spins(userId,spinDate,freeUsed,totalSpins,pendingCoins) VALUES(?,?,1,1,?) ON DUPLICATE KEY UPDATE freeUsed=freeUsed+1, totalSpins=totalSpins+1, pendingCoins=pendingCoins+?',
        user.id, today(), coins, coins);
      await awardXp(user.id, 2);
      return (await q.get('SELECT coinBalance FROM users WHERE id=?', user.id)).coinBalance;
    });
    const after = await get('SELECT * FROM wheel_spins WHERE userId=? AND spinDate=?', user.id, today());
    return ok(res, { success: true, segmentIndex, coins, balance, paid, extraSpinCost: extraCost,
      spinsLeft: Math.max(0, freePerDay - (after ? after.freeUsed : 0)),
      paidSpinsLeft: paidPerDay > 0 ? Math.max(0, paidPerDay - (after ? (after.paidUsed || 0) : 0)) : 0 });
  }
  if (req.method === 'POST' && p === '/rewards/wheel/settle') {
    const row = await get('SELECT * FROM wheel_spins WHERE userId=? AND spinDate=?', user.id, today());
    const pending = row ? (row.pendingCoins || 0) : 0;
    if (pending <= 0) return ok(res, { success: true, coins: 0, balance: user.coinBalance });
    const balance = await tx(async q => {
      // Nuclear audit: the pending read above happens outside the transaction, so two
      // settles racing (a second process, or a future async handler) could both see the
      // same pending and both pay it. The claim is now the UPDATE itself: whoever clears
      // pendingCoins from >0 to 0 is the only one that pays.
      const claimed = await q.run('UPDATE wheel_spins SET pendingCoins=0 WHERE userId=? AND spinDate=? AND pendingCoins>0', user.id, today());
      if (!claimed || !claimed.affectedRows) return (await q.get('SELECT coinBalance c FROM users WHERE id=?', user.id)).c;
      return await grantCoins(user.id, pending, 'wheel', 'settle');
    });
    return ok(res, { success: true, coins: pending, balance });
  }
  if (req.method === 'POST' && (m = /^\/rewards\/chests\/([^/]+)\/claim$/.exec(p))) {
    if (!settings.getSetting('chests_enabled')) return err(res, 403, 'FEATURE_DISABLED', 'Watch chests are disabled');
    const cm = /^chest_(\d+)$/.exec(decodeURIComponent(m[1]));
    const milestone = cm ? settings.getSetting('chest_milestones').find((ms) => ms.threshold === parseInt(cm[1], 10)) : null;
    if (!milestone) return err(res, 404, 'NOT_FOUND', 'Chest not found');
    const distinctToday = (await get('SELECT COUNT(DISTINCT episodeId) c FROM watch_events WHERE userId=? AND eventDate=?', user.id, today())).c;
    if (distinctToday < milestone.threshold) return err(res, 403, 'CHEST_LOCKED', `Watch ${milestone.threshold} episodes today to unlock this chest`);
    if (await get('SELECT 1 x FROM chest_claims WHERE userId=? AND chestDate=? AND threshold=?', user.id, today(), milestone.threshold))
      return err(res, 409, 'ALREADY_CLAIMED', 'Chest already claimed today');
    // Chests pay the FIXED milestone coins — no event multiplier (by design).
    // Nuclear audit: the check above is a read before the write, so two processes racing
    // would both pass it and the loser would hit the primary key and 500. The claim row is
    // the gate: whoever inserts it pays, and the loser gets the same 409 as a repeat claim.
    let balance = null;
    try {
      balance = await tx(async q => {
        await q.run('INSERT INTO chest_claims(userId,chestDate,threshold,coins,claimedAt) VALUES(?,?,?,?,?)', user.id, today(), milestone.threshold, milestone.coins, now());
        const b = await grantCoins(user.id, milestone.coins, 'chest', 'chest_' + milestone.threshold);
        await awardXp(user.id, 5);
        return b;
      });
    } catch (e) {
      if (/UNIQUE|PRIMARY/i.test(String(e && e.message))) return err(res, 409, 'ALREADY_CLAIMED', 'Chest already claimed today');
      throw e;
    }
    return ok(res, { success: true, coins: milestone.coins, balance });
  }
  if (req.method === 'POST' && p === '/rewards/watch-time/claim') {
    if (!settings.getSetting('watch_time_enabled')) return err(res, 403, 'FEATURE_DISABLED', 'Watch-time rewards are disabled');
    const wt = await watchTimeState(user.id);
    // claimableCoins is already multiplier-applied AND clamped to the daily
    // cap on actual coins paid (see watchTimeState) — pay exactly that.
    // Mirrors /rewards/ad cap semantics: nothing claimable -> 200 {success:false, coins:0}.
    if (wt.claimableCoins <= 0) return ok(res, { success: false, coins: 0, balance: user.coinBalance });
    const coins = wt.claimableCoins;
    // The state read above is a snapshot, so ten parallel claims all saw the same
    // unclaimed block and every one of them paid it. The claim is now decided by
    // a conditional UPDATE: blocksClaimed only moves forward if it is still
    // behind what has been watched, so exactly one request can advance it and
    // the rest are told there is nothing to claim instead of being paid again.
    const claimed = await tx(async q => {
      const upd = await q.run('UPDATE watch_time_daily SET blocksClaimed=?, paidCoins=paidCoins+? WHERE userId=? AND watchDate=? AND IFNULL(blocksClaimed,0)<?', wt.totalBlocks, coins, user.id, today(), wt.totalBlocks);
      const affected = Number((upd && (upd.affectedRows !== undefined ? upd.affectedRows : upd.changes)) || 0);
      if (!affected) return null;
      return await grantCoins(user.id, coins, 'watch_time', null);
    });
    if (claimed === null) {
      const fresh = await get('SELECT coinBalance FROM users WHERE id=?', user.id);
      return ok(res, { success: false, coins: 0, balance: fresh ? fresh.coinBalance : user.coinBalance });
    }
    return ok(res, { success: true, coins, balance: claimed });
  }
  if (req.method === 'POST' && (m = /^\/rewards\/missions\/([^/]+)\/claim$/.exec(p))) {
    if (!settings.getSetting('missions_enabled')) return err(res, 403, 'FEATURE_DISABLED', 'Daily missions are disabled');
    const mission = await get('SELECT * FROM missions WHERE slug=?', decodeURIComponent(m[1]));
    if (!mission || mission.active === 0) return err(res, 404, 'NOT_FOUND', 'Mission not found');
    if ((await missionProgress(user.id, mission)) < mission.target) return err(res, 403, 'MISSION_INCOMPLETE', 'Mission target not reached yet');
    if (await get('SELECT 1 x FROM mission_claims WHERE userId=? AND slug=? AND claimDate=?', user.id, mission.slug, today()))
      return err(res, 409, 'ALREADY_CLAIMED', 'Mission already claimed today');
    const balance = await tx(async q => {
      await q.run('INSERT INTO mission_claims(userId,slug,claimDate) VALUES(?,?,?)', user.id, mission.slug, today());
      const b = await grantCoins(user.id, mission.coins, 'mission', mission.slug); // no event multiplier on missions
      await awardXp(user.id, 10);
      return b;
    });
    return ok(res, { success: true, coins: mission.coins, balance });
  }
  if (req.method === 'POST' && p === '/rewards/ad/session') {
    // F6: issue the single-use session token for the NEXT ad claim slot.
    // The client requests this when the ad starts and presents the token
    // to POST /rewards/ad when the ad completes (see verifyAdToken).
    // F6R: the token embeds its issued-at instant and the claim enforces
    // a minimum ad dwell (ad_min_watch_seconds), so an instant
    // session->claim round trip (a script, not an ad) earns nothing.
    if (!settings.getSetting('ads_enabled')) return ok(res, { success: false, reason: 'ADS_DISABLED', message: 'Rewarded ads are turned off.' });
    // A computed reward of zero means rewarded ads are off in effect, so no ad is
    // offered and no daily slot is touched. Paying 0 coins for a watched ad, and
    // burning the user's daily allowance to do it, is worse than refusing.
    if (!(sAdAmount() > 0)) return ok(res, { success: false, reason: 'AD_REWARD_DISABLED', message: 'Rewarded ads pay nothing right now, so there is no ad to offer.' });
    const row = await get('SELECT * FROM ad_rewards WHERE userId=? AND claimDate=?', user.id, today());
    const count = row ? row.count : 0;
    if (count >= sAdCap()) return ok(res, { success: false, reason: 'AD_DAILY_CAP', message: 'That is every rewarded ad for today. Come back tomorrow.' });
    // F6R: fail closed when no real HMAC secret is configured (see
    // adTokenSecret) — never mint forgeable tokens.
    if (!adTokenSecret()) return err(res, 503, 'AD_NOT_CONFIGURED', 'Rewarded ads are not configured on this server');
    const slot = count + 1;
    const iat = Math.floor(clock.nowMs() / 1000);
    const exp = iat + settings.getSetting('ad_token_ttl_seconds');
    return ok(res, { success: true, adToken: adToken(user.id, today(), slot, iat, exp), expiresAt: exp });
  }
  if (req.method === 'POST' && p === '/rewards/ad') {
    if (!settings.getSetting('ads_enabled')) return ok(res, { success: false, coins: 0, reason: 'ADS_DISABLED', message: 'Rewarded ads are turned off.' });
    const amount = sAdAmount(); // one value: hero ads.rewardedCoins when set (the field the dashboard shows and the app reads), ad_reward_amount only as the fallback. See sAdAmount() at the top of this file.
    // Zero reward is a refusal, not a 0-coin payout: nothing is credited, the token
    // is not spent and the daily slot is not consumed. Checked before the token so a
    // token minted while the reward was still set cannot be cashed after it drops to 0.
    if (!(amount > 0)) return ok(res, { success: false, coins: 0, reason: 'AD_REWARD_DISABLED', message: 'Rewarded ads pay nothing right now, so this claim was not counted.' });
    const row = await get('SELECT * FROM ad_rewards WHERE userId=? AND claimDate=?', user.id, today());
    const count = row ? row.count : 0;
    if (count >= sAdCap()) return ok(res, { success: false, coins: 0, reason: 'AD_DAILY_CAP', message: 'That is every rewarded ad for today. Come back tomorrow.' }); // no row yet = 0 claims: a cap of 0 must block the FIRST claim too
    // F6: a bare POST no longer pays. The claim must carry the single-use
    // session token issued for exactly this claim slot — replayed,
    // out-of-order, expired or foreign tokens are rejected.
    if (!adTokenSecret()) return err(res, 503, 'AD_NOT_CONFIGURED', 'Rewarded ads are not configured on this server');
    const tok = verifyAdToken(body && body.adToken, user.id);
    if (!tok || tok.slot !== count + 1) return err(res, 403, 'AD_TOKEN_INVALID', 'A valid ad session token is required');
    // F6R: plausible ad-start state — the token must have aged at least
    // ad_min_watch_seconds since the session was issued (the moment the
    // ad supposedly started). A younger token means no rewarded ad can
    // have played to completion; reject instead of paying.
    const adAgeSec = Math.floor(clock.nowMs() / 1000) - tok.iat;
    if (adAgeSec < settings.getSetting('ad_min_watch_seconds')) return err(res, 403, 'AD_TOO_FAST', 'This ad session is too young to claim');
    // Nuclear audit: the cap was a count read before the write, so two claims racing in
    // two processes could both pass it and both pay. The increment is now conditional on
    // the count we read, and only the claim that actually advanced the row pays.
    let paid = 0;
    await tx(async q => {
      const adv = await q.run('INSERT INTO ad_rewards(userId,claimDate,count) VALUES(?,?,1) ON DUPLICATE KEY UPDATE count=IF(count=?, count+1, count)', user.id, today(), count);
      if (adv && adv.affectedRows) { await grantCoins(user.id, amount, 'ad_reward', null); paid = amount; }
    });
    if (!paid) return ok(res, { success: false, coins: 0 });
    return ok(res, { success: true, coins: amount });
  }
  // Evidence a task was actually attempted, written by the app when it does
  // the thing (opens the store listing, switches notifications on). Only the
  // tasks whose condition has no other server-side trace are accepted here;
  // invite_friend reads share_events, connect_email reads the account, and the
  // milestones read counted progress, so none of them can be bought this way.
  if (req.method === 'POST' && (m = /^\/rewards\/tasks\/([^/]+)\/evidence$/.exec(p))) {
    const slug = decodeURIComponent(m[1]);
    const EVIDENCE_TASKS = ['rate_app', 'enable_notifications'];
    if (!EVIDENCE_TASKS.includes(slug)) return err(res, 400, 'VALIDATION', 'This task has no evidence endpoint');
    const t = await get('SELECT * FROM reward_tasks WHERE slug=?', slug);
    if (!t || t.active === 0) return err(res, 404, 'NOT_FOUND', 'Task not found');
    // Kept so a build that still reports the store listing or the notification toggle
    // does not error. It no longer gates anything: the evidence row is the client's word,
    // and the claim now depends on reward_honor_tasks instead.
    await run('INSERT IGNORE INTO reward_task_evidence(userId,slug,createdAt) VALUES(?,?,?)', user.id, slug, now());
    return ok(res, { success: true, slug });
  }
  if (req.method === 'POST' && (m = /^\/rewards\/tasks\/([^/]+)\/complete$/.exec(p))) {
    const t = await get('SELECT * FROM reward_tasks WHERE slug=?', decodeURIComponent(m[1]));
    if (!t || t.active === 0) return err(res, 404, 'NOT_FOUND', 'Task not found');
    if (await get('SELECT 1 x FROM user_reward_tasks WHERE userId=? AND slug=?', user.id, t.slug)) return ok(res, { success: false, coins: 0 });
    // The condition gates the payout, not the button. It is evaluated here,
    // from the server's own state, so a client that calls this endpoint
    // directly gets the same refusal the screen shows.
    const cond = await taskCondition(user, t);
    if (!cond.met) return err(res, 403, cond.code, cond.message);
    await tx(async q => {
      await q.run('INSERT INTO user_reward_tasks(userId,slug,completedAt) VALUES(?,?,?)', user.id, t.slug, now());
      await grantCoins(user.id, t.coins, 'reward_task', t.slug);
      await awardXp(user.id, 5);
    });
    return ok(res, { success: true, coins: t.coins });
  }
  // ---------- NOTIFICATIONS ----------
  if (req.method === 'GET' && p === '/notifications') {
    // Nuclear audit: this ignored ?limit entirely and hard-stopped at 100 with no cursor,
    // so a user with more than 100 notifications could never reach the older ones and a
    // client asking for 5 got 100. It now honours limit (default 100, clamped 1..200),
    // pages with a cursor, and counts unread over the whole table rather than the page.
    const lim = Math.min(200, Math.max(1, parseInt(q.get('limit'), 10) || 100));
    let off = 0;
    const cur = q.get('cursor');
    if (cur) { const n = parseInt(Buffer.from(cur, 'base64url').toString('utf8'), 10); if (Number.isFinite(n) && n > 0) off = n; }
    const rows = await all('SELECT * FROM notifications WHERE userId=? ORDER BY createdAt DESC, id DESC LIMIT ? OFFSET ?', user.id, lim + 1, off);
    const more = rows.length > lim;
    const items = rows.slice(0, lim)
      .map((n) => ({ id: n.id, userId: n.userId, type: n.type, title: n.title, body: n.body, imageUrl: n.imageUrl, payload: n.payload ? JSON.parse(n.payload) : null, readAt: n.readAt, createdAt: n.createdAt }));
    const unread = (await get('SELECT COUNT(*) c FROM notifications WHERE userId=? AND readAt IS NULL', user.id)).c;
    return ok(res, { items, unread, nextCursor: more ? Buffer.from(String(off + lim)).toString('base64url') : null });
  }
  if (req.method === 'POST' && p === '/notifications/read') {
    // FIX-1 V1: ids, when present, must be an array of strings — a mixed
    // array like [1, null, {}, []] used to throw TypeError on binding and
    // 500. (Absent ids keeps the mark-all-read behaviour.)
    if (body.ids !== undefined && (!Array.isArray(body.ids) || body.ids.some((id) => typeof id !== 'string')))
      return err(res, 400, 'VALIDATION', 'ids must be an array of strings');
    if (Array.isArray(body.ids) && body.ids.length) for (const id of body.ids) {
      await run('UPDATE notifications SET readAt=? WHERE id=? AND userId=?', now(), id, user.id);
    } else
      await run('UPDATE notifications SET readAt=? WHERE userId=? AND readAt IS NULL', now(), user.id);
    return ok(res, { success: true });
  }
  // WS0: feature modules (src/features/*/routes.js) get the paths the legacy
  // chain above did not claim. This runs last on purpose: a feature can add
  // routes but can never shadow or change an existing one.
  if (await extensions.dispatch('app', { req, res, url, body, path: p, method: req.method })) return;
  return err(res, 404, 'NOT_FOUND', `No route ${req.method} ${p}`);
}
/** Validate an admin-supplied integer field: returns the int, or null (invalid). */
function adminInt(v, min, max) { const n = Number(v); return Number.isInteger(n) && n >= min && n <= max ? n : null; }
/** Normalize the numeric fields of a missions/reward-tasks body in place; returns an error string or null. */
function normalizeEconomyNumbers(body) {
  for (const [f, min, max] of [['target', 1, 100000], ['coins', 0, 1000000], ['sortOrder', -100000, 100000]]) {
    if (body[f] !== undefined) {
      const n = adminInt(body[f], min, max);
      if (n === null) return `${f} must be an integer between ${min} and ${max}`;
      body[f] = n;
    }
  }
  return null;
}

// ---------- ADMIN ----------
/** Constant-time admin token comparison (plain !== leaks length/timing). */
function adminTokenMatches(provided) {
  const a = Buffer.from(String(provided || ''), 'utf8');
  const b = Buffer.from(ADMIN_TOKEN, 'utf8');
  if (a.length !== b.length) return false;
  return crypto.timingSafeEqual(a, b);
}
// ---------- admin write-surface guard (nuclear audit D-A1..A5) ----------
// Every admin write binds body values straight into a column, and two kinds of
// value used to get through. One no column can store: an object or an array,
// which SQLite refuses with "Provided value cannot be bound to SQLite parameter
// N" (a 500 INTERNAL on an INSERT, and on an UPDATE a silently matching-no-rows
// 200, because node:sqlite reads the object as a named-parameter bag and leaves
// the positional parameters unbound). The other is a wrong-typed scalar in a
// numeric column, which SQLite's dynamic typing stores as text and the app then
// renders: totalEpisodes:"abc", ratingAvg:"zzz", sortOrder:"abc".
// Both are client mistakes, so both answer 400 VALIDATION naming the field and
// the value it got. One guard here covers every write route below it, including
// the crud() helper, so a new endpoint cannot reintroduce the class.
// A numeric string is coerced only where the meaning is unchanged ("42" -> 42);
// anything that would change what the value means is refused instead.
// 'cues' is here because the subtitle editor saves the whole cue list in one
// request (POST /admin/episodes/:id/subtitles/:lang/cues) and the guard below
// refused it as "must be a single value" - so every save from the editor
// answered 400 and the panel could not edit a line. It is an array of cue
// objects that is turned into WebVTT by captions.cleanEditorCues and never
// reaches a column as an object, which is the class this set exists to stop.
const ADMIN_JSON_FIELDS = new Set(['targets', 'dubs', 'blurSegments', 'qualityUrls', 'files', 'items', 'seriesIds', 'series', 'tags', 'dubLanguages', 'sourceLinks', 'cues']);
const ADMIN_NUM_FIELDS = new Set(['releaseYear', 'totalEpisodes', 'totalSeasons', 'viewCount', 'likeCount', 'ratingCount', 'ratingAvg', 'rankScore', 'sortOrder', 'srtSubtitleCount', 'episodeNumber', 'durationSeconds', 'coinCost', 'seasonNumber', 'rewardCoins', 'targetCount', 'rewardAmount', 'xpReward', 'amount', 'amountCents', 'price', 'coins', 'dailyLimit', 'streakDays', 'upToPct', 'priority', 'weight', 'position', 'quantity', 'everyN', 'skipSeconds', 'atSeconds', 'repeatSeconds', 'maxPerDay', 'multiplier']);
const ADMIN_INT_FIELDS = new Set(['releaseYear', 'totalEpisodes', 'totalSeasons', 'viewCount', 'likeCount', 'ratingCount', 'sortOrder', 'srtSubtitleCount', 'episodeNumber', 'durationSeconds', 'coinCost', 'seasonNumber', 'rewardCoins', 'targetCount', 'rewardAmount', 'xpReward', 'amount', 'amountCents', 'coins', 'dailyLimit', 'streakDays', 'priority', 'weight', 'position', 'quantity', 'everyN', 'skipSeconds', 'atSeconds', 'repeatSeconds', 'maxPerDay']);
function adminGuardBody(body) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) return null;
  for (const [k, v] of Object.entries(body)) {
    if (v === undefined || v === null) continue;
    const t = typeof v;
    if (t === 'boolean') { body[k] = v ? 1 : 0; continue; }
    if (t === 'function' || t === 'symbol' || t === 'bigint') return `${k} is not a value a column can store`;
    if (t === 'object') { if (!ADMIN_JSON_FIELDS.has(k)) return `${k} must be a single value, not an object or array`; continue; }
    if (ADMIN_NUM_FIELDS.has(k)) {
      if (t === 'string' && v.trim() === '') return `${k} must be a number, got an empty value`;
      const n = typeof v === 'number' ? v : Number(String(v).trim());
      if (!Number.isFinite(n)) return `${k} must be a number, got ${JSON.stringify(v)}`;
      if (ADMIN_INT_FIELDS.has(k) && !Number.isInteger(n)) return `${k} must be a whole number, got ${JSON.stringify(v)}`;
      body[k] = n;
    }
  }
  return null;
}
async function adminHandle(req, res, url, body) {
  // WS1: a staff session replaces the shared token; the token stays accepted only
  // while the transition switch allows it (features/staff/session.js).
  if (!(await require('./features/staff/session').authorizeAdminRequest(req, url))) return err(res, 401, 'UNAUTHORIZED', 'Invalid X-Admin-Token');
  const p = url.pathname.replace(/^\/api\/v1\/admin/, ''); let m;
  // Settings and wiring are key/value bags rather than table rows: each key is a
  // setting name and its value is whatever that setting stores (an array of
  // check-in amounts, a boolean flag, a nested hero config), and each one
  // validates its own type further down. The column guard does not apply there.
  if (!/^\/(settings|wiring)(\/|$)/.test(p)) {
    const badValue = adminGuardBody(body);
    if (badValue) return err(res, 400, 'VALIDATION', badValue);
  }
  // What the app receives: stored hero_json, the effective values (stored over app defaults), the API/app version pair and live counters for the new features.
  // Test-only clock control for the dwell guards (watch credit, ad dwell). The
  // admin token is required and NODE_ENV=production refuses outright, so a
  // deployed server can never be told that time passed. See src/clock.js.
  if (req.method === 'POST' && p === '/clock/advance') {
    if (process.env.NODE_ENV === 'production') return err(res, 403, 'FORBIDDEN', 'The clock cannot be advanced in production');
    const seconds = Number(body && body.seconds);
    if (!Number.isFinite(seconds) || seconds < 0 || seconds > 86400) return err(res, 400, 'VALIDATION', 'seconds must be a number from 0 to 86400');
    return ok(res, { advancedSeconds: Math.round(seconds), offsetMs: clock.advance(Math.round(seconds * 1000)) });
  }
  if (req.method === 'GET' && p === '/wiring') {
    const stored = heroCfg();
    const wk = utcToday();
    return ok(res, { appVersion: APP_VERSION, stored, effective: heroDefaults.heroEffective(stored),
      counters: {
        gameCoinsToday: (await get("SELECT COALESCE(SUM(amount),0) v FROM coin_transactions WHERE type IN ('snake','match3') AND SUBSTRING(createdAt,1,10)=?", wk)).v,
        lanternCoinsToday: (await get("SELECT COALESCE(SUM(amount),0) v FROM coin_transactions WHERE type='lantern_coin' AND SUBSTRING(createdAt,1,10)=?", wk)).v,
        accessorySpendToday: -(await get("SELECT COALESCE(SUM(amount),0) v FROM coin_transactions WHERE type='accessory' AND SUBSTRING(createdAt,1,10)=?", wk)).v,
        watchSecondsToday: (await get('SELECT COALESCE(SUM(seconds),0) v FROM watch_time_daily WHERE watchDate=?', wk)).v,
        players: (await get('SELECT COUNT(*) c FROM users')).c } });
  }
  if (p.startsWith('/playback/hls')) return playbackHls.adminHandle(req, res, url, body);
  if (req.method === 'GET' && p === '/stats') {
    const views = (await get('SELECT COALESCE(SUM(viewCount),0) v FROM series')).v + (await get('SELECT COALESCE(SUM(viewCount),0) v FROM episodes')).v;
    const granted = (await get("SELECT COALESCE(SUM(amount),0) v FROM coin_transactions WHERE amount>0")).v;
    const txJson = async t => { const u = await get('SELECT email,name FROM users WHERE id=?', t.userId); return { id: t.id, userId: t.userId, userEmail: u ? u.email : null, userName: u ? u.name : null, amount: t.amount, type: t.type, refId: t.refId, balanceAfter: t.balanceAfter, createdAt: t.createdAt }; };
    return ok(res, { users: (await get('SELECT COUNT(*) c FROM users')).c, series: (await get('SELECT COUNT(*) c FROM series')).c, episodes: (await get('SELECT COUNT(*) c FROM episodes')).c, views, coinsGranted: granted,
      newUsersToday: (await get("SELECT COUNT(*) c FROM users WHERE SUBSTRING(createdAt,1,10)=?", utcToday())).c,
      coinsInCirculation: (await get('SELECT COALESCE(SUM(coinBalance),0) v FROM users')).v,
      vipUsers: (await get('SELECT COUNT(*) c FROM users WHERE isPro=1')).c,
      topSeries: await all('SELECT id,title,viewCount FROM series ORDER BY viewCount DESC LIMIT 5'),
      recentTransactions: (await all('SELECT * FROM coin_transactions ORDER BY createdAt DESC, id DESC LIMIT 10')).map(txJson) });
  }
  // ---------- ANALYTICS (dashboard: most watched, drop-off, users, coins, referrals) ----------
  if (req.method === 'GET' && p === '/analytics') {
    const days = (n) => Array.from({ length: n }, (_, i) => dateShift(utcToday(), -(n - 1 - i)));
    const last14 = days(14);
    const signups = Object.fromEntries((await all("SELECT SUBSTRING(createdAt,1,10) d, COUNT(*) c FROM users WHERE SUBSTRING(createdAt,1,10)>=? GROUP BY d", last14[0])).map((r) => [r.d, r.c]));
    const active = Object.fromEntries((await all('SELECT eventDate d, COUNT(DISTINCT userId) c FROM watch_events WHERE eventDate>=? GROUP BY d', last14[0])).map((r) => [r.d, r.c]));
    const topSeries = await all(`SELECT s.id, s.title, s.viewCount,
        (SELECT COUNT(DISTINCT userId) FROM episode_progress ep WHERE ep.seriesId=s.id) watchers,
        (SELECT COUNT(*) FROM user_series us WHERE us.seriesId=s.id) saves
      FROM series s ORDER BY (s.viewCount + 10 * (SELECT COUNT(DISTINCT userId) FROM episode_progress ep WHERE ep.seriesId=s.id)) DESC LIMIT 10`);
    const dropSeriesId = url.searchParams.get('seriesId') || (topSeries[0] && topSeries[0].id) || null;
    let dropOff = [];
    if (dropSeriesId) {
      dropOff = await all(`SELECT e.episodeNumber n, COUNT(DISTINCT ep.userId) viewers,
          COALESCE(SUM(CASE WHEN ep.completed=1 THEN 1 ELSE 0 END),0) completed
        FROM episodes e LEFT JOIN episode_progress ep ON ep.episodeId=e.id WHERE e.seriesId=? GROUP BY e.id ORDER BY e.episodeNumber LIMIT 120`, dropSeriesId);
    }
    const coinsByType = await all('SELECT type, COALESCE(SUM(CASE WHEN amount>0 THEN amount ELSE 0 END),0) earned, COALESCE(SUM(CASE WHEN amount<0 THEN -amount ELSE 0 END),0) spent, COUNT(*) n FROM coin_transactions GROUP BY type ORDER BY earned DESC');
    const watchTotals = await get('SELECT COALESCE(SUM(seconds),0) s FROM watch_time_daily');
    const watchToday = await get('SELECT COALESCE(SUM(seconds),0) s FROM watch_time_daily WHERE watchDate=?', utcToday());
    const refTotal = (await get('SELECT COUNT(*) c FROM users WHERE referredBy IS NOT NULL')).c;
    const topReferrers = await all(`SELECT r.id, COALESCE(r.name, r.email, r.id) who, r.referralCode code, COUNT(u.id) invited
      FROM users u JOIN users r ON r.id=u.referredBy GROUP BY r.id ORDER BY invited DESC LIMIT 10`);
    return ok(res, {
      totals: { users: (await get('SELECT COUNT(*) c FROM users')).c, vip: (await get('SELECT COUNT(*) c FROM users WHERE isPro=1')).c,
        activeToday: (active[utcToday()] || 0), active7d: (await get('SELECT COUNT(DISTINCT userId) c FROM watch_events WHERE eventDate>=?', dateShift(utcToday(), -6))).c,
        watchMinutesTotal: Math.round(watchTotals.s / 60), watchMinutesToday: Math.round(watchToday.s / 60),
        episodeUnlocks: (await get('SELECT COUNT(*) c FROM episode_unlocks')).c, coinsInCirculation: (await get('SELECT COALESCE(SUM(coinBalance),0) v FROM users')).v },
      daily: last14.map((d) => ({ date: d, signups: signups[d] || 0, activeUsers: active[d] || 0 })),
      topSeries, dropOff: { seriesId: dropSeriesId, episodes: dropOff }, coinsByType,
      referrals: { total: refTotal, topReferrers },
    });
  }
  // ---------- PUSH: send a notification to all users (in-app inbox always; OS push via OneSignal when configured) ----------
  if (req.method === 'POST' && p === '/push/send') {
    return (async () => {
      const title = String(body.title || '').trim(), text = String(body.body || '').trim();
      if (!title || !text) return err(res, 400, 'VALIDATION', 'title and body are required');
      if (title.length > 80 || text.length > 300) return err(res, 400, 'VALIDATION', 'title max 80 chars, body max 300');
      const deepLink = String(body.deepLink || '').trim(); // series:<id> | episode:<seriesId> | url:https://... | tab:rewards
      if (deepLink && !/^(series:[\w-]+|tab:[a-z]+|url:https?:\/\/\S+)$/.test(deepLink)) return err(res, 400, 'VALIDATION', 'deepLink must look like series:<id>, tab:<name> or url:https://...');
      const imageUrl = String(body.imageUrl || '').trim();
      if (imageUrl && !/^https?:\/\/\S+$/.test(imageUrl)) return err(res, 400, 'VALIDATION', 'imageUrl must be an http(s) URL');
      const sendAtRaw = String(body.sendAt || '').trim();
      if (sendAtRaw) {
        const when = new Date(sendAtRaw);
        if (Number.isNaN(when.getTime())) return err(res, 400, 'VALIDATION', 'sendAt must be a date/time');
        if (when.getTime() > Date.now() + 30000) {
          const sid = await auth.uid();
          await run('INSERT INTO scheduled_push(id,title,body,deepLink,imageUrl,sendAt,status,createdAt) VALUES(?,?,?,?,?,?,?,?)', sid, title, text, deepLink || null, imageUrl || null, when.toISOString(), 'pending', now());
          return ok(res, { scheduled: true, id: sid, sendAt: when.toISOString() });
        }
      }
      const { inbox, push } = await broadcastNow({ title, text, deepLink, imageUrl });
      return ok(res, { inboxRecipients: inbox, push });
    })();
  }
  if (req.method === 'POST' && p === '/push/image') {
    const saved = saveImage(body.dataBase64, 'push');
    if (saved.error) return err(res, 400, 'VALIDATION', saved.error);
    const proto = String(req.headers['x-forwarded-proto'] || 'http').split(',')[0];
    const host = String(req.headers['x-forwarded-host'] || req.headers.host || '').split(',')[0];
    return ok(res, { url: host ? `${proto}://${host}${saved.url}` : saved.url });
  }
  if (req.method === 'GET' && p === '/push/scheduled') return ok(res, { items: await all('SELECT * FROM scheduled_push ORDER BY sendAt DESC LIMIT 50') });
  { const dm = /^\/push\/scheduled\/([^/]+)$/.exec(p); if (dm && req.method === 'DELETE') { await run("DELETE FROM scheduled_push WHERE id=? AND status='pending'", decodeURIComponent(dm[1])); return ok(res, { deleted: true }); } }
  if (req.method === 'GET' && p === '/push/log') return ok(res, { items: await all('SELECT * FROM push_log ORDER BY createdAt DESC LIMIT 30') });
  // ---------- IMAGE ADS (admin CRUD) ----------
  if (p === '/image-ads' || /^\/image-ads\/[^/]+(\/image)?$/.test(p)) {
    if (req.method === 'GET' && p === '/image-ads') return ok(res, { items: (await all('SELECT * FROM image_ads ORDER BY sortOrder, createdAt')).map(imageAdJson) });
    const clampInt = (v, lo, hi, d) => { const n = parseInt(v, 10); return Number.isFinite(n) ? Math.min(hi, Math.max(lo, n)) : d; };
    if (req.method === 'POST' && p === '/image-ads') {
      const title = String(body.title || '').trim(); if (!title) return err(res, 400, 'VALIDATION', 'title is required');
      const placement = AD_PLACEMENTS.includes(body.placement) ? body.placement : 'home';
      const id = await auth.uid();
      await run('INSERT INTO image_ads(id,title,imageUrl,linkUrl,skipSeconds,placement,everyN,maxPerDay,repeatSeconds,sortOrder,active,createdAt) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)', id, title, body.imageUrl || null, body.linkUrl || null, clampInt(body.skipSeconds, 0, 120, 15), placement, clampInt(body.everyN, 1, 100, 1), clampInt(body.maxPerDay, 1, 500, 3), clampInt(body.repeatSeconds, 0, 86400, 0), clampInt(body.sortOrder, 0, 1e6, 0), body.active === false ? 0 : 1, new Date().toISOString());
      return ok(res, imageAdJson(await get('SELECT * FROM image_ads WHERE id=?', id)), 201);
    }
    const am = /^\/image-ads\/([^/]+)(\/image)?$/.exec(p);
    const ad = am ? await get('SELECT * FROM image_ads WHERE id=?', decodeURIComponent(am[1])) : null;
    if (!ad) return err(res, 404, 'NOT_FOUND', 'Ad not found');
    if (req.method === 'DELETE' && !am[2]) { await run('DELETE FROM image_ads WHERE id=?', ad.id); return ok(res, { deleted: true }); }
    if (req.method === 'PATCH' && !am[2]) {
      const cols = []; const vals = [];
      for (const f of ['title', 'linkUrl']) if (body[f] !== undefined) { cols.push(f); vals.push(body[f] === '' ? null : String(body[f])); }
      if (body.placement !== undefined) { if (!AD_PLACEMENTS.includes(body.placement)) return err(res, 400, 'VALIDATION', 'bad placement'); cols.push('placement'); vals.push(body.placement); }
      if (body.skipSeconds !== undefined) { cols.push('skipSeconds'); vals.push(clampInt(body.skipSeconds, 0, 120, 15)); }
      if (body.everyN !== undefined) { cols.push('everyN'); vals.push(clampInt(body.everyN, 1, 100, 1)); }
      if (body.maxPerDay !== undefined) { cols.push('maxPerDay'); vals.push(clampInt(body.maxPerDay, 1, 500, 3)); }
      if (body.repeatSeconds !== undefined) { cols.push('repeatSeconds'); vals.push(clampInt(body.repeatSeconds, 0, 86400, 0)); }
      if (body.sortOrder !== undefined) { cols.push('sortOrder'); vals.push(clampInt(body.sortOrder, 0, 1e6, 0)); }
      if (body.active !== undefined) { cols.push('active'); vals.push(body.active ? 1 : 0); }
      if (cols.length) await run(`UPDATE image_ads SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...vals, ad.id);
      return ok(res, imageAdJson(await get('SELECT * FROM image_ads WHERE id=?', ad.id)));
    }
    if (req.method === 'POST' && am[2]) {
      const saved = saveImage(body.dataBase64, 'ad-' + ad.id);
      if (saved.error) return err(res, 400, 'VALIDATION', saved.error);
      await run('UPDATE image_ads SET imageUrl=? WHERE id=?', saved.url, ad.id);
      return ok(res, imageAdJson(await get('SELECT * FROM image_ads WHERE id=?', ad.id)));
    }
    return err(res, 405, 'METHOD_NOT_ALLOWED', 'Unsupported');
  }
  // ---------- SETTINGS ----------
  if (p === '/settings') {
    // The bounds table is served, not re-typed in the page: one generated copy
    // (backend/src/hero_bounds.js) is what the write path enforces and what the form checks
    // against before it sends, so the two can never disagree.
    if (req.method === 'GET') return ok(res, { settings: settings.getSettings(), heroBounds: HERO_BOUNDS });
    if (req.method === 'PATCH') { const r = await settings.updateSettings(body); if (r.error) return err(res, 400, 'VALIDATION', r.error); return ok(res, { settings: r.settings }); }
  }
  // ---------- PHASE 2: MISSIONS CRUD ----------
  if (p === '/missions' || p.startsWith('/missions/')) {
    const MISSION_METRICS = ['watch_episodes', 'watch_minutes', 'likes', 'shares', 'checkin'];
    const missionJson = (ms) => ({ slug: ms.slug, title: ms.title, description: ms.description, metric: ms.metric, target: ms.target, coins: ms.coins, sortOrder: ms.sortOrder, active: ms.active !== 0 });
    if (req.method === 'GET' && p === '/missions') return ok(res, { items: (await all('SELECT * FROM missions ORDER BY sortOrder')).map(missionJson) });
    if (req.method === 'POST' && p === '/missions') {
      if (!body.slug || !body.title) return err(res, 400, 'VALIDATION', 'slug and title are required');
      if (!MISSION_METRICS.includes(body.metric)) return err(res, 400, 'VALIDATION', `metric must be one of ${MISSION_METRICS.join('|')}`);
      if (await get('SELECT 1 x FROM missions WHERE slug=?', body.slug)) return err(res, 409, 'CONFLICT', 'A mission with this slug already exists');
      // Negative coins would make claims DEDUCT coins (security audit AD7).
      const numErr = normalizeEconomyNumbers(body);
      if (numErr) return err(res, 400, 'VALIDATION', numErr);
      await run('INSERT INTO missions(slug,title,description,metric,target,coins,sortOrder,active) VALUES(?,?,?,?,?,?,?,?)', body.slug, body.title, body.description || null, body.metric, body.target ?? 1, body.coins ?? 0, body.sortOrder ?? 0, body.active === false ? 0 : 1);
      return ok(res, missionJson(await get('SELECT * FROM missions WHERE slug=?', body.slug)), 201);
    }
    if ((m = /^\/missions\/([^/]+)$/.exec(p))) {
      const slug = decodeURIComponent(m[1]);
      const ms = await get('SELECT * FROM missions WHERE slug=?', slug);
      if (!ms) return err(res, 404, 'NOT_FOUND', 'Mission not found');
      if (req.method === 'PATCH') {
        if (body.metric !== undefined && !MISSION_METRICS.includes(body.metric)) return err(res, 400, 'VALIDATION', `metric must be one of ${MISSION_METRICS.join('|')}`);
        const numErr = normalizeEconomyNumbers(body);
        if (numErr) return err(res, 400, 'VALIDATION', numErr);
        const F = ['title', 'description', 'metric', 'target', 'coins', 'sortOrder']; const cols = F.filter((f) => body[f] !== undefined);
        if (body.active !== undefined) { cols.push('active'); body.active = body.active ? 1 : 0; }
        if (cols.length) await run(`UPDATE missions SET ${cols.map((c) => c + '=?').join(',')} WHERE slug=?`, ...cols.map((c) => body[c]), slug);
        return ok(res, missionJson(await get('SELECT * FROM missions WHERE slug=?', slug)));
      }
      if (req.method === 'DELETE') { await run('DELETE FROM missions WHERE slug=?', slug); return ok(res, { success: true }); }
    }
  }
  // ---------- PHASE 2: EVENTS CRUD (multiplier windows) ----------
  if (p === '/events' || p.startsWith('/events/')) {
    const eventJson = (e) => ({ id: e.id, name: e.name, multiplier: e.multiplier, startsAt: e.startsAt, endsAt: e.endsAt, active: e.active !== 0, createdAt: e.createdAt });
    if (req.method === 'GET' && p === '/events') return ok(res, { items: (await all('SELECT * FROM events ORDER BY createdAt DESC')).map(eventJson) });
    // Event dates are normalized to full ISO timestamps (or NULL = open-ended);
    // unparseable values are rejected instead of silently never matching.
    const normEventDate = (v) => {
      if (v === undefined || v === null || v === '') return { value: null };
      const d = new Date(v);
      if (Number.isNaN(d.getTime())) return { error: `Invalid event date: ${v}` };
      return { value: d.toISOString() };
    };
    if (req.method === 'POST' && p === '/events') {
      if (!body.name) return err(res, 400, 'VALIDATION', 'name is required');
      // Cap at 100: a 1e308 multiplier makes check-in payouts Infinity and
      // corrupts balances (security audit AD8).
      const mult = Number(body.multiplier); if (!Number.isFinite(mult) || mult <= 0 || mult > 100) return err(res, 400, 'VALIDATION', 'multiplier must be a positive number no greater than 100');
      const sd = normEventDate(body.startsAt); if (sd.error) return err(res, 400, 'VALIDATION', sd.error);
      const ed = normEventDate(body.endsAt); if (ed.error) return err(res, 400, 'VALIDATION', ed.error);
      const id = body.id || (await auth.uid());
      await run('INSERT INTO events(id,name,multiplier,startsAt,endsAt,active,createdAt) VALUES(?,?,?,?,?,?,?)', id, body.name, mult, sd.value, ed.value, body.active === false ? 0 : 1, now());
      return ok(res, eventJson(await get('SELECT * FROM events WHERE id=?', id)), 201);
    }
    if ((m = /^\/events\/([^/]+)$/.exec(p))) {
      const id = decodeURIComponent(m[1]);
      const ev = await get('SELECT * FROM events WHERE id=?', id);
      if (!ev) return err(res, 404, 'NOT_FOUND', 'Event not found');
      if (req.method === 'PATCH') {
        if (body.multiplier !== undefined && (!Number.isFinite(Number(body.multiplier)) || Number(body.multiplier) <= 0 || Number(body.multiplier) > 100)) return err(res, 400, 'VALIDATION', 'multiplier must be a positive number no greater than 100');
        for (const df of ['startsAt', 'endsAt']) if (body[df] !== undefined) { const nd = normEventDate(body[df]); if (nd.error) return err(res, 400, 'VALIDATION', nd.error); body[df] = nd.value; }
        const F = ['name', 'multiplier', 'startsAt', 'endsAt']; const cols = F.filter((f) => body[f] !== undefined);
        if (body.active !== undefined) { cols.push('active'); body.active = body.active ? 1 : 0; }
        if (cols.length) await run(`UPDATE events SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...cols.map((c) => body[c]), id);
        return ok(res, eventJson(await get('SELECT * FROM events WHERE id=?', id)));
      }
      if (req.method === 'DELETE') { await run('DELETE FROM events WHERE id=?', id); return ok(res, { success: true }); }
    }
  }
  // ---------- PHASE 2: CAPTIONS ADMIN ----------
  if (req.method === 'GET' && p === '/captions') {
    const eps = await all('SELECT ct.episodeId, ct.id trackId, ct.lang, ct.source, ct.status, e.seriesId, e.episodeNumber, e.title FROM caption_tracks ct JOIN episodes e ON e.id=ct.episodeId ORDER BY e.seriesId, e.episodeNumber, ct.lang');
    const byEp = new Map();
    for (const r of eps) {
      if (!byEp.has(r.episodeId)) byEp.set(r.episodeId, { episodeId: r.episodeId, seriesId: r.seriesId, episodeNumber: r.episodeNumber, title: r.title, tracks: [] });
      byEp.get(r.episodeId).tracks.push({ id: r.trackId, lang: r.lang, source: r.source, status: r.status });
    }
    const jobs = (await all('SELECT * FROM caption_jobs ORDER BY createdAt DESC, id DESC LIMIT 50'))
      .map((j) => ({ id: j.id, episodeId: j.episodeId, status: j.status, step: j.step, error: j.error, createdAt: j.createdAt, finishedAt: j.finishedAt }));
    return ok(res, { episodes: [...byEp.values()], jobs });
  }
  if (req.method === 'DELETE' && (m = /^\/captions\/([^/]+)$/.exec(p))) {
    await run('DELETE FROM caption_tracks WHERE id=?', decodeURIComponent(m[1]));
    return ok(res, { success: true });
  }
  // No caption generation endpoint: captions are uploaded files, never invented
  // (owner's ruling). The route that ran the ASR + machine-translation pipeline
  // is gone with the pipeline, so there is nothing for a client to call.
  // ---------- TRANSACTIONS LOG ----------
  if (req.method === 'GET' && p === '/transactions') {
    const tLimit = Math.min(parseInt(url.searchParams.get('limit') || '50', 10) || 50, 200);
    const tOffset = Math.max(parseInt(url.searchParams.get('offset') || '0', 10) || 0, 0);
    const conds = [], args = [];
    if (url.searchParams.get('type')) { conds.push('t.type=?'); args.push(url.searchParams.get('type')); }
    if (url.searchParams.get('userId')) { conds.push('t.userId=?'); args.push(url.searchParams.get('userId')); }
    const where = conds.length ? ' WHERE ' + conds.join(' AND ') : '';
    const total = (await get(`SELECT COUNT(*) c FROM coin_transactions t${where}`, ...args)).c;
    const items = await all(`SELECT t.*, u.email userEmail, u.name userName FROM coin_transactions t LEFT JOIN users u ON u.id=t.userId${where} ORDER BY t.createdAt DESC, t.id DESC LIMIT ? OFFSET ?`, ...args, tLimit, tOffset);
    return ok(res, { items, total, limit: tLimit, offset: tOffset });
  }
  // ---------- ROUND 4: ORDERS (manual support orders + list) ----------
  if (p === '/orders') {
    if (req.method === 'GET') {
      const oLimit = Math.min(parseInt(url.searchParams.get('limit') || '50', 10) || 50, 200);
      const oOffset = Math.max(parseInt(url.searchParams.get('offset') || '0', 10) || 0, 0);
      const uidFilter = url.searchParams.get('userId');
      // Currency filter: revenue only means something per currency, so the list
      // itself can be narrowed the same way the totals are grouped.
      const curRaw = url.searchParams.get('currency');
      const curFilter = curRaw === null || curRaw === '' ? null : String(curRaw).trim().toUpperCase();
      if (curFilter !== null && !/^[A-Z]{3}$/.test(curFilter)) return err(res, 400, 'VALIDATION', `currency must be a three-letter code such as USD or EGP, got ${JSON.stringify(curRaw)}`);
      const where = []; const args = [];
      if (uidFilter) { where.push('userId=?'); args.push(uidFilter); }
      if (curFilter) { where.push('currency=?'); args.push(curFilter); }
      const w = where.length ? ' WHERE ' + where.join(' AND ') : '';
      const total = (await get(`SELECT COUNT(*) c FROM orders${w}`, ...args)).c;
      const rows = await all(`SELECT * FROM orders${w} ORDER BY createdAt DESC, id DESC LIMIT ? OFFSET ?`, ...args, oLimit, oOffset);
      // Revenue totals, computed in SQL, per currency, PAID ROWS ONLY. Two traps
      // this avoids by construction: a client summing the page it happens to be
      // showing (wrong as soon as there is more than one page), and cancelled or
      // expired rows, which copy the previous paid order's amountCents and would
      // double-count the same money.
      const totals = (await all(`SELECT currency, COUNT(*) orders, COALESCE(SUM(amountCents),0) amountCents FROM orders${w ? w + " AND status='paid'" : " WHERE status='paid'"} GROUP BY currency ORDER BY amountCents DESC`, ...args))
        .map((t) => ({ currency: t.currency || 'USD', orders: t.orders, amountCents: t.amountCents }));
      return ok(res, { items: rows.map(orderJson), total, limit: oLimit, offset: oOffset, totals });
    }
    if (req.method === 'POST') {
      // Manual order for support cases (e.g. a store purchase that never
      // webhooked). Applies the entitlement through recordOrder — the same
      // single path the RevenueCat webhook uses.
      const target = body.userId ? await get('SELECT * FROM users WHERE id=?', body.userId) : null;
      if (!target) return err(res, 404, 'NOT_FOUND', 'User not found');
      if (!body.productId || typeof body.productId !== 'string') return err(res, 400, 'VALIDATION', 'productId is required');
      const kind = body.kind === 'coins' ? 'coins' : 'vip';
      const amount = body.amountCents === undefined ? 0 : Number(body.amountCents);
      if (!Number.isInteger(amount) || amount < 0 || amount > 1e9) return err(res, 400, 'VALIDATION', 'amountCents must be a non-negative integer');
      const order = await recordOrder({ userId: target.id, provider: 'manual', productId: body.productId, kind, amountCents: amount, currency: typeof body.currency === 'string' && body.currency ? body.currency : 'USD', status: 'paid' });
      return ok(res, orderJson(order), 201);
    }
  }
  // ---------- REWARD TASKS CRUD ----------
  if (p === '/reward-tasks' || p.startsWith('/reward-tasks/')) {
    const taskJson = (t) => ({ slug: t.slug, title: t.title, description: t.description, coins: t.coins, actionType: t.actionType, target: t.target, sortOrder: t.sortOrder, active: t.active !== 0 });
    if (req.method === 'GET' && p === '/reward-tasks') return ok(res, { items: (await all('SELECT * FROM reward_tasks ORDER BY sortOrder')).map(taskJson) });
    if (req.method === 'POST' && p === '/reward-tasks') {
      if (!body.slug || !body.title) return err(res, 400, 'VALIDATION', 'slug and title are required');
      if (await get('SELECT 1 x FROM reward_tasks WHERE slug=?', body.slug)) return err(res, 409, 'CONFLICT', 'A task with this slug already exists');
      const numErr = normalizeEconomyNumbers(body);
      if (numErr) return err(res, 400, 'VALIDATION', numErr);
      await run('INSERT INTO reward_tasks(slug,title,description,coins,actionType,sortOrder,target,active) VALUES(?,?,?,?,?,?,?,?)', body.slug, body.title, body.description || null, body.coins ?? 0, body.actionType || null, body.sortOrder ?? 0, body.target ?? 1, body.active === false ? 0 : 1);
      return ok(res, taskJson(await get('SELECT * FROM reward_tasks WHERE slug=?', body.slug)), 201);
    }
    if ((m = /^\/reward-tasks\/([^/]+)$/.exec(p))) {
      const slug = decodeURIComponent(m[1]);
      const t = await get('SELECT * FROM reward_tasks WHERE slug=?', slug);
      if (!t) return err(res, 404, 'NOT_FOUND', 'Reward task not found');
      if (req.method === 'PATCH') {
        const numErr = normalizeEconomyNumbers(body);
        if (numErr) return err(res, 400, 'VALIDATION', numErr);
        const F = ['title', 'description', 'coins', 'actionType', 'target', 'sortOrder']; const cols = F.filter((f) => body[f] !== undefined);
        if (body.active !== undefined) { cols.push('active'); body.active = body.active ? 1 : 0; }
        if (cols.length) await run(`UPDATE reward_tasks SET ${cols.map((c) => c + '=?').join(',')} WHERE slug=?`, ...cols.map((c) => body[c]), slug);
        return ok(res, taskJson(await get('SELECT * FROM reward_tasks WHERE slug=?', slug)));
      }
      if (req.method === 'DELETE') { await run('DELETE FROM reward_tasks WHERE slug=?', slug); return ok(res, { success: true }); }
    }
  }
  // D16: a create endpoint that is missing a required field used to reach the
  // INSERT and come back 500 INTERNAL, which reads as "the server broke" for
  // what is a client mistake. Every create route now answers 400 VALIDATION and
  // names the field it is missing.
  const missingField = (src, required) => {
    for (const f of required) {
      const v = src?.[f];
      if (v === undefined || v === null || String(v).trim() === '') return f;
    }
    return null;
  };
  const requireFields = (res, src, required) => {
    const f = missingField(src, required);
    if (!f) return false;
    err(res, 400, 'VALIDATION', `${f} is required`);
    return true;
  };

  const crud = async (table, toJson, fields) => {
    if (req.method === 'GET' && p === `/${table}`) return ok(res, { items: (await all(`SELECT * FROM ${table === 'genres' ? 'genres' : table} ORDER BY sortOrder`)).map(toJson) });
    if (req.method === 'POST' && p === `/${table}`) {
      if (requireFields(res, body, table === 'genres' ? ['slug', 'name'] : ['slug'])) return;
      const id = body.id || (table === 'genres' ? 'genre-' + (body.slug || (await auth.uid())) : table.slice(0, -1) + '-' + (body.slug || (await auth.uid())));
      const cols = fields.filter((f) => body[f] !== undefined);
      await run(`INSERT INTO ${table}(id,${cols.join(',')}) VALUES(?,${cols.map(() => '?').join(',')})`, id, ...cols.map((c) => body[c]));
      return ok(res, toJson(await get(`SELECT * FROM ${table} WHERE id=?`, id)), 201);
    }
    if ((m = new RegExp(`^/${table}/([^/]+)$`).exec(p))) {
      const id = decodeURIComponent(m[1]);
      // Missing rows must 404 — previously PATCH serialized `undefined`
      // (500 with a leaked message, or an empty body) and DELETE lied success.
      if (!(await get(`SELECT 1 x FROM ${table} WHERE id=?`, id))) return err(res, 404, 'NOT_FOUND', `${table} row not found`);
      if (req.method === 'PATCH') { const cols = fields.filter((f) => body[f] !== undefined); if (cols.length) await run(`UPDATE ${table} SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...cols.map((c) => body[c]), id); return ok(res, toJson(await get(`SELECT * FROM ${table} WHERE id=?`, id))); }
      if (req.method === 'DELETE') { await run(`DELETE FROM ${table} WHERE id=?`, id); return ok(res, { success: true }); }
    }
    return null;
  };
  // F8 (R12 M1/H2/H3): titleZh/synopsisZh/sourceLinks have DB columns and
  // readers but were missing here, so no write path could ever set them;
  // releaseYearDefaulted and srtSubtitleCount are the new F8 columns.
  const SER_FIELDS = ['slug', 'title', 'synopsis', 'tagline', 'coverImageUrl', 'heroImageUrl', 'trailerUrl', 'gradientStart', 'gradientEnd', 'genreId', 'releaseYear', 'releaseYearDefaulted', 'totalEpisodes', 'totalSeasons', 'language', 'dubLanguages', 'isVipOnly', 'isExclusive', 'isNew', 'isHot', 'isCompleted', 'isDubbed', 'viewCount', 'likeCount', 'ratingAvg', 'ratingCount', 'rankScore', 'isFeatured', 'sortOrder', 'tags', 'srtSubtitleCount', 'titleAr', 'titleEn', 'titleZh', 'synopsisAr', 'synopsisEn', 'synopsisZh', 'sourceLinks', 'country'];
  // Series country (ISO 3166 alpha-2). The app reads json['country'], trims it and
  // uppercases it (series_model.dart:149-151), and its flag renderer draws exactly
  // two ASCII letters (poster_marks.dart:countryFlag) — anything else renders as no
  // flag at all, which looks like the operator's edit silently vanished. So a bad
  // value is refused here instead of stored. Empty string or null clears the field.
  const countryErr = (b) => {
    if (!b || b.country === undefined) return null;
    if (b.country === null) return null;
    const s = String(b.country).trim().toUpperCase();
    if (s === '') { b.country = null; return null; }
    if (!/^[A-Z]{2}$/.test(s)) return `country must be a two-letter ISO 3166 code such as CN or EG, got ${JSON.stringify(b.country)}`;
    b.country = s;
    return null;
  };
  const normSeries = (b) => { const o = { ...b }; for (const k of ['isVipOnly', 'isExclusive', 'isNew', 'isHot', 'isCompleted', 'isDubbed', 'isFeatured', 'releaseYearDefaulted']) if (o[k] !== undefined) o[k] = o[k] ? 1 : 0; for (const k of ['dubLanguages', 'tags']) if (Array.isArray(o[k])) o[k] = JSON.stringify(o[k]); if (o.srtSubtitleCount !== undefined) o.srtSubtitleCount = Math.max(0, parseInt(o.srtSubtitleCount, 10) || 0); if (o.sourceLinks !== undefined && o.sourceLinks !== null && typeof o.sourceLinks !== 'string') o.sourceLinks = JSON.stringify(o.sourceLinks); return o; };
  // genres / series / episodes need body normalization; handle series separately
  if (p.startsWith('/genres')) { const r = await crud('genres', genreJson, ['slug', 'name', 'description', 'iconUrl', 'colorHex', 'sortOrder']); if (r !== null) return; }
  if (p.startsWith('/series') || p.startsWith('/sponsors') || p.startsWith('/subtitles') || /^\/episodes\/[^/]+\/(subtitles|thumbnail)(\/[^/]+(\/(cues|export))?)?$/.test(p)) {
    // ----- Cast CRUD: /admin/series/:id/cast[/:castId] (persons + cast_members) -----
    if ((m = /^\/series\/([^/]+)\/cast(?:\/([^/]+))?$/.exec(p))) {
      const sid = decodeURIComponent(m[1]); const castId = m[2] ? decodeURIComponent(m[2]) : null;
      const s = await get('SELECT * FROM series WHERE id=? OR slug=?', sid, sid);
      if (!s) return err(res, 404, 'NOT_FOUND', 'Series not found');
      const castJson = async c => { const per = await get('SELECT * FROM persons WHERE id=?', c.personId); return { id: c.id, seriesId: c.seriesId, personId: c.personId, name: per ? per.name : null, personSlug: per ? per.slug : null, gender: per ? per.gender : null, photoUrl: per ? per.imageUrl : null, imageUrl: per ? per.imageUrl : null, characterName: c.characterName, sortOrder: c.sortOrder }; };
      if (req.method === 'GET' && !castId) return ok(res, { items: (await all('SELECT * FROM cast_members WHERE seriesId=? ORDER BY sortOrder', s.id)).map(castJson) });
      if (req.method === 'POST' && !castId) {
        if (!body.name && !body.personId) return err(res, 400, 'VALIDATION', 'name is required');
        let person = body.personId ? await get('SELECT * FROM persons WHERE id=?', body.personId) : null;
        if (!person) {
          const base = String(body.name).toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'person';
          let slug = base; let n = 1; while (await get('SELECT 1 x FROM persons WHERE slug=?', slug)) slug = base + '-' + (++n);
          const pid = 'person-' + slug;
          await run('INSERT INTO persons(id,slug,name,gender,imageUrl) VALUES(?,?,?,?,?)', pid, slug, body.name, body.gender || null, body.photoUrl || body.imageUrl || null);
          person = await get('SELECT * FROM persons WHERE id=?', pid);
        } else if (body.photoUrl || body.imageUrl) await run('UPDATE persons SET imageUrl=? WHERE id=?', body.photoUrl || body.imageUrl, person.id);
        const cid = await auth.uid();
        await run('INSERT INTO cast_members(id,seriesId,personId,characterName,sortOrder) VALUES(?,?,?,?,?)', cid, s.id, person.id, body.characterName || null, parseInt(body.sortOrder || '0', 10) || 0);
        return ok(res, await castJson(await get('SELECT * FROM cast_members WHERE id=?', cid)), 201);
      }
      if (castId) {
        const c = await get('SELECT * FROM cast_members WHERE id=? AND seriesId=?', castId, s.id);
        if (!c) return err(res, 404, 'NOT_FOUND', 'Cast member not found');
        if (req.method === 'PATCH') {
          // Keys PRESENT in the body are set verbatim (null clears the field —
          // the old COALESCE made a character name impossible to clear).
          const setCols = [];
          const setVals = [];
          if (body.characterName !== undefined) { setCols.push('characterName=?'); setVals.push(body.characterName); }
          if (body.sortOrder !== undefined) { setCols.push('sortOrder=?'); setVals.push(parseInt(body.sortOrder, 10) || 0); }
          if (setCols.length) await run(`UPDATE cast_members SET ${setCols.join(',')} WHERE id=?`, ...setVals, castId);
          const per = await get('SELECT * FROM persons WHERE id=?', c.personId);
          if (per && (body.name !== undefined || body.photoUrl !== undefined || body.imageUrl !== undefined || body.gender !== undefined))
            await run('UPDATE persons SET name=?, imageUrl=?, gender=? WHERE id=?', body.name !== undefined ? body.name : per.name, (body.photoUrl || body.imageUrl) !== undefined ? (body.photoUrl || body.imageUrl) : per.imageUrl, body.gender !== undefined ? body.gender : per.gender, per.id);
          return ok(res, await castJson(await get('SELECT * FROM cast_members WHERE id=?', castId)));
        }
        if (req.method === 'DELETE') { await run('DELETE FROM cast_members WHERE id=?', castId); return ok(res, { success: true }); }
      }
    }

  // ----- Sponsors: name, logo upload, link, area (home/series/both), optional series, order, on/off -----
  if (p === '/sponsors' || /^\/sponsors\/[^/]+(\/logo)?$/.test(p)) {
    if (req.method === 'GET' && p === '/sponsors') return ok(res, { items: (await all('SELECT * FROM sponsors ORDER BY sortOrder, name')).map(sponsorJson) });
    const areas = ['home', 'series', 'both', 'promo', 'overlay'];
    const POS = ['top-left', 'top-right', 'bottom-left', 'bottom-right', 'center'];
    if (req.method === 'POST' && p === '/sponsors') {
      const name = String(body.name || '').trim(); if (!name) return err(res, 400, 'VALIDATION', 'name is required');
      const area = areas.includes(body.area) ? body.area : 'both';
      const id = await auth.uid();
      await run('INSERT INTO sponsors(id,name,logoUrl,linkUrl,area,seriesId,sortOrder,active,showInPlayer,body,createdAt) VALUES(?,?,?,?,?,?,?,?,?,?,?)', id, name, body.logoUrl || null, body.linkUrl || null, area, body.seriesId || null, parseInt(body.sortOrder, 10) || 0, body.active === false ? 0 : 1, body.showInPlayer ? 1 : 0, body.body || null, now());
      { const ex = { episodeNumber: parseInt(body.episodeNumber, 10) || null, atSeconds: Math.max(0, parseInt(body.atSeconds, 10) || 0), position: POS.includes(body.position) ? body.position : 'bottom-right' }; await run('UPDATE sponsors SET episodeNumber=?, atSeconds=?, position=? WHERE id=?', ex.episodeNumber, ex.atSeconds, ex.position, id); }
      return ok(res, sponsorJson(await get('SELECT * FROM sponsors WHERE id=?', id)), 201);
    }
    const sm = /^\/sponsors\/([^/]+)(\/logo)?$/.exec(p); const sid2 = sm && decodeURIComponent(sm[1]);
    const row = sid2 ? await get('SELECT * FROM sponsors WHERE id=?', sid2) : null;
    if (!row) return err(res, 404, 'NOT_FOUND', 'Sponsor not found');
    if (req.method === 'DELETE' && !sm[2]) { await run('DELETE FROM sponsors WHERE id=?', row.id); return ok(res, { deleted: true }); }
    if (req.method === 'PATCH' && !sm[2]) {
      const cols = []; const vals = [];
      for (const f of ['name', 'logoUrl', 'linkUrl', 'seriesId', 'body']) if (body[f] !== undefined) { cols.push(f); vals.push(body[f] === '' ? null : body[f]); }
      if (body.area !== undefined) { if (!areas.includes(body.area)) return err(res, 400, 'VALIDATION', 'area must be home, series, both, promo or overlay'); cols.push('area'); vals.push(body.area); }
      if (body.sortOrder !== undefined) { cols.push('sortOrder'); vals.push(parseInt(body.sortOrder, 10) || 0); }
      if (body.active !== undefined) { cols.push('active'); vals.push(body.active ? 1 : 0); }
      if (body.episodeNumber !== undefined) { cols.push('episodeNumber'); vals.push(parseInt(body.episodeNumber, 10) || null); }
      if (body.atSeconds !== undefined) { cols.push('atSeconds'); vals.push(Math.max(0, parseInt(body.atSeconds, 10) || 0)); }
      if (body.position !== undefined) { if (!POS.includes(body.position)) return err(res, 400, 'VALIDATION', 'bad position'); cols.push('position'); vals.push(body.position); }
      if (body.showInPlayer !== undefined) { cols.push('showInPlayer'); vals.push(body.showInPlayer ? 1 : 0); }
      if (cols.length) await run(`UPDATE sponsors SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...vals, row.id);
      return ok(res, sponsorJson(await get('SELECT * FROM sponsors WHERE id=?', row.id)));
    }
    if (req.method === 'POST' && sm[2]) {
      const saved = saveImage(body.dataBase64, 'sp-' + row.id);
      if (saved.error) return err(res, 400, 'VALIDATION', saved.error);
      await run('UPDATE sponsors SET logoUrl=? WHERE id=?', saved.url, row.id);
      return ok(res, sponsorJson(await get('SELECT * FROM sponsors WHERE id=?', row.id)));
    }
    return err(res, 405, 'METHOD_NOT_ALLOWED', 'Unsupported');
  }
  // ----- Episode picture: admin uploads a JPEG/PNG/WebP (base64) shown to viewers in the app -----
  if (req.method === 'POST' && (m = /^\/episodes\/([^/]+)\/thumbnail$/.exec(p))) {
    const ep = await get('SELECT * FROM episodes WHERE id=?', decodeURIComponent(m[1]));
    if (!ep) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    const saved = saveImage(body.dataBase64, 'ep-' + ep.id);
    if (saved.error) return err(res, 400, 'VALIDATION', saved.error);
    await run('UPDATE episodes SET thumbnailUrl=? WHERE id=?', saved.url, ep.id);
    return ok(res, { episodeId: ep.id, thumbnailUrl: absUrl(saved.url) });
  }
  // ----- Subtitles: admin uploads .srt/.vtt per episode and language -----
  // The file arrives base64-encoded so the server can refuse anything that is
  // not UTF-8 before it reaches the database (a mojibake track looks fine in
  // the list and is unreadable in the player). `content` stays accepted for
  // scripted callers that already hold decoded text.
  // Every upload is validated and reported: cue count, first and last
  // timecode, duration, and the English track's cue count side by side.
  // Nothing is overwritten: a new upload is a new version and goes live only
  // when asked (or when it is the first track for that language).
  if (req.method === 'POST' && (m = /^\/episodes\/([^/]+)\/subtitles$/.exec(p))) {
    const ep = await get('SELECT * FROM episodes WHERE id=?', decodeURIComponent(m[1]));
    if (!ep) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    const lang = String(body.lang || '').trim().toLowerCase();
    if (!captions.LANG_RE.test(lang)) return err(res, 400, 'VALIDATION', 'lang must be a language code such as ar, en or zh');
    let raw = null; let bytes = 0;
    if (typeof body.dataBase64 === 'string' && body.dataBase64) {
      const buf = Buffer.from(body.dataBase64, 'base64');
      bytes = buf.length;
      const dec = await captions.decodeUtf8Strict(buf);
      if (dec.error) return err(res, 400, 'NOT_UTF8', dec.error);
      raw = dec.text;
    } else if (typeof body.content === 'string') {
      raw = body.content; bytes = Buffer.byteLength(raw, 'utf8');
      if (raw.includes('\uFFFD')) return err(res, 400, 'NOT_UTF8', 'The text contains replacement characters, which means it was decoded from another encoding. Upload the file itself (UTF-8) instead of pasted text.');
    }
    if (!raw || !raw.trim()) return err(res, 400, 'VALIDATION', 'No subtitle content in the request');
    const rep = await captions.subtitleReport(raw);
    if (!rep.ok) return err(res, 400, 'BAD_SUBTITLE', rep.error);
    const en = lang === 'en' ? null : await captions.liveTrack(ep.id, 'en');
    const enCueCount = en ? (en.cueCount || (en.vtt ? ((await captions.subtitleReport(en.vtt)).cueCount || 0) : 0)) : 0;
    const cueDelta = enCueCount ? rep.cueCount - enCueCount : null;
    const warning = (enCueCount && cueDelta !== null && Math.abs(cueDelta) / enCueCount > 0.25)
      ? 'The cue count is more than 25% away from the English track. Check this is the right file before making it live.'
      : null;
    const saved = await captions.insertUploadedTrack({
      episodeId: ep.id, lang, vtt: rep.vtt, label: String(body.label || body.filename || '').slice(0, 120) || null,
      bytes, cueCount: rep.cueCount, firstMs: rep.firstMs, lastMs: rep.lastMs, durationMs: rep.durationMs,
      makeLive: !!body.makeLive,
    });
    const liveNow = await captions.liveTrack(ep.id, lang);
    return ok(res, {
      episodeId: ep.id, lang, trackId: saved.id, isLive: saved.isLive, replacedLive: saved.isLive && !!saved.previousLiveId,
      liveNow: liveNow ? { trackId: liveNow.id, source: liveNow.source, label: liveNow.label, cueCount: liveNow.cueCount || 0, isThisUpload: liveNow.id === saved.id } : null,
      format: rep.format, cueCount: rep.cueCount, skippedBlocks: rep.skippedBlocks,
      firstTimecode: rep.firstTimecode, lastTimecode: rep.lastTimecode, durationMs: rep.durationMs, bytes,
      enCueCount, cueDelta, warning,
    });
  }
  // ----- Subtitles for one episode: every version, which one is live -----
  if (req.method === 'GET' && (m = /^\/episodes\/([^/]+)\/subtitles$/.exec(p))) {
    const ep = await get('SELECT id,title,episodeNumber,seriesId FROM episodes WHERE id=?', decodeURIComponent(m[1]));
    if (!ep) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    const rows = await all('SELECT id,lang,source,status,label,bytes,cueCount,firstMs,lastMs,durationMs,isLive,createdAt FROM caption_tracks WHERE episodeId=? ORDER BY lang, isLive DESC, createdAt DESC', ep.id);
    const en = rows.find((r) => r.lang === 'en' && r.isLive) || rows.find((r) => r.lang === 'en');
    return ok(res, {
      episode: ep,
      tracks: await Promise.all(rows.map(async r => ({
        ...r,
        isLive: !!r.isLive,
        firstTimecode: await captions.msToTimecode(r.firstMs),
        lastTimecode: await captions.msToTimecode(r.lastMs)
      }))),
      enCueCount: en ? (en.cueCount || 0) : 0,
    });
  }
  // ----- Make one uploaded version the live track for its language -----
  if (req.method === 'POST' && (m = /^\/subtitles\/([^/]+)\/live$/.exec(p))) {
    const t = await captions.setLiveTrack(decodeURIComponent(m[1]));
    if (!t) return err(res, 404, 'NOT_FOUND', 'Subtitle track not found');
    return ok(res, { trackId: t.id, episodeId: t.episodeId, lang: t.lang, isLive: true });
  }
  // ----- Delete one version (the live one falls back to the newest remaining) -----
  if (req.method === 'DELETE' && (m = /^\/subtitles\/([^/]+)$/.exec(p))) {
    const id = decodeURIComponent(m[1]);
    const t = await get('SELECT * FROM caption_tracks WHERE id=?', id);
    if (!t) return err(res, 404, 'NOT_FOUND', 'Subtitle track not found');
    await run('DELETE FROM caption_tracks WHERE id=?', id);
    if (t.isLive) {
      const next = await get("SELECT id FROM caption_tracks WHERE episodeId=? AND lang=? AND status='ready' ORDER BY createdAt DESC LIMIT 1", t.episodeId, t.lang);
      if (next) await run('UPDATE caption_tracks SET isLive=1 WHERE id=?', next.id);
    }
    return ok(res, { deleted: id, episodeId: t.episodeId, lang: t.lang });
  }
  // ----- The per-episode editor: one track, its cues, and its publish flag -----
  // The editor is the only writer that changes a cue's timing or wording. It
  // reads the stored WebVTT back as cues and saves them as WebVTT again, and it
  // never moves the publish flag on its own: an edit to the live track changes
  // what the player serves, an edit to a kept version stays off the air until
  // someone publishes it.
  if (req.method === 'GET' && (m = /^\/episodes\/([^/]+)\/subtitles\/([^/]+)$/.exec(p))) {
    const ep = await get('SELECT * FROM episodes WHERE id=?', decodeURIComponent(m[1]));
    if (!ep) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    const track = await captions.trackById(decodeURIComponent(m[2]));
    if (!track || track.episodeId !== ep.id) return err(res, 404, 'NOT_FOUND', 'That subtitle track is not on this episode');
    const parsed = track.vtt ? captions.cuesOf(track.vtt) : { ok: true, cues: [] };
    if (!parsed.ok) return err(res, 422, 'UNREADABLE_TRACK', 'The stored track could not be read as cues: ' + parsed.error);
    const siblings = await all('SELECT id,lang,source,label,isLive,cueCount FROM caption_tracks WHERE episodeId=? ORDER BY lang, isLive DESC, createdAt DESC', ep.id);
    return ok(res, {
      episode: {
        id: ep.id, seriesId: ep.seriesId, episodeNumber: ep.episodeNumber, title: ep.title || '',
        videoUrl: ep.videoUrl || null, durationSeconds: ep.durationSeconds || null,
        isFree: !!ep.isFree, isVipOnly: !!ep.isVipOnly,
        // preview is what the dashboard's <video> can play, or why it cannot:
        // an HLS-only episode says so instead of showing a black box.
        preview: captions.previewSource(ep),
      },
      track: {
        id: track.id, lang: track.lang, source: track.source, status: track.status,
        label: track.label || '', isLive: !!track.isLive, cueCount: track.cueCount || parsed.cues.length,
        firstMs: track.firstMs, lastMs: track.lastMs, durationMs: track.durationMs, createdAt: track.createdAt,
      },
      cues: parsed.cues,
      tracks: siblings.map((t) => ({ id: t.id, lang: t.lang, source: t.source, label: t.label || '', isLive: !!t.isLive, cueCount: t.cueCount || 0 })),
    });
  }
  // Save the cues the editor shows. The whole cue list is sent, so a deleted or
  // re-timed line is a fact in the request rather than an inference here.
  if (req.method === 'POST' && (m = /^\/episodes\/([^/]+)\/subtitles\/([^/]+)\/cues$/.exec(p))) {
    const ep = await get('SELECT id FROM episodes WHERE id=?', decodeURIComponent(m[1]));
    if (!ep) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    const track = await captions.trackById(decodeURIComponent(m[2]));
    if (!track || track.episodeId !== ep.id) return err(res, 404, 'NOT_FOUND', 'That subtitle track is not on this episode');
    const clean = captions.cleanEditorCues(body && body.cues);
    if (!clean.ok) return err(res, 400, 'VALIDATION', clean.error);
    const saved = await captions.saveTrackCues(track.id, clean.cues);
    // The same drift check the upload path runs, on the way out: a save that
    // drops or doubles half the lines is the same defect arriving through a
    // different door. It warns, it never blocks - a legitimate edit is the
    // person's call, not the server's.
    const enLive = track.lang === 'en' ? null : await captions.liveTrack(ep.id, 'en');
    const enCueCount = enLive ? (enLive.cueCount || 0) : 0;
    const cueDelta = enCueCount ? saved.cueCount - enCueCount : null;
    const driftWarning = (enCueCount && cueDelta !== null && Math.abs(cueDelta) / enCueCount > 0.25)
      ? 'This track now has ' + saved.cueCount + ' cues against ' + enCueCount + ' in the English track (' + (cueDelta > 0 ? '+' : '') + cueDelta + '). Saved, but check that the file is the one you meant.'
      : null;
    return ok(res, {
      trackId: track.id, episodeId: ep.id, lang: track.lang, isLive: !!track.isLive,
      cueCount: saved.cueCount,
      firstTimecode: captions.msToTimecode(saved.firstMs),
      lastTimecode: captions.msToTimecode(saved.lastMs),
      durationMs: saved.durationMs,
      bytes: Buffer.byteLength(saved.vtt, 'utf8'),
      enCueCount, cueDelta, warning: driftWarning,
    });
  }
  // Publish / unpublish one track. Unpublishing keeps the row, its cues and its
  // place in the version list; it only stops the player from being served it.
  if (req.method === 'POST' && (m = /^\/subtitles\/([^/]+)\/(publish|unpublish)$/.exec(p))) {
    const id = decodeURIComponent(m[1]);
    const want = m[2] === 'publish';
    const t = await captions.trackById(id);
    if (!t) return err(res, 404, 'NOT_FOUND', 'Subtitle track not found');
    if (want) {
      await captions.setLiveTrack(id);
      return ok(res, { trackId: id, episodeId: t.episodeId, lang: t.lang, isLive: true });
    }
    await captions.unpublishTrack(id);
    return ok(res, { trackId: id, episodeId: t.episodeId, lang: t.lang, isLive: false });
  }
  // Export the stored track as the file a human edits and re-imports. The bytes
  // come from the stored WebVTT, so an export is always what the player serves.
  if (req.method === 'GET' && (m = /^\/subtitles\/([^/]+)\/export$/.exec(p))) {
    const t = await captions.trackById(decodeURIComponent(m[1]));
    if (!t) return err(res, 404, 'NOT_FOUND', 'Subtitle track not found');
    if (!t.vtt) return err(res, 409, 'EMPTY_TRACK', 'This track has no cues to export yet');
    const format = url.searchParams.get('format') === 'srt' ? 'srt' : 'vtt';
    const parsed = captions.cuesOf(t.vtt);
    if (!parsed.ok) return err(res, 422, 'UNREADABLE_TRACK', parsed.error);
    const body_ = format === 'srt' ? captions.cuesToSrt(parsed.cues.map((c) => ({ startMs: c.start, endMs: c.end, text: c.text }))) : t.vtt;
    const ep = await get('SELECT episodeNumber FROM episodes WHERE id=?', t.episodeId);
    const name = `ep${(ep && ep.episodeNumber) || t.episodeId}.${t.lang}.${format}`;
    res.writeHead(200, {
      'Content-Type': format === 'srt' ? 'application/x-subrip; charset=utf-8' : 'text/vtt; charset=utf-8',
      'Content-Disposition': `attachment; filename="${name}"`,
      'Access-Control-Allow-Origin': '*',
    });
    return res.end(body_);
  }

  // Bulk: files[] = {name, content|dataBase64}; episode number and language come from the file name
  // (e.g. "12.ar.srt", "ep12_en.vtt", "EP 12 - ar.srt"); body.lang is the default language.
  // Each file is validated and reported with its own cue count, timecodes and
  // duration, and the English track's cue count for the same episode. Nothing is
  // overwritten: a file for a language that already has a live track is stored as
  // a new version that is not live, and the result says so.
  if (req.method === 'POST' && (m = /^\/series\/([^/]+)\/subtitles$/.exec(p))) {
    const sid = decodeURIComponent(m[1]);
    if (!(await get('SELECT 1 x FROM series WHERE id=?', sid))) return err(res, 404, 'NOT_FOUND', 'Series not found');
    const results = [];
    for (const f of (Array.isArray(body.files) ? body.files : []).slice(0, 400)) {
      const name = String((f && f.name) || '');
      const base = name.replace(/\.(srt|vtt|ass|ssa)$/i, '');
      const nm = /(\d+)/.exec(base);
      const lm = /(?:^|[^a-z])(ar|en|fr|es|tr|de|pt|ru|zh|ja|ko|it|hi|ur|fa|id)(?:[^a-z]|$)/i.exec(base);
      const lang = (lm ? lm[1] : String(body.lang || '')).toLowerCase();
      const row = nm ? await get('SELECT id,title,episodeNumber FROM episodes WHERE seriesId=? AND episodeNumber=?', sid, Number(nm[1])) : null;
      let raw = null; let bytes = 0;
      if (f && typeof f.dataBase64 === 'string' && f.dataBase64) {
        const buf = Buffer.from(f.dataBase64, 'base64'); bytes = buf.length;
        const dec = await captions.decodeUtf8Strict(buf);
        if (dec.error) { results.push({ name, ok: false, reason: dec.error }); continue; }
        raw = dec.text;
      } else if (f && typeof f.content === 'string') { raw = f.content; bytes = Buffer.byteLength(raw, 'utf8'); }
      const rep = raw ? await captions.subtitleReport(raw) : { ok: false, error: 'no content' };
      if (!row || !captions.LANG_RE.test(lang) || !rep.ok) {
        results.push({ name, ok: false, reason: !nm ? 'no episode number in name' : !row ? 'episode ' + nm[1] + ' not found' : !lang ? 'no language' : rep.error });
        continue;
      }
      const en = lang === 'en' ? null : await captions.liveTrack(row.id, 'en');
      const enCueCount = en ? (en.cueCount || (en.vtt ? ((await captions.subtitleReport(en.vtt)).cueCount || 0) : 0)) : 0;
      const saved = await captions.insertUploadedTrack({
        episodeId: row.id, lang, vtt: rep.vtt, label: name.slice(0, 120), bytes,
        cueCount: rep.cueCount, firstMs: rep.firstMs, lastMs: rep.lastMs, durationMs: rep.durationMs,
        makeLive: !!body.makeLive,
      });
      results.push({
        name, ok: true, episode: Number(nm[1]), lang, trackId: saved.id, isLive: saved.isLive,
        liveTrackId: ((await captions.liveTrack(row.id, lang)) || {}).id || null,
        format: rep.format, cueCount: rep.cueCount, firstTimecode: rep.firstTimecode, lastTimecode: rep.lastTimecode,
        durationMs: rep.durationMs, enCueCount, cueDelta: enCueCount ? rep.cueCount - enCueCount : null,
        warning: enCueCount && Math.abs(rep.cueCount - enCueCount) / enCueCount > 0.25 ? 'cue count is more than 25% away from the English track' : null,
      });
    }
    return ok(res, { results, saved: results.filter((r) => r.ok).length, live: results.filter((r) => r.ok && r.isLive).length });
  }
  // Bulk episode import: items[] = {episodeNumber, videoUrl, title?, thumbnailUrl?, isFree?, coinCost?}
  if (req.method === 'POST' && (m = /^\/series\/([^/]+)\/episodes\/import$/.exec(p))) {
    const sid = decodeURIComponent(m[1]);
    const sr = await get('SELECT * FROM series WHERE id=?', sid);
    if (!sr) return err(res, 404, 'NOT_FOUND', 'Series not found');
    let created = 0; let updated = 0;
    // F8 (R12 C2): skips used to be silent — feeding the endpoint items with
    // no playable URL returned created=0 with no trace of why. Every skipped
    // item is now reported back with its reason.
    const skipped = [];
    for (const it of (Array.isArray(body.items) ? body.items : []).slice(0, 1000)) {
      const n = parseInt(it && it.episodeNumber, 10);
      if (!Number.isInteger(n) || n < 1) { skipped.push({ episodeNumber: (it && it.episodeNumber) ?? null, reason: 'episodeNumber missing or not a positive integer' }); continue; }
      if (!it.videoUrl || !/^https?:\/\//i.test(String(it.videoUrl))) { skipped.push({ episodeNumber: n, reason: 'videoUrl missing or not an http(s) URL' }); continue; }
      const ex = await get('SELECT id FROM episodes WHERE seriesId=? AND episodeNumber=?', sid, n);
      const free = it.isFree === undefined ? (n <= 3 ? 1 : 0) : (it.isFree ? 1 : 0);
      const cost = Math.max(0, parseInt(it.coinCost, 10) || (free ? 0 : 10));
      if (ex) { await run('UPDATE episodes SET videoUrl=?, title=COALESCE(?,title), thumbnailUrl=COALESCE(?,thumbnailUrl) WHERE id=?', it.videoUrl, it.title || null, it.thumbnailUrl || null, ex.id); updated++; }
      else { await run('INSERT INTO episodes(id,seriesId,seasonId,seasonNumber,episodeNumber,title,videoUrl,thumbnailUrl,isFree,coinCost,isVipOnly,publishedAt,sortOrder) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)', await auth.uid(), sid, null, 1, n, it.title || ('Episode ' + n), it.videoUrl, it.thumbnailUrl || null, free, cost, 0, now(), n); created++; }
    }
    const cnt = (await get('SELECT COUNT(*) c FROM episodes WHERE seriesId=?', sid)).c;
    if (cnt > (sr.totalEpisodes || 0)) await run('UPDATE series SET totalEpisodes=? WHERE id=?', cnt, sid); await bumpCatalogue();
    return ok(res, { created, updated, skipped, totalEpisodes: Math.max(cnt, sr.totalEpisodes || 0) });
  }
    if (req.method === 'GET' && p === '/series') {
      // C3 (scale audit): this returned the entire catalogue on every call.
      // Paged now, with the total so the dashboard can show a count and ask
      // for the next page. Default page size matches the episodes list below.
      const sLimit = Math.min(500, Math.max(1, parseInt(url.searchParams.get('limit'), 10) || 500));
      const sOffset = Math.max(0, parseInt(url.searchParams.get('offset'), 10) || 0);
      const sTotal = (await get('SELECT COUNT(*) c FROM series')).c;
      const sRows = await all('SELECT * FROM series ORDER BY sortOrder LIMIT ? OFFSET ?', sLimit, sOffset);
      const sCtx = await seriesJsonContext(sRows);
      const sItems = await Promise.all(await Promise.all(sRows.map(async r => ({
        ...(await adminSeriesJson(r, sCtx)),
        sourceLinks: r.sourceLinks ? await J(r.sourceLinks) : null
      }))));
      return ok(res, { items: sItems, total: sTotal, limit: sLimit, offset: sOffset, hasMore: sOffset + sItems.length < sTotal });
    }
    if (req.method === 'POST' && p === '/series') { if (requireFields(res, body, ['slug', 'title'])) return; const cErr = countryErr(body); if (cErr) return err(res, 400, 'VALIDATION', cErr); const b = normSeries(body);
      // Relationship gate: a row that should not exist is never created. The public
      // catalogue excludes an inactive row through publishSql, so a held row is invisible
      // without any app-side filter.
      const verdict = classifyRelationship(b);
      if (verdict.decision === 'reject') { console.warn(logLine('rejected', b, verdict)); return err(res, 422, 'VALIDATION', verdict.reason); }
      // isActive is not in SER_FIELDS, so it has to be added to the column list by
      // hand for a held row; setting b.isActive alone is dropped by the filter and
      // the row lands active, which is exactly the bug case 77 caught.
      const heldForReview = verdict.decision === 'review';
      if (heldForReview) console.warn(logLine('held for review', b, verdict));
      const id = b.id || 'series-' + (b.slug || (await auth.uid())); const cols = SER_FIELDS.filter((f) => b[f] !== undefined); if (heldForReview) cols.push('isActive'); await run(`INSERT INTO series(id,${cols.join(',')},createdAt) VALUES(?,${cols.map(() => '?').join(',')},?)`, id, ...cols.map((c) => (c === 'isActive' ? 0 : b[c])), now()); await bumpCatalogue(); return ok(res, await adminSeriesJson(await get('SELECT * FROM series WHERE id=?', id)), 201); }
    if ((m = /^\/series\/([^/]+)$/.exec(p))) { const id = decodeURIComponent(m[1]); const cErr = countryErr(body); if (cErr) return err(res, 400, 'VALIDATION', cErr); const b = normSeries(body);
      if (!(await get('SELECT 1 x FROM series WHERE id=?', id))) return err(res, 404, 'NOT_FOUND', 'Series not found');
      if (req.method === 'PATCH') {
        const verdict = classifyRelationship(b);
        if (verdict.decision === 'reject') { console.warn(logLine('rejected', b, verdict)); return err(res, 422, 'VALIDATION', verdict.reason); }
        if (verdict.decision === 'review') console.warn(logLine('held for review', b, verdict));
        const cols = SER_FIELDS.filter((f) => b[f] !== undefined); if (cols.length) { await run(`UPDATE series SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...cols.map((c) => b[c]), id); await bumpCatalogue(); } return ok(res, await adminSeriesJson(await get('SELECT * FROM series WHERE id=?', id))); }
      if (req.method === 'DELETE') {
        // Nuclear audit: deleting a series used to leave its progress, comments,
        // ratings, library rows and watch history pointing at an id that no longer
        // exists. Nothing read them (every screen JOINs series or episodes), but
        // POST /series derives the id from the slug, so re-creating the same slug
        // resurrected a dead series' comments and progress onto a brand-new one.
        // Coin transactions are kept on purpose: they are the money record.
        const epIds = (await all('SELECT id FROM episodes WHERE seriesId=?', id)).map((r) => r.id);
        for (const e of epIds) {
          await run('DELETE FROM episode_progress WHERE episodeId=?', e);
          await run('DELETE FROM episode_unlocks WHERE episodeId=?', e);
          await run('DELETE FROM episode_dubs WHERE episodeId=?', e);
          await run('DELETE FROM caption_tracks WHERE episodeId=?', e);
          await run('DELETE FROM watch_events WHERE episodeId=?', e);
        }
        await run('DELETE FROM episode_progress WHERE seriesId=?', id);
        await run('DELETE FROM series_comments WHERE seriesId=?', id);
        await run('DELETE FROM series_ratings WHERE seriesId=?', id);
        await run('DELETE FROM user_series WHERE seriesId=?', id);
        await run('DELETE FROM watch_history WHERE seriesId=?', id);
        await run('DELETE FROM home_section_items WHERE seriesId=?', id);
        await run('DELETE FROM episodes WHERE seriesId=?', id);
        await run('DELETE FROM series WHERE id=?', id);
        await bumpCatalogue();
        return ok(res, { success: true, deletedEpisodes: epIds.length });
      } }
  }
  if (p.startsWith('/episodes')) {
    if (req.method === 'GET' && p === '/episodes') {
      // C3 (scale audit): the dubs lookup used to run once per episode row
      // (N+1). One IN query now, grouped in memory. The seriesId branch is
      // bounded too: a series has far fewer episodes than the catalogue cap.
      // Nuclear audit: same envelope as GET /admin/series (items, total, limit,
      // offset, hasMore) so the dashboard can show a count and page the list.
      const sid = url.searchParams.get('seriesId');
      const eLimit = Math.min(1000, Math.max(1, parseInt(url.searchParams.get('limit'), 10) || 500));
      const eOffset = Math.max(0, parseInt(url.searchParams.get('offset'), 10) || 0);
      const eTotal = sid ? (await get('SELECT COUNT(*) c FROM episodes WHERE seriesId=?', sid)).c : (await get('SELECT COUNT(*) c FROM episodes')).c;
      const rows = sid
        ? await all('SELECT * FROM episodes WHERE seriesId=? ORDER BY episodeNumber LIMIT ? OFFSET ?', sid, eLimit, eOffset)
        : await all('SELECT * FROM episodes ORDER BY seriesId, episodeNumber LIMIT ? OFFSET ?', eLimit, eOffset);
      const dubsByEpisode = new Map();
      if (rows.length) {
        const marks = rows.map(() => '?').join(',');
        for (const d of await all(`SELECT episodeId, lang, videoUrl FROM episode_dubs WHERE episodeId IN (${marks})`, ...rows.map((e) => e.id))) {
          if (!dubsByEpisode.has(d.episodeId)) dubsByEpisode.set(d.episodeId, []);
          dubsByEpisode.get(d.episodeId).push({ lang: d.lang, videoUrl: d.videoUrl });
        }
      }
      return ok(res, { items: rows.map((e) => ({ ...e, blurSegments: parseBlur(e.blurSegments), isFree: !!e.isFree, isVipOnly: !!e.isVipOnly, dubs: dubsByEpisode.get(e.id) || [] })), total: eTotal, limit: eLimit, offset: eOffset, hasMore: eOffset + rows.length < eTotal });
    }
    if (req.method === 'POST' && p === '/episodes') {
      if (requireFields(res, body, ['seriesId', 'episodeNumber'])) return;
      // Nuclear audit D-A1/A2/A3: episodeNumber reached the INSERT unchecked, so
      // "abc", -5, 0 and 1.5 were stored and served; seriesId was never checked
      // to exist, so a row could belong to no series; and two episodes could
      // share a number, which breaks the unlock ladder and "next episode".
      const epNum = Number(body.episodeNumber);
      if (!Number.isInteger(epNum) || epNum < 1) return err(res, 400, 'VALIDATION', `episodeNumber must be a whole number of 1 or more, got ${JSON.stringify(body.episodeNumber)}`);
      body.episodeNumber = epNum;
      if (!(await get('SELECT 1 x FROM series WHERE id=?', body.seriesId))) return err(res, 400, 'VALIDATION', `seriesId does not match a series: ${JSON.stringify(body.seriesId)}`);
      if (await get('SELECT id FROM episodes WHERE seriesId=? AND episodeNumber=?', body.seriesId, epNum)) return err(res, 409, 'CONFLICT', `episodeNumber ${epNum} already exists for this series`);
      await bumpCatalogue();const id = body.id || (await auth.uid());
      // A negative coinCost would make the unlock endpoint MINT coins.
      if (body.coinCost !== undefined && (!Number.isInteger(Number(body.coinCost)) || Number(body.coinCost) < 0)) return err(res, 400, 'VALIDATION', 'coinCost must be a non-negative integer');
      await run('INSERT INTO episodes(id,seriesId,seasonId,seasonNumber,episodeNumber,title,description,videoUrl,thumbnailUrl,durationSeconds,isFree,coinCost,isVipOnly,publishedAt,sortOrder) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)', id, body.seriesId, body.seasonId || null, body.seasonNumber || 1, body.episodeNumber, body.title || null, body.description || null, body.videoUrl || null, body.thumbnailUrl || null, body.durationSeconds || null, body.isFree ? 1 : 0, body.coinCost || 0, body.isVipOnly ? 1 : 0, body.publishedAt || now(), body.sortOrder || body.episodeNumber || 0);

      for (const d of body.dubs || []) {
        await run('REPLACE INTO episode_dubs(id,episodeId,lang,videoUrl) VALUES(?,?,?,?)', await auth.uid(), id, d.lang, d.videoUrl);
      }

      if (body.qualityUrls && typeof body.qualityUrls === 'object') await run('UPDATE episodes SET qualityUrls=? WHERE id=?', JSON.stringify(body.qualityUrls), id);if (Array.isArray(body.blurSegments)) await run('UPDATE episodes SET blurSegments=? WHERE id=?', JSON.stringify(cleanBlur(body.blurSegments)), id);return ok(res, await get('SELECT * FROM episodes WHERE id=?', id), 201);
    }
    if ((m = /^\/episodes\/([^/]+)$/.exec(p))) { const id = decodeURIComponent(m[1]);
      const existingEp = await get('SELECT * FROM episodes WHERE id=?', id);
      if (!existingEp) return err(res, 404, 'NOT_FOUND', 'Episode not found');
      if (body.coinCost !== undefined && (!Number.isInteger(Number(body.coinCost)) || Number(body.coinCost) < 0)) return err(res, 400, 'VALIDATION', 'coinCost must be a non-negative integer');
      // Nuclear audit D-A1/A2: the same rules on the edit path, so a rename to a
      // taken number or to "abc" is refused here too.
      if (body.episodeNumber !== undefined) {
        const n = Number(body.episodeNumber);
        if (!Number.isInteger(n) || n < 1) return err(res, 400, 'VALIDATION', `episodeNumber must be a whole number of 1 or more, got ${JSON.stringify(body.episodeNumber)}`);
        body.episodeNumber = n;
      }
      if (body.seriesId !== undefined && !(await get('SELECT 1 x FROM series WHERE id=?', body.seriesId))) return err(res, 400, 'VALIDATION', `seriesId does not match a series: ${JSON.stringify(body.seriesId)}`);
      if (body.episodeNumber !== undefined && (await get('SELECT id FROM episodes WHERE seriesId=? AND episodeNumber=? AND id<>?', body.seriesId || existingEp.seriesId, body.episodeNumber, id))) return err(res, 409, 'CONFLICT', `episodeNumber ${body.episodeNumber} already exists for this series`);
      if (req.method === 'PATCH') { if (body.qualityUrls && typeof body.qualityUrls === 'object') body.qualityUrls = JSON.stringify(body.qualityUrls); if (Array.isArray(body.blurSegments)) body.blurSegments = JSON.stringify(cleanBlur(body.blurSegments)); const F = ['seriesId', 'seasonId', 'seasonNumber', 'episodeNumber', 'title', 'description', 'videoUrl', 'thumbnailUrl', 'durationSeconds', 'coinCost', 'publishedAt', 'sortOrder', 'qualityUrls', 'blurSegments']; const cols = F.filter((f) => body[f] !== undefined); if (body.isFree !== undefined) { cols.push('isFree'); body.isFree = body.isFree ? 1 : 0; } if (body.isVipOnly !== undefined) { cols.push('isVipOnly'); body.isVipOnly = body.isVipOnly ? 1 : 0; } if (cols.length) await run(`UPDATE episodes SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...cols.map((c) => body[c]), id); if (Array.isArray(body.dubs)) {
        await run('DELETE FROM episode_dubs WHERE episodeId=?', id);

        for (const d of body.dubs) {
          await run('INSERT INTO episode_dubs(id,episodeId,lang,videoUrl) VALUES(?,?,?,?)', await auth.uid(), id, d.lang, d.videoUrl);
        }
      }
        // Changing the video changes the audio: regenerate captions so tracks
        // never stay matched to the old audio (when auto-generate is on).
        // Playability is what the ranked id cache and the browse total are built
        // from, and a PATCH can change it (videoUrl, dubs). Without this bump a
        // newly playable episode stayed out of /discover?f=ranking and the browse
        // total until the cache TTL expired.
        if (cols.length || Array.isArray(body.dubs)) await bumpCatalogue();
        return ok(res, await get('SELECT * FROM episodes WHERE id=?', id)); }
      if (req.method === 'DELETE') {
        // Nuclear audit: the same cascade for one episode. episode_progress and
        // episode_unlocks outlived their episode and nothing read them, so they only
        // surfaced when an id was reused. coin_transactions stays (money record).
        await run('DELETE FROM episode_progress WHERE episodeId=?', id);
        await run('DELETE FROM episode_unlocks WHERE episodeId=?', id);
        await run('DELETE FROM episode_dubs WHERE episodeId=?', id);
        await run('DELETE FROM caption_tracks WHERE episodeId=?', id);
        await run('DELETE FROM watch_events WHERE episodeId=?', id);
        await run('DELETE FROM episodes WHERE id=?', id);
        await bumpCatalogue();
        return ok(res, { success: true });
      } }
  }
  if (p.startsWith('/home-sections')) {
    if (req.method === 'GET' && p === '/home-sections') return ok(res, { items: await Promise.all(
      await Promise.all((await all('SELECT * FROM home_sections ORDER BY sortOrder')).map(async s => ({
        ...s,
        seriesIds: (await all('SELECT seriesId FROM home_section_items WHERE sectionId=? ORDER BY sortOrder', s.id)).map((r) => r.seriesId)
      })))
    ) });
    if (req.method === 'POST' && p === '/home-sections') { if (requireFields(res, body, ['slug', 'title', 'sectionType'])) return; const id = body.id || 'sec-' + (body.slug || (await auth.uid())); await run('INSERT INTO home_sections(id,slug,title,subtitle,titleZh,subtitleZh,sectionType,sortOrder,locale) VALUES(?,?,?,?,?,?,?,?,?)', id, body.slug, body.title, body.subtitle || null, body.titleZh || null, body.subtitleZh || null, body.sectionType, body.sortOrder || 0, body.locale || 'en'); for (const [i, sid] of (body.seriesIds || body.items || []).entries()) {
      await run('INSERT INTO home_section_items(sectionId,seriesId,sortOrder) VALUES(?,?,?)', id, sid, i + 1);
    }; return ok(res, { id }, 201); }
    if ((m = /^\/home-sections\/([^/]+)$/.exec(p))) { const id = decodeURIComponent(m[1]);
      if (req.method === 'PATCH') { const F = ['slug', 'title', 'subtitle', 'titleZh', 'subtitleZh', 'sectionType', 'sortOrder', 'locale']; const cols = F.filter((f) => body[f] !== undefined); if (cols.length) await run(`UPDATE home_sections SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...cols.map((c) => body[c]), id); if (Array.isArray(body.seriesIds || body.items)) { await run('DELETE FROM home_section_items WHERE sectionId=?', id); for (const [i, sid] of (body.seriesIds || body.items).entries()) {
        await run('INSERT INTO home_section_items(sectionId,seriesId,sortOrder) VALUES(?,?,?)', id, sid, i + 1);
      }; } return ok(res, { success: true }); }
      if (req.method === 'DELETE') { await run('DELETE FROM home_section_items WHERE sectionId=?', id); await run('DELETE FROM home_sections WHERE id=?', id); return ok(res, { success: true }); } }
  }
  if (req.method === 'GET' && p === '/users') {
    // Paged with the same envelope as GET /admin/series and /admin/episodes (items,
    // total, limit, offset, hasMore). It used to stop at 500 rows with no count, so
    // the dashboard could not tell a full page from the whole table. No params still
    // means the first 500, which is what every existing caller gets.
    const search = (url.searchParams.get('q') || url.searchParams.get('search') || '').trim();
    const uLimit = Math.min(1000, Math.max(1, parseInt(url.searchParams.get('limit'), 10) || 500));
    const uOffset = Math.max(0, parseInt(url.searchParams.get('offset'), 10) || 0);
    const where = search ? ' WHERE (email LIKE ? OR name LIKE ?)' : '';
    const args = search ? ['%' + likeEscape(search) + '%', '%' + likeEscape(search) + '%'] : [];
    const uTotal = (await get(`SELECT COUNT(*) c FROM users${where}`, ...args)).c;
    const rows = await all(`SELECT * FROM users${where} ORDER BY createdAt DESC, id DESC LIMIT ? OFFSET ?`, ...args, uLimit, uOffset);
    // One query for the page's devices instead of one per row.
    const devicesByUser = new Map();
    if (rows.length) {
      const marks = rows.map(() => '?').join(',');
      for (const d of await all(`SELECT * FROM user_devices WHERE userId IN (${marks})`, ...rows.map((u) => u.id))) {
        if (!devicesByUser.has(d.userId)) devicesByUser.set(d.userId, []);
        devicesByUser.get(d.userId).push(d);
      }
    }
    return ok(res, {
      items: rows.map((u) => ({ ...adminUserJson(u), devices: devicesByUser.get(u.id) || [] })),
      total: uTotal, limit: uLimit, offset: uOffset, hasMore: uOffset + rows.length < uTotal,
    });
  }
  if (req.method === 'GET' && (m = /^\/users\/([^/]+)\/summary$/.exec(p))) {
    const u = await get('SELECT * FROM users WHERE id=?', decodeURIComponent(m[1]));
    if (!u) return err(res, 404, 'NOT_FOUND', 'User not found');
    const cnt = async sql => (await get(sql, u.id)).c;
    return ok(res, { user: adminUserJson(u),
      favorites: await cnt('SELECT COUNT(*) c FROM user_series WHERE userId=? AND favorite=1'),
      following: await cnt('SELECT COUNT(*) c FROM user_series WHERE userId=? AND following=1'),
      liked: await cnt('SELECT COUNT(*) c FROM user_series WHERE userId=? AND liked=1'),
      historyEntries: await cnt('SELECT COUNT(*) c FROM watch_history WHERE userId=?'),
      unlocks: await cnt('SELECT COUNT(*) c FROM episode_unlocks WHERE userId=?'),
      coinBalance: u.coinBalance,
      recentTransactions: await all('SELECT * FROM coin_transactions WHERE userId=? ORDER BY createdAt DESC, id DESC LIMIT 10', u.id) });
  }
  if (req.method === 'DELETE' && (m = /^\/users\/([^/]+)$/.exec(p))) {
    const uidToDelete = decodeURIComponent(m[1]);
    if (!(await get('SELECT 1 x FROM users WHERE id=?', uidToDelete))) return err(res, 404, 'NOT_FOUND', 'User not found');
    await tx(async q => { await deleteUserRows(uidToDelete); await q.run('DELETE FROM users WHERE id=?', uidToDelete); });
    return ok(res, { success: true });
  }
  if (req.method === 'POST' && (m = /^\/users\/([^/]+)\/coins$/.exec(p))) {
    const u = await get('SELECT * FROM users WHERE id=?', decodeURIComponent(m[1]));
    if (!u) return err(res, 404, 'NOT_FOUND', 'User not found');
    // parseInt('abc') is NaN and coinBalance+NaN corrupts the account to NULL
    // (security audit AD6); reject non-integers and absurd magnitudes.
    const amount = Number(body.amount);
    if (!Number.isInteger(amount) || Math.abs(amount) > 1e9) return err(res, 400, 'VALIDATION', 'amount must be an integer between -1000000000 and 1000000000');
    const bal = await grantCoins(u.id, amount, 'admin_adjust', null);
    return ok(res, { success: true, balance: bal });
  }
  if (req.method === 'POST' && (m = /^\/users\/([^/]+)\/vip$/.exec(p))) {
    if (!(await get('SELECT 1 x FROM users WHERE id=?', decodeURIComponent(m[1])))) return err(res, 404, 'NOT_FOUND', 'User not found');
    await run('UPDATE users SET isPro=? WHERE id=?', body.isVip ? 1 : 0, decodeURIComponent(m[1]));
    return ok(res, { success: true });
  }
  // The sent-broadcast list reads push_log, which is what broadcastNow writes
  // for every send. It used to read `broadcasts`, a table nothing writes any
  // more: the only writer was the duplicate /admin/notifications/broadcast
  // route D17 removed, so the admin list was empty after every real send.
  if (req.method === 'GET' && p === '/notifications') {
    // Same envelope as the other admin lists. No params still means the newest 200.
    const nLimit = Math.min(500, Math.max(1, parseInt(url.searchParams.get('limit'), 10) || 200));
    const nOffset = Math.max(0, parseInt(url.searchParams.get('offset'), 10) || 0);
    const nTotal = (await get('SELECT COUNT(*) c FROM push_log')).c;
    const nRows = await all('SELECT * FROM push_log ORDER BY createdAt DESC, id DESC LIMIT ? OFFSET ?', nLimit, nOffset);
    return ok(res, { items: nRows, total: nTotal, limit: nLimit, offset: nOffset, hasMore: nOffset + nRows.length < nTotal });
  }
  // D17: POST /notifications/broadcast was a second path for the same
  // behaviour as POST /push/send (broadcastNow) and had no caller - the admin
  // panel sends through /push/send. Two paths for one broadcast is how the
  // inbox and the push list drift apart, so the duplicate is gone.
  if (await extensions.dispatch('admin', { req, res, url, body, path: p, method: req.method })) return;
  return err(res, 404, 'NOT_FOUND', `No admin route ${req.method} ${p}`);
}
module.exports = { handle, adminHandle, err, runScheduledPush };
