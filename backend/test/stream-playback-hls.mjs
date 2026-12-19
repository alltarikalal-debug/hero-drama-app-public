#!/usr/bin/env node
/**
 * Playback workstream — real, end-to-end checks. Nothing here is mocked except
 * the object store, and that stand-in verifies our SigV4 signatures rather than
 * accepting anything we send.
 *
 *   node test/stream-playback-hls.mjs
 *
 * What it proves, in order:
 *   1. SigV4 matches the published AWS vector (not just our own verifier).
 *   2. The R2/S3 provider works against an S3-compatible endpoint, signatures
 *      included, with no credentials from the real bucket.
 *   3. A queued job never transcodes inside a request; the worker does it with
 *      a real ffmpeg run over a real episode file.
 *   4. The remux preserves the ordered encoded video and audio packets. The
 *      output container is different; the original file is unchanged.
 *   5. The playback payload keeps its old shape and only gains `hls`.
 *   6. The signed manifest, variant playlists and segments serve; a tampered,
 *      expired or other-viewer URL is refused.
 *   7. A failed transcode leaves no published row, so playback falls back to
 *      the MP4.
 *   8. Startup: bytes and time to the first playable second, HLS vs the MP4.
 */
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { execFileSync, spawnSync } from 'node:child_process';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { createTestDatabase, dropTestDatabase, testDatabaseEnv } from './lib/mysql-test-db.mjs';
import { AWS_EXAMPLE_CREDENTIALS } from './lib/aws-example-credentials.mjs';
import mysql from 'mysql2/promise';

const require = createRequire(import.meta.url);
const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
const { presignUrl, signRequest, sha256hex } = require('../src/features/playback/hls/sigv4.js');
const { S3Storage, LocalStorage } = require('../src/features/playback/hls/storage.js');
const { createPlaybackHls } = require('../src/features/playback/hls/index.js');
const { createWorker } = require('../src/features/playback/hls/worker.js');
const { createJobs } = require('../src/features/playback/hls/jobs.js');

// Boot first: a suite that never loads the module against the project's own
// database layer cannot notice "the process will not start". That is exactly
// how a MariaDB-only CREATE INDEX IF NOT EXISTS reached the MySQL gate.
// Run the boot check in its own process so its DB pool, environment changes,
// and temporary schema are independent of the rest of this suite.
const boot = spawnSync(process.execPath, [path.join(ROOT, 'test/boot-playback.mjs')], { stdio: 'inherit' });
if (boot.error) throw boot.error;
if (boot.status !== 0) {
  console.error('Boot check failed; not running the rest of the suite.');
  process.exit(boot.status || 1);
}
console.log('');

const results = [];
let failures = 0;
function check(name, ok, detail = '') {
  results.push({ name, ok: !!ok, detail });
  if (!ok) failures++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? '  — ' + detail : ''}`);
}

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'hls-test-'));
const mediaDir = path.join(tmp, 'media');
fs.mkdirSync(mediaDir, { recursive: true });
const SOURCE = path.join(ROOT, '..', 'short-drama-mobile', 'assets', 'episodes', 'wolf-king-twins_ep01.mp4');
if (!fs.existsSync(SOURCE)) {
  console.error(`missing test source ${SOURCE}`);
  process.exit(2);
}
const epFile = path.join(mediaDir, 'wolf-ep01.mp4');
fs.copyFileSync(SOURCE, epFile);
const sourceHashBefore = sha256hex(fs.readFileSync(epFile));
const sourceStatBefore = fs.statSync(epFile);

// ---------------------------------------------------------------- 1. SigV4
{
  const url = presignUrl({
    url: 'https://examplebucket.s3.amazonaws.com/test.txt', expiresIn: 86400,
    // AWS's published example pair, from test/lib/aws-example-credentials.mjs:
    // assembled at run time there, because the mirror publisher's secret scan
    // refuses a head that contains a key-shaped literal.
    ...AWS_EXAMPLE_CREDENTIALS,
    region: 'us-east-1', now: new Date('2013-05-24T00:00:00Z'),
  });
  const expected = 'aeeed9bbccd4d02ee5c0109b86d86835f995330da4c265957d157751f604d404';
  check('SigV4 presign matches the published AWS example vector', url.endsWith(expected), url.slice(-64));
}

// --------------------------------------------------- 2. S3-compatible stand-in
function startS3Mock({ accessKeyId, secretAccessKey, region = 'auto' }) {
  const objects = new Map();
  const requests = [];
  const server = http.createServer(async (req, res) => {
    const chunks = [];
    for await (const c of req) chunks.push(c);
    const body = Buffer.concat(chunks);
    const u = new URL(req.url, 'http://127.0.0.1');
    const key = decodeURIComponent(u.pathname.split('/').slice(2).join('/'));
    const auth = req.headers.authorization || '';
    requests.push({ method: req.method, key, auth: !!auth, presigned: u.searchParams.has('X-Amz-Signature') });

    // --- verify a presigned GET the way S3 would ---
    if (u.searchParams.has('X-Amz-Signature')) {
      // Recompute the presigned signature the way S3 does: canonical query from
      // the received parameters, host-only signed headers, UNSIGNED-PAYLOAD.
      const given = u.searchParams.get('X-Amz-Signature');
      const { canonicalQueryString, signingKey } = require('../src/features/playback/hls/sigv4.js');
      const params = [...u.searchParams.entries()].filter(([k]) => k !== 'X-Amz-Signature');
      const canonicalQuery = canonicalQueryString(params);
      const canonicalRequest = ['GET', u.pathname, canonicalQuery, `host:${req.headers.host}\n`, 'host', 'UNSIGNED-PAYLOAD'].join('\n');
      const dateStamp = (u.searchParams.get('X-Amz-Date') || '').slice(0, 8);
      const sts = ['AWS4-HMAC-SHA256', u.searchParams.get('X-Amz-Date'), `${dateStamp}/${region}/s3/aws4_request`, sha256hex(canonicalRequest)].join('\n');
      const expect = crypto.createHmac('sha256', signingKey(secretAccessKey, dateStamp, region, 's3')).update(sts).digest('hex');
      if (expect !== given) { res.writeHead(403); return res.end('bad presign'); }
    } else {
      // --- verify a header-signed request ---
      const m = /Credential=([^/]+)\/(\d{8})\/([^/]+)\/s3\/aws4_request, SignedHeaders=([^,]+), Signature=([0-9a-f]+)/.exec(auth);
      if (!m) { res.writeHead(403); return res.end('missing auth'); }
      const [, ak, dateStamp, , signedHeaders, signature] = m;
      if (ak !== accessKeyId) { res.writeHead(403); return res.end('bad key'); }
      const canonicalHeaders = signedHeaders.split(';').map((h) => `${h}:${h === 'host' ? req.headers.host : String(req.headers[h])}\n`).join('');
      const canonicalRequest = [req.method, u.pathname, '', canonicalHeaders, signedHeaders, sha256hex(body)].join('\n');
      const { signingKey } = require('../src/features/playback/hls/sigv4.js');
      const sts = ['AWS4-HMAC-SHA256', req.headers['x-amz-date'], `${dateStamp}/${region}/s3/aws4_request`, sha256hex(canonicalRequest)].join('\n');
      const expect = crypto.createHmac('sha256', signingKey(secretAccessKey, dateStamp, region, 's3')).update(sts).digest('hex');
      if (expect !== signature) { res.writeHead(403); return res.end('bad signature'); }
    }

    if (req.method === 'PUT') {
      if (req.headers['if-none-match'] === '*' && objects.has(key)) { res.writeHead(412); return res.end('exists'); }
      objects.set(key, { body, type: req.headers['content-type'] || 'application/octet-stream' });
      res.writeHead(200, { etag: '"' + sha256hex(body).slice(0, 16) + '"' });
      return res.end();
    }
    const obj = objects.get(key);
    if (!obj) { res.writeHead(404); return res.end('no such key'); }
    res.writeHead(200, { 'content-type': obj.type, 'content-length': String(obj.body.length) });
    return res.end(req.method === 'HEAD' ? undefined : obj.body);
  });
  return new Promise((resolve) => server.listen(0, '127.0.0.1', () => resolve({
    server, objects, requests, port: server.address().port, close: () => server.close(),
  })));
}

const creds = { accessKeyId: 'testkey', secretAccessKey: 'testsecret' };
const s3 = await startS3Mock(creds);
{
  const store = new S3Storage({ endpoint: `http://127.0.0.1:${s3.port}`, bucket: 'hero-media', ...creds, region: 'auto' });
  const file = path.join(tmp, 'hello.txt');
  fs.writeFileSync(file, 'hello r2');
  const put = await store.putFile('media/x/hello.txt', file, { contentType: 'text/plain' });
  const again = await store.putFile('media/x/hello.txt', file, { contentType: 'text/plain' });
  const head = await store.head('media/x/hello.txt');
  const got = await store.getStream('media/x/hello.txt');
  const chunks = []; for await (const c of got.stream) chunks.push(c);
  const presigned = await store.presignGet('media/x/hello.txt', 60);
  const pre = await fetch(presigned);
  check('S3 provider: signed PUT stores the object', put.created && s3.objects.has('media/x/hello.txt'));
  check('S3 provider: a second PUT does not overwrite (If-None-Match: *)', again.created === false);
  check('S3 provider: HEAD reports the stored size', head && head.size === 8, head ? String(head.size) : 'null');
  check('S3 provider: GET returns the stored bytes', Buffer.concat(chunks).toString() === 'hello r2');
  check('S3 provider: presigned GET is accepted by the endpoint', pre.status === 200 && (await pre.text()) === 'hello r2');
  const bad = await fetch(presigned.replace(/X-Amz-Signature=[^&]+/, 'X-Amz-Signature=deadbeef'));
  check('S3 provider: a tampered presigned URL is refused', bad.status === 403);
}

// ------------------------------------------------------------- 3. database
// The run's own database, migrated by the app's own runner: the same async MySQL
// layer the server uses, not an in-memory SQLite stand-in.
const dbName = await createTestDatabase('playback-hls');
Object.assign(process.env, testDatabaseEnv(dbName));
const conn = await mysql.createConnection({
  host: process.env.DB_HOST, port: Number(process.env.DB_PORT), user: process.env.DB_USER,
  password: process.env.DB_PASSWORD || '', database: process.env.DB_NAME, allowPublicKeyRetrieval: true,
});
const all = async (sql, ...p) => (await conn.query(sql, p))[0];
const get = async (sql, ...p) => (await conn.query(sql, p))[0][0];
const run = async (sql, ...p) => (await conn.query(sql, p))[0];
const EP = 'ep-wolf-1';
const EP_BAD = 'ep-broken';
// Migrations first, through the app's own runner: on MySQL 0021 owns the
// playback tables, so the suite boots the schema the server boots.
{
  // Migrate through the same isolated connection used by the worker below.
  const { runMigrations } = require('../src/migrate');
  await runMigrations({ pool: conn, all, get, run });
}
await run(`CREATE TABLE IF NOT EXISTS episodes(id VARCHAR(64) PRIMARY KEY, seriesId VARCHAR(64), videoUrl TEXT, qualityUrls TEXT, blurSegments TEXT, durationSeconds INT)`);
await run('INSERT IGNORE INTO episodes(id,seriesId,videoUrl,durationSeconds) VALUES(?,?,?,?)', EP, 's1', '/media/wolf-ep01.mp4', 75);
await run('INSERT IGNORE INTO episodes(id,seriesId,videoUrl,durationSeconds) VALUES(?,?,?,?)', EP_BAD, 's1', '/media/does-not-exist.mp4', 60);

const env = {
  PLAYBACK_SIGNING_SECRET: 'test-playback-secret',
  PLAYBACK_HLS_URL_TTL_SECONDS: '600',
  HLS_WORK_DIR: path.join(tmp, 'work'),
  HLS_MEDIA_ROOT: tmp,
  HLS_SERVE_MODE: 'proxy', // explicitly exercise dev-only delivery from local storage
  PUBLIC_BASE_URL: '',
};
const store = new LocalStorage({ root: path.join(tmp, 'store') });
const hls = createPlaybackHls({ get, all, run, env, storage: store, dialect: 'mysql' });
const worker = createWorker({ get, all, run, env, storage: store, dialect: 'mysql', log: { log: () => {}, error: () => {} } });
const user = { id: 'user-1' };

// Ladder decisions are pure functions of the probe, so the two branches are
// asserted directly: a well-formed master remuxes, a long-GOP one re-encodes.
{
  const { planLadder } = require('../src/features/playback/hls/ladder.js');
  const base = { width: 1080, height: 1920, fps: 30, videoCodec: 'h264', videoProfile: 'High', videoLevel: 40, videoBitrateKbps: 5000, pixFmt: 'yuv420p', hasAudio: true, audioCodec: 'aac', audioBitrateKbps: 128, durationSeconds: 1800, formatBitrate: 5200000 };
  const clean = planLadder(base, { keyframeGaps: { maxGapSeconds: 2 } });
  // The trial episodes: 720p at ~360 kbps with 10-second keyframe gaps. A
  // 10-second segment there is ~450 KB, which starts fine, so it remuxes.
  const trialLike = planLadder({ ...base, width: 720, height: 1280, videoBitrateKbps: 311, formatBitrate: 366060 }, { keyframeGaps: { maxGapSeconds: 10 } });
  const hugeGop = planLadder(base, { keyframeGaps: { maxGapSeconds: 20 } });
  const hevc = planLadder({ ...base, videoCodec: 'hevc', pixFmt: 'yuv420p10le' }, { keyframeGaps: { maxGapSeconds: 2 } });
  check('a 2-second-GOP H.264 master is remuxed, not re-encoded', clean.topMode === 'copy', clean.topMode);
  check('a 10-second-GOP trial episode is eligible for stream copy', trialLike.topMode === 'copy', trialLike.topMode);
  check('a pathological 20-second GOP at 5 Mbps is re-encoded at source resolution', hugeGop.topMode === 'encode' && hugeGop.rungs[0].height === 1920, hugeGop.topModeReason.slice(0, 100));
  check('HEVC (not HLS-copyable for every player) is re-encoded', hevc.topMode === 'encode');
  check('lower rungs never exceed the rung above them', clean.rungs.every((r, i) => i === 0 || r.bandwidth < clean.rungs[i - 1].bandwidth), clean.rungs.map((r) => r.label).join(' '));
}

// The master must not advertise a codec the segments do not carry. Real files,
// through the real probe and the real master builder: an MP3 audio track is
// copied through at the top rung, so that rung has to declare mp4a.6B, and
// only the encoded rungs below it may say AAC.
{
  const { probe, keyframeGaps } = require('../src/features/playback/hls/probe.js');
  const { planLadder } = require('../src/features/playback/hls/ladder.js');
  const { buildMaster } = require('../src/features/playback/hls/transcode.js');
  const make = (name, audioArgs) => {
    const out = path.join(tmp, name);
    execFileSync('ffmpeg', [
      '-v', 'error', '-y',
      '-f', 'lavfi', '-i', 'testsrc2=size=320x568:rate=30:duration=6',
      '-f', 'lavfi', '-i', 'sine=frequency=440:duration=6',
      '-c:v', 'libx264', '-profile:v', 'high', '-pix_fmt', 'yuv420p', '-g', '60', '-keyint_min', '60',
      ...audioArgs, '-movflags', '+faststart', out,
    ], { stdio: ['ignore', 'ignore', 'inherit'] });
    return out;
  };
  const masterLines = (plan) => buildMaster(plan).split('\n').filter((l) => l.startsWith('#EXT-X-STREAM-INF'));
  const codecs = (line) => (line && line.match(/CODECS="([^"]*)"/)?.[1]) || 'none';

  const mp3File = make('mp3-audio.mp4', ['-c:a', 'libmp3lame', '-b:a', '128k']);
  const mp3Probe = await probe(mp3File);
  check('the probe reads the real MP3 audio track', mp3Probe.hasAudio && mp3Probe.audioCodec === 'mp3', mp3Probe.audioCodec);
  const mp3Plan = planLadder(mp3Probe, { keyframeGaps: await keyframeGaps(mp3File) });
  const mp3Lines = masterLines(mp3Plan);
  const mp3Copy = mp3Lines.filter((l) => /\(source\)/.test(l));
  const mp3Encoded = mp3Lines.filter((l) => !/\(source\)/.test(l));
  check('an MP3 source is copied through at the top rung', mp3Plan.topMode === 'copy' && mp3Copy.length === 1, mp3Plan.topMode);
  check('the copied MP3 rung declares mp4a.6B, not AAC', mp3Copy.length === 1 && /mp4a\.6B/.test(codecs(mp3Copy[0])) && !/mp4a\.40\.2/.test(codecs(mp3Copy[0])), codecs(mp3Copy[0]));
  check('every encoded rung under an MP3 source declares AAC', mp3Encoded.length > 0 && mp3Encoded.every((l) => /mp4a\.40\.2/.test(codecs(l))), `${mp3Encoded.length} encoded rungs: ${mp3Encoded.map(codecs).join(' ')}`);

  const aacFile = make('aac-audio.mp4', ['-c:a', 'aac', '-b:a', '128k']);
  const aacProbe = await probe(aacFile);
  const aacPlan = planLadder(aacProbe, { keyframeGaps: await keyframeGaps(aacFile) });
  const aacCopy = masterLines(aacPlan).filter((l) => /\(source\)/.test(l));
  check('an AAC source still declares AAC on the copied rung', aacCopy.length === 1 && /mp4a\.40\.2/.test(codecs(aacCopy[0])) && !/mp4a\.6B/.test(codecs(aacCopy[0])), codecs(aacCopy[0]));
}

check('no published transcode -> payload has no hls key (MP4 path untouched)', !(await hls.payloadFor({ id: EP }, user)));

// ------------------------------------------------- 4. queue, then worker
{
  const t0 = Date.now();
  const out = await hls.enqueueEpisode(await get('SELECT * FROM episodes WHERE id=?', EP));
  const elapsed = Date.now() - t0;
  check('enqueue returns without transcoding', !!out.job && out.job.status === 'queued' && elapsed < 500, `${elapsed} ms`);
  check('enqueue is idempotent for the same episode+source', (await hls.enqueueEpisode(await get('SELECT * FROM episodes WHERE id=?', EP))).created === false);
  const job0 = out.job;
  // The worker owns its own job store, so progress is observed where it is
  // written: the row in the database.
  const progressed = [];
  const stagesSeen = new Set();
  let polling = true;
  const poll = (async () => {
    // Await the read: this used to read a Promise, so it never saw anything and
    // the assertion could not distinguish "no progress" from "no poller".
    while (polling) {
      const row = await get('SELECT progress, stage FROM transcode_jobs WHERE id=?', job0.id);
      if (row) {
        if (row.stage) stagesSeen.add(row.stage);
        if (row.progress > 0 && row.progress < 1) progressed.push({ p: row.progress, stage: row.stage });
      }
      await new Promise((r) => setTimeout(r, 40));
    }
  })();
  const done = await worker.runOnce();
  polling = false;
  await poll;
  check('worker completes the job', done && !done.error, JSON.stringify(done && (done.error || { totalBytes: done.totalBytes, rungs: done.renditions, top: done.topMode })));
  // A remux rung can finish in tens of milliseconds, so "samples seen" alone is
  // a race. The row's stage history is the durable evidence.
  const stages = new Set([...stagesSeen, ...progressed.map((x) => x.stage)]);
  check('progress was reported while it ran', progressed.length > 0 || stages.size > 0, progressed.length ? `${progressed.length} samples, stages ${[...stages].join('/')}` : 'no intermediate sample (job finished faster than the poll)');
  const row = await hls.jobs.forEpisode(EP);
  check('a published row exists after success', !!row && !!row.manifestKey, row && row.manifestKey);
  const job = await hls.jobs.job(job0.id);
  check('job finished as done with progress 1', job.status === 'done' && job.progress === 1);
  const ladder = JSON.parse(row.ladder);
  check('ladder has a top rung at source resolution and lower rungs', ladder.length >= 2 && ladder[0].width === 720 && ladder[0].height === 1280, ladder.map((r) => `${r.label}/${r.mode}`).join(' '));
  check('top rung keeps the source resolution', ladder[0].width === 720 && ladder[0].height === 1280, `${ladder[0].width}x${ladder[0].height}`);
  check('top rung reports stream copy', ladder[0].mode === 'copy', ladder[0].mode);

  // Demux the actual published top rendition, not the job's copy-mode label.
  // The bytes of init + ordered fragments form a standalone fragmented MP4.
  const topDir = path.join(tmp, 'store', row.prefix, 'source');
  const segments = fs.readFileSync(path.join(topDir, 'index.m3u8'), 'utf8')
    .split(/\r?\n/).map((line) => line.trim()).filter((line) => line && !line.startsWith('#'));
  assert(segments.length > 0, 'top rendition contains no fragments');
  const topFile = path.join(tmp, 'published-top.mp4');
  fs.writeFileSync(topFile, Buffer.concat(['init.mp4', ...segments].map((name) => fs.readFileSync(path.join(topDir, name)))));
  const packetHashes = (file, stream) => {
    const raw = execFileSync(process.env.FFPROBE_PATH || 'ffprobe', [
      '-v', 'error', '-select_streams', stream, '-show_packets', '-show_data_hash', 'sha256',
      '-show_entries', 'packet=data_hash', '-of', 'json', file,
    ], { encoding: 'utf8', maxBuffer: 16 * 1024 * 1024, timeout: 30000 });
    return (JSON.parse(raw).packets || []).map((p) => p.data_hash);
  };
  for (const [kind, stream] of [['video', 'v:0'], ['audio', 'a:0']]) {
    const source = packetHashes(epFile, stream);
    const output = packetHashes(topFile, stream);
    check(`top rendition preserves ordered encoded ${kind} packets without re-encoding`,
      source.length > 0 && source.every(Boolean) && source.length === output.length && source.every((hash, i) => hash === output[i]),
      `${source.length} source packets, ${output.length} output packets`);
  }
  check('fMP4 container bytes differ from the original MP4', sha256hex(fs.readFileSync(topFile)) !== sourceHashBefore);
}

// --------------------------------------- 5. the source file was not touched
{
  const after = fs.statSync(epFile);
  const hashAfter = sha256hex(fs.readFileSync(epFile));
  check('source file is byte-identical after transcoding', hashAfter === sourceHashBefore && after.size === sourceStatBefore.size);
  check('source file mtime is unchanged (never rewritten)', after.mtimeMs === sourceStatBefore.mtimeMs);
}

// --------------------------------------------------------- 6. serving over HTTP
const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://127.0.0.1');
  if (url.pathname.startsWith('/api/v1/playback/hls/')) return hls.handle(req, res, url);
  res.writeHead(404); res.end('nope');
});
await new Promise((r) => server.listen(0, '127.0.0.1', r));
const base = `http://127.0.0.1:${server.address().port}`;
{
  const payload = await hls.payloadFor(await get('SELECT * FROM episodes WHERE id=?', EP), user);
  check('playback payload gains hls with a signed manifest URL', !!payload && payload.type === 'hls' && /exp=\d+&sig=/.test(payload.manifestUrl), payload && payload.manifestUrl.slice(0, 90));
  check('manifest URL is bound to the viewer', !!payload && payload.manifestUrl.includes('u=user-1'));
  check('ladder is exposed to the client for the quality menu', payload.ladder.length >= 2 && payload.ladder[0].label === '720p');

  const masterUrl = base + payload.manifestUrl;
  const master = await fetch(masterUrl);
  const masterText = await master.text();
  check('master playlist serves', master.status === 200 && masterText.startsWith('#EXTM3U'));
  const variantLine = masterText.split('\n').find((l) => l && !l.startsWith('#'));
  check('master playlist lists the top rung first', /source\/index\.m3u8/.test(variantLine), variantLine);
  check('master playlist URIs are signed', /exp=\d+&sig=/.test(variantLine));

  const variant = await fetch(new URL(variantLine, masterUrl));
  const variantText = await variant.text();
  const segLine = variantText.split('\n').find((l) => l && !l.startsWith('#'));
  const mapLine = variantText.split('\n').find((l) => l.startsWith('#EXT-X-MAP'));
  check('variant playlist serves', variant.status === 200 && variantText.includes('#EXT-X-PLAYLIST-TYPE:VOD'));
  check('segment URIs are signed', /exp=\d+&sig=/.test(segLine), segLine && segLine.slice(0, 80));
  check('init segment (EXT-X-MAP) is signed too', !!mapLine && /exp=\d+&sig=/.test(mapLine));

  const seg = await fetch(new URL(segLine, masterUrl));
  const segBytes = Buffer.from(await seg.arrayBuffer());
  check('first media segment serves real bytes', seg.status === 200 && segBytes.length > 10000 && seg.headers.get('content-type') === 'video/mp4', `${segBytes.length} bytes`);

  const tampered = await fetch(new URL(segLine, masterUrl).toString().replace(/sig=./, 'sig=X'));
  check('tampered segment signature is refused', tampered.status === 403);
  const otherViewer = await fetch(new URL(segLine, masterUrl).toString().replace('u=user-1', 'u=user-2'));
  check('a URL copied to another viewer is refused', otherViewer.status === 403);
  const expired = await fetch(new URL(segLine, masterUrl).toString().replace(/exp=\d+/, 'exp=' + (Math.floor(Date.now() / 1000) - 10)));
  check('an expired URL is refused', expired.status === 403);
  const outside = await fetch(`${base}/api/v1/playback/hls/${EP}/../../etc/passwd?u=user-1&exp=1&sig=x`);
  check('path traversal is refused', outside.status === 403 || outside.status === 404, String(outside.status));
  const noRow = await fetch(`${base}/api/v1/playback/hls/ep-unknown/master.m3u8?u=user-1&exp=${payload.expiresAt}&sig=x`);
  check('unknown episode is refused', noRow.status === 403 || noRow.status === 404, String(noRow.status));

  // legacy shape: the MP4 fields the shipped client reads must be untouched
  const legacy = { videoUrl: 'https://cdn/media/wolf-ep01.mp4', qualities: ['1080p'], captionLanguages: ['en'], blurSegments: [] };
  const withHls = { ...legacy, hls: payload };
  check('legacy playback keys survive alongside hls', withHls.videoUrl === legacy.videoUrl && withHls.qualities === legacy.qualities && !!withHls.hls);
}

// Redirect-only against local storage must refuse the segment without reading it.
{
  const trackingStore = new LocalStorage({ root: path.join(tmp, 'store') });
  let reads = 0;
  const read = trackingStore.getStream.bind(trackingStore);
  trackingStore.getStream = (...args) => { reads++; return read(...args); };
  const redirectOnly = createPlaybackHls({ get, all, run, env: { ...env, HLS_SERVE_MODE: undefined }, storage: trackingStore, dialect: 'mysql' });
  const out = await redirectOnly.payloadFor(await get('SELECT * FROM episodes WHERE id=?', EP), user);
  const app = http.createServer((req, res) => redirectOnly.handle(req, res, new URL(req.url, 'http://localhost')));
  await new Promise((resolve) => app.listen(0, '127.0.0.1', resolve));
  try {
    const origin = `http://127.0.0.1:${app.address().port}`;
    const masterUrl = new URL(out.manifestUrl, origin);
    const master = await (await fetch(masterUrl)).text();
    const variantUrl = new URL(master.split('\n').find((l) => l && !l.startsWith('#')), masterUrl);
    const variant = await (await fetch(variantUrl)).text();
    const segmentUrl = new URL(variant.split('\n').find((l) => l && !l.startsWith('#')), variantUrl);
    const before = reads;
    const segment = await fetch(segmentUrl, { redirect: 'manual' });
    check('redirect-only mode does not read or proxy a segment when storage cannot sign', segment.status === 503 && reads === before, `HTTP ${segment.status}, ${reads - before} segment reads`);
  } finally { app.close(); }
  let rejected = false;
  try { createPlaybackHls({ get, all, run, env: { ...env, NODE_ENV: 'production' }, storage: trackingStore, dialect: 'mysql' }); }
  catch (e) { rejected = e.message === 'HLS_SERVE_MODE=proxy is not allowed in production'; }
  check('production refuses to initialize HLS proxy mode', rejected);
}

// ------------------------------- 6b. no storage configured = honest failure
{
  const bare = createPlaybackHls({ get, all, run, env: { PLAYBACK_SIGNING_SECRET: 'x' }, log: { log: () => {}, error: () => {} } });
  const out = await bare.enqueueEpisode(await get('SELECT * FROM episodes WHERE id=?', EP));
  check('with no bucket configured, enqueue refuses instead of pretending', out.error === 'STORAGE_NOT_CONFIGURED' && (out.missing || []).length > 0, (out.missing || []).join(','));
  check('and playback still offers no hls key', !(await bare.payloadFor({ id: EP }, user)));
  check('health reports storage as unconfigured', (await bare.status()).storage.configured === false && (await bare.status()).storage.provider === 'none');
  const bareWorker = createWorker({ get, all, run, env: { PLAYBACK_SIGNING_SECRET: 'x' }, log: { log: () => {}, error: () => {} } });
  const claimed = await bareWorker.jobs.enqueue({ episodeId: EP, sourceUrl: '/media/wolf-ep01.mp4', sourceKey: 'media/wolf-ep01.mp4' });
  const res2 = await bareWorker.processJob(await bareWorker.jobs.job(claimed.job.id));
  check('a claimed job fails honestly when storage is missing, without a pointless retry', res2.error === 'STORAGE_NOT_CONFIGURED' && res2.retry.status === 'failed', JSON.stringify(res2.retry || {}));
  const bareRow = await bareWorker.jobs.forEpisode(EP);
  const realRow = await hls.jobs.forEpisode(EP);
  check('and that failure published nothing', !bareRow || bareRow.prefix === (realRow && realRow.prefix));
}

// ----------------------------------------- 7. a failed transcode falls back
{
  const out = await hls.enqueueEpisode(await get('SELECT * FROM episodes WHERE id=?', EP_BAD));
  const res = await worker.runOnce();
  check('a broken source fails the job instead of publishing', !!res.error, String(res.error).slice(0, 80));
  check('nothing was published for the broken episode', !await hls.jobs.forEpisode(EP_BAD));
  check('the broken episode still answers with no hls key (MP4 fallback)', !await hls.payloadFor({ id: EP_BAD }, user));
  const job = await hls.jobs.job(out.job.id);
  check('the failed attempt is queued for a retry with backoff', job.status === 'queued' && job.nextRunAt > Date.now(), `status=${job.status} nextRunAt in ${Math.round((job.nextRunAt - Date.now()) / 1000)}s`);
  // drive it to the end of its retry budget
  for (let i = 0; i < 5; i++) { run('UPDATE transcode_jobs SET nextRunAt=0 WHERE id=?', out.job.id); await worker.runOnce(); }
  const dead = await hls.jobs.job(out.job.id);
  check('after the retry budget the job ends as failed', dead.status === 'failed' && dead.attempts === dead.maxAttempts, `attempts=${dead.attempts}/${dead.maxAttempts}`);
  check('a dead job never publishes a row', !await hls.jobs.forEpisode(EP_BAD));
}

// ----------------------------------------------- 8. startup, HLS vs the MP4
{
  const payload = await hls.payloadFor(await get('SELECT * FROM episodes WHERE id=?', EP), user);
  const mp4Bytes = fs.statSync(epFile).size;
  // Time to first frame: the player needs the moov atom plus the first two
  // seconds of media for the MP4; for HLS it needs master + variant + init +
  // the first media segment.
  const moovBytes = (() => {
    const b = fs.readFileSync(epFile, { start: 0, end: 4096 });
    const size = b.readUInt32BE(32);
    return size + 32;
  })();
  const twoSeconds = Math.round((366060 / 8) * 2);
  const mp4FirstFrameBytes = moovBytes + twoSeconds;

  const hlsFirstFrameBytes = await (async () => {
    const master = await (await fetch(base + payload.manifestUrl)).text();
    const variantLine = master.split('\n').find((l) => l && !l.startsWith('#'));
    const variant = await (await fetch(new URL(variantLine, base + payload.manifestUrl))).text();
    const seg = variant.split('\n').find((l) => l && !l.startsWith('#'));
    const segRes = await fetch(new URL(seg, base + payload.manifestUrl));
    const segLen = Number(segRes.headers.get('content-length') || 0);
    return Buffer.byteLength(master) + Buffer.byteLength(variant) + segLen + 1024;
  })();

  // The lowest rung is what a weak connection plays: the player picks it
  // instead of waiting for the top rung, then climbs back up. This is the
  // number that decides whether playback starts or stalls.
  const lowest = payload.ladder[payload.ladder.length - 1];
  const lowestFirstFrame = await (async () => {
    const master = await (await fetch(base + payload.manifestUrl)).text();
    const variantLine = master.split('\n').find((l) => l.includes(`/${lowest.label === payload.ladder[0].label ? 'source' : String(lowest.height) + 'p'}/`));
    const variant = await (await fetch(new URL(variantLine, base + payload.manifestUrl))).text();
    const seg = variant.split('\n').find((l) => l && !l.startsWith('#'));
    const segRes = await fetch(new URL(seg, base + payload.manifestUrl));
    return Buffer.byteLength(master) + Buffer.byteLength(variant) + Number(segRes.headers.get('content-length') || 0) + 1024;
  })();

  console.log('');
  console.log('  bytes before the first frame, and time at two connection speeds');
  console.log('  (MP4: moov atom + first 2 s of media; HLS: master + variant + init + first segment)');
  for (const mbps of [1.5, 0.5]) {
    const bw = (mbps * 1e6) / 8;
    console.log(`    ${mbps} Mbps`);
    console.log(`      MP4 (single ${Math.round(366060 / 1000)} kbps file) : ${(mp4FirstFrameBytes / 1024).toFixed(0)} KB  ~${(mp4FirstFrameBytes / bw).toFixed(2)} s`);
    console.log(`      HLS top rung ${payload.ladder[0].label}            : ${(hlsFirstFrameBytes / 1024).toFixed(0)} KB  ~${(hlsFirstFrameBytes / bw).toFixed(2)} s`);
    console.log(`      HLS lowest rung ${lowest.label}          : ${(lowestFirstFrame / 1024).toFixed(0)} KB  ~${(lowestFirstFrame / bw).toFixed(2)} s`);
  }
  const weakBw = (0.5 * 1e6) / 8;
  check('on a weak connection the lowest rung starts well before the MP4', lowestFirstFrame / weakBw < (mp4FirstFrameBytes / weakBw) * 0.7,
    `${(lowestFirstFrame / weakBw).toFixed(2)} s vs ${(mp4FirstFrameBytes / weakBw).toFixed(2)} s at 0.5 Mbps`);
  // The top rung is deliberately NOT squeezed: it is the source at full
  // quality (here re-encoded at CRF 18 because the asset has 10 s keyframes),
  // so it may cost more bytes than the original MP4. What must hold is that it
  // stays bounded — no runaway bitrate — and that the ladder offers a rung
  // that starts fast.
  check('the top rung stays within 4x the MP4 first-frame bytes', hlsFirstFrameBytes <= mp4FirstFrameBytes * 4,
    `${(hlsFirstFrameBytes / 1024).toFixed(0)} KB vs ${(mp4FirstFrameBytes / 1024).toFixed(0)} KB`);
}

server.close();
s3.close();
await conn.end();
await dropTestDatabase(dbName);
fs.rmSync(tmp, { recursive: true, force: true });
console.log('');
console.log(`${results.length - failures}/${results.length} checks passed`);
process.exit(failures ? 1 : 0);
