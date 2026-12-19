'use strict';
/**
 * Operations (dashboard only).
 *
 * Five questions that each cost somebody an hour in the last day, answered from
 * what the server already records:
 *
 *   GET  /api/v1/admin/ops/stats            what the site is doing, and the waitlist
 *   GET  /api/v1/admin/ops/classification   which series have no genre and no country
 *   GET  /api/v1/admin/ops/storage          what is in the bucket against what is on the site
 *   POST /api/v1/admin/ops/import/:slug     ask the importer to import one series
 *   GET  /api/v1/admin/ops/imports          the queue, and whether the importer is alive
 *   GET  /api/v1/admin/ops/uploads          what arrived, from the log and from the rows
 *   GET  /api/v1/admin/ops/health           is anything stopped
 *
 * Every route is admin-only: it is mounted on the `admin` router, which the
 * server only reaches after src/features/staff/session.js has authorised the
 * request. Nothing here changes what a visitor sees on the public site, and no
 * route executes a shell command - the import button writes a row, and the
 * importer reads it.
 *
 * Where a file on the box is the source (the importer's report, the upload
 * access log), the path is an environment variable with the deployment's own
 * path as the default, and a missing file is reported as missing rather than as
 * "nothing happened".
 */
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
// The media provider is read through the media feature's own settings module:
// src/settings.js does not know media_provider (it lives in features/media/settings.js),
// and reading it from there silently answered the default 'r2' every time.
const mediaSettings = require('../media/settings');
const storageModule = require('../media/storage');
const { publishSql } = require('../content/publish');

const PLAYABLE = "e.videoUrl IS NOT NULL AND e.videoUrl<>''";
const HEARTBEAT_KEY = 'ops.import.heartbeat';
const UPLOAD_LOG = process.env.OPS_UPLOAD_LOG || '/var/log/herodrama/upload-access.log';
const IMPORT_STATE = process.env.OPS_IMPORT_STATE || '/opt/herodrama/import-state.json';
const IMPORT_REPORT = process.env.OPS_IMPORT_REPORT || '/opt/herodrama/import-report.jsonl';
const TOPUP_STATE = process.env.OPS_TOPUP_STATE || '/opt/herodrama/topup-state.json';
const VIDEO_EXT = /\.(mp4|m4v|mov|webm)$/i;
const CAP_EXT = /\.(vtt|srt)$/i;
const IMG_EXT = /\.(jpg|jpeg|png|webp)$/i;
const SLUG_RE = /^[A-Za-z0-9][A-Za-z0-9._-]{0,190}$/;

const isoNow = () => new Date().toISOString();
const utcDay = (d = new Date()) => d.toISOString().slice(0, 10);
const clampInt = (v, min, max, dflt) => {
  const n = parseInt(v, 10);
  return Number.isFinite(n) ? Math.min(max, Math.max(min, n)) : dflt;
};

/** Who asked. The staff session names a person; the shared token does not. */
function actor(req) {
  const s = req && req.staff;
  if (!s) return 'admin-token';
  if (s.email) return String(s.email).slice(0, 191);
  if (s.name) return String(s.name).slice(0, 191);
  return 'admin-token';
}

/** Read a JSON file, or null. A missing file is not an error here: it is an answer. */
function readJson(file) {
  try { return JSON.parse(fs.readFileSync(file, 'utf8')); } catch { return null; }
}

/** The last `n` non-empty lines of a file, or null when it cannot be read. */
function tailLines(file, n = 200) {
  try {
    const buf = fs.readFileSync(file, 'utf8');
    const lines = buf.split('\n').filter((l) => l.trim());
    return lines.slice(Math.max(0, lines.length - n));
  } catch { return null; }
}

function fileStat(file) {
  try { const st = fs.statSync(file); return { exists: true, bytes: st.size, modifiedAt: st.mtime.toISOString() }; }
  catch { return { exists: false, bytes: 0, modifiedAt: null }; }
}

module.exports = {
  id: 'ops',
  register({ admin, helpers, db }) {
    // helpers.ok/err write the response and return nothing; the feature router
    // treats only `true` as "this route answered", so every handler returns the
    // result of these two. Without the `true`, a route that answered correctly
    // still fell through to the legacy 404 and wrote a second set of headers.
    const ok = (res, data, status = 200) => { helpers.ok(res, data, status); return true; };
    const err = (res, status, code, message) => { helpers.err(res, status, code, message); return true; };

    // ------------------------------------------------------------- stats ----
    // One screen for "what is the site doing". Counts come from the tables that
    // already record them (site_events increments one row per day, interest_signups
    // one row per person), so this route adds no writes and no new storage.
    admin.get('/ops/stats', async (ctx) => {
      const days = clampInt(ctx.url.searchParams.get('days'), 1, 90, 14);
      const today = utcDay();
      const since = new Date(Date.now() - (days - 1) * 86400e3).toISOString().slice(0, 10);

      const dayRows = await db.all(
        `SELECT day,
                COALESCE(SUM(CASE WHEN kind='view' THEN n ELSE 0 END),0) AS views,
                COALESCE(SUM(CASE WHEN kind='series_click' THEN n ELSE 0 END),0) AS clicks
           FROM site_events WHERE day >= ? GROUP BY day ORDER BY day`, since);
      const signupRows = await db.all(
        `SELECT LEFT(createdAt,10) AS day, COUNT(*) AS n
           FROM interest_signups WHERE LEFT(createdAt,10) >= ? GROUP BY LEFT(createdAt,10) ORDER BY 1`, since);
      const byDay = new Map();
      for (const r of dayRows) byDay.set(r.day, { day: r.day, views: Number(r.views), clicks: Number(r.clicks), signups: 0 });
      for (const r of signupRows) {
        if (!byDay.has(r.day)) byDay.set(r.day, { day: r.day, views: 0, clicks: 0, signups: 0 });
        byDay.get(r.day).signups = Number(r.n);
      }
      const daily = [...byDay.values()].sort((a, b) => (a.day < b.day ? -1 : 1));

      const one = async (sql, ...a) => Number(((await db.get(sql, ...a)) || {}).n || 0);
      const todayRow = daily.find((d) => d.day === today) || { views: 0, clicks: 0, signups: 0 };
      const waitlistTotal = await one('SELECT COUNT(*) AS n FROM interest_signups');
      const byKind = await db.all('SELECT kind, COUNT(*) AS n FROM interest_signups GROUP BY kind ORDER BY n DESC');
      const bySource = await db.all("SELECT COALESCE(NULLIF(sourcePage,''),'(none)') AS source, COUNT(*) AS n FROM interest_signups GROUP BY source ORDER BY n DESC LIMIT 12");
      const library = {
        seriesTotal: await one('SELECT COUNT(*) AS n FROM series'),
        seriesOnSite: await one(`SELECT COUNT(*) AS n FROM series s WHERE ${publishSql('s')} AND s.coverImageUrl IS NOT NULL AND s.coverImageUrl<>'' AND EXISTS (SELECT 1 FROM episodes e WHERE e.seriesId=s.id AND ${PLAYABLE})`),
        episodesPlayable: await one(`SELECT COUNT(*) AS n FROM episodes e WHERE ${PLAYABLE}`),
      };
      return ok(ctx.res, {
        generatedAt: isoNow(), days, today,
        today: { views: todayRow.views, clicks: todayRow.clicks, signups: todayRow.signups },
        waitlist: { total: waitlistTotal, byKind: byKind.map((r) => ({ kind: r.kind, n: Number(r.n) })), bySource: bySource.map((r) => ({ source: r.source, n: Number(r.n) })) },
        daily, library,
      });
    });

    // ---------------------------------------------------- classification ----
    // Genre and country per series, with the gaps counted. The write path is the
    // one that already exists (PATCH /api/v1/admin/series/:id, which validates the
    // country as a two-letter ISO code), so this route only reads.
    admin.get('/ops/classification', async (ctx) => {
      const rows = await db.all(
        `SELECT s.id, s.slug, s.title, s.titleZh, s.genreId, s.country, s.isActive,
                ${publishSql('s')} AS published, g.name AS genreName, g.genreNameZh AS genreNameZh
           FROM series s LEFT JOIN genres g ON g.id=s.genreId
          ORDER BY (s.genreId IS NULL), (s.country IS NULL), s.slug`);
      const genres = await db.all('SELECT id, slug, name, genreNameZh FROM genres ORDER BY sortOrder, name');
      let countries = [];
      try {
        countries = JSON.parse(fs.readFileSync(path.join(__dirname, '..', '..', '..', 'data', 'countries.json'), 'utf8'));
      } catch { countries = []; }
      const items = rows.map((r) => ({
        id: r.id, slug: r.slug, title: r.title, titleZh: r.titleZh || null,
        genreId: r.genreId || null, genreName: r.genreName || null, genreNameZh: r.genreNameZh || null,
        country: r.country || null, published: Number(r.published) === 1,
        missingGenre: !r.genreId, missingCountry: !(r.country && String(r.country).trim()),
      }));
      return ok(ctx.res, {
        items,
        genres: genres.map((g) => ({ id: g.id, slug: g.slug, name: g.name, nameZh: g.genreNameZh || null })),
        countries: countries.map((c) => ({ code: c.code, name: c.name, nameAr: c.nameAr || null })),
        counts: {
          total: items.length,
          noGenre: items.filter((s) => s.missingGenre).length,
          noCountry: items.filter((s) => s.missingCountry).length,
          both: items.filter((s) => s.missingGenre && s.missingCountry).length,
        },
      });
    });

    // ------------------------------------------------- storage vs the site --
    // The question that took three lanes an hour: "why are 20 series not
    // showing". The bucket is read, the database is read, and the two are put
    // side by side. Where they disagree both numbers are shown and nothing is
    // corrected: a screen that picks a winner hides the thing worth seeing.
    let storageCache = { at: 0, provider: null, data: null };

    async function listPrefix(store, prefix, cap) {
      const out = [];
      let token = null;
      let truncated = false;
      do {
        const page = await store.listObjects({ prefix, maxKeys: 1000, token });
        for (const it of page.items || []) out.push(it);
        token = page.nextToken || null;
        if (out.length >= cap) { truncated = true; break; }
      } while (token);
      return { items: out, truncated };
    }

    async function latestRequests() {
      const active = await db.all("SELECT seriesSlug, status, requestedBy, requestedAt, startedAt, finishedAt, result FROM ops_import_requests WHERE status IN ('queued','running') ORDER BY requestedAt DESC");
      const recent = await db.all("SELECT seriesSlug, status, requestedBy, requestedAt, startedAt, finishedAt, result FROM ops_import_requests WHERE status IN ('done','refused','failed') ORDER BY requestedAt DESC LIMIT 200");
      const bySlug = new Map();
      for (const r of active) bySlug.set(r.seriesSlug, r);
      for (const r of recent) if (!bySlug.has(r.seriesSlug)) bySlug.set(r.seriesSlug, r);
      return bySlug;
    }

    async function buildStorage() {
      await mediaSettings.ensureLoaded();
      const provider = mediaSettings.get('media_provider') || 'r2';
      const envCfg = storageModule.readEnvConfig ? storageModule.readEnvConfig() : { configured: true, bucket: '' };
      const summary = {
        provider, configured: provider === 'local' ? true : !!envCfg.configured,
        bucket: provider === 'local' ? (envCfg.localRoot || 'local disk') : (envCfg.bucket || ''),
        missingEnv: envCfg.missing || [], keysRead: 0, truncated: false, prefixes: {}, error: null,
      };
      const bySlug = new Map();
      const touch = (slug) => {
        if (!bySlug.has(slug)) bySlug.set(slug, { slug, videos: 0, subs: 0, covers: 0, keys: 0, bytes: 0 });
        return bySlug.get(slug);
      };
      const groups = { videoFolders: new Set(), subtitleFolders: new Set(), coverFolders: new Set() };

      if (summary.configured) {
        try {
          const store = storageModule.getStorage(provider);
          const roots = ['episode-videos/series/', 'series/', 'series-covers/', 'uploads/'];
          for (const prefix of roots) {
            const got = await listPrefix(store, prefix, 40000);
            summary.prefixes[prefix] = got.items.length;
            summary.keysRead += got.items.length;
            if (got.truncated) summary.truncated = true;
            for (const it of got.items) {
              const name = it.key.slice(it.key.lastIndexOf('/') + 1);
              const bytes = Number(it.size || 0);
              const seg = /(?:^|\/)series\/([^/]+)\//.exec(it.key);
              const cover = /^series-covers\/([^/]+)\//.exec(it.key);
              if (VIDEO_EXT.test(name)) {
                summary.flatVideo = (summary.flatVideo || 0) + (seg ? 0 : 1);
                if (!seg) continue;
                const s = touch(decodeURIComponent(seg[1]));
                s.videos++; s.keys++; s.bytes += bytes;
                groups.videoFolders.add(s.slug);
              } else if (CAP_EXT.test(name)) {
                if (!seg) { summary.flatCaptions = (summary.flatCaptions || 0) + 1; continue; }
                const s = touch(decodeURIComponent(seg[1]));
                s.subs++; s.keys++; s.bytes += bytes;
                groups.subtitleFolders.add(s.slug);
              } else if (IMG_EXT.test(name)) {
                if (!cover) { summary.flatCovers = (summary.flatCovers || 0) + 1; continue; }
                const s = touch(decodeURIComponent(cover[1]));
                s.covers++; s.keys++; s.bytes += bytes;
                groups.coverFolders.add(s.slug);
              }
            }
          }
        } catch (e) {
          summary.error = String((e && e.message) || e).slice(0, 300);
        }
      }
      summary.slugsInStorage = bySlug.size;
      summary.videoFolders = groups.videoFolders.size;
      summary.subtitleFolders = groups.subtitleFolders.size;
      summary.coverFolders = groups.coverFolders.size;

      const rows = await db.all(
        `SELECT s.id, s.slug, s.title, s.titleZh, s.isActive, s.coverImageUrl, s.genreId, s.country,
                s.totalEpisodes, ${publishSql('s')} AS published, g.name AS genreName,
                (SELECT COUNT(*) FROM episodes e WHERE e.seriesId=s.id) AS episodeRows,
                (SELECT COUNT(*) FROM episodes e WHERE e.seriesId=s.id AND ${PLAYABLE}) AS playable,
                (SELECT COUNT(DISTINCT ct.lang) FROM caption_tracks ct JOIN episodes e ON e.id=ct.episodeId WHERE e.seriesId=s.id AND ct.isLive=1) AS subLangs,
                (SELECT COUNT(DISTINCT e.id) FROM caption_tracks ct JOIN episodes e ON e.id=ct.episodeId WHERE e.seriesId=s.id AND ct.isLive=1 AND e.videoUrl IS NOT NULL AND e.videoUrl<>'') AS episodesWithSubs
           FROM series s LEFT JOIN genres g ON g.id=s.genreId ORDER BY s.slug`);
      const queue = await latestRequests();

      const items = rows.map((r) => {
        const st = bySlug.get(r.slug) || { videos: 0, subs: 0, covers: 0, keys: 0, bytes: 0 };
        bySlug.delete(r.slug);
        const published = Number(r.published) === 1;
        const playable = Number(r.playable);
        const hasCover = !!(r.coverImageUrl && String(r.coverImageUrl).trim());
        const live = published && playable > 0 && hasCover;
        const missing = [];
        if (!published) missing.push(Number(r.isActive) === 1 ? 'not published' : 'inactive');
        if (!playable) missing.push(Number(r.episodeRows) ? 'no playable episode' : 'no episode rows');
        if (!hasCover) missing.push('no cover');
        if (Number(r.subLangs) === 0) missing.push('no subtitles');
        else if (Number(r.episodesWithSubs) < playable) missing.push(`subtitles on ${r.episodesWithSubs} of ${playable} episodes`);
        if (summary.configured && !st.videos) missing.push('nothing in storage under this slug');
        if (!r.genreId) missing.push('no genre');
        if (!r.country) missing.push('no country');
        const q = queue.get(r.slug) || null;
        return {
          id: r.id, slug: r.slug, title: r.title, titleZh: r.titleZh || null,
          live, published, isActive: Number(r.isActive) === 1,
          missing, genreName: r.genreName || null, country: r.country || null,
          episodes: { rows: Number(r.episodeRows), playable, declared: Number(r.totalEpisodes || 0) },
          subtitles: { langs: Number(r.subLangs), episodes: Number(r.episodesWithSubs) },
          cover: hasCover, coverUrl: hasCover ? r.coverImageUrl : null,
          storage: { videos: st.videos, subs: st.subs, covers: st.covers, keys: st.keys, bytes: st.bytes },
          disagrees: summary.configured && st.videos > 0 && st.videos !== playable
            ? `storage has ${st.videos} video file(s), the site has ${playable} playable episode(s)` : null,
          queue: q ? { status: q.status, requestedBy: q.requestedBy, requestedAt: q.requestedAt, result: q.result || null } : null,
        };
      });
      // Slugs the bucket has and the database does not: the delivery nobody imported.
      const storageOnly = [...bySlug.values()].map((s) => ({ ...s, queue: queue.get(s.slug) || null }));
      return { summary, items, storageOnly, generatedAt: isoNow() };
    }

    admin.get('/ops/storage', async (ctx) => {
      const refresh = ctx.url.searchParams.get('refresh') === '1';
      await mediaSettings.ensureLoaded();
      const provider = mediaSettings.get('media_provider') || 'r2';
      const fresh = storageCache.data && storageCache.provider === provider && Date.now() - storageCache.at < 30000;
      if (!refresh && fresh) return ok(ctx.res, { ...storageCache.data, cached: true });
      const data = await buildStorage();
      storageCache = { at: Date.now(), provider, data };
      return ok(ctx.res, { ...data, cached: false });
    });

    // ------------------------------------------------------ import queue ----
    // The dashboard asks; the importer acts. This route writes one row and
    // answers honestly whether it wrote it: a second click while a request is
    // queued changes nothing and says so.
    admin.post('/ops/import/:slug', async (ctx) => {
      const slug = String(ctx.params.slug || '');
      if (!SLUG_RE.test(slug)) return err(ctx.res, 400, 'VALIDATION', 'slug must be a series slug such as la-signature');
      const existing = await db.get("SELECT id, status, requestedAt FROM ops_import_requests WHERE seriesSlug=? AND status IN ('queued','running') ORDER BY requestedAt DESC LIMIT 1", slug);
      if (existing) return ok(ctx.res, { queued: false, reason: 'already queued for this series', request: existing });
      const id = 'imp-' + crypto.randomBytes(10).toString('hex');
      const now = isoNow();
      const res = await db.run(
        `INSERT INTO ops_import_requests (id, seriesSlug, status, requestedBy, requestedAt)
         SELECT ?, ?, 'queued', ?, ? FROM DUAL
          WHERE NOT EXISTS (SELECT 1 FROM ops_import_requests WHERE seriesSlug=? AND status IN ('queued','running'))`,
        id, slug, actor(ctx.req), now, slug);
      if (!res || !res.affectedRows) {
        const won = await db.get("SELECT id, status, requestedAt FROM ops_import_requests WHERE seriesSlug=? AND status IN ('queued','running') ORDER BY requestedAt DESC LIMIT 1", slug);
        return ok(ctx.res, { queued: false, reason: 'already queued for this series', request: won || null });
      }
      return ok(ctx.res, { queued: true, request: { id, seriesSlug: slug, status: 'queued', requestedBy: actor(ctx.req), requestedAt: now } }, 201);
    });

    admin.get('/ops/imports', async (ctx) => {
      const limit = clampInt(ctx.url.searchParams.get('limit'), 1, 200, 50);
      const rows = await db.all('SELECT * FROM ops_import_requests ORDER BY requestedAt DESC LIMIT ?', limit);
      const hb = await db.get('SELECT value FROM meta WHERE `key`=?', HEARTBEAT_KEY);
      let heartbeat = null;
      if (hb && hb.value) {
        try {
          const v = JSON.parse(hb.value);
          heartbeat = { ...v, ageSeconds: Math.max(0, Math.round((Date.now() - Date.parse(v.at)) / 1000)) };
        } catch { heartbeat = { at: null, raw: String(hb.value).slice(0, 200) }; }
      }
      const queued = rows.filter((r) => r.status === 'queued').length;
      const running = rows.filter((r) => r.status === 'running').length;
      return ok(ctx.res, {
        items: rows, heartbeat,
        counts: { queued, running, total: rows.length },
        alive: !!(heartbeat && heartbeat.ageSeconds < 600),
      });
    });

    // ----------------------------------------------------------- uploads ----
    // "What arrived today", from every record that knows: the media library's
    // own rows (who uploaded what), the import queue, the importer's report and
    // the supplier access log. Each row says which source it came from, so a
    // missing source is visible instead of looking like a quiet day.
    admin.get('/ops/uploads', async (ctx) => {
      const limit = clampInt(ctx.url.searchParams.get('limit'), 1, 300, 100);
      const today = utcDay();
      const assets = await db.all('SELECT id, fileName, storagePath, kind, sizeBytes, uploadedBy, origin, createdAt FROM media_assets ORDER BY createdAt DESC LIMIT ?', limit);
      const queue = await db.all("SELECT id, seriesSlug, status, requestedBy, requestedAt, finishedAt, result FROM ops_import_requests WHERE status IN ('done','refused','failed') ORDER BY finishedAt DESC LIMIT ?", limit);
      const reportLines = tailLines(IMPORT_REPORT, limit) || [];
      const imported = [];
      for (const line of reportLines) {
        try {
          const j = JSON.parse(line);
          if (j && j.slug) imported.push({ at: j.at || null, slug: j.slug, episodes: j.episodes ?? null, subtitles: j.subtitles ?? null, cover: j.cover ?? null, missing: j.missing || [] });
        } catch { /* a half-written last line is not a row */ }
      }
      const logLines = tailLines(UPLOAD_LOG, limit);
      const log = logLines === null ? null : logLines.slice(-limit).reverse();

      const items = []
        .concat(assets.map((a) => ({ source: 'media', at: a.createdAt, who: a.uploadedBy || null, what: a.fileName, where: a.storagePath, detail: `${a.kind || 'file'}${a.sizeBytes ? ', ' + a.sizeBytes + ' bytes' : ''}`, origin: a.origin || null })))
        .concat(queue.map((q) => ({ source: 'import', at: q.finishedAt || q.requestedAt, who: q.requestedBy, what: q.seriesSlug, where: null, detail: `${q.status}${q.result ? ': ' + q.result : ''}`, origin: null })))
        .concat(imported.map((r) => ({ source: 'import-report', at: r.at, who: null, what: r.slug, where: null, detail: `imported ${r.episodes} episode(s), ${r.subtitles} subtitle(s), cover ${r.cover ? 'yes' : 'no'}${(r.missing || []).length ? '; missing ' + r.missing.join(', ') : ''}`, origin: null })))
        .sort((a, b) => String(b.at || '').localeCompare(String(a.at || '')))
        .slice(0, limit);

      return ok(ctx.res, {
        items,
        today: {
          media: assets.filter((a) => String(a.createdAt || '').slice(0, 10) === today).length,
          imports: queue.filter((q) => String(q.finishedAt || q.requestedAt || '').slice(0, 10) === today).length,
          reported: imported.filter((r) => String(r.at || '').slice(0, 10) === today).length,
          logLines: log === null ? null : log.length,
        },
        sources: {
          media: { ok: true, rows: assets.length },
          import: { ok: true, rows: queue.length },
          'import-report': { ok: reportLines.length > 0 || fileStat(IMPORT_REPORT).exists, path: IMPORT_REPORT, rows: imported.length, file: fileStat(IMPORT_REPORT) },
          log: { ok: log !== null, path: UPLOAD_LOG, rows: log === null ? 0 : log.length, file: fileStat(UPLOAD_LOG) },
        },
        log,
      });
    });

    // ------------------------------------------------------------ health ----
    // "Is anything stopped", in four answers: the API can reach its database,
    // the storage accepts a signed write and reads it back, the importer is
    // alive and its last pass finished, and the coin ledger agrees with the
    // balances it claims to explain. The last one is the check that would have
    // caught tonight's coin report in a second.
    admin.get('/ops/health', async (ctx) => {
      const checks = [];

      const t0 = Date.now();
      let dbOk = true; let dbError = null;
      try { await db.get('SELECT 1 AS one'); } catch (e) { dbOk = false; dbError = String((e && e.message) || e).slice(0, 200); }
      checks.push({ id: 'database', label: 'Database reachable', ok: dbOk, detail: dbError || `round trip in ${Date.now() - t0} ms` });

      await mediaSettings.ensureLoaded();
      const provider = mediaSettings.get('media_provider') || 'r2';
      let storage = { ok: false, detail: 'not checked' };
      if (ctx.url.searchParams.get('storage') !== '0') {
        const t1 = Date.now();
        try {
          const h = await storageModule.healthCheck(provider);
          storage = { ok: !!h.ok, detail: h.message || '', provider, ms: Date.now() - t1, checks: h.checks || [] };
        } catch (e) {
          storage = { ok: false, detail: String((e && e.message) || e).slice(0, 300), provider };
        }
      } else {
        storage = { ok: true, detail: 'skipped (?storage=0)', provider };
      }
      checks.push({ id: 'storage', label: `Storage (${provider})`, ok: storage.ok, detail: storage.detail, extra: storage.checks || null });

      const hb = await db.get('SELECT value FROM meta WHERE `key`=?', HEARTBEAT_KEY);
      let heartbeat = null;
      if (hb && hb.value) { try { const v = JSON.parse(hb.value); heartbeat = { ...v, ageSeconds: Math.max(0, Math.round((Date.now() - Date.parse(v.at)) / 1000)) }; } catch { heartbeat = null; } }
      const reportTail = tailLines(IMPORT_REPORT, 50) || [];
      const lastRuns = [];
      for (const line of reportTail) { try { const j = JSON.parse(line); if (j) lastRuns.push(j); } catch { /* partial line */ } }
      const state = readJson(IMPORT_STATE);
      const topup = readJson(TOPUP_STATE);
      // A stopped timer and a stalled importer are different states, and the page
      // must say which one it is: a disabled timer is the expected state, not a fault,
      // while an enabled timer with no heartbeat is the fault this check exists for.
      const IMPORT_TIMER_WANTS = process.env.OPS_IMPORT_TIMER_WANTS || '/etc/systemd/system/timers.target.wants/herodrama-import.timer';
      let timerEnabled = false;
      try { timerEnabled = fs.existsSync(IMPORT_TIMER_WANTS); } catch { timerEnabled = false; }
      const importerAlive = !!(heartbeat && heartbeat.ageSeconds < 600);
      const importerOk = timerEnabled ? importerAlive : true;
      const importerDetail = timerEnabled
        ? (heartbeat ? `enabled; last drain ${heartbeat.ageSeconds}s ago` : 'enabled but no drain has recorded a heartbeat')
        : (heartbeat ? `disabled - the import timer is off; last drain ${heartbeat.ageSeconds}s ago` : 'disabled - the import timer is off, so no drain is expected');
      const lastPassAt = lastRuns.length ? lastRuns[lastRuns.length - 1].at || null : (state && state.lastPassAt) || null;
      checks.push({
        id: 'importer', label: 'Importer', ok: importerOk,
        detail: importerDetail,
        extra: {
          timerEnabled, heartbeat, lastPassAt, reportFile: fileStat(IMPORT_REPORT), stateFile: fileStat(IMPORT_STATE),
          created: state && state.created ? Object.keys(state.created).length : 0,
          topupShort: topup && topup.series ? Object.values(topup.series).filter((s) => Number(s.short) > 0).length : 0,
          recent: lastRuns.slice(-5).reverse(),
        },
      });

      const totals = (await db.get(
        `SELECT COUNT(*) AS users,
                COALESCE(SUM(CASE WHEN x.ledger <> x.balance THEN 1 ELSE 0 END),0) AS mismatched,
                COALESCE(SUM(ABS(x.ledger - x.balance)),0) AS delta
           FROM (SELECT u.id, COALESCE(u.coinBalance,0) AS balance,
                        (SELECT COALESCE(SUM(t.amount),0) FROM coin_transactions t WHERE t.userId=u.id) AS ledger
                   FROM users u) x`)) || { users: 0, mismatched: 0, delta: 0 };
      const worst = await db.all(
        `SELECT x.id, x.name, x.balance, x.ledger, (x.ledger - x.balance) AS delta
           FROM (SELECT u.id, u.name, COALESCE(u.coinBalance,0) AS balance,
                        (SELECT COALESCE(SUM(t.amount),0) FROM coin_transactions t WHERE t.userId=u.id) AS ledger
                   FROM users u) x
          WHERE x.ledger <> x.balance
          ORDER BY ABS(x.ledger - x.balance) DESC LIMIT 10`);
      const coinsOk = Number(totals.mismatched) === 0;
      checks.push({
        id: 'coins', label: 'Coin ledger against balances', ok: coinsOk,
        detail: coinsOk ? `${Number(totals.users)} account(s), every balance equals the sum of its ledger`
          : `${Number(totals.mismatched)} of ${Number(totals.users)} account(s) disagree, by ${Number(totals.delta)} coins in total`,
        extra: { users: Number(totals.users), mismatched: Number(totals.mismatched), delta: Number(totals.delta), worst },
      });

      return ok(ctx.res, { generatedAt: isoNow(), ok: checks.every((c) => c.ok), checks });
    });
  },
};
