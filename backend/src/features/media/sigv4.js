'use strict';
/**
 * AWS Signature Version 4, written by hand on node:crypto (WS2).
 *
 * Why not an SDK: the project ships zero production dependencies and the whole
 * media path has to run on plain Node against Cloudflare R2 *or any other
 * S3-compatible endpoint* (MinIO, Backblaze, Wasabi, a test stand-in). SigV4 is
 * the only thing an S3 endpoint actually requires, and it is ~200 lines of
 * hashing: no SDK, nothing to keep patched, nothing that pins us to a provider.
 *
 * Two shapes are implemented, both verified against the examples AWS publishes
 * (see test/stream-media.mjs):
 *
 *   signRequest()  header-based signing (PUT / GET / HEAD / DELETE)
 *   presignUrl()   query-string signing (a URL a browser or the app uploads to)
 *
 * Both take credentials as arguments. Nothing here reads process.env and
 * nothing here logs a key, so a credential can only leak through a caller that
 * prints its own arguments.
 */
const crypto = require('node:crypto');

const ALGORITHM = 'AWS4-HMAC-SHA256';

function sha256hex(data) {
  return crypto.createHash('sha256').update(data).digest('hex');
}

function hmacSha256(key, data) {
  return crypto.createHmac('sha256', key).update(data, 'utf8').digest();
}

/**
 * RFC 3986 encoding, which is what SigV4 canonicalisation requires.
 * encodeURIComponent leaves !'()* alone; AWS does not, so encode them too.
 */
function rfc3986(value) {
  return encodeURIComponent(String(value)).replace(/[!'()*]/g, (c) =>
    '%' + c.charCodeAt(0).toString(16).toUpperCase());
}

/**
 * One segment, encoded exactly once.
 *
 * A caller may hand us a raw key ("My Poster #1.png") or a key that is already
 * percent-encoded ("My%20Poster%20%231.png"); both must canonicalise to the
 * same string, because S3 encodes the URI once and never double-encodes. So we
 * decode when the segment is valid percent-encoding and re-encode, and leave a
 * segment alone when it is not (a literal "%" in a filename makes
 * decodeURIComponent throw — that "%" is data, not an escape).
 */
function encodeSegmentOnce(seg) {
  let raw = String(seg);
  if (raw.includes('%')) {
    try { raw = decodeURIComponent(raw); } catch { /* literal percent: keep as-is */ }
  }
  return rfc3986(raw);
}

/**
 * Canonical URI: every segment encoded once, slashes kept. A raw key such as
 * "posters/My Poster #1 (final).png" becomes
 * "/bucket/posters/My%20Poster%20%231%20%28final%29.png".
 */
function canonicalUri(pathname) {
  if (!pathname) return '/';
  const segments = String(pathname).split('/');
  return segments.map((seg, i) => (i === 0 && seg === '' ? '' : encodeSegmentOnce(seg))).join('/') || '/';
}

/**
 * Split a URL without letting WHATWG URL re-encode the path. `new URL()` turns
 * a raw space into %20, which would hide whether the caller already encoded it;
 * the path is therefore taken from the string itself.
 */
function splitUrl(url) {
  const s = String(url);
  const schemeEnd = s.indexOf('://');
  if (schemeEnd < 0) throw new Error('signRequest needs an absolute URL');
  const afterScheme = s.slice(schemeEnd + 3);
  const slash = afterScheme.indexOf('/');
  const authority = slash < 0 ? afterScheme : afterScheme.slice(0, slash);
  const rest = slash < 0 ? '/' : afterScheme.slice(slash);
  const q = rest.indexOf('?');
  const pathname = q < 0 ? rest : rest.slice(0, q);
  const search = q < 0 ? '' : rest.slice(q + 1);
  const origin = s.slice(0, schemeEnd + 3) + authority;
  return { origin, host: authority, pathname: pathname || '/', search };
}

/** Canonical query string: sorted, encoded, empty values keep their '='. */
function canonicalQuery(params) {
  const pairs = [];
  for (const [k, v] of Object.entries(params || {})) {
    if (v === undefined || v === null) continue;
    pairs.push([rfc3986(k), rfc3986(v)]);
  }
  pairs.sort((a, b) => (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : a[1] < b[1] ? -1 : a[1] > b[1] ? 1 : 0));
  return pairs.map(([k, v]) => `${k}=${v}`).join('&');
}

/** Canonical headers + the signed-header list. Values are trimmed and squashed. */
function canonicalHeaders(headers) {
  const names = Object.keys(headers || {})
    .map((n) => String(n).toLowerCase())
    .sort();
  const seen = new Set();
  const lines = [];
  const signed = [];
  for (const name of names) {
    if (seen.has(name)) continue;
    seen.add(name);
    const raw = headers[name] !== undefined ? headers[name] : headers[Object.keys(headers).find((k) => k.toLowerCase() === name)];
    const value = String(raw).trim().replace(/\s+/g, ' ');
    lines.push(`${name}:${value}`);
    signed.push(name);
  }
  return { canonical: lines.join('\n') + '\n', signedHeaders: signed.join(';') };
}

function amzDate(date) {
  return date.toISOString().replace(/[-:]/g, '').replace(/\.\d{3}/, '');
}

function scopeFor(date, region, service) {
  return `${date.toISOString().slice(0, 10).replace(/-/g, '')}/${region}/${service}/aws4_request`;
}

function signingKey(secretAccessKey, dateStamp, region, service) {
  const kDate = hmacSha256('AWS4' + secretAccessKey, dateStamp);
  const kRegion = hmacSha256(kDate, region);
  const kService = hmacSha256(kRegion, service);
  return hmacSha256(kService, 'aws4_request');
}

function stringToSign(amz, scope, canonicalRequest) {
  return [ALGORITHM, amz, scope, sha256hex(canonicalRequest)].join('\n');
}

/**
 * Sign a request with headers.
 *
 * @param {object} o
 * @param {string} o.method           GET | PUT | HEAD | DELETE | POST
 * @param {string} o.url              absolute URL (query string is canonicalised from it)
 * @param {object} [o.headers]        headers to sign; `host` is added from the URL
 * @param {string} [o.payloadHash]    hex sha256 of the body, or 'UNSIGNED-PAYLOAD'
 * @param {Date}   [o.date]
 * @returns {{headers: object, authorization: string, signature: string, canonicalRequest: string, stringToSign: string, amzDate: string}}
 *          `headers` is the caller's headers plus host, x-amz-date, x-amz-content-sha256,
 *          (optional) x-amz-security-token and authorization, ready to send.
 */
function signRequest(o) {
  const {
    method, url, headers = {}, payloadHash = sha256hex(''), region = 'auto',
    service = 's3', accessKeyId, secretAccessKey, sessionToken, date = new Date(),
  } = o;
  if (!method || !url) throw new Error('signRequest needs method and url');
  if (!accessKeyId || !secretAccessKey) throw new Error('signRequest needs accessKeyId and secretAccessKey');

  const u = splitUrl(url);
  const amz = amzDate(date);
  const scope = scopeFor(date, region, service);

  const all = { ...headers };
  all.host = u.host;
  all['x-amz-date'] = amz;
  all['x-amz-content-sha256'] = payloadHash;
  if (sessionToken) all['x-amz-security-token'] = sessionToken;

  const { canonical, signedHeaders } = canonicalHeaders(all);
  const path = canonicalUri(u.pathname);
  const query = canonicalQuery(Object.fromEntries(new URLSearchParams(u.search).entries()));
  const canonicalRequest = [
    method.toUpperCase(), path, query, canonical, signedHeaders, payloadHash,
  ].join('\n');

  const sts = stringToSign(amz, scope, canonicalRequest);
  const signature = crypto.createHmac('sha256', signingKey(secretAccessKey, scope.slice(0, 8), region, service))
    .update(sts, 'utf8').digest('hex');
  const authorization = `${ALGORITHM} Credential=${accessKeyId}/${scope},SignedHeaders=${signedHeaders},Signature=${signature}`;

  // The URL exactly as canonicalised. Callers must send THIS url, so what was
  // signed and what is sent can never diverge (an ambiguous "%20" in a real
  // filename is then harmless: both sides use the same bytes).
  const signedUrl = `${u.origin}${path}${query ? '?' + query : ''}`;
  return {
    headers: { ...all, authorization },
    authorization,
    signature,
    signedUrl,
    canonicalRequest,
    stringToSign: sts,
    amzDate: amz,
  };
}

/**
 * Presign a URL (query-string authentication).
 *
 * Used for the one thing the app server must never touch: video bytes. The
 * dashboard asks for a URL, the browser PUTs straight to the bucket, and the
 * server only records the key afterwards.
 *
 * `payloadHash` defaults to UNSIGNED-PAYLOAD, which is what a browser upload
 * requires (it cannot compute the hash before sending) and what S3/R2 accept
 * for presigned PUTs.
 */
function presignUrl(o) {
  const {
    method = 'GET', url, region = 'auto', service = 's3', accessKeyId, secretAccessKey,
    sessionToken, expiresIn = 3600, date = new Date(), payloadHash = 'UNSIGNED-PAYLOAD', headers = {},
  } = o;
  if (!url) throw new Error('presignUrl needs url');
  if (!accessKeyId || !secretAccessKey) throw new Error('presignUrl needs accessKeyId and secretAccessKey');
  const seconds = Math.max(1, Math.min(604800, Math.floor(Number(expiresIn) || 3600)));

  const u = splitUrl(url);
  const amz = amzDate(date);
  const scope = scopeFor(date, region, service);
  const { signedHeaders } = canonicalHeaders({ host: u.host, ...headers });

  const params = Object.fromEntries(new URLSearchParams(u.search).entries());
  params['X-Amz-Algorithm'] = ALGORITHM;
  params['X-Amz-Credential'] = `${accessKeyId}/${scope}`;
  params['X-Amz-Date'] = amz;
  params['X-Amz-Expires'] = String(seconds);
  params['X-Amz-SignedHeaders'] = signedHeaders;
  if (sessionToken) params['X-Amz-Security-Token'] = sessionToken;

  const query = canonicalQuery(params);
  const path = canonicalUri(u.pathname);
  const canonicalRequest = [
    method.toUpperCase(), path, query, canonicalHeaders({ host: u.host, ...headers }).canonical,
    signedHeaders, payloadHash,
  ].join('\n');
  const sts = stringToSign(amz, scope, canonicalRequest);
  const signature = crypto.createHmac('sha256', signingKey(secretAccessKey, scope.slice(0, 8), region, service))
    .update(sts, 'utf8').digest('hex');

  const finalUrl = `${u.origin}${path}?${query}&X-Amz-Signature=${signature}`;
  return { url: finalUrl, signature, expiresIn: seconds, amzDate: amz, signedHeaders, canonicalRequest, stringToSign: sts };
}

module.exports = {
  ALGORITHM, sha256hex, hmacSha256, rfc3986, canonicalUri, encodeSegmentOnce, splitUrl, canonicalQuery, canonicalHeaders,
  amzDate, scopeFor, signingKey, stringToSign, signRequest, presignUrl,
};
