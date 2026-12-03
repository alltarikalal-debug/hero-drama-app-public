-- HERO DRAMA schema, generated from backend/src/db.js (node:sqlite build).
-- Applied by the Durable Object on first boot; tracked in _migrations.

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
CREATE TABLE IF NOT EXISTS episode_progress(
  userId TEXT NOT NULL, episodeId TEXT NOT NULL, seriesId TEXT NOT NULL, episodeNumber INTEGER DEFAULT 1,
  positionSeconds INTEGER DEFAULT 0, durationSeconds INTEGER DEFAULT 0, completed INTEGER DEFAULT 0,
  updatedAt TEXT NOT NULL, PRIMARY KEY(userId, episodeId));
CREATE TABLE IF NOT EXISTS episode_unlocks(
  userId TEXT NOT NULL, episodeId TEXT NOT NULL, createdAt TEXT NOT NULL, PRIMARY KEY(userId, episodeId));
CREATE TABLE IF NOT EXISTS coin_transactions(
  id TEXT PRIMARY KEY, userId TEXT NOT NULL, amount INTEGER NOT NULL, type TEXT NOT NULL,
  refId TEXT, balanceAfter INTEGER, createdAt TEXT NOT NULL);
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
CREATE TABLE IF NOT EXISTS broadcasts(
  id TEXT PRIMARY KEY, title TEXT NOT NULL, body TEXT, type TEXT DEFAULT 'system',
  sentCount INTEGER DEFAULT 0, createdAt TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS wheel_spins(
  userId TEXT NOT NULL, spinDate TEXT NOT NULL, freeUsed INTEGER DEFAULT 0, totalSpins INTEGER DEFAULT 0,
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
  PRIMARY KEY(userId, episodeId, eventDate));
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
CREATE TABLE IF NOT EXISTS caption_tracks(
  id TEXT PRIMARY KEY, episodeId TEXT NOT NULL, lang TEXT NOT NULL,
  source TEXT NOT NULL DEFAULT 'asr', status TEXT NOT NULL DEFAULT 'queued', vtt TEXT,
  createdAt TEXT NOT NULL, UNIQUE(episodeId, lang));
CREATE TABLE IF NOT EXISTS caption_jobs(
  id TEXT PRIMARY KEY, episodeId TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'queued',
  step TEXT, error TEXT, targets TEXT, createdAt TEXT NOT NULL, finishedAt TEXT);
CREATE TABLE IF NOT EXISTS sponsors(
  id TEXT PRIMARY KEY, name TEXT NOT NULL, logoUrl TEXT, linkUrl TEXT,
  area TEXT NOT NULL DEFAULT 'both', seriesId TEXT, sortOrder INTEGER DEFAULT 0,
  active INTEGER NOT NULL DEFAULT 1, createdAt TEXT);
CREATE TABLE IF NOT EXISTS image_ads(
  id TEXT PRIMARY KEY, title TEXT NOT NULL, imageUrl TEXT, linkUrl TEXT,
  skipSeconds INTEGER NOT NULL DEFAULT 15, placement TEXT NOT NULL DEFAULT 'home',
  everyN INTEGER NOT NULL DEFAULT 1, maxPerDay INTEGER NOT NULL DEFAULT 3,
  sortOrder INTEGER DEFAULT 0, active INTEGER NOT NULL DEFAULT 1, createdAt TEXT);
CREATE TABLE IF NOT EXISTS scheduled_push(id TEXT PRIMARY KEY, title TEXT NOT NULL, body TEXT NOT NULL, deepLink TEXT, imageUrl TEXT, sendAt TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'pending', detail TEXT, createdAt TEXT);
CREATE TABLE IF NOT EXISTS push_log(id TEXT PRIMARY KEY, title TEXT, body TEXT, deepLink TEXT, imageUrl TEXT, inboxCount INTEGER, pushSent INTEGER, detail TEXT, createdAt TEXT);

-- Workers build only: image blobs that used to live on disk (see src/thumbs.js).
CREATE TABLE IF NOT EXISTS blobs(
  name TEXT PRIMARY KEY, mime TEXT NOT NULL, bytes BLOB NOT NULL, createdAt TEXT NOT NULL);
-- Applied-migration ledger (the Node build created its schema inline; a deployed
-- Worker needs to know which migration files have already run).
CREATE TABLE IF NOT EXISTS _migrations(
  name TEXT PRIMARY KEY, appliedAt TEXT NOT NULL);
