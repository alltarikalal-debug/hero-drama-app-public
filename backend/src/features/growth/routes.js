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
const fs = require('fs');
const path = require('path');
const { wrapDb, resolveUser } = require('../_shared/session');
const { publishSql } = require('../content/publish');
const settings = require('../../settings');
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

// ---------------------------------------------------- durable signup log --
// A lead that only exists in the database is a lead a reset can erase: on
// 2026-12-19 a smoke run rebuilt the live database and the signups in it went
// with the rest of the catalogue. Every new signup is therefore also appended
// to a CSV on disk, in the same request, before the caller is told it landed.
// A failed append never fails the signup: the row is already committed, and
// turning a real person's email away over a full disk would be worse than one
// line in the log. The contact is never echoed into the error.
//
// The path is the live tree's: /opt/herodrama/exports sits outside the docroot,
// is owned by the API user, and holds this file at 0600 - a lead list is
// addresses and phone numbers, so it is not world-readable. Pointing the
// default anywhere else would start a second file and leave the first one
// quietly no longer written while everyone believed it was.
const INTEREST_CSV = process.env.INTEREST_CSV || '/opt/herodrama/exports/interest-signups.csv';
let interestCsvWarned = false;

function csvCell(v) {
  const s = v == null ? '' : String(v);
  return /[",\r\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
}

function appendInterestCsv(row) {
  try {
    const dir = path.dirname(INTEREST_CSV);
    if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
    const header = fs.existsSync(INTEREST_CSV) ? '' : 'createdAt,id,kind,contact,sourcePage,lang\n';
    const line = [row.createdAt, row.id, row.kind, row.contact, row.sourcePage, row.lang].map(csvCell).join(',');
    // 0600 on create; an existing file keeps its own mode.
    fs.appendFileSync(INTEREST_CSV, header + line + '\n', { mode: 0o600 });
  } catch (e) {
    if (!interestCsvWarned) {
      interestCsvWarned = true;
      console.error(`interest signup log unavailable at ${INTEREST_CSV}: ${e.message} (the database row still recorded this signup)`);
    }
  }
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
      const createdAt = isoNow();
      await q.run(
        'INSERT INTO interest_signups (id,kind,contact,contactKey,sourcePage,lang,ipHash,createdAt) VALUES (?,?,?,?,?,?,?,?)',
        id, parsed.kind, parsed.contact, parsed.contactKey, source, lang, ipHash(ip), createdAt,
      );
      appendInterestCsv({ createdAt, id, kind: parsed.kind, contact: parsed.contact, sourcePage: source, lang });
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

    // ------------------------------------------- one episode, on its own --
    // GET /api/v1/watch/:slug/:n/video.mp4
    //
    // The web player's per-episode stream. On 19 December this URL served ANY
    // episode of ANY series to a caller with no session: one request per
    // episode number, and the whole catalogue was watchable from a browser with
    // no account. The owner's rule is one episode per series on the site.
    //
    // So: episode 1 is the free preview and needs no session. Every later one
    // needs a session AND that episode's unlock row - the same entitlement the
    // app honours, so a guest who spent coins in the app can still play what it
    // paid for, while a bare browser cannot walk the library. The refusal is a
    // 403 that says why, never a redirect to something that plays.
    //
    // Signing is the same one object, one hour, R2 answers Range itself, as the
    // first episode's route below.
    const signEpisode = (ep) => {
      const publicUrl = String(process.env.R2_PUBLIC_URL || '').replace(/\/+$/, '') + '/';
      const url = String(ep.videoUrl || '');
      if (!url.startsWith(publicUrl)) return null;
      const key = url.slice(publicUrl.length);
      const store = storageModule.getStorage('r2', process.env);
      const signed = store.presignGet(key, { expiresIn: 3600 });
      return signed && signed.url ? signed.url : String(signed);
    };
    const redirectToSigned = (ctx, signed) => {
      ctx.res.writeHead(302, {
        Location: signed,
        'Cache-Control': 'private, max-age=60',
        'X-Content-Type-Options': 'nosniff',
      });
      ctx.res.end();
    };
    // How many episodes the WEBSITE previews. Its own setting, deliberately not
    // the app's free tier: on 19 December free_episodes_count was 10 and 408
    // episodes carried isFree, 328 of them past episode one, so a site gate that
    // read either of those served most of the catalogue from a browser. Lowering
    // the app's number to fix the site would have moved the app's paywall, and
    // unevenly, because a flag beats a count. The site is one episode per series
    // and the app keeps its own free tier exactly as it is.
    //
    // A setting rather than a constant, so it can change from the dashboard
    // without a deploy. Values arrive as strings from the database, and a
    // nonsense value must not open the catalogue: anything that is not a
    // non-negative integer means 1.
    const webPreviewEpisodes = () => {
      const n = Number(settings.getSetting('web_preview_episodes'));
      return Number.isInteger(n) && n >= 0 ? n : 1;
    };
    app.get('/watch/:slug/:n/video.mp4', async (ctx) => {
      const slug = String(ctx.params.slug || '');
      const n = Number(ctx.params.n);
      if (!Number.isInteger(n) || n < 1) { helpers.err(ctx.res, 404, 'NOT_FOUND', 'No such episode'); return true; }
      const s = await q.get('SELECT id, slug FROM series WHERE slug=? AND isActive=1', slug);
      if (!s) { helpers.err(ctx.res, 404, 'NOT_FOUND', 'No series with that slug'); return true; }
      const ep = await q.get('SELECT id, episodeNumber, videoUrl FROM episodes WHERE seriesId=? AND episodeNumber=?', s.id, n);
      if (!ep || !ep.videoUrl) { helpers.err(ctx.res, 404, 'NOT_FOUND', 'No such episode'); return true; }
      // The site's rule, and only the site's: the preview is the first
      // web_preview_episodes episodes. ep.isFree is deliberately not consulted
      // here - it is the app's flag, set by the importer on 408 episodes.
      const free = n <= webPreviewEpisodes();
      if (!free) {
        const user = await resolveUser(ctx, db);
        const unlocked = user
          ? await q.get('SELECT 1 AS x FROM episode_unlocks WHERE userId=? AND episodeId=?', user.id, ep.id)
          : null;
        if (!user || !unlocked) {
          helpers.err(ctx.res, 403, 'EPISODE_LOCKED',
            'The first episode of every series is free. Unlock this episode in the app to watch it here.');
          return true;
        }
      }
      const signed = signEpisode(ep);
      if (!signed) { helpers.err(ctx.res, 404, 'NOT_FOUND', 'No playable episode'); return true; }
      redirectToSigned(ctx, signed);
      return true;
    });

    // GET /api/v1/watch/:slug/:n/:lang.vtt
    //
    // The preview player's subtitle track. The handler this replaces served the
    // video and the captions from one generic route, and when the video was
    // gated the captions would have gone with it: episode 1 would have played
    // with no subtitles, which is the site's whole pitch and one of the two
    // stickers on the hero.
    //
    // Same gate as the video, for the same reason: the free episode's track
    // needs no session, and anything past it needs a session and that episode's
    // unlock. The language is not a path into storage - the track is read from
    // caption_tracks for that episode, so a caller can only receive a language
    // that exists, and a track the admin has not published is never served.
    //
    // Measured on the live box before writing this, so the replacement matches
    // what it replaces: /watch/<slug>/1/en.vtt answers 200 text/vtt; charset=utf-8
    // with cache-control public, max-age=300 and x-content-type-options nosniff,
    // and a language with no track answers a JSON 404. Nothing else was served
    // by the old generic handler: poster.jpg, thumb.jpg, manifest.m3u8,
    // index.m3u8, en.srt, video.webm and en.json all answered 401 from the
    // legacy gate, i.e. they were never routes at all.
    app.get('/watch/:slug/:n/:file', async (ctx) => {
      const file = String(ctx.params.file || '');
      const m = /^([a-z]{2,3}(?:-[a-z0-9]{2,8})?)\.vtt$/i.exec(file);
      if (!m) { helpers.err(ctx.res, 404, 'NOT_FOUND', 'No such file'); return true; }
      const lang = m[1].toLowerCase();
      const n = Number(ctx.params.n);
      if (!Number.isInteger(n) || n < 1) { helpers.err(ctx.res, 404, 'NOT_FOUND', 'No such episode'); return true; }
      const s = await q.get('SELECT id, slug FROM series WHERE slug=? AND isActive=1', String(ctx.params.slug || ''));
      if (!s) { helpers.err(ctx.res, 404, 'NOT_FOUND', 'No series with that slug'); return true; }
      const ep = await q.get('SELECT id, episodeNumber FROM episodes WHERE seriesId=? AND episodeNumber=?', s.id, n);
      if (!ep) { helpers.err(ctx.res, 404, 'NOT_FOUND', 'No such episode'); return true; }
      // Same web rule as the video: the preview is the first
      // web_preview_episodes episodes, and ep.isFree is the app's flag, not ours.
      const free = n <= webPreviewEpisodes();
      if (!free) {
        const user = await resolveUser(ctx, db);
        const unlocked = user
          ? await q.get('SELECT 1 AS x FROM episode_unlocks WHERE userId=? AND episodeId=?', user.id, ep.id)
          : null;
        if (!user || !unlocked) {
          helpers.err(ctx.res, 403, 'EPISODE_LOCKED',
            'The first episode of every series is free. Unlock this episode in the app to watch it here.');
          return true;
        }
      }
      const track = settings.getSetting('captions_enabled')
        ? await q.get("SELECT vtt FROM caption_tracks WHERE episodeId=? AND lang=? AND status='ready' AND isLive=1 ORDER BY createdAt DESC LIMIT 1", ep.id, lang)
        : null;
      if (!track || !track.vtt) { helpers.err(ctx.res, 404, 'NOT_FOUND', 'No subtitle track in that language'); return true; }
      ctx.res.writeHead(200, {
        'Content-Type': 'text/vtt; charset=utf-8',
        // The preview's track may be cached by anyone; a gated one may not,
        // or a shared cache would hand the next visitor the file this one
        // unlocked.
        'Cache-Control': free ? 'public, max-age=300' : 'private, max-age=300',
        'X-Content-Type-Options': 'nosniff',
      });
      ctx.res.end(track.vtt);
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
        // "On site" means what the catalogue means by published, not isActive
        // alone: publishSql is the one definition of the rule, and a number that
        // counts something else gets quoted as the catalogue's size and is then
        // wrong by a series and forty episodes. seriesWithPlayable keeps its own
        // meaning - a series that has a playable episode, published or not.
        seriesOnSite: await one('SELECT COUNT(*) AS n FROM series s WHERE ' + publishSql('s') + ' AND s.coverImageUrl IS NOT NULL AND s.coverImageUrl<>\'\' AND EXISTS (SELECT 1 FROM episodes e WHERE e.seriesId=s.id AND ' + PLAYABLE + ')'),
        episodesTotal: await one('SELECT COUNT(*) AS n FROM episodes'),
        episodesPlayable: await one('SELECT COUNT(*) AS n FROM episodes e WHERE ' + PLAYABLE),
        episodesOnSite: await one('SELECT COUNT(*) AS n FROM episodes e JOIN series s ON s.id=e.seriesId WHERE ' + publishSql('s') + ' AND s.coverImageUrl IS NOT NULL AND s.coverImageUrl<>\'\' AND ' + PLAYABLE),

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
