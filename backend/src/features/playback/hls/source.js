'use strict';
/**
 * Where the bytes come from, and the only place the source is ever read.
 *
 * The pipeline never writes to, moves, or deletes the source object: it reads
 * it (a local file, a URL, or an object in the bucket) into a scratch copy for
 * ffmpeg and leaves the original exactly where it was. If a transcode fails,
 * that original is still there and playback still serves it.
 *
 * The scratch copy is also where the content hash comes from. The hash names
 * the output prefix, so re-running a transcode of the same bytes is idempotent
 * and a changed source can never overwrite a playlist a player is using.
 */
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');

function sha256File(filePath) {
  return new Promise((resolve, reject) => {
    const h = crypto.createHash('sha256');
    const s = fs.createReadStream(filePath);
    s.on('data', (d) => h.update(d));
    s.on('end', () => resolve(h.digest('hex')));
    s.on('error', reject);
  });
}

/** Turn whatever the episode row stores into an object key we can reason about. */
function sourceKeyFor(sourceUrl, { mediaRoot = '' } = {}) {
  if (!sourceUrl) return null;
  const raw = String(sourceUrl);
  if (raw.startsWith('r2://') || raw.startsWith('s3://')) return raw.replace(/^[a-z0-9]+:\/\/[^/]+\//i, '');
  if (raw.startsWith('/')) return raw.replace(/^\/+/, '');
  try {
    const u = new URL(raw);
    return decodeURIComponent(u.pathname).replace(/^\/+/, '');
  } catch {
    return raw.replace(/^\.\//, '');
  }
  // mediaRoot is unused for keys; kept for callers that resolve local paths.
}

/**
 * @returns {Promise<{localPath, sourceKey, sha256, bytes, cleanup}>}
 */
async function materializeSource({ sourceUrl, workDir, storage = null, mediaRoot = '', fetchImpl = fetch, timeoutMs = 0 }) {
  fs.mkdirSync(workDir, { recursive: true });
  const sourceKey = sourceKeyFor(sourceUrl, { mediaRoot });
  if (!sourceKey) throw new Error('episode has no source to transcode');

  // A path-style source ('/media/ep1.mp4') lives under the served public dir,
  // keeping its own path: public/media/ep1.mp4. HLS_MEDIA_ROOT points at
  // `public`, not at `public/media`.
  const localCandidate = sourceUrl.startsWith('/')
    ? path.join(mediaRoot || path.join(__dirname, '..', '..', '..', '..', 'public'), sourceKey)
    : null;
  if (localCandidate && fs.existsSync(localCandidate) && fs.statSync(localCandidate).isFile()) {
    const sha256 = await sha256File(localCandidate);
    return { localPath: localCandidate, sourceKey, sha256, bytes: fs.statSync(localCandidate).size, cleanup: async () => {} };
  }

  const dest = path.join(workDir, 'source' + (path.extname(sourceKey) || '.mp4'));
  if (/^https?:\/\//i.test(String(sourceUrl))) {
    const res = await fetchImpl(sourceUrl, { signal: timeoutMs ? AbortSignal.timeout(timeoutMs) : undefined });
    if (!res.ok) throw new Error(`source download failed: HTTP ${res.status}`);
    await new Promise((resolve, reject) => {
      const out = fs.createWriteStream(dest);
      res.body.pipeTo(new WritableStream({
        write(chunk) { return new Promise((r) => out.write(chunk, r)); },
        close() { return new Promise((r) => out.end(r)); },
        abort(e) { out.destroy(); reject(e); },
      })).then(resolve, reject);
    });
  } else if (storage) {
    const obj = await storage.getStream(sourceKey);
    if (!obj) throw new Error(`source object not found in storage: ${sourceKey}`);
    await new Promise((resolve, reject) => {
      const out = fs.createWriteStream(dest);
      const input = typeof obj.stream.pipe === 'function' ? obj.stream : require('node:stream').Readable.fromWeb(obj.stream);
      input.pipe(out).on('finish', resolve).on('error', reject);
    });
  } else {
    throw new Error(`cannot read source: ${sourceKey}`);
  }
  const sha256 = await sha256File(dest);
  const bytes = fs.statSync(dest).size;
  if (!bytes) throw new Error('source came back empty');
  return { localPath: dest, sourceKey, sha256, bytes, cleanup: async () => { try { fs.rmSync(dest, { force: true }); } catch { /* ignore */ } } };
}

/**
 * Output prefix for one source version. Same rules as the media library — the
 * original's own directory and base name — plus the content hash so a changed
 * source never collides with an existing manifest:
 *   media/episodes/wolf/ep01.mp4  ->  media/episodes/wolf/ep01.4f2a9c1b.hls/
 */
function outputPrefixFor(sourceKey, sha256, planHash = '') {
  const dir = path.posix.dirname(sourceKey);
  const base = path.posix.basename(sourceKey).replace(/\.[^.]+$/, '');
  const hash = String(sha256 || '').slice(0, 8) || 'nohash';
  const plan = planHash ? '-' + String(planHash).slice(0, 8) : '';
  return `${dir === '.' ? '' : dir + '/'}${base}.${hash}${plan}.hls/`;
}

module.exports = { materializeSource, sourceKeyFor, outputPrefixFor, sha256File };
