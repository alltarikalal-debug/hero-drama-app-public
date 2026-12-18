'use strict';
/**
 * Launch-page services (WS9).
 *
 *   POST /api/v1/interest                 an email or a phone number, de-duplicated
 *   POST /api/v1/events/view              one page view
 *   POST /api/v1/events/series-click      one series click
 *   GET  /api/v1/watch/:slug/first        is there a playable first episode, and where
 *   GET  /api/v1/watch/:slug/first.mp4    302 to a short-lived signed URL (range-capable)
 *   GET  /api/v1/admin/interest.csv       the list, as CSV
 *   GET  /api/v1/admin/site-stats         yesterday's counts, a few lines of JSON
 *
 * Nothing here stores a cookie, an IP or a user agent. The signup keeps a salted
 * hash of the IP only so a flood can be spotted later; the counters keep no
 * identifier at all.
 */
const crypto = require('crypto');
const { wrapDb } = require('../_shared/session');
const storageModule = require('../media/storage');

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[a-z]{2,}$/i;
const MAX_SIGNUPS_PER_IP_PER_HOUR = 5;
const MAX_EVENT_ROWS_PER_DAY = 5000;

function isoNow() { return new Date().toISOString(); }
function today() { return new Date().toISOString().slice(0, 10); }
function clientIp(req) {
  const fwd = String((req && req.headers && (req.headers['cf-connecting-ip'] || req.headers['x-forwarded-for'])) || '');
  const first = fwd.split(',')[0].trim();
  return first || (req && req.socket && req.socket.remoteAddress) || '';
}
function ipHash(ip) {
  const salt = String(process.env.INTEREST_IP_SALT || process.env.JWT_SECRET || 'herodrama');
  return crypto.createHash('sha256').update(salt + '|' + ip).digest('hex').slice(0, 32);
}

/** Normalise what someone typed into {kind, contact, contactKey} or null. */
function parseContact(raw) {
  const v = String(raw == null ? '' : raw).trim();
  if (!v) return null;
  if (v.includes('@')) {
    if (!EMAIL_RE.test(v) || v.length > 190) return null;
    return { kind: 'email', contact: v, contactKey: v.toLowerCase() };
  }
  const digits = v.replace(/[^\d]/g, '');
  if (digits.length < 7 || digits.length > 15) return null;
  const plus = v.startsWith('+');
  return { kind: 'phone', contact: v, contactKey: (plus ? '+' : '') + digits };
}

/** A tiny per-key sliding window, so the launch page cannot be filled by a bot
 *  and a real person is never asked to solve a captcha. */
function windowLimiter(max, windowMs) {
  const hits = new Map();
  return {
    allow(key) {
      const now = Date.now();
      const arr = (hits.get(key) || []).filter((t) => t > now - windowMs);
      if (arr.length >= max) { hits.set(key, arr); return false; }
      arr.push(now); hits.set(key, arr);
      if (hits.size > 5000) for (const [k, v] of hits) if (!v.length || v[v.length - 1] <= now - windowMs) hits.delete(k);
      return true;
    },
  };
}

module.exports = {
  id: 'growth',
  register({ app, admin, helpers, db }) {
    const q = wrapDb(db);
    const signupLimiter = windowLimiter(MAX_SIGNUPS_PER_IP_PER_HOUR, 3600e3);

    // ---------------------------------------------------------------- signup --
    app.post('/interest', async (ctx) => {
      const body = ctx.body && typeof ctx.body === 'object' ? ctx.body : {};
      const parsed = parseContact(body.value != null ? body.value : (body.contact != null ? body.contact : (body.email || body.phone)));
      if (!parsed) {
        helpers.err(ctx.res, 400, 'INVALID_CONTACT', 'Enter an email address or a phone number with at least 7 digits.');
        return true;
      }
      const ip = clientIp(ctx.req);
      if (!signupLimiter.allow(ip)) {
        helpers.err(ctx.res, 429, 'RATE_LIMITED', 'Too many signups from here. Try again later.');
        return true;
      }
      const source = String(body.source || body.sourcePage || '').slice(0, 120) || null;
      const lang = String(body.language || body.lang || '').slice(0, 8) || null;
      const existing = await q.get('SELECT id FROM interest_signups WHERE contactKey=?', parsed.contactKey);
      if (existing) {
        helpers.ok(ctx.res, { ok: true, duplicate: true, kind: parsed.kind });
        return true;
      }
      const id = 'int-' + crypto.randomUUID();
      await q.run(
        'INSERT INTO interest_signups (id,kind,contact,contactKey,sourcePage,lang,ipHash,createdAt) VALUES (?,?,?,?,?,?,?,?)',
        id, parsed.kind, parsed.contact, parsed.contactKey, source, lang, ipHash(ip), isoNow(),
      );
      helpers.ok(ctx.res, { ok: true, duplicate: false, kind: parsed.kind });
      return true;
    });

    // ---------------------------------------------------------------- counts --
    const bump = async (ctx, kind) => {
      const body = ctx.body && typeof ctx.body === 'object' ? ctx.body : {};
      const day = today();
      const page = String(body.page || ctx.url.searchParams.get('page') || '/').slice(0, 120) || '/';
      const slug = kind === 'series_click' ? String(body.slug || '').slice(0, 190) : '';
      if (kind === 'series_click' && !slug) {
        helpers.err(ctx.res, 400, 'INVALID_SLUG', 'slug is required');
        return true;
      }
      const row = await q.get('SELECT COUNT(*) AS n FROM site_events WHERE day=?', day);
      if (Number(row && row.n) >= MAX_EVENT_ROWS_PER_DAY) {
        ctx.res.writeHead(204); ctx.res.end();
        return true;
      }
      await q.run(
        'INSERT INTO site_events (day,kind,page,seriesSlug,n,updatedAt) VALUES (?,?,?,?,1,?) ON DUPLICATE KEY UPDATE n=n+1, updatedAt=VALUES(updatedAt)',
        day, kind, page, slug, isoNow(),
      );
      ctx.res.writeHead(204); ctx.res.end();
      return true;
    };
    app.post('/events/view', (ctx) => bump(ctx, 'view'));
    app.post('/events/series-click', (ctx) => bump(ctx, 'series_click'));

    // ------------------------------------------------------- first episode --
    // Three outcomes, and the client must be able to tell them apart: a slug that
    // does not exist (404 - the page is wrong), a real series with nothing to play
    // yet (200, playable:false - the episode is coming), and a playable episode.
    const firstEpisode = async (slug) => {
      const s = await q.get('SELECT id, slug FROM series WHERE slug=? AND isActive=1', String(slug || ''));
      if (!s) return { exists: false };
      const ep = await q.get('SELECT id, episodeNumber, title, videoUrl, durationSeconds FROM episodes WHERE seriesId=? ORDER BY episodeNumber ASC LIMIT 1', s.id);
      if (!ep || !ep.videoUrl) return { exists: true, playable: false };
      return { exists: true, playable: true, series: s, episode: ep };
    };

    app.get('/watch/:slug/first', async (ctx) => {
      const found = await firstEpisode(ctx.params.slug);
      if (!found.exists) { helpers.err(ctx.res, 404, 'NOT_FOUND', 'No series with that slug'); return true; }
      if (!found.playable) { helpers.ok(ctx.res, { playable: false }); return true; }
      helpers.ok(ctx.res, {
        playable: true,
        series: found.series.slug,
        episode: { number: found.episode.episodeNumber, title: found.episode.title, durationSeconds: found.episode.durationSeconds },
        stream: '/api/v1/watch/' + encodeURIComponent(found.series.slug) + '/first.mp4',
      });
      return true;
    });

    // A redirect, not a proxy: R2 answers Range requests itself, so seeking works
    // and the video bytes never pass through this box. The URL is short-lived and
    // scoped to one object, and only the first episode of an active series is
    // ever signed here - the rest of the library stays behind playback.
    app.get('/watch/:slug/first.mp4', async (ctx) => {
      const found = await firstEpisode(ctx.params.slug);
      if (!found.exists) { helpers.err(ctx.res, 404, 'NOT_FOUND', 'No series with that slug'); return true; }
      if (!found.playable) { helpers.err(ctx.res, 404, 'NOT_FOUND', 'No playable first episode'); return true; }
      const publicUrl = String(process.env.R2_PUBLIC_URL || '').replace(/\/+$/, '') + '/';
      const url = String(found.episode.videoUrl || '');
      if (!url.startsWith(publicUrl)) { helpers.err(ctx.res, 404, 'NOT_FOUND', 'No playable first episode'); return true; }
      const key = url.slice(publicUrl.length);
      const store = storageModule.getStorage('r2', process.env);
      const signed = store.presignGet(key, { expiresIn: 3600 });
      ctx.res.writeHead(302, {
        Location: signed && signed.url ? signed.url : String(signed),
        'Cache-Control': 'private, max-age=60',
        'X-Content-Type-Options': 'nosniff',
      });
      ctx.res.end();
      return true;
    });

    // ---------------------------------------------------- public activity --
    // Real numbers only, from what is already recorded. No identifier is read or
    // returned, and the whole object is cheap: three indexed counts and two
    // table counts, cached at the edge for a minute.
    app.get('/stats/public', async (ctx) => {
      const day = today();
      const one = async (sql, ...a) => { const r = await q.get(sql, ...a); return Number((r && (r.n != null ? r.n : Object.values(r)[0])) || 0); };
      const PLAYABLE = "e.videoUrl IS NOT NULL AND e.videoUrl<>''";
      const data = {
        // today's activity, each from the table that already records it
        episodesWatchedToday: await one('SELECT COUNT(*) AS n FROM watch_events WHERE eventDate=?', day),
        seriesClickedToday: await one("SELECT COALESCE(SUM(n),0) AS n FROM site_events WHERE day=? AND kind='series_click'", day),
        pageViewsToday: await one("SELECT COALESCE(SUM(n),0) AS n FROM site_events WHERE day=? AND kind='view'", day),
        signupsToday: await one('SELECT COUNT(*) AS n FROM interest_signups WHERE createdAt LIKE ?', day + '%'),

        // library, named for exactly what each one counts
        seriesTotal: await one('SELECT COUNT(*) AS n FROM series'),
        seriesActive: await one('SELECT COUNT(*) AS n FROM series WHERE isActive=1'),
        seriesWithPlayable: await one('SELECT COUNT(*) AS n FROM series s WHERE s.isActive=1 AND EXISTS (SELECT 1 FROM episodes e WHERE e.seriesId=s.id AND ' + PLAYABLE + ')'),
        seriesWithGeneratedPoster: await one("SELECT COUNT(*) AS n FROM series s WHERE s.isActive=1 AND s.posterIsGenerated=1 AND EXISTS (SELECT 1 FROM episodes e WHERE e.seriesId=s.id AND " + PLAYABLE + ')'),
        seriesOnSite: await one("SELECT COUNT(*) AS n FROM series s WHERE s.isActive=1 AND s.coverImageUrl IS NOT NULL AND s.coverImageUrl<>'' AND EXISTS (SELECT 1 FROM episodes e WHERE e.seriesId=s.id AND " + PLAYABLE + ')'),
        episodesTotal: await one('SELECT COUNT(*) AS n FROM episodes'),
        episodesPlayable: await one('SELECT COUNT(*) AS n FROM episodes e WHERE ' + PLAYABLE),
        episodesOnSite: await one("SELECT COUNT(*) AS n FROM episodes e JOIN series s ON s.id=e.seriesId WHERE s.isActive=1 AND s.coverImageUrl IS NOT NULL AND s.coverImageUrl<>'' AND " + PLAYABLE),

        updatedAt: isoNow(),
      };
      ctx.res.writeHead(200, {
        'Content-Type': 'application/json; charset=utf-8',
        'Cache-Control': 'public, max-age=60, stale-while-revalidate=120',
        'Access-Control-Allow-Origin': '*',
      });
      ctx.res.end(JSON.stringify({ data }));
      return true;
    });

    // ------------------------------------------------------------ admin -----
    admin.get('/interest.csv', async (ctx) => {
      const rows = await q.all('SELECT createdAt, kind, contact, sourcePage, lang FROM interest_signups ORDER BY createdAt ASC');
      const esc = (v) => '"' + String(v == null ? '' : v).replace(/"/g, '""') + '"';
      const lines = ['createdAt,kind,contact,sourcePage,lang'].concat(
        rows.map((r) => [esc(r.createdAt), esc(r.kind), esc(r.contact), esc(r.sourcePage), esc(r.lang)].join(',')),
      );
      ctx.res.writeHead(200, {
        'Content-Type': 'text/csv; charset=utf-8',
        'Content-Disposition': 'attachment; filename="interest-signups-' + today() + '.csv"',
        'Cache-Control': 'no-store',
      });
      ctx.res.end(lines.join('\n') + '\n');
      return true;
    });

    admin.get('/site-stats', async (ctx) => {
      const day = String(ctx.url.searchParams.get('day') || new Date(Date.now() - 86400e3).toISOString().slice(0, 10));
      const views = await q.all('SELECT page, n FROM site_events WHERE day=? AND kind=\'view\' ORDER BY n DESC LIMIT 20', day);
      const clicks = await q.all('SELECT seriesSlug, n FROM site_events WHERE day=? AND kind=\'series_click\' ORDER BY n DESC LIMIT 20', day);
      const sum = (rows) => rows.reduce((s, r) => s + Number(r.n || 0), 0);
      const signups = await q.get('SELECT COUNT(*) AS n FROM interest_signups WHERE createdAt LIKE ?', day + '%');
      helpers.ok(ctx.res, {
        day,
        pageViews: sum(views), seriesClicks: sum(clicks), signups: Number((signups && signups.n) || 0),
        topPages: views, topSeries: clicks,
      });
      return true;
    });
  },
};
