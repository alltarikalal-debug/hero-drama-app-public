// HERO DRAMA / app contract gate (WS0).
//
// This is the gate every workstream runs before merging: it asserts the exact
// response shapes the Flutter client parses. A change that renames a field,
// changes a type, or leaks a field the app must not see fails here instead of
// failing on a phone weeks later.
//
// Plain node, no dependencies. Boots the real server on a random port with a
// temp database, builds its own fixture through the admin API (so it does not
// depend on whatever the seed happens to contain), then checks shapes.
//
//   node test/stream-app-contract.mjs      -> exit 0 when every case passes
//
// It writes its own output to test/CONTRACT_RUN.txt.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createTestDatabase, dropTestDatabase, testDatabaseEnv } from './lib/mysql-test-db.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const ADMIN_TOKEN = 'contract-admin-token-123';
const OUT_FILE = path.join(__dirname, 'CONTRACT_RUN.txt');

const lines = [];
function log(...a) { const s = a.join(' '); lines.push(s); console.log(s); }

let passed = 0; const failures = [];
async function contract(name, fn) {
  try { await fn(); passed++; log(`PASS ${name}`); }
  catch (e) { failures.push(`${name}: ${e.message}`); log(`FAIL ${name} -- ${e.message}`); }
}
function assert(cond, msg) { if (!cond) throw new Error(msg || 'assertion failed'); }
function isStr(v, msg) { assert(typeof v === 'string' && v.length > 0, `${msg}: expected non-empty string, got ${JSON.stringify(v)}`); }
function isNum(v, msg) { assert(typeof v === 'number' && Number.isFinite(v), `${msg}: expected number, got ${JSON.stringify(v)}`); }
function isBool(v, msg) { assert(typeof v === 'boolean', `${msg}: expected boolean, got ${JSON.stringify(v)}`); }
function isArr(v, msg) { assert(Array.isArray(v), `${msg}: expected array, got ${JSON.stringify(v)}`); }
function hasKeys(obj, keys, where) {
  assert(obj && typeof obj === 'object', `${where}: expected object`);
  const missing = keys.filter((k) => !(k in obj));
  assert(missing.length === 0, `${where}: missing ${missing.join(', ')}`);
}
/** Every key anywhere in the payload: catches a field the app must never receive. */
function allKeys(value, out = new Set()) {
  if (Array.isArray(value)) { for (const v of value) allKeys(v, out); return out; }
  if (value && typeof value === 'object') { for (const [k, v] of Object.entries(value)) { out.add(k); allKeys(v, out); } }
  return out;
}
function freePort() {
  return new Promise((resolve, reject) => {
    const srv = net.createServer();
    srv.on('error', reject);
    srv.listen(0, '127.0.0.1', () => { const p = srv.address().port; srv.close(() => resolve(p)); });
  });
}
// Its own MySQL database per run, dropped at the end. DB_NAME is never inherited.
const dbName = await createTestDatabase('contract');
const port = await freePort();
const child = spawn(process.execPath, [path.join(BACKEND, 'src', 'server.js')], {
  cwd: BACKEND,
  env: { ...process.env, PORT: String(port), ...testDatabaseEnv(dbName), FIREBASE_AUTH_DEV: '1', ADMIN_TOKEN, JWT_SECRET: 'contract-jwt-secret-123' },
  stdio: ['ignore', 'pipe', 'pipe'],
});
let serverLog = '';
child.stdout.on('data', (d) => { serverLog += d; });
child.stderr.on('data', (d) => { serverLog += d; });
const base = `http://127.0.0.1:${port}/api/v1`;

async function req(method, urlPath, { token, admin, body } = {}) {
  const headers = { 'Content-Type': 'application/json', 'X-Platform': 'android', 'X-App-Version': '1.0.0', 'X-Device-Id': 'contract-device', 'X-Locale': 'ar' };
  if (token) headers.Authorization = `Bearer ${token}`;
  if (admin) headers['X-Admin-Token'] = ADMIN_TOKEN;
  const res = await fetch(base + urlPath, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* keep raw */ }
  return { status: res.status, json, text };
}

async function waitForServer() {
  const deadline = Date.now() + 20000;
  while (Date.now() < deadline) {
    try { const r = await fetch(`http://127.0.0.1:${port}/health`); if (r.ok) return; } catch { /* not up yet */ }
    await new Promise((r) => setTimeout(r, 150));
  }
  throw new Error('server did not boot in 20s:\n' + serverLog);
}

let exitCode = 1;
try {
  await waitForServer();
  log(`Contract gate against http://127.0.0.1:${port} (MySQL database ${dbName})`);

  // ---------- fixture through the admin API ----------
  const genre = await req('POST', '/admin/genres', { admin: true, body: { slug: 'contract-genre', name: 'Contract Genre', sortOrder: 1 } });
  assert(genre.status === 201, `genre create ${genre.status} ${genre.text}`);
  const series = await req('POST', '/admin/series', {
    admin: true,
    body: { title: 'Contract Series', slug: 'contract-series', genreId: genre.json.data.id, releaseYear: 2026, language: 'ar', totalSeasons: 1, totalEpisodes: 2, isHot: true, tags: ['contract'] },
  });
  assert(series.status === 201, `series create ${series.status} ${series.text}`);
  const seriesId = series.json.data.id;
  const freeEp = await req('POST', '/admin/episodes', { admin: true, body: { seriesId, episodeNumber: 1, title: 'Free One', videoUrl: 'https://cdn.example.com/free.mp4', isFree: true, coinCost: 0, durationSeconds: 120 } });
  const paidEp = await req('POST', '/admin/episodes', { admin: true, body: { seriesId, episodeNumber: 50, title: 'Paid Fifty', videoUrl: 'https://cdn.example.com/paid.mp4', isFree: false, coinCost: 60, durationSeconds: 130 } });
  assert(freeEp.status === 201 && paidEp.status === 201, `episode create ${freeEp.status}/${paidEp.status}`);

  // ---------- envelope ----------
  await contract('envelope: success is { data } and carries no error key', async () => {
    const r = await req('GET', '/config');
    assert(r.status === 200, `status ${r.status}`);
    hasKeys(r.json, ['data'], 'body');
    assert(!('error' in r.json), 'success body must not carry an error key');
  });

  await contract('envelope: failure is { error: { code, message } } with a string code', async () => {
    // No token on purpose: this case must not depend on test order. An unknown
    // path is either 401 (auth gate) or 404 (routing), and both must use the
    // same error envelope.
    const r = await req('GET', '/no-such-endpoint-xyz');
    assert(r.status === 401 || r.status === 404, `status ${r.status}`);
    hasKeys(r.json, ['error'], 'body');
    isStr(r.json.error.code, 'error.code');
    isStr(r.json.error.message, 'error.message');
    assert(!('data' in r.json), 'error body must not carry data');
  });

  // ---------- config ----------
  await contract('GET /config: maintenanceMode, features, economy, push, brand, player', async () => {
    const { status, json } = await req('GET', '/config');
    assert(status === 200, `status ${status}`);
    const d = json.data;
    isBool(d.maintenanceMode, 'maintenanceMode');
    assert(d.features && typeof d.features === 'object', 'features must be an object');
    isNum(d.economy.episodeUnlockCoinCost, 'economy.episodeUnlockCoinCost');
    assert('oneSignalAppId' in d.push, 'push.oneSignalAppId must exist (may be null)');
    assert(d.brand && typeof d.brand === 'object', 'brand must be an object');
    assert(d.player && typeof d.player === 'object', 'player must be an object');
  });

  // ---------- auth ----------
  let accessToken = null;
  let userId = null;
  await contract('POST /auth/firebase: tokens.accessToken, tokens.refreshToken, user.id string, isGuest bool', async () => {
    const r = await req('POST', '/auth/firebase', { body: { idToken: 'contract-user-token' } });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    const d = r.json.data;
    isStr(d.tokens.accessToken, 'tokens.accessToken');
    isStr(d.tokens.refreshToken, 'tokens.refreshToken');
    isStr(d.user.id, 'user.id');
    isBool(d.user.isGuest, 'user.isGuest');
    isNum(d.user.coinBalance, 'user.coinBalance');
    accessToken = d.tokens.accessToken;
    userId = d.user.id;
  });

  // ---------- catalogue ----------
  await contract('GET /home: sections[] with id/slug/title/sectionType/series[]', async () => {
    const { status, json } = await req('GET', '/home', { token: accessToken });
    assert(status === 200, `status ${status}`);
    isArr(json.data.sections, 'sections');
    const s = json.data.sections[0];
    hasKeys(s, ['id', 'slug', 'title', 'sectionType', 'series'], 'sections[0]');
    isArr(s.series, 'sections[0].series');
  });

  await contract('GET /series/:id: every field the app reads, with its type', async () => {
    const { status, json } = await req('GET', `/series/${seriesId}`, { token: accessToken });
    assert(status === 200, `status ${status} ${json && JSON.stringify(json).slice(0, 200)}`);
    const s = json.data.series || json.data;
    hasKeys(s, ['id', 'slug', 'title', 'coverImageUrl', 'heroImageUrl', 'genreId', 'genreName', 'releaseYear', 'totalEpisodes', 'totalSeasons',
      // viewCount is NOT here: the app's SeriesModel never parses it (the bundled mock
      // keeps its own local count for sorting its sample data). It is the operator's
      // number and lives on GET /admin/series only.
      'language', 'dubLanguages', 'isVipOnly', 'isNew', 'isHot', 'isCompleted', 'isDubbed', 'likeCount', 'ratingAvg', 'ratingCount',
      'rankScore', 'tags', 'titleAr', 'titleEn', 'synopsisAr', 'synopsisEn'], 'series');
    isStr(s.id, 'series.id'); isStr(s.slug, 'series.slug'); isStr(s.title, 'series.title');
    isNum(s.releaseYear, 'series.releaseYear'); isNum(s.totalEpisodes, 'series.totalEpisodes'); isNum(s.totalSeasons, 'series.totalSeasons');
    isArr(s.dubLanguages, 'series.dubLanguages'); isArr(s.tags, 'series.tags');
    isBool(s.isVipOnly, 'series.isVipOnly'); isBool(s.isNew, 'series.isNew'); isBool(s.isHot, 'series.isHot');
    isBool(s.isCompleted, 'series.isCompleted'); isBool(s.isDubbed, 'series.isDubbed');
    isNum(s.likeCount, 'series.likeCount');
    isNum(s.ratingAvg, 'series.ratingAvg'); isNum(s.ratingCount, 'series.ratingCount'); isNum(s.rankScore, 'series.rankScore');
  });

  await contract('GET /series/:id/episodes: fields present and NO videoUrl anywhere', async () => {
    const { status, json } = await req('GET', `/series/${seriesId}/episodes`, { token: accessToken });
    assert(status === 200, `status ${status}`);
    isArr(json.data.episodes, 'episodes');
    assert(json.data.episodes.length === 2, `expected 2 episodes, got ${json.data.episodes.length}`);
    for (const ep of json.data.episodes) {
      hasKeys(ep, ['id', 'seriesId', 'seasonNumber', 'episodeNumber', 'title', 'thumbnailUrl', 'durationSeconds', 'isFree', 'coinCost', 'isVipOnly', 'isUnlocked'], 'episode');
      isStr(ep.id, 'episode.id'); isNum(ep.episodeNumber, 'episode.episodeNumber');
      isBool(ep.isFree, 'episode.isFree'); isNum(ep.coinCost, 'episode.coinCost'); isBool(ep.isUnlocked, 'episode.isUnlocked');
    }
    const keys = allKeys(json.data);
    assert(!keys.has('videoUrl'), 'episode lists must never contain videoUrl');
    assert(!keys.has('qualityUrls'), 'episode lists must never contain qualityUrls');
  });

  // ---------- playback + unlock ----------
  await contract('GET /episodes/:id/playback (free): absolute videoUrl the player can open', async () => {
    const { status, json } = await req('GET', `/episodes/${freeEp.json.data.id}/playback`, { token: accessToken });
    assert(status === 200, `status ${status} ${json && JSON.stringify(json).slice(0, 200)}`);
    isStr(json.data.videoUrl, 'playback.videoUrl');
    assert(/^https?:\/\//.test(json.data.videoUrl), `videoUrl must be absolute, got ${json.data.videoUrl}`);
  });

  await contract('GET /episodes/:id/playback (locked): 403, not a paid 200', async () => {
    const r = await req('GET', `/episodes/${paidEp.json.data.id}/playback`, { token: accessToken });
    assert(r.status === 403, `status ${r.status}`);
    isStr(r.json.error.code, 'error.code');
  });

  await contract('POST /episodes/:id/unlock with a short balance: 402 INSUFFICIENT_COINS', async () => {
    const r = await req('POST', `/episodes/${paidEp.json.data.id}/unlock`, { token: accessToken, body: {} });
    assert(r.status === 402, `status ${r.status} ${r.text}`);
    assert(r.json.error.code === 'INSUFFICIENT_COINS', `code ${r.json.error.code}`);
  });

  await contract('POST /episodes/:id/unlock with enough coins: success, coins, balance', async () => {
    const coins = await req('GET', '/me/coins', { token: accessToken });
    assert(coins.status === 200, `GET /me/coins ${coins.status}`);
    isNum(coins.json.data.balance, 'me.coins.balance');
    const grant = await req('POST', `/admin/users/${userId}/coins`, { admin: true, body: { amount: 100 } });
    assert(grant.status === 200, `grant ${grant.status} ${grant.text}`);
    const r = await req('POST', `/episodes/${paidEp.json.data.id}/unlock`, { token: accessToken, body: {} });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    isBool(r.json.data.success, 'unlock.success');
    isNum(r.json.data.coins, 'unlock.coins');
    isNum(r.json.data.balance, 'unlock.balance');
  });

  await contract('after unlock, playback returns videoUrl', async () => {
    const { status, json } = await req('GET', `/episodes/${paidEp.json.data.id}/playback`, { token: accessToken });
    assert(status === 200, `status ${status}`);
    isStr(json.data.videoUrl, 'playback.videoUrl');
  });

  // ---------- rewards ----------
  await contract('GET /rewards: balance, 7-day ladder, tasks, wheel, chests, watchTime, missions', async () => {
    const { status, json } = await req('GET', '/rewards', { token: accessToken });
    assert(status === 200, `status ${status}`);
    const d = json.data;
    isNum(d.coinBalance, 'rewards.coinBalance');
    isBool(d.claimedToday, 'rewards.claimedToday');
    isNum(d.currentDay, 'rewards.currentDay');
    isArr(d.days, 'rewards.days');
    assert(d.days.length === 7, `expected 7 days, got ${d.days.length}`);
    hasKeys(d.days[0], ['dayIndex', 'coins', 'claimed', 'isToday'], 'rewards.days[0]');
    isArr(d.tasks, 'rewards.tasks');
    hasKeys(d.tasks[0], ['slug', 'title', 'coins', 'completed', 'progress', 'target', 'eligible'], 'rewards.tasks[0]');
    hasKeys(d.wheel, ['enabled', 'spinsLeft', 'freeSpinsPerDay', 'segments', 'extraSpinCost'], 'rewards.wheel');
    isArr(d.chests, 'rewards.chests');
    hasKeys(d.watchTime, ['enabled', 'minutesToday', 'coinsPerBlock', 'blockMinutes', 'claimableCoins'], 'rewards.watchTime');
    isArr(d.missions, 'rewards.missions');
    isStr(d.referralCode, 'rewards.referralCode');
    isNum(d.xp, 'rewards.xp'); isNum(d.level, 'rewards.level');
  });

  await contract('GET /me/coins: numeric balance the app shows in the header', async () => {
    const { status, json } = await req('GET', '/me/coins', { token: accessToken });
    assert(status === 200, `status ${status}`);
    isNum(json.data.balance, 'me.coins.balance');
  });

  await contract('unknown path without a token is 401 (auth gate runs before routing)', async () => {
    const r = await req('GET', '/no-such-endpoint-xyz');
    assert(r.status === 401, `status ${r.status}`);
    isStr(r.json.error.code, 'error.code');
  });

  await contract('X-Locale / X-Platform / X-Device-Id headers are accepted, not rejected', async () => {
    const r = await req('GET', '/home', { token: accessToken });
    assert(r.status === 200, `status ${r.status}`);
  });
} catch (e) {
  failures.push('harness: ' + e.message);
  log('FATAL ' + e.message);
} finally {
  child.kill('SIGTERM');
  await new Promise((r) => setTimeout(r, 300));
  const summary = `\nSUMMARY: passed=${passed} failed=${failures.length}` + (failures.length ? `\nFAILURES:\n- ${failures.join('\n- ')}\nRESULT: FAILURES PRESENT` : '\nRESULT: ALL CONTRACT CASES PASS');
  log(summary);
  fs.writeFileSync(OUT_FILE, lines.join('\n') + '\n');
  try { await dropTestDatabase(dbName); } catch (e) { log(`WARN could not drop ${dbName}: ${e.message}`); }
  exitCode = failures.length === 0 ? 0 : 1;
  process.exit(exitCode);
}
