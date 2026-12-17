'use strict';
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const { seed } = require('./seed');
const { handle, adminHandle, err } = require('./routes');
const ratelimit = require('./ratelimit');
const captions = require('./captions');
// Fail fast in production on the well-known dev secrets; warn loudly otherwise.
for (const [name, dflt] of [['JWT_SECRET', 'dev-only-change-me-jwt-secret'], ['ADMIN_TOKEN', 'dev-admin-token-change-me']]) {
  if (!process.env[name] || process.env[name] === dflt) {
    if (process.env.NODE_ENV === 'production') { console.error(`FATAL: ${name} is unset or the dev default — refusing to start in production.`); process.exit(1); }
    console.warn(`WARNING: ${name} is unset or the dev default — fine for local dev, NEVER for production.`);
  }
}
// Nuclear audit: AUTH_DEV_MODE accepts ANY non-empty string as a Firebase ID token
// (auth.js:57), which makes every user impersonable, and with no
// REVENUECAT_WEBHOOK_SECRET it also lets an unsigned webhook apply a purchase. auth.js
// says it "must never ship", so production now refuses to start with it on, the same
// way it refuses the two dev secrets above. Dev keeps the warning it already prints.
if (process.env.AUTH_DEV_MODE === '1' || process.env.FIREBASE_AUTH_DEV === '1') {
  if (process.env.NODE_ENV === 'production') {
    console.error('FATAL: AUTH_DEV_MODE is on — any token is accepted as any user and unsigned webhooks apply. Refusing to start in production.');
    process.exit(1);
  }
  console.warn('WARNING: AUTH_DEV_MODE is on — any non-empty token is accepted as a login. Fine for local dev, NEVER for production.');
}
// Dashboard preview sign-in (POST /auth/preview) issues a real session for a seeded demo user
// so the dashboard can host the app in a phone frame, where Firebase has no web app. It is a
// development affordance: off unless PREVIEW_AUTH_ENABLED is set, and loud here because a
// server that has it has a sign-in path that needs no credential at all.
if (/^(1|true|yes)$/i.test(String(process.env.PREVIEW_AUTH_ENABLED || ''))) {
  console.warn('WARNING: PREVIEW_AUTH_ENABLED is on — POST /auth/preview signs in the seeded demo user (user-preview-demo) with an ordinary session. Dashboard preview only.');
}
// Nuclear audit: with PLAYBACK_SIGNING_SECRET unset the server hands out the plain
// videoUrl and no playbackToken (routes.js:1570), so unless a CDN independently enforces
// exp+sig, playback is open to anyone holding the URL. Production must have the secret;
// dev keeps working without it so the harnesses and the offline bundle stay simple.
if (!process.env.PLAYBACK_SIGNING_SECRET) {
  if (process.env.NODE_ENV === 'production') { console.error('FATAL: PLAYBACK_SIGNING_SECRET is unset — signed playback URLs would be disabled and media would be open. Refusing to start in production.'); process.exit(1); }
  console.warn('WARNING: PLAYBACK_SIGNING_SECRET is unset — playback URLs are unsigned. Fine for local dev, NEVER for production.');
}
// Nuclear audit: a production start with a short custom secret is the same hole as a
// dev default — 'admin' or 'abc123' is guessed, not cracked. Lengths are floors, not
// guarantees: JWT_SECRET signs every session, ADMIN_TOKEN is the whole /admin surface.
// Dev only warns, so the test harnesses keep booting with their short test values.
for (const [name, min] of [['JWT_SECRET', 32], ['ADMIN_TOKEN', 16]]) {
  const v = process.env[name] || '';
  if (v.length && v.length < min) {
    if (process.env.NODE_ENV === 'production') { console.error(`FATAL: ${name} is ${v.length} characters — needs at least ${min} in production.`); process.exit(1); }
    console.warn(`WARNING: ${name} is ${v.length} characters — needs at least ${min} in production.`);
  }
}
// Boot order matters now that the database is a network service:
//   1. reach MySQL (fail fast with a clear message, not a 500 on first request)
//   2. apply pending migrations
//   3. load the settings cache
//   4. seed a fresh database
//   5. resume caption jobs that were mid-flight when the process last stopped
async function bootDatabase() {
  const db = require('./db');
  await db.assertReachable();
  const { runMigrations } = require('./migrate');
  await runMigrations(db);
  await require('./settings').load();
  await require('./seed').seed();
  if (typeof require('./captions').recoverOnStartup === 'function') await require('./captions').recoverOnStartup();
}
// No caption recovery: there is no generation job any more, only uploaded files.
const ADMIN_DIR = path.join(__dirname, '..', 'public', 'admin');
const { posterFile } = require('./paths');
const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.png': 'image/png', '.svg': 'image/svg+xml', '.ttf': 'font/ttf', '.webp': 'image/webp', '.jpg': 'image/jpeg', '.wasm': 'application/wasm', '.otf': 'font/otf', '.woff2': 'font/woff2', '.mjs': 'text/javascript', '.txt': 'text/plain' };
function readBody(req) {
  return new Promise((resolve, reject) => {
    let data = ''; let settled = false;
    const fail = (status, code, message) => { if (!settled) { settled = true; reject(Object.assign(new Error(message), { httpStatus: status, code })); } };
    // Once over the cap, stop accumulating (memory stays bounded at ~5MB)
    // but do NOT destroy the socket: the 413 must actually reach the client,
    // and destroying it first turned the response into a connection reset.
    req.on('data', (c) => { if (settled) return; data += c; if (data.length > 5e6) fail(413, 'PAYLOAD_TOO_LARGE', 'Request body too large'); });
    req.on('end', () => {
      if (settled) return; settled = true;
      // The raw body is kept on the request: the RevenueCat webhook verifies
      // an HMAC over the exact bytes received (routes.js /webhooks/revenuecat).
      req.rawBody = data;
      if (!data) return resolve({});
      try {
        const parsed = JSON.parse(data);
        // A JSON `null`/number/string body is not an object: handlers access
        // body.xxx and would throw a 500 (security audit IN1). Normalize to {}.
        resolve(parsed && typeof parsed === 'object' ? parsed : {});
      } catch { reject(Object.assign(new Error('Request body is not valid JSON'), { httpStatus: 400, code: 'BAD_JSON' })); }
    });
    req.on('error', () => { if (!settled) { settled = true; resolve({}); } });
  });
}
const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://localhost');
  try {
    if (req.method === 'OPTIONS') { res.writeHead(204, { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': '*', 'Access-Control-Allow-Methods': '*' }); return res.end(); }
    // WS-WEB: '/' is the public website now, not a health endpoint. A client that
    // asks for JSON (Accept: application/json) still gets the old health object, so
    // anything monitoring this server by hitting the root keeps working, and /health
    // is unchanged for everyone else.
    const wantsJson = /application\/json/i.test(String(req.headers.accept || ''));
    if (url.pathname === '/health' || (url.pathname === '/' && wantsJson)) {
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ ok: true, service: 'hero-drama-backend', version: '1.0.0' }));
    }
    if (url.pathname.startsWith('/media/')) {
      if (process.env.NODE_ENV === 'production') {
        res.writeHead(404, { 'Content-Type': 'text/plain' });
        return res.end('Not found');
      }
      const file = path.join(__dirname, '..', 'public', 'media', path.basename(decodeURIComponent(url.pathname)));
      if (!/\.(mp4|webm|m3u8|ts|vtt)$/i.test(file) || !fs.existsSync(file)) { res.writeHead(404, { 'Content-Type': 'text/plain' }); return res.end('Not found'); }
      const size = fs.statSync(file).size;
      const type = /\.mp4$/i.test(file) ? 'video/mp4' : /\.webm$/i.test(file) ? 'video/webm' : /\.m3u8$/i.test(file) ? 'application/vnd.apple.mpegurl' : /\.vtt$/i.test(file) ? 'text/vtt' : 'video/mp2t';
      const base = { 'Content-Type': type, 'Accept-Ranges': 'bytes', 'Cache-Control': 'public, max-age=86400', 'Access-Control-Allow-Origin': '*' };
      const m = /^bytes=(\d*)-(\d*)$/.exec(req.headers.range || '');
      if (m && (m[1] || m[2])) {
        let start = m[1] ? parseInt(m[1], 10) : size - parseInt(m[2], 10);
        let end = m[1] && m[2] ? parseInt(m[2], 10) : size - 1;
        if (start < 0) start = 0; if (end >= size) end = size - 1;
        if (start > end) { res.writeHead(416, { 'Content-Range': 'bytes */' + size }); return res.end(); }
        res.writeHead(206, { ...base, 'Content-Range': `bytes ${start}-${end}/${size}`, 'Content-Length': end - start + 1 });
        return fs.createReadStream(file, { start, end }).pipe(res);
      }
      res.writeHead(200, { ...base, 'Content-Length': size });
      return fs.createReadStream(file).pipe(res);
    }
    if (url.pathname.startsWith('/thumbs/')) {
      const dir = require('./paths').THUMBS_DIR;
      const file = path.join(dir, path.basename(decodeURIComponent(url.pathname)));
      if (!/\.(jpe?g|png|webp)$/i.test(file) || !fs.existsSync(file)) { res.writeHead(404, { 'Content-Type': 'text/plain' }); return res.end('Not found'); }
      res.writeHead(200, { 'Content-Type': MIME[path.extname(file)] || 'image/jpeg', 'Cache-Control': 'public, max-age=31536000, immutable', 'Access-Control-Allow-Origin': '*' });
      return fs.createReadStream(file).pipe(res);
    }
    if (url.pathname.startsWith('/posters/')) {
      const file = posterFile(url.pathname.slice('/posters/'.length));
      if (!file || !fs.existsSync(file)) { res.writeHead(404, { 'Content-Type': 'text/plain' }); return res.end('Not found'); }
      res.writeHead(200, { 'Content-Type': MIME[path.extname(file)] || 'image/jpeg', 'Cache-Control': 'public, max-age=86400', 'Access-Control-Allow-Origin': '*' });
      return fs.createReadStream(file).pipe(res);
    }
    // WS0: the admin shell asks which screens exist instead of listing them in
    // one giant index.html. Adding a screen = adding files, never editing a
    // shared file.
    if (url.pathname === '/admin/_screens.json') {
      const list = (dir, re) => {
        const abs = path.join(ADMIN_DIR, dir);
        try { return fs.readdirSync(abs).filter((f) => re.test(f)).sort().map((f) => dir + '/' + f); }
        catch { return []; }
      };
      res.writeHead(200, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
      return res.end(JSON.stringify({
        fragments: list('screens', /\.html$/),
        scripts: list('js', /^\d{3}-.*\.js$/),
        styles: list('css', /\.css$/),
      }));
    }
    if (url.pathname === '/admin' || url.pathname.startsWith('/admin/')) {
      const rel = (url.pathname === '/admin' || url.pathname === '/admin/') ? 'index.html' : decodeURIComponent(url.pathname.slice('/admin/'.length));
      const file = path.join(ADMIN_DIR, rel);
      if (!file.startsWith(ADMIN_DIR + path.sep) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
        res.writeHead(404, { 'Content-Type': 'text/plain' }); return res.end('Not found');
      }
      res.writeHead(200, { 'Content-Type': MIME[path.extname(file)] || 'application/octet-stream' });
      return fs.createReadStream(file).pipe(res);
    }
    // WS-WEB: the public website. Server-rendered pages (home, library, series,
    // CMS pages, sitemap, robots, /site assets) live outside the API surface, so
    // they are offered every path no handler above claimed. The module returns
    // false for anything it does not own, and the 404 below still answers those.
    if (!url.pathname.startsWith('/api/')) {
      if (await require('./web').handle(req, res, url)) return;
    }
    if (url.pathname.startsWith('/api/v1/')) {
      // Rate limiting (src/ratelimit.js): stricter bucket for POST /auth/*,
      // general bucket for the rest of the API. 429 + Retry-After on block.
      const limiter = ratelimit.limiterFor(req, url.pathname);
      if (limiter) {
        const verdict = limiter.check(req.socket.remoteAddress || 'unknown');
        if (!verdict.allowed) {
          res.writeHead(429, { 'Content-Type': 'application/json', 'Retry-After': String(verdict.retryAfterSec), 'Access-Control-Allow-Origin': '*' });
          return res.end(JSON.stringify({ error: { code: 'RATE_LIMITED', message: 'Too many requests — please slow down and try again later' } }));
        }
      }
    }
    if (url.pathname.startsWith('/api/v1/admin/')) { const body = await readBody(req); return await adminHandle(req, res, url, body); }
    if (url.pathname.startsWith('/api/v1/')) { const body = await readBody(req); return await handle(req, res, url, body); }
    res.writeHead(404, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ error: { code: 'NOT_FOUND', message: 'Not found' } }));
  } catch (e) {
    console.error(e);
    if (!res.headersSent) {
      if (e && e.httpStatus) err(res, e.httpStatus, e.code || 'ERROR', e.message);
      // Malformed percent-encoding (e.g. /series/%E0%A4%A) throws URIError
      // from decodeURIComponent — a client error, not a 500 (audit IN5).
      else if (e instanceof URIError) err(res, 400, 'BAD_PATH', 'Malformed URL path');
      // Nuclear audit D-A4c: a write that violates a UNIQUE index is a conflict
      // with data that already exists, and a value the column cannot store is a
      // client mistake. Both used to arrive as 500 INTERNAL, which tells the
      // dashboard the server broke when the operator only needs to pick another
      // slug. The column is named so the message says which field collided.
      else if (e && e.code === 'ERR_SQLITE_ERROR' && /UNIQUE constraint failed/i.test(e.message || '')) {
        const hit = /UNIQUE constraint failed: ([\w.]+)/.exec(e.message || '');
        err(res, 409, 'CONFLICT', `${hit ? hit[1].replace(/_/g, ' ') : 'That value'} already exists`);
      }
      else if (e && e.code === 'ERR_SQLITE_ERROR' && /cannot be bound|datatype mismatch|NOT NULL constraint/i.test(e.message || '')) err(res, 400, 'VALIDATION', 'A field has a value its column cannot store');
      else err(res, 500, 'INTERNAL', 'Internal server error'); // details stay in the server log, never leak to clients
    }
  }
});
const PORT = parseInt(process.env.PORT || '8080', 10);
// The bind address. Default 0.0.0.0 keeps every existing install exactly as it
// was; a box that shares the machine with other applications, or that sits
// behind nginx, can set HOST=127.0.0.1 and be unreachable from the network even
// if a firewall rule is missing. The process should not need the firewall to be
// the only thing keeping it private. (Kept from PR #46: this file came back from
// the website archive cut before that change, and the hand-merge restores it.)
const HOST = process.env.HOST || '0.0.0.0';
setInterval(() => { try { require('./routes').runScheduledPush().catch(() => {}); } catch { /* ignore */ } }, 30000).unref();
bootDatabase().then(() => {
  server.listen(PORT, HOST, () => console.log(`HERO DRAMA backend listening on http://${HOST}:${PORT} (firebase dev: ${process.env.FIREBASE_AUTH_DEV || '0'})`));
}).catch((e) => {
  console.error('FATAL: database boot failed: ' + e.message);
  process.exit(1);
});
