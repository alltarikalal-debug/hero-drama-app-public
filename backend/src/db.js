'use strict';
/**
 * Storage: node:sqlite (DatabaseSync) — verified loading on Node v24 in this VM.
 * Fallback note: if node:sqlite is unavailable, set STORAGE=json (not implemented as
 * primary path because sqlite works here); DB file lives at DB_PATH (default data/app.db).
 */
const fs = require('node:fs');
const path = require('node:path');
let DatabaseSync;
try { ({ DatabaseSync } = require('node:sqlite')); }
catch (e) { throw new Error('node:sqlite unavailable on this Node build: ' + e.message); }

const DB_PATH = process.env.DB_PATH
  ? path.resolve(process.cwd(), process.env.DB_PATH)
  : path.join(__dirname, '..', 'data', 'app.db');
fs.mkdirSync(path.dirname(DB_PATH), { recursive: true });
const db = new DatabaseSync(DB_PATH);
db.exec('PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON;');
db.exec(`
CREATE TABLE IF NOT EXISTS users(
  id TEXT PRIMARY KEY, firebaseUid TEXT UNIQUE NOT NULL, email TEXT, name TEXT, image TEXT,
  deviceId TEXT, isGuest INTEGER DEFAULT 1, isPro INTEGER DEFAULT 0, coinBalance INTEGER DEFAULT 0,
  autoplayNext INTEGER DEFAULT 1, videoQuality TEXT DEFAULT 'auto', subscriptionExpirationDate TEXT,
  platform TEXT, appVersion TEXT, locale TEXT, createdAt TEXT NOT NULL, updatedAt TEXT NOT NULL, linkedAt TEXT);
CREATE TABLE IF NOT EXISTS refresh_tokens(
  id TEXT PRIMARY KEY, userId TEXT NOT NULL, tokenHash TEXT NOT NULL, expiresAt TEXT NOT NULL,
  revoked INTEGER DEFAULT 0, createdAt TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS user_devices(
  userId TEXT NOT NULL, deviceId TEXT NOT NULL, platform TEXT, appVersion TEXT, locale TEXT,
  lastSeenAt TEXT NOT NULL, PRIMARY KEY(userId, deviceId));
CREATE TABLE IF NOT EXISTS genres(
  id TEXT PRIMARY KEY, slug TEXT UNIQUE NOT NULL, name TEXT NOT NULL, description TEXT,
  iconUrl TEXT, colorHex TEXT, sortOrder INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS series(
  id TEXT PRIMARY KEY, slug TEXT UNIQUE NOT NULL, title TEXT NOT NULL, synopsis TEXT, tagline TEXT,
  coverImageUrl TEXT, heroImageUrl TEXT, trailerUrl TEXT, gradientStart TEXT, gradientEnd TEXT,
  genreId TEXT, releaseYear INTEGER, totalEpisodes INTEGER DEFAULT 0, totalSeasons INTEGER DEFAULT 1,
  language TEXT DEFAULT 'en', dubLanguages TEXT DEFAULT '[]',
  isVipOnly INTEGER DEFAULT 0, isExclusive INTEGER DEFAULT 0, isNew INTEGER DEFAULT 0, isHot INTEGER DEFAULT 0,
  isCompleted INTEGER DEFAULT 1, isDubbed INTEGER DEFAULT 0, viewCount INTEGER DEFAULT 0, likeCount INTEGER DEFAULT 0,
  ratingAvg REAL DEFAULT 0, ratingCount INTEGER DEFAULT 0, rankScore INTEGER DEFAULT 0,
  isFeatured INTEGER DEFAULT 0, sortOrder INTEGER DEFAULT 0, tags TEXT DEFAULT '[]', createdAt TEXT);
CREATE TABLE IF NOT EXISTS seasons(
  id TEXT PRIMARY KEY, seriesId TEXT NOT NULL, seasonNumber INTEGER DEFAULT 1, title TEXT, episodeCount INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS episodes(
  id TEXT PRIMARY KEY, seriesId TEXT NOT NULL, seasonId TEXT, seasonNumber INTEGER DEFAULT 1,
  episodeNumber INTEGER NOT NULL, title TEXT, description TEXT, videoUrl TEXT, thumbnailUrl TEXT,
  durationSeconds INTEGER, isFree INTEGER DEFAULT 1, coinCost INTEGER DEFAULT 0, isVipOnly INTEGER DEFAULT 0,
  publishedAt TEXT, viewCount INTEGER DEFAULT 0, sortOrder INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS episode_dubs(
  id TEXT PRIMARY KEY, episodeId TEXT NOT NULL, lang TEXT NOT NULL, videoUrl TEXT NOT NULL, UNIQUE(episodeId, lang));
CREATE TABLE IF NOT EXISTS persons(
  id TEXT PRIMARY KEY, slug TEXT UNIQUE NOT NULL, name TEXT NOT NULL, gender TEXT, imageUrl TEXT);
CREATE TABLE IF NOT EXISTS cast_members(
  id TEXT PRIMARY KEY, seriesId TEXT NOT NULL, personId TEXT NOT NULL, characterName TEXT, sortOrder INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS home_sections(
  id TEXT PRIMARY KEY, slug TEXT UNIQUE NOT NULL, title TEXT NOT NULL, subtitle TEXT,
  sectionType TEXT NOT NULL, sortOrder INTEGER DEFAULT 0, locale TEXT DEFAULT 'en');
CREATE TABLE IF NOT EXISTS home_section_items(
  sectionId TEXT NOT NULL, seriesId TEXT NOT NULL, sortOrder INTEGER DEFAULT 0, PRIMARY KEY(sectionId, seriesId));
CREATE TABLE IF NOT EXISTS series_comments(
  id TEXT PRIMARY KEY, seriesId TEXT NOT NULL, userId TEXT NOT NULL, body TEXT NOT NULL, createdAt TEXT NOT NULL);
CREATE INDEX IF NOT EXISTS idx_series_comments ON series_comments(seriesId, createdAt);
CREATE TABLE IF NOT EXISTS series_ratings(
  userId TEXT NOT NULL, seriesId TEXT NOT NULL, stars INTEGER NOT NULL, updatedAt TEXT NOT NULL, PRIMARY KEY(userId, seriesId));
CREATE TABLE IF NOT EXISTS user_series(
  userId TEXT NOT NULL, seriesId TEXT NOT NULL, liked INTEGER DEFAULT 0, favorite INTEGER DEFAULT 0,
  following INTEGER DEFAULT 0, PRIMARY KEY(userId, seriesId));
CREATE TABLE IF NOT EXISTS watch_history(
  userId TEXT NOT NULL, seriesId TEXT NOT NULL, episodeId TEXT, episodeNumber INTEGER DEFAULT 1,
  positionSeconds INTEGER DEFAULT 0, durationSeconds INTEGER DEFAULT 0, completed INTEGER DEFAULT 0,
  watchedAt TEXT NOT NULL, PRIMARY KEY(userId, seriesId));
-- Round 2 (S5): per-episode progress. watch_history keeps ONE row per series
-- (latest episode) for Continue Watching, which made per-episode watched
-- checkmarks/resume positions impossible. This table keeps one row per
-- (user, episode); completed is sticky (see the watch-history handler).
CREATE TABLE IF NOT EXISTS episode_progress(
  userId TEXT NOT NULL, episodeId TEXT NOT NULL, seriesId TEXT NOT NULL, episodeNumber INTEGER DEFAULT 1,
  positionSeconds INTEGER DEFAULT 0, durationSeconds INTEGER DEFAULT 0, completed INTEGER DEFAULT 0,
  updatedAt TEXT NOT NULL, PRIMARY KEY(userId, episodeId));
CREATE TABLE IF NOT EXISTS episode_unlocks(
  userId TEXT NOT NULL, episodeId TEXT NOT NULL, createdAt TEXT NOT NULL, PRIMARY KEY(userId, episodeId));
CREATE TABLE IF NOT EXISTS coin_transactions(
  id TEXT PRIMARY KEY, userId TEXT NOT NULL, amount INTEGER NOT NULL, type TEXT NOT NULL,
  refId TEXT, balanceAfter INTEGER, createdAt TEXT NOT NULL);
-- Round 4: purchase history. One row per store/support order; written by the
-- RevenueCat webhook (provider 'revenuecat') or the admin manual-order
-- endpoint (provider 'manual'). revenueCatTransactionId is UNIQUE so webhook
-- retries can never double-apply an entitlement (NULLs stay distinct).
CREATE TABLE IF NOT EXISTS orders(
  id TEXT PRIMARY KEY, userId TEXT NOT NULL, provider TEXT NOT NULL DEFAULT 'revenuecat',
  productId TEXT NOT NULL, kind TEXT NOT NULL DEFAULT 'vip',
  amountCents INTEGER DEFAULT 0, currency TEXT DEFAULT 'USD',
  status TEXT NOT NULL DEFAULT 'paid', revenueCatTransactionId TEXT UNIQUE,
  periodEnd TEXT,
  createdAt TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS checkins(
  userId TEXT NOT NULL, claimDate TEXT NOT NULL, dayIndex INTEGER NOT NULL, coins INTEGER NOT NULL,
  createdAt TEXT NOT NULL, PRIMARY KEY(userId, claimDate));
CREATE TABLE IF NOT EXISTS reward_tasks(
  slug TEXT PRIMARY KEY, title TEXT NOT NULL, description TEXT, coins INTEGER DEFAULT 0,
  actionType TEXT, sortOrder INTEGER DEFAULT 0, target INTEGER DEFAULT 1);
CREATE TABLE IF NOT EXISTS user_reward_tasks(
  userId TEXT NOT NULL, slug TEXT NOT NULL, completedAt TEXT NOT NULL, PRIMARY KEY(userId, slug));
CREATE TABLE IF NOT EXISTS ad_rewards(
  userId TEXT NOT NULL, claimDate TEXT NOT NULL, count INTEGER DEFAULT 0, PRIMARY KEY(userId, claimDate));
CREATE TABLE IF NOT EXISTS notifications(
  id TEXT PRIMARY KEY, userId TEXT NOT NULL, type TEXT NOT NULL, title TEXT NOT NULL, body TEXT,
  imageUrl TEXT, payload TEXT, readAt TEXT, createdAt TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT);
CREATE TABLE IF NOT EXISTS settings(key TEXT PRIMARY KEY, value TEXT NOT NULL);
-- Nuclear audit: the lantern's daily cap was enforced by a count before the insert, which
-- two processes can both pass. One row per (user, UTC day, slot) makes the sixth claim fail
-- at the database instead of relying on an operator keeping a single instance. The cap
-- itself stays in the handler (hero.rewards.lanternCoinsPerDay), so the number of slots is
-- not baked into the schema.
CREATE TABLE IF NOT EXISTS lantern_claims(
  userId TEXT NOT NULL, claimDate TEXT NOT NULL, slot INTEGER NOT NULL, createdAt TEXT NOT NULL,
  PRIMARY KEY(userId, claimDate, slot));
CREATE TABLE IF NOT EXISTS broadcasts(
  id TEXT PRIMARY KEY, title TEXT NOT NULL, body TEXT, type TEXT DEFAULT 'system',
  sentCount INTEGER DEFAULT 0, createdAt TEXT NOT NULL);
-- Phase 2: addictive coin economy
CREATE TABLE IF NOT EXISTS wheel_spins(
  userId TEXT NOT NULL, spinDate TEXT NOT NULL, freeUsed INTEGER DEFAULT 0, totalSpins INTEGER DEFAULT 0,
  paidUsed INTEGER DEFAULT 0,
  pendingCoins INTEGER DEFAULT 0,
  PRIMARY KEY(userId, spinDate));
CREATE TABLE IF NOT EXISTS chest_claims(
  userId TEXT NOT NULL, chestDate TEXT NOT NULL, threshold INTEGER NOT NULL, coins INTEGER NOT NULL,
  claimedAt TEXT NOT NULL, PRIMARY KEY(userId, chestDate, threshold));
CREATE TABLE IF NOT EXISTS watch_time_daily(
  userId TEXT NOT NULL, watchDate TEXT NOT NULL, seconds INTEGER DEFAULT 0, blocksClaimed INTEGER DEFAULT 0,
  paidCoins INTEGER DEFAULT 0,
  PRIMARY KEY(userId, watchDate));
CREATE TABLE IF NOT EXISTS watch_progress(
  userId TEXT NOT NULL, episodeId TEXT NOT NULL, eventDate TEXT NOT NULL, maxPosition INTEGER DEFAULT 0,
  anchorMs INTEGER DEFAULT 0, lastReportMs INTEGER DEFAULT 0, creditedSeconds INTEGER DEFAULT 0,
  PRIMARY KEY(userId, episodeId, eventDate));
CREATE TABLE IF NOT EXISTS reward_task_evidence(
  userId TEXT NOT NULL, slug TEXT NOT NULL, createdAt TEXT NOT NULL, PRIMARY KEY(userId, slug));
CREATE TABLE IF NOT EXISTS share_events(
  userId TEXT NOT NULL, seriesId TEXT NOT NULL, eventDate TEXT NOT NULL,
  PRIMARY KEY(userId, seriesId, eventDate));
CREATE TABLE IF NOT EXISTS watch_events(
  userId TEXT NOT NULL, episodeId TEXT NOT NULL, eventDate TEXT NOT NULL,
  PRIMARY KEY(userId, episodeId, eventDate));
CREATE TABLE IF NOT EXISTS user_daily_events(
  userId TEXT NOT NULL, eventDate TEXT NOT NULL, metric TEXT NOT NULL, count INTEGER DEFAULT 0,
  PRIMARY KEY(userId, eventDate, metric));
CREATE TABLE IF NOT EXISTS missions(
  slug TEXT PRIMARY KEY, title TEXT NOT NULL, description TEXT, metric TEXT NOT NULL,
  target INTEGER DEFAULT 1, coins INTEGER DEFAULT 0, sortOrder INTEGER DEFAULT 0, active INTEGER DEFAULT 1);
CREATE TABLE IF NOT EXISTS mission_claims(
  userId TEXT NOT NULL, slug TEXT NOT NULL, claimDate TEXT NOT NULL,
  PRIMARY KEY(userId, slug, claimDate));
CREATE TABLE IF NOT EXISTS events(
  id TEXT PRIMARY KEY, name TEXT NOT NULL, multiplier REAL DEFAULT 1, startsAt TEXT, endsAt TEXT,
  active INTEGER DEFAULT 1, createdAt TEXT NOT NULL);
-- Phase 2: captions & translation
CREATE TABLE IF NOT EXISTS caption_tracks(
  id TEXT PRIMARY KEY, episodeId TEXT NOT NULL, lang TEXT NOT NULL,
  source TEXT NOT NULL DEFAULT 'asr', status TEXT NOT NULL DEFAULT 'queued', vtt TEXT,
  createdAt TEXT NOT NULL, UNIQUE(episodeId, lang));
CREATE TABLE IF NOT EXISTS caption_jobs(
  id TEXT PRIMARY KEY, episodeId TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'queued',
  step TEXT, error TEXT, targets TEXT, createdAt TEXT NOT NULL, finishedAt TEXT);
`);
// Migrations for DBs created before these columns existed.
try { db.exec('ALTER TABLE reward_tasks ADD COLUMN active INTEGER DEFAULT 1'); } catch { /* already present */ }
try { db.exec('ALTER TABLE series ADD COLUMN titleAr TEXT'); } catch { /* already present */ }
try { db.exec('ALTER TABLE series ADD COLUMN titleZh TEXT'); } catch { /* already present */ }
try { db.exec('ALTER TABLE series ADD COLUMN synopsisZh TEXT'); } catch { /* already present */ }
try { db.exec('ALTER TABLE series ADD COLUMN titleEn TEXT'); } catch { /* already present */ }
try { db.exec('ALTER TABLE series ADD COLUMN synopsisAr TEXT'); } catch { /* already present */ }
try { db.exec('ALTER TABLE series ADD COLUMN synopsisEn TEXT'); } catch { /* already present */ }
try { db.exec('ALTER TABLE series ADD COLUMN sourceLinks TEXT'); } catch { /* already present */ }
// F8 (R12 H2/H3): the content shards carry two facts the schema had nowhere to
// land — whether releaseYear is the owner-defaulted 2024 (vs source-verified),
// and how many separate SRT subtitle files the series' pack contains.
try { db.exec('ALTER TABLE series ADD COLUMN releaseYearDefaulted INTEGER DEFAULT 0'); } catch { /* already present */ }
try { db.exec('ALTER TABLE series ADD COLUMN srtSubtitleCount INTEGER DEFAULT 0'); } catch { /* already present */ }
try { db.exec('ALTER TABLE episodes ADD COLUMN qualityUrls TEXT'); } catch { /* already present */ }
try { db.exec('ALTER TABLE episodes ADD COLUMN blurSegments TEXT'); } catch { /* already present */ }
// Series country of origin (ISO 3166 alpha-2). Nullable and never backfilled:
// the app reads json['country'] and uppercases it (series_model.dart:149) and
// its flag renderer draws exactly two ASCII letters (poster_marks.dart:
// countryFlag), so a guessed value would be a made-up nationality on a poster.
// A null shows no flag, which is the honest state until someone sets it.
try { db.exec('ALTER TABLE series ADD COLUMN country TEXT'); } catch { /* already present */ }
db.exec(`CREATE TABLE IF NOT EXISTS sponsors(
  id TEXT PRIMARY KEY, name TEXT NOT NULL, logoUrl TEXT, linkUrl TEXT,
  area TEXT NOT NULL DEFAULT 'both', seriesId TEXT, sortOrder INTEGER DEFAULT 0,
  active INTEGER NOT NULL DEFAULT 1, createdAt TEXT)`);
db.exec(`CREATE TABLE IF NOT EXISTS image_ads(
  id TEXT PRIMARY KEY, title TEXT NOT NULL, imageUrl TEXT, linkUrl TEXT,
  skipSeconds INTEGER NOT NULL DEFAULT 15, placement TEXT NOT NULL DEFAULT 'home',
  everyN INTEGER NOT NULL DEFAULT 1, maxPerDay INTEGER NOT NULL DEFAULT 3,
  sortOrder INTEGER DEFAULT 0, active INTEGER NOT NULL DEFAULT 1, createdAt TEXT)`);
db.exec(`CREATE TABLE IF NOT EXISTS scheduled_push(id TEXT PRIMARY KEY, title TEXT NOT NULL, body TEXT NOT NULL, deepLink TEXT, imageUrl TEXT, sendAt TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'pending', detail TEXT, createdAt TEXT)`);
db.exec(`CREATE TABLE IF NOT EXISTS push_log(id TEXT PRIMARY KEY, title TEXT, body TEXT, deepLink TEXT, imageUrl TEXT, inboxCount INTEGER, pushSent INTEGER, detail TEXT, createdAt TEXT)`);
// ---- F7: Arena + Coin Thief (server backend) ----
// arena_settlements: one row per settled main-match round. sourceId is the
// client-supplied idempotency key ('arena-round:<roundKey>'); the UNIQUE
// (userId, sourceId) pair makes a re-settle return the original result
// instead of paying twice. The pot credit itself lands in coin_transactions
// with type 'arena' (see routes.js snakeEarned, which counts it toward the
// ONE shared games pot).
db.exec(`CREATE TABLE IF NOT EXISTS arena_settlements(
  id TEXT PRIMARY KEY, userId TEXT NOT NULL, sourceId TEXT NOT NULL,
  roundKey TEXT NOT NULL, outcome TEXT NOT NULL, countedViews INTEGER DEFAULT 0,
  points INTEGER DEFAULT 0, factor REAL DEFAULT 1, ladderPoints INTEGER DEFAULT 0,
  coins INTEGER DEFAULT 0, opponentId TEXT, charId TEXT, mode TEXT,
  createdAt TEXT NOT NULL, UNIQUE(userId, sourceId))`);
db.exec(`CREATE INDEX IF NOT EXISTS idx_arena_settlements_user ON arena_settlements(userId, createdAt)`);
// arena_ladder_rounds: the ladder factor for a round slot, recorded exactly
// once per (user, roundKey) — a repeat settle can never stack a second
// factor. ladderPoints here are the ONLY rank currency (see routes.js
// arenaRankScore): the three device-local rank formulas are replaced by
// SUM(ladderPoints) over this table.
db.exec(`CREATE TABLE IF NOT EXISTS arena_ladder_rounds(
  userId TEXT NOT NULL, roundKey TEXT NOT NULL, factor REAL NOT NULL,
  outcome TEXT, ladderPoints INTEGER DEFAULT 0, settledAt TEXT NOT NULL,
  PRIMARY KEY(userId, roundKey))`);
// arena_social_settlements: the social-screen challenge. A SEPARATE table on
// purpose: a social settle is an independent fact from a match settle and
// neither may gate, consume or mark the other (R4-H2).
db.exec(`CREATE TABLE IF NOT EXISTS arena_social_settlements(
  userId TEXT NOT NULL, roundKey TEXT NOT NULL, sourceId TEXT,
  xp INTEGER DEFAULT 0, settledAt TEXT NOT NULL, PRIMARY KEY(userId, roundKey))`);
// arena_house_members: one tea-house membership per user (GDD Q7: one
// membership in v1). The houses themselves stay the seeded cast in routes.js.
db.exec(`CREATE TABLE IF NOT EXISTS arena_house_members(
  userId TEXT PRIMARY KEY, houseId TEXT NOT NULL, joinedAt TEXT NOT NULL)`);
// arena_matches (F7R): server-ISSUED matches. Dealing an opponent
// (GET /arena/opponents) writes one row per opponent, bound to
// (userId, roundKey, opponentId) by the UNIQUE constraint, pinning the
// opponent's final power (server formula, server pace) and the user's
// engagement baseline (credited seconds / finished episodes from the
// F6R watch ledger) at deal time. Settlement accepts only an issued,
// unsettled match and counts only engagement earned after issuance —
// the client-declared outcome / countedViews are ignored.
db.exec(`CREATE TABLE IF NOT EXISTS arena_matches(
  id TEXT PRIMARY KEY, userId TEXT NOT NULL, roundKey TEXT NOT NULL,
  opponentId TEXT NOT NULL, pace REAL DEFAULT 0, finalPower INTEGER DEFAULT 0,
  issueDay TEXT NOT NULL, baseCredited INTEGER DEFAULT 0, baseFinished INTEGER DEFAULT 0,
  issuedAt TEXT NOT NULL, settledSourceId TEXT, settledAt TEXT,
  UNIQUE(userId, roundKey, opponentId))`);
db.exec(`CREATE INDEX IF NOT EXISTS idx_arena_matches_user_round ON arena_matches(userId, roundKey)`);
// thief_state: the Coin Thief state machine, one row per user. Mirrors the
// client coin_thief.dart fields 1:1 (day/state/window/base/seen/visits/
// refund), but every transition is resolved against the SERVER clock and
// the server balance, and episode progress is read from watch_progress
// CREDITED seconds (the F6R per-user wall-clock budget — a claimed
// position never counts). strikeBase: the steal amount frozen at
// activation, so spending after the warning cannot dodge the percentage.
db.exec(`CREATE TABLE IF NOT EXISTS thief_state(
  userId TEXT PRIMARY KEY, dayKey TEXT, state TEXT DEFAULT 'dropped',
  windowStartMs INTEGER DEFAULT 0, baseCount INTEGER DEFAULT 0, seenCount INTEGER DEFAULT 0,
  amount INTEGER DEFAULT 0, strikeBase INTEGER DEFAULT 0, visits INTEGER DEFAULT 0, stolenTotal INTEGER DEFAULT 0,
  refundCoins INTEGER DEFAULT 0, refundDay TEXT DEFAULT '',
  firstOpenMs INTEGER DEFAULT 0, lastOpenMs INTEGER DEFAULT 0, updatedAt TEXT)`);
db.exec(`CREATE TABLE IF NOT EXISTS thief_log(
  id TEXT PRIMARY KEY, userId TEXT NOT NULL, dayKey TEXT NOT NULL, outcome TEXT NOT NULL,
  coins INTEGER DEFAULT 0, refund INTEGER DEFAULT 0, balanceAfter INTEGER DEFAULT 0, createdAt TEXT NOT NULL)`);
db.exec(`CREATE INDEX IF NOT EXISTS idx_thief_log_user ON thief_log(userId, createdAt)`);
// F7R: the thief's strike basis, frozen at activation (existing DBs).
try { db.exec('ALTER TABLE thief_state ADD COLUMN strikeBase INTEGER DEFAULT 0'); } catch { /* already present */ }
try { db.exec('ALTER TABLE image_ads ADD COLUMN repeatSeconds INTEGER NOT NULL DEFAULT 0'); } catch { /* already present */ }
try { db.exec('ALTER TABLE sponsors ADD COLUMN body TEXT'); } catch { /* already present */ }
for (const c of ['episodeNumber INTEGER', 'atSeconds INTEGER DEFAULT 0', "position TEXT DEFAULT 'bottom-right'"]) { try { db.exec('ALTER TABLE sponsors ADD COLUMN ' + c); } catch { /* already present */ } }
try { db.exec('ALTER TABLE sponsors ADD COLUMN showInPlayer INTEGER NOT NULL DEFAULT 0'); } catch { /* already present */ }
try { db.exec('ALTER TABLE users ADD COLUMN xp INTEGER DEFAULT 0'); } catch { /* already present */ }
try { db.exec('ALTER TABLE users ADD COLUMN referralCode TEXT'); } catch { /* already present */ }
try { db.exec('ALTER TABLE users ADD COLUMN referredBy TEXT'); } catch { /* already present */ }
try { db.exec('ALTER TABLE users ADD COLUMN notificationsEnabled INTEGER DEFAULT 1'); } catch { /* already present */ }
try { db.exec('ALTER TABLE users ADD COLUMN consentJson TEXT'); } catch { /* already present */ }
try { db.exec('ALTER TABLE watch_time_daily ADD COLUMN paidCoins INTEGER DEFAULT 0'); } catch { /* already present */ }
// The wheel pays when it stops: a resolved spin holds its prize here until
// POST /rewards/wheel/settle pays it.
try { db.exec('ALTER TABLE wheel_spins ADD COLUMN pendingCoins INTEGER DEFAULT 0'); } catch { /* already present */ }
// D18: paid extra spins, counted separately from the free allowance.
try { db.exec('ALTER TABLE wheel_spins ADD COLUMN paidUsed INTEGER DEFAULT 0'); } catch { /* already present */ }
// F6/F7R: credited-watch columns on watch_progress (anchor = the day's
// earliest playback grant per user; creditedSeconds = the only time that
// counts anywhere watch time is spent).
try { db.exec('ALTER TABLE watch_progress ADD COLUMN anchorMs INTEGER DEFAULT 0'); } catch { /* already present */ }
try { db.exec('ALTER TABLE watch_progress ADD COLUMN lastReportMs INTEGER DEFAULT 0'); } catch { /* already present */ }
try { db.exec('ALTER TABLE watch_progress ADD COLUMN creditedSeconds INTEGER DEFAULT 0'); } catch { /* already present */ }
try { db.exec('ALTER TABLE caption_jobs ADD COLUMN targets TEXT'); } catch { /* already present */ }
try { db.exec('ALTER TABLE orders ADD COLUMN periodEnd TEXT'); } catch { /* already present */ }
// Generate referral codes for users that do not have one yet:
// 'HD' + 10 hex chars from a hash of the user id (deterministic, stable).
// 10 chars (was 6) makes birthday collisions negligible at this scale, and the
// UNIQUE index below enforces it where the existing data allows.
{
  const crypto = require('node:crypto');
  const rows = db.prepare('SELECT id FROM users WHERE referralCode IS NULL').all();
  const upd = db.prepare('UPDATE users SET referralCode=? WHERE id=?');
  for (const r of rows) {
    const code = 'HD' + crypto.createHash('sha256').update(String(r.id)).digest('hex').slice(0, 10).toUpperCase();
    upd.run(code, r.id);
  }
  try { db.exec('CREATE UNIQUE INDEX IF NOT EXISTS idx_users_referral_code ON users(referralCode)'); } catch { /* legacy duplicates: index skipped */ }
}
// ---- Subtitle uploads: versioned tracks with one explicit live row ----------
// The original caption_tracks had UNIQUE(episodeId,lang), so a second upload for
// the same language silently replaced the first. The owner's own subtitle files
// are the original dialogue and the generated ones are a back-translation:
// neither may overwrite the other by accident. Tracks are now versioned, exactly
// one row per (episodeId,lang) is marked live, and the upload carries the stats
// the dashboard shows (cue count, first/last timecode, duration).
try {
  const cols = db.prepare('PRAGMA table_info(caption_tracks)').all().map((c) => c.name);
  if (cols.length && !cols.includes('isLive')) {
    db.exec(`CREATE TABLE caption_tracks_v2(
      id TEXT PRIMARY KEY, episodeId TEXT NOT NULL, lang TEXT NOT NULL,
      source TEXT NOT NULL DEFAULT 'asr', status TEXT NOT NULL DEFAULT 'queued', vtt TEXT,
      label TEXT, bytes INTEGER DEFAULT 0, cueCount INTEGER DEFAULT 0,
      firstMs INTEGER, lastMs INTEGER, durationMs INTEGER,
      isLive INTEGER NOT NULL DEFAULT 1, createdAt TEXT NOT NULL)`);
    db.exec(`INSERT INTO caption_tracks_v2(id,episodeId,lang,source,status,vtt,label,bytes,cueCount,firstMs,lastMs,durationMs,isLive,createdAt)
      SELECT id,episodeId,lang,source,status,vtt,NULL,0,0,NULL,NULL,NULL,1,createdAt FROM caption_tracks`);
    db.exec('DROP TABLE caption_tracks');
    db.exec('ALTER TABLE caption_tracks_v2 RENAME TO caption_tracks');
  }
} catch { /* already migrated or fresh install */ }
db.exec('CREATE INDEX IF NOT EXISTS idx_caption_tracks_ep ON caption_tracks(episodeId, lang)');
// ---- Captions are uploaded files only: purge what the old ASR/MT pipeline wrote.
// Those rows hold machine-written or demo-placeholder cue text, and the owner's
// ruling is ready-made files only: a fake caption in the player is worse than a
// missing one. Uploaded tracks (source='upload') are untouched. Runs once.
try {
  const purged = db.prepare("SELECT value FROM meta WHERE key='caption_pipeline_purged'").get();
  if (!purged) {
    const tracks = db.prepare("DELETE FROM caption_tracks WHERE source IN ('asr','mt')").run();
    const jobs = db.prepare('DELETE FROM caption_jobs').run();
    db.prepare("INSERT INTO meta(key,value) VALUES('caption_pipeline_purged','1')").run();
    if (tracks.changes || jobs.changes) console.log(`[db] purged ${tracks.changes} generated caption tracks and ${jobs.changes} caption jobs (captions are uploads only)`);
  }
} catch { /* fresh install: nothing to purge */ }

const all = (sql, ...p) => db.prepare(sql).all(...p);
const get = (sql, ...p) => db.prepare(sql).get(...p);
const run = (sql, ...p) => db.prepare(sql).run(...p);
/** Run fn inside a single IMMEDIATE transaction (all-or-nothing). */
function tx(fn) {
  db.exec('BEGIN IMMEDIATE');
  try { const r = fn(); db.exec('COMMIT'); return r; }
  catch (e) { try { db.exec('ROLLBACK'); } catch { /* ignore */ } throw e; }
}
module.exports = { all, get, run, tx, DB_PATH };
