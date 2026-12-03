/**
 * HERO DRAMA backend — Cloudflare Workers entry point.
 *
 * The Node build (backend/src/server.js) is an http.createServer process with a
 * synchronous SQLite file. This file keeps the same routes, auth, economy and
 * settings code and replaces only the edges:
 *
 *   node:http server  ->  Worker fetch handler + a small Node-style req/res
 *                         adapter, so routes.handle(req, res, url, body) is
 *                         called exactly as before
 *   node:sqlite file  ->  a single Durable Object with SQLite storage, which
 *                         (unlike D1) has a synchronous SQL API and real
 *                         transactions, so src/routes.js is unchanged
 *   fs static files   ->  Workers assets for the admin panel / posters
 *   /thumbs/<file>    ->  blobs table inside the same Durable Object
 *
 * Everything user-facing is identical to the Node build.
 */
import routes from './routes.js';
import db from './db.js';
import ratelimit from './ratelimit.js';
import captions from './captions.js';
import seedModule from './seed.js';
import settingsModule from './settings.js';
import migrations from './schema.generated.js';
import crypto from 'node:crypto';

const { handle, adminHandle, err, runScheduledPush } = routes;
const { setStorage, all, get, run } = db;
const { seed } = seedModule;

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'Authorization, Content-Type, X-Platform, X-Locale, X-App-Version, X-Device-Id, X-Admin-Token',
  'Access-Control-Allow-Methods': 'GET,POST,PATCH,DELETE,OPTIONS',
};

// Environment names the Node code reads from process.env. Cloudflare puts vars
// and secrets on `env`; nodejs_compat exposes most of them on process.env too,
// but we copy explicitly so behaviour never depends on that detail.
const ENV_KEYS = [
  'JWT_SECRET', 'ADMIN_TOKEN', 'FIREBASE_PROJECT_ID', 'FIREBASE_AUTH_DEV', 'AUTH_DEV_MODE', 'FIREBASE_JWKS_URL',
  'PLAYBACK_SIGNING_SECRET', 'PLAYBACK_URL_TTL_SECONDS', 'PUBLIC_BASE_URL', 'TZ',
  'WELCOME_COIN_BONUS', 'EPISODE_UNLOCK_COIN_COST', 'AD_DAILY_CAP', 'AD_REWARD_AMOUNT',
  'RATE_LIMIT_AUTH_MAX', 'RATE_LIMIT_AUTH_WINDOW_MS', 'RATE_LIMIT_API_MAX', 'RATE_LIMIT_API_WINDOW_MS',
  'ONESIGNAL_APP_ID', 'ONESIGNAL_API_KEY', 'OPENAI_API_KEY', 'DEEPL_API_KEY', 'GOOGLE_TRANSLATE_API_KEY',
];

function applyEnv(env) {
  for (const k of ENV_KEYS) {
    if (env && env[k] !== undefined && env[k] !== null && typeof env[k] === 'string') {
      try { process.env[k] = env[k]; } catch { /* read-only env in some runtimes */ }
    }
  }
}

function splitStatements(sql) {
  return sql
    .split('\n')
    .filter((line) => !/^\s*--/.test(line))
    .join('\n')
    .split(';')
    .map((s) => s.trim())
    .filter(Boolean);
}

function applyMigrations(storage) {
  storage.sql.exec('CREATE TABLE IF NOT EXISTS _migrations(name TEXT PRIMARY KEY, appliedAt TEXT NOT NULL)');
  const done = new Set(storage.sql.exec('SELECT name FROM _migrations').toArray().map((r) => r.name));
  for (const m of migrations) {
    if (done.has(m.name)) continue;
    for (const stmt of splitStatements(m.sql)) {
      try {
        storage.sql.exec(stmt);
      } catch (e) {
        // 0002 is the set of columns the Node build added with try/catch ALTERs;
        // a fresh schema may already carry some of them. Same semantics here.
        if (/^ALTER TABLE/i.test(stmt) && /duplicate column name/i.test(String((e && e.message) || e))) continue;
        throw e;
      }
    }
    storage.sql.exec('INSERT INTO _migrations(name,appliedAt) VALUES(?,?)', m.name, new Date().toISOString());
  }
}

/** Deterministic referral codes for rows created before the column existed. */
function backfillReferralCodes() {
  const rows = all('SELECT id FROM users WHERE referralCode IS NULL');
  if (!rows.length) return;
  for (const r of rows) {
    const code = 'HD' + crypto.createHash('sha256').update(String(r.id)).digest('hex').slice(0, 10).toUpperCase();
    run('UPDATE users SET referralCode=? WHERE id=?', code, r.id);
  }
}

/** Node-style req/res over a Fetch Request, so routes.js runs unmodified. */
function makePair(request, url, bodyText, ip) {
  const headers = {};
  request.headers.forEach((v, k) => { headers[k.toLowerCase()] = v; });
  const req = {
    method: request.method,
    url: url.pathname + url.search,
    headers,
    socket: { remoteAddress: ip },
    rawBody: bodyText || '',
  };
  const res = {
    status: 200,
    headers: {},
    body: null,
    headersSent: false,
    writeHead(status, hdrs) {
      this.status = status;
      if (hdrs) for (const [k, v] of Object.entries(hdrs)) this.headers[k] = v;
      this.headersSent = true;
      return this;
    },
    end(body) {
      if (body !== undefined && body !== null) {
        this.body = typeof body === 'string' ? body : (body instanceof Uint8Array ? body : String(body));
      }
      this.headersSent = true;
    },
  };
  return { req, res };
}

function jsonResponse(obj, status = 200, extra = {}) {
  return new Response(JSON.stringify(obj), { status, headers: { 'Content-Type': 'application/json', ...CORS, ...extra } });
}

export class ApiObject {
  constructor(ctx, env) {
    this.ctx = ctx;
    this.env = env;
    ctx.blockConcurrencyWhile(async () => {
      applyEnv(env);
      setStorage(ctx.storage);
      applyMigrations(ctx.storage);
      settingsModule.ensureSettings();
      backfillReferralCodes();
      try { seed(); } catch (e) { console.error('[seed] failed', e && e.message); }
      try { captions.recoverOnStartup(); } catch (e) { console.error('[captions] recovery failed', e && e.message); }
      await ctx.storage.setAlarm(Date.now() + 60_000);
    });
  }

  async alarm() {
    try { await runScheduledPush(); } catch (e) { console.error('[push] scheduled run failed', e && e.message); }
    await this.ctx.storage.setAlarm(Date.now() + 60_000);
  }

  async fetch(request) {
    const url = new URL(request.url);

    if (url.pathname.startsWith('/thumbs/')) {
      const name = decodeURIComponent(url.pathname.slice('/thumbs/'.length));
      const row = get('SELECT name, mime, bytes FROM blobs WHERE name=?', name);
      if (!row) return new Response('Not found', { status: 404, headers: { 'Content-Type': 'text/plain' } });
      return new Response(row.bytes, { status: 200, headers: { 'Content-Type': row.mime, 'Cache-Control': 'public, max-age=31536000, immutable', ...CORS } });
    }

    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });

    const ip = request.headers.get('cf-connecting-ip') || '0.0.0.0';
    let bodyText = '';
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      bodyText = await request.text();
      if (bodyText.length > 5e6) return jsonResponse({ error: { code: 'PAYLOAD_TOO_LARGE', message: 'Request body too large' } }, 413);
    }

    const { req, res } = makePair(request, url, bodyText, ip);

    try {
      const limiter = ratelimit.limiterFor(req, url.pathname);
      if (limiter) {
        const verdict = limiter.check(ip);
        if (!verdict.allowed) {
          return jsonResponse({ error: { code: 'RATE_LIMITED', message: 'Too many requests — please slow down and try again later' } }, 429, { 'Retry-After': String(verdict.retryAfterSec) });
        }
      }

      let body = {};
      if (bodyText) {
        try {
          const parsed = JSON.parse(bodyText);
          body = parsed && typeof parsed === 'object' ? parsed : {};
        } catch {
          return jsonResponse({ error: { code: 'BAD_JSON', message: 'Request body is not valid JSON' } }, 400);
        }
      }

      if (url.pathname.startsWith('/api/v1/admin/')) await adminHandle(req, res, url, body);
      else await handle(req, res, url, body);
    } catch (e) {
      console.error('[api]', e && e.stack ? e.stack : e);
      if (!res.headersSent) {
        if (e && e.httpStatus) err(res, e.httpStatus, e.code || 'ERROR', e.message);
        else if (e instanceof URIError) err(res, 400, 'BAD_PATH', 'Malformed URL path');
        else err(res, 500, 'INTERNAL', 'Internal server error');
      }
    }

    const headers = { ...res.headers };
    if (!headers['Access-Control-Allow-Origin']) headers['Access-Control-Allow-Origin'] = '*';
    return new Response(res.body === null ? null : res.body, { status: res.status, headers });
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === '/' || url.pathname === '/health') {
      return jsonResponse({ ok: true, service: 'hero-drama-backend', version: '1.0.0', runtime: 'cloudflare-workers' });
    }
    if (url.pathname.startsWith('/api/') || url.pathname.startsWith('/thumbs/')) {
      const id = env.API.idFromName('main');
      return env.API.get(id).fetch(request);
    }
    if (env.ASSETS) return env.ASSETS.fetch(request);
    return jsonResponse({ error: { code: 'NOT_FOUND', message: 'Not found' } }, 404);
  },
};
