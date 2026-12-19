'use strict';
/**
 * Every database read the public site makes (WS-WEB).
 *
 * One rule shapes this file: the site is a shop window, not the app. The app's
 * catalogue routes hide any series without a playable episode (PLAYABLE_SQL in
 * src/routes.js) because the app must never offer something it cannot play.
 * The site is where a series is *announced*, so it reads the `series` table
 * directly and applies the publication rule only (isActive / publishedAt /
 * unpublishedAt, from src/features/content/publish.js, the single definition).
 *
 * Nothing here caches. A series added in the dashboard is on the site at the
 * next request, which is the whole point.
 */
const fs = require('node:fs');
const { all, get } = require('../db');
const { posterFile } = require('../paths');
const { publishSql } = require('../features/content/publish');
const { mediaUrl } = require('../mediaUrl');
const settings = require('../settings');

const LIVE = publishSql('s');
const PUBLIC_BASE = () => String(process.env.PUBLIC_BASE_URL || process.env.RENDER_EXTERNAL_URL || '').replace(/\/+$/, '');

function absUrl(u) {
  if (!u) return u;
  const s = String(u);
  if (/^https?:\/\//i.test(s) || s.startsWith('data:')) return s;
  const base = PUBLIC_BASE();
  return base ? base + (s.startsWith('/') ? s : '/' + s) : s;
}

/* ------------------------------------------------------------- posters --- */

/**
 * The storage key behind a cover URL.
 *
 * Covers are written by the import as mediaUrl(asset): either this app's own
 * media route (/api/v1/media/file/posters%2F1.jpg) or a CDN/public-bucket URL
 * (https://…/posters/1.jpg). Both end in the key, so the key is what we take.
 */
function keyFromCover(url) {
  if (!url) return null;
  let s = String(url);
  try { s = decodeURIComponent(s); } catch { /* leave it encoded */ }
  const marker = '/api/v1/media/file/';
  const i = s.indexOf(marker);
  if (i >= 0) return s.slice(i + marker.length).split(/[?#]/)[0];
  const m = /(posters\/[^?#]+)$/.exec(s);
  return m ? m[1] : null;
}

function parseJson(v) {
  if (!v) return null;
  if (typeof v === 'object') return v;
  try { return JSON.parse(v); } catch { return null; }
}

/**
 * Attach {src, srcset, width, height} to a list of series, in one query.
 *
 * The media library already made a 320 / 720 / 1600 webp derivative for every
 * uploaded poster (src/features/media/imageVariants.js). A card that loads a
 * 1.5 MB JPEG when a 40 KB webp exists is the difference between a fast page and
 * a slow one on a phone, so the card gets the variants and a srcset.
 */
async function attachPosters(rows) {
  if (!rows.length) return rows;
  const keys = new Map();
  for (const r of rows) {
    // A cover the server cannot actually deliver is worse than no cover: the
    // browser paints a broken-image icon. /posters/<file> is the app's own
    // poster directory, which the deploy may leave empty (the parent's rule is
    // that the server must come up without it), so the file is checked here and
    // a missing one becomes the design's own placeholder.
    if (r.coverImageUrl && /^\/posters\//.test(String(r.coverImageUrl))) {
      const f = posterFile(String(r.coverImageUrl).slice('/posters/'.length));
      if (!f || !fs.existsSync(f)) r.coverImageUrl = null;
    }
    const k = keyFromCover(r.coverImageUrl);
    if (k) keys.set(k, null);
  }
  if (keys.size) {
    const list = Array.from(keys.keys());
    const marks = list.map(() => '?').join(',');
    const assets = await all(`SELECT storagePath, provider, imageVariants, width, height FROM media_assets WHERE storagePath IN (${marks})`, ...list);
    for (const a of assets) keys.set(a.storagePath, a);
  }
  for (const r of rows) {
    // A cover the server cannot actually deliver is worse than no cover: the
    // browser paints a broken-image icon. /posters/<file> is the app's own
    // poster directory, which the deploy may leave empty (the parent's rule is
    // that the server must come up without it), so the file is checked here and
    // a missing one becomes the design's own placeholder.
    if (r.coverImageUrl && /^\/posters\//.test(String(r.coverImageUrl))) {
      const f = posterFile(String(r.coverImageUrl).slice('/posters/'.length));
      if (!f || !fs.existsSync(f)) r.coverImageUrl = null;
    }
    const k = keyFromCover(r.coverImageUrl);
    const asset = k ? keys.get(k) : null;
    const variants = asset ? parseJson(asset.imageVariants) : null;
    r.poster = {
      src: absUrl(r.coverImageUrl),
      srcset: '',
      width: asset && asset.width ? asset.width : null,
      height: asset && asset.height ? asset.height : null,
      has: Boolean(r.coverImageUrl),
      generated: !!r.posterIsGenerated,
      generatedSrc: absUrl(r.posterGeneratedUrl),
    };
    if (asset && variants) {
      const parts = [];
      for (const [name, entry] of Object.entries(variants)) {
        if (entry && entry.key) parts.push(`${absUrl(mediaUrl(entry.key))} ${entry.width || ''}w`.replace(' w', 'w'));
      }
      if (parts.length) {
        // Largest first is wrong for srcset ordering? No: srcset order does not
        // matter, the browser picks by width. Keep them as the library built them.
        r.poster.srcset = parts.join(', ');
      }
      const card = variants.card || variants.thumb;
      if (card && card.key) r.poster.src = absUrl(mediaUrl(card.key));
    }
  }
  return rows;
}

/* --------------------------------------------------------------- reads --- */

const SITE_COLUMNS = 's.id, s.slug, s.title, s.titleZh, s.titleEn, s.synopsis, s.synopsisZh, s.synopsisEn, s.coverImageUrl, s.posterGeneratedUrl, s.posterIsGenerated, s.genreId, s.releaseYear, s.totalEpisodes, s.language, s.isHot, s.isFeatured, s.isNew, s.rankScore, s.viewCount, s.ratingAvg, s.ratingCount, s.country, s.createdAt, s.publishedAt, s.unpublishedAt';

// Accounts that are ours, never an audience: the QA playback account and the
// anonymous guest created while proving Firebase sign-in. A user number that
// counts them is a lie even when it is technically the row count.
const TEST_ACCOUNT_IDS = ['2c430995-8349-45ab-99fb-7476eebf411e', '1cf11539-9c45-4ac9-9522-e8e32bdd88fa'];

async function counts() {
  const row = await get(`SELECT COUNT(*) total,
      SUM(CASE WHEN s.country='CN' THEN 1 ELSE 0 END) cn,
      SUM(CASE WHEN s.country='KR' THEN 1 ELSE 0 END) kr
    FROM series s WHERE ${LIVE}`);
  // Episodes and hours come from the episode rows themselves, never from a
  // series' declared totalEpisodes: a declared count is a promise, a row is a fact.
  const ep = await get(`SELECT COUNT(*) episodes,
      COALESCE(SUM(CASE WHEN e.durationSeconds > 0 THEN e.durationSeconds ELSE 0 END), 0) seconds
    FROM episodes e JOIN series s ON s.id = e.seriesId WHERE ${LIVE}`);
  // Real people only: our own test accounts and the QA mailbox never count.
  const ids = TEST_ACCOUNT_IDS.map((x) => `'${x}'`).join(',');
  const u = await get(`SELECT COUNT(*) n FROM users u
    WHERE u.id NOT IN (${ids})
      AND (u.email IS NULL OR (u.email NOT LIKE 'qa.%' AND u.email NOT LIKE '%@test.local'))`);
  const seconds = Number(ep.seconds || 0);
  return {
    total: Number(row.total || 0),
    cn: Number(row.cn || 0),
    kr: Number(row.kr || 0),
    episodes: Number(ep.episodes || 0),
    seconds,
    hours: Math.round(seconds / 360) / 10,
    users: Number(u.n || 0),
  };
}

/** Series with a cover first, then newest. Used for the rails and the hero wall. */
async function newestWithCover(limit) {
  const rows = await all(`SELECT ${SITE_COLUMNS} FROM series s
    WHERE ${LIVE}
    ORDER BY (s.coverImageUrl IS NOT NULL AND s.coverImageUrl<>'') DESC, s.createdAt DESC, s.id DESC
    LIMIT ?`, limit);
  return attachPosters(rows);
}

async function newest(limit) {
  return attachPosters(await all(`SELECT ${SITE_COLUMNS} FROM series s WHERE ${LIVE} ORDER BY (s.coverImageUrl IS NOT NULL AND s.coverImageUrl<>'') DESC, s.createdAt DESC, s.id DESC LIMIT ?`, limit));
}

async function trending(limit) {
  return attachPosters(await all(`SELECT ${SITE_COLUMNS} FROM series s
    WHERE ${LIVE} AND (s.isHot=1 OR s.isFeatured=1)
    ORDER BY (s.coverImageUrl IS NOT NULL AND s.coverImageUrl<>'') DESC, s.isFeatured DESC, s.isHot DESC, s.rankScore DESC, s.viewCount DESC LIMIT ?`, limit));
}

async function ranking(limit) {
  return attachPosters(await all(`SELECT ${SITE_COLUMNS} FROM series s WHERE ${LIVE} ORDER BY (s.coverImageUrl IS NOT NULL AND s.coverImageUrl<>'') DESC, s.rankScore DESC, s.viewCount DESC, s.createdAt DESC LIMIT ?`, limit));
}

async function byGenreSlug(slug, limit) {
  return attachPosters(await all(`SELECT ${SITE_COLUMNS} FROM series s
    JOIN genres g ON g.id = s.genreId
    WHERE ${LIVE} AND g.slug=? ORDER BY (s.coverImageUrl IS NOT NULL AND s.coverImageUrl<>'') DESC, s.rankScore DESC, s.createdAt DESC LIMIT ?`, slug, limit));
}

/**
 * The catalogue page: real SQL filtering and real paging, so 650 series behave
 * exactly like 82. Returns the page, the total and the page count.
 */
async function browse({ q = '', country = '', genre = '', page = 1, per = 24 } = {}) {
  const where = [LIVE];
  const params = [];
  const needle = String(q || '').trim();
  if (needle) {
    const like = `%${needle.replace(/[\\%_]/g, (c) => '\\' + c)}%`;
    where.push("(s.title LIKE ? ESCAPE '\\\\' OR s.titleZh LIKE ? ESCAPE '\\\\' OR s.titleEn LIKE ? ESCAPE '\\\\' OR s.slug LIKE ? ESCAPE '\\\\')");
    params.push(like, like, like, like);
  }
  if (country) { where.push('s.country = ?'); params.push(country); }
  if (genre) { where.push('s.genreId IN (SELECT id FROM genres WHERE slug=?)'); params.push(genre); }
  const clause = where.join(' AND ');
  const total = Number((await get(`SELECT COUNT(*) c FROM series s WHERE ${clause}`, ...params)).c) || 0;
  const pages = Math.max(1, Math.ceil(total / per));
  const at = Math.min(Math.max(1, page), pages);
  const rows = await all(`SELECT ${SITE_COLUMNS} FROM series s WHERE ${clause}
    ORDER BY (s.coverImageUrl IS NOT NULL AND s.coverImageUrl<>'') DESC, s.createdAt DESC, s.id DESC LIMIT ? OFFSET ?`, ...params, per, (at - 1) * per);
  return { rows: await attachPosters(rows), total, pages, page: at, per };
}

async function bySlug(slug) {
  const row = await get(`SELECT ${SITE_COLUMNS} FROM series s WHERE s.slug=? AND ${LIVE}`, String(slug || ''));
  if (!row) return null;
  await attachPosters([row]);
  return row;
}

/**
 * Episode one, if it can be watched by someone with no account.
 *
 * The web player is a taste, so it only ever shows the first episode and only
 * when that episode is genuinely free: VIP-only content and a paywall mode that
 * locks all playback both answer null, and the page renders its "coming to the
 * app" state instead of a button that would fail.
 */
async function previewEpisode(series) {
  if (!series) return null;
  if (Number(series.isVipOnly) === 1) return null;
  if (String(settings.getSetting('premium_playback_mode') || '') === 'all_playback') return null;
  const ep = await get(`SELECT id, episodeNumber, title, videoUrl, isFree, isVipOnly, durationSeconds
    FROM episodes WHERE seriesId=? AND videoUrl IS NOT NULL AND TRIM(videoUrl)<>''
    ORDER BY episodeNumber ASC, sortOrder ASC LIMIT 1`, series.id);
  if (!ep) return null;
  if (Number(ep.isVipOnly) === 1) return null;
  if (Number(ep.isFree) === 0) return null;
  return { id: ep.id, number: ep.episodeNumber, title: ep.title, url: absUrl(ep.videoUrl), durationSeconds: ep.durationSeconds };
}

async function playableCount(seriesId) {
  const r = await get("SELECT COUNT(*) c FROM episodes WHERE seriesId=? AND videoUrl IS NOT NULL AND TRIM(videoUrl)<>''", seriesId);
  return Number(r.c) || 0;
}

async function genres() {
  return all('SELECT id, slug, name, genreNameZh, colorHex FROM genres ORDER BY sortOrder, name');
}

/** Genre names in Chinese for the seeded slugs; anything else keeps its name. */
const GENRE_ZH = {
  romance: '爱情', revenge: '复仇', 'ceo-billionaire': '总裁', urban: '都市',
  fantasy: '奇幻', suspense: '悬疑', 'kids-family': '家庭', werewolf: '狼人',
  // The genres the current catalogue actually uses (created from the manifest).
  thriller: '悬疑', ceo: '总裁', mafia: '黑帮',
};

async function faqs(locale) {
  const rows = await all('SELECT question, answer FROM faqs WHERE isActive=1 AND locale=? ORDER BY sortOrder, createdAt', locale);
  if (rows.length) return rows.map((r) => ({ q: r.question, a: r.answer }));
  const fallback = await all("SELECT question, answer FROM faqs WHERE isActive=1 AND locale='en' ORDER BY sortOrder, createdAt");
  return fallback.map((r) => ({ q: r.question, a: r.answer }));
}

async function footerLinks(locale) {
  const rows = await all('SELECT label, url FROM footer_links WHERE isActive=1 AND locale=? ORDER BY sortOrder', locale);
  if (rows.length) return rows;
  return all("SELECT label, url FROM footer_links WHERE isActive=1 AND locale='en' ORDER BY sortOrder");
}

async function pageBySlug(slug, locale) {
  const rows = await all('SELECT slug, title, body, locale, updatedAt FROM pages WHERE slug=? AND isActive=1', String(slug || ''));
  if (!rows.length) return null;
  return rows.find((r) => r.locale === locale) || rows.find((r) => r.locale === 'en') || rows[0];
}

/** The soonest real premiere: a published series whose window has not opened. */
async function upcoming() {
  const row = await get(`SELECT ${SITE_COLUMNS} FROM series s
    WHERE s.isActive=1 AND s.publishedAt IS NOT NULL AND s.publishedAt<>''
      AND LEFT(s.publishedAt,19) > DATE_FORMAT(UTC_TIMESTAMP(),'%Y-%m-%dT%H:%i:%s')
    ORDER BY s.publishedAt ASC LIMIT 1`);
  if (!row) return null;
  await attachPosters([row]);
  return row;
}

/** Everything the site settings screen may change, resolved with defaults. */
function siteSettings() {
  let web = {};
  try {
    const raw = settings.getSetting('web_site');
    web = typeof raw === 'string' ? JSON.parse(raw) : (raw || {});
  } catch { web = {}; }
  return web && typeof web === 'object' ? web : {};
}

module.exports = {
  counts, newest, newestWithCover, trending, ranking, browse, bySlug, previewEpisode,
  playableCount, genres, GENRE_ZH, faqs, footerLinks, pageBySlug, upcoming, siteSettings,
  byGenreSlug, keyFromCover, absUrl,
};
