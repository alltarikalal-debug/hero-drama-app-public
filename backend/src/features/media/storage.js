'use strict';
/**
 * Storage providers for the media library (WS2).
 *
 * Two providers, one interface, chosen from the dashboard (`media_provider`):
 *
 *   r2     any S3-compatible bucket, addressed path-style
 *          (Cloudflare R2, MinIO, Backblaze, Wasabi, a local stand-in)
 *   local  a directory on this server, served by this app
 *          (development, and the fallback when no bucket is configured)
 *
 * Every operation is a plain fetch with a hand-written SigV4 signature
 * (./sigv4.js). No SDK, no dependency.
 *
 * Credentials come from the environment and are read at call time, never
 * stored in the database and never returned by an endpoint:
 *
 *   R2_ACCOUNT_ID            account id; the endpoint is derived from it
 *   R2_ENDPOINT              full endpoint URL, overrides the derived one
 *                            (this is what makes any S3-compatible host work)
 *   R2_BUCKET                bucket name
 *   R2_ACCESS_KEY_ID         access key id
 *   R2_SECRET_ACCESS_KEY     secret access key
 *   R2_SESSION_TOKEN         optional, for temporary credentials
 *   R2_REGION                default 'auto' (R2); 'us-east-1' etc. for AWS
 *   R2_PUBLIC_URL            public bucket domain used to build media URLs
 *
 * S3_* names are accepted as fallbacks for the same values, so pointing the
 * library at MinIO or AWS is an env change and nothing else.
 *
 * MEDIA_LOCAL_DIR sets the local provider's root (default <backend>/data/media).
 */
const fs = require('node:fs');
const fsp = require('node:fs/promises');
const path = require('node:path');
const sigv4 = require('./sigv4');

const REQUEST_TIMEOUT_MS = parseInt(process.env.MEDIA_REQUEST_TIMEOUT_MS || '30000', 10);

class StorageError extends Error {
  constructor(message, { status = 0, code = 'STORAGE_ERROR', detail = '' } = {}) {
    super(message);
    this.name = 'StorageError';
    this.status = status;
    this.code = code;
    this.detail = detail;
  }
}

const trimSlash = (s) => String(s || '').replace(/\/+$/, '');

/** Encode one object key for a URL path: spaces, #, ?, %, quotes all survive. */
function encodeKey(key) {
  return String(key).split('/').map((seg) => sigv4.rfc3986(seg)).join('/');
}

/** Read the S3/R2 settings out of the environment. Values never leave this module. */
function readEnvConfig(env = process.env) {
  const pick = (...names) => {
    for (const n of names) if (env[n] !== undefined && env[n] !== '') return String(env[n]);
    return '';
  };
  const accountId = pick('R2_ACCOUNT_ID');
  const endpoint = trimSlash(pick('R2_ENDPOINT', 'S3_ENDPOINT') || (accountId ? `https://${accountId}.r2.cloudflarestorage.com` : ''));
  const bucket = pick('R2_BUCKET', 'S3_BUCKET');
  const accessKeyId = pick('R2_ACCESS_KEY_ID', 'S3_ACCESS_KEY_ID');
  const secretAccessKey = pick('R2_SECRET_ACCESS_KEY', 'S3_SECRET_ACCESS_KEY');
  const sessionToken = pick('R2_SESSION_TOKEN', 'S3_SESSION_TOKEN');
  const publicUrl = trimSlash(pick('R2_PUBLIC_URL'));
  const region = pick('R2_REGION', 'S3_REGION') || 'auto';

  const missing = [];
  if (!endpoint) missing.push('R2_ENDPOINT (or R2_ACCOUNT_ID)');
  if (!bucket) missing.push('R2_BUCKET');
  if (!accessKeyId) missing.push('R2_ACCESS_KEY_ID');
  if (!secretAccessKey) missing.push('R2_SECRET_ACCESS_KEY');

  return {
    provider: 'r2',
    endpoint,
    bucket,
    accessKeyId,
    secretAccessKey,
    sessionToken,
    publicUrl,
    region,
    configured: missing.length === 0,
    missing,
  };
}

// ---------------------------------------------------------------- S3 / R2 ---

function createS3Storage(config) {
  const { endpoint, bucket, region, accessKeyId, secretAccessKey, sessionToken } = config;

  function objectUrl(key) {
    return `${endpoint}/${encodeKey(bucket)}/${encodeKey(key)}`;
  }

  async function request(method, { key, query = '', body, headers = {}, payloadHash, allowUnsignedPayload = false } = {}) {
    if (!config.configured) {
      throw new StorageError(
        `Storage is not configured: ${config.missing.join(', ')} missing from the environment`,
        { code: 'NOT_CONFIGURED', detail: config.missing.join(', ') });
    }
    const url = key === undefined ? `${endpoint}/${encodeKey(bucket)}${query}` : objectUrl(key) + query;
    const hash = payloadHash || (body === undefined || body === null ? sigv4.sha256hex('') : sigv4.sha256hex(body));
    const signed = sigv4.signRequest({
      method, url, headers, payloadHash: allowUnsignedPayload ? 'UNSIGNED-PAYLOAD' : hash,
      region, service: 's3', accessKeyId, secretAccessKey, sessionToken,
    });
    const sendHeaders = { ...signed.headers };
    delete sendHeaders.host; // fetch sets it from the URL
    // Send the URL that was actually canonicalised, never a re-built one: a key
    // with a space, a "#" or a literal "%" must sign and travel as the same bytes.
    let res;
    try {
      res = await fetch(signed.signedUrl, {
        method, headers: sendHeaders, body: body === undefined || body === null ? undefined : body,
        signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS), redirect: 'manual',
      });
    } catch (e) {
      throw new StorageError(`Cannot reach the storage endpoint: ${e.message}`, { code: 'UNREACHABLE', detail: endpoint });
    }
    if (!res.ok) {
      let text = '';
      try { text = await res.text(); } catch { /* body already consumed or empty */ }
      throw new StorageError(`Storage returned HTTP ${res.status} for ${method} ${key === undefined ? bucket : key}`, {
        status: res.status, code: s3Code(text) || 'HTTP_' + res.status, detail: text.slice(0, 500),
      });
    }
    return res;
  }

  return {
    provider: 'r2',
    describe() {
      return {
        provider: 'r2', bucket, endpoint, endpointHost: safeHost(endpoint), region,
        publicUrl: config.publicUrl || null, configured: config.configured, missing: config.missing,
      };
    },
    objectUrl,
    /** PUT. `ifNoneMatch: '*'` is the "never overwrite silently" guard. */
    async putObject(key, body, { contentType = 'application/octet-stream', ifNoneMatch, cacheControl } = {}) {
      const headers = { 'content-type': contentType };
      if (ifNoneMatch) headers['if-none-match'] = ifNoneMatch;
      if (cacheControl) headers['cache-control'] = cacheControl;
      await request('PUT', { key, body, headers });
      return { key, bytes: Buffer.isBuffer(body) ? body.length : undefined };
    },
    /**
     * Server-side copy: the store copies the object to itself, so the bytes
     * never pass through this process. `x-amz-copy-source` is the S3 CopyObject
     * form of a PUT with no body.
     */
    async copyObject(srcKey, destKey, { cacheControl } = {}) {
      const headers = { 'x-amz-copy-source': `/${bucket}/${srcKey}` };
      if (cacheControl) headers['cache-control'] = cacheControl;
      await request('PUT', { key: destKey, headers });
      return { from: srcKey, to: destKey, serverSide: true };
    },
    async getObject(key) {
      const res = await request('GET', { key });
      const buf = Buffer.from(await res.arrayBuffer());
      return { body: buf, contentType: res.headers.get('content-type') || '', bytes: buf.length };
    },
    async headObject(key) {
      const res = await request('HEAD', { key });
      return {
        key,
        bytes: parseInt(res.headers.get('content-length') || '0', 10),
        contentType: res.headers.get('content-type') || '',
        etag: res.headers.get('etag') || '',
        lastModified: res.headers.get('last-modified') || '',
      };
    },
    async deleteObject(key) {
      await request('DELETE', { key });
      return { key, deleted: true };
    },
    async headBucket() {
      await request('HEAD', {});
      return { bucket, reachable: true };
    },
    async listObjects({ prefix = '', maxKeys = 100, token } = {}) {
      const params = new URLSearchParams({ 'list-type': '2', 'max-keys': String(Math.min(1000, Math.max(1, maxKeys))) });
      if (prefix) params.set('prefix', prefix);
      if (token) params.set('continuation-token', token);
      const res = await request('GET', { query: `?${params.toString()}` });
      const xml = await res.text();
      return { items: parseListXml(xml), nextToken: tag(xml, 'NextContinuationToken') || null };
    },
    /** A short-lived GET URL, used to answer a video request with a redirect. */
    presignGet(key, { expiresIn = 3600 } = {}) {
      if (!config.configured) {
        throw new StorageError(`Storage is not configured: ${config.missing.join(', ')} missing from the environment`, { code: 'NOT_CONFIGURED' });
      }
      const out = sigv4.presignUrl({
        method: 'GET', url: objectUrl(key), region, service: 's3', accessKeyId, secretAccessKey,
        sessionToken, expiresIn,
      });
      return { url: out.url, expiresIn: out.expiresIn };
    },
    /** A URL the browser PUTs to directly, so video bytes never touch this server. */
    presignPut(key, { expiresIn = 900, contentType } = {}) {
      if (!config.configured) {
        throw new StorageError(`Storage is not configured: ${config.missing.join(', ')} missing from the environment`, { code: 'NOT_CONFIGURED' });
      }
      const headers = contentType ? { 'content-type': contentType } : {};
      const out = sigv4.presignUrl({
        method: 'PUT', url: objectUrl(key), region, service: 's3', accessKeyId, secretAccessKey,
        sessionToken, expiresIn, headers,
      });
      return { url: out.url, method: 'PUT', expiresIn: out.expiresIn, headers };
    },
  };
}

function safeHost(url) {
  try { return new URL(url).host; } catch { return ''; }
}

/** Pull the S3 error <Code> out of an XML error body, without an XML parser. */
function s3Code(xml) {
  const m = /<Code>([^<]+)<\/Code>/.exec(String(xml || ''));
  return m ? m[1] : '';
}

function tag(xml, name) {
  const m = new RegExp(`<${name}>([\\s\\S]*?)</${name}>`).exec(String(xml || ''));
  return m ? decodeXml(m[1]) : '';
}

function decodeXml(s) {
  return String(s).replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&amp;/g, '&');
}

/** Minimal ListObjectsV2 reader: key, size, last-modified, etag. */
function parseListXml(xml) {
  const out = [];
  const re = /<Contents>([\s\S]*?)<\/Contents>/g;
  let m;
  while ((m = re.exec(String(xml || '')))) {
    out.push({
      key: tag(m[1], 'Key'),
      size: parseInt(tag(m[1], 'Size') || '0', 10),
      lastModified: tag(m[1], 'LastModified'),
      etag: tag(m[1], 'ETag').replace(/"/g, ''),
    });
  }
  return out;
}

// ------------------------------------------------------------------ local ---

function localRoot(env = process.env) {
  return env.MEDIA_LOCAL_DIR
    ? path.resolve(env.MEDIA_LOCAL_DIR)
    : path.join(__dirname, '..', '..', '..', 'data', 'media');
}

/** Reject a key that could escape the root or address something outside it. */
function safeLocalPath(root, key) {
  const rel = String(key).replace(/\\/g, '/').replace(/^\/+/, '');
  if (!rel || rel.split('/').some((seg) => seg === '..' || seg === '' || seg === '.')) {
    throw new StorageError(`Invalid object key: ${key}`, { code: 'BAD_KEY' });
  }
  const abs = path.resolve(root, rel);
  if (abs !== path.join(root, rel) || !abs.startsWith(root + path.sep)) {
    throw new StorageError(`Invalid object key: ${key}`, { code: 'BAD_KEY' });
  }
  return abs;
}

function createLocalStorage({ root = localRoot() } = {}) {
  return {
    provider: 'local',
    describe() {
      return { provider: 'local', bucket: null, endpoint: null, endpointHost: 'this server', region: null, publicUrl: null, configured: true, missing: [], root };
    },
    objectUrl(key) { return `/api/v1/media/file/${encodeKey(key)}`; },
    async putObject(key, body, { ifNoneMatch } = {}) {
      const abs = safeLocalPath(root, key);
      await fsp.mkdir(path.dirname(abs), { recursive: true });
      if (ifNoneMatch === '*') {
        try {
          await fsp.access(abs);
          throw new StorageError(`Object already exists: ${key}`, { status: 412, code: 'PRECONDITION_FAILED' });
        } catch (e) { if (e instanceof StorageError) throw e; /* missing: fine */ }
      }
      await fsp.writeFile(abs, body);
      return { key, bytes: Buffer.isBuffer(body) ? body.length : undefined };
    },
    /** A file copy on the same disk: the kernel moves the bytes, not this process. */
    async copyObject(srcKey, destKey) {
      const from = safeLocalPath(root, srcKey);
      const to = safeLocalPath(root, destKey);
      await fsp.mkdir(path.dirname(to), { recursive: true });
      await fsp.copyFile(from, to);
      return { from: srcKey, to: destKey, serverSide: true };
    },
    async getObject(key) {
      const abs = safeLocalPath(root, key);
      try { const body = await fsp.readFile(abs); return { body, bytes: body.length, contentType: '' }; }
      catch { throw new StorageError(`Object not found: ${key}`, { status: 404, code: 'NOT_FOUND' }); }
    },
    async headObject(key) {
      const abs = safeLocalPath(root, key);
      try {
        const st = await fsp.stat(abs);
        return { key, bytes: st.size, contentType: '', etag: '', lastModified: st.mtime.toISOString() };
      } catch { throw new StorageError(`Object not found: ${key}`, { status: 404, code: 'NOT_FOUND' }); }
    },
    async deleteObject(key) {
      const abs = safeLocalPath(root, key);
      try { await fsp.unlink(abs); } catch { /* already gone is a success */ }
      return { key, deleted: true };
    },
    async headBucket() { await fsp.mkdir(root, { recursive: true }); return { bucket: root, reachable: true }; },
    async listObjects({ prefix = '', maxKeys = 100 } = {}) {
      const items = [];
      async function walk(dir, rel) {
        let entries = [];
        try { entries = await fsp.readdir(dir, { withFileTypes: true }); } catch { return; }
        for (const e of entries) {
          if (items.length >= maxKeys) return;
          const nextRel = rel ? `${rel}/${e.name}` : e.name;
          if (e.isDirectory()) await walk(path.join(dir, e.name), nextRel);
          else if (!prefix || nextRel.startsWith(prefix)) {
            const st = await fsp.stat(path.join(dir, e.name));
            items.push({ key: nextRel, size: st.size, lastModified: st.mtime.toISOString(), etag: '' });
          }
        }
      }
      await walk(root, '');
      return { items, nextToken: null };
    },
    presignGet(key) {
      return { url: `/api/v1/media/file/${encodeKey(key)}`, expiresIn: 0, local: true };
    },
    presignPut(key) {
      // No presigning locally: the browser posts the file to the app, which is
      // fine on a dev machine. Callers check `provider === 'r2'` before using this.
      return { url: `/api/v1/admin/media/upload`, method: 'POST', expiresIn: 0, headers: {}, local: true };
    },
  };
}

// --------------------------------------------------------------- factory ---

/** Build the storage client for a provider name, from env (r2) or MEDIA_LOCAL_DIR (local). */
function getStorage(provider, env = process.env) {
  if (provider === 'local') return createLocalStorage({ root: localRoot(env) });
  if (provider === 'r2') return createS3Storage(readEnvConfig(env));
  throw new StorageError(`Unknown storage provider: ${provider}`, { code: 'BAD_PROVIDER' });
}

/**
 * Health check that actually talks to the bucket.
 *
 * It never reports ok on the strength of env variables being present: it signs
 * a real request, writes a probe object, reads it back byte for byte, and
 * deletes it. Each step is reported separately so a failure names the step that
 * broke instead of a generic "unhealthy".
 */
async function healthCheck(provider, env = process.env) {
  const started = Date.now();
  const checks = [];
  const record = (name, ok, extra = {}) => { checks.push({ name, ok, ...extra }); return ok; };

  if (provider === 'local') {
    const storage = createLocalStorage({ root: localRoot(env) });
    let ok = false;
    try {
      await storage.headBucket();
      const key = `_health/probe-${Date.now()}.txt`;
      const payload = Buffer.from('hero-drama media health probe');
      await storage.putObject(key, payload, { contentType: 'text/plain', ifNoneMatch: '*' });
      const back = await storage.getObject(key);
      ok = back.body.equals(payload);
      await storage.deleteObject(key);
      record('write+read+delete', ok, { detail: ok ? '' : 'probe bytes did not match' });
    } catch (e) {
      record('write+read+delete', false, { detail: e.message, code: e.code || 'ERROR' });
    }
    return {
      ok, provider, checkedAt: new Date().toISOString(), durationMs: Date.now() - started,
      storage: storage.describe(), checks,
      message: ok ? 'Local media directory is writable and readable' : 'Local media directory check failed',
    };
  }

  const config = readEnvConfig(env);
  const describe = {
    provider: 'r2', bucket: config.bucket || null, endpoint: config.endpoint || null,
    endpointHost: safeHost(config.endpoint), region: config.region,
    publicUrl: config.publicUrl || null, configured: config.configured, missing: config.missing,
  };
  if (!config.configured) {
    record('credentials', false, { detail: `Missing from the environment: ${config.missing.join(', ')}`, code: 'NOT_CONFIGURED' });
    return {
      ok: false, provider, checkedAt: new Date().toISOString(), durationMs: Date.now() - started,
      storage: describe, checks,
      message: `R2 is selected but not configured. Set ${config.missing.join(', ')} in the server environment, then run the check again.`,
    };
  }

  const storage = createS3Storage(config);
  let bucketOk = false;
  try {
    await storage.headBucket();
    bucketOk = record('bucket reachable (HEAD)', true, { status: 200 });
  } catch (e) {
    record('bucket reachable (HEAD)', false, { status: e.status, code: e.code, detail: e.detail || e.message });
  }

  let roundTripOk = false;
  if (bucketOk) {
    const key = `_health/probe-${Date.now()}.txt`;
    const payload = Buffer.from(`hero-drama media health probe ${new Date().toISOString()}`);
    let wrote = false;
    try {
      await storage.putObject(key, payload, { contentType: 'text/plain', ifNoneMatch: '*' });
      wrote = record('probe write (PUT)', true);
    } catch (e) {
      record('probe write (PUT)', false, { status: e.status, code: e.code, detail: e.detail || e.message });
    }
    if (wrote) {
      try {
        const back = await storage.getObject(key);
        roundTripOk = back.body.equals(payload);
        record('probe read back (GET)', roundTripOk, { detail: roundTripOk ? '' : 'bytes did not match what was written' });
      } catch (e) {
        record('probe read back (GET)', false, { status: e.status, code: e.code, detail: e.detail || e.message });
      }
      try {
        await storage.deleteObject(key);
        record('probe cleanup (DELETE)', true);
      } catch (e) {
        record('probe cleanup (DELETE)', false, { status: e.status, code: e.code, detail: e.detail || e.message });
      }
    }
  }
  if (config.configured && !config.publicUrl) {
    record('public URL configured (R2_PUBLIC_URL)', false, {
      code: 'NO_PUBLIC_URL',
      detail: 'Uploads will work, but mediaUrl() cannot build a browser-reachable URL until R2_PUBLIC_URL or a CDN base URL is set',
    });
  }

  const ok = bucketOk && roundTripOk;
  return {
    ok, provider, checkedAt: new Date().toISOString(), durationMs: Date.now() - started,
    storage: describe, checks,
    message: ok
      ? `R2 bucket "${config.bucket}" accepted a signed write and read it back`
      : `R2 check failed at: ${checks.filter((c) => !c.ok).map((c) => c.name).join(', ')}`,
  };
}

module.exports = {
  StorageError, readEnvConfig, createS3Storage, createLocalStorage, getStorage, healthCheck,
  encodeKey, localRoot, safeLocalPath, parseListXml,
};
