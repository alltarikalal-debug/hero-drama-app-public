'use strict';
/**
 * AWS Signature Version 4 for S3-compatible endpoints (Cloudflare R2 included),
 * written on node:crypto only. No SDK, no dependency — the same constraint the
 * media library works under.
 *
 * Two shapes the HLS pipeline needs:
 *   signRequest()  — header-signed requests (PUT an object, HEAD an object)
 *   presignUrl()   — query-string-signed GET, to hand the player bytes straight
 *                    from the bucket instead of through the app server
 *
 * Correctness is checked in test/stream-playback-hls.mjs against the published
 * AWS SigV4 example vector, not only against our own verifier.
 */
const crypto = require('node:crypto');

const sha256hex = (data) => crypto.createHash('sha256').update(data).digest('hex');
const hmac = (key, data) => crypto.createHmac('sha256', key).update(data).digest();

// RFC 3986: encodeURIComponent leaves !'()* unescaped; SigV4 wants them escaped.
function uriEncode(s) {
  return encodeURIComponent(String(s)).replace(/[!'()*]/g, (c) => '%' + c.charCodeAt(0).toString(16).toUpperCase());
}
// Keys are encoded segment by segment so '/' stays a path separator.
const encodeKeyPath = (p) => String(p).split('/').map(uriEncode).join('/');

function amzDate(now) {
  return now.toISOString().replace(/[:-]|\.\d{3}/g, ''); // 20261217T114000Z
}

function signingKey(secret, dateStamp, region, service) {
  const kDate = hmac('AWS4' + secret, dateStamp);
  const kRegion = hmac(kDate, region);
  const kService = hmac(kRegion, service);
  return hmac(kService, 'aws4_request');
}

function canonicalQueryString(pairs) {
  return pairs
    .map(([k, v]) => [uriEncode(k), uriEncode(v)])
    .sort((a, b) => (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : a[1] < b[1] ? -1 : a[1] > b[1] ? 1 : 0))
    .map(([k, v]) => k + '=' + v)
    .join('&');
}

/**
 * Header-signed request. `url` is the full target URL; `payloadHash` is the
 * hex SHA-256 of the body (EMPTY_SHA256 when there is none).
 * Returns the headers to send (host included — do not override it).
 */
function signRequest({ method, url, headers = {}, payloadHash, accessKeyId, secretAccessKey, region = 'auto', service = 's3', now = new Date() }) {
  const u = new URL(url);
  const stamp = amzDate(now);
  const dateStamp = stamp.slice(0, 8);
  const signed = { host: u.host, 'x-amz-content-sha256': payloadHash, 'x-amz-date': stamp };
  // Caller-supplied x-amz-* headers must be signed too; everything else
  // (content-type, cache-control) stays unsigned — S3 accepts both, and a
  // minimal signed set is one less way to get a signature mismatch.
  for (const [k, v] of Object.entries(headers)) {
    const key = k.toLowerCase();
    if (key.startsWith('x-amz-')) signed[key] = String(v).trim();
  }
  const names = Object.keys(signed).sort();
  const canonicalHeaders = names.map((n) => `${n}:${signed[n].replace(/\s+/g, ' ')}\n`).join('');
  const signedHeaders = names.join(';');
  const canonicalRequest = [
    method.toUpperCase(),
    encodeKeyPath(u.pathname || '/'),
    canonicalQueryString([...u.searchParams.entries()]),
    canonicalHeaders,
    signedHeaders,
    payloadHash,
  ].join('\n');
  const scope = `${dateStamp}/${region}/${service}/aws4_request`;
  const stringToSign = ['AWS4-HMAC-SHA256', stamp, scope, sha256hex(canonicalRequest)].join('\n');
  const signature = hmac(signingKey(secretAccessKey, dateStamp, region, service), stringToSign).toString('hex');
  return {
    ...headers,
    host: u.host,
    'x-amz-content-sha256': payloadHash,
    'x-amz-date': stamp,
    authorization: `AWS4-HMAC-SHA256 Credential=${accessKeyId}/${scope}, SignedHeaders=${signedHeaders}, Signature=${signature}`,
  };
}

/**
 * Query-string-signed GET URL (an S3 presigned URL).
 * `expiresIn` is in seconds (S3 caps it at 604800).
 */
function presignUrl({ url, expiresIn = 300, accessKeyId, secretAccessKey, region = 'auto', service = 's3', now = new Date() }) {
  const u = new URL(url);
  const stamp = amzDate(now);
  const dateStamp = stamp.slice(0, 8);
  const params = {
    'X-Amz-Algorithm': 'AWS4-HMAC-SHA256',
    'X-Amz-Credential': `${accessKeyId}/${dateStamp}/${region}/${service}/aws4_request`,
    'X-Amz-Date': stamp,
    'X-Amz-Expires': String(Math.max(1, Math.min(604800, Math.floor(expiresIn)))),
    'X-Amz-SignedHeaders': 'host',
  };
  const pairs = [...u.searchParams.entries(), ...Object.entries(params)];
  const canonicalQuery = canonicalQueryString(pairs);
  const canonicalRequest = ['GET', encodeKeyPath(u.pathname || '/'), canonicalQuery, `host:${u.host}\n`, 'host', 'UNSIGNED-PAYLOAD'].join('\n');
  const scope = `${dateStamp}/${region}/${service}/aws4_request`;
  const stringToSign = ['AWS4-HMAC-SHA256', stamp, scope, sha256hex(canonicalRequest)].join('\n');
  const signature = hmac(signingKey(secretAccessKey, dateStamp, region, service), stringToSign).toString('hex');
  return `${u.origin}${u.pathname}?${canonicalQuery}&X-Amz-Signature=${signature}`;
}

const EMPTY_SHA256 = sha256hex('');

module.exports = { signRequest, presignUrl, sha256hex, EMPTY_SHA256, amzDate, encodeKeyPath, canonicalQueryString, signingKey, uriEncode };
