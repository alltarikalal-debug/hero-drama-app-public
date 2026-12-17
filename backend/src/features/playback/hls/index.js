'use strict';
/**
 * HLS playback: the additive half of GET /episodes/:id/playback, and the
 * signed manifest/segment endpoint the player then reads.
 *
 * Contract rules this file is built around:
 *  - the existing playback response is untouched. `videoUrl`, `qualities`,
 *    `captionLanguages`, `blurSegments`, `playbackToken`, `signedVideoUrl`
 *    keep their exact shape; HLS arrives as one new optional key, `hls`.
 *  - no HLS row -> no `hls` key -> the shipped client plays the MP4 exactly as
 *    it does today. Every failure path lands here.
 *  - nothing transcodes on a request. The endpoint enqueues and returns.
 */
const path = require('node:path');
const { createSigner, rewritePlaylist } = require('./sign');
const { createJobs } = require('./jobs');
const { storageFromEnv } = require('./storage');
const { sourceKeyFor } = require('./source');

const MOUNT = '/api/v1/playback/hls';
const ADMIN_MOUNT = '/api/v1/admin/playback/hls';

function safeJson(v) { try { return JSON.parse(v); } catch { return null; } }

function createPlaybackHls({ get, all, run, dialect = require('../../../db').dialect, env = process.env, storage = null, log = console } = {}) {
  // Do not open the app database at module import. The caller may supply a DB.
  // Never infer SQLite when the application is using MySQL.
  if (dialect !== 'mysql' && dialect !== 'sqlite') {
    throw new Error("createPlaybackHls: dialect is required ('mysql' or 'sqlite')");
  }
  const resolved = storage ? { storage, configured: true, missing: [] } : storageFromEnv(env);
  const store = resolved.storage;
  // A storage provider the operator did not configure is a hard stop, not a
  // quiet downgrade: enqueue answers 503 with the missing variable names.
  const storageReady = !!store;
  const publicBase = String(env.PUBLIC_BASE_URL || '').replace(/\/+$/, '');
  const signer = createSigner({
    secret: env.PLAYBACK_SIGNING_SECRET || '',
    ttlSeconds: parseInt(env.PLAYBACK_HLS_URL_TTL_SECONDS || '1800', 10) || 1800,
    publicBase,
    mountPath: MOUNT,
  });
  // Redirect segments to storage. Proxying is an explicit local-dev/test
  // setting only, never a fallback and never permitted in production.
  const serveMode = env.HLS_SERVE_MODE === 'proxy' ? 'proxy' : 'redirect';
  if (serveMode === 'proxy' && (env.NODE_ENV === 'production' || process.env.NODE_ENV === 'production')) {
    throw new Error('HLS_SERVE_MODE=proxy is not allowed in production');
  }
  const jobs = createJobs({ all, get, run, dialect });

  /**
   * The additive field. Returns null when there is nothing to add — no signing
   * secret, no published transcode, or no usable row. Null is the answer that
   * keeps the client on the MP4.
   */
  async function payloadFor(episode, user) {
    if (!signer.enabled || !store || !episode || !user) return null;
    const row = await jobs.forEpisode(episode.id);
    if (!row) return null;
    const { exp } = signer.token(episode.id, user.id);
    const ladder = safeJson(row.ladder) || [];
    return {
      type: 'hls',
      manifestUrl: signer.urlFor('master.m3u8', { episodeId: episode.id, userId: user.id, exp }),
      expiresAt: exp,
      durationSeconds: row.durationSeconds || null,
      ladder: ladder.map((r) => ({ label: r.label, width: r.width, height: r.height, bandwidth: r.bandwidth, mode: r.mode })),
    };
  }

  /** Queue only. Never transcodes inline, whatever the file size. */
  async function enqueueEpisode(episode, { force = false } = {}) {
    if (!episode || !episode.id) throw new Error('episode is required');
    if (!storageReady) return { error: 'STORAGE_NOT_CONFIGURED', missing: resolved.missing || [] };
    const sourceUrl = episode.videoUrl;
    if (!sourceUrl || !String(sourceUrl).trim()) return { error: 'EPISODE_HAS_NO_SOURCE' };
    const sourceKey = sourceKeyFor(sourceUrl);
    const res = await jobs.enqueue({ episodeId: episode.id, sourceUrl, sourceKey, force });
    return { ...res, sourceKey };
  }

  async function status() {
    return {
      storage: { provider: store ? store.name : 'none', configured: !!resolved.configured, missing: resolved.missing || [] },
      signing: { enabled: signer.enabled, ttlSeconds: signer.ttlSeconds },
      serveMode,
      queue: {
        queued: (get("SELECT COUNT(*) c FROM transcode_jobs WHERE status='queued'") || {}).c || 0,
        running: (get("SELECT COUNT(*) c FROM transcode_jobs WHERE status='running'") || {}).c || 0,
        failed: (get("SELECT COUNT(*) c FROM transcode_jobs WHERE status='failed'") || {}).c || 0,
        published: (get('SELECT COUNT(*) c FROM episode_hls') || {}).c || 0,
      },
    };
  }

  // ------------------------------------------------------------------ serving
  const SAFE_REL = /^[A-Za-z0-9._\-\/]+$/;

  function parseServePath(pathname) {
    if (!pathname.startsWith(MOUNT + '/')) return null;
    const rest = pathname.slice(MOUNT.length + 1);
    const slash = rest.indexOf('/');
    if (slash <= 0) return null;
    const episodeId = decodeURIComponent(rest.slice(0, slash));
    const rel = rest.slice(slash + 1).split('/').map((s) => decodeURIComponent(s)).join('/');
    if (!rel || rel.includes('..') || rel.startsWith('/') || rel.includes('\\') || !SAFE_REL.test(rel)) return null;
    return { episodeId, rel };
  }

  function sendJson(res, status_, obj) {
    res.writeHead(status_, { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*', 'Cache-Control': 'no-store' });
    res.end(JSON.stringify(obj));
  }

  async function readAll(streamOrWeb) {
    const stream = typeof streamOrWeb.pipe === 'function' ? streamOrWeb : require('node:stream').Readable.fromWeb(streamOrWeb);
    const chunks = [];
    for await (const c of stream) chunks.push(c);
    return Buffer.concat(chunks);
  }

  async function handle(req, res, url) {
    const parsed = parseServePath(url.pathname);
    if (!parsed) return sendJson(res, 404, { error: { code: 'NOT_FOUND', message: 'Not found' } });
    const { episodeId, rel } = parsed;
    if (req.method !== 'GET' && req.method !== 'HEAD') return sendJson(res, 405, { error: { code: 'METHOD_NOT_ALLOWED', message: 'GET only' } });

    const userId = url.searchParams.get('u') || '';
    const exp = parseInt(url.searchParams.get('exp') || '0', 10);
    const sig = url.searchParams.get('sig') || '';
    if (!signer.verify(episodeId, userId, exp, rel, sig)) {
      // One answer for bad signature, expired token and wrong viewer alike.
      return sendJson(res, 403, { error: { code: 'INVALID_SIGNATURE', message: 'Playback URL is invalid or expired' } });
    }

    const row = await jobs.forEpisode(episodeId);
    if (!row) return sendJson(res, 404, { error: { code: 'NOT_FOUND', message: 'No HLS transcode for this episode' } });
    if (!store) return sendJson(res, 503, { error: { code: 'STORAGE_NOT_CONFIGURED', message: 'HLS storage is not configured' } });
    const key = row.prefix + rel;
    const maxAge = Math.max(1, Math.min(300, exp - Math.floor(Date.now() / 1000)));

    try {
      if (rel.endsWith('.m3u8')) {
        const obj = await store.getStream(key);
        if (!obj) return sendJson(res, 404, { error: { code: 'NOT_FOUND', message: 'Playlist missing' } });
        const text = (await readAll(obj.stream)).toString('utf8');
        const dir = path.posix.dirname(rel);
        const signed = rewritePlaylist(text, (uri) => signer.urlFor(
          path.posix.normalize(path.posix.join(dir === '.' ? '' : dir, uri)),
          { episodeId, userId, exp }
        ));
        const headers = {
          'Content-Type': 'application/vnd.apple.mpegurl',
          'Cache-Control': `private, max-age=${maxAge}`,
          'Access-Control-Allow-Origin': '*',
          'Content-Length': Buffer.byteLength(signed),
        };
        res.writeHead(200, headers);
        return res.end(req.method === 'HEAD' ? undefined : signed);
      }

      if (serveMode === 'redirect' && typeof store.presignGet === 'function') {
        const signedUrl = await store.presignGet(key, maxAge);
        if (signedUrl) {
          res.writeHead(302, { Location: signedUrl, 'Cache-Control': 'no-store', 'Access-Control-Allow-Origin': '*' });
          return res.end();
        }
      }

      if (serveMode !== 'proxy') {
        return sendJson(res, 503, { error: { code: 'HLS_REDIRECT_UNAVAILABLE', message: 'Storage cannot sign a direct segment URL' } });
      }

      const m = /^bytes=(\d*)-(\d*)$/.exec(req.headers.range || '');
      const range = m && (m[1] || m[2])
        ? { start: m[1] ? parseInt(m[1], 10) : undefined, end: m[2] ? parseInt(m[2], 10) : undefined }
        : {};
      const obj = await store.getStream(key, range);
      if (!obj) return sendJson(res, 404, { error: { code: 'NOT_FOUND', message: 'Segment missing' } });
      const headers = {
        'Content-Type': obj.contentType,
        'Cache-Control': `private, max-age=${maxAge}`,
        'Access-Control-Allow-Origin': '*',
        'Accept-Ranges': 'bytes',
      };
      let code = 200;
      if (range.start !== undefined || range.end !== undefined) {
        const start = range.start ?? 0;
        const end = range.end ?? Math.max(0, obj.size - 1);
        headers['Content-Range'] = `bytes ${start}-${end}/${obj.size}`;
        headers['Content-Length'] = String(end - start + 1);
        code = 206;
      } else if (obj.size) {
        headers['Content-Length'] = String(obj.size);
      }
      res.writeHead(code, headers);
      if (req.method === 'HEAD') return res.end();
      const stream = typeof obj.stream.pipe === 'function' ? obj.stream : require('node:stream').Readable.fromWeb(obj.stream);
      return stream.pipe(res);
    } catch (e) {
      if (log && log.error) log.error('[hls] serve failed: ' + (e && e.message));
      if (!res.headersSent) return sendJson(res, 502, { error: { code: 'STORAGE_ERROR', message: 'Could not read the media object' } });
      return res.end();
    }
  }

  // -------------------------------------------------------------------- admin
  async function adminHandle(req, res, url, body = {}) {
    const p = url.pathname;
    if (!p.startsWith(ADMIN_MOUNT)) return false;
    const rest = p.slice(ADMIN_MOUNT.length) || '/';

    if (req.method === 'GET' && rest === '/health') return sendJson(res, 200, { data: status() });

    if (req.method === 'GET' && rest === '/jobs') {
      const rows = await jobs.list({
        status: url.searchParams.get('status'),
        episodeId: url.searchParams.get('episodeId'),
        limit: parseInt(url.searchParams.get('limit') || '50', 10),
      });
      return sendJson(res, 200, { data: { jobs: rows } });
    }

    let m = /^\/episodes\/([^/]+)\/transcode$/.exec(rest);
    if (req.method === 'POST' && m) {
      const episode = get('SELECT * FROM episodes WHERE id=?', decodeURIComponent(m[1]));
      if (!episode) return sendJson(res, 404, { error: { code: 'NOT_FOUND', message: 'Episode not found' } });
      const out = enqueueEpisode(episode, { force: !!body.force });
      if (out.error === 'STORAGE_NOT_CONFIGURED') {
        return sendJson(res, 503, { error: { code: 'STORAGE_NOT_CONFIGURED', message: `HLS storage is not configured; set ${(out.missing || []).join(', ') || 'the R2 variables'} (or HLS_ALLOW_LOCAL_STORAGE=1 for local dev)` } });
      }
      if (out.error) return sendJson(res, 409, { error: { code: out.error, message: 'This episode has no source file to transcode' } });
      return sendJson(res, 200, { data: { job: out.job, created: out.created, sourceKey: out.sourceKey } });
    }

    m = /^\/episodes\/([^/]+)$/.exec(rest);
    if (req.method === 'GET' && m) {
      const episodeId = decodeURIComponent(m[1]);
      const published = await jobs.forEpisode(episodeId);
      const lastJob = (await jobs.list({ episodeId, limit: 1 }) || [])[0] || null;
      return sendJson(res, 200, {
        data: { published: published ? { ...published, ladder: safeJson(published.ladder) } : null, job: lastJob },
      });
    }

    m = /^\/jobs\/([^/]+)\/cancel$/.exec(rest);
    if (req.method === 'POST' && m) {
      const changes = await jobs.cancel(decodeURIComponent(m[1]));
      return sendJson(res, changes ? 200 : 404, changes ? { data: { canceled: true } } : { error: { code: 'NOT_FOUND', message: 'No cancellable job' } });
    }

    return sendJson(res, 404, { error: { code: 'NOT_FOUND', message: 'Not found' } });
  }

  return { payloadFor, enqueueEpisode, handle, adminHandle, status, jobs, signer, storage: store, MOUNT, ADMIN_MOUNT };
}

module.exports = { createPlaybackHls, MOUNT, ADMIN_MOUNT };
