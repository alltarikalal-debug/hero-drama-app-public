'use strict';
/**
 * A local S3-compatible stand-in for testing the storage adapter (WS2, tests only).
 *
 * It is not a mock of our own code: it is a small HTTP server that speaks the
 * S3 REST subset the adapter uses and **verifies the SigV4 signature of every
 * request** the same way a bucket does. That is what makes the test worth
 * running without credentials: a wrong canonical URI, a missing signed header,
 * a dropped query parameter or a bad signing key all fail here as HTTP 403,
 * exactly as they would against R2.
 *
 * Supported: HEAD bucket, PUT/GET/HEAD/DELETE object, ListObjectsV2,
 * If-None-Match: *, and presigned (query-string) authentication.
 *
 * Test-only. It is never required by the server.
 */
const http = require('node:http');
const crypto = require('node:crypto');
const sigv4 = require('../sigv4');

const XML_HEAD = '<?xml version="1.0" encoding="UTF-8"?>\n';

function xmlError(res, status, code, message) {
  res.writeHead(status, { 'Content-Type': 'application/xml' });
  res.end(`${XML_HEAD}<Error><Code>${code}</Code><Message>${message}</Message></Error>`);
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => resolve(Buffer.concat(chunks)));
    req.on('error', reject);
  });
}

/** Rebuild the canonical request from what actually arrived, and compare. */
function verifySignature({ method, rawPath, rawQuery, headers, payloadHash, credentials, region, service }) {
  const auth = headers.authorization || '';
  const queryParams = new URLSearchParams(rawQuery);

  let signedHeaders;
  let providedSig;
  let scope;
  let credential;

  if (auth.startsWith('AWS4-HMAC-SHA256 ')) {
    const parts = Object.fromEntries(auth.slice('AWS4-HMAC-SHA256 '.length).split(',').map((p) => {
      const i = p.indexOf('=');
      return [p.slice(0, i), p.slice(i + 1)];
    }));
    signedHeaders = parts.SignedHeaders || '';
    providedSig = parts.Signature || '';
    credential = parts.Credential || '';
    scope = credential.split('/').slice(1).join('/');
  } else if (queryParams.get('X-Amz-Signature')) {
    signedHeaders = queryParams.get('X-Amz-SignedHeaders') || '';
    providedSig = queryParams.get('X-Amz-Signature');
    credential = queryParams.get('X-Amz-Credential') || '';
    scope = credential.split('/').slice(1).join('/');
    payloadHash = 'UNSIGNED-PAYLOAD';
  } else {
    return { ok: false, code: 'AccessDenied', message: 'Request is not signed' };
  }

  const accessKeyId = credential.split('/')[0];
  if (accessKeyId !== credentials.accessKeyId) return { ok: false, code: 'InvalidAccessKeyId', message: 'Unknown access key' };

  // The canonical query string excludes the signature itself.
  const canonicalParams = {};
  for (const [k, v] of queryParams.entries()) if (k !== 'X-Amz-Signature') canonicalParams[k] = v;

  const canonicalHeaderLines = [];
  for (const name of signedHeaders.split(';')) {
    if (!name) continue;
    const value = name === 'host' ? headers.host : headers[name];
    canonicalHeaderLines.push(`${name}:${String(value === undefined ? '' : value).trim().replace(/\s+/g, ' ')}`);
  }
  const canonicalRequest = [
    method.toUpperCase(),
    rawPath,
    sigv4.canonicalQuery(canonicalParams),
    canonicalHeaderLines.join('\n') + '\n',
    signedHeaders,
    payloadHash,
  ].join('\n');

  const sts = [sigv4.ALGORITHM, headers['x-amz-date'] || queryParams.get('X-Amz-Date'), scope,
    crypto.createHash('sha256').update(canonicalRequest).digest('hex')].join('\n');
  const dateStamp = scope.split('/')[0];
  const sigRegion = scope.split('/')[1];
  const sigService = scope.split('/')[2];
  const key = sigv4.signingKey(credentials.secretAccessKey, dateStamp, sigRegion, sigService);
  const expected = crypto.createHmac('sha256', key).update(sts).digest('hex');
  if (expected !== providedSig) {
    return { ok: false, code: 'SignatureDoesNotMatch', message: 'Signature mismatch', canonicalRequest };
  }
  return { ok: true, canonicalRequest };
}

/**
 * Start the stand-in.
 * @returns {Promise<{url:string, port:number, close:Function, objects:Map, requests:Array}>}
 */
function startS3StandIn({ bucket = 'test-bucket', accessKeyId = 'TESTKEY', secretAccessKey = 'TESTSECRET',
  region = 'auto', service = 's3' } = {}) {
  const credentials = { accessKeyId, secretAccessKey };
  const objects = new Map(); // key -> {body, contentType, etag, lastModified}
  const requests = [];

  const server = http.createServer(async (req, res) => {
    const rawUrl = req.url || '/';
    const qIndex = rawUrl.indexOf('?');
    const rawPath = qIndex < 0 ? rawUrl : rawUrl.slice(0, qIndex);
    const rawQuery = qIndex < 0 ? '' : rawUrl.slice(qIndex + 1);
    const body = await readBody(req);
    const headers = req.headers;
    const payloadHash = headers['x-amz-content-sha256'] || (body.length ? sigv4.sha256hex(body) : sigv4.sha256hex(''));

    const decodedPath = rawPath.split('/').map((s, i) => {
      if (i === 0) return s;
      try { return decodeURIComponent(s); } catch { return s; }
    }).join('/');

    requests.push({ method: req.method, path: decodedPath, rawPath, headers });

    const verify = verifySignature({ method: req.method, rawPath, rawQuery, headers, payloadHash, credentials, region, service });
    if (!verify.ok) {
      requests[requests.length - 1].rejected = verify.code;
      return xmlError(res, verify.code === 'InvalidAccessKeyId' ? 403 : 403, verify.code, verify.message);
    }

    const segments = decodedPath.split('/').filter((s, i) => i > 0 || s !== '');
    const bucketName = segments[0];
    const key = segments.slice(1).join('/');
    if (bucketName !== bucket) return xmlError(res, 404, 'NoSuchBucket', 'The specified bucket does not exist');

    if (!key) {
      if (req.method === 'HEAD') { res.writeHead(200, { 'x-amz-bucket-region': region }); return res.end(); }
      if (req.method === 'GET' && new URLSearchParams(rawQuery).get('list-type') === '2') {
        const params = new URLSearchParams(rawQuery);
        const prefix = params.get('prefix') || '';
        const maxKeys = Math.min(1000, parseInt(params.get('max-keys') || '1000', 10));
        const matching = [...objects.entries()].filter(([k]) => k.startsWith(prefix)).sort(([a], [b]) => (a < b ? -1 : 1));
        const items = matching.slice(0, maxKeys);
        const contents = items.map(([k, o]) => `<Contents><Key>${k.replace(/&/g, '&amp;').replace(/</g, '&lt;')}</Key>` +
          `<LastModified>${o.lastModified}</LastModified><ETag>&quot;${o.etag}&quot;</ETag><Size>${o.body.length}</Size>` +
          '<StorageClass>STANDARD</StorageClass></Contents>').join('');
        res.writeHead(200, { 'Content-Type': 'application/xml' });
        return res.end(`${XML_HEAD}<ListBucketResult><Name>${bucket}</Name><Prefix>${prefix}</Prefix>` +
          `<KeyCount>${items.length}</KeyCount><MaxKeys>${maxKeys}</MaxKeys><IsTruncated>false</IsTruncated>${contents}</ListBucketResult>`);
      }
      return xmlError(res, 405, 'MethodNotAllowed', 'Unsupported bucket operation');
    }

    if (req.method === 'PUT') {
      // CopyObject: a PUT with no body and an x-amz-copy-source header. The store
      // copies the object to itself, which is what makes a move server-side.
      const copySource = headers['x-amz-copy-source'];
      if (copySource) {
        const srcPath = decodeURIComponent(String(copySource).replace(/^\//, ''));
        const srcKey = srcPath.split('/').slice(1).join('/');
        const src = objects.get(srcKey);
        if (!src) return xmlError(res, 404, 'NoSuchKey', 'The specified key does not exist');
        objects.set(key, { ...src, lastModified: new Date().toISOString() });
        res.writeHead(200, { 'content-type': 'application/xml' });
        return res.end(`${XML_HEAD}<CopyObjectResult><ETag>"${src.etag}"</ETag></CopyObjectResult>`);
      }
      if (headers['if-none-match'] === '*' && objects.has(key)) {
        return xmlError(res, 412, 'PreconditionFailed', 'At least one of the pre-conditions you specified did not hold');
      }
      const etag = crypto.createHash('md5').update(body).digest('hex');
      objects.set(key, {
        body, contentType: headers['content-type'] || 'application/octet-stream', etag,
        lastModified: new Date().toISOString(),
      });
      res.writeHead(200, { ETag: `"${etag}"` });
      return res.end();
    }
    if (req.method === 'GET' || req.method === 'HEAD') {
      const o = objects.get(key);
      if (!o) return xmlError(res, 404, 'NoSuchKey', 'The specified key does not exist');
      const out = { 'Content-Type': o.contentType, 'Content-Length': String(o.body.length), ETag: `"${o.etag}"`, 'Last-Modified': o.lastModified };
      res.writeHead(200, out);
      return res.end(req.method === 'HEAD' ? undefined : o.body);
    }
    if (req.method === 'DELETE') {
      objects.delete(key);
      res.writeHead(204);
      return res.end();
    }
    return xmlError(res, 405, 'MethodNotAllowed', 'Unsupported object operation');
  });

  return new Promise((resolve, reject) => {
    server.on('error', reject);
    server.listen(0, '127.0.0.1', () => {
      const port = server.address().port;
      resolve({
        url: `http://127.0.0.1:${port}`,
        port,
        objects,
        requests,
        credentials,
        // closeAllConnections: a keep-alive fetch connection would otherwise
        // hold the callback open forever and the test process would hang.
        close: () => new Promise((r) => {
          if (typeof server.closeAllConnections === 'function') server.closeAllConnections();
          server.close(() => r());
        }),
      });
    });
  });
}

module.exports = { startS3StandIn };
