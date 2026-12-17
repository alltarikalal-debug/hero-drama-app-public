'use strict';
/**
 * Object storage for HLS output. Two providers behind one interface:
 *
 *   local — a directory on disk (dev, tests, and a single-box deployment)
 *   r2    — any S3-compatible endpoint, signed with our own SigV4 (sigv4.js)
 *
 * Interface (all async):
 *   putFile(key, filePath, {contentType, cacheControl})  -> {key, bytes, created}
 *   getStream(key, {start,end})                          -> {stream, size, contentType}
 *   head(key)                                            -> {size, contentType} | null
 *   presignGet(key, ttlSeconds)                          -> url (r2 only)
 *
 * Rules encoded here, not at the call sites:
 *   - PUT never overwrites an existing object (If-None-Match: *). A re-run of a
 *     transcode must not silently replace bytes a player may already be
 *     fetching; the pipeline picks a content-addressed prefix instead.
 *   - nothing in this module deletes anything. The source file is never a
 *     target of a write in the first place.
 */
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const { signRequest, presignUrl, sha256hex, EMPTY_SHA256 } = require('./sigv4');

const MIME = {
  '.m3u8': 'application/vnd.apple.mpegurl',
  '.m4s': 'video/mp4',
  '.mp4': 'video/mp4',
  '.ts': 'video/mp2t',
  '.json': 'application/json',
};

function contentTypeFor(key) {
  return MIME[path.extname(key).toLowerCase()] || 'application/octet-stream';
}

// ---------------------------------------------------------------- local disk
class LocalStorage {
  constructor({ root }) {
    this.root = path.resolve(root);
    this.name = 'local';
    fs.mkdirSync(this.root, { recursive: true });
  }
  _p(key) {
    const full = path.resolve(this.root, key);
    if (!full.startsWith(this.root + path.sep)) throw new Error('storage key escapes root: ' + key);
    return full;
  }
  async putFile(key, filePath, opts = {}) {
    const dest = this._p(key);
    fs.mkdirSync(path.dirname(dest), { recursive: true });
    if (fs.existsSync(dest)) return { key, bytes: fs.statSync(dest).size, created: false };
    // Copy then rename so a reader never sees a half-written object.
    const tmp = dest + '.tmp-' + crypto.randomUUID();
    fs.copyFileSync(filePath, tmp);
    fs.renameSync(tmp, dest);
    return { key, bytes: fs.statSync(dest).size, created: true };
  }
  async getStream(key, range = {}) {
    const full = this._p(key);
    if (!fs.existsSync(full)) return null;
    const size = fs.statSync(full).size;
    const start = Number.isInteger(range.start) ? Math.max(0, range.start) : 0;
    const end = Number.isInteger(range.end) ? Math.min(size - 1, range.end) : size - 1;
    return { stream: fs.createReadStream(full, { start, end }), size, contentType: contentTypeFor(key) };
  }
  async head(key) {
    const full = this._p(key);
    if (!fs.existsSync(full)) return null;
    const st = fs.statSync(full);
    return { size: st.size, contentType: contentTypeFor(key) };
  }
  async presignGet() {
    return null; // local bytes are served by the app; there is nothing to sign
  }
}

// ------------------------------------------------------------ S3 / R2 (SigV4)
class S3Storage {
  constructor({ endpoint, bucket, accessKeyId, secretAccessKey, region = 'auto', publicBase = '', fetchImpl = fetch, now = () => new Date() }) {
    this.name = 'r2';
    this.endpoint = String(endpoint).replace(/\/+$/, '');
    this.bucket = bucket;
    this.accessKeyId = accessKeyId;
    this.secretAccessKey = secretAccessKey;
    this.region = region;
    this.publicBase = String(publicBase || '').replace(/\/+$/, '');
    this.fetch = fetchImpl;
    this.now = now;
  }
  _url(key) {
    // Path-style addressing: works on R2, MinIO, Ceph and friends without
    // per-bucket DNS. Bucket names are DNS-safe, keys are path-encoded by sigv4.
    return `${this.endpoint}/${encodeURIComponent(this.bucket)}/${key.split('/').map(encodeURIComponent).join('/')}`;
  }
  async putFile(key, filePath, opts = {}) {
    const body = fs.readFileSync(filePath);
    const payloadHash = sha256hex(body);
    const headers = {
      'content-type': opts.contentType || contentTypeFor(key),
      'cache-control': opts.cacheControl || 'public, max-age=31536000, immutable',
      'if-none-match': '*', // never overwrite an object that already exists
    };
    const signed = signRequest({ method: 'PUT', url: this._url(key), headers, payloadHash, accessKeyId: this.accessKeyId, secretAccessKey: this.secretAccessKey, region: this.region, now: this.now() });
    // content-length is required and must not be signed by us.
    delete signed.host;
    const res = await this.fetch(this._url(key), { method: 'PUT', headers: { ...signed, 'content-length': String(body.length) }, body });
    if (res.status === 412 || res.status === 409) return { key, bytes: body.length, created: false };
    if (!res.ok) throw new Error(`PUT ${key} failed: HTTP ${res.status} ${(await res.text()).slice(0, 300)}`);
    return { key, bytes: body.length, created: true };
  }
  async getStream(key, range = {}) {
    const headers = {};
    if (Number.isInteger(range.start) || Number.isInteger(range.end)) {
      headers.range = `bytes=${range.start ?? 0}-${range.end ?? ''}`;
    }
    const signed = signRequest({ method: 'GET', url: this._url(key), headers, payloadHash: EMPTY_SHA256, accessKeyId: this.accessKeyId, secretAccessKey: this.secretAccessKey, region: this.region, now: this.now() });
    delete signed.host;
    const res = await this.fetch(this._url(key), { method: 'GET', headers: signed });
    if (res.status === 404) return null;
    if (!res.ok) throw new Error(`GET ${key} failed: HTTP ${res.status}`);
    const len = res.headers.get('content-length');
    return { stream: res.body, size: len ? parseInt(len, 10) : 0, contentType: res.headers.get('content-type') || contentTypeFor(key) };
  }
  async head(key) {
    const signed = signRequest({ method: 'HEAD', url: this._url(key), headers: {}, payloadHash: EMPTY_SHA256, accessKeyId: this.accessKeyId, secretAccessKey: this.secretAccessKey, region: this.region, now: this.now() });
    delete signed.host;
    const res = await this.fetch(this._url(key), { method: 'HEAD', headers: signed });
    if (res.status === 404) return null;
    if (!res.ok) throw new Error(`HEAD ${key} failed: HTTP ${res.status}`);
    return { size: parseInt(res.headers.get('content-length') || '0', 10), contentType: res.headers.get('content-type') || contentTypeFor(key) };
  }
  async presignGet(key, ttlSeconds = 300) {
    return presignUrl({ url: this._url(key), expiresIn: ttlSeconds, accessKeyId: this.accessKeyId, secretAccessKey: this.secretAccessKey, region: this.region, now: this.now() });
  }
}

/**
 * Provider selection from the environment.
 *
 * Env names follow the media library's documented set. The `S3_*` aliases are
 * accepted so the same code runs against a local S3 stand-in in tests. If any
 * required value is missing we fall back to local disk — and the health check
 * says so out loud instead of pretending R2 is configured.
 */
function storageFromEnv(env = process.env) {
  const pick = (...names) => names.map((n) => env[n]).find((v) => v !== undefined && v !== '');
  const endpoint = pick('R2_ENDPOINT', 'S3_ENDPOINT');
  const bucket = pick('R2_BUCKET', 'S3_BUCKET');
  const accessKeyId = pick('R2_ACCESS_KEY_ID', 'S3_ACCESS_KEY_ID');
  const secretAccessKey = pick('R2_SECRET_ACCESS_KEY', 'S3_SECRET_ACCESS_KEY');
  const region = pick('R2_REGION', 'S3_REGION') || 'auto';
  const missing = [];
  if (!endpoint) missing.push('R2_ENDPOINT');
  if (!bucket) missing.push('R2_BUCKET');
  if (!accessKeyId) missing.push('R2_ACCESS_KEY_ID');
  if (!secretAccessKey) missing.push('R2_SECRET_ACCESS_KEY');
  if (missing.length) {
    // No bucket configured. Local disk is a DEV convenience, never a silent
    // production fallback: unless it is asked for explicitly, this reports
    // "not configured" and the enqueue path refuses with 503. Playback keeps
    // serving the original MP4, which is an honest answer; writing HLS to the
    // app server's disk and calling it published would not be.
    const allowLocal = env.HLS_ALLOW_LOCAL_STORAGE === '1';
    return {
      storage: allowLocal ? new LocalStorage({ root: pick('HLS_STORAGE_DIR') || path.join(__dirname, '..', '..', '..', '..', 'data', 'hls') }) : null,
      configured: false,
      missing,
      allowLocal,
    };
  }
  return { storage: new S3Storage({ endpoint, bucket, accessKeyId, secretAccessKey, region, publicBase: pick('R2_PUBLIC_BASE_URL') || '' }), configured: true, missing: [] };
}

module.exports = { LocalStorage, S3Storage, storageFromEnv, contentTypeFor };
