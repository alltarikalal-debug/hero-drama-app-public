// Subtitle upload verification against the real routes (no mocks).
// Boots backend/src/server.js on a random port with a temp DB and drives the
// admin upload API and the public caption route exactly as the dashboard and
// the player do. Prints every request/response and fails loudly.
//
// Covers: SRT and VTT parse and store; non-UTF-8 refused; zero cues refused;
// bad timecode refused; .ass named honestly; a second upload does not displace
// the first; explicit make-live switches what is served; a regenerated
// ASR/MT track never takes live away from an uploaded one; served bytes are
// valid WebVTT; the English cue count comes back side by side; the migration
// survives a second boot on the same database.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const ADMIN_TOKEN = 'sub-upload-admin';
const lines = [];
const log = (...a) => { const s = a.join(' '); lines.push(s); console.log(s); };
let failures = 0;
function check(label, cond, detail) {
  if (cond) { log(`  PASS ${label}`); return true; }
  failures += 1; log(`  FAIL ${label}${detail !== undefined ? ' :: ' + JSON.stringify(detail).slice(0, 600) : ''}`);
  return false;
}

function freePort() {
  return new Promise((resolve, reject) => {
    const s = net.createServer();
    s.listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => resolve(p)); });
    s.on('error', reject);
  });
}

const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'sub-upload-'));
const dbPath = path.join(tmpDir, 'app.db');
let port = await freePort();
let BASE = `http://127.0.0.1:${port}`;
let API = `${BASE}/api/v1`;
let child = null;
let serverLog = '';
function boot() {
  child = spawn(process.execPath, [path.join(BACKEND, 'src', 'server.js')], {
    cwd: BACKEND,
    env: { ...process.env, PORT: String(port), DB_PATH: dbPath, FIREBASE_AUTH_DEV: '1', ADMIN_TOKEN, JWT_SECRET: 'sub-upload-jwt-secret-123' },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  child.stdout.on('data', (d) => { serverLog += d; });
  child.stderr.on('data', (d) => { serverLog += d; });
}
async function req(method, p, { token, body, admin } = {}) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  if (admin) headers['X-Admin-Token'] = ADMIN_TOKEN;
  const res = await fetch(API + p, { method, headers, body: body !== undefined ? JSON.stringify(body) : undefined });
  const text = await res.text();
  let json = null; try { json = JSON.parse(text); } catch { /* keep null */ }
  return { status: res.status, json, text, headers: res.headers };
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function health() {
  for (let i = 0; i < 120; i++) { try { const r = await fetch(`${BASE}/health`); if (r.ok) return; } catch { /* wait */ } await sleep(100); }
  throw new Error('server did not start: ' + serverLog);
}
const show = (label, r) => log(`${label}\n  -> HTTP ${r.status} ${r.text.length > 600 ? r.text.slice(0, 600) + '…' : r.text}`);
const b64 = (s) => Buffer.from(s, 'utf8').toString('base64');

// ---- fixtures ----
const EN_SRT = [
  '1', '00:00:01,000 --> 00:00:02,500', 'EN-LINE-1', '',
  '2', '00:00:03,000 --> 00:00:05,000', 'EN-LINE-2', '',
  '3', '00:00:06,000 --> 00:00:07,500', 'EN-LINE-3', '',
].join('\n');

const ZH_VTT = [
  'WEBVTT', '',
  '00:00:01.000 --> 00:00:02.500', 'ZH-V1-LINE-1', '',
  '00:00:03.000 --> 00:00:05.000', 'ZH-V1-LINE-2', '',
  '00:00:06.000 --> 00:00:07.500', 'ZH-V1-LINE-3', '',
].join('\n');

const ZH_SRT_V2 = [
  '1', '00:00:01,000 --> 00:00:02,400', 'ZH-V2-LINE-1', '',
  '2', '00:00:03,000 --> 00:00:04,000', 'ZH-V2-LINE-2', '',
  '3', '00:00:05,000 --> 00:00:06,000', 'ZH-V2-LINE-3', '',
  '4', '00:00:07,000 --> 00:00:09,000', 'ZH-V2-LINE-4', '',
].join('\n');

const ZH_SRT_TEN = Array.from({ length: 10 }, (_, i) => `${i + 1}\n00:00:0${i},000 --> 00:00:0${i},500\nZH-TEN-${i + 1}\n`).join('\n');
const ZERO_CUES = '1\n00:00:01,000 --> 00:00:02,000\n\n';
const BAD_TC = '1\n00:00:01 --> 00:00:02\nBAD-TC-LINE\n';
const ASS = [
  '[Script Info]', 'Title: ep2 zh', 'ScriptType: v4.00+', 'PlayResX: 1920', '',
  '[V4+ Styles]', 'Format: Name, Fontname, Fontsize, PrimaryColour', 'Style: Default,Microsoft YaHei,48,&H00FFFFFF', '',
  '[Events]', 'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text',
  'Dialogue: 0,0:00:01.00,0:00:02.50,Default,,0,0,0,,{\\pos(960,900)\\fad(200,200)}ASS-LINE-1',
  'Dialogue: 0,0:00:03.00,0:00:05.00,Default,,0,0,0,,ASS-LINE-2\\Nsecond half',
  'Comment: 0,0:00:05.50,0:00:06.00,Default,,0,0,0,,a note that is not dialogue',
  'Dialogue: 0,0:00:06.00,0:00:07.50,Default,,0,0,0,,{\\i1}ASS-LINE-3{\\i0}',
  'Dialogue: 0,0:00:07.50,0:00:08.00,Default,,0,0,0,,{\\p1}m 0 0 l 100 0 l 100 100{\\p0}',
].join('\n');
const ASS_BAD = ['[Script Info]', '', '[Events]', 'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text', 'Dialogue: 0,0:00:01,0:00:02,Default,,0,0,0,,no centiseconds', ''].join('\n');
// GBK bytes for a Chinese line: not valid UTF-8 on purpose.
const GBK = Buffer.from([0xd6, 0xd0, 0xce, 0xc4, 0xd7, 0xd6, 0xc4, 0xbb, 0x0a]);

const uploads = (tracks) => tracks.filter((t) => t.source === 'upload');

try {
  boot();
  await health();
  log(`Server booted on ${BASE} (DB ${dbPath})`);

  // ---- 0. seed a series and two episodes with auto-generate OFF ----
  // (auto-generate would create Muse's ASR/MT tracks on create, which is the
  // separate scenario exercised on EP3 further down.)
  await req('PATCH', '/admin/settings', { admin: true, body: { captions_enabled: true, captions_auto_generate: false, premium_playback_mode: 'disabled' } });
  const ser = await req('POST', '/admin/series', { admin: true, body: { slug: 'sub-test', title: 'Subtitle Test', totalEpisodes: 3 } });
  show('POST /admin/series', ser);
  const seriesId = ser.json?.data?.id || ser.json?.data?.series?.id;
  check('series created', !!seriesId, ser.json);

  const epIds = [];
  for (const n of [1, 2]) {
    const ep = await req('POST', '/admin/episodes', { admin: true, body: { seriesId, episodeNumber: n, title: `Episode ${n}`, videoUrl: 'https://cdn.example.com/e.mp4', durationSeconds: 1440, isFree: true } });
    show(`POST /admin/episodes ep${n}`, ep);
    epIds.push(ep.json?.data?.id || ep.json?.data?.episode?.id);
  }
  check('two episodes created', epIds.every(Boolean), epIds);
  const [EP1, EP2] = epIds;

  const auth = await req('POST', '/auth/firebase', { body: { idToken: 'sub-upload-user-1' } });
  const tok = auth.json.data.tokens.accessToken;
  log(`\nUSER ${auth.json.data.user.id} signed in (POST /auth/firebase)`);

  // ---- 1. nothing exists yet ----
  log('\n--- 1. before any upload ---');
  const none = await req('GET', `/admin/episodes/${EP1}/subtitles`, { admin: true });
  show(`GET /admin/episodes/${EP1}/subtitles`, none);
  check('no tracks yet', Array.isArray(none.json?.data?.tracks) && none.json.data.tracks.length === 0, none.json?.data?.tracks);
  const noneServed = await req('GET', `/episodes/${EP1}/captions/zh`, { token: tok });
  show('GET /episodes/EP1/captions/zh', noneServed);
  check('nothing served before upload', noneServed.status === 404, noneServed.text);

  // ---- 2. English SRT upload: parses, reports, becomes live (first track) ----
  log('\n--- 2. English .srt upload (first track for en) ---');
  const enUp = await req('POST', `/admin/episodes/${EP1}/subtitles`, { admin: true, body: { lang: 'en', filename: 'ep1.en.srt', dataBase64: b64(EN_SRT) } });
  show('POST /admin/episodes/EP1/subtitles {lang:en, srt}', enUp);
  const en = enUp.json?.data || {};
  check('accepted', enUp.status === 200, enUp.json);
  check('format srt', en.format === 'srt', en.format);
  check('cueCount 3', en.cueCount === 3, en.cueCount);
  check('firstTimecode 00:00:01.000', en.firstTimecode === '00:00:01.000', en.firstTimecode);
  check('lastTimecode 00:00:07.500', en.lastTimecode === '00:00:07.500', en.lastTimecode);
  check('durationMs 6500', en.durationMs === 6500, en.durationMs);
  check('first track is live', en.isLive === true, en.isLive);
  check('no en-vs-en comparison', en.enCueCount === 0, en.enCueCount);

  // ---- 3. Chinese VTT upload: live for zh, compared against the English count ----
  log('\n--- 3. Chinese .vtt upload (first track for zh) ---');
  const zhUp = await req('POST', `/admin/episodes/${EP1}/subtitles`, { admin: true, body: { lang: 'zh', filename: 'ep1.zh.vtt', dataBase64: b64(ZH_VTT) } });
  show('POST /admin/episodes/EP1/subtitles {lang:zh, vtt}', zhUp);
  const zh1 = zhUp.json?.data || {};
  check('accepted', zhUp.status === 200, zhUp.json);
  check('format vtt', zh1.format === 'vtt', zh1.format);
  check('cueCount 3', zh1.cueCount === 3, zh1.cueCount);
  check('first track for zh is live', zh1.isLive === true, zh1.isLive);
  check('enCueCount reported as 3', zh1.enCueCount === 3, zh1.enCueCount);
  check('cueDelta 0', zh1.cueDelta === 0, zh1.cueDelta);
  check('no warning at equal counts', zh1.warning === null, zh1.warning);

  const served1 = await req('GET', `/episodes/${EP1}/captions/zh`, { token: tok });
  show('GET /episodes/EP1/captions/zh', served1);
  check('served 200', served1.status === 200, served1.status);
  const ct = served1.headers.get('content-type') || '';
  check('served content-type text/vtt utf-8', ct.includes('text/vtt') && ct.includes('utf-8'), ct);
  check('served bytes start with WEBVTT', served1.text.startsWith('WEBVTT'), served1.text.slice(0, 40));
  check('served bytes are the VTT upload', served1.text.includes('ZH-V1-LINE-2'), served1.text.slice(0, 200));
  const langs = await req('GET', `/episodes/${EP1}/captions`, { token: tok });
  show('GET /episodes/EP1/captions (languages)', langs);
  const langCodes = (langs.json?.data?.languages || []).map((l) => l.lang).sort();
  check('languages list is en+zh', JSON.stringify(langCodes) === '["en","zh"]', langCodes);

  // ---- 4. a second Chinese upload is kept, not swapped in ----
  log('\n--- 4. second Chinese upload (must NOT replace the live one) ---');
  const zhUp2 = await req('POST', `/admin/episodes/${EP1}/subtitles`, { admin: true, body: { lang: 'zh', filename: 'ep1.zh.v2.srt', dataBase64: b64(ZH_SRT_V2) } });
  show('POST /admin/episodes/EP1/subtitles {lang:zh, srt v2}', zhUp2);
  const zh2 = zhUp2.json?.data || {};
  check('accepted', zhUp2.status === 200, zhUp2.json);
  check('stored as a new track', !!zh2.trackId && zh2.trackId !== zh1.trackId, { v1: zh1.trackId, v2: zh2.trackId });
  check('not live', zh2.isLive === false, zh2.isLive);
  check('response says which track is live now', zh2.liveNow && zh2.liveNow.trackId === zh1.trackId && zh2.liveNow.isThisUpload === false, zh2.liveNow);
  check('cueCount 4', zh2.cueCount === 4, zh2.cueCount);
  check('cueDelta +1 vs English', zh2.cueDelta === 1, zh2.cueDelta);
  const served2 = await req('GET', `/episodes/${EP1}/captions/zh`, { token: tok });
  show('GET /episodes/EP1/captions/zh after the second upload', served2);
  check('still serving v1', served2.text.includes('ZH-V1-LINE-1') && !served2.text.includes('ZH-V2-LINE-1'), served2.text.slice(0, 200));

  // ---- 5. explicit make-live ----
  log('\n--- 5. explicit make-live on the second version ---');
  const live = await req('POST', `/admin/subtitles/${zh2.trackId}/live`, { admin: true, body: {} });
  show(`POST /admin/subtitles/${zh2.trackId}/live`, live);
  check('make-live 200', live.status === 200, live.json);
  const served3 = await req('GET', `/episodes/${EP1}/captions/zh`, { token: tok });
  show('GET /episodes/EP1/captions/zh after make-live', served3);
  check('now serving v2', served3.text.includes('ZH-V2-LINE-1') && !served3.text.includes('ZH-V1-LINE-1'), served3.text.slice(0, 200));
  const list = await req('GET', `/admin/episodes/${EP1}/subtitles`, { admin: true });
  show(`GET /admin/episodes/${EP1}/subtitles`, list);
  const tracks = list.json?.data?.tracks || [];
  check('three upload versions kept', uploads(tracks).length === 3, uploads(tracks).map((t) => `${t.lang}:${t.id}:${t.isLive}`));
  const liveZh = tracks.filter((t) => t.lang === 'zh' && t.isLive);
  check('exactly one live zh track', liveZh.length === 1 && liveZh[0].id === zh2.trackId, liveZh);

  // ---- 6. refusals ----
  log('\n--- 6a. non-UTF-8 file is refused, not stored ---');
  const bad8 = await req('POST', `/admin/episodes/${EP2}/subtitles`, { admin: true, body: { lang: 'zh', filename: 'gbk.srt', dataBase64: GBK.toString('base64') } });
  show('POST /admin/episodes/EP2/subtitles {GBK bytes}', bad8);
  check('refused 400 NOT_UTF8', bad8.status === 400 && bad8.json?.error?.code === 'NOT_UTF8', bad8.json);
  check('message names UTF-8', /UTF-8/i.test(bad8.json?.error?.message || ''), bad8.json?.error?.message);

  log('\n--- 6b. zero cues refused ---');
  const zero = await req('POST', `/admin/episodes/${EP2}/subtitles`, { admin: true, body: { lang: 'zh', filename: 'empty.srt', dataBase64: b64(ZERO_CUES) } });
  show('POST /admin/episodes/EP2/subtitles {no cues}', zero);
  check('refused 400 BAD_SUBTITLE', zero.status === 400 && zero.json?.error?.code === 'BAD_SUBTITLE', zero.json);
  check('message mentions cues', /cue/i.test(zero.json?.error?.message || ''), zero.json?.error?.message);

  log('\n--- 6c. unparseable timecode refused ---');
  const badTc = await req('POST', `/admin/episodes/${EP2}/subtitles`, { admin: true, body: { lang: 'zh', filename: 'badtc.srt', dataBase64: b64(BAD_TC) } });
  show('POST /admin/episodes/EP2/subtitles {bad timecode}', badTc);
  check('refused 400 BAD_SUBTITLE', badTc.status === 400 && badTc.json?.error?.code === 'BAD_SUBTITLE', badTc.json);

  log('\n--- 6d. .ass accepted: Dialogue lines, h:mm:ss.cc, override tags dropped ---');
  const ass = await req('POST', `/admin/episodes/${EP2}/subtitles`, { admin: true, body: { lang: 'zh', filename: 'ep2.zh.ass', dataBase64: b64(ASS) } });
  show('POST /admin/episodes/EP2/subtitles {.ass}', ass);
  const as = ass.json?.data || {};
  check('accepted', ass.status === 200, ass.json);
  check('format ass', as.format === 'ass', as.format);
  check('cueCount 3 (the Comment line is not a cue)', as.cueCount === 3, as.cueCount);
  check('firstTimecode 00:00:01.000', as.firstTimecode === '00:00:01.000', as.firstTimecode);
  check('lastTimecode 00:00:07.500', as.lastTimecode === '00:00:07.500', as.lastTimecode);
  check('durationMs 6500', as.durationMs === 6500, as.durationMs);
  const assServed = await req('GET', `/episodes/${EP2}/captions/zh`, { token: tok });
  show('GET /episodes/EP2/captions/zh (the .ass, served as WebVTT)', assServed);
  check('served bytes start with WEBVTT', assServed.text.startsWith('WEBVTT'), assServed.text.slice(0, 40));
  check('override tags and \\pos are gone', !/\\pos|\\fad|\\i1|\{/.test(assServed.text), assServed.text.slice(0, 300));
  check('the cue text itself survived', assServed.text.includes('ASS-LINE-1') && assServed.text.includes('ASS-LINE-3'), assServed.text.slice(0, 300));
  check('a hard line break became two lines', /ASS-LINE-2\nsecond half/.test(assServed.text), assServed.text.slice(0, 300));
  check('the Comment line was not served', !assServed.text.includes('a note that is not dialogue'), assServed.text.slice(0, 300));
  check('a vector drawing line did not become a cue', !/m 0 0 l 100/.test(assServed.text) && as.cueCount === 3, assServed.text.slice(0, 300));

  log('\n--- 6e. broken .ass refused with a reason ---');
  const assBad = await req('POST', `/admin/episodes/${EP2}/subtitles`, { admin: true, body: { lang: 'zh', filename: 'ep2.broken.ass', dataBase64: b64(ASS_BAD) } });
  show('POST /admin/episodes/EP2/subtitles {.ass with bad timecode}', assBad);
  check('refused 400 BAD_SUBTITLE', assBad.status === 400 && assBad.json?.error?.code === 'BAD_SUBTITLE', assBad.json);
  check('message names the ASS timecode shape', /h:mm:ss\.cc/i.test(assBad.json?.error?.message || ''), assBad.json?.error?.message);

  log('\n--- 6f. a UTF-16 file is named as such, not blamed on mojibake ---');
  const u16 = Buffer.concat([Buffer.from([0xff, 0xfe]), Buffer.from('1\n00:00:01,000 --> 00:00:02,000\nhi\n', 'utf16le')]);
  const u16r = await req('POST', `/admin/episodes/${EP2}/subtitles`, { admin: true, body: { lang: 'zh', filename: 'utf16.srt', dataBase64: u16.toString('base64') } });
  show('POST /admin/episodes/EP2/subtitles {UTF-16LE}', u16r);
  check('refused 400 NOT_UTF8', u16r.status === 400 && u16r.json?.error?.code === 'NOT_UTF8', u16r.json);
  check('message says UTF-16', /UTF-16/.test(u16r.json?.error?.message || ''), u16r.json?.error?.message);

  const ep2Tracks = await req('GET', `/admin/episodes/${EP2}/subtitles`, { admin: true });
  show(`GET /admin/episodes/${EP2}/subtitles (one accepted .ass, four refusals)`, ep2Tracks);
  check('only the accepted file is stored', uploads(ep2Tracks.json?.data?.tracks || []).length === 1, uploads(ep2Tracks.json?.data?.tracks || []));

  // ---- 7. cue count far from English: saved, flagged, both numbers shown ----
  log('\n--- 7. cue count far from the English track (flagged, not blocked) ---');
  const ten = await req('POST', `/admin/episodes/${EP1}/subtitles`, { admin: true, body: { lang: 'ar', filename: 'ep1.ar.srt', dataBase64: b64(ZH_SRT_TEN) } });
  show('POST /admin/episodes/EP1/subtitles {lang:ar, 10 cues vs en 3}', ten);
  const ar = ten.json?.data || {};
  check('accepted despite the difference', ten.status === 200, ten.json);
  check('both numbers returned', ar.cueCount === 10 && ar.enCueCount === 3, { cueCount: ar.cueCount, enCueCount: ar.enCueCount });
  check('warning present', typeof ar.warning === 'string' && ar.warning.length > 0, ar.warning);

  // ---- 8. series bulk upload: versioned the same way ----
  log('\n--- 8. series bulk upload (names carry episode + language) ---');
  const bulk1 = await req('POST', `/admin/series/${seriesId}/subtitles`, { admin: true, body: { files: [
    { name: '1.ar.srt', dataBase64: b64(ZH_SRT_TEN) },
    { name: '2.ar.vtt', dataBase64: b64(ZH_VTT) },
  ] } });
  show('POST /admin/series/SID/subtitles {1.ar.srt, 2.ar.vtt}', bulk1);
  const b1 = bulk1.json?.data?.results || [];
  check('both files saved', b1.length === 2 && b1.every((r) => r.ok), b1);
  check('ep1 ar upload is kept, not live over the earlier one', b1[0] && b1[0].isLive === false, b1[0]);
  check('ep2 ar first upload is live', b1[1] && b1[1].isLive === true, b1[1]);
  check('bulk reports cue counts', b1.every((r) => typeof r.cueCount === 'number' && r.cueCount > 0), b1.map((r) => r.cueCount));
  check('bulk reports the English count', b1.every((r) => typeof r.enCueCount === 'number'), b1.map((r) => r.enCueCount));
  const bulk2 = await req('POST', `/admin/series/${seriesId}/subtitles`, { admin: true, body: { files: [{ name: '2.ar.srt', dataBase64: b64(ZH_SRT_V2) }] } });
  show('POST /admin/series/SID/subtitles {2.ar.srt again}', bulk2);
  const b2 = bulk2.json?.data?.results || [];
  check('second upload for ep2 ar is kept, not live', b2.length === 1 && b2[0].ok && b2[0].isLive === false, b2);

  // ---- 9. delete a version; the live one survives ----
  log('\n--- 9. delete one version ---');
  const delTarget = tracks.find((t) => t.lang === 'zh' && !t.isLive);
  const del = await req('DELETE', `/admin/subtitles/${delTarget.id}`, { admin: true });
  show(`DELETE /admin/subtitles/${delTarget.id} (the non-live zh version)`, del);
  check('delete 200', del.status === 200, del.json);
  const served4 = await req('GET', `/episodes/${EP1}/captions/zh`, { token: tok });
  show('GET /episodes/EP1/captions/zh after the delete', served4);
  check('live zh track untouched by the delete', served4.text.includes('ZH-V2-LINE-1'), served4.text.slice(0, 120));

  // ---- 10. Muse's generated track never takes live from an upload ----
  log('\n--- 10. generated ASR/MT track vs an uploaded one (EP3, auto-generate ON) ---');
  await req('PATCH', '/admin/settings', { admin: true, body: { captions_auto_generate: true } });
  const ep3r = await req('POST', '/admin/episodes', { admin: true, body: { seriesId, episodeNumber: 3, title: 'Episode 3', videoUrl: 'https://cdn.example.com/e3.mp4', durationSeconds: 1440, isFree: true } });
  show('POST /admin/episodes ep3 (auto-generate on)', ep3r);
  const EP3 = ep3r.json?.data?.id || ep3r.json?.data?.episode?.id;
  let gen = [];
  for (let i = 0; i < 40; i++) {
    const l = await req('GET', `/admin/episodes/${EP3}/subtitles`, { admin: true });
    gen = l.json?.data?.tracks || [];
    if (gen.some((t) => t.lang === 'en')) break;
    await sleep(250);
  }
  show(`GET /admin/episodes/EP3/subtitles (after create)`, { status: 200, text: JSON.stringify(gen.map((t) => ({ lang: t.lang, source: t.source, isLive: t.isLive, cueCount: t.cueCount }))) });
  const genEn = gen.find((t) => t.lang === 'en');
  check('Muse generated an en track on create', !!genEn && genEn.source !== 'upload', genEn);
  check('the generated en track is live', !!genEn && genEn.isLive === true, genEn && genEn.isLive);

  const up3 = await req('POST', `/admin/episodes/${EP3}/subtitles`, { admin: true, body: { lang: 'en', filename: 'ep3.en.srt', dataBase64: b64(EN_SRT) } });
  show('POST /admin/episodes/EP3/subtitles {lang:en, mine}', up3);
  const u3 = up3.json?.data || {};
  check('upload accepted', up3.status === 200, up3.json);
  check('upload does NOT silently replace the live generated track', u3.isLive === false, u3.isLive);
  check('response names the live track as the generated one', u3.liveNow && u3.liveNow.source !== 'upload' && u3.liveNow.isThisUpload === false, u3.liveNow);
  const servedGen = await req('GET', `/episodes/${EP3}/captions/en`, { token: tok });
  check('the generated track is what is served', !servedGen.text.includes('EN-LINE-1'), servedGen.text.slice(0, 120));

  const live3 = await req('POST', `/admin/subtitles/${u3.trackId}/live`, { admin: true, body: {} });
  show(`POST /admin/subtitles/${u3.trackId}/live (make my upload live)`, live3);
  const servedMine = await req('GET', `/episodes/${EP3}/captions/en`, { token: tok });
  show('GET /episodes/EP3/captions/en after make-live', servedMine);
  check('my upload is served after make-live', servedMine.text.includes('EN-LINE-1'), servedMine.text.slice(0, 160));

  const regen = await req('POST', `/admin/episodes/${EP3}/captions/generate`, { admin: true, body: { targets: ['en', 'ar'] } });
  show('POST /admin/episodes/EP3/captions/generate (Muse re-runs)', regen);
  await sleep(2000);
  const afterRegen = await req('GET', `/admin/episodes/${EP3}/subtitles`, { admin: true });
  show('GET /admin/episodes/EP3/subtitles after the regeneration', afterRegen);
  const ar3 = (afterRegen.json?.data?.tracks || []).filter((t) => t.lang === 'en');
  check('exactly one live en track after the regeneration', ar3.filter((t) => t.isLive).length === 1, ar3.map((t) => `${t.source}:${t.isLive}`));
  check('the live en track is still my upload', ar3.some((t) => t.id === u3.trackId && t.isLive), ar3.map((t) => `${t.id === u3.trackId ? 'MINE' : t.source}:${t.isLive}`));
  const servedAfter = await req('GET', `/episodes/${EP3}/captions/en`, { token: tok });
  show('GET /episodes/EP3/captions/en after the regeneration', servedAfter);
  check('the regeneration did not replace what is served', servedAfter.text.includes('EN-LINE-1'), servedAfter.text.slice(0, 160));

  // ---- 11. the migration survives a restart on the same DB ----
  log('\n--- 11. restart on the same database (migration is idempotent) ---');
  const beforeCount = uploads((await req('GET', `/admin/episodes/${EP1}/subtitles`, { admin: true })).json?.data?.tracks || []).length;
  child.kill('SIGTERM');
  await sleep(800);
  port = await freePort(); BASE = `http://127.0.0.1:${port}`; API = `${BASE}/api/v1`;
  boot();
  await health();
  log(`Server rebooted on ${BASE} (same DB)`);
  const afterRestart = await req('GET', `/admin/episodes/${EP1}/subtitles`, { admin: true });
  show(`GET /admin/episodes/${EP1}/subtitles after restart`, afterRestart);
  const tr2 = afterRestart.json?.data?.tracks || [];
  check('upload versions survived the restart', uploads(tr2).length === beforeCount, { before: beforeCount, after: uploads(tr2).length });
  check('the live zh version is still the live one', tr2.some((t) => t.id === zh2.trackId && t.isLive), tr2.filter((t) => t.lang === 'zh').map((t) => `${t.id === zh2.trackId ? 'MINE' : t.id}:${t.isLive}`));
  const served5 = await req('GET', `/episodes/${EP1}/captions/zh`, { token: tok });
  check('serving survives the restart', served5.status === 200 && served5.text.includes('ZH-V2-LINE-1'), served5.text.slice(0, 120));
} catch (e) {
  failures += 1;
  log('EXCEPTION ' + (e && e.stack ? e.stack : e));
  if (serverLog) log('--- server log ---\n' + serverLog.slice(-4000));
} finally {
  try { child && child.kill('SIGTERM'); } catch { /* ignore */ }
  log(`\n==== ${failures === 0 ? 'ALL CHECKS PASSED' : failures + ' CHECK(S) FAILED'} ====`);
  fs.writeFileSync(path.join(BACKEND, 'test', 'LAST_RUN_SUBTITLE.txt'), lines.join('\n') + '\n');
  process.exit(failures === 0 ? 0 : 1);
}
