'use strict';
const crypto = require('node:crypto');
const { all, get, run, tx, DB_PATH } = require('./db');
const { putThumb } = require('./thumbs');
const auth = require('./auth');
const settings = require('./settings');
const captions = require('./captions');
const searchRank = require('./search_rank');
const heroDefaults = require('./hero_defaults');
const APP_VERSION = '1.1.11+37'; // the app build this API is wired to; scripts/check-wiring.mjs compares it with pubspec.yaml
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

function ok(res, data, status = 200) { send(res, status, { data }); }
function err(res, status, code, message) { send(res, status, { error: { code, message } }); }
function send(res, status, obj) {
  const body = JSON.stringify(obj);
  res.writeHead(status, { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*', 'Access-Control-Expose-Headers': 'X-Server-Time-Ms', 'X-Server-Time-Ms': String(Date.now()), 'Access-Control-Allow-Headers': 'Authorization, Content-Type, X-Platform, X-Locale, X-App-Version, X-Device-Id, X-Admin-Token', 'Access-Control-Allow-Methods': 'GET,POST,PATCH,DELETE,OPTIONS' });
  res.end(body);
}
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
  if (day !== today() || exp < Math.floor(Date.now() / 1000)) return null;
  return { slot, iat };
}
// ---- serializers (exact app model fields) ----
// ---- Phase 2 helpers: XP/levels, streaks, events, missions, daily events ----
const referralCodeFor = (id) => 'HD' + crypto.createHash('sha256').update(String(id)).digest('hex').slice(0, 10).toUpperCase();
/** VIP is effective only while the subscription has not expired. */
const isPro = (u) => !!u && !!u.isPro && !(u.subscriptionExpirationDate && u.subscriptionExpirationDate < now());
const xpForLevel = (L) => 100 * (L - 1) * (L - 1);
function levelFromXp(xp) { let L = 1; while (xpForLevel(L + 1) <= (xp || 0)) L++; return L; }
function awardXp(userId, n) { if (n) run('UPDATE users SET xp=COALESCE(xp,0)+? WHERE id=?', n, userId); }
function dateShift(isoDate, days) { const d = new Date(isoDate + 'T00:00:00Z'); d.setUTCDate(d.getUTCDate() + days); return d.toISOString().slice(0, 10); }
function checkinDateSet(userId) { return new Set(all('SELECT claimDate FROM checkins WHERE userId=?', userId).map((r) => r.claimDate)); }
function dayDiff(a, b) { return Math.round((Date.parse(a + 'T00:00:00Z') - Date.parse(b + 'T00:00:00Z')) / 86400e3); }
/**
 * Streak run anchored at `endDate`, WITH the 1-day grace (CODE_READINESS
 * item 5): walking backwards, a single missed day inside the run is
 * forgiven — it pauses the streak instead of resetting it, and the missed
 * day does NOT count toward the streak length. A second missed day ends
 * the run. Returns {streak (claimed days only), gapUsed}.
 */
function streakRun(userId, endDate) {
  const set = checkinDateSet(userId);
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
function lastClaimDate(userId) { const r = get('SELECT MAX(claimDate) d FROM checkins WHERE userId=?', userId); return r ? r.d : null; }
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
function streakStatus(userId) {
  const t = today();
  const last = lastClaimDate(userId);
  if (!last) return { streak: 0, alive: false, gapUsed: false, daysSinceLastClaim: null, graceAvailable: false, streakAtRisk: false, claimedToday: false };
  const gap = dayDiff(t, last);
  const run = streakRun(userId, last);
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
function currentStreak(userId) { return streakStatus(userId).streak; }
/** Streak (claimed days) as it stood before today's check-in — the ladder position base. */
function streakBeforeToday(userId) {
  const last = lastClaimDate(userId);
  if (!last) return 0;
  const gap = dayDiff(today(), last);
  if (gap < 1 || gap > 2) return 0; // claimed today (guarded by caller) or 2+ days missed -> reset
  return streakRun(userId, last).streak;
}
function activeEvent() {
  const t = now();
  // NULL bounds are open-ended (an event with no end date must still fire).
  return get('SELECT * FROM events WHERE active=1 AND (startsAt IS NULL OR startsAt<=?) AND (endsAt IS NULL OR endsAt>=?) ORDER BY multiplier DESC LIMIT 1', t, t) || null;
}
function eventMultiplier() { const e = activeEvent(); return e ? e.multiplier : 1; }
function bumpDailyEvent(userId, metric, n = 1) {
  run('INSERT INTO user_daily_events(userId,eventDate,metric,count) VALUES(?,?,?,?) ON CONFLICT(userId,eventDate,metric) DO UPDATE SET count=count+excluded.count', userId, today(), metric, n);
}
function dailyEventCount(userId, metric) { const r = get('SELECT count FROM user_daily_events WHERE userId=? AND eventDate=? AND metric=?', userId, today(), metric); return r ? r.count : 0; }
function missionProgress(userId, mission) {
  if (mission.metric === 'watch_episodes') return get('SELECT COUNT(DISTINCT episodeId) c FROM watch_events WHERE userId=? AND eventDate=?', userId, today()).c;
  if (mission.metric === 'watch_minutes') { const r = get('SELECT seconds FROM watch_time_daily WHERE userId=? AND watchDate=?', userId, today()); return r ? Math.floor(r.seconds / 60) : 0; }
  if (mission.metric === 'likes' || mission.metric === 'shares') return dailyEventCount(userId, mission.metric);
  if (mission.metric === 'checkin') return get('SELECT 1 x FROM checkins WHERE userId=? AND claimDate=?', userId, today()) ? 1 : 0;
  return 0;
}
// Retention multiplier: loyal viewers earn more per watched block. +X% per check-in streak day
// (capped) plus +Y% per level above 1 (levels come from XP = more watching).
function retentionBonusPct(userId) {
  try {
    const streak = streakRun(userId, today()).streak || 0;
    const u = get('SELECT xp FROM users WHERE id=?', userId);
    const level = levelFromXp(u ? u.xp : 0);
    const streakPct = Math.min(settings.getSetting('watch_streak_bonus_cap_pct'), streak * settings.getSetting('watch_streak_bonus_pct_per_day'));
    return Math.max(0, streakPct + Math.max(0, level - 1) * settings.getSetting('watch_level_bonus_pct_per_level'));
  } catch { return 0; }
}
function watchTimeState(userId) {
  const row = get('SELECT * FROM watch_time_daily WHERE userId=? AND watchDate=?', userId, today());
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
  const bonusPct = retentionBonusPct(userId);
  const claimableCoins = Math.max(0, Math.min(Math.round(unclaimedBlocks * perBlock * eventMultiplier() * (1 + bonusPct / 100)), cap - paidCoins));
  return { bonusPct, seconds, blocksClaimed, paidCoins, minutesToday, totalBlocks, unclaimedBlocks, alreadyPaid: paidCoins, claimableCoins, perBlock, blockMinutes, cap };
}

function userJson(u) {
  const xp = u.xp || 0;
  // Round 4: the synced consent record (PATCH /auth/me 'consent'), parsed
  // back out of its JSON column; null until the app syncs one.
  let consent = null;
  if (u.consentJson) { try { consent = JSON.parse(u.consentJson); } catch { consent = null; } }
  return { id: u.id, firebaseUid: u.firebaseUid, email: u.email, name: u.name, displayName: u.name, image: u.image, photoUrl: u.image,
    deviceId: u.deviceId, isGuest: !!u.isGuest, isAnonymous: !!u.isGuest, isPro: isPro(u), isVip: isPro(u),
    coinBalance: u.coinBalance, autoplayNext: !!u.autoplayNext, videoQuality: u.videoQuality || 'auto',
    notificationsEnabled: u.notificationsEnabled == null ? true : !!u.notificationsEnabled,
    subscriptionExpirationDate: u.subscriptionExpirationDate, platform: u.platform, appVersion: u.appVersion, locale: u.locale,
    referralCode: u.referralCode || referralCodeFor(u.id), xp, level: levelFromXp(xp), consent,
    createdAt: u.createdAt, updatedAt: u.updatedAt, linkedAt: u.linkedAt || u.updatedAt };
}
// Validates (by magic bytes) and stores an uploaded JPEG/PNG/WebP in the thumbs folder.
async function broadcastNow({ title, text, deepLink, imageUrl }) {
  const t = now(); let inbox = 0;
  const payloadJson = deepLink ? JSON.stringify({ deepLink, ...(deepLink.startsWith('series:') ? { contentId: deepLink.slice(7) } : {}) }) : null;
  for (const u of all('SELECT id FROM users')) { run('INSERT INTO notifications(id,userId,type,title,body,imageUrl,payload,createdAt) VALUES(?,?,?,?,?,?,?,?)', auth.uid(), u.id, 'broadcast', title, text, imageUrl || null, payloadJson, t); inbox++; }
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
      run('INSERT INTO push_log(id,title,body,deepLink,imageUrl,inboxCount,pushSent,detail,createdAt) VALUES(?,?,?,?,?,?,?,?,?)', auth.uid(), title, text, deepLink || null, imageUrl || null, inbox, push.sent ? 1 : 0, JSON.stringify(push), t);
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
function bubbleEnsureTable() {
  run('CREATE TABLE IF NOT EXISTS bubble_notifications(id TEXT PRIMARY KEY, userId TEXT NOT NULL, slot TEXT NOT NULL, dueAt TEXT NOT NULL, status TEXT NOT NULL, createdAt TEXT NOT NULL, UNIQUE(userId, slot))');
}
/** Works out which users are due a coin-bubble notification for the current slot and records them. No-op when the flag is off. */
function runBubbleNotifyJob() {
  const c = bubbleNotifyCfg();
  if (!c.enabled) return { ran: false };
  const d = new Date(); const slotIdx = Math.floor(d.getHours() / c.cadenceHours);
  const slotStart = new Date(d.getFullYear(), d.getMonth(), d.getDate(), slotIdx * c.cadenceHours, 0, 0, 0);
  if (d - slotStart > BUBBLE_TICK_WINDOW_MS) return { ran: false, reason: 'outside slot start window' };
  bubbleEnsureTable();
  const slot = today() + '#' + slotIdx; const dueAt = slotStart.toISOString();
  const quietSince = new Date(slotStart.getTime() - c.quietHours * 3600e3).toISOString();
  const users = all("SELECT u.id id, COALESCE((SELECT MAX(lastSeenAt) FROM user_devices v WHERE v.userId=u.id), u.updatedAt) seen FROM users u WHERE COALESCE(u.notificationsEnabled,1)=1 AND NOT EXISTS (SELECT 1 FROM bubble_notifications b WHERE b.userId=u.id AND b.slot=?)", slot);
  let due = 0, suppressed = 0;
  tx(() => { for (const u of users) {
    const recent = u.seen && u.seen > quietSince; // opened the app inside the quiet window before the drop: no notification
    run('INSERT OR IGNORE INTO bubble_notifications(id,userId,slot,dueAt,status,createdAt) VALUES(?,?,?,?,?,?)', auth.uid(), u.id, slot, dueAt, recent ? 'suppressed' : 'due', now());
    recent ? suppressed++ : due++;
  } });
  return { ran: true, slot, due, suppressed };
}
/** Sends scheduled pushes whose time has come. Called every 30 s from server.js. */
async function runScheduledPush() {
  const due = all("SELECT * FROM scheduled_push WHERE status='pending' AND sendAt <= ? ORDER BY sendAt LIMIT 5", now());
  for (const d of due) {
    run("UPDATE scheduled_push SET status='sending' WHERE id=?", d.id);
    try {
      const r = await broadcastNow({ title: d.title, text: d.body, deepLink: d.deepLink || '', imageUrl: d.imageUrl || '' });
      run("UPDATE scheduled_push SET status='sent', detail=? WHERE id=?", JSON.stringify(r.push), d.id);
    } catch (e) { run("UPDATE scheduled_push SET status='failed', detail=? WHERE id=?", String(e.message).slice(0, 200), d.id); }
  }
  try { runBubbleNotifyJob(); } catch (e) { console.error('[bubble] job failed', e && e.message); }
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
  // Workers build: no filesystem — the bytes go to the blobs table in DO SQLite
  // and are served by GET /thumbs/<name>. Same public contract as before.
  return putThumb(buf, prefix, kind);
}
function sponsorJson(s) { return { id: s.id, name: s.name, logoUrl: absUrl(s.logoUrl), linkUrl: s.linkUrl || null, area: s.area, seriesId: s.seriesId || null, sortOrder: s.sortOrder, active: !!s.active, showInPlayer: !!s.showInPlayer, body: s.body || null, episodeNumber: s.episodeNumber || null, atSeconds: s.atSeconds || 0, position: s.position || 'bottom-right', durationSeconds: 3 }; }
function genreJson(g) { return { id: g.id, slug: g.slug, name: g.name, description: g.description, iconUrl: g.iconUrl, colorHex: g.colorHex, sortOrder: g.sortOrder }; }
const PUBLIC_BASE = (process.env.PUBLIC_BASE_URL || process.env.RENDER_EXTERNAL_URL || '').replace(/\/$/, '');
const absUrl = (u) => (u && u.startsWith('/') && PUBLIC_BASE ? PUBLIC_BASE + u : u);
function seriesJson(s) {
  const g = s.genreId ? get('SELECT * FROM genres WHERE id=?', s.genreId) : null;
  return { id: s.id, slug: s.slug, title: s.title, synopsis: s.synopsis, tagline: s.tagline, coverImageUrl: absUrl(s.coverImageUrl), heroImageUrl: absUrl(s.heroImageUrl),
    trailerUrl: s.trailerUrl, gradientStart: s.gradientStart, gradientEnd: s.gradientEnd, genreId: s.genreId,
    genre: g ? genreJson(g) : null, genreName: g ? g.name : null, releaseYear: s.releaseYear, totalEpisodes: s.totalEpisodes, totalSeasons: s.totalSeasons,
    language: s.language || 'en', dubLanguages: J(s.dubLanguages), isVipOnly: !!s.isVipOnly, isExclusive: !!s.isExclusive, isNew: !!s.isNew, isHot: !!s.isHot,
    isCompleted: !!s.isCompleted, isDubbed: !!s.isDubbed, viewCount: s.viewCount, likeCount: s.likeCount, ratingAvg: s.ratingAvg, ratingCount: s.ratingCount,
    rankScore: s.rankScore, isFeatured: !!s.isFeatured, sortOrder: s.sortOrder, tags: J(s.tags),
    titleAr: s.titleAr || null, titleEn: s.titleEn || null, titleZh: s.titleZh || null, synopsisAr: s.synopsisAr || null, synopsisEn: s.synopsisEn || null, synopsisZh: s.synopsisZh || null };
}

// ---- App 1.1 dashboard settings (hero_json) ----
const heroCfg = () => { try { const o = JSON.parse(settings.getSetting('hero_json') || '{}'); return o && typeof o === 'object' ? o : {}; } catch { return {}; } };
const HERO_LADDER = [{ upToPct: 33, price: 30 }, { upToPct: 66, price: 45 }, { upToPct: 90, price: 60 }, { upToPct: 100, price: 45 }];
const heroFree = () => { const n = (heroCfg().unlock || {}).freeEpisodes; return Number.isInteger(n) && n >= 0 ? n : settings.getSetting('free_episodes_count'); };
const heroSequential = () => (heroCfg().unlock || {}).sequential !== false;
// Price of an episode: its own explicit price wins; else the position ladder (hero.unlock.ladder).
function epPrice(e, total) {
  if (e.coinCost != null && e.coinCost > 0) return e.coinCost;
  if ((e.episodeNumber || 0) <= heroFree()) return 0;
  let ladder = (heroCfg().unlock || {}).ladder;
  if (!Array.isArray(ladder) || !ladder.length) ladder = HERO_LADDER;
  ladder = ladder.filter((s) => s && Number.isFinite(s.upToPct) && Number.isFinite(s.price)).sort((a, b) => a.upToPct - b.upToPct);
  if (!ladder.length) return sUnlockCost();
  const pct = ((e.episodeNumber || 1) * 100) / Math.max(1, total || 1);
  for (const st of ladder) if (pct <= st.upToPct) return st.price;
  return ladder[ladder.length - 1].price;
}
const seriesTotal = (seriesId) => { const r = get('SELECT totalEpisodes FROM series WHERE id=?', seriesId); return r ? r.totalEpisodes : 0; };
// First N episodes of every series are free (dashboard: free_episodes_count); isFree still wins per episode.
const isFreeEp = (e) => !!e.isFree || (e.episodeNumber || 0) <= heroFree();
function episodeJson(e, user, seriesRow) {
  // isUnlocked must mirror the playback gate EXACTLY: an episode the server
  // would refuse to play (403) must never serialize as unlocked — the client
  // renders its lock from !isUnlocked. (USER_EVALUATION J2: the VIP-only
  // series' seeded ep1-2 carry isFree=1 and came back isUnlocked=true for
  // non-VIP users while GET playback returned 403 VIP_REQUIRED.)
  const premiumMode = settings.getSetting('premium_playback_mode');
  let unlocked;
  if (premiumMode === 'all_playback' && !isPro(user)) {
    unlocked = false; // playback currently requires VIP for everything
  } else {
    const s = seriesRow !== undefined ? seriesRow
      : (e.seriesId ? get('SELECT isVipOnly FROM series WHERE id=?', e.seriesId) : null);
    const vipGate = premiumMode !== 'disabled' && !!(e.isVipOnly || (s && s.isVipOnly));
    if (vipGate) unlocked = isPro(user); // passing the VIP gate also skips the coin gate in playback
    else unlocked = isFreeEp(e) || !!(user && get('SELECT 1 x FROM episode_unlocks WHERE userId=? AND episodeId=?', user.id, e.id));
  }
  return { id: e.id, seriesId: e.seriesId, seasonId: e.seasonId, seasonNumber: e.seasonNumber, episodeNumber: e.episodeNumber, title: e.title,
    description: e.description, thumbnailUrl: absUrl(e.thumbnailUrl), durationSeconds: e.durationSeconds, isFree: isFreeEp(e), coinCost: isFreeEp(e) ? 0 : epPrice(e, seriesRow && seriesRow.totalEpisodes !== undefined ? seriesRow.totalEpisodes : seriesTotal(e.seriesId)),
    isVipOnly: !!e.isVipOnly, isUnlocked: !!unlocked, publishedAt: e.publishedAt, viewCount: e.viewCount, sortOrder: e.sortOrder };
}
function grantCoins(userId, amount, type, refId) {
  run('UPDATE users SET coinBalance=coinBalance+? WHERE id=?', amount, userId);
  const u = get('SELECT coinBalance FROM users WHERE id=?', userId);
  run('INSERT INTO coin_transactions(id,userId,amount,type,refId,balanceAfter,createdAt) VALUES(?,?,?,?,?,?,?)', auth.uid(), userId, amount, type, refId || null, u.coinBalance, now());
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
function applyOrderEntitlement(order, { vipExpiresAt = null } = {}) {
  if (order.kind === 'coins') {
    // FIX-2 V4: grant EXACTLY the catalog amount for a known coin product;
    // an unknown coin product grants 0 (never parse arbitrary trailing
    // digits — 'coins_999999999' previously minted 999,999,999 coins).
    const entry = PRODUCT_CATALOG[String(order.productId || '')];
    const coins = entry && entry.kind === 'coins' ? entry.coins : 0;
    if (coins > 0) grantCoins(order.userId, coins, 'purchase', order.id);
    return;
  }
  const exp = vipExpiresAt || new Date(Date.now() + 30 * 86400e3).toISOString();
  run('UPDATE users SET isPro=1, subscriptionExpirationDate=? WHERE id=?', exp, order.userId);
}
/** Insert an order row and apply its entitlement atomically. */
function recordOrder({ userId, provider, productId, kind, amountCents = 0, currency = 'USD', status = 'paid', revenueCatTransactionId = null, vipExpiresAt = null }) {
  // SIM-B F2 support: VIP orders expose the real period end. It is the
  // store event's expiration when known; for a PAID order without one
  // (admin manual grants) it is the expiry applyOrderEntitlement will
  // actually apply (+30 days), computed here so both stay identical.
  const periodEnd = kind === 'vip'
    ? (vipExpiresAt || (status === 'paid' ? new Date(Date.now() + 30 * 86400e3).toISOString() : null))
    : null;
  const order = { id: auth.uid(), userId, provider, productId, kind, amountCents: sanitizeAmountCents(amountCents), currency, status, revenueCatTransactionId, periodEnd, createdAt: now() };
  tx(() => {
    run('INSERT INTO orders(id,userId,provider,productId,kind,amountCents,currency,status,revenueCatTransactionId,periodEnd,createdAt) VALUES(?,?,?,?,?,?,?,?,?,?,?)',
      order.id, order.userId, order.provider, order.productId, order.kind, order.amountCents, order.currency, order.status, order.revenueCatTransactionId, order.periodEnd, order.createdAt);
    if (status === 'paid') applyOrderEntitlement(order, { vipExpiresAt: periodEnd });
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
function forYouSeries(user, max = 10) {
  const trending = () => all('SELECT * FROM series ORDER BY rankScore DESC, viewCount DESC LIMIT ?', max);
  if (!user) return trending();
  const affinity = new Map(); // genreId -> weight
  const bump = (genreId, w) => { if (genreId) affinity.set(genreId, (affinity.get(genreId) || 0) + w); };
  for (const r of all(`SELECT sr.genreId g, COUNT(*) c, SUM(ep.completed) done FROM episode_progress ep
      JOIN episodes e ON e.id=ep.episodeId JOIN series sr ON sr.id=e.seriesId
      WHERE ep.userId=? GROUP BY sr.id`, user.id))
    bump(r.g, r.c + 2 * (r.done || 0));
  for (const r of all('SELECT sr.genreId g FROM watch_history wh JOIN series sr ON sr.id=wh.seriesId WHERE wh.userId=?', user.id)) bump(r.g, 1);
  for (const r of all('SELECT sr.genreId g, us.favorite, us.following, us.liked FROM user_series us JOIN series sr ON sr.id=us.seriesId WHERE us.userId=?', user.id))
    bump(r.g, (r.favorite ? 2 : 0) + (r.following ? 2 : 0) + (r.liked ? 1 : 0));
  if (!affinity.size) return trending();
  const completed = new Set(all(`SELECT ep.seriesId sid FROM episode_progress ep WHERE ep.userId=? AND ep.completed=1
      GROUP BY ep.seriesId HAVING COUNT(DISTINCT ep.episodeId) >= (SELECT COUNT(*) FROM episodes e WHERE e.seriesId=ep.seriesId)`, user.id).map((r) => r.sid));
  return all('SELECT * FROM series')
    .filter((s) => !completed.has(s.id))
    .sort((a, b) => ((affinity.get(b.genreId) || 0) - (affinity.get(a.genreId) || 0))
      || (b.rankScore - a.rankScore) || (b.viewCount - a.viewCount))
    .slice(0, max);
}
function touchDevice(req, user) {
  const platform = req.headers['x-platform'], appVersion = req.headers['x-app-version'], locale = req.headers['x-locale'], deviceId = req.headers['x-device-id'];
  if (!user) return;
  if (platform || appVersion || locale || deviceId) {
    run('UPDATE users SET platform=COALESCE(?,platform), appVersion=COALESCE(?,appVersion), locale=COALESCE(?,locale), deviceId=COALESCE(?,deviceId), updatedAt=? WHERE id=?',
      platform || null, appVersion || null, locale || null, deviceId || null, now(), user.id);
    if (deviceId) run(`INSERT INTO user_devices(userId,deviceId,platform,appVersion,locale,lastSeenAt) VALUES(?,?,?,?,?,?)
      ON CONFLICT(userId,deviceId) DO UPDATE SET platform=excluded.platform, appVersion=excluded.appVersion, locale=excluded.locale, lastSeenAt=excluded.lastSeenAt`,
      user.id, deviceId, platform || null, appVersion || null, locale || null, now());
  }
}
function requireAuth(req, res) {
  const m = /^Bearer\s+(.+)$/i.exec(req.headers.authorization || '');
  const p = m && auth.verify(m[1]);
  if (!p || p.type !== 'access') { err(res, 401, 'UNAUTHORIZED', 'Missing or invalid access token'); return null; }
  const user = get('SELECT * FROM users WHERE id=?', p.sub);
  if (!user) { err(res, 401, 'UNAUTHORIZED', 'User not found'); return null; }
  touchDevice(req, user);
  return get('SELECT * FROM users WHERE id=?', user.id);
}
function optionalAuth(req) {
  const m = /^Bearer\s+(.+)$/i.exec(req.headers.authorization || '');
  const p = m && auth.verify(m[1]);
  return p && p.type === 'access' ? get('SELECT * FROM users WHERE id=?', p.sub) : null;
}
function taskProgress(userId, t) {
  // watch_episodes counts distinct EPISODES actually watched (watch_events),
  // matching the identically-named mission metric — it previously counted
  // distinct series, which contradicted the task titles and the mission.
  if (t.actionType === 'watch_episodes') return get('SELECT COUNT(DISTINCT episodeId) c FROM watch_events WHERE userId=?', userId).c;
  if (t.actionType === 'collect_series') return get('SELECT COUNT(*) c FROM user_series WHERE userId=? AND favorite=1', userId).c;
  const done = get('SELECT 1 x FROM user_reward_tasks WHERE userId=? AND slug=?', userId, t.slug);
  return done ? t.target : 0;
}
/** Every per-user table that holds account state (used by relink + deletion). */
const USER_TABLES = ['refresh_tokens', 'user_devices', 'user_series', 'watch_history', 'episode_progress', 'episode_unlocks', 'coin_transactions', 'checkins', 'user_reward_tasks', 'ad_rewards', 'notifications', 'wheel_spins', 'chest_claims', 'watch_time_daily', 'watch_events', 'watch_progress', 'share_events', 'user_daily_events', 'mission_claims', 'orders'];
function deleteUserRows(userId) { for (const t of USER_TABLES) run(`DELETE FROM ${t} WHERE userId=?`, userId); }

function rewardsState(user) {
  const claimedToday = !!get('SELECT 1 x FROM checkins WHERE userId=? AND claimDate=?', user.id, today());
  // The 7-day ladder follows the streak WITH the 1-day grace (streakStatus):
  // one missed day pauses it, 2+ missed days restart it at Day 1 — it
  // previously advanced on lifetime claim count, so a broken streak never
  // reset the ladder.
  const streakNow = currentStreak(user.id);
  const cyclePos = claimedToday ? (streakNow - 1) % 7 : streakNow % 7; // days of this cycle already claimed before today
  const currentDay = cyclePos + 1;
  const days = sCheckin().map((coins, i) => ({
    dayIndex: i + 1, coins,
    claimed: (i + 1) <= cyclePos || (claimedToday && i + 1 === currentDay),
    isToday: i + 1 === currentDay,
  }));
  const tasks = all('SELECT * FROM reward_tasks WHERE COALESCE(active,1)=1 ORDER BY sortOrder').map((t) => {
    const completed = !!get('SELECT 1 x FROM user_reward_tasks WHERE userId=? AND slug=?', user.id, t.slug);
    const isMilestone = t.actionType === 'watch_episodes' || t.actionType === 'collect_series';
    const progress = completed ? t.target : taskProgress(user.id, t);
    // One-shot starter tasks (connect_email, rate_app, ...) are claimable immediately;
    // milestone tasks become eligible only when progress reaches the target.
    const eligible = !completed && (isMilestone ? progress >= t.target : true);
    return { slug: t.slug, title: t.title, description: t.description, coins: t.coins, actionType: t.actionType, sortOrder: t.sortOrder, completed, progress, target: t.target, eligible };
  });
  // ---- Phase 2 extensions (existing fields above are unchanged) ----
  const fresh = get('SELECT * FROM users WHERE id=?', user.id) || user;
  const xp = fresh.xp || 0; const level = levelFromXp(xp);
  const spinRow = get('SELECT * FROM wheel_spins WHERE userId=? AND spinDate=?', user.id, today());
  const freePerDay = settings.getSetting('wheel_free_spins_per_day');
  const spinsLeft = Math.max(0, freePerDay - (spinRow ? spinRow.freeUsed : 0));
  const distinctToday = get('SELECT COUNT(DISTINCT episodeId) c FROM watch_events WHERE userId=? AND eventDate=?', user.id, today()).c;
  const chests = settings.getSetting('chest_milestones').map((ms) => ({
    id: 'chest_' + ms.threshold, threshold: ms.threshold, coins: ms.coins,
    claimed: !!get('SELECT 1 x FROM chest_claims WHERE userId=? AND chestDate=? AND threshold=?', user.id, today(), ms.threshold),
    unlocked: distinctToday >= ms.threshold,
  }));
  const wt = watchTimeState(user.id);
  const missions = settings.getSetting('missions_enabled')
    ? all('SELECT * FROM missions WHERE COALESCE(active,1)=1 ORDER BY sortOrder').map((ms) => {
      const progress = missionProgress(user.id, ms);
      return { slug: ms.slug, title: ms.title, description: ms.description, coins: ms.coins, progress, target: ms.target,
        completed: progress >= ms.target,
        claimed: !!get('SELECT 1 x FROM mission_claims WHERE userId=? AND slug=? AND claimDate=?', user.id, ms.slug, today()) };
    }) : [];
  const ev = activeEvent();
  const streakInfo = streakStatus(user.id);
  return { coinBalance: fresh.coinBalance, claimedToday, currentDay, days, tasks,
    // Streak grace (item 5): the app warns when streakAtRisk is true and can
    // advertise the free miss while graceAvailable is true.
    graceAvailable: streakInfo.graceAvailable, streakAtRisk: streakInfo.streakAtRisk,
    daysSinceLastClaim: streakInfo.daysSinceLastClaim,
    wheel: { enabled: !!settings.getSetting('wheel_enabled'), spinsLeft, freeSpinsPerDay: freePerDay, segments: settings.getSetting('wheel_segments'), extraSpinCost: settings.getSetting('wheel_extra_spin_cost') },
    chests, watchTime: { enabled: !!settings.getSetting('watch_time_enabled'), minutesToday: wt.minutesToday, coinsPerBlock: wt.perBlock, blockMinutes: wt.blockMinutes, claimableCoins: wt.claimableCoins, claimedCoinsToday: wt.alreadyPaid, dailyCapCoins: wt.cap },
    missions, currentStreak: currentStreak(user.id), xp, level, nextLevelXp: 100 * level * level,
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
  // ---------- PUBLIC APP CONFIG (no auth; EXEMPT from maintenance — the app needs it to know maintenance is on) ----------
  if (req.method === 'GET' && p === '/config') {
    const S = settings.getSettings();
    return ok(res, {
      maintenanceMode: !!S.maintenance_mode, premiumPlaybackMode: S.premium_playback_mode,
      maintenanceMessage: S.maintenance_message ? String(S.maintenance_message) : null,
      paywallDailyCap: !!S.paywall_daily_cap,
      features: {
        swipe_next_episode: !!S.player_swipe_next_episode, double_tap_seek: !!S.player_double_tap_seek,
        long_press_2x: !!S.player_long_press_2x, edge_brightness_volume: !!S.player_edge_brightness_volume,
        speed_menu: !!S.player_speed_menu, quality_selector: !!S.player_quality_selector,
        auto_next: !!S.player_auto_next, binge_mode: !!S.player_binge_mode, pip: !!S.player_pip,
        scrub_chapters: !!S.player_scrub_chapters, skip_intro: !!S.player_skip_intro,
        lock_controls: !!S.player_lock_controls, sleep_timer: !!S.player_sleep_timer,
        share_moment: !!S.player_share_moment, captions: !!S.captions_enabled,
        wheel: !!S.wheel_enabled, chests: !!S.chests_enabled, missions: !!S.missions_enabled,
        referrals: !!S.referrals_enabled, watch_time: !!S.watch_time_enabled, ads: !!S.ads_enabled,
        paywall_daily_cap: !!S.paywall_daily_cap, shorts: !!S.shorts_enabled,
        sponsors: !!S.sponsors_enabled, promo: !!S.promo_enabled,
      },
      promo: { intervalSeconds: Math.max(5, S.promo_interval_seconds || 10) },
      freeEpisodes: S.free_episodes_count,
      ads: { interstitialEnabled: !!S.interstitial_enabled, everyEpisodes: Math.max(1, S.interstitial_every_episodes), minGapSeconds: S.interstitial_min_gap_seconds, androidUnitId: S.admob_interstitial_android || '', iosUnitId: S.admob_interstitial_ios || '' },
      push: { oneSignalAppId: S.onesignal_app_id || '' },
      brand: { watermarkEnabled: !!S.watermark_enabled, watermarkOpacityPct: Math.min(100, Math.max(5, S.watermark_opacity_pct)), watermarkSizePct: Math.min(40, Math.max(4, S.watermark_size_pct)) },
      player: { skipIntroWindowSeconds: S.skip_intro_window_seconds, skipIntroToSeconds: S.skip_intro_to_seconds, autoNextCountdownSeconds: S.auto_next_countdown_seconds },
      visual: { defaultThemePreset: S.default_theme_preset, confettiEnabled: !!S.confetti_enabled, hapticsEnabled: !!S.haptics_enabled, accentColorOverride: S.accent_color_override },
      experience: { weatherEnabled: !!S.exp_weather_enabled, danmakuEnabled: !!S.exp_danmaku_enabled, dailyHubEnabled: !!S.exp_daily_hub_enabled, danmakuGapSeconds: Math.max(4, S.exp_danmaku_gap_seconds || 9), peakHour: Math.min(23, Math.max(0, S.exp_peak_hour || 0)), featuredSeriesId: Math.max(0, S.exp_featured_series_id || 0), watcherSeconds: String(S.exp_watcher_seconds || '').split(',').map(Number).filter(n => Number.isInteger(n) && n > 0).slice(0, 10) },
      economy: { episodeUnlockCoinCost: S.episode_unlock_coin_cost, wheelFreeSpinsPerDay: S.wheel_free_spins_per_day },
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
    } else if (auth.firebaseAuthMode() !== 'dev') {
      return err(res, 503, 'WEBHOOK_NOT_CONFIGURED', 'REVENUECAT_WEBHOOK_SECRET is not set');
    }
    const ev = (body && typeof body === 'object' && body.event && typeof body.event === 'object') ? body.event : body;
    const rcUserId = ev.app_user_id || ev.original_app_user_id || null;
    const productId = ev.product_id || null;
    const txId = ev.transaction_id || ev.original_transaction_id || ev.id || null;
    const type = String(ev.type || 'INITIAL_PURCHASE').toUpperCase();
    const target = rcUserId ? get('SELECT * FROM users WHERE id=?', rcUserId) : null;
    if (!target || !productId) return ok(res, { received: true, applied: false, reason: !target ? 'unknown_user' : 'missing_product' });
    // FIX-2 V4: unknown product_id -> NO entitlement and NO order row,
    // mirroring the unknown_user / missing_product path above (200,
    // applied:false). This stops a valid-secret delivery for e.g.
    // 'coins_999999999' from minting arbitrary coins.
    const catalogEntry = PRODUCT_CATALOG[String(productId)];
    if (!catalogEntry) return ok(res, { received: true, applied: false, reason: 'unknown_product' });
    // Idempotency: RevenueCat retries deliveries; a transaction id may be
    // recorded exactly once, so a retry can never re-grant coins/VIP time.
    if (txId && get('SELECT 1 x FROM orders WHERE revenueCatTransactionId=?', txId))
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
      const prev = get("SELECT amountCents, currency FROM orders WHERE userId=? AND productId=? AND status='paid' ORDER BY createdAt DESC, rowid DESC LIMIT 1", target.id, productId);
      if (prev) { amountCents = prev.amountCents || 0; currency = prev.currency || currency; }
    }
    if (type === 'EXPIRATION') {
      // Subscription lapsed: record it and let isPro() lapse the access by
      // pinning the expiry at the event's expiration time.
      const order = recordOrder({ userId: target.id, provider: 'revenuecat', productId, kind, amountCents, currency, status: 'expired', revenueCatTransactionId: txId, vipExpiresAt: expiresAt });
      if (kind === 'vip') run('UPDATE users SET subscriptionExpirationDate=? WHERE id=?', expiresAt || now(), target.id);
      return ok(res, { received: true, applied: true, orderId: order.id });
    }
    if (type === 'CANCELLATION' || type === 'BILLING_ISSUE') {
      // Access continues until expiry on a cancellation — record only.
      const order = recordOrder({ userId: target.id, provider: 'revenuecat', productId, kind, amountCents, currency, status: 'cancelled', revenueCatTransactionId: txId, vipExpiresAt: expiresAt });
      return ok(res, { received: true, applied: false, orderId: order.id });
    }
    const order = recordOrder({ userId: target.id, provider: 'revenuecat', productId, kind, amountCents, currency, status: 'paid', revenueCatTransactionId: txId, vipExpiresAt: expiresAt });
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
    const ticket = auth.uid();
    global.__oauthTickets.set(ticket, { prov, openid: String(openid), name: name || null, image: image || null, exp: Date.now() + 120000 });
    return appBack('ticket=' + ticket);
  }
  if (req.method === 'POST' && p === '/auth/oauth/exchange') {
    const tk = global.__oauthTickets && global.__oauthTickets.get(body && body.ticket);
    if (!tk || tk.exp < Date.now() || tk.prov !== body.provider) return err(res, 401, 'INVALID_TICKET', 'Sign-in ticket is invalid or expired');
    global.__oauthTickets.delete(body.ticket);
    const fuid = 'oauth:' + tk.prov + ':' + tk.openid;
    let user = get('SELECT * FROM users WHERE firebaseUid=?', fuid);
    if (!user) {
      const id = auth.uid(); const t = now();
      run('INSERT INTO users(id,firebaseUid,email,name,image,deviceId,isGuest,coinBalance,createdAt,updatedAt,linkedAt,referralCode,xp) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)',
        id, fuid, null, tk.name, tk.image, body.deviceId || null, 0, 0, t, t, t, referralCodeFor(id), 0);
      grantCoins(id, sWelcome(), 'welcome_bonus', null);
      user = get('SELECT * FROM users WHERE id=?', id);
    }
    touchDevice(req, user); user = get('SELECT * FROM users WHERE id=?', user.id);
    return ok(res, { tokens: auth.issueTokens(user.id), user: userJson(user) });
  }
  // ---------- AUTH ----------
  if (req.method === 'POST' && p === '/auth/firebase') {
    // Mode gate (auth.firebaseAuthMode): real RS256 verification when
    // FIREBASE_PROJECT_ID is set; explicit dev mode only via AUTH_DEV_MODE=1
    // (or legacy FIREBASE_AUTH_DEV=1); otherwise 501 like production.
    const authMode = auth.firebaseAuthMode();
    if (authMode === 'none') return err(res, 501, 'AUTH_NOT_CONFIGURED', 'Firebase verification not configured (set FIREBASE_PROJECT_ID, or AUTH_DEV_MODE=1 for local dev)');
    if (!body.idToken) return err(res, 400, 'VALIDATION', 'idToken is required');
    // FIX-1 V2: a non-string idToken is an invalid token, never a 500.
    if (typeof body.idToken !== 'string') return err(res, 401, 'INVALID_TOKEN', 'Firebase ID token could not be verified');
    let claims;
    if (authMode === 'dev') {
      claims = auth.devDecodeFirebaseToken(body.idToken);
    } else {
      try { claims = await auth.verifyFirebaseIdToken(body.idToken); }
      catch (e) { console.error('[auth] Firebase verification error', e); claims = null; }
      if (!claims) return err(res, 401, 'INVALID_TOKEN', 'Firebase ID token could not be verified');
    }
    let user = get('SELECT * FROM users WHERE firebaseUid=?', claims.firebaseUid);
    if (!user) {
      const id = auth.uid(); const t = now();
      run('INSERT INTO users(id,firebaseUid,email,name,image,deviceId,isGuest,coinBalance,createdAt,updatedAt,linkedAt,referralCode,xp) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)',
        id, claims.firebaseUid, claims.email, claims.name, claims.picture, body.deviceId || null, claims.email ? 0 : 1, 0, t, t, t, referralCodeFor(id), 0);
      const welcome = sWelcome();
      grantCoins(id, welcome, 'welcome_bonus', null);
      run('INSERT INTO notifications(id,userId,type,title,body,createdAt) VALUES(?,?,?,?,?,?)', auth.uid(), id, 'welcome', 'Welcome to HERO DRAMA!', `You received ${welcome} free coins. Start watching now!`, t);
      user = get('SELECT * FROM users WHERE id=?', id);
    } else {
      // Returning user: refresh profile fields from the fresh token's claims
      // (a guest who has since verified an email must not stay isGuest=1).
      // SIM-C Bug 1: the claim name only FILLS an empty stored name — it
      // must never overwrite a name the user set via PATCH /auth/me.
      run("UPDATE users SET email=COALESCE(?,email), name=CASE WHEN name IS NULL OR TRIM(name)='' THEN COALESCE(?,name) ELSE name END, image=COALESCE(?,image), isGuest=?, deviceId=COALESCE(?,deviceId), linkedAt=? WHERE id=?",
        claims.email, claims.name, claims.picture, claims.email ? 0 : user.isGuest, body.deviceId || null, now(), user.id);
    }
    touchDevice(req, user); user = get('SELECT * FROM users WHERE id=?', user.id);
    return ok(res, { tokens: auth.issueTokens(user.id), user: userJson(user) });
  }
  if (req.method === 'POST' && p === '/auth/refresh') {
    if (!body.refreshToken) return err(res, 400, 'VALIDATION', 'refreshToken is required');
    // Check the user still exists BEFORE rotating (rotation consumes the old
    // token; a vanished user previously crashed this handler to a 500).
    const pre = auth.verify(body.refreshToken);
    if (!pre || pre.type !== 'refresh' || !get('SELECT 1 x FROM users WHERE id=?', pre.sub))
      return err(res, 401, 'INVALID_REFRESH', 'Invalid or revoked refresh token');
    const tokens = auth.rotateRefresh(body.refreshToken);
    if (!tokens) return err(res, 401, 'INVALID_REFRESH', 'Invalid or revoked refresh token');
    const payload = auth.verify(tokens.accessToken);
    const user = get('SELECT * FROM users WHERE id=?', payload.sub);
    if (!user) return err(res, 401, 'INVALID_REFRESH', 'Invalid or revoked refresh token');
    return ok(res, { tokens, user: userJson(user) });
  }
  // all routes below need auth except public catalog GETs (still accept optional auth)
  const PUBLIC = req.method === 'GET' && ['/categories', '/discover', '/for-you', '/search', '/time', '/home', '/shorts', '/sponsors', '/legal', '/image-ads'].includes(p) || (req.method === 'GET' && /^\/genres\/[^/]+\/series$/.test(p)) || (req.method === 'GET' && /^\/series\/[^/]+$/.test(p)) || (req.method === 'GET' && /^\/series\/[^/]+\/episodes$/.test(p));
  let user = PUBLIC ? optionalAuth(req) : requireAuth(req, res);
  if (!PUBLIC && !user) return;
  if (req.method === 'POST' && p === '/auth/relink') {
    const guestId = body.guestUserId;
    if (!guestId || guestId === user.id) return ok(res, { success: true });
    const guest = get('SELECT * FROM users WHERE id=?', guestId);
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
      if (at) { const pl = auth.verify(at); if (pl && pl.type === 'access' && pl.sub === guestId) proved = true; }
      if (!proved) {
        const rt = typeof body.guestRefreshToken === 'string' ? body.guestRefreshToken : null;
        if (rt) {
          const pl = auth.verify(rt);
          if (pl && pl.type === 'refresh' && pl.sub === guestId) {
            const row = get('SELECT revoked, expiresAt FROM refresh_tokens WHERE tokenHash=?', auth.hash(rt));
            if (row && !row.revoked && row.expiresAt > now()) proved = true;
          }
        }
      }
      if (!proved) return err(res, 403, 'GUEST_OWNERSHIP_REQUIRED', 'Relink requires a valid credential belonging to the guest account');
    }
    // The whole merge is ONE transaction: previously the coin grant ran before
    // an unguarded watch_history UPDATE that could throw on a PK conflict,
    // leaving the guest alive — and every client retry granted the coins again.
    tx(() => {
      // Conflict-safe moves: rows that would collide with the primary
      // account's own rows are dropped with the guest (primary wins).
      run('UPDATE watch_history SET userId=? WHERE userId=? AND seriesId NOT IN (SELECT seriesId FROM watch_history WHERE userId=?)', user.id, guestId, user.id);
      run('UPDATE episode_progress SET userId=? WHERE userId=? AND episodeId NOT IN (SELECT episodeId FROM episode_progress WHERE userId=?)', user.id, guestId, user.id);
      run('UPDATE user_series SET userId=? WHERE userId=? AND seriesId NOT IN (SELECT seriesId FROM user_series WHERE userId=?)', user.id, guestId, user.id);
      run('UPDATE episode_unlocks SET userId=? WHERE userId=? AND episodeId NOT IN (SELECT episodeId FROM episode_unlocks WHERE userId=?)', user.id, guestId, user.id);
      // Keyed tables: re-key guest rows whose remaining PK columns do not
      // collide with the primary account's own rows (primary wins on conflict).
      const moveKeyed = (table, keys) => {
        const cond = keys.map((k) => `c.${k} = ${table}.${k}`).join(' AND ');
        run(`UPDATE ${table} SET userId=? WHERE userId=? AND NOT EXISTS (SELECT 1 FROM ${table} c WHERE c.userId=? AND ${cond})`, user.id, guestId, user.id);
      };
      moveKeyed('checkins', ['claimDate']);
      moveKeyed('ad_rewards', ['claimDate']);
      moveKeyed('wheel_spins', ['spinDate']);
      moveKeyed('watch_time_daily', ['watchDate']);
      moveKeyed('user_reward_tasks', ['slug']);
      moveKeyed('chest_claims', ['chestDate', 'threshold']);
      moveKeyed('watch_events', ['episodeId', 'eventDate']);
      moveKeyed('watch_progress', ['episodeId', 'eventDate']);
      moveKeyed('share_events', ['seriesId', 'eventDate']);
      moveKeyed('user_daily_events', ['eventDate', 'metric']);
      moveKeyed('mission_claims', ['slug', 'claimDate']);
      run('UPDATE notifications SET userId=? WHERE userId=?', user.id, guestId);
      // Scalar state: XP adds up; VIP carries over; referral parent carries if unset.
      run('UPDATE users SET xp=COALESCE(xp,0)+? WHERE id=?', guest.xp || 0, user.id);
      if (guest.isPro && !user.isPro) run('UPDATE users SET isPro=1, subscriptionExpirationDate=COALESCE(subscriptionExpirationDate,?) WHERE id=?', guest.subscriptionExpirationDate, user.id);
      if (!user.referredBy && guest.referredBy) run('UPDATE users SET referredBy=? WHERE id=?', guest.referredBy, user.id);
      if (guest.coinBalance > 0) grantCoins(user.id, guest.coinBalance, 'relink_merge', guestId);
      deleteUserRows(guestId);
      run('DELETE FROM users WHERE id=?', guestId);
    });
    return ok(res, { success: true });
  }
  if (req.method === 'GET' && p === '/auth/me') return ok(res, { user: userJson(user) });
  if (req.method === 'POST' && p === '/auth/logout') {
    // Family revocation: EVERY refresh token this user holds (all sessions /
    // devices) is revoked, not just the one optionally named in the body.
    // Access tokens are stateless and simply expire on their own (<= 1h).
    run('UPDATE refresh_tokens SET revoked=1 WHERE userId=?', user.id);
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
    run(`UPDATE users SET ${cols.map((c) => c + '=?').join(',')}, updatedAt=? WHERE id=?`, ...cols.map((c) => sets[c]), now(), user.id);
    return ok(res, { user: userJson(get('SELECT * FROM users WHERE id=?', user.id)) });
  }
  if (req.method === 'GET' && p === '/me/transactions') {
    const rawTxLimit = parseInt(q.get('limit') || '50', 10);
    const txLimit = Number.isFinite(rawTxLimit) ? Math.max(1, Math.min(rawTxLimit, 100)) : 50;
    const rawTxOffset = parseInt(q.get('offset') || '0', 10);
    const txOffset = Number.isFinite(rawTxOffset) ? Math.max(0, rawTxOffset) : 0;
    const total = get('SELECT COUNT(*) c FROM coin_transactions WHERE userId=?', user.id).c;
    const items = all('SELECT * FROM coin_transactions WHERE userId=? ORDER BY createdAt DESC, rowid DESC LIMIT ? OFFSET ?', user.id, txLimit, txOffset)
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
    const total = get('SELECT COUNT(*) c FROM orders WHERE userId=?', user.id).c;
    const orders = all('SELECT * FROM orders WHERE userId=? ORDER BY createdAt DESC, rowid DESC LIMIT ? OFFSET ?', user.id, oLimit, oOffset).map(orderJson);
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
    const referrer = get('SELECT * FROM users WHERE referralCode=?', code);
    if (!referrer || referrer.id === user.id) return err(res, 400, 'INVALID_CODE', 'Invalid referral code');
    // Anti-Sybil daily cap: without it, a farm of fresh guest accounts each
    // applying this code (and merging their bonuses back via relink) mints
    // unlimited coins for the referrer (security audit E6). The cap counts
    // 'referral' grants paid to this referrer today (UTC); the once-ever
    // referee grant is over-counted by at most 1, which is acceptable.
    const cap = settings.getSetting('referral_daily_reward_cap');
    const earnedToday = get("SELECT COUNT(*) c FROM coin_transactions WHERE userId=? AND type='referral' AND substr(createdAt,1,10)=?", referrer.id, utcToday()).c;
    if (earnedToday >= cap) return err(res, 429, 'REFERRAL_DAILY_CAP', 'This referral code has reached its daily reward limit — try again tomorrow');
    const refereeBonus = settings.getSetting('referral_bonus_referee');
    const balance = tx(() => {
      run('UPDATE users SET referredBy=? WHERE id=?', referrer.id, user.id);
      grantCoins(referrer.id, settings.getSetting('referral_bonus_referrer'), 'referral', user.id);
      return grantCoins(user.id, refereeBonus, 'referral', referrer.id);
    });
    return ok(res, { success: true, coins: refereeBonus, balance });
  }
  if (req.method === 'DELETE' && p === '/auth/account') {
    // Full erasure: previously only refresh_tokens + the user row were
    // deleted, orphaning history, transactions, notifications and all
    // economy state forever.
    tx(() => { deleteUserRows(user.id); run('DELETE FROM users WHERE id=?', user.id); });
    return ok(res, { success: true });
  }
  // ---------- CATALOG ----------
  // Sponsors strip: area=home -> sponsors for the home screen; area=series&seriesId=X -> that series page.
  if (req.method === 'GET' && p === '/sponsors') {
    const area = q.get('area') || 'home', sid = q.get('seriesId') || '';
    const rows = all('SELECT * FROM sponsors WHERE active=1 ORDER BY sortOrder, name').filter((s) =>
      area === 'overlay' ? s.area === 'overlay' && (!s.seriesId || s.seriesId === sid) && (!s.episodeNumber || String(s.episodeNumber) === (q.get('episodeNumber') || '')) : s.area === 'overlay' ? false : area === 'promo' ? s.area === 'promo' && (!s.seriesId || !sid || s.seriesId === sid) : s.area === 'promo' ? false : area === 'player' ? !!s.showInPlayer && (!s.seriesId || s.seriesId === sid) : area === 'series' ? (s.area === 'series' || s.area === 'both') && (!s.seriesId || s.seriesId === sid) : (s.area === 'home' || s.area === 'both'));
    return ok(res, { sponsors: rows.map(sponsorJson) });
  }
  // Image ads (dashboard-managed): placement = app_open | home | episode_end | between_episodes.
  if (req.method === 'GET' && p === '/image-ads') {
    const pl = q.get('placement') || '';
    const rows = all('SELECT * FROM image_ads WHERE active=1 AND imageUrl IS NOT NULL ORDER BY sortOrder, createdAt').filter((a) => !pl || a.placement === pl);
    return ok(res, { ads: rows.map(imageAdJson) });
  }
  // Legal pages: placeholder values + page overrides edited in the dashboard. Public on purpose (store review needs it).
  if (req.method === 'GET' && p === '/legal') {
    let o = {}; try { o = JSON.parse(settings.getSetting('legal_json') || '{}'); } catch { o = {}; }
    return ok(res, { values: (o && o.values) || {}, pages: (o && o.pages) || {} });
  }
  if (req.method === 'GET' && p === '/categories') return ok(res, { genres: all('SELECT * FROM genres ORDER BY sortOrder').map(genreJson) });
  let m;
  if (req.method === 'GET' && (m = /^\/genres\/([^/]+)\/series$/.exec(p))) {
    const gid = decodeURIComponent(m[1]);
    const gOffset = pageOffset(q);
    const gTotal = Number((get('SELECT COUNT(*) AS c FROM series WHERE genreId=?', gid) || {}).c) || 0;
    const gRows = all('SELECT * FROM series WHERE genreId=? ORDER BY sortOrder LIMIT ? OFFSET ?', gid, limit, gOffset);
    return ok(res, { series: gRows.map(seriesJson), total: gTotal, limit, offset: gOffset, hasMore: gOffset + gRows.length < gTotal });
  }
  if (req.method === 'GET' && p === '/discover') {
    const f = q.get('filter') || 'popular';
    const order = f === 'latest' ? 'releaseYear DESC, createdAt DESC' : f === 'ranking' ? 'rankScore DESC' : 'viewCount DESC';
    // Paging: the catalogue is far bigger than one page, so callers must be able
    // to walk past the first screen. offset is clamped to a sane range and the
    // response carries total/limit/offset/hasMore so a client can stop.
    const dOffset = pageOffset(q);
    const dTotal = Number((get('SELECT COUNT(*) AS c FROM series') || {}).c) || 0;
    const rows = all(`SELECT * FROM series ORDER BY ${order} LIMIT ? OFFSET ?`, limit, dOffset);
    const page = { total: dTotal, limit, offset: dOffset, hasMore: dOffset + rows.length < dTotal };
    if (f !== 'ranking') return ok(res, { ...page, series: rows.map(seriesJson) });
    // Ranking responses gain rankDelta vs the stored daily snapshot
    // (prevIndex - currentIndex; positive = moved up). First ever = all 0.
    const fullOrder = all('SELECT id FROM series ORDER BY rankScore DESC').map((r) => r.id);
    let snap = null;
    const snapRow = get("SELECT value FROM meta WHERE key='rank_snapshot'");
    if (snapRow) { try { snap = JSON.parse(snapRow.value); } catch { snap = null; } }
    const prevOrder = snap && Array.isArray(snap.order) ? snap.order : [];
    const series = rows.map((s) => {
      const cur = fullOrder.indexOf(s.id);
      const prev = prevOrder.indexOf(s.id);
      return { ...seriesJson(s), rankDelta: prev >= 0 && cur >= 0 ? prev - cur : 0 };
    });
    if (!snap || snap.date !== today()) {
      run("INSERT INTO meta(key,value) VALUES('rank_snapshot',?) ON CONFLICT(key) DO UPDATE SET value=excluded.value", JSON.stringify({ date: today(), order: fullOrder }));
    }
    return ok(res, { ...page, series });
  }
  if (req.method === 'GET' && p === '/for-you')
    // SIM-C Bug 2: same personalized logic as GET /home's For You section
    // (affinity-ranked, completed excluded; guests get trending fallback).
    return ok(res, { series: forYouSeries(user, limit).map(seriesJson) });
  if (req.method === 'GET' && p === '/time') {
    // Server time anchor (U4): clients compute their clock offset from
    // this (and from the X-Server-Time-Ms header stamped on every
    // response) so daily caps/streaks roll on server time, not on the
    // device clock. dayKey is the server's reward day (see today()).
    return ok(res, { now: Date.now(), dayKey: today(), utcDayKey: utcToday() });
  }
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
    const term = '%' + likeEscape(rawQ) + '%';
    const needle = searchRank.normalizeText(rawQ);
    const pq = searchRank.pinyinQueryOf(rawQ);
    // C1 repair (S1): a non-empty query carrying no searchable content
    // (only LIKE wildcards / punctuation — q=%, q=_, q=\) normalizes to
    // an empty needle and must match NOTHING, never the whole
    // catalogue. A truly empty q keeps the browse behaviour below.
    const junkQuery = rawQ.length > 0 && !needle && !pq;
    const byId = new Map();
    if (!junkQuery) {
      for (const s of all('SELECT * FROM series WHERE title LIKE ? ESCAPE \'\\\' OR titleAr LIKE ? ESCAPE \'\\\' OR titleEn LIKE ? ESCAPE \'\\\' OR titleZh LIKE ? ESCAPE \'\\\' OR synopsis LIKE ? ESCAPE \'\\\' OR synopsisAr LIKE ? ESCAPE \'\\\' OR synopsisZh LIKE ? ESCAPE \'\\\' OR tags LIKE ? ESCAPE \'\\\'', term, term, term, term, term, term, term, term)) {
        byId.set(s.id, s);
      }
    }
    if (needle && (pq || searchRank.fuzzyBudget(needle) > 0)) {
      const light = all('SELECT id, title, titleAr, titleEn, titleZh, tags FROM series');
      const extra = [];
      for (const s of light) {
        if (byId.has(s.id)) continue;
        if (searchRank.pinyinHit(s, pq) || searchRank.fuzzyTitleHit(s, needle, searchRank.fuzzyBudget(needle))) {
          extra.push(s.id);
        }
      }
      if (extra.length) {
        const marks = extra.map(() => '?').join(',');
        for (const s of all('SELECT * FROM series WHERE id IN (' + marks + ')', ...extra)) {
          byId.set(s.id, s);
        }
      }
    }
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
    const matched = Array.from(byId.values()).filter((s) => tier(s) >= 0);
    const hs = heroCfg().search || {};
    const ALL_SORTS = ['relevance', 'newest', 'rating', 'views'];
    const enabledRaw = Array.isArray(hs.enabledSorts)
      ? hs.enabledSorts
      : (typeof hs.enabledSorts === 'string' ? hs.enabledSorts.split(',') : []);
    const enabled = enabledRaw.map((x) => String(x).trim()).filter((x) => ALL_SORTS.includes(x));
    const sorts = enabled.length ? enabled : ALL_SORTS;
    let sort = String(q.get('sort') || hs.defaultSort || 'relevance');
    if (!ALL_SORTS.includes(sort) || !sorts.includes(sort)) sort = 'relevance';
    const num = (v) => (typeof v === 'number' && isFinite(v) ? v : 0);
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
    const total = ranked.length;
    return ok(res, { series: ranked.slice(offset, offset + limit).map(seriesJson), sort, sorts, suggestions, total, hasMore: offset + limit < total });
  }
  if (req.method === 'GET' && p === '/home') {
    // Honor the app's ?locale= when sections exist for it; fall back to 'en'.
    const loc = q.get('locale');
    let sectionRows = loc ? all('SELECT * FROM home_sections WHERE locale=? ORDER BY sortOrder', loc) : all('SELECT * FROM home_sections ORDER BY sortOrder');
    if (loc && !sectionRows.length) sectionRows = all("SELECT * FROM home_sections WHERE locale='en' ORDER BY sortOrder");
    const sections = sectionRows.map((s) => ({
      id: s.id, slug: s.slug, title: s.title, subtitle: s.subtitle, sectionType: s.sectionType, sortOrder: s.sortOrder,
      series: all('SELECT sr.* FROM home_section_items i JOIN series sr ON sr.id=i.seriesId WHERE i.sectionId=? ORDER BY i.sortOrder', s.id).map(seriesJson),
    }));
    // Round 4: the "For You" section is COMPUTED per user (forYouSeries),
    // never stored in home_section_items. A seeded 'for_you' row gets its
    // items replaced; on catalogs seeded before round 4 (no such row) a
    // synthetic section is spliced in right after the hero so the client
    // always receives it.
    const forYou = { id: 'for-you', slug: 'for-you', title: 'For You', subtitle: 'Picked from your taste', sectionType: 'for_you', sortOrder: 2, series: forYouSeries(user, 10).map(seriesJson) };
    const existing = sections.findIndex((s) => s.sectionType === 'for_you');
    if (existing >= 0) sections[existing] = { ...sections[existing], series: forYou.series };
    else sections.splice(Math.min(1, sections.length), 0, forYou);
    return ok(res, { sections });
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
    const rows = all(`SELECT e.*, sr.title sTitle, sr.coverImageUrl sCover, sr.likeCount sLikes, sr.isVipOnly sVip
      FROM episodes e JOIN series sr ON sr.id=e.seriesId
      ORDER BY sr.rankScore DESC, e.viewCount DESC, e.id ASC LIMIT ? OFFSET ?`, limit + 1, offset);
    const hasMore = rows.length > limit;
    const page = hasMore ? rows.slice(0, limit) : rows;
    const items = page.map((e) => {
      const sRow = get('SELECT * FROM series WHERE id=?', e.seriesId);
      const ej = episodeJson(e, user, sRow);
      // FIX-3: mirror episode-list hygiene — episodeJson never exposes a
      // stream URL, so a locked item (isUnlocked:false, playback 403) must
      // not carry one here either; otherwise any non-stock client could
      // bypass the entitlement by reading videoUrl directly. Unlocked
      // items keep their videoUrl byte-identical.
      return { ...ej,
        seriesTitle: e.sTitle, posterUrl: e.sCover, likeCount: e.sLikes,
        videoUrl: ej.isUnlocked ? (absUrl(e.videoUrl) || null) : null };
    });
    const nextCursor = hasMore ? Buffer.from(String(offset + page.length), 'utf8').toString('base64url') : null;
    return ok(res, { items, nextCursor });
  }
  if (req.method === 'GET' && (m = /^\/series\/([^/]+)$/.exec(p))) {
    const s = get('SELECT * FROM series WHERE id=? OR slug=?', decodeURIComponent(m[1]), decodeURIComponent(m[1]));
    if (!s) return err(res, 404, 'NOT_FOUND', 'Series not found');
    const cast = all('SELECT c.*, p.slug pslug, p.name pname, p.gender pgender, p.imageUrl pimg FROM cast_members c JOIN persons p ON p.id=c.personId WHERE c.seriesId=? ORDER BY c.sortOrder', s.id)
      .map((c) => ({ id: c.id, characterName: c.characterName, sortOrder: c.sortOrder, personId: c.personId, person: { id: c.personId, slug: c.pslug, name: c.pname, gender: c.pgender, imageUrl: c.pimg }, personSlug: c.pslug, personName: c.pname, personGender: c.pgender, personImageUrl: c.pimg }));
    const related = all('SELECT * FROM series WHERE genreId=? AND id!=? ORDER BY rankScore DESC LIMIT 6', s.genreId, s.id).map(seriesJson);
    const us = user ? get('SELECT * FROM user_series WHERE userId=? AND seriesId=?', user.id, s.id) : null;
    const hist = user ? get('SELECT * FROM watch_history WHERE userId=? AND seriesId=?', user.id, s.id) : null;
    // SIM-C Bug 5: a COMPLETED final episode is not a useful resume point
    // — restart the series at its first episode instead. Intent for the
    // other cases (documented): a completed NON-final episode keeps the
    // pre-existing behaviour (resumeEpisodeId stays that episode, as the
    // handler has always returned hist.episodeId verbatim), and a partial
    // episode resumes in place.
    let resumeEpisodeId = hist ? hist.episodeId : null;
    let resumeEpisodeNumber = hist ? hist.episodeNumber : null;
    if (hist && hist.episodeId && user) {
      const prog = get('SELECT completed FROM episode_progress WHERE userId=? AND episodeId=?', user.id, hist.episodeId);
      const candidateCompleted = !!(hist.completed || (prog && prog.completed));
      if (candidateCompleted) {
        const eps = all('SELECT id, episodeNumber FROM episodes WHERE seriesId=? ORDER BY episodeNumber', s.id);
        if (eps.length && eps[eps.length - 1].id === hist.episodeId) {
          resumeEpisodeId = eps[0].id;
          resumeEpisodeNumber = eps[0].episodeNumber;
        }
      }
    }
    return ok(res, { series: seriesJson(s), cast, related, isFavorite: !!(us && us.favorite), isFollowing: !!(us && us.following), isLiked: !!(us && us.liked), resumeEpisodeNumber, resumeEpisodeId });
  }
  if (req.method === 'GET' && (m = /^\/series\/([^/]+)\/episodes$/.exec(p))) {
    const s = get('SELECT * FROM series WHERE id=? OR slug=?', decodeURIComponent(m[1]), decodeURIComponent(m[1]));
    if (!s) return err(res, 404, 'NOT_FOUND', 'Series not found');
    return ok(res, { episodes: all('SELECT * FROM episodes WHERE seriesId=? ORDER BY episodeNumber', s.id).map((e) => episodeJson(e, user, s)) });
  }
  if (req.method === 'GET' && (m = /^\/episodes\/([^/]+)\/playback$/.exec(p))) {
    const e = get('SELECT * FROM episodes WHERE id=?', decodeURIComponent(m[1]));
    if (!e) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    const s = get('SELECT * FROM series WHERE id=?', e.seriesId);
    // premium_playback_mode (settings): disabled = premium gating off (coin unlocks still apply);
    // premium_content = VIP-only content requires VIP (default, pre-settings behavior);
    // all_playback = every playback, even free episodes, requires an active VIP subscription.
    const premiumMode = settings.getSetting('premium_playback_mode');
    if (premiumMode === 'all_playback' && !isPro(user)) return err(res, 403, 'VIP_REQUIRED', 'Playback currently requires an active VIP subscription');
    const vipGate = premiumMode !== 'disabled' && (e.isVipOnly || (s && s.isVipOnly));
    if (vipGate && !isPro(user)) return err(res, 403, 'VIP_REQUIRED', 'This episode requires VIP');
    if (!isFreeEp(e) && !vipGate && !get('SELECT 1 x FROM episode_unlocks WHERE userId=? AND episodeId=?', user.id, e.id))
      return err(res, 403, 'EPISODE_LOCKED', 'Unlock this episode with coins first');
    const lang = q.get('lang');
    const dub = lang ? get('SELECT * FROM episode_dubs WHERE episodeId=? AND lang=?', e.id, lang) : null;
    const resolvedUrl = absUrl(dub ? dub.videoUrl : e.videoUrl);
    // Quality ladder: all entries currently point at the resolved videoUrl/dub URL —
    // real per-quality transcodes plug in here when a transcoder is added.
    let qualities = ['1080p', '720p', '480p', '360p'].map((label) => ({ label, url: resolvedUrl }));
    try {
      const qm = e.qualityUrls ? JSON.parse(e.qualityUrls) : null;
      const order = ['1080p', '720p', '540p', '480p', '360p', '240p'];
      const real = qm ? order.filter((l) => typeof qm[l] === 'string' && /^https?:\/\//i.test(qm[l])).map((label) => ({ label, url: qm[label] })) : [];
      if (real.length) qualities = real;
    } catch { /* keep default ladder */ }
    const out = { videoUrl: resolvedUrl, qualities, captionLanguages: captions.readyLanguages(e.id), blurSegments: parseBlur(e.blurSegments) };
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
    run('INSERT INTO watch_progress(userId,episodeId,eventDate,maxPosition,anchorMs) VALUES(?,?,?,0,?) ON CONFLICT(userId,episodeId,eventDate) DO UPDATE SET anchorMs=excluded.anchorMs', user.id, e.id, today(), Date.now());
    return ok(res, out);
  }
  // ---------- CAPTIONS (raw WebVTT is NOT the JSON envelope — the player fetches it raw) ----------
  if (req.method === 'GET' && (m = /^\/episodes\/([^/]+)\/captions(?:\/([^/]+))?$/.exec(p))) {
    const epId = decodeURIComponent(m[1]); const capLang = m[2] ? decodeURIComponent(m[2]) : null;
    const e = get('SELECT * FROM episodes WHERE id=?', epId);
    if (!e) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    // Caption TEXT is the episode's full dialogue: it is gated by the same
    // entitlement as playback (previously any logged-in user could read the
    // subtitles of locked/VIP episodes they had not unlocked).
    const capSeries = get('SELECT * FROM series WHERE id=?', e.seriesId);
    const capMode = settings.getSetting('premium_playback_mode');
    const capVipGate = capMode !== 'disabled' && (e.isVipOnly || (capSeries && capSeries.isVipOnly));
    let capEntitled;
    if (capMode === 'all_playback') capEntitled = isPro(user);
    else if (capVipGate) capEntitled = isPro(user);
    else if (isFreeEp(e)) capEntitled = true;
    else capEntitled = !!get('SELECT 1 x FROM episode_unlocks WHERE userId=? AND episodeId=?', user.id, e.id);
    if (!capEntitled) {
      if (!capLang) return ok(res, { languages: [] });
      return err(res, 403, capVipGate || capMode === 'all_playback' ? 'VIP_REQUIRED' : 'EPISODE_LOCKED', 'Unlock this episode to view its captions');
    }
    if (!capLang) {
      const languages = settings.getSetting('captions_enabled')
        ? all("SELECT lang, source, status FROM caption_tracks WHERE episodeId=? AND status='ready' ORDER BY lang", epId).map((t) => ({ lang: t.lang, source: t.source, status: t.status }))
        : [];
      return ok(res, { languages });
    }
    const track = settings.getSetting('captions_enabled')
      ? get("SELECT * FROM caption_tracks WHERE episodeId=? AND lang=? AND status='ready'", epId, capLang) : null;
    if (!track || !track.vtt) return err(res, 404, 'NOT_FOUND', 'Caption track not found');
    res.writeHead(200, { 'Content-Type': 'text/vtt; charset=utf-8', 'Access-Control-Allow-Origin': '*' });
    return res.end(track.vtt);
  }
  if (req.method === 'POST' && (m = /^\/episodes\/([^/]+)\/unlock$/.exec(p))) {
    const e = get('SELECT * FROM episodes WHERE id=?', decodeURIComponent(m[1]));
    if (!e) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    // SIM-A F1: the VIP gate comes FIRST — before the isFree / already-
    // unlocked short-circuit — exactly as playback checks it. Previously
    // a free+VIP-only episode short-circuited to {success:true} here
    // while playback still refused it with 403 VIP_REQUIRED.
    const unlockSeries = get('SELECT * FROM series WHERE id=?', e.seriesId);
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
    if (isFreeEp(e) || get('SELECT 1 x FROM episode_unlocks WHERE userId=? AND episodeId=?', user.id, e.id)) return ok(res, { success: true, coins: 0, balance: user.coinBalance });
    // Never sell an unlock playback will still refuse: VIP-gated content
    // requires VIP regardless of coin unlocks (mirrors the playback gate).
    // An episode's own price wins ONLY when explicitly set (> 0); coinCost=0
    // in the DB means "unset" and falls back to the global setting.
    const cost = epPrice(e, seriesTotal(e.seriesId)) || sUnlockCost();
    // Strict sequential unlocking (hero.unlock.sequential, default on): episode n needs n-1 unlocked first.
    if (heroSequential() && !isPro(user) && (e.episodeNumber || 1) - 1 > heroFree()) {
      const prev = get('SELECT id FROM episodes WHERE seriesId=? AND episodeNumber=?', e.seriesId, e.episodeNumber - 1);
      if (prev && !get('SELECT 1 x FROM episode_unlocks WHERE userId=? AND episodeId=?', user.id, prev.id))
        return err(res, 409, 'PREVIOUS_LOCKED', `Unlock episode ${e.episodeNumber - 1} first`);
    }
    if (user.coinBalance < cost) return err(res, 402, 'INSUFFICIENT_COINS', `Need ${cost} coins, balance is ${user.coinBalance}`);
    const balance = tx(() => {
      const b = grantCoins(user.id, -cost, 'episode_unlock', e.id);
      run('INSERT OR IGNORE INTO episode_unlocks(userId,episodeId,createdAt) VALUES(?,?,?)', user.id, e.id, now());
      return b;
    });
    return ok(res, { success: true, coins: cost, balance });
  }
  // ---------- SNAKE (app 1.1): score -> coins through the real balance + ledger, daily cap from settings ----------
  const snakeCfg = () => { const c = heroCfg().snake || {}; const i = (v, d, lo, hi) => (Number.isInteger(v) && v >= lo && v <= hi ? v : d); return { enabled: c.enabled !== false, ppc: i(c.pointsPerCoin, 15, 1, 100000), cap: i(c.dailyCapCoins, 120, 0, 100000), resetHour: i(c.resetHour, 0, 0, 23) }; };
  const snakeDayStartIso = (resetHour) => { const t = new Date(Date.now() - resetHour * 3600e3); return new Date(Date.UTC(t.getUTCFullYear(), t.getUTCMonth(), t.getUTCDate()) + resetHour * 3600e3).toISOString(); };
  const snakeEarned = (uid, cfg) => { const r = get("SELECT COALESCE(SUM(amount),0) s FROM coin_transactions WHERE userId=? AND type IN ('snake','match3') AND createdAt>=?", uid, snakeDayStartIso(cfg.resetHour)); return r ? r.s : 0; };
  if (req.method === 'GET' && (p === '/games/snake/status' || p === '/games/match3/status')) {
    const c = snakeCfg();
    return ok(res, { earnedToday: snakeEarned(user.id, c), dailyCap: c.cap, pointsPerCoin: c.ppc, enabled: c.enabled });
  }
  if (req.method === 'POST' && (p === '/games/snake/score' || p === '/games/match3/score')) {
    const game = p === '/games/match3/score' ? 'match3' : 'snake';
    const c = snakeCfg();
    if (!c.enabled) return ok(res, { success: false, coins: 0, message: 'The game is switched off.' });
    const score = Math.max(0, Math.min(1000000, parseInt(body && body.score, 10) || 0));
    const ms = Math.max(0, Math.min(86400000, parseInt(body && body.durationMs, 10) || 0));
    // Ceilings mirror the app's own plausibility check (mock_api.dart, the
    // offline path that pays coins on the device): snake 10 pts/s + 10,
    // match3 40 pts/s + 200. One truth for the app mock, the Node build
    // (backend/) and the Workers build (server/), so a run that pays offline
    // is never rejected online. The real money guard is the daily cap
    // (hero.snake.dailyCapCoins), not this check.
    const valid = game === 'match3' ? score <= Math.floor(ms / 1000 * 40) + 200 : score <= Math.floor(ms / 1000 * 10) + 10;
    const earned = snakeEarned(user.id, c);
    const grant = valid ? Math.min(Math.floor(score / c.ppc), Math.max(0, c.cap - earned)) : 0;
    let balance = user.coinBalance;
    if (grant > 0) balance = tx(() => grantCoins(user.id, grant, game, null));
    return ok(res, { success: valid, coins: grant, balance, pointsPerCoin: c.ppc, dailyCap: c.cap, earnedToday: earned + grant, capped: earned + grant >= c.cap, ...(valid ? {} : { message: 'Score rejected as implausible.' }) });
  }
  // ---------- LANTERN / ACCESSORIES / FACETS / ARENA (wired to the app's own calls; additive) ----------
  // Lantern coin: one coin per tap through the real balance + ledger, capped per UTC day by hero.rewards.lanternCoinsPerDay (default 5 = AppKnobs.lanternCoinsPerDay).
  if (req.method === 'POST' && p === '/rewards/lantern') {
    const rw = heroCfg().rewards || {};
    const cap = Number.isInteger(rw.lanternCoinsPerDay) && rw.lanternCoinsPerDay >= 0 && rw.lanternCoinsPerDay <= 1000 ? rw.lanternCoinsPerDay : 5;
    const n = get("SELECT COUNT(*) c FROM coin_transactions WHERE userId=? AND type='lantern_coin' AND substr(createdAt,1,10)=?", user.id, utcToday()).c;
    if (n >= cap) return ok(res, { success: false, coins: 0, balance: user.coinBalance, capped: true });
    const balance = tx(() => grantCoins(user.id, 1, 'lantern_coin', null));
    return ok(res, { success: true, coins: 1, balance });
  }
  // Companion accessory: a coin sink on the one real balance. The accessory catalogue lives in the app, so the price comes from the app; the server bounds it and never lets the balance go negative.
  if (req.method === 'POST' && p === '/accessories/purchase') {
    const cost = parseInt(body && body.cost, 10);
    const itemId = String((body && body.itemId) || '').slice(0, 64);
    if (!Number.isInteger(cost) || cost <= 0 || cost > 100000 || !itemId) return ok(res, { success: false, code: 'BAD_REQUEST' });
    if (user.coinBalance < cost) return ok(res, { success: false, code: 'INSUFFICIENT_COINS', message: `Need ${cost} coins, balance is ${user.coinBalance}`, balance: user.coinBalance, cost });
    const balance = tx(() => grantCoins(user.id, -cost, 'accessory', itemId));
    return ok(res, { success: true, coins: cost, balance });
  }
  // What the catalogue can actually answer for filters and the interest picker: computed, never invented.
  if (req.method === 'GET' && p === '/catalogue/facets') {
    const countries = all("SELECT DISTINCT language v FROM series WHERE language IS NOT NULL AND TRIM(language)<>'' ORDER BY language").map((r) => r.v);
    const years = all('SELECT DISTINCT releaseYear v FROM series WHERE releaseYear IS NOT NULL ORDER BY releaseYear DESC').map((r) => String(r.v));
    const genres = all('SELECT id, name FROM genres ORDER BY sortOrder, name').map((g) => ({ id: g.id, name: g.name }));
    return ok(res, { countries, years, genres });
  }
  // Due coin-bubble notifications for this user. Parked: empty unless hero.bubbleNotify.enabled is true. Nothing in the app calls it yet.
  if (req.method === 'GET' && p === '/notifications/bubble-due') {
    if (!bubbleNotifyCfg().enabled) return ok(res, { enabled: false, items: [] });
    bubbleEnsureTable();
    return ok(res, { enabled: true, items: all("SELECT id, slot, dueAt FROM bubble_notifications WHERE userId=? AND status='due' AND dueAt<=? ORDER BY dueAt DESC LIMIT 10", user.id, now()) });
  }
  // Arena standing, real players. Weekly points = watch minutes and distinct episodes since the weekly reset, priced by hero.arena.*. Only the first name leaves the server. The app falls back to its seeded board when this route is missing or fails.
  if (req.method === 'GET' && p === '/arena/standing') {
    const A = { ...heroDefaults.HERO_DEFAULTS.arena, ...(heroCfg().arena || {}) };
    if (A.enabled === false) return ok(res, { top: [], me: null, myRank: 1, total: 0, enabled: false });
    const tab = ['weekly', 'overall', 'character'].includes(q.get('tab')) ? q.get('tab') : 'weekly';
    const wd = Number.isInteger(A.resetWeekday) && A.resetWeekday >= 1 && A.resetWeekday <= 7 ? A.resetWeekday : 1;
    const t0 = utcToday(); const dow = new Date(t0 + 'T00:00:00Z').getUTCDay() || 7;
    const weekStart = dateShift(t0, -((dow - wd + 7) % 7));
    const ppm = Number.isInteger(A.pointsPerWatchMinute) ? A.pointsPerWatchMinute : 1, ppe = Number.isInteger(A.pointsPerEpisode) ? A.pointsPerEpisode : 10;
    const rows = all(`SELECT u.id id, u.name name, u.xp xp, u.locale locale,
        COALESCE((SELECT SUM(seconds) FROM watch_time_daily w WHERE w.userId=u.id AND w.watchDate>=?),0) secs,
        (SELECT COUNT(DISTINCT episodeId) FROM watch_events e WHERE e.userId=u.id AND e.eventDate>=?) eps
      FROM users u WHERE COALESCE(u.xp,0)>0 OR u.id=? ORDER BY u.createdAt LIMIT 2000`, weekStart, weekStart, user.id);
    const players = rows.map((r) => {
      const level = levelFromXp(r.xp || 0);
      const region = String(r.locale || '').split(/[-_]/)[1] || '';
      return { id: r.id, name: r.id === user.id ? 'You' : (String(r.name || '').trim().split(/\s+/)[0] || 'Player').slice(0, 20),
        charId: r.id === user.id ? (q.get('meChar') || null) : null, level, bond: (r.xp || 0) % 101,
        country: /^[A-Za-z]{2}$/.test(region) ? region.toUpperCase() : '', weeklyPoints: Math.floor((r.secs || 0) / 60) * ppm + (r.eps || 0) * ppe, isMe: r.id === user.id };
    });
    let list = players;
    if (tab === 'character') list = players.filter((x) => x.isMe || (q.get('charId') && x.charId === q.get('charId')));
    const score = (x) => (tab === 'weekly' ? x.weeklyPoints : x.level * 1000 + x.bond);
    list.sort((a, b) => score(b) - score(a));
    const me = list.find((x) => x.isMe) || players.find((x) => x.isMe);
    return ok(res, { top: list.slice(0, 50), me, myRank: Math.max(1, list.indexOf(me) + 1), total: list.length });
  }
  // ---------- COMMENTS + RATINGS ----------
  if (req.method === 'GET' && (m = /^\/series\/([^/]+)\/comments$/.exec(p))) {
    const s = get('SELECT id FROM series WHERE id=? OR slug=?', decodeURIComponent(m[1]), decodeURIComponent(m[1]));
    if (!s) return err(res, 404, 'NOT_FOUND', 'Series not found');
    const items = all('SELECT c.id, c.body, c.createdAt, c.userId, u.name FROM series_comments c LEFT JOIN users u ON u.id=c.userId WHERE c.seriesId=? ORDER BY c.createdAt DESC LIMIT 100', s.id)
      .map((c) => ({ id: c.id, body: c.body, createdAt: c.createdAt, userName: c.name || 'Viewer', mine: !!user && c.userId === user.id }));
    return ok(res, { items });
  }
  if (req.method === 'POST' && (m = /^\/series\/([^/]+)\/comments$/.exec(p))) {
    const s = get('SELECT id FROM series WHERE id=? OR slug=?', decodeURIComponent(m[1]), decodeURIComponent(m[1]));
    if (!s) return err(res, 404, 'NOT_FOUND', 'Series not found');
    const text = typeof body.body === 'string' ? body.body.trim() : '';
    if (text.length < 1 || text.length > 500) return err(res, 400, 'VALIDATION', 'Comment must be 1-500 characters');
    const recent = get("SELECT COUNT(*) n FROM series_comments WHERE userId=? AND createdAt > ?", user.id, new Date(Date.now() - 60000).toISOString());
    if (recent && recent.n >= 5) return err(res, 429, 'RATE_LIMITED', 'Too many comments, try again in a minute');
    const id = auth.uid();
    run('INSERT INTO series_comments(id,seriesId,userId,body,createdAt) VALUES(?,?,?,?,?)', id, s.id, user.id, text, now());
    return ok(res, { success: true, comment: { id, body: text, createdAt: now(), userName: user.name || 'Viewer', mine: true } }, 201);
  }
  if (req.method === 'DELETE' && (m = /^\/comments\/([^/]+)$/.exec(p))) {
    const c = get('SELECT * FROM series_comments WHERE id=?', decodeURIComponent(m[1]));
    if (!c || c.userId !== user.id) return err(res, 404, 'NOT_FOUND', 'Comment not found');
    run('DELETE FROM series_comments WHERE id=?', c.id);
    return ok(res, { success: true });
  }
  if (req.method === 'POST' && (m = /^\/series\/([^/]+)\/rate$/.exec(p))) {
    const s = get('SELECT id FROM series WHERE id=? OR slug=?', decodeURIComponent(m[1]), decodeURIComponent(m[1]));
    if (!s) return err(res, 404, 'NOT_FOUND', 'Series not found');
    const stars = body.stars;
    if (!Number.isInteger(stars) || stars < 1 || stars > 5) return err(res, 400, 'VALIDATION', 'stars must be an integer 1-5');
    run('INSERT INTO series_ratings(userId,seriesId,stars,updatedAt) VALUES(?,?,?,?) ON CONFLICT(userId,seriesId) DO UPDATE SET stars=excluded.stars, updatedAt=excluded.updatedAt', user.id, s.id, stars, now());
    const agg = get('SELECT AVG(stars) a, COUNT(*) n FROM series_ratings WHERE seriesId=?', s.id);
    const avg = Math.round(agg.a * 10) / 10;
    run('UPDATE series SET ratingAvg=?, ratingCount=? WHERE id=?', avg, agg.n, s.id);
    return ok(res, { success: true, ratingAvg: avg, ratingCount: agg.n, myRating: stars });
  }
  if (req.method === 'GET' && (m = /^\/series\/([^/]+)\/my-rating$/.exec(p))) {
    const s = get('SELECT id FROM series WHERE id=? OR slug=?', decodeURIComponent(m[1]), decodeURIComponent(m[1]));
    if (!s) return err(res, 404, 'NOT_FOUND', 'Series not found');
    const r = get('SELECT stars FROM series_ratings WHERE userId=? AND seriesId=?', user.id, s.id);
    return ok(res, { myRating: r ? r.stars : 0 });
  }
  // ---------- SOCIAL ----------
  for (const [action, field, key] of [['like', 'liked', 'like'], ['favorite', 'favorite', 'add'], ['follow', 'following', 'follow']]) {
    if (req.method === 'POST' && (m = new RegExp(`^/series/([^/]+)/${action}$`).exec(p))) {
      const s = get('SELECT * FROM series WHERE id=? OR slug=?', decodeURIComponent(m[1]), decodeURIComponent(m[1]));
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
      const prevRow = get(`SELECT ${field} v FROM user_series WHERE userId=? AND seriesId=?`, user.id, s.id);
      const prev = !!(prevRow && prevRow.v);
      run(`INSERT INTO user_series(userId,seriesId,${field}) VALUES(?,?,?) ON CONFLICT(userId,seriesId) DO UPDATE SET ${field}=excluded.${field}`, user.id, s.id, want ? 1 : 0);
      if (action === 'like' && want !== prev) { run('UPDATE series SET likeCount=MAX(0,likeCount+?) WHERE id=?', want ? 1 : -1, s.id); if (want) bumpDailyEvent(user.id, 'likes'); }
      const fresh = get('SELECT * FROM series WHERE id=?', s.id);
      return ok(res, { success: true, likeCount: fresh.likeCount });
    }
  }
  if (req.method === 'GET' && p === '/me/library/my-list')
    return ok(res, { series: all('SELECT sr.* FROM user_series u JOIN series sr ON sr.id=u.seriesId WHERE u.userId=? AND u.favorite=1', user.id).map(seriesJson) });
  const histJson = (h) => { const s = get('SELECT * FROM series WHERE id=?', h.seriesId); return s ? { series: seriesJson(s), episodeId: h.episodeId, episodeNumber: h.episodeNumber, positionSeconds: h.positionSeconds, durationSeconds: h.durationSeconds, completed: !!h.completed, watchedAt: h.watchedAt } : null; };
  if (req.method === 'GET' && p === '/me/library/history')
    return ok(res, { history: all('SELECT * FROM watch_history WHERE userId=? ORDER BY watchedAt DESC LIMIT ?', user.id, limit).map(histJson).filter(Boolean) });
  if (req.method === 'GET' && p === '/me/library/continue')
    return ok(res, { history: all('SELECT * FROM watch_history WHERE userId=? AND completed=0 ORDER BY watchedAt DESC LIMIT ?', user.id, limit).map(histJson).filter(Boolean) });
  // Round 2 (S5): per-episode progress for ONE series — watched checkmarks +
  // per-episode resume positions in the player. Additive: watch_history
  // above keeps its one-row-per-series shape for Continue Watching.
  if (req.method === 'GET' && (m = /^\/me\/library\/history\/series\/([^/]+)$/.exec(p))) {
    const sid = decodeURIComponent(m[1]);
    const rows = all('SELECT episodeId, episodeNumber, positionSeconds, durationSeconds, completed FROM episode_progress WHERE userId=? AND seriesId=? ORDER BY episodeNumber', user.id, sid);
    return ok(res, { episodes: rows.map((r) => ({ episodeId: r.episodeId, episodeNumber: r.episodeNumber, positionSeconds: r.positionSeconds, durationSeconds: r.durationSeconds, completed: !!r.completed })) });
  }
  if (req.method === 'DELETE' && p === '/me/library/history') {
    // Clear-all: the per-series shelf rows AND the per-episode progress
    // behind them, so cleared checkmarks/resume positions do not resurrect
    // inside the player.
    run('DELETE FROM watch_history WHERE userId=?', user.id);
    run('DELETE FROM episode_progress WHERE userId=?', user.id);
    return ok(res, { success: true });
  }
  if (req.method === 'DELETE' && (m = /^\/me\/library\/history\/([^/]+)$/.exec(p))) {
    // Per-item remove. Idempotent: removing an absent row is still success.
    const sid = decodeURIComponent(m[1]);
    run('DELETE FROM watch_history WHERE userId=? AND seriesId=?', user.id, sid);
    run('DELETE FROM episode_progress WHERE userId=? AND seriesId=?', user.id, sid);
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
    const seriesRow = get('SELECT * FROM series WHERE id=?', body.seriesId);
    if (!seriesRow) return err(res, 404, 'NOT_FOUND', 'Series not found');
    let ep = null;
    if (body.episodeId) {
      ep = get('SELECT * FROM episodes WHERE id=?', body.episodeId);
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
      const nowMs = Date.now();
      const hw = get('SELECT * FROM watch_progress WHERE userId=? AND episodeId=? AND eventDate=?', user.id, ep.id, today());
      const prevMax = hw ? hw.maxPosition : 0;
      delta = Math.max(0, reported - prevMax);
      const agg = get(`SELECT COALESCE(SUM(creditedSeconds),0) AS creditedTotal,
        MIN(NULLIF(CASE WHEN anchorMs>0 AND lastReportMs>0 THEN MIN(anchorMs,lastReportMs) WHEN anchorMs>0 THEN anchorMs ELSE lastReportMs END, 0)) AS firstAnchorMs
        FROM watch_progress WHERE userId=? AND eventDate=?`, user.id, today());
      const creditedTotal = agg ? agg.creditedTotal || 0 : 0;
      const firstAnchorMs = agg && agg.firstAnchorMs ? agg.firstAnchorMs : nowMs;
      const elapsedSec = Math.max(0, (nowMs - firstAnchorMs) / 1000);
      const allowance = Math.max(0, Math.floor(elapsedSec) + WATCH_GRACE_SECONDS - creditedTotal);
      const credited = Math.min(delta, allowance);
      run('INSERT INTO watch_progress(userId,episodeId,eventDate,maxPosition,lastReportMs,creditedSeconds) VALUES(?,?,?,?,?,?) ON CONFLICT(userId,episodeId,eventDate) DO UPDATE SET maxPosition=MAX(maxPosition, excluded.maxPosition), lastReportMs=excluded.lastReportMs, creditedSeconds=creditedSeconds+excluded.creditedSeconds',
        user.id, ep.id, today(), reported, nowMs, credited);
      if (credited > 0) {
        run('INSERT INTO watch_time_daily(userId,watchDate,seconds,blocksClaimed) VALUES(?,?,?,0) ON CONFLICT(userId,watchDate) DO UPDATE SET seconds=seconds+excluded.seconds', user.id, today(), credited);
        // Chest/mission credit requires a genuinely watched slice of the
        // episode (>= 30 credited seconds today), not a touched episode —
        // previously any delta > 0 inserted the watch_event.
        const totalCredited = (hw ? hw.creditedSeconds || 0 : 0) + credited;
        if (totalCredited >= 30) run('INSERT OR IGNORE INTO watch_events(userId,episodeId,eventDate) VALUES(?,?,?)', user.id, ep.id, today());
      }
    }
    if (body.completed && body.episodeId) {
      // +5 XP the first time this episode is completed today (per-episode daily marker).
      const marker = 'completed:' + body.episodeId;
      if (!dailyEventCount(user.id, marker)) { bumpDailyEvent(user.id, marker); awardXp(user.id, 5); }
    }
    run(`INSERT INTO watch_history(userId,seriesId,episodeId,episodeNumber,positionSeconds,durationSeconds,completed,watchedAt) VALUES(?,?,?,?,?,?,?,?)
      ON CONFLICT(userId,seriesId) DO UPDATE SET episodeId=excluded.episodeId, episodeNumber=excluded.episodeNumber, positionSeconds=excluded.positionSeconds, durationSeconds=excluded.durationSeconds, completed=excluded.completed, watchedAt=excluded.watchedAt`,
      user.id, body.seriesId, body.episodeId || null, body.episodeNumber || 1, reported, epDur || body.durationSeconds || 0, body.completed ? 1 : 0, now());
    if (ep) {
      // Round 2 (S5): per-episode progress alongside the per-series row.
      // Position follows the latest (clamped) report, like watch_history;
      // `completed` is STICKY (MAX) — a finished episode keeps its watched
      // checkmark even if a later progress post for it arrives without the
      // flag (the client ORs it, this is the server-side backstop).
      run(`INSERT INTO episode_progress(userId,episodeId,seriesId,episodeNumber,positionSeconds,durationSeconds,completed,updatedAt) VALUES(?,?,?,?,?,?,?,?)
        ON CONFLICT(userId,episodeId) DO UPDATE SET seriesId=excluded.seriesId, episodeNumber=excluded.episodeNumber, positionSeconds=excluded.positionSeconds, durationSeconds=excluded.durationSeconds, completed=MAX(completed, excluded.completed), updatedAt=excluded.updatedAt`,
        user.id, ep.id, body.seriesId, body.episodeNumber || ep.episodeNumber || 1, reported, epDur || body.durationSeconds || 0, body.completed ? 1 : 0, now());
    }
    return ok(res, { success: true });
  }
  if (req.method === 'POST' && p === '/content/share') {
    // Mission progress counts at most ONE share per series per day, and the
    // series must exist (previously a bare POST farmed the shares mission).
    const sid = body.seriesId;
    if (!sid || !get('SELECT 1 x FROM series WHERE id=? OR slug=?', sid, sid)) return err(res, 400, 'VALIDATION', 'A valid seriesId is required');
    const srow = get('SELECT id FROM series WHERE id=? OR slug=?', sid, sid);
    const ins = run('INSERT OR IGNORE INTO share_events(userId,seriesId,eventDate) VALUES(?,?,?)', user.id, srow.id, today());
    if (ins.changes > 0) bumpDailyEvent(user.id, 'shares');
    return ok(res, { success: true });
  }
  if (req.method === 'POST' && p === '/content/view') {
    if (body.type === 'series') run('UPDATE series SET viewCount=viewCount+1 WHERE id=?', body.id);
    if (body.type === 'episode') run('UPDATE episodes SET viewCount=viewCount+1 WHERE id=?', body.id);
    return ok(res, { success: true });
  }
  // ---------- COINS / REWARDS ----------
  if (req.method === 'GET' && p === '/me/coins') return ok(res, { balance: user.coinBalance });
  if (req.method === 'GET' && p === '/rewards') return ok(res, rewardsState(user));
  if (req.method === 'POST' && p === '/rewards/checkin') {
    if (get('SELECT 1 x FROM checkins WHERE userId=? AND claimDate=?', user.id, today())) return ok(res, { success: false, coins: 0 });
    // The ladder day follows the streak WITH the 1-day grace (see
    // streakStatus): missing exactly one day pauses the ladder, missing
    // 2+ restarts it at Day 1 instead of advancing on lifetime count.
    const streakBefore = streakBeforeToday(user.id);
    const dayIndex = (streakBefore % 7) + 1;
    // Payout: round((base + (level-1)*levelBonus + min(streak, streakCap)*streakBonus) * eventMultiplier)
    const level = levelFromXp(user.xp || 0);
    const coins = Math.round((sCheckin()[dayIndex - 1]
      + (level - 1) * settings.getSetting('checkin_level_bonus')
      + Math.min(streakBefore, settings.getSetting('checkin_streak_cap')) * settings.getSetting('checkin_streak_bonus')) * eventMultiplier());
    tx(() => {
      run('INSERT INTO checkins(userId,claimDate,dayIndex,coins,createdAt) VALUES(?,?,?,?,?)', user.id, today(), dayIndex, coins, now());
      grantCoins(user.id, coins, 'checkin', String(dayIndex));
      bumpDailyEvent(user.id, 'checkin');
      awardXp(user.id, 10);
    });
    return ok(res, { success: true, coins });
  }
  // ---------- PHASE 2: WHEEL / CHESTS / WATCH-TIME / MISSIONS ----------
  if (req.method === 'POST' && p === '/rewards/wheel/spin') {
    if (!settings.getSetting('wheel_enabled')) return err(res, 403, 'FEATURE_DISABLED', 'The reward wheel is disabled');
    const freePerDay = settings.getSetting('wheel_free_spins_per_day');
    const row = get('SELECT * FROM wheel_spins WHERE userId=? AND spinDate=?', user.id, today());
    const freeUsed = row ? row.freeUsed : 0;
    const totalSpins = row ? row.totalSpins : 0;
    const isFreeSpin = freeUsed < freePerDay;
    // F6: paid spins are capped per day. They were UNCAPPED, and with the
    // event multiplier applied to winnings (admin events up to 100x) any
    // multiplier >= 2 made a 20-coin paid spin positive-EV (EV 13.3 at 1x)
    // — an unbounded mint bounded only by the API rate limit.
    const paidCap = settings.getSetting('wheel_paid_spins_per_day');
    const paidUsed = Math.max(0, totalSpins - freeUsed);
    if (!isFreeSpin && paidUsed >= paidCap) return err(res, 429, 'WHEEL_PAID_CAP', 'Daily paid spin limit reached');
    const segments = settings.getSetting('wheel_segments');
    const weights = settings.getSetting('wheel_weights');
    let segmentIndex = 0;
    if (Array.isArray(weights) && weights.length === segments.length && weights.reduce((a, b) => a + b, 0) > 0) {
      let r = Math.random() * weights.reduce((a, b) => a + b, 0);
      for (let i = 0; i < weights.length; i++) { r -= weights[i]; if (r < 0) { segmentIndex = i; break; } segmentIndex = i; }
    } else segmentIndex = Math.floor(Math.random() * segments.length);
    // F6: payouts use a CLAMPED multiplier — min(active event multiplier,
    // wheel_max_payout_multiplier). At the default cap of 1 the wheel EV
    // stays below the paid-spin cost at all times, so no event can turn
    // paid spins profitable; free spins are bounded by
    // wheel_free_spins_per_day regardless of the multiplier.
    const payoutMult = Math.min(eventMultiplier(), settings.getSetting('wheel_max_payout_multiplier'));
    const coins = Math.round((segments[segmentIndex] || 0) * payoutMult);
    // Spin consumption + optional paid cost + winnings + XP commit together.
    const balance = tx(() => {
      let b = user.coinBalance;
      if (isFreeSpin) {
        run('INSERT INTO wheel_spins(userId,spinDate,freeUsed,totalSpins) VALUES(?,?,1,1) ON CONFLICT(userId,spinDate) DO UPDATE SET freeUsed=freeUsed+1, totalSpins=totalSpins+1', user.id, today());
      } else {
        const cost = settings.getSetting('wheel_extra_spin_cost');
        if (user.coinBalance < cost) return err(res, 402, 'INSUFFICIENT_COINS', `Need ${cost} coins for an extra spin, balance is ${user.coinBalance}`), null;
        b = grantCoins(user.id, -cost, 'wheel_spin_cost', null);
        run('INSERT INTO wheel_spins(userId,spinDate,freeUsed,totalSpins) VALUES(?,?,0,1) ON CONFLICT(userId,spinDate) DO UPDATE SET totalSpins=totalSpins+1', user.id, today());
      }
      if (coins > 0) b = grantCoins(user.id, coins, 'wheel', String(segmentIndex));
      awardXp(user.id, 2);
      return b;
    });
    if (balance === null) return; // 402 already sent inside the transaction
    const after = get('SELECT * FROM wheel_spins WHERE userId=? AND spinDate=?', user.id, today());
    const afterPaidUsed = after ? Math.max(0, after.totalSpins - after.freeUsed) : paidUsed;
    return ok(res, { success: true, segmentIndex, coins, balance, spinsLeft: Math.max(0, freePerDay - (after ? after.freeUsed : 0)), paidSpinsLeft: Math.max(0, paidCap - afterPaidUsed) });
  }
  if (req.method === 'POST' && (m = /^\/rewards\/chests\/([^/]+)\/claim$/.exec(p))) {
    if (!settings.getSetting('chests_enabled')) return err(res, 403, 'FEATURE_DISABLED', 'Watch chests are disabled');
    const cm = /^chest_(\d+)$/.exec(decodeURIComponent(m[1]));
    const milestone = cm ? settings.getSetting('chest_milestones').find((ms) => ms.threshold === parseInt(cm[1], 10)) : null;
    if (!milestone) return err(res, 404, 'NOT_FOUND', 'Chest not found');
    const distinctToday = get('SELECT COUNT(DISTINCT episodeId) c FROM watch_events WHERE userId=? AND eventDate=?', user.id, today()).c;
    if (distinctToday < milestone.threshold) return err(res, 403, 'CHEST_LOCKED', `Watch ${milestone.threshold} episodes today to unlock this chest`);
    if (get('SELECT 1 x FROM chest_claims WHERE userId=? AND chestDate=? AND threshold=?', user.id, today(), milestone.threshold))
      return err(res, 409, 'ALREADY_CLAIMED', 'Chest already claimed today');
    // Chests pay the FIXED milestone coins — no event multiplier (by design).
    const balance = tx(() => {
      run('INSERT INTO chest_claims(userId,chestDate,threshold,coins,claimedAt) VALUES(?,?,?,?,?)', user.id, today(), milestone.threshold, milestone.coins, now());
      const b = grantCoins(user.id, milestone.coins, 'chest', 'chest_' + milestone.threshold);
      awardXp(user.id, 5);
      return b;
    });
    return ok(res, { success: true, coins: milestone.coins, balance });
  }
  if (req.method === 'POST' && p === '/rewards/watch-time/claim') {
    if (!settings.getSetting('watch_time_enabled')) return err(res, 403, 'FEATURE_DISABLED', 'Watch-time rewards are disabled');
    const wt = watchTimeState(user.id);
    // claimableCoins is already multiplier-applied AND clamped to the daily
    // cap on actual coins paid (see watchTimeState) — pay exactly that.
    // Mirrors /rewards/ad cap semantics: nothing claimable -> 200 {success:false, coins:0}.
    if (wt.claimableCoins <= 0) return ok(res, { success: false, coins: 0, balance: user.coinBalance });
    const coins = wt.claimableCoins;
    const balance = tx(() => {
      run('UPDATE watch_time_daily SET blocksClaimed=?, paidCoins=paidCoins+? WHERE userId=? AND watchDate=?', wt.totalBlocks, coins, user.id, today());
      return grantCoins(user.id, coins, 'watch_time', null);
    });
    return ok(res, { success: true, coins, balance });
  }
  if (req.method === 'POST' && (m = /^\/rewards\/missions\/([^/]+)\/claim$/.exec(p))) {
    if (!settings.getSetting('missions_enabled')) return err(res, 403, 'FEATURE_DISABLED', 'Daily missions are disabled');
    const mission = get('SELECT * FROM missions WHERE slug=?', decodeURIComponent(m[1]));
    if (!mission || mission.active === 0) return err(res, 404, 'NOT_FOUND', 'Mission not found');
    if (missionProgress(user.id, mission) < mission.target) return err(res, 403, 'MISSION_INCOMPLETE', 'Mission target not reached yet');
    if (get('SELECT 1 x FROM mission_claims WHERE userId=? AND slug=? AND claimDate=?', user.id, mission.slug, today()))
      return err(res, 409, 'ALREADY_CLAIMED', 'Mission already claimed today');
    const balance = tx(() => {
      run('INSERT INTO mission_claims(userId,slug,claimDate) VALUES(?,?,?)', user.id, mission.slug, today());
      const b = grantCoins(user.id, mission.coins, 'mission', mission.slug); // no event multiplier on missions
      awardXp(user.id, 10);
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
    if (!settings.getSetting('ads_enabled')) return ok(res, { success: false, reason: 'ADS_DISABLED' });
    const row = get('SELECT * FROM ad_rewards WHERE userId=? AND claimDate=?', user.id, today());
    const count = row ? row.count : 0;
    if (count >= sAdCap()) return ok(res, { success: false, reason: 'AD_DAILY_CAP' });
    // F6R: fail closed when no real HMAC secret is configured (see
    // adTokenSecret) — never mint forgeable tokens.
    if (!adTokenSecret()) return err(res, 503, 'AD_NOT_CONFIGURED', 'Rewarded ads are not configured on this server');
    const slot = count + 1;
    const iat = Math.floor(Date.now() / 1000);
    const exp = iat + settings.getSetting('ad_token_ttl_seconds');
    return ok(res, { success: true, adToken: adToken(user.id, today(), slot, iat, exp), expiresAt: exp });
  }
  if (req.method === 'POST' && p === '/rewards/ad') {
    if (!settings.getSetting('ads_enabled')) return ok(res, { success: false, coins: 0, reason: 'ADS_DISABLED' });
    const amount = sAdAmount(); // settings store is authoritative for the rewarded-ad amount
    const row = get('SELECT * FROM ad_rewards WHERE userId=? AND claimDate=?', user.id, today());
    const count = row ? row.count : 0;
    if (count >= sAdCap()) return ok(res, { success: false, coins: 0 }); // no row yet = 0 claims: a cap of 0 must block the FIRST claim too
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
    const adAgeSec = Math.floor(Date.now() / 1000) - tok.iat;
    if (adAgeSec < settings.getSetting('ad_min_watch_seconds')) return err(res, 403, 'AD_TOO_FAST', 'This ad session is too young to claim');
    tx(() => {
      run('INSERT INTO ad_rewards(userId,claimDate,count) VALUES(?,?,1) ON CONFLICT(userId,claimDate) DO UPDATE SET count=count+1', user.id, today());
      grantCoins(user.id, amount, 'ad_reward', null);
    });
    return ok(res, { success: true, coins: amount });
  }
  if (req.method === 'POST' && (m = /^\/rewards\/tasks\/([^/]+)\/complete$/.exec(p))) {
    const t = get('SELECT * FROM reward_tasks WHERE slug=?', decodeURIComponent(m[1]));
    if (!t || t.active === 0) return err(res, 404, 'NOT_FOUND', 'Task not found');
    if (get('SELECT 1 x FROM user_reward_tasks WHERE userId=? AND slug=?', user.id, t.slug)) return ok(res, { success: false, coins: 0 });
    // SIM-A F4: connect_email pays for LINKING an email — a guest account
    // has none by definition, so guests cannot claim it. (rate_app /
    // enable_notifications stay honor-system by design.)
    if (t.slug === 'connect_email' && (user.isGuest || !user.email))
      return err(res, 403, 'EMAIL_LINK_REQUIRED', 'Connect an email to your account before claiming this task');
    const isMilestone = t.actionType === 'watch_episodes' || t.actionType === 'collect_series';
    if (isMilestone && taskProgress(user.id, t) < t.target) return ok(res, { success: false, coins: 0 });
    tx(() => {
      run('INSERT INTO user_reward_tasks(userId,slug,completedAt) VALUES(?,?,?)', user.id, t.slug, now());
      grantCoins(user.id, t.coins, 'reward_task', t.slug);
      awardXp(user.id, 5);
    });
    return ok(res, { success: true, coins: t.coins });
  }
  // ---------- NOTIFICATIONS ----------
  if (req.method === 'GET' && p === '/notifications') {
    const items = all('SELECT * FROM notifications WHERE userId=? ORDER BY createdAt DESC LIMIT 100', user.id)
      .map((n) => ({ id: n.id, userId: n.userId, type: n.type, title: n.title, body: n.body, imageUrl: n.imageUrl, payload: n.payload ? JSON.parse(n.payload) : null, readAt: n.readAt, createdAt: n.createdAt }));
    return ok(res, { items, unread: items.filter((i) => !i.readAt).length });
  }
  if (req.method === 'POST' && p === '/notifications/read') {
    // FIX-1 V1: ids, when present, must be an array of strings — a mixed
    // array like [1, null, {}, []] used to throw TypeError on binding and
    // 500. (Absent ids keeps the mark-all-read behaviour.)
    if (body.ids !== undefined && (!Array.isArray(body.ids) || body.ids.some((id) => typeof id !== 'string')))
      return err(res, 400, 'VALIDATION', 'ids must be an array of strings');
    if (Array.isArray(body.ids) && body.ids.length) body.ids.forEach((id) => run('UPDATE notifications SET readAt=? WHERE id=? AND userId=?', now(), id, user.id));
    else run('UPDATE notifications SET readAt=? WHERE userId=? AND readAt IS NULL', now(), user.id);
    return ok(res, { success: true });
  }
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
function adminHandle(req, res, url, body) {
  if (!adminTokenMatches(req.headers['x-admin-token'])) return err(res, 401, 'UNAUTHORIZED', 'Invalid X-Admin-Token');
  const p = url.pathname.replace(/^\/api\/v1\/admin/, ''); let m;
  // What the app receives: stored hero_json, the effective values (stored over app defaults), the API/app version pair and live counters for the new features.
  if (req.method === 'GET' && p === '/bubble-notify') {
    const c = bubbleNotifyCfg();
    if (!c.enabled) return ok(res, { enabled: false, config: c, counts: null });
    bubbleEnsureTable();
    return ok(res, { enabled: true, config: c, counts: all('SELECT status, COUNT(*) n FROM bubble_notifications GROUP BY status') });
  }
  if (req.method === 'GET' && p === '/wiring') {
    const stored = heroCfg();
    const wk = utcToday();
    return ok(res, { appVersion: APP_VERSION, stored, effective: heroDefaults.heroEffective(stored),
      counters: {
        gameCoinsToday: get("SELECT COALESCE(SUM(amount),0) v FROM coin_transactions WHERE type IN ('snake','match3') AND substr(createdAt,1,10)=?", wk).v,
        lanternCoinsToday: get("SELECT COALESCE(SUM(amount),0) v FROM coin_transactions WHERE type='lantern_coin' AND substr(createdAt,1,10)=?", wk).v,
        accessorySpendToday: -get("SELECT COALESCE(SUM(amount),0) v FROM coin_transactions WHERE type='accessory' AND substr(createdAt,1,10)=?", wk).v,
        watchSecondsToday: get('SELECT COALESCE(SUM(seconds),0) v FROM watch_time_daily WHERE watchDate=?', wk).v,
        players: get('SELECT COUNT(*) c FROM users').c } });
  }
  if (req.method === 'GET' && p === '/stats') {
    const views = get('SELECT COALESCE(SUM(viewCount),0) v FROM series').v + get('SELECT COALESCE(SUM(viewCount),0) v FROM episodes').v;
    const granted = get("SELECT COALESCE(SUM(amount),0) v FROM coin_transactions WHERE amount>0").v;
    const txJson = (t) => { const u = get('SELECT email,name FROM users WHERE id=?', t.userId); return { id: t.id, userId: t.userId, userEmail: u ? u.email : null, userName: u ? u.name : null, amount: t.amount, type: t.type, refId: t.refId, balanceAfter: t.balanceAfter, createdAt: t.createdAt }; };
    return ok(res, { users: get('SELECT COUNT(*) c FROM users').c, series: get('SELECT COUNT(*) c FROM series').c, episodes: get('SELECT COUNT(*) c FROM episodes').c, views, coinsGranted: granted,
      newUsersToday: get("SELECT COUNT(*) c FROM users WHERE substr(createdAt,1,10)=?", utcToday()).c,
      coinsInCirculation: get('SELECT COALESCE(SUM(coinBalance),0) v FROM users').v,
      vipUsers: get('SELECT COUNT(*) c FROM users WHERE isPro=1').c,
      topSeries: all('SELECT id,title,viewCount FROM series ORDER BY viewCount DESC LIMIT 5'),
      recentTransactions: all('SELECT * FROM coin_transactions ORDER BY createdAt DESC, rowid DESC LIMIT 10').map(txJson) });
  }
  // ---------- ANALYTICS (dashboard: most watched, drop-off, users, coins, referrals) ----------
  if (req.method === 'GET' && p === '/analytics') {
    const days = (n) => Array.from({ length: n }, (_, i) => dateShift(utcToday(), -(n - 1 - i)));
    const last14 = days(14);
    const signups = Object.fromEntries(all("SELECT substr(createdAt,1,10) d, COUNT(*) c FROM users WHERE substr(createdAt,1,10)>=? GROUP BY d", last14[0]).map((r) => [r.d, r.c]));
    const active = Object.fromEntries(all('SELECT eventDate d, COUNT(DISTINCT userId) c FROM watch_events WHERE eventDate>=? GROUP BY d', last14[0]).map((r) => [r.d, r.c]));
    const topSeries = all(`SELECT s.id, s.title, s.viewCount,
        (SELECT COUNT(DISTINCT userId) FROM episode_progress ep WHERE ep.seriesId=s.id) watchers,
        (SELECT COUNT(*) FROM user_series us WHERE us.seriesId=s.id) saves
      FROM series s ORDER BY (s.viewCount + 10 * (SELECT COUNT(DISTINCT userId) FROM episode_progress ep WHERE ep.seriesId=s.id)) DESC LIMIT 10`);
    const dropSeriesId = url.searchParams.get('seriesId') || (topSeries[0] && topSeries[0].id) || null;
    let dropOff = [];
    if (dropSeriesId) {
      dropOff = all(`SELECT e.episodeNumber n, COUNT(DISTINCT ep.userId) viewers,
          COALESCE(SUM(CASE WHEN ep.completed=1 THEN 1 ELSE 0 END),0) completed
        FROM episodes e LEFT JOIN episode_progress ep ON ep.episodeId=e.id WHERE e.seriesId=? GROUP BY e.id ORDER BY e.episodeNumber LIMIT 120`, dropSeriesId);
    }
    const coinsByType = all('SELECT type, COALESCE(SUM(CASE WHEN amount>0 THEN amount ELSE 0 END),0) earned, COALESCE(SUM(CASE WHEN amount<0 THEN -amount ELSE 0 END),0) spent, COUNT(*) n FROM coin_transactions GROUP BY type ORDER BY earned DESC');
    const watchTotals = get('SELECT COALESCE(SUM(seconds),0) s FROM watch_time_daily');
    const watchToday = get('SELECT COALESCE(SUM(seconds),0) s FROM watch_time_daily WHERE watchDate=?', utcToday());
    const refTotal = get('SELECT COUNT(*) c FROM users WHERE referredBy IS NOT NULL').c;
    const topReferrers = all(`SELECT r.id, COALESCE(r.name, r.email, r.id) who, r.referralCode code, COUNT(u.id) invited
      FROM users u JOIN users r ON r.id=u.referredBy GROUP BY r.id ORDER BY invited DESC LIMIT 10`);
    return ok(res, {
      totals: { users: get('SELECT COUNT(*) c FROM users').c, vip: get('SELECT COUNT(*) c FROM users WHERE isPro=1').c,
        activeToday: (active[utcToday()] || 0), active7d: get('SELECT COUNT(DISTINCT userId) c FROM watch_events WHERE eventDate>=?', dateShift(utcToday(), -6)).c,
        watchMinutesTotal: Math.round(watchTotals.s / 60), watchMinutesToday: Math.round(watchToday.s / 60),
        episodeUnlocks: get('SELECT COUNT(*) c FROM episode_unlocks').c, coinsInCirculation: get('SELECT COALESCE(SUM(coinBalance),0) v FROM users').v },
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
          const sid = auth.uid();
          run('INSERT INTO scheduled_push(id,title,body,deepLink,imageUrl,sendAt,status,createdAt) VALUES(?,?,?,?,?,?,?,?)', sid, title, text, deepLink || null, imageUrl || null, when.toISOString(), 'pending', now());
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
  if (req.method === 'GET' && p === '/push/scheduled') return ok(res, { items: all('SELECT * FROM scheduled_push ORDER BY sendAt DESC LIMIT 50') });
  { const dm = /^\/push\/scheduled\/([^/]+)$/.exec(p); if (dm && req.method === 'DELETE') { run("DELETE FROM scheduled_push WHERE id=? AND status='pending'", decodeURIComponent(dm[1])); return ok(res, { deleted: true }); } }
  if (req.method === 'GET' && p === '/push/log') return ok(res, { items: all('SELECT * FROM push_log ORDER BY createdAt DESC LIMIT 30') });
  // ---------- IMAGE ADS (admin CRUD) ----------
  if (p === '/image-ads' || /^\/image-ads\/[^/]+(\/image)?$/.test(p)) {
    if (req.method === 'GET' && p === '/image-ads') return ok(res, { items: all('SELECT * FROM image_ads ORDER BY sortOrder, createdAt').map(imageAdJson) });
    const clampInt = (v, lo, hi, d) => { const n = parseInt(v, 10); return Number.isFinite(n) ? Math.min(hi, Math.max(lo, n)) : d; };
    if (req.method === 'POST' && p === '/image-ads') {
      const title = String(body.title || '').trim(); if (!title) return err(res, 400, 'VALIDATION', 'title is required');
      const placement = AD_PLACEMENTS.includes(body.placement) ? body.placement : 'home';
      const id = auth.uid();
      run('INSERT INTO image_ads(id,title,imageUrl,linkUrl,skipSeconds,placement,everyN,maxPerDay,repeatSeconds,sortOrder,active,createdAt) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)', id, title, body.imageUrl || null, body.linkUrl || null, clampInt(body.skipSeconds, 0, 120, 15), placement, clampInt(body.everyN, 1, 100, 1), clampInt(body.maxPerDay, 1, 500, 3), clampInt(body.repeatSeconds, 0, 86400, 0), clampInt(body.sortOrder, 0, 1e6, 0), body.active === false ? 0 : 1, new Date().toISOString());
      return ok(res, imageAdJson(get('SELECT * FROM image_ads WHERE id=?', id)), 201);
    }
    const am = /^\/image-ads\/([^/]+)(\/image)?$/.exec(p);
    const ad = am ? get('SELECT * FROM image_ads WHERE id=?', decodeURIComponent(am[1])) : null;
    if (!ad) return err(res, 404, 'NOT_FOUND', 'Ad not found');
    if (req.method === 'DELETE' && !am[2]) { run('DELETE FROM image_ads WHERE id=?', ad.id); return ok(res, { deleted: true }); }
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
      if (cols.length) run(`UPDATE image_ads SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...vals, ad.id);
      return ok(res, imageAdJson(get('SELECT * FROM image_ads WHERE id=?', ad.id)));
    }
    if (req.method === 'POST' && am[2]) {
      const saved = saveImage(body.dataBase64, 'ad-' + ad.id);
      if (saved.error) return err(res, 400, 'VALIDATION', saved.error);
      run('UPDATE image_ads SET imageUrl=? WHERE id=?', saved.url, ad.id);
      return ok(res, imageAdJson(get('SELECT * FROM image_ads WHERE id=?', ad.id)));
    }
    return err(res, 405, 'METHOD_NOT_ALLOWED', 'Unsupported');
  }
  // ---------- SETTINGS ----------
  if (p === '/settings') {
    if (req.method === 'GET') return ok(res, { settings: settings.getSettings() });
    if (req.method === 'PATCH') { const r = settings.updateSettings(body); if (r.error) return err(res, 400, 'VALIDATION', r.error); return ok(res, { settings: r.settings }); }
  }
  // ---------- PHASE 2: MISSIONS CRUD ----------
  if (p === '/missions' || p.startsWith('/missions/')) {
    const MISSION_METRICS = ['watch_episodes', 'watch_minutes', 'likes', 'shares', 'checkin'];
    const missionJson = (ms) => ({ slug: ms.slug, title: ms.title, description: ms.description, metric: ms.metric, target: ms.target, coins: ms.coins, sortOrder: ms.sortOrder, active: ms.active !== 0 });
    if (req.method === 'GET' && p === '/missions') return ok(res, { items: all('SELECT * FROM missions ORDER BY sortOrder').map(missionJson) });
    if (req.method === 'POST' && p === '/missions') {
      if (!body.slug || !body.title) return err(res, 400, 'VALIDATION', 'slug and title are required');
      if (!MISSION_METRICS.includes(body.metric)) return err(res, 400, 'VALIDATION', `metric must be one of ${MISSION_METRICS.join('|')}`);
      if (get('SELECT 1 x FROM missions WHERE slug=?', body.slug)) return err(res, 409, 'CONFLICT', 'A mission with this slug already exists');
      // Negative coins would make claims DEDUCT coins (security audit AD7).
      const numErr = normalizeEconomyNumbers(body);
      if (numErr) return err(res, 400, 'VALIDATION', numErr);
      run('INSERT INTO missions(slug,title,description,metric,target,coins,sortOrder,active) VALUES(?,?,?,?,?,?,?,?)', body.slug, body.title, body.description || null, body.metric, body.target ?? 1, body.coins ?? 0, body.sortOrder ?? 0, body.active === false ? 0 : 1);
      return ok(res, missionJson(get('SELECT * FROM missions WHERE slug=?', body.slug)), 201);
    }
    if ((m = /^\/missions\/([^/]+)$/.exec(p))) {
      const slug = decodeURIComponent(m[1]);
      const ms = get('SELECT * FROM missions WHERE slug=?', slug);
      if (!ms) return err(res, 404, 'NOT_FOUND', 'Mission not found');
      if (req.method === 'PATCH') {
        if (body.metric !== undefined && !MISSION_METRICS.includes(body.metric)) return err(res, 400, 'VALIDATION', `metric must be one of ${MISSION_METRICS.join('|')}`);
        const numErr = normalizeEconomyNumbers(body);
        if (numErr) return err(res, 400, 'VALIDATION', numErr);
        const F = ['title', 'description', 'metric', 'target', 'coins', 'sortOrder']; const cols = F.filter((f) => body[f] !== undefined);
        if (body.active !== undefined) { cols.push('active'); body.active = body.active ? 1 : 0; }
        if (cols.length) run(`UPDATE missions SET ${cols.map((c) => c + '=?').join(',')} WHERE slug=?`, ...cols.map((c) => body[c]), slug);
        return ok(res, missionJson(get('SELECT * FROM missions WHERE slug=?', slug)));
      }
      if (req.method === 'DELETE') { run('DELETE FROM missions WHERE slug=?', slug); return ok(res, { success: true }); }
    }
  }
  // ---------- PHASE 2: EVENTS CRUD (multiplier windows) ----------
  if (p === '/events' || p.startsWith('/events/')) {
    const eventJson = (e) => ({ id: e.id, name: e.name, multiplier: e.multiplier, startsAt: e.startsAt, endsAt: e.endsAt, active: e.active !== 0, createdAt: e.createdAt });
    if (req.method === 'GET' && p === '/events') return ok(res, { items: all('SELECT * FROM events ORDER BY createdAt DESC').map(eventJson) });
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
      const id = body.id || auth.uid();
      run('INSERT INTO events(id,name,multiplier,startsAt,endsAt,active,createdAt) VALUES(?,?,?,?,?,?,?)', id, body.name, mult, sd.value, ed.value, body.active === false ? 0 : 1, now());
      return ok(res, eventJson(get('SELECT * FROM events WHERE id=?', id)), 201);
    }
    if ((m = /^\/events\/([^/]+)$/.exec(p))) {
      const id = decodeURIComponent(m[1]);
      const ev = get('SELECT * FROM events WHERE id=?', id);
      if (!ev) return err(res, 404, 'NOT_FOUND', 'Event not found');
      if (req.method === 'PATCH') {
        if (body.multiplier !== undefined && (!Number.isFinite(Number(body.multiplier)) || Number(body.multiplier) <= 0 || Number(body.multiplier) > 100)) return err(res, 400, 'VALIDATION', 'multiplier must be a positive number no greater than 100');
        for (const df of ['startsAt', 'endsAt']) if (body[df] !== undefined) { const nd = normEventDate(body[df]); if (nd.error) return err(res, 400, 'VALIDATION', nd.error); body[df] = nd.value; }
        const F = ['name', 'multiplier', 'startsAt', 'endsAt']; const cols = F.filter((f) => body[f] !== undefined);
        if (body.active !== undefined) { cols.push('active'); body.active = body.active ? 1 : 0; }
        if (cols.length) run(`UPDATE events SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...cols.map((c) => body[c]), id);
        return ok(res, eventJson(get('SELECT * FROM events WHERE id=?', id)));
      }
      if (req.method === 'DELETE') { run('DELETE FROM events WHERE id=?', id); return ok(res, { success: true }); }
    }
  }
  // ---------- PHASE 2: CAPTIONS ADMIN ----------
  if (req.method === 'GET' && p === '/captions') {
    const eps = all('SELECT ct.episodeId, ct.id trackId, ct.lang, ct.source, ct.status, e.seriesId, e.episodeNumber, e.title FROM caption_tracks ct JOIN episodes e ON e.id=ct.episodeId ORDER BY e.seriesId, e.episodeNumber, ct.lang');
    const byEp = new Map();
    for (const r of eps) {
      if (!byEp.has(r.episodeId)) byEp.set(r.episodeId, { episodeId: r.episodeId, seriesId: r.seriesId, episodeNumber: r.episodeNumber, title: r.title, tracks: [] });
      byEp.get(r.episodeId).tracks.push({ id: r.trackId, lang: r.lang, source: r.source, status: r.status });
    }
    const jobs = all('SELECT * FROM caption_jobs ORDER BY createdAt DESC, rowid DESC LIMIT 50')
      .map((j) => ({ id: j.id, episodeId: j.episodeId, status: j.status, step: j.step, error: j.error, createdAt: j.createdAt, finishedAt: j.finishedAt }));
    return ok(res, { episodes: [...byEp.values()], jobs });
  }
  if (req.method === 'DELETE' && (m = /^\/captions\/([^/]+)$/.exec(p))) {
    run('DELETE FROM caption_tracks WHERE id=?', decodeURIComponent(m[1]));
    return ok(res, { success: true });
  }
  if (req.method === 'POST' && (m = /^\/episodes\/([^/]+)\/captions\/generate$/.exec(p))) {
    const ep = get('SELECT * FROM episodes WHERE id=?', decodeURIComponent(m[1]));
    if (!ep) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    if (!settings.getSetting('captions_enabled')) return err(res, 403, 'FEATURE_DISABLED', 'Captions are disabled in settings');
    // Uncapped targets would create one track + MT call per language
    // (security audit C6); reject instead of silently truncating.
    if (body.targets !== undefined) {
      if (!Array.isArray(body.targets) || body.targets.length > 10 || body.targets.some((t) => typeof t !== 'string' || (t !== 'orig' && !captions.LANG_RE.test(t.trim()))))
        return err(res, 400, 'VALIDATION', 'targets must be an array of at most 10 language codes');
    }
    const jobId = captions.enqueueCaptionJob(ep.id, Array.isArray(body.targets) ? body.targets : undefined);
    return ok(res, { jobId }, 201);
  }
  // ---------- TRANSACTIONS LOG ----------
  if (req.method === 'GET' && p === '/transactions') {
    const tLimit = Math.min(parseInt(url.searchParams.get('limit') || '50', 10) || 50, 200);
    const tOffset = Math.max(parseInt(url.searchParams.get('offset') || '0', 10) || 0, 0);
    const conds = [], args = [];
    if (url.searchParams.get('type')) { conds.push('t.type=?'); args.push(url.searchParams.get('type')); }
    if (url.searchParams.get('userId')) { conds.push('t.userId=?'); args.push(url.searchParams.get('userId')); }
    const where = conds.length ? ' WHERE ' + conds.join(' AND ') : '';
    const total = get(`SELECT COUNT(*) c FROM coin_transactions t${where}`, ...args).c;
    const items = all(`SELECT t.*, u.email userEmail, u.name userName FROM coin_transactions t LEFT JOIN users u ON u.id=t.userId${where} ORDER BY t.createdAt DESC, t.rowid DESC LIMIT ? OFFSET ?`, ...args, tLimit, tOffset);
    return ok(res, { items, total, limit: tLimit, offset: tOffset });
  }
  // ---------- ROUND 4: ORDERS (manual support orders + list) ----------
  if (p === '/orders') {
    if (req.method === 'GET') {
      const oLimit = Math.min(parseInt(url.searchParams.get('limit') || '50', 10) || 50, 200);
      const oOffset = Math.max(parseInt(url.searchParams.get('offset') || '0', 10) || 0, 0);
      const uidFilter = url.searchParams.get('userId');
      const total = uidFilter ? get('SELECT COUNT(*) c FROM orders WHERE userId=?', uidFilter).c : get('SELECT COUNT(*) c FROM orders').c;
      const rows = uidFilter
        ? all('SELECT * FROM orders WHERE userId=? ORDER BY createdAt DESC, rowid DESC LIMIT ? OFFSET ?', uidFilter, oLimit, oOffset)
        : all('SELECT * FROM orders ORDER BY createdAt DESC, rowid DESC LIMIT ? OFFSET ?', oLimit, oOffset);
      return ok(res, { items: rows.map(orderJson), total, limit: oLimit, offset: oOffset });
    }
    if (req.method === 'POST') {
      // Manual order for support cases (e.g. a store purchase that never
      // webhooked). Applies the entitlement through recordOrder — the same
      // single path the RevenueCat webhook uses.
      const target = body.userId ? get('SELECT * FROM users WHERE id=?', body.userId) : null;
      if (!target) return err(res, 404, 'NOT_FOUND', 'User not found');
      if (!body.productId || typeof body.productId !== 'string') return err(res, 400, 'VALIDATION', 'productId is required');
      const kind = body.kind === 'coins' ? 'coins' : 'vip';
      const amount = body.amountCents === undefined ? 0 : Number(body.amountCents);
      if (!Number.isInteger(amount) || amount < 0 || amount > 1e9) return err(res, 400, 'VALIDATION', 'amountCents must be a non-negative integer');
      const order = recordOrder({ userId: target.id, provider: 'manual', productId: body.productId, kind, amountCents: amount, currency: typeof body.currency === 'string' && body.currency ? body.currency : 'USD', status: 'paid' });
      return ok(res, orderJson(order), 201);
    }
  }
  // ---------- REWARD TASKS CRUD ----------
  if (p === '/reward-tasks' || p.startsWith('/reward-tasks/')) {
    const taskJson = (t) => ({ slug: t.slug, title: t.title, description: t.description, coins: t.coins, actionType: t.actionType, target: t.target, sortOrder: t.sortOrder, active: t.active !== 0 });
    if (req.method === 'GET' && p === '/reward-tasks') return ok(res, { items: all('SELECT * FROM reward_tasks ORDER BY sortOrder').map(taskJson) });
    if (req.method === 'POST' && p === '/reward-tasks') {
      if (!body.slug || !body.title) return err(res, 400, 'VALIDATION', 'slug and title are required');
      if (get('SELECT 1 x FROM reward_tasks WHERE slug=?', body.slug)) return err(res, 409, 'CONFLICT', 'A task with this slug already exists');
      const numErr = normalizeEconomyNumbers(body);
      if (numErr) return err(res, 400, 'VALIDATION', numErr);
      run('INSERT INTO reward_tasks(slug,title,description,coins,actionType,sortOrder,target,active) VALUES(?,?,?,?,?,?,?,?)', body.slug, body.title, body.description || null, body.coins ?? 0, body.actionType || null, body.sortOrder ?? 0, body.target ?? 1, body.active === false ? 0 : 1);
      return ok(res, taskJson(get('SELECT * FROM reward_tasks WHERE slug=?', body.slug)), 201);
    }
    if ((m = /^\/reward-tasks\/([^/]+)$/.exec(p))) {
      const slug = decodeURIComponent(m[1]);
      const t = get('SELECT * FROM reward_tasks WHERE slug=?', slug);
      if (!t) return err(res, 404, 'NOT_FOUND', 'Reward task not found');
      if (req.method === 'PATCH') {
        const numErr = normalizeEconomyNumbers(body);
        if (numErr) return err(res, 400, 'VALIDATION', numErr);
        const F = ['title', 'description', 'coins', 'actionType', 'target', 'sortOrder']; const cols = F.filter((f) => body[f] !== undefined);
        if (body.active !== undefined) { cols.push('active'); body.active = body.active ? 1 : 0; }
        if (cols.length) run(`UPDATE reward_tasks SET ${cols.map((c) => c + '=?').join(',')} WHERE slug=?`, ...cols.map((c) => body[c]), slug);
        return ok(res, taskJson(get('SELECT * FROM reward_tasks WHERE slug=?', slug)));
      }
      if (req.method === 'DELETE') { run('DELETE FROM reward_tasks WHERE slug=?', slug); return ok(res, { success: true }); }
    }
  }
  const crud = (table, toJson, fields) => {
    if (req.method === 'GET' && p === `/${table}`) return ok(res, { items: all(`SELECT * FROM ${table === 'genres' ? 'genres' : table} ORDER BY sortOrder`).map(toJson) });
    if (req.method === 'POST' && p === `/${table}`) {
      const id = body.id || (table === 'genres' ? 'genre-' + (body.slug || auth.uid()) : table.slice(0, -1) + '-' + (body.slug || auth.uid()));
      const cols = fields.filter((f) => body[f] !== undefined);
      run(`INSERT INTO ${table}(id,${cols.join(',')}) VALUES(?,${cols.map(() => '?').join(',')})`, id, ...cols.map((c) => body[c]));
      return ok(res, toJson(get(`SELECT * FROM ${table} WHERE id=?`, id)), 201);
    }
    if ((m = new RegExp(`^/${table}/([^/]+)$`).exec(p))) {
      const id = decodeURIComponent(m[1]);
      // Missing rows must 404 — previously PATCH serialized `undefined`
      // (500 with a leaked message, or an empty body) and DELETE lied success.
      if (!get(`SELECT 1 x FROM ${table} WHERE id=?`, id)) return err(res, 404, 'NOT_FOUND', `${table} row not found`);
      if (req.method === 'PATCH') { const cols = fields.filter((f) => body[f] !== undefined); if (cols.length) run(`UPDATE ${table} SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...cols.map((c) => body[c]), id); return ok(res, toJson(get(`SELECT * FROM ${table} WHERE id=?`, id))); }
      if (req.method === 'DELETE') { run(`DELETE FROM ${table} WHERE id=?`, id); return ok(res, { success: true }); }
    }
    return null;
  };
  const SER_FIELDS = ['slug', 'title', 'synopsis', 'tagline', 'coverImageUrl', 'heroImageUrl', 'trailerUrl', 'gradientStart', 'gradientEnd', 'genreId', 'releaseYear', 'totalEpisodes', 'totalSeasons', 'language', 'dubLanguages', 'isVipOnly', 'isExclusive', 'isNew', 'isHot', 'isCompleted', 'isDubbed', 'viewCount', 'likeCount', 'ratingAvg', 'ratingCount', 'rankScore', 'isFeatured', 'sortOrder', 'tags', 'titleAr', 'titleEn', 'synopsisAr', 'synopsisEn'];
  const normSeries = (b) => { const o = { ...b }; for (const k of ['isVipOnly', 'isExclusive', 'isNew', 'isHot', 'isCompleted', 'isDubbed', 'isFeatured']) if (o[k] !== undefined) o[k] = o[k] ? 1 : 0; for (const k of ['dubLanguages', 'tags']) if (Array.isArray(o[k])) o[k] = JSON.stringify(o[k]); return o; };
  // genres / series / episodes need body normalization; handle series separately
  if (p.startsWith('/genres')) { const r = crud('genres', genreJson, ['slug', 'name', 'description', 'iconUrl', 'colorHex', 'sortOrder']); if (r !== null) return; }
  if (p.startsWith('/series') || p.startsWith('/sponsors') || /^\/episodes\/[^/]+\/(subtitles|thumbnail)$/.test(p)) {
    // ----- Cast CRUD: /admin/series/:id/cast[/:castId] (persons + cast_members) -----
    if ((m = /^\/series\/([^/]+)\/cast(?:\/([^/]+))?$/.exec(p))) {
      const sid = decodeURIComponent(m[1]); const castId = m[2] ? decodeURIComponent(m[2]) : null;
      const s = get('SELECT * FROM series WHERE id=? OR slug=?', sid, sid);
      if (!s) return err(res, 404, 'NOT_FOUND', 'Series not found');
      const castJson = (c) => { const per = get('SELECT * FROM persons WHERE id=?', c.personId); return { id: c.id, seriesId: c.seriesId, personId: c.personId, name: per ? per.name : null, personSlug: per ? per.slug : null, gender: per ? per.gender : null, photoUrl: per ? per.imageUrl : null, imageUrl: per ? per.imageUrl : null, characterName: c.characterName, sortOrder: c.sortOrder }; };
      if (req.method === 'GET' && !castId) return ok(res, { items: all('SELECT * FROM cast_members WHERE seriesId=? ORDER BY sortOrder', s.id).map(castJson) });
      if (req.method === 'POST' && !castId) {
        if (!body.name && !body.personId) return err(res, 400, 'VALIDATION', 'name is required');
        let person = body.personId ? get('SELECT * FROM persons WHERE id=?', body.personId) : null;
        if (!person) {
          const base = String(body.name).toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'person';
          let slug = base; let n = 1; while (get('SELECT 1 x FROM persons WHERE slug=?', slug)) slug = base + '-' + (++n);
          const pid = 'person-' + slug;
          run('INSERT INTO persons(id,slug,name,gender,imageUrl) VALUES(?,?,?,?,?)', pid, slug, body.name, body.gender || null, body.photoUrl || body.imageUrl || null);
          person = get('SELECT * FROM persons WHERE id=?', pid);
        } else if (body.photoUrl || body.imageUrl) run('UPDATE persons SET imageUrl=? WHERE id=?', body.photoUrl || body.imageUrl, person.id);
        const cid = auth.uid();
        run('INSERT INTO cast_members(id,seriesId,personId,characterName,sortOrder) VALUES(?,?,?,?,?)', cid, s.id, person.id, body.characterName || null, parseInt(body.sortOrder || '0', 10) || 0);
        return ok(res, castJson(get('SELECT * FROM cast_members WHERE id=?', cid)), 201);
      }
      if (castId) {
        const c = get('SELECT * FROM cast_members WHERE id=? AND seriesId=?', castId, s.id);
        if (!c) return err(res, 404, 'NOT_FOUND', 'Cast member not found');
        if (req.method === 'PATCH') {
          // Keys PRESENT in the body are set verbatim (null clears the field —
          // the old COALESCE made a character name impossible to clear).
          const setCols = [];
          const setVals = [];
          if (body.characterName !== undefined) { setCols.push('characterName=?'); setVals.push(body.characterName); }
          if (body.sortOrder !== undefined) { setCols.push('sortOrder=?'); setVals.push(parseInt(body.sortOrder, 10) || 0); }
          if (setCols.length) run(`UPDATE cast_members SET ${setCols.join(',')} WHERE id=?`, ...setVals, castId);
          const per = get('SELECT * FROM persons WHERE id=?', c.personId);
          if (per && (body.name !== undefined || body.photoUrl !== undefined || body.imageUrl !== undefined || body.gender !== undefined))
            run('UPDATE persons SET name=?, imageUrl=?, gender=? WHERE id=?', body.name !== undefined ? body.name : per.name, (body.photoUrl || body.imageUrl) !== undefined ? (body.photoUrl || body.imageUrl) : per.imageUrl, body.gender !== undefined ? body.gender : per.gender, per.id);
          return ok(res, castJson(get('SELECT * FROM cast_members WHERE id=?', castId)));
        }
        if (req.method === 'DELETE') { run('DELETE FROM cast_members WHERE id=?', castId); return ok(res, { success: true }); }
      }
    }

  // ----- Sponsors: name, logo upload, link, area (home/series/both), optional series, order, on/off -----
  if (p === '/sponsors' || /^\/sponsors\/[^/]+(\/logo)?$/.test(p)) {
    if (req.method === 'GET' && p === '/sponsors') return ok(res, { items: all('SELECT * FROM sponsors ORDER BY sortOrder, name').map(sponsorJson) });
    const areas = ['home', 'series', 'both', 'promo', 'overlay'];
    const POS = ['top-left', 'top-right', 'bottom-left', 'bottom-right', 'center'];
    if (req.method === 'POST' && p === '/sponsors') {
      const name = String(body.name || '').trim(); if (!name) return err(res, 400, 'VALIDATION', 'name is required');
      const area = areas.includes(body.area) ? body.area : 'both';
      const id = auth.uid();
      run('INSERT INTO sponsors(id,name,logoUrl,linkUrl,area,seriesId,sortOrder,active,showInPlayer,body,createdAt) VALUES(?,?,?,?,?,?,?,?,?,?,?)', id, name, body.logoUrl || null, body.linkUrl || null, area, body.seriesId || null, parseInt(body.sortOrder, 10) || 0, body.active === false ? 0 : 1, body.showInPlayer ? 1 : 0, body.body || null, now());
      { const ex = { episodeNumber: parseInt(body.episodeNumber, 10) || null, atSeconds: Math.max(0, parseInt(body.atSeconds, 10) || 0), position: POS.includes(body.position) ? body.position : 'bottom-right' }; run('UPDATE sponsors SET episodeNumber=?, atSeconds=?, position=? WHERE id=?', ex.episodeNumber, ex.atSeconds, ex.position, id); }
      return ok(res, sponsorJson(get('SELECT * FROM sponsors WHERE id=?', id)), 201);
    }
    const sm = /^\/sponsors\/([^/]+)(\/logo)?$/.exec(p); const sid2 = sm && decodeURIComponent(sm[1]);
    const row = sid2 ? get('SELECT * FROM sponsors WHERE id=?', sid2) : null;
    if (!row) return err(res, 404, 'NOT_FOUND', 'Sponsor not found');
    if (req.method === 'DELETE' && !sm[2]) { run('DELETE FROM sponsors WHERE id=?', row.id); return ok(res, { deleted: true }); }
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
      if (cols.length) run(`UPDATE sponsors SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...vals, row.id);
      return ok(res, sponsorJson(get('SELECT * FROM sponsors WHERE id=?', row.id)));
    }
    if (req.method === 'POST' && sm[2]) {
      const saved = saveImage(body.dataBase64, 'sp-' + row.id);
      if (saved.error) return err(res, 400, 'VALIDATION', saved.error);
      run('UPDATE sponsors SET logoUrl=? WHERE id=?', saved.url, row.id);
      return ok(res, sponsorJson(get('SELECT * FROM sponsors WHERE id=?', row.id)));
    }
    return err(res, 405, 'METHOD_NOT_ALLOWED', 'Unsupported');
  }
  // ----- Episode picture: admin uploads a JPEG/PNG/WebP (base64) shown to viewers in the app -----
  if (req.method === 'POST' && (m = /^\/episodes\/([^/]+)\/thumbnail$/.exec(p))) {
    const ep = get('SELECT * FROM episodes WHERE id=?', decodeURIComponent(m[1]));
    if (!ep) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    const saved = saveImage(body.dataBase64, 'ep-' + ep.id);
    if (saved.error) return err(res, 400, 'VALIDATION', saved.error);
    run('UPDATE episodes SET thumbnailUrl=? WHERE id=?', saved.url, ep.id);
    return ok(res, { episodeId: ep.id, thumbnailUrl: absUrl(saved.url) });
  }
  // ----- Subtitles: admin uploads .srt/.vtt per episode and language (ar/en/...) -----
  if (req.method === 'POST' && (m = /^\/episodes\/([^/]+)\/subtitles$/.exec(p))) {
    const ep = get('SELECT * FROM episodes WHERE id=?', decodeURIComponent(m[1]));
    if (!ep) return err(res, 404, 'NOT_FOUND', 'Episode not found');
    const lang = String(body.lang || '').trim().toLowerCase();
    if (!captions.LANG_RE.test(lang)) return err(res, 400, 'VALIDATION', 'lang must be a language code such as ar or en');
    const vtt = captions.subtitleToVtt(body.content);
    if (!vtt) return err(res, 400, 'VALIDATION', 'No subtitle cues found (expected SRT or WebVTT)');
    captions.upsertTrack(ep.id, lang, 'upload', 'ready', vtt);
    return ok(res, { episodeId: ep.id, lang, source: 'upload' });
  }
  // Bulk: files[] = {name, content}; episode number and language come from the file name
  // (e.g. "12.ar.srt", "ep12_en.vtt", "EP 12 - ar.srt"); body.lang is the default language.
  if (req.method === 'POST' && (m = /^\/series\/([^/]+)\/subtitles$/.exec(p))) {
    const sid = decodeURIComponent(m[1]);
    if (!get('SELECT 1 x FROM series WHERE id=?', sid)) return err(res, 404, 'NOT_FOUND', 'Series not found');
    const results = [];
    for (const f of (Array.isArray(body.files) ? body.files : []).slice(0, 400)) {
      const name = String((f && f.name) || '');
      const base = name.replace(/\.(srt|vtt)$/i, '');
      const nm = /(\d+)/.exec(base);
      const lm = /(?:^|[^a-z])(ar|en|fr|es|tr|de|pt|ru|zh|ja|ko|it|hi|ur|fa|id)(?:[^a-z]|$)/i.exec(base);
      const lang = (lm ? lm[1] : String(body.lang || '')).toLowerCase();
      const row = nm ? get('SELECT id FROM episodes WHERE seriesId=? AND episodeNumber=?', sid, Number(nm[1])) : null;
      const vtt = captions.subtitleToVtt(f && f.content);
      if (!row || !captions.LANG_RE.test(lang) || !vtt) { results.push({ name, ok: false, reason: !nm ? 'no episode number in name' : !row ? 'episode ' + nm[1] + ' not found' : !lang ? 'no language' : 'no cues' }); continue; }
      captions.upsertTrack(row.id, lang, 'upload', 'ready', vtt);
      results.push({ name, ok: true, episode: Number(nm[1]), lang });
    }
    return ok(res, { results, saved: results.filter((r) => r.ok).length });
  }
  // Bulk episode import: items[] = {episodeNumber, videoUrl, title?, thumbnailUrl?, isFree?, coinCost?}
  if (req.method === 'POST' && (m = /^\/series\/([^/]+)\/episodes\/import$/.exec(p))) {
    const sid = decodeURIComponent(m[1]);
    const sr = get('SELECT * FROM series WHERE id=?', sid);
    if (!sr) return err(res, 404, 'NOT_FOUND', 'Series not found');
    let created = 0; let updated = 0;
    for (const it of (Array.isArray(body.items) ? body.items : []).slice(0, 1000)) {
      const n = parseInt(it.episodeNumber, 10);
      if (!Number.isInteger(n) || n < 1 || !it.videoUrl || !/^https?:\/\//i.test(String(it.videoUrl))) continue;
      const ex = get('SELECT id FROM episodes WHERE seriesId=? AND episodeNumber=?', sid, n);
      const free = it.isFree === undefined ? (n <= 3 ? 1 : 0) : (it.isFree ? 1 : 0);
      const cost = Math.max(0, parseInt(it.coinCost, 10) || (free ? 0 : 10));
      if (ex) { run('UPDATE episodes SET videoUrl=?, title=COALESCE(?,title), thumbnailUrl=COALESCE(?,thumbnailUrl) WHERE id=?', it.videoUrl, it.title || null, it.thumbnailUrl || null, ex.id); updated++; }
      else { run('INSERT INTO episodes(id,seriesId,seasonId,seasonNumber,episodeNumber,title,videoUrl,thumbnailUrl,isFree,coinCost,isVipOnly,publishedAt,sortOrder) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)', auth.uid(), sid, null, 1, n, it.title || ('Episode ' + n), it.videoUrl, it.thumbnailUrl || null, free, cost, 0, now(), n); created++; }
    }
    const cnt = get('SELECT COUNT(*) c FROM episodes WHERE seriesId=?', sid).c;
    if (cnt > (sr.totalEpisodes || 0)) run('UPDATE series SET totalEpisodes=? WHERE id=?', cnt, sid);
    return ok(res, { created, updated, totalEpisodes: Math.max(cnt, sr.totalEpisodes || 0) });
  }
    if (req.method === 'GET' && p === '/series') return ok(res, { items: all('SELECT * FROM series ORDER BY sortOrder').map((r) => ({ ...seriesJson(r), sourceLinks: r.sourceLinks ? J(r.sourceLinks) : null })) });
    if (req.method === 'POST' && p === '/series') { const b = normSeries(body); const id = b.id || 'series-' + (b.slug || auth.uid()); const cols = SER_FIELDS.filter((f) => b[f] !== undefined); run(`INSERT INTO series(id,${cols.join(',')},createdAt) VALUES(?,${cols.map(() => '?').join(',')},?)`, id, ...cols.map((c) => b[c]), now()); return ok(res, seriesJson(get('SELECT * FROM series WHERE id=?', id)), 201); }
    if ((m = /^\/series\/([^/]+)$/.exec(p))) { const id = decodeURIComponent(m[1]); const b = normSeries(body);
      if (!get('SELECT 1 x FROM series WHERE id=?', id)) return err(res, 404, 'NOT_FOUND', 'Series not found');
      if (req.method === 'PATCH') { const cols = SER_FIELDS.filter((f) => b[f] !== undefined); if (cols.length) run(`UPDATE series SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...cols.map((c) => b[c]), id); return ok(res, seriesJson(get('SELECT * FROM series WHERE id=?', id))); }
      if (req.method === 'DELETE') { run('DELETE FROM episodes WHERE seriesId=?', id); run('DELETE FROM series WHERE id=?', id); return ok(res, { success: true }); } }
  }
  // ----- Bulk catalogue import (both builds) -----
  // Seeding 1,000 series through POST /series one at a time runs into the API
  // rate limit (600 requests / 10 min) and is needlessly slow. This endpoint
  // takes a batch and is idempotent per id, so a retried import cannot duplicate
  // a catalogue. Additive; the Node and Workers builds serve the same route.
  if (req.method === 'POST' && p === '/import/series') {
    const items = Array.isArray(body.items) ? body.items : null;
    if (!items || !items.length || items.length > 500) return err(res, 400, 'VALIDATION', 'items must be a non-empty array of at most 500 series');
    let created = 0, updated = 0, failed = 0; const errors = [];
    for (const raw of items) {
      try {
        if (!raw || typeof raw !== 'object' || !raw.title) { failed++; errors.push('item without title'); continue; }
        const b = normSeries(raw);
        const id = b.id || 'series-' + (b.slug || auth.uid());
        const exists = !!get('SELECT 1 x FROM series WHERE id=?', id);
        const cols = SER_FIELDS.filter((f) => b[f] !== undefined);
        if (exists) {
          if (cols.length) run(`UPDATE series SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...cols.map((c) => b[c]), id);
          updated++;
        } else {
          run(`INSERT INTO series(id,${cols.join(',')},createdAt) VALUES(?,${cols.map(() => '?').join(',')},?)`, id, ...cols.map((c) => b[c]), now());
          created++;
        }
      } catch (e) { failed++; if (errors.length < 10) errors.push(String((e && e.message) || e).slice(0, 120)); }
    }
    return ok(res, { created, updated, failed, errors });
  }
  if (p.startsWith('/episodes')) {
    if (req.method === 'GET' && p === '/episodes') { const sid = url.searchParams.get('seriesId'); const rows = sid ? all('SELECT * FROM episodes WHERE seriesId=? ORDER BY episodeNumber', sid) : all('SELECT * FROM episodes ORDER BY seriesId, episodeNumber LIMIT 500'); return ok(res, { items: rows.map((e) => ({ ...e, blurSegments: parseBlur(e.blurSegments), isFree: !!e.isFree, isVipOnly: !!e.isVipOnly, dubs: all('SELECT lang,videoUrl FROM episode_dubs WHERE episodeId=?', e.id) })) }); }
    if (req.method === 'POST' && p === '/episodes') { const id = body.id || auth.uid();
      // A negative coinCost would make the unlock endpoint MINT coins.
      if (body.coinCost !== undefined && (!Number.isInteger(Number(body.coinCost)) || Number(body.coinCost) < 0)) return err(res, 400, 'VALIDATION', 'coinCost must be a non-negative integer');
      run('INSERT INTO episodes(id,seriesId,seasonId,seasonNumber,episodeNumber,title,description,videoUrl,thumbnailUrl,durationSeconds,isFree,coinCost,isVipOnly,publishedAt,sortOrder) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)', id, body.seriesId, body.seasonId || null, body.seasonNumber || 1, body.episodeNumber, body.title || null, body.description || null, body.videoUrl || null, body.thumbnailUrl || null, body.durationSeconds || null, body.isFree ? 1 : 0, body.coinCost || 0, body.isVipOnly ? 1 : 0, body.publishedAt || now(), body.sortOrder || body.episodeNumber || 0); (body.dubs || []).forEach((d) => run('INSERT OR REPLACE INTO episode_dubs(id,episodeId,lang,videoUrl) VALUES(?,?,?,?)', auth.uid(), id, d.lang, d.videoUrl)); if (body.qualityUrls && typeof body.qualityUrls === 'object') run('UPDATE episodes SET qualityUrls=? WHERE id=?', JSON.stringify(body.qualityUrls), id); if (Array.isArray(body.blurSegments)) run('UPDATE episodes SET blurSegments=? WHERE id=?', JSON.stringify(cleanBlur(body.blurSegments)), id); if (body.videoUrl && settings.getSetting('captions_auto_generate') && settings.getSetting('captions_enabled')) { try { captions.enqueueCaptionJob(id); } catch (e) { console.error('[captions] auto-generate enqueue failed', e); } } return ok(res, get('SELECT * FROM episodes WHERE id=?', id), 201); }
    if ((m = /^\/episodes\/([^/]+)$/.exec(p))) { const id = decodeURIComponent(m[1]);
      const existingEp = get('SELECT * FROM episodes WHERE id=?', id);
      if (!existingEp) return err(res, 404, 'NOT_FOUND', 'Episode not found');
      if (body.coinCost !== undefined && (!Number.isInteger(Number(body.coinCost)) || Number(body.coinCost) < 0)) return err(res, 400, 'VALIDATION', 'coinCost must be a non-negative integer');
      if (req.method === 'PATCH') { if (body.qualityUrls && typeof body.qualityUrls === 'object') body.qualityUrls = JSON.stringify(body.qualityUrls); if (Array.isArray(body.blurSegments)) body.blurSegments = JSON.stringify(cleanBlur(body.blurSegments)); const F = ['seriesId', 'seasonId', 'seasonNumber', 'episodeNumber', 'title', 'description', 'videoUrl', 'thumbnailUrl', 'durationSeconds', 'coinCost', 'publishedAt', 'sortOrder', 'qualityUrls', 'blurSegments']; const cols = F.filter((f) => body[f] !== undefined); if (body.isFree !== undefined) { cols.push('isFree'); body.isFree = body.isFree ? 1 : 0; } if (body.isVipOnly !== undefined) { cols.push('isVipOnly'); body.isVipOnly = body.isVipOnly ? 1 : 0; } if (cols.length) run(`UPDATE episodes SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...cols.map((c) => body[c]), id); if (Array.isArray(body.dubs)) { run('DELETE FROM episode_dubs WHERE episodeId=?', id); body.dubs.forEach((d) => run('INSERT INTO episode_dubs(id,episodeId,lang,videoUrl) VALUES(?,?,?,?)', auth.uid(), id, d.lang, d.videoUrl)); }
        // Changing the video changes the audio: regenerate captions so tracks
        // never stay matched to the old audio (when auto-generate is on).
        if (body.videoUrl && body.videoUrl !== existingEp.videoUrl && settings.getSetting('captions_auto_generate') && settings.getSetting('captions_enabled')) { try { captions.enqueueCaptionJob(id); } catch (e) { console.error('[captions] regen enqueue failed', e); } }
        return ok(res, get('SELECT * FROM episodes WHERE id=?', id)); }
      if (req.method === 'DELETE') { run('DELETE FROM episodes WHERE id=?', id); return ok(res, { success: true }); } }
  }
  if (p.startsWith('/home-sections')) {
    if (req.method === 'GET' && p === '/home-sections') return ok(res, { items: all('SELECT * FROM home_sections ORDER BY sortOrder').map((s) => ({ ...s, seriesIds: all('SELECT seriesId FROM home_section_items WHERE sectionId=? ORDER BY sortOrder', s.id).map((r) => r.seriesId) })) });
    if (req.method === 'POST' && p === '/home-sections') { const id = body.id || 'sec-' + (body.slug || auth.uid()); run('INSERT INTO home_sections(id,slug,title,subtitle,sectionType,sortOrder,locale) VALUES(?,?,?,?,?,?,?)', id, body.slug, body.title, body.subtitle || null, body.sectionType, body.sortOrder || 0, body.locale || 'en'); (body.seriesIds || body.items || []).forEach((sid, i) => run('INSERT INTO home_section_items(sectionId,seriesId,sortOrder) VALUES(?,?,?)', id, sid, i + 1)); return ok(res, { id }, 201); }
    if ((m = /^\/home-sections\/([^/]+)$/.exec(p))) { const id = decodeURIComponent(m[1]);
      if (req.method === 'PATCH') { const F = ['slug', 'title', 'subtitle', 'sectionType', 'sortOrder', 'locale']; const cols = F.filter((f) => body[f] !== undefined); if (cols.length) run(`UPDATE home_sections SET ${cols.map((c) => c + '=?').join(',')} WHERE id=?`, ...cols.map((c) => body[c]), id); if (Array.isArray(body.seriesIds || body.items)) { run('DELETE FROM home_section_items WHERE sectionId=?', id); (body.seriesIds || body.items).forEach((sid, i) => run('INSERT INTO home_section_items(sectionId,seriesId,sortOrder) VALUES(?,?,?)', id, sid, i + 1)); } return ok(res, { success: true }); }
      if (req.method === 'DELETE') { run('DELETE FROM home_section_items WHERE sectionId=?', id); run('DELETE FROM home_sections WHERE id=?', id); return ok(res, { success: true }); } }
  }
  if (req.method === 'GET' && p === '/users') {
    const search = (url.searchParams.get('q') || url.searchParams.get('search') || '').trim();
    const rows = search
      ? all('SELECT * FROM users WHERE email LIKE ? ESCAPE \'\\\' OR name LIKE ? ESCAPE \'\\\' ORDER BY createdAt DESC LIMIT 500', '%' + likeEscape(search) + '%', '%' + likeEscape(search) + '%')
      : all('SELECT * FROM users ORDER BY createdAt DESC LIMIT 500');
    return ok(res, { items: rows.map((u) => ({ ...userJson(u), devices: all('SELECT * FROM user_devices WHERE userId=?', u.id) })) });
  }
  if (req.method === 'GET' && (m = /^\/users\/([^/]+)\/summary$/.exec(p))) {
    const u = get('SELECT * FROM users WHERE id=?', decodeURIComponent(m[1]));
    if (!u) return err(res, 404, 'NOT_FOUND', 'User not found');
    const cnt = (sql) => get(sql, u.id).c;
    return ok(res, { user: userJson(u),
      favorites: cnt('SELECT COUNT(*) c FROM user_series WHERE userId=? AND favorite=1'),
      following: cnt('SELECT COUNT(*) c FROM user_series WHERE userId=? AND following=1'),
      liked: cnt('SELECT COUNT(*) c FROM user_series WHERE userId=? AND liked=1'),
      historyEntries: cnt('SELECT COUNT(*) c FROM watch_history WHERE userId=?'),
      unlocks: cnt('SELECT COUNT(*) c FROM episode_unlocks WHERE userId=?'),
      coinBalance: u.coinBalance,
      recentTransactions: all('SELECT * FROM coin_transactions WHERE userId=? ORDER BY createdAt DESC, rowid DESC LIMIT 10', u.id) });
  }
  if (req.method === 'DELETE' && (m = /^\/users\/([^/]+)$/.exec(p))) {
    const uidToDelete = decodeURIComponent(m[1]);
    if (!get('SELECT 1 x FROM users WHERE id=?', uidToDelete)) return err(res, 404, 'NOT_FOUND', 'User not found');
    tx(() => { deleteUserRows(uidToDelete); run('DELETE FROM users WHERE id=?', uidToDelete); });
    return ok(res, { success: true });
  }
  if (req.method === 'POST' && (m = /^\/users\/([^/]+)\/coins$/.exec(p))) {
    const u = get('SELECT * FROM users WHERE id=?', decodeURIComponent(m[1]));
    if (!u) return err(res, 404, 'NOT_FOUND', 'User not found');
    // parseInt('abc') is NaN and coinBalance+NaN corrupts the account to NULL
    // (security audit AD6); reject non-integers and absurd magnitudes.
    const amount = Number(body.amount);
    if (!Number.isInteger(amount) || Math.abs(amount) > 1e9) return err(res, 400, 'VALIDATION', 'amount must be an integer between -1000000000 and 1000000000');
    const bal = grantCoins(u.id, amount, 'admin_adjust', null);
    return ok(res, { success: true, balance: bal });
  }
  if (req.method === 'POST' && (m = /^\/users\/([^/]+)\/vip$/.exec(p))) {
    if (!get('SELECT 1 x FROM users WHERE id=?', decodeURIComponent(m[1]))) return err(res, 404, 'NOT_FOUND', 'User not found');
    run('UPDATE users SET isPro=? WHERE id=?', body.isVip ? 1 : 0, decodeURIComponent(m[1]));
    return ok(res, { success: true });
  }
  if (req.method === 'GET' && p === '/notifications') return ok(res, { items: all('SELECT * FROM broadcasts ORDER BY createdAt DESC, rowid DESC LIMIT 200') });
  if (req.method === 'POST' && p === '/notifications/broadcast') { const users = all('SELECT id FROM users'); const t = now(); users.forEach((u) => run('INSERT INTO notifications(id,userId,type,title,body,createdAt) VALUES(?,?,?,?,?,?)', auth.uid(), u.id, body.type || 'system', body.title || '', body.body || null, t)); run('INSERT INTO broadcasts(id,title,body,type,sentCount,createdAt) VALUES(?,?,?,?,?,?)', auth.uid(), body.title || '', body.body || null, body.type || 'system', users.length, t); return ok(res, { success: true, sent: users.length }); }
  return err(res, 404, 'NOT_FOUND', `No admin route ${req.method} ${p}`);
}
module.exports = { handle, adminHandle, ok, err, runScheduledPush, runBubbleNotifyJob };

