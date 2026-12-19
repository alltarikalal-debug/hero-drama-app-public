// HERO DRAMA / DramaNow backend integration tests.
// Plain node, no deps. Boots the real server on a random port with a TEMP
// database (DB_PATH env override supported by src/db.js), so data/app.db
// is never touched. Writes its own full output to test/LAST_RUN.txt.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

import { createTestDatabase, dropTestDatabase, testDatabaseEnv } from './lib/mysql-test-db.mjs';
import mysql from 'mysql2/promise';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const ADMIN_TOKEN = 'test-admin-token-123';
const OUT_FILE = path.join(__dirname, 'LAST_RUN.txt');

// The dashboard is a shell plus screens (admin split): "the dashboard says X" means
// any file the dashboard loads, not only index.html. index.html carries the shell and
// the styles, screens/*.html the markup, js/*.js the code. Read them all once, so a
// case cannot pass because the string it wants merely moved to a file it never opened.
const ADMIN_DIR = path.join(__dirname, '../public/admin');
const ADMIN_FILES = (() => {
  const out = ['index.html'];
  for (const sub of ['screens', 'js']) {
    const d = path.join(ADMIN_DIR, sub);
    if (fs.existsSync(d)) for (const f of fs.readdirSync(d).sort()) if (/\.(html|js)$/.test(f)) out.push(sub + '/' + f);
  }
  return out;
})();
const ADMIN_TEXT = ADMIN_FILES.map((f) => fs.readFileSync(path.join(ADMIN_DIR, f), 'utf8')).join('\n');

const lines = [];
function log(...args) {
  const s = args.join(' ');
  lines.push(s);
  console.log(s);
}

let passed = 0, failed = 0, gaps = 0;
const failures = [];
// Cases that are stale against a rule that was hardened after they were
// written. They run every time and print KNOWN-GAP with the reason; a case that
// starts passing again prints PASS and says the gap closed, so nobody has to
// remember to remove it. Listed in backend/README.md under "Known gaps".
const KNOWN_GAPS = new Map([
  // Empty on purpose: every case asserts the behaviour the server actually has.
  // A case that cannot be made deterministic goes here with a reason a reader can
  // act on, and the harness prints it as KNOWN-GAP on every run until it closes.
]);

async function testCase(num, name, fn) {
  try {
    await fn();
    passed++;
    log(KNOWN_GAPS.has(num) ? `PASS ${num}. ${name} -- the known gap has closed, remove it from KNOWN_GAPS` : `PASS ${num}. ${name}`);
  } catch (e) {
    if (KNOWN_GAPS.has(num)) {
      gaps++;
      log(`KNOWN-GAP ${num}. ${name} -- ${KNOWN_GAPS.get(num)}`);
      return;
    }
    failed++;
    failures.push(`${num}. ${name}: ${e.message}`);
    log(`FAIL ${num}. ${name} -- ${e.message}`);
  }
}
function assert(cond, msg) { if (!cond) throw new Error(msg || 'assertion failed'); }
function assertEq(actual, expected, msg) {
  if (actual !== expected) throw new Error(`${msg || 'not equal'} (expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)})`);
}

function freePort() {
  return new Promise((resolve, reject) => {
    const s = net.createServer();
    s.listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => resolve(p)); });
    s.on('error', reject);
  });
}

// MySQL replaced the temp SQLite file: every run gets its own database, dropped at the end.
// DB_NAME is never inherited from the environment.
const OPS_MEDIA_DIR = path.join(os.tmpdir(), 'ops-media-' + Date.now());
const dbName = await createTestDatabase('suite');
const port = await freePort();
const BASE = `http://127.0.0.1:${port}`;
const API = `${BASE}/api/v1`;

const child = spawn(process.execPath, [path.join(BACKEND, 'src', 'server.js')], {
  cwd: BACKEND,
  env: {
    ...process.env,
    PORT: String(port),
    ...testDatabaseEnv(dbName),
    FIREBASE_AUTH_DEV: '1',
    // The suite asserts against a catalogue that has episodes: the demo
    // catalogue (built-in SERIES, 10 episodes each). Without this the seed
    // takes data/library.json, which is metadata only and deliberately has no
    // episode rows (F8 / R12 H1), so every playability-filtered route is empty
    // and cases 6-8 fail on a correct server.
    USE_DEMO_DATA: '1',
    ADMIN_TOKEN,
    JWT_SECRET: 'test-jwt-secret-123',
    // The operations screen reads the bucket through the storage provider. A temp
    // directory with the local provider is a real bucket read (same interface,
    // same key layout) that the suite can write to and assert on.
    MEDIA_LOCAL_DIR: OPS_MEDIA_DIR,
  },
  stdio: ['ignore', 'pipe', 'pipe'],
});
let serverLog = '';
child.stdout.on('data', (d) => { serverLog += d; });
child.stderr.on('data', (d) => { serverLog += d; });

async function req(method, urlPath, { token, admin, adminToken, body, accept } = {}) {
  const headers = { 'Content-Type': 'application/json' };
  if (accept) headers.Accept = accept;
  if (token) headers.Authorization = `Bearer ${token}`;
  if (admin) headers['X-Admin-Token'] = ADMIN_TOKEN;
  if (adminToken !== undefined) headers['X-Admin-Token'] = adminToken;
  const res = await fetch(urlPath.startsWith('http') ? urlPath : API + urlPath, {
    method,
    headers,
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  let json = null;
  const text = await res.text();
  try { json = JSON.parse(text); } catch { /* keep null */ }
  return { status: res.status, json, text, headers: res.headers };
}

/** Read rows straight from the run's database (the suite inspects what the API wrote). */
async function sqlRows(sql, ...params) {
  const env = testDatabaseEnv(dbName);
  const conn = await mysql.createConnection({ host: env.DB_HOST, port: Number(env.DB_PORT), user: env.DB_USER, password: env.DB_PASSWORD, database: env.DB_NAME, allowPublicKeyRetrieval: true });
  try { const [rows] = await conn.query(sql, params); return rows; } finally { await conn.end(); }
}

async function sqlExec(sql, ...params) {
  const env = testDatabaseEnv(dbName);
  const conn = await mysql.createConnection({ host: env.DB_HOST, port: Number(env.DB_PORT), user: env.DB_USER, password: env.DB_PASSWORD, database: env.DB_NAME, allowPublicKeyRetrieval: true });
  try { const [res] = await conn.query(sql, params); return res; } finally { await conn.end(); }
}

async function waitForHealth() {
  for (let i = 0; i < 100; i++) {
    try {
      const r = await fetch(`${BASE}/health`);
      if (r.ok) return;
    } catch { /* not up yet */ }
    await new Promise((r) => setTimeout(r, 100));
  }
  throw new Error('server did not become healthy. Server log: ' + serverLog);
}

function hasKeyDeep(obj, key) {
  if (!obj || typeof obj !== 'object') return false;
  if (Object.prototype.hasOwnProperty.call(obj, key)) return true;
  return Object.values(obj).some((v) => hasKeyDeep(v, key));
}

// Shared state across cases
let user1, tokens1, user2, tokens2;
let seriesId, freeEp, lockedEp, lockedCost, vipSeriesId, vipEp;
let historySeriesId;

try {
  await waitForHealth();
  log(`Server booted on ${BASE} with MySQL database ${dbName}`);

  // 1. health/root responds. WS-WEB made / the public website, so the root only
  // answers the old health object to a client that asks for JSON. Anything that
  // monitors the root by fetching it without that header now gets a 302 to the
  // site, which is a change to a published behaviour and is asserted here rather
  // than left implicit: both paths are checked.
  await testCase(1, 'health/root responds', async () => {
    const h = await req('GET', `${BASE}/health`);
    assertEq(h.status, 200, 'GET /health status');
    assert(h.json && h.json.ok === true, 'health body ok:true');
    const r = await req('GET', `${BASE}/`, { accept: 'application/json' });
    assertEq(r.status, 200, 'GET / with Accept: application/json status');
    assert(r.json && r.json.ok === true, 'root body ok:true for a JSON client');
    const html = await fetch(`${BASE}/`, { redirect: 'manual' });
    assertEq(html.status, 302, 'GET / for a browser is the site redirect, not the health object');
  });

  // 2. dev firebase auth creates user + welcome coin bonus (30)
  await testCase(2, 'dev firebase auth creates user + welcome coin bonus (30)', async () => {
    const r = await req('POST', '/auth/firebase', { body: { idToken: 'test-user-one-token' } });
    assertEq(r.status, 200, 'auth status');
    assert(r.json.data.tokens.accessToken, 'accessToken present');
    assert(r.json.data.tokens.refreshToken, 'refreshToken present');
    assert(r.json.data.user && r.json.data.user.id, 'user present');
    user1 = r.json.data.user; tokens1 = r.json.data.tokens;
    assertEq(user1.coinBalance, 30, 'welcome bonus in auth response coinBalance');
    const coins = await req('GET', '/me/coins', { token: tokens1.accessToken });
    assertEq(coins.status, 200, 'GET /me/coins status');
    assertEq(coins.json.data.balance, 30, 'welcome bonus via GET /me/coins');
  });

  // 3. refresh flow
  await testCase(3, 'refresh flow: new tokens issued; old refresh token rejected', async () => {
    const oldRefresh = tokens1.refreshToken;
    const r = await req('POST', '/auth/refresh', { body: { refreshToken: oldRefresh } });
    assertEq(r.status, 200, 'refresh status');
    assert(r.json.data.tokens.accessToken, 'new accessToken present');
    assert(r.json.data.tokens.refreshToken, 'new refreshToken present');
    assert(r.json.data.tokens.refreshToken !== oldRefresh, 'refresh token rotated');
    tokens1 = r.json.data.tokens;
    const reuse = await req('POST', '/auth/refresh', { body: { refreshToken: oldRefresh } });
    assertEq(reuse.status, 401, 'old refresh token must be rejected');
  });

  // 4. categories
  await testCase(4, 'GET /categories returns genres with required fields', async () => {
    const r = await req('GET', '/categories');
    assertEq(r.status, 200, 'categories status');
    const genres = r.json.data.genres;
    assert(Array.isArray(genres) && genres.length > 0, 'genres non-empty array');
    for (const g of genres) {
      for (const f of ['id', 'slug', 'name']) assert(g[f], `genre missing field ${f}: ${JSON.stringify(g)}`);
    }
  });

  // 5. home sections shape
  await testCase(5, 'GET /home sections shape', async () => {
    const KNOWN = new Set(['featured_hero', 'series_carousel', 'ranking_list', 'new_releases', 'hot_grid', 'vertical_grid', 'genre_grid', 'for_you']); // for_you added in round 4 (computed per user in GET /home)
    const r = await req('GET', '/home');
    assertEq(r.status, 200, 'home status');
    const sections = r.json.data.sections;
    assert(Array.isArray(sections) && sections.length > 0, 'sections non-empty array');
    for (const s of sections) {
      assert(KNOWN.has(s.sectionType), `unknown sectionType: ${s.sectionType}`);
      assert(Array.isArray(s.series), `section ${s.slug} series is not an array`);
    }
  });

  // 6. discover filters
  await testCase(6, 'discover filters popular/latest/ranking all return series[]', async () => {
    for (const f of ['popular', 'latest', 'ranking']) {
      const r = await req('GET', `/discover?filter=${f}`);
      assertEq(r.status, 200, `discover ${f} status`);
      assert(Array.isArray(r.json.data.series) && r.json.data.series.length > 0, `discover ${f} series[] non-empty`);
    }
    const all = await req('GET', '/discover?filter=popular');
    seriesId = all.json.data.series[0].id;
    // Prefer a known non-VIP series for playback/unlock cases:
    const married = all.json.data.series.find((s) => s.slug === 'married-to-the-ceo');
    if (married) seriesId = married.id;
    const vip = all.json.data.series.find((s) => s.slug === 'vip-empire-of-desire');
    assert(vip, 'seeded VIP series present in discover');
    vipSeriesId = vip.id;
    historySeriesId = (all.json.data.series.find((s) => s.id !== seriesId) || all.json.data.series[0]).id;
  });

  // 7. search
  await testCase(7, 'search?q= returns matches', async () => {
    const r = await req('GET', '/search?q=CEO');
    assertEq(r.status, 200, 'search status');
    assert(Array.isArray(r.json.data.series) && r.json.data.series.length > 0, 'search returns matches');
    assert(r.json.data.series.some((s) => /CEO/i.test(s.title)), 'a match mentions CEO in title');
  });

  // 8. series detail shape
  await testCase(8, 'series detail shape', async () => {
    const r = await req('GET', `/series/${seriesId}`, { token: tokens1.accessToken });
    assertEq(r.status, 200, 'series detail status');
    const d = r.json.data;
    for (const k of ['series', 'cast', 'related', 'isFavorite', 'isFollowing', 'isLiked', 'resumeEpisodeNumber']) {
      assert(k in d, `detail missing key ${k}`);
    }
    assert(d.series && d.series.id === seriesId, 'series object matches');
    assert(Array.isArray(d.cast), 'cast is array');
    assert(Array.isArray(d.related), 'related is array');
    assert(typeof d.isFavorite === 'boolean' && typeof d.isFollowing === 'boolean' && typeof d.isLiked === 'boolean', 'flags are booleans');
  });

  // Episodes fixture for cases 9-14
  {
    const eps = await req('GET', `/series/${seriesId}/episodes`, { token: tokens1.accessToken });
    const list = eps.json.data.episodes;
    freeEp = list.find((e) => e.isFree);
    lockedEp = list.find((e) => !e.isFree && !e.isVipOnly);
    lockedCost = lockedEp ? lockedEp.coinCost : null;
    const vipEps = await req('GET', `/series/${vipSeriesId}/episodes`, { token: tokens1.accessToken });
    vipEp = vipEps.json.data.episodes[0];
  }

  // 9. episodes list contains NO videoUrl
  await testCase(9, 'episodes list contains NO videoUrl field anywhere', async () => {
    assert(freeEp && lockedEp, 'episode fixtures found');
    const r = await req('GET', `/series/${seriesId}/episodes`, { token: tokens1.accessToken });
    assertEq(r.status, 200, 'episodes status');
    assert(Array.isArray(r.json.data.episodes) && r.json.data.episodes.length > 0, 'episodes non-empty');
    assert(!hasKeyDeep(r.json, 'videoUrl'), 'videoUrl key found in episodes response');
    assert(!r.text.includes('"videoUrl"'), 'videoUrl string found in raw episodes response');
  });

  // 10. playback free episode
  await testCase(10, 'playback free episode -> 200 with videoUrl', async () => {
    const r = await req('GET', `/episodes/${freeEp.id}/playback`, { token: tokens1.accessToken });
    assertEq(r.status, 200, 'free playback status');
    assert(typeof r.json.data.videoUrl === 'string' && r.json.data.videoUrl.length > 0, 'videoUrl present');
  });

  // 11. playback locked coin episode -> 403
  await testCase(11, 'playback locked coin episode -> 403', async () => {
    const r = await req('GET', `/episodes/${lockedEp.id}/playback`, { token: tokens1.accessToken });
    assertEq(r.status, 403, 'locked playback status');
  });

  // 12. unlock with insufficient balance -> INSUFFICIENT_COINS
  await testCase(12, 'unlock with insufficient balance -> INSUFFICIENT_COINS', async () => {
    // Fresh user (welcome balance 30) spends it on one locked episode,
    // leaving balance 0, then tries another locked episode.
    const a = await req('POST', '/auth/firebase', { body: { idToken: 'test-user-two-token' } });
    assertEq(a.status, 200, 'user2 auth status');
    user2 = a.json.data.user; tokens2 = a.json.data.tokens;
    const eps = await req('GET', `/series/${seriesId}/episodes`, { token: tokens2.accessToken });
    const locked = eps.json.data.episodes.filter((e) => !e.isFree && !e.isVipOnly);
    assert(locked.length >= 2, 'need at least 2 locked episodes');
    const spend = await req('POST', `/episodes/${locked[0].id}/unlock`, { token: tokens2.accessToken });
    assertEq(spend.status, 200, 'user2 first unlock should succeed (spend welcome coins)');
    const bal = await req('GET', '/me/coins', { token: tokens2.accessToken });
    assert(bal.json.data.balance < locked[1].coinCost, `balance ${bal.json.data.balance} should be below cost ${locked[1].coinCost}`);
    const r = await req('POST', `/episodes/${locked[1].id}/unlock`, { token: tokens2.accessToken });
    assert(r.json.error && r.json.error.code === 'INSUFFICIENT_COINS', `expected INSUFFICIENT_COINS, got status ${r.status} body ${r.text}`);
  });

  // 13. admin grant -> unlock succeeds -> balance decreased -> playback 200
  await testCase(13, 'grant coins via admin -> unlock succeeds -> balance decreased by coinCost -> playback 200', async () => {
    const grant = await req('POST', `/admin/users/${user1.id}/coins`, { admin: true, body: { amount: 100 } });
    assertEq(grant.status, 200, 'admin grant status');
    const before = (await req('GET', '/me/coins', { token: tokens1.accessToken })).json.data.balance;
    const unlock = await req('POST', `/episodes/${lockedEp.id}/unlock`, { token: tokens1.accessToken });
    assertEq(unlock.status, 200, `unlock status (body ${unlock.text})`);
    assert(unlock.json.data.success === true, 'unlock success');
    const after = (await req('GET', '/me/coins', { token: tokens1.accessToken })).json.data.balance;
    assertEq(after, before - lockedCost, 'balance decreased by coinCost');
    const play = await req('GET', `/episodes/${lockedEp.id}/playback`, { token: tokens1.accessToken });
    assertEq(play.status, 200, 'playback after unlock status');
    assert(play.json.data.videoUrl, 'videoUrl after unlock');
  });

  // 14. VIP-only episode
  await testCase(14, 'VIP-only episode: 403 for non-VIP; admin sets VIP -> playback 200', async () => {
    assert(vipEp, 'VIP episode fixture found');
    const denied = await req('GET', `/episodes/${vipEp.id}/playback`, { token: tokens1.accessToken });
    assertEq(denied.status, 403, 'non-VIP playback of VIP episode');
    const setVip = await req('POST', `/admin/users/${user1.id}/vip`, { admin: true, body: { isVip: true } });
    assertEq(setVip.status, 200, 'admin set VIP status');
    const play = await req('GET', `/episodes/${vipEp.id}/playback`, { token: tokens1.accessToken });
    assertEq(play.status, 200, `VIP playback status (body ${play.text})`);
    assert(play.json.data.videoUrl, 'VIP videoUrl present');
  });

  // 15. checkin idempotent per day
  await testCase(15, 'checkin: first claim pays; second claim same day does NOT double-pay', async () => {
    const before = (await req('GET', '/me/coins', { token: tokens1.accessToken })).json.data.balance;
    const first = await req('POST', '/rewards/checkin', { token: tokens1.accessToken, body: {} });
    assertEq(first.status, 200, 'checkin status');
    assert(first.json.data.success === true && first.json.data.coins > 0, `first checkin pays (body ${first.text})`);
    const mid = (await req('GET', '/me/coins', { token: tokens1.accessToken })).json.data.balance;
    assertEq(mid, before + first.json.data.coins, 'balance increased by checkin coins');
    const second = await req('POST', '/rewards/checkin', { token: tokens1.accessToken, body: {} });
    assertEq(second.status, 200, 'second checkin status');
    assert(second.json.data.success === false || second.json.data.coins === 0, 'second checkin must not pay');
    const after = (await req('GET', '/me/coins', { token: tokens1.accessToken })).json.data.balance;
    assertEq(after, mid, 'balance unchanged after second checkin');
  });

  // 16. reward task complete once
  await testCase(16, 'reward task complete: once pays, second time does not', async () => {
    // rate_app is an honor task: nothing server-side can check a store rating, so it
    // pays nothing unless the owner offers honor tasks (see reward-proof.test.mjs).
    // This case is about one-shot semantics, so it turns that on for itself.
    await req('PATCH', '/admin/settings', { admin: true, body: { reward_honor_tasks: true } });
    const before = (await req('GET', '/me/coins', { token: tokens1.accessToken })).json.data.balance;
    const first = await req('POST', '/rewards/tasks/rate_app/complete', { token: tokens1.accessToken, body: {} });
    assertEq(first.status, 200, 'task complete status');
    assert(first.json.data.success === true && first.json.data.coins > 0, `first task completion pays (body ${first.text})`);
    const mid = (await req('GET', '/me/coins', { token: tokens1.accessToken })).json.data.balance;
    assertEq(mid, before + first.json.data.coins, 'balance increased by task coins');
    const second = await req('POST', '/rewards/tasks/rate_app/complete', { token: tokens1.accessToken, body: {} });
    assert(second.json.data.success === false || second.json.data.coins === 0, 'second task completion must not pay');
    const after = (await req('GET', '/me/coins', { token: tokens1.accessToken })).json.data.balance;
    assertEq(after, mid, 'balance unchanged after second task completion');
    await req('PATCH', '/admin/settings', { admin: true, body: { reward_honor_tasks: false } });
  });

  // 17. favorite -> my-list
  await testCase(17, 'favorite a series -> appears in GET /me/library/my-list', async () => {
    const fav = await req('POST', `/series/${seriesId}/favorite`, { token: tokens1.accessToken, body: { add: true } });
    assertEq(fav.status, 200, 'favorite status');
    const list = await req('GET', '/me/library/my-list', { token: tokens1.accessToken });
    assertEq(list.status, 200, 'my-list status');
    assert(Array.isArray(list.json.data.series) && list.json.data.series.some((s) => s.id === seriesId), 'favorited series in my-list');
  });

  // 18. watch-history -> history + continue
  await testCase(18, 'POST /me/watch-history -> appears in history and in continue (incomplete)', async () => {
    const eps = await req('GET', `/series/${historySeriesId}/episodes`, { token: tokens1.accessToken });
    const ep = eps.json.data.episodes[0];
    const post = await req('POST', '/me/watch-history', {
      token: tokens1.accessToken,
      body: { seriesId: historySeriesId, episodeId: ep.id, episodeNumber: ep.episodeNumber, positionSeconds: 30, durationSeconds: 100, completed: false },
    });
    assertEq(post.status, 200, 'watch-history POST status');
    const hist = await req('GET', '/me/library/history', { token: tokens1.accessToken });
    assertEq(hist.status, 200, 'history status');
    assert(Array.isArray(hist.json.data.history) && hist.json.data.history.some((h) => h.series && h.series.id === historySeriesId), 'series in history');
    const cont = await req('GET', '/me/library/continue', { token: tokens1.accessToken });
    assertEq(cont.status, 200, 'continue status');
    assert(Array.isArray(cont.json.data.history) && cont.json.data.history.some((h) => h.series && h.series.id === historySeriesId), 'series in continue');
  });

  // 19. notifications broadcast / read
  // The broadcast goes through POST /admin/push/send: D17 removed
  // /admin/notifications/broadcast, a second path for the same broadcast with
  // no caller, so this case now drives the one route the admin panel uses.
  await testCase(19, 'notifications: admin broadcast -> unread >=1 -> read -> unread 0', async () => {
    const bc = await req('POST', '/admin/push/send', { admin: true, body: { title: 'Test Broadcast XYZ', body: 'Hello testers' } });
    assertEq(bc.status, 200, 'broadcast status');
    const list = await req('GET', '/notifications', { token: tokens1.accessToken });
    assertEq(list.status, 200, 'notifications status');
    assert(list.json.data.items.some((n) => n.title === 'Test Broadcast XYZ'), 'broadcast visible to user');
    assert(list.json.data.unread >= 1, `unread >= 1 (got ${list.json.data.unread})`);
    const read = await req('POST', '/notifications/read', { token: tokens1.accessToken, body: {} });
    assertEq(read.status, 200, 'notifications/read status');
    const after = await req('GET', '/notifications', { token: tokens1.accessToken });
    assertEq(after.json.data.unread, 0, 'unread 0 after read-all');
  });

  // 20. admin genre create/delete, and the line between the two surfaces
  //
  // /categories feeds the app's chips, and a chip that opens an empty list is a
  // defect the viewer reads as "the filter is broken". So a genre is a chip only
  // once a published series carries it; the admin list is where a genre exists
  // before that. This asserts both, which is stricter than the old version - it
  // used to check that a brand new genre appeared in /categories immediately,
  // which is the behaviour that drew the empty Mafia chip.
  await testCase(20, 'admin genre create -> admin list -> not a chip until a published series uses it -> delete -> gone', async () => {
    const slug = 'test-genre-xyz';
    const create = await req('POST', '/admin/genres', { admin: true, body: { slug, name: 'Test Genre XYZ', description: 'Created by tests', sortOrder: 99 } });
    assert(create.status === 200 || create.status === 201, `genre create status ${create.status} (body ${create.text})`);
    const genreId = create.json.data.id;
    assert(genreId, 'created genre has id');
    const admin1 = await req('GET', '/admin/genres', { admin: true });
    assert(admin1.json.data.items.some((g) => g.slug === slug), 'new genre in the admin list');
    const cats1 = await req('GET', '/categories');
    assert(!cats1.json.data.genres.some((g) => g.slug === slug), 'a genre no published series carries is not a chip');
    const del = await req('DELETE', `/admin/genres/${genreId}`, { admin: true });
    assertEq(del.status, 200, 'genre delete status');
    const admin2 = await req('GET', '/admin/genres', { admin: true });
    assert(!admin2.json.data.items.some((g) => g.slug === slug), 'genre gone from the admin list after delete');
    const cats2 = await req('GET', '/categories');
    assert(!cats2.json.data.genres.some((g) => g.slug === slug), 'genre gone from /categories after delete');
  });

  // 21. admin stats
  await testCase(21, 'GET /admin/stats returns the counters', async () => {
    const r = await req('GET', '/admin/stats', { admin: true });
    assertEq(r.status, 200, 'stats status');
    for (const k of ['users', 'series', 'episodes', 'views', 'coinsGranted']) {
      assert(typeof r.json.data[k] === 'number', `stats counter ${k} is a number`);
    }
    assert(r.json.data.users >= 2 && r.json.data.series > 0 && r.json.data.episodes > 0, 'stats counters plausible');
  });

  // 22. admin auth rejection
  await testCase(22, 'admin endpoints reject missing/wrong X-Admin-Token (401)', async () => {
    const missing = await req('GET', '/admin/stats');
    assertEq(missing.status, 401, 'missing admin token -> 401');
    const wrong = await req('GET', '/admin/stats', { adminToken: 'wrong-token' });
    assertEq(wrong.status, 401, 'wrong admin token -> 401');
  });

  // ================= EXTENDED: full-control-panel admin surface =================
  let origSettings = null;
  const getSettings = async () => {
    const r = await req('GET', '/admin/settings', { admin: true });
    assertEq(r.status, 200, 'GET /admin/settings status');
    return r.json.data.settings;
  };
  const patchSettings = async (patch) => req('PATCH', '/admin/settings', { admin: true, body: patch });

  // 23. admin settings object
  await testCase(23, 'GET /admin/settings returns the settings object', async () => {
    origSettings = await getSettings();
    const s = origSettings;
    assert(s && typeof s === 'object', 'settings object present');
    assertEq(s.welcome_coin_bonus, 30, 'welcome_coin_bonus default');
    assertEq(s.episode_unlock_coin_cost, 30, 'episode_unlock_coin_cost default');
    assertEq(s.maintenance_mode, false, 'maintenance_mode default false');
    assert(['disabled', 'premium_content', 'all_playback'].includes(s.premium_playback_mode), `premium_playback_mode valid (got ${s.premium_playback_mode})`);
    assertEq(s.ads_enabled, true, 'ads_enabled default true');
    assert(Array.isArray(s.checkin_amounts) && s.checkin_amounts.length === 7 && s.checkin_amounts.every((n) => typeof n === 'number'), 'checkin_amounts is an array of 7 numbers');
  });

  // 24. episode_unlock_coin_cost setting drives unlock deduction
  await testCase(24, 'unlock price: the series bundle price wins over the flat setting, and an explicit coinCost wins over both', async () => {
    assert(origSettings, 'origSettings captured in case 23');
    let bundleEpId = null;
    let pricedEpId = null;
    try {
      const a = await req('POST', '/auth/firebase', { body: { idToken: 'test-user-three-token' } });
      assertEq(a.status, 200, 'user3 auth status');
      const t3 = a.json.data.tokens.accessToken;
      assertEq((await req('GET', '/me/coins', { token: t3 })).json.data.balance, 30, 'user3 starts with welcome balance 30');
      // The flat episode_unlock_coin_cost is only the last fallback: an episode with no
      // price of its own is priced by its series bundle (epPrice in src/routes.js), which
      // is why patching the setting does not move a bundled episode's price.
      const patch = await patchSettings({ episode_unlock_coin_cost: 5 });
      assertEq(patch.status, 200, `PATCH settings status (body ${patch.text})`);
      const ep = await req('POST', '/admin/episodes', {
        admin: true,
        body: { seriesId, episodeNumber: 99, title: 'Bundle Price Episode', videoUrl: 'https://example.com/bundle-price.mp4', isFree: false, coinCost: 0 },
      });
      assertEq(ep.status, 201, `admin episode create status (body ${ep.text})`);
      bundleEpId = ep.json.data.id;
      const list1 = await req('GET', `/series/${seriesId}/episodes`, { token: t3 });
      const made = list1.json.data.episodes.find((x) => x.id === bundleEpId);
      const bundlePrice = made.coinCost;
      assert(bundlePrice > 0, `the bundle price is positive (got ${bundlePrice})`);
      assert(bundlePrice !== 5, `the bundle price ignores the flat setting of 5 (got ${bundlePrice})`);
      const tooDear = await req('POST', `/episodes/${bundleEpId}/unlock`, { token: t3, body: {} });
      assertEq(tooDear.status, 402, 'an episode dearer than the balance is refused');
      assertEq(tooDear.json.error.code, 'INSUFFICIENT_COINS', 'INSUFFICIENT_COINS names the reason');
      assertEq((await req('GET', '/me/coins', { token: t3 })).json.data.balance, 30, 'balance untouched by the refusal');
      // An explicit coinCost wins over both the bundle price and the flat setting.
      const priced = await req('POST', '/admin/episodes', {
        admin: true,
        body: { seriesId, episodeNumber: 98, title: 'Explicit Price Episode', videoUrl: 'https://example.com/explicit-price.mp4', isFree: false, coinCost: 7 },
      });
      assertEq(priced.status, 201, `admin priced episode create status (body ${priced.text})`);
      pricedEpId = priced.json.data.id;
      const list2 = await req('GET', `/series/${seriesId}/episodes`, { token: t3 });
      assertEq(list2.json.data.episodes.find((x) => x.id === pricedEpId).coinCost, 7, 'the explicit coinCost is what the app is told');
      const unlock = await req('POST', `/episodes/${pricedEpId}/unlock`, { token: t3, body: {} });
      assertEq(unlock.status, 200, `unlock status (body ${unlock.text})`);
      assertEq(unlock.json.data.coins, 7, 'unlock charged the explicit coinCost 7');
      assertEq((await req('GET', '/me/coins', { token: t3 })).json.data.balance, 23, 'balance math: 30 - 7 = 23');
    } finally {
      await patchSettings({ episode_unlock_coin_cost: origSettings.episode_unlock_coin_cost });
      if (bundleEpId) await req('DELETE', `/admin/episodes/${bundleEpId}`, { admin: true });
      if (pricedEpId) await req('DELETE', `/admin/episodes/${pricedEpId}`, { admin: true });
    }
    const restored = await getSettings();
    assertEq(restored.episode_unlock_coin_cost, origSettings.episode_unlock_coin_cost, 'unlock cost setting restored');
  });

  // 25. checkin_amounts setting reflected in GET /rewards for a new user
  await testCase(25, 'PATCH checkin_amounts day-1=77 -> new user GET /rewards days[0].coins == 77; restored after', async () => {
    assert(origSettings, 'origSettings captured in case 23');
    const patched = [...origSettings.checkin_amounts];
    patched[0] = 77;
    try {
      const patch = await patchSettings({ checkin_amounts: patched });
      assertEq(patch.status, 200, `PATCH checkin_amounts status (body ${patch.text})`);
      const a = await req('POST', '/auth/firebase', { body: { idToken: 'test-user-four-token' } });
      assertEq(a.status, 200, 'user4 auth status');
      const rewards = await req('GET', '/rewards', { token: a.json.data.tokens.accessToken });
      assertEq(rewards.status, 200, 'GET /rewards status');
      assert(Array.isArray(rewards.json.data.days) && rewards.json.data.days.length === 7, 'rewards days[7]');
      assertEq(rewards.json.data.days[0].coins, 77, 'days[0].coins reflects patched checkin_amounts');
    } finally {
      await patchSettings({ checkin_amounts: origSettings.checkin_amounts });
    }
    const restored = await getSettings();
    assertEq(restored.checkin_amounts[0], origSettings.checkin_amounts[0], 'checkin_amounts restored');
  });

  // 26. maintenance mode
  await testCase(26, 'maintenance mode: app endpoints 503, admin still 200, restore -> app works again', async () => {
    try {
      const on = await patchSettings({ maintenance_mode: true });
      assertEq(on.status, 200, `PATCH maintenance on status (body ${on.text})`);
      assertEq(on.json.data.settings.maintenance_mode, true, 'maintenance_mode on');
      const withToken = await req('GET', '/categories', { token: tokens1.accessToken });
      assertEq(withToken.status, 503, 'GET /categories (user token) during maintenance');
      assert(withToken.json && withToken.json.error && withToken.json.error.code, '503 has error envelope');
      const noToken = await req('GET', '/categories');
      assertEq(noToken.status, 503, 'GET /categories (unauthenticated) during maintenance');
      const adminStats = await req('GET', '/admin/stats', { admin: true });
      assertEq(adminStats.status, 200, 'admin endpoints still respond during maintenance');
    } finally {
      await patchSettings({ maintenance_mode: false });
    }
    const after = await req('GET', '/categories', { token: tokens1.accessToken });
    assertEq(after.status, 200, 'GET /categories works again after maintenance off');
  });

  // 27. reward tasks admin CRUD
  await testCase(27, 'reward tasks admin CRUD: create -> visible in GET /rewards -> delete -> gone', async () => {
    const slug = 'test_task_xyz';
    const create = await req('POST', '/admin/reward-tasks', {
      admin: true,
      // actionType must be one the server can check, or the task is not offered at all
      // (reward-proof.test.mjs covers that side). collect_series reads user_series.
      body: { slug, title: 'Test Task XYZ', description: 'Created by tests', coins: 15, actionType: 'collect_series', target: 1, sortOrder: 99 },
    });
    assert(create.status === 200 || create.status === 201, `task create status ${create.status} (body ${create.text})`);
    const rewards1 = await req('GET', '/rewards', { token: tokens1.accessToken });
    assert(rewards1.json.data.tasks.some((t) => t.slug === slug), 'created task appears in GET /rewards tasks');
    const del = await req('DELETE', `/admin/reward-tasks/${slug}`, { admin: true });
    assertEq(del.status, 200, `task delete status (body ${del.text})`);
    const rewards2 = await req('GET', '/rewards', { token: tokens1.accessToken });
    assert(!rewards2.json.data.tasks.some((t) => t.slug === slug), 'task gone from GET /rewards after delete');
  });

  // 28. broadcast list in admin
  await testCase(28, 'GET /admin/notifications includes the broadcast from case 19', async () => {
    const r = await req('GET', '/admin/notifications', { admin: true });
    assertEq(r.status, 200, `admin notifications status (body ${r.text.slice(0, 200)})`);
    const items = r.json.data.items || r.json.data.notifications || [];
    assert(Array.isArray(items) && items.some((n) => n.title === 'Test Broadcast XYZ'), 'broadcast listed in admin notifications');
  });

  // 29. admin transactions include the case-13 coin grant
  await testCase(29, 'GET /admin/transactions includes the coin-grant transaction from case 13', async () => {
    const r = await req('GET', '/admin/transactions?limit=200', { admin: true });
    assertEq(r.status, 200, `admin transactions status (body ${r.text.slice(0, 200)})`);
    const items = r.json.data.items || [];
    assert(Array.isArray(items) && items.length > 0, 'transactions non-empty');
    assert(items.some((t) => t.userId === user1.id && t.amount === 100 && t.type === 'admin_adjust'),
      'admin_adjust +100 grant for user1 present in transactions');
  });

  // 30. premium_playback_mode all_playback gates even free episodes
  await testCase(30, 'premium_playback_mode=all_playback -> free playback 403 for non-VIP; back to disabled -> 200; original restored', async () => {
    assert(origSettings, 'origSettings captured in case 23');
    // user2 is a non-VIP user (case 12); user1 was made VIP in case 14.
    try {
      const on = await patchSettings({ premium_playback_mode: 'all_playback' });
      assertEq(on.status, 200, `PATCH all_playback status (body ${on.text})`);
      const denied = await req('GET', `/episodes/${freeEp.id}/playback`, { token: tokens2.accessToken });
      assertEq(denied.status, 403, 'free-episode playback for non-VIP under all_playback');
      const off = await patchSettings({ premium_playback_mode: 'disabled' });
      assertEq(off.status, 200, 'PATCH disabled status');
      const allowed = await req('GET', `/episodes/${freeEp.id}/playback`, { token: tokens2.accessToken });
      assertEq(allowed.status, 200, 'free-episode playback after returning to disabled');
      assert(allowed.json.data.videoUrl, 'videoUrl present after disabled');
    } finally {
      await patchSettings({ premium_playback_mode: origSettings.premium_playback_mode });
    }
    const restored = await getSettings();
    assertEq(restored.premium_playback_mode, origSettings.premium_playback_mode, 'premium_playback_mode restored to original');
  });

  // ================= PHASE 2: config / economy / captions =================
  const freshUser = async (tag) => {
    const a = await req('POST', '/auth/firebase', { body: { idToken: `phase2-${tag}-token` } });
    assertEq(a.status, 200, `fresh user ${tag} auth`);
    return a.json.data;
  };
  const balanceOf = async (token) => (await req('GET', '/me/coins', { token })).json.data.balance;
  const seriesEpisodes = async (token, sid) => (await req('GET', `/series/${sid}/episodes`, { token })).json.data.episodes;
  const postWatch = async (token, sid, ep, positionSeconds, durationSeconds = 1000) => {
    const r = await req('POST', '/me/watch-history', { token, body: { seriesId: sid, episodeId: ep.id, episodeNumber: ep.episodeNumber, positionSeconds, durationSeconds, completed: false } });
    assertEq(r.status, 200, 'watch-history post in phase2');
    return r;
  };

  // Watch credit is 1x server wall-clock (F6R) and a rewarded ad has a minimum dwell
  // (F6R), so both read the server's injectable dwell clock (src/clock.js). A test moves
  // that clock instead of waiting for it: POST /admin/clock/advance needs the admin token
  // and is refused when NODE_ENV=production, so nothing can tell a deployed server that
  // time passed. Day keys, sessions and daily caps keep using real time.
  const advanceClock = async (seconds) => {
    const r = await req('POST', '/admin/clock/advance', { admin: true, body: { seconds } });
    assertEq(r.status, 200, `clock advance (body ${r.text})`);
    return r.json.data;
  };
  // Watch `seconds` of one episode honestly: report position 0 (anchors the session and
  // credits nothing), let the server see `seconds` pass, then report the position that
  // earns exactly that much credit. The per-user daily budget then allows the full span.
  const watchHonestly = async (token, sid, ep, seconds) => {
    const dur = ep.durationSeconds || 0;
    await postWatch(token, sid, ep, 0);
    // The budget is per USER per day: credit can never exceed elapsed time plus one
    // grace. Advancing by the span plus the grace keeps every call fully creditable
    // however many episodes a case watches in a row.
    await advanceClock(seconds + 15);
    await postWatch(token, sid, ep, dur > 0 ? Math.min(dur, seconds) : seconds);
  };

  // 31. GET /config shape + settings PATCH reflects
  await testCase(31, 'GET /config shape (features/player/visual/economy) + PATCH player_pip=false reflects', async () => {
    const r = await req('GET', '/config');
    assertEq(r.status, 200, 'config status (no auth)');
    const c = r.json.data;
    assertEq(c.maintenanceMode, false, 'config maintenanceMode');
    assert(c.premiumPlaybackMode, 'config premiumPlaybackMode present');
    // The app reads these keys by exact name (camelCase) and falls back to true, so a
    // snake_case key here would be a flag the owner cannot turn off. See
    // backend/src/config-features.js and backend/test/config-feature-keys.mjs.
    for (const k of ['swipeNextEpisode', 'doubleTapSeek', 'longPress2x', 'edgeBrightnessVolume', 'speedMenu', 'qualitySelector', 'autoNext', 'bingeMode', 'pip', 'scrubChapters', 'skipIntro', 'lockControls', 'sleepTimer', 'shareMoment', 'captions', 'wheel', 'chests', 'missions', 'referrals', 'watchTime', 'ads', 'weatherEvents'])
      assertEq(typeof c.features[k], 'boolean', `config features.${k} is boolean`);
    // Two compatibility keys for one release, carrying the same values.
    assertEq(typeof c.features.paywall_daily_cap, 'boolean', 'config features.paywall_daily_cap is boolean (one release)');
    assertEq(typeof c.features.weather_events, 'boolean', 'config features.weather_events is boolean (one release)');
    assertEq(c.features.weather_events, c.features.weatherEvents, 'weather_events mirrors weatherEvents');
    assertEq(c.paywallDailyCap, c.features.paywall_daily_cap, 'the root paywallDailyCap matches the legacy key');
    assertEq(c.player.skipIntroWindowSeconds, 90, 'skipIntroWindowSeconds');
    assertEq(c.player.skipIntroToSeconds, 75, 'skipIntroToSeconds');
    assertEq(c.player.autoNextCountdownSeconds, 5, 'autoNextCountdownSeconds');
    assertEq(c.visual.defaultThemePreset, 6, 'defaultThemePreset');
    assertEq(c.visual.confettiEnabled, true, 'confettiEnabled');
    assertEq(c.economy.episodeUnlockCoinCost, 30, 'config episodeUnlockCoinCost');
    assertEq(c.economy.wheelFreeSpinsPerDay, 3, 'config wheelFreeSpinsPerDay');
    try {
      await patchSettings({ player_pip: false });
      const r2 = await req('GET', '/config');
      assertEq(r2.json.data.features.pip, false, 'features.pip reflects PATCH');
    } finally { await patchSettings({ player_pip: true }); }
  });

  // 32. wheel spin: three a day, no paid fourth, and the prize lands on settle
  await testCase(32, 'wheel: free spins exhaust at setting=1, fourth refused 429 DAILY_LIMIT_REACHED, prize lands on settle', async () => {
    const u = await freshUser('wheel');
    const t = u.tokens.accessToken;
    try {
      await patchSettings({ wheel_free_spins_per_day: 1 });
      const rw = await req('GET', '/rewards', { token: t });
      assertEq(rw.json.data.wheel.spinsLeft, 1, 'wheel spinsLeft starts at patched free/day');
      assert(Array.isArray(rw.json.data.wheel.segments) && rw.json.data.wheel.segments.length === 8, 'wheel segments in /rewards');
      const b0 = await balanceOf(t);
      const spin1 = await req('POST', '/rewards/wheel/spin', { token: t, body: {} });
      assertEq(spin1.status, 200, `free spin status (body ${spin1.text})`);
      assert(spin1.json.data.success === true && Number.isInteger(spin1.json.data.segmentIndex), 'spin shape success+segmentIndex');
      assertEq(spin1.json.data.spinsLeft, 0, 'free spins exhausted after 1 (setting=1)');
      assertEq(await balanceOf(t), b0, 'the prize is held while the wheel is turning');
      const settle1 = await req('POST', '/rewards/wheel/settle', { token: t, body: {} });
      assertEq(settle1.status, 200, `settle status (body ${settle1.text})`);
      assertEq(settle1.json.data.coins, spin1.json.data.coins, 'settle pays the segment the wheel stopped on');
      assertEq(await balanceOf(t), b0 + spin1.json.data.coins, 'the balance moves when the wheel stops');
      const settleAgain = await req('POST', '/rewards/wheel/settle', { token: t, body: {} });
      assertEq(settleAgain.json.data.coins, 0, 'a settled spin pays once');
      const b1 = await balanceOf(t);
      const spin2 = await req('POST', '/rewards/wheel/spin', { token: t, body: {} });
      assertEq(spin2.status, 429, 'the spin past the daily limit is refused, not sold');
      assertEq(spin2.json.error.code, 'DAILY_LIMIT_REACHED', '429 code DAILY_LIMIT_REACHED');
      assertEq(await balanceOf(t), b1, 'nothing is charged for the refused spin');
    } finally {
      await patchSettings({ wheel_free_spins_per_day: 3 });
    }
  });

  // 33. chests
  await testCase(33, 'chests: claim before unlock -> 403; watch 3 distinct episodes -> the 3-episode chest pays its advertised milestone; second -> 409', async () => {
    const u = await freshUser('chest');
    const t = u.tokens.accessToken;
    const early = await req('POST', '/rewards/chests/chest_3/claim', { token: t, body: {} });
    assertEq(early.status, 403, 'chest claim before unlock -> 403');
    assertEq(early.json.error.code, 'CHEST_LOCKED', 'CHEST_LOCKED code');
    const eps = await seriesEpisodes(t, seriesId);
    for (let i = 0; i < 3; i++) await watchHonestly(t, seriesId, eps[i], 30);
    const rw = await req('GET', '/rewards', { token: t });
    const chest = rw.json.data.chests.find((c) => c.id === 'chest_3');
    assert(chest && chest.unlocked === true && chest.claimed === false, 'chest_3 unlocked after 3 episodes');
    // The shipped ladder is 10/18/28/40 - rebalanced from 15/10/20/40 so it is strictly
    // increasing - so the claim must pay the milestone the server advertises, not a number
    // this case remembers.
    const ladder = rw.json.data.chests.map((c) => c.coins);
    assert(ladder.every((c, i) => i === 0 || c > ladder[i - 1]), `the chest ladder is strictly increasing (got ${ladder.join('/')})`);
    const b0 = await balanceOf(t);
    const claim = await req('POST', '/rewards/chests/chest_3/claim', { token: t, body: {} });
    assertEq(claim.status, 200, `chest claim status (body ${claim.text})`);
    assertEq(claim.json.data.coins, chest.coins, `chest_3 pays its advertised ${chest.coins}`);
    assertEq(await balanceOf(t), b0 + chest.coins, 'balance increased by chest coins');
    const again = await req('POST', '/rewards/chests/chest_3/claim', { token: t, body: {} });
    assertEq(again.status, 409, 'second chest claim -> 409');
  });

  // 34. watch-time claim + daily cap
  // NOTE (review fix): accrual is now server-verified — positions are clamped
  // to each episode's real durationSeconds and a per-episode daily high-water
  // mark applies, so the old single forged 600s report no longer works. This
  // case accrues honestly: 6 full episodes = 97+104+111+118+125+132 = 687s.
  await testCase(34, 'watch-time: >=10 min honest accrual -> claim pays 10; second claim pays 0; daily cap respected', async () => {
    const u = await freshUser('watchtime');
    const t = u.tokens.accessToken;
    const eps = await seriesEpisodes(t, seriesId);
    for (let i = 0; i < 6; i++) await watchHonestly(t, seriesId, eps[i], eps[i].durationSeconds);
    const rw = await req('GET', '/rewards', { token: t });
    assert(rw.json.data.watchTime.minutesToday >= 10, `minutesToday >= 10 (got ${rw.json.data.watchTime.minutesToday})`);
    assertEq(rw.json.data.watchTime.claimableCoins, 10, 'claimable = 1 block x 10 coins');
    const b0 = await balanceOf(t);
    const claim = await req('POST', '/rewards/watch-time/claim', { token: t, body: {} });
    assertEq(claim.status, 200, 'watch-time claim status');
    assertEq(claim.json.data.coins, 10, 'watch-time claim pays 10');
    assertEq(await balanceOf(t), b0 + 10, 'balance increased by watch-time coins');
    const second = await req('POST', '/rewards/watch-time/claim', { token: t, body: {} });
    assertEq(second.status, 200, 'second watch-time claim status (ad-style tolerance)');
    assert(second.json.data.success === false && second.json.data.coins === 0, 'second immediate claim pays 0');
    // Daily cap: cap=5, fresh user accrues a full block but can only claim 5.
    try {
      await patchSettings({ watch_time_daily_cap_coins: 5 });
      const u2 = await freshUser('watchcap');
      const t2 = u2.tokens.accessToken;
      const eps2 = await seriesEpisodes(t2, seriesId);
      for (let i = 0; i < 6; i++) await watchHonestly(t2, seriesId, eps2[i], eps2[i].durationSeconds);
      const rw2 = await req('GET', '/rewards', { token: t2 });
      assertEq(rw2.json.data.watchTime.claimableCoins, 5, 'claimable clamped to daily cap 5');
      const c2 = await req('POST', '/rewards/watch-time/claim', { token: t2, body: {} });
      assertEq(c2.json.data.coins, 5, 'claim pays capped 5');
    } finally { await patchSettings({ watch_time_daily_cap_coins: 100 }); }
  });

  // 35. missions
  await testCase(35, 'missions: watch_3_episodes progress 3 after 3 episodes; claim pays 20 once; second -> 409', async () => {
    const u = await freshUser('mission');
    const t = u.tokens.accessToken;
    const eps = await seriesEpisodes(t, seriesId);
    for (let i = 0; i < 3; i++) await watchHonestly(t, seriesId, eps[i], 30);
    const rw = await req('GET', '/rewards', { token: t });
    const ms = rw.json.data.missions.find((x) => x.slug === 'watch_3_episodes');
    assert(ms, 'watch_3_episodes mission listed');
    assertEq(ms.progress, 3, 'mission progress = 3');
    assertEq(ms.completed, true, 'mission completed flag');
    const b0 = await balanceOf(t);
    const claim = await req('POST', '/rewards/missions/watch_3_episodes/claim', { token: t, body: {} });
    assertEq(claim.status, 200, `mission claim status (body ${claim.text})`);
    assertEq(claim.json.data.coins, 20, 'mission pays 20');
    assertEq(await balanceOf(t), b0 + 20, 'balance increased by mission coins');
    const again = await req('POST', '/rewards/missions/watch_3_episodes/claim', { token: t, body: {} });
    assertEq(again.status, 409, 'second mission claim -> 409');
  });

  // 36. referrals
  await testCase(36, 'referral: B uses A code -> both +50; reuse -> 409; self-code -> 400', async () => {
    const a = await freshUser('ref-a');
    const meA = await req('GET', '/auth/me', { token: a.tokens.accessToken });
    const code = meA.json.data.user.referralCode;
    assert(code && code.startsWith('HD'), `referralCode present on /auth/me (got ${code})`);
    assert(typeof meA.json.data.user.xp === 'number' && typeof meA.json.data.user.level === 'number', 'user gains xp/level fields');
    const b = await freshUser('ref-b');
    const balA0 = await balanceOf(a.tokens.accessToken);
    const balB0 = await balanceOf(b.tokens.accessToken);
    const apply = await req('POST', '/auth/referral', { token: b.tokens.accessToken, body: { code } });
    assertEq(apply.status, 200, `referral apply status (body ${apply.text})`);
    assertEq(apply.json.data.coins, 50, 'referee bonus 50');
    assertEq(await balanceOf(b.tokens.accessToken), balB0 + 50, 'referee balance +50');
    assertEq(await balanceOf(a.tokens.accessToken), balA0 + 50, 'referrer balance +50');
    const reuse = await req('POST', '/auth/referral', { token: b.tokens.accessToken, body: { code } });
    assertEq(reuse.status, 409, 'referral reuse -> 409');
    const c = await freshUser('ref-c');
    const meC = await req('GET', '/auth/me', { token: c.tokens.accessToken });
    const self = await req('POST', '/auth/referral', { token: c.tokens.accessToken, body: { code: meC.json.data.user.referralCode } });
    assertEq(self.status, 400, 'self-code -> 400');
  });

  // 37. event multiplier on checkin
  await testCase(37, 'event multiplier x2 (admin-created, active now) doubles checkin; deactivated after', async () => {
    const s = await getSettings();
    const base = s.checkin_amounts[0];
    const nowIso = new Date().toISOString();
    const ev = await req('POST', '/admin/events', { admin: true, body: { name: 'Test Double Event', multiplier: 2, startsAt: new Date(Date.now() - 60000).toISOString(), endsAt: new Date(Date.now() + 3600000).toISOString(), active: true } });
    assertEq(ev.status, 201, `event create status (body ${ev.text})`);
    const evId = ev.json.data.id;
    try {
      const u = await freshUser('event');
      const t = u.tokens.accessToken;
      const rw = await req('GET', '/rewards', { token: t });
      assert(rw.json.data.activeEvent && rw.json.data.activeEvent.multiplier === 2, 'activeEvent exposed in /rewards');
      const ci = await req('POST', '/rewards/checkin', { token: t, body: {} });
      assertEq(ci.status, 200, 'checkin under event status');
      // Fresh user: level 1 (+0), streakBeforeToday 0 (+0) -> expected = base * 2.
      assertEq(ci.json.data.coins, base * 2, `checkin doubled: base ${base} x2 = ${base * 2} (got ${ci.json.data.coins}, now ${nowIso})`);
    } finally {
      const off = await req('PATCH', `/admin/events/${evId}`, { admin: true, body: { active: false } });
      assertEq(off.status, 200, 'event deactivate status');
    }
    const u2 = await freshUser('event-off');
    const rw2 = await req('GET', '/rewards', { token: u2.tokens.accessToken });
    assertEq(rw2.json.data.activeEvent, null, 'activeEvent null after deactivation');
  });

  // 38. caption generation is gone: the endpoint 404s and starts nothing
  let captionEpId = null;
  await testCase(38, 'captions: generate endpoint is gone (404) and creates no job or track', async () => {
    captionEpId = freeEp.id;
    const gen = await req('POST', `/admin/episodes/${captionEpId}/captions/generate`, { admin: true, body: {} });
    assertEq(gen.status, 404, `caption generate is gone (got ${gen.status})`);
    const adm = await req('GET', '/admin/captions', { admin: true });
    const jobs = (adm.json.data.jobs || []).filter((x) => x.episodeId === captionEpId);
    assertEq(jobs.length, 0, 'no caption job created for the episode');
    const matrix = (adm.json.data.episodes || []).find((e) => e.episodeId === captionEpId);
    assertEq(matrix ? matrix.tracks.length : 0, 0, 'no caption track created');
    const list = await req('GET', `/episodes/${captionEpId}/captions`, { token: tokens1.accessToken });
    assertEq(list.status, 200, 'captions list status');
    assertEq(list.json.data.languages.length, 0, 'no language listed before an upload');
    assert(!list.text.includes('videoUrl'), 'captions list response must NOT contain videoUrl anywhere');
  });

  // 39. an uploaded track goes live and playback reports it
  const srtB64 = (str) => Buffer.from(str, 'utf8').toString('base64');
  const EN_SRT_TEST = '1\n00:00:01,000 --> 00:00:03,000\nEN-LINE-1\n\n2\n00:00:04,000 --> 00:00:06,000\nEN-LINE-2\n';
  await testCase(39, 'captions: uploaded en track goes live, playback lists en, raw VTT served; quality ladder honest with and without renditions', async () => {
    assert(captionEpId, 'caption episode from case 38');
    const up = await req('POST', `/admin/episodes/${captionEpId}/subtitles`, { admin: true, body: { lang: 'en', filename: 'e.en.srt', dataBase64: srtB64(EN_SRT_TEST) } });
    assertEq(up.status, 200, `upload status (body ${up.text.slice(0, 200)})`);
    assertEq(up.json.data.cueCount, 2, 'cue count from the upload');
    assertEq(up.json.data.isLive, true, 'the first track for a language goes live');
    const r = await req('GET', `/episodes/${captionEpId}/playback`, { token: tokens1.accessToken });
    assertEq(r.status, 200, 'playback status');
    assert(r.json.data.captionLanguages.includes('en'), `captionLanguages includes en (got ${JSON.stringify(r.json.data.captionLanguages)})`);
    // What the route guarantees with no measured ladder: exactly one entry, the
    // file itself, labelled `source` and pointing at the resolved videoUrl. This
    // used to assert four labels (1080p,720p,480p,360p) against an episode that
    // carries no renditions - a wish about transcodes we do not produce, and a
    // payload that would have been four labels on one file if it had passed.
    assert(Array.isArray(r.json.data.qualities), 'qualities is an array');
    assertEq(r.json.data.qualities.length, 1, `one entry with no measured ladder (got ${JSON.stringify(r.json.data.qualities)})`);
    assertEq(r.json.data.qualities[0].label, 'source', 'the single entry is the source');
    assertEq(r.json.data.qualities[0].url, r.json.data.videoUrl, 'and it points at the resolved videoUrl');
    // The four-rendition case is kept, in a fixture that says that is what it is:
    // give the episode a real ladder and the payload must carry exactly those
    // labels, in ladder order, each on its own url - and nothing invented.
    const epRow = await sqlRows('SELECT qualityUrls FROM episodes WHERE id=?', captionEpId);
    const beforeLadder = epRow.length ? epRow[0].qualityUrls : null;
    try {
      const ladder = {
        '1080p': 'https://cdn.example.test/e/1080.mp4',
        '720p': 'https://cdn.example.test/e/720.mp4',
        '480p': 'https://cdn.example.test/e/480.mp4',
        '360p': 'https://cdn.example.test/e/360.mp4',
      };
      await sqlExec('UPDATE episodes SET qualityUrls=? WHERE id=?', JSON.stringify(ladder), captionEpId);
      const r2 = await req('GET', `/episodes/${captionEpId}/playback`, { token: tokens1.accessToken });
      assertEq(r2.status, 200, 'playback status with a measured ladder');
      assertEq(r2.json.data.qualities.map((q) => q.label).join(','), '1080p,720p,480p,360p', 'quality labels come from the ladder, in ladder order');
      assertEq(r2.json.data.qualities.map((q) => q.url).join(','), Object.values(ladder).join(','), 'each label carries its own url');
    } finally {
      await sqlExec('UPDATE episodes SET qualityUrls=? WHERE id=?', beforeLadder, captionEpId);
    }
    const raw = await req('GET', `/episodes/${captionEpId}/captions/en`, { token: tokens1.accessToken });
    assertEq(raw.status, 200, 'raw caption status');
    assert((raw.headers.get('content-type') || '').includes('text/vtt'), `raw caption content-type text/vtt (got ${raw.headers.get('content-type')})`);
    assert(raw.text.startsWith('WEBVTT'), 'VTT first line is WEBVTT');
    assert(raw.text.includes('EN-LINE-1'), 'served VTT is the uploaded file');
  });

  // 40. admin DELETE caption track + captions_enabled=false hides languages
  await testCase(40, 'admin DELETE caption track -> gone from list; captions_enabled=false -> playback captionLanguages []', async () => {
    assert(captionEpId, 'caption episode from case 38');
    const adm = await req('GET', '/admin/captions', { admin: true });
    const epEntry = (adm.json.data.episodes || []).find((e) => e.episodeId === captionEpId);
    assert(epEntry, 'episode in admin captions');
    const enTrack = epEntry.tracks.find((tr) => tr.lang === 'en');
    assert(enTrack, 'en track present before delete');
    const del = await req('DELETE', `/admin/captions/${enTrack.id}`, { admin: true });
    assertEq(del.status, 200, 'delete caption track status');
    const list = await req('GET', `/episodes/${captionEpId}/captions`, { token: tokens1.accessToken });
    assert(!list.json.data.languages.some((l) => l.lang === 'en'), 'en track gone from list after delete');
    try {
      await patchSettings({ captions_enabled: false });
      const play = await req('GET', `/episodes/${captionEpId}/playback`, { token: tokens1.accessToken });
      assertEq(play.status, 200, 'playback status with captions disabled');
      assertEq(play.json.data.captionLanguages.length, 0, 'captionLanguages [] when captions disabled');
    } finally { await patchSettings({ captions_enabled: true }); }
  });

  // 41. creating an episode with a videoUrl invents nothing
  await testCase(41, 'captions: admin-create with videoUrl starts no job or track; provider settings are gone', async () => {
    const badAsr = await req('PATCH', '/admin/settings', { admin: true, body: { asr_provider: 'openai' } });
    assertEq(badAsr.status, 400, 'asr_provider is no longer a setting');
    const badMt = await req('PATCH', '/admin/settings', { admin: true, body: { mt_provider: 'deepl' } });
    assertEq(badMt.status, 400, 'mt_provider is no longer a setting');
    const badAuto = await req('PATCH', '/admin/settings', { admin: true, body: { captions_auto_generate: true } });
    assertEq(badAuto.status, 400, 'captions_auto_generate is no longer a setting');
    const ep = await req('POST', '/admin/episodes', { admin: true, body: { seriesId, episodeNumber: 98, title: 'Auto Caption Episode', description: 'An episode created by tests. The old demo ASR invented cues from this text.', videoUrl: 'https://example.com/auto-caption.mp4', isFree: true, coinCost: 0 } });
    assertEq(ep.status, 201, `episode create status (body ${ep.text})`);
    const newEpId = ep.json.data.id;
    try {
      await new Promise((r) => setTimeout(r, 1500));
      const adm = await req('GET', '/admin/captions', { admin: true });
      const job = (adm.json.data.jobs || []).find((j) => j.episodeId === newEpId);
      assert(!job, 'no caption job appears for a created episode');
      const matrix = (adm.json.data.episodes || []).find((e) => e.episodeId === newEpId);
      assertEq(matrix ? matrix.tracks.length : 0, 0, 'no caption track invented for a created episode');
      const served = await req('GET', `/episodes/${newEpId}/captions/ar`, { token: tokens1.accessToken });
      assertEq(served.status, 404, 'nothing served for ar on a created episode');
    } finally {
      await req('DELETE', `/admin/episodes/${newEpId}`, { admin: true });
    }
  });

  // 42. maintenance still 503s, /config exempt
  await testCase(42, 'maintenance: app endpoints 503 while GET /config still responds 200', async () => {
    try {
      await patchSettings({ maintenance_mode: true });
      const cfg = await req('GET', '/config');
      assertEq(cfg.status, 200, 'GET /config during maintenance');
      assertEq(cfg.json.data.maintenanceMode, true, 'config reports maintenanceMode true');
      const cats = await req('GET', '/categories', { token: tokens1.accessToken });
      assertEq(cats.status, 503, 'GET /categories during maintenance -> 503');
    } finally { await patchSettings({ maintenance_mode: false }); }
    const after = await req('GET', '/config');
    assertEq(after.json.data.maintenanceMode, false, 'maintenance off after restore');
  });

  // 69. the paid-episode price ladder is positional and slides with the free count
  await testCase(69, 'unlock ladder: 45/45/45 then 60/60/60 then 45 for everything after, at 10, 20 and 5 episodes, sliding with the free count', async () => {
    const mk = async (slug, n) => {
      const ser = await req('POST', '/admin/series', { admin: true, body: { slug, title: `Ladder ${slug}`, totalEpisodes: n } });
      assertEq(ser.status, 201, `series ${slug} status (body ${ser.text})`);
      const id = ser.json.data.id;
      for (let i = 1; i <= n; i++) {
        const ep = await req('POST', '/admin/episodes', { admin: true, body: { seriesId: id, episodeNumber: i, title: `E${i}`, videoUrl: `https://example.com/${slug}-${i}.mp4`, isFree: false, coinCost: 0 } });
        assertEq(ep.status, 201, `episode ${i} of ${slug} status (body ${ep.text.slice(0, 120)})`);
      }
      return id;
    };
    const prices = async (seriesId, n) => {
      const r = await req('GET', `/series/${seriesId}/episodes`, { token: tokens1.accessToken });
      assertEq(r.status, 200, `episodes list status (body ${r.text.slice(0, 120)})`);
      const eps = r.json.data.episodes.slice().sort((a, b) => a.episodeNumber - b.episodeNumber);
      assertEq(eps.length, n, 'episode count for the ladder series');
      return eps.map((e) => e.coinCost);
    };
    await patchSettings({ hero_json: { unlock: { freeEpisodes: 3, ladder: [45, 45, 45, 60, 60, 60, 45] } } });
    try {
      const s10 = await mk('ladder10', 10);
      assertEq((await prices(s10, 10)).join(','), '0,0,0,45,45,45,60,60,60,45', 'ten episodes with three free is his ladder exactly');
      const s20 = await mk('ladder20', 20);
      const p20 = await prices(s20, 20);
      assertEq(p20.slice(0, 9).join(','), '0,0,0,45,45,45,60,60,60', 'twenty episodes: same first nine');
      assertEq(p20.slice(9).join(','), Array(11).fill(45).join(','), 'a long series tails off at 45 instead of repeating the peak');
      const s5 = await mk('ladder5', 5);
      assertEq((await prices(s5, 5)).join(','), '0,0,0,45,45', 'five episodes uses only the first two paid prices');
      await patchSettings({ hero_json: { unlock: { freeEpisodes: 1, ladder: [45, 45, 45, 60, 60, 60, 45] } } });
      assertEq((await prices(s5, 5)).join(','), '0,45,45,45,60', 'the ladder slides with the free count');
      await patchSettings({ hero_json: { unlock: { freeEpisodes: 3, ladder: [10, 20] } } });
      const p10 = await prices(s10, 10);
      assertEq(p10.slice(3, 5).join(','), '10,20', 'the dashboard list is what prices the episodes');
      assertEq(p10.slice(5).join(','), Array(5).fill(20).join(','), 'after the list ends the last price repeats');
    } finally {
      await patchSettings({ hero_json: {} });
    }
  });

  // ================= PHASE 3: review-fix regression tests =================
  const emailToken = (email, sub) => {
    const b64u = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
    return `${b64u({ alg: 'none' })}.${b64u({ sub, email, name: email })}.sig`;
  };
  const watchRaw = (token, body) => req('POST', '/me/watch-history', { token, body });

  // 43. ad reward: settings amount is authoritative, daily cap enforced
  await testCase(43, 'ad reward: an instant claim is refused, then a session aged past the dwell pays the settings amount, cap 5/day', async () => {
    const u = await freshUser('ad');
    const t = u.tokens.accessToken;
    const b0 = await balanceOf(t);
    // F6R: a bare claim no longer pays, and a session younger than ad_min_watch_seconds
    // (15) cannot have played a whole ad.
    const instant = await req('POST', '/rewards/ad', { token: t, body: { amount: 9999 } });
    assertEq(instant.status, 403, 'a claim with no session token is refused');
    assertEq(instant.json.error.code, 'AD_TOKEN_INVALID', 'AD_TOKEN_INVALID names the missing proof');
    const young = await req('POST', '/rewards/ad/session', { token: t, body: {} });
    assertEq(young.status, 200, 'session status');
    assert(young.json.data.adToken, 'the session returns a single-use token');
    const tooFast = await req('POST', '/rewards/ad', { token: t, body: { adToken: young.json.data.adToken } });
    assertEq(tooFast.status, 403, 'an instant session->claim is refused');
    assertEq(tooFast.json.error.code, 'AD_TOO_FAST', 'AD_TOO_FAST names the dwell');
    // The refused claims paid nothing and spent no slot.
    assertEq(await balanceOf(t), b0, 'refusals paid nothing');
    for (let i = 0; i < 5; i++) {
      const sess = await req('POST', '/rewards/ad/session', { token: t, body: {} });
      assertEq(sess.status, 200, `ad session ${i + 1} status`);
      await advanceClock(30); // past ad_min_watch_seconds: an ad cannot play faster than that
      const r = await req('POST', '/rewards/ad', { token: t, body: { adToken: sess.json.data.adToken, amount: 9999 } });
      assertEq(r.status, 200, `ad claim ${i + 1} status (body ${r.text})`);
      assert(r.json.data.success === true && r.json.data.coins === 20, `ad ${i + 1} pays settings amount 20, not the client amount (got ${r.json.data.coins})`);
    }
    assertEq(await balanceOf(t), b0 + 100, 'balance +5x20 after 5 ad claims');
    const sixth = await req('POST', '/rewards/ad/session', { token: t, body: {} });
    assert(sixth.json.data.success === false && sixth.json.data.reason === 'AD_DAILY_CAP', 'the 6th ad is refused at the daily cap');
  });

  // 44. like transitions: repeat like does not inflate likeCount or missions
  await testCase(44, 'like: likeCount moves only on transitions (like,like,unlike,like)', async () => {
    const u = await freshUser('liker');
    const t = u.tokens.accessToken;
    const before = (await req('GET', `/series/${seriesId}`, { token: t })).json.data.series.likeCount;
    const like = (want) => req('POST', `/series/${seriesId}/like`, { token: t, body: { like: want } });
    assertEq((await like(true)).json.data.likeCount, before + 1, 'first like +1');
    assertEq((await like(true)).json.data.likeCount, before + 1, 'repeat like: no change');
    assertEq((await like(false)).json.data.likeCount, before, 'unlike -1');
    assertEq((await like(true)).json.data.likeCount, before + 1, 're-like +1');
  });

  // 45. watch-history is server-verified (forgery gets nothing)
  await testCase(45, 'watch-history: invented ids rejected; zero-position posts unlock nothing; inflated/seek-back positions earn nothing extra', async () => {
    const u = await freshUser('forger');
    const t = u.tokens.accessToken;
    const eps = await seriesEpisodes(t, seriesId);
    const bad1 = await watchRaw(t, { seriesId, episodeId: 'episode-invented', episodeNumber: 1, positionSeconds: 50, durationSeconds: 50, completed: false });
    assertEq(bad1.status, 400, 'invented episodeId -> 400');
    const bad2 = await watchRaw(t, { seriesId: 'series-invented', episodeId: eps[0].id, episodeNumber: 1, positionSeconds: 50, durationSeconds: 50, completed: false });
    assertEq(bad2.status, 404, 'invented seriesId -> 404');
    for (let i = 0; i < 3; i++) await postWatch(t, seriesId, eps[i], 0);
    const chestTry = await req('POST', '/rewards/chests/chest_3/claim', { token: t, body: {} });
    assertEq(chestTry.status, 403, 'zero-position posts do NOT unlock chest_3');
    await advanceClock(eps[0].durationSeconds + 5);
    await postWatch(t, seriesId, eps[0], 999999, 999999);
    let rw = await req('GET', '/rewards', { token: t });
    assertEq(rw.json.data.watchTime.minutesToday, Math.floor(eps[0].durationSeconds / 60), 'inflated position clamped to real episode duration');
    await postWatch(t, seriesId, eps[0], 0);
    await advanceClock(eps[0].durationSeconds + 5);
    await postWatch(t, seriesId, eps[0], eps[0].durationSeconds, eps[0].durationSeconds);
    rw = await req('GET', '/rewards', { token: t });
    assertEq(rw.json.data.watchTime.minutesToday, Math.floor(eps[0].durationSeconds / 60), 'seek-back re-post earns nothing (high-water mark)');
  });

  // 46. mission claim respects missions_enabled
  await testCase(46, 'missions: claim works when enabled; 403 FEATURE_DISABLED when missions_enabled=false', async () => {
    const u = await freshUser('missionflag');
    const t = u.tokens.accessToken;
    await req('POST', '/rewards/checkin', { token: t, body: {} });
    try {
      await patchSettings({ missions_enabled: false });
      const blocked = await req('POST', '/rewards/missions/daily_checkin/claim', { token: t, body: {} });
      assertEq(blocked.status, 403, 'mission claim while disabled -> 403');
      assertEq(blocked.json.error.code, 'FEATURE_DISABLED', 'FEATURE_DISABLED code');
    } finally { await patchSettings({ missions_enabled: true }); }
    const okClaim = await req('POST', '/rewards/missions/daily_checkin/claim', { token: t, body: {} });
    assertEq(okClaim.status, 200, 'mission claim after re-enable');
    assertEq(okClaim.json.data.coins, 10, 'daily_checkin mission pays 10');
  });

  // 47. unlock refuses VIP-gated episodes for non-VIP (no charge)
  await testCase(47, 'unlock: VIP-only episode as non-VIP -> 403 VIP_REQUIRED, balance unchanged', async () => {
    const u = await freshUser('vipunlock');
    const t = u.tokens.accessToken;
    // NB: vipEp (episodes[0] of the VIP series) is isFree — pick a non-free one.
    const vipEps = await seriesEpisodes(t, vipSeriesId);
    const target = vipEps.find((e) => !e.isFree && e.isVipOnly);
    assert(target, 'non-free VIP episode fixture');
    const b0 = await balanceOf(t);
    const r = await req('POST', `/episodes/${target.id}/unlock`, { token: t, body: {} });
    assertEq(r.status, 403, `VIP unlock status (body ${r.text})`);
    assertEq(r.json.error.code, 'VIP_REQUIRED', 'VIP_REQUIRED code');
    assertEq(await balanceOf(t), b0, 'no coins charged for refused unlock');
  });

  // 48. captions are entitlement-gated like playback
  await testCase(48, 'captions: locked episode list [] and VTT 403 before unlock; VTT 200 after unlock', async () => {
    // The track comes from an upload: there is no generation job to wait on.
    const up = await req('POST', `/admin/episodes/${lockedEp.id}/subtitles`, { admin: true, body: { lang: 'en', filename: 'locked.en.srt', dataBase64: srtB64('1\n00:00:01,000 --> 00:00:03,000\nLOCKED-LINE-1\n') } });
    assertEq(up.status, 200, `upload for locked episode (body ${up.text.slice(0, 200)})`);
    assertEq(up.json.data.isLive, true, 'uploaded track is live');
    const u = await freshUser('capgate');
    const t = u.tokens.accessToken;
    const list = await req('GET', `/episodes/${lockedEp.id}/captions`, { token: t });
    assertEq(list.json.data.languages.length, 0, 'locked episode exposes no caption languages');
    const raw = await req('GET', `/episodes/${lockedEp.id}/captions/en`, { token: t });
    assertEq(raw.status, 403, 'locked episode VTT -> 403');
    await req('POST', `/admin/users/${u.user.id}/coins`, { admin: true, body: { amount: 500 } });
    const unl = await req('POST', `/episodes/${lockedEp.id}/unlock`, { token: t, body: {} });
    assertEq(unl.status, 200, 'unlock after admin coin grant');
    const raw2 = await req('GET', `/episodes/${lockedEp.id}/captions/en`, { token: t });
    assertEq(raw2.status, 200, 'VTT served after unlock');
    assert(raw2.text.startsWith('WEBVTT'), 'VTT content after unlock');
  });

  // 49. relink: guest merge works once, is conflict-safe; non-guest target refused
  await testCase(49, 'relink: guest coins merge into primary; guest deleted; merging a non-guest account -> 403', async () => {
    const guest = await freshUser('relink-guest');
    const primary = await req('POST', '/auth/firebase', { body: { idToken: emailToken('primary@example.com', 'sub-primary-1') } });
    assertEq(primary.status, 200, 'primary (email) auth');
    const pt = primary.json.data.tokens.accessToken;
    const guestBal = await balanceOf(guest.tokens.accessToken);
    const pBefore = await balanceOf(pt);
    const r = await req('POST', '/auth/relink', { token: pt, body: { guestUserId: guest.user.id, guestAccessToken: guest.tokens.accessToken } });
    assertEq(r.status, 200, `relink status (body ${r.text})`);
    assertEq(await balanceOf(pt), pBefore + guestBal, 'primary balance gained guest coins');
    const guestMe = await req('GET', '/auth/me', { token: guest.tokens.accessToken });
    assertEq(guestMe.status, 401, 'merged guest account is gone');
    const retry = await req('POST', '/auth/relink', { token: pt, body: { guestUserId: guest.user.id } });
    assertEq(retry.status, 200, 'relink retry is idempotent (no double grant)');
    assertEq(await balanceOf(pt), pBefore + guestBal, 'retry did not grant twice');
    const victim = await req('POST', '/auth/firebase', { body: { idToken: emailToken('victim@example.com', 'sub-victim-1') } });
    const attack = await req('POST', '/auth/relink', { token: pt, body: { guestUserId: victim.json.data.user.id } });
    assertEq(attack.status, 403, 'merging a non-guest account -> 403');
    const victimMe = await req('GET', '/auth/me', { token: victim.json.data.tokens.accessToken });
    assertEq(victimMe.status, 200, 'victim account untouched');
  });

  // 50. account deletion erases the account (me + refresh both die)
  await testCase(50, 'DELETE /auth/account: /auth/me 401 and refresh 401 afterwards', async () => {
    const u = await freshUser('deleteme');
    const del = await req('DELETE', '/auth/account', { token: u.tokens.accessToken });
    assertEq(del.status, 200, 'delete status');
    const me = await req('GET', '/auth/me', { token: u.tokens.accessToken });
    assertEq(me.status, 401, 'me after delete -> 401');
    const ref = await req('POST', '/auth/refresh', { body: { refreshToken: u.tokens.refreshToken } });
    assertEq(ref.status, 401, 'refresh after delete -> 401');
  });

  // 51. refresh for an admin-deleted user is a clean 401, never a 500
  await testCase(51, 'refresh after admin user-delete -> 401 (not 500)', async () => {
    const u = await freshUser('admindeleted');
    const del = await req('DELETE', `/admin/users/${u.user.id}`, { admin: true });
    assertEq(del.status, 200, 'admin delete status');
    const ref = await req('POST', '/auth/refresh', { body: { refreshToken: u.tokens.refreshToken } });
    assertEq(ref.status, 401, `refresh status (body ${ref.text})`);
  });

  // 52. malformed JSON -> 400; unknown settings key -> 400; negative limit clamped
  await testCase(52, 'robustness: malformed JSON 400 BAD_JSON; unknown settings key 400; limit=-5 clamped', async () => {
    const bad = await fetch(`${API}/auth/firebase`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{not json' });
    assertEq(bad.status, 400, 'malformed JSON -> 400');
    const badJson = await bad.json();
    assertEq(badJson.error.code, 'BAD_JSON', 'BAD_JSON code');
    const unk = await req('PATCH', '/admin/settings', { admin: true, body: { no_such_setting: 1 } });
    assertEq(unk.status, 400, 'unknown settings key -> 400');
    const lim = await req('GET', '/discover?limit=-5');
    assertEq(lim.status, 200, 'negative limit still 200');
    assert(Array.isArray(lim.json.data.series) && lim.json.data.series.length >= 1 && lim.json.data.series.length <= 100, 'negative limit clamped to a sane page');
  });

  // 53. admin PATCH/DELETE on missing rows -> 404 (not 500 / false success)
  await testCase(53, 'admin: PATCH/DELETE missing genre, episode, series -> 404', async () => {
    assertEq((await req('PATCH', '/admin/genres/genre-nope', { admin: true, body: { name: 'X' } })).status, 404, 'PATCH missing genre 404');
    assertEq((await req('DELETE', '/admin/genres/genre-nope', { admin: true })).status, 404, 'DELETE missing genre 404');
    assertEq((await req('PATCH', '/admin/episodes/ep-nope', { admin: true, body: { title: 'X' } })).status, 404, 'PATCH missing episode 404');
    assertEq((await req('DELETE', '/admin/episodes/ep-nope', { admin: true })).status, 404, 'DELETE missing episode 404');
    assertEq((await req('PATCH', '/admin/series/series-nope', { admin: true, body: { title: 'X' } })).status, 404, 'PATCH missing series 404');
    const neg = await req('POST', '/admin/episodes', { admin: true, body: { seriesId, episodeNumber: 99, coinCost: -5 } });
    assertEq(neg.status, 400, 'negative coinCost rejected (would mint coins on unlock)');
  });

  // 54. referral code is case-insensitive on entry
  await testCase(54, 'referral: lower-case transcription of a valid code applies', async () => {
    const a = await freshUser('refcase-a');
    const code = (await req('GET', '/auth/me', { token: a.tokens.accessToken })).json.data.user.referralCode;
    const b = await freshUser('refcase-b');
    const apply = await req('POST', '/auth/referral', { token: b.tokens.accessToken, body: { code: code.toLowerCase() } });
    assertEq(apply.status, 200, `lowercase referral apply (body ${apply.text})`);
  });

  // 55. check-in day-1 payout equals the configured base exactly (streak ladder)
  await testCase(55, 'checkin: fresh user day-1 payout = checkin_amounts[0] exactly', async () => {
    const s = await getSettings();
    const u = await freshUser('checkin-amount');
    const ci = await req('POST', '/rewards/checkin', { token: u.tokens.accessToken, body: {} });
    assertEq(ci.status, 200, 'checkin status');
    assertEq(ci.json.data.coins, s.checkin_amounts[0], `day-1 coins = base ${s.checkin_amounts[0]}`);
    const rw = await req('GET', '/rewards', { token: u.tokens.accessToken });
    assertEq(rw.json.data.currentDay, 1, 'currentDay 1 after first claim');
    assertEq(rw.json.data.currentStreak, 1, 'streak 1 after first claim');
  });

  // 56. event with open-ended (null) dates is active
  await testCase(56, 'events: null startsAt/endsAt event is active and doubles checkin', async () => {
    const s = await getSettings();
    const ev = await req('POST', '/admin/events', { admin: true, body: { name: 'Open-ended x2', multiplier: 2, active: true } });
    assertEq(ev.status, 201, `open-ended event create (body ${ev.text})`);
    const evId = ev.json.data.id;
    try {
      const u = await freshUser('open-event');
      const rw = await req('GET', '/rewards', { token: u.tokens.accessToken });
      assert(rw.json.data.activeEvent && rw.json.data.activeEvent.multiplier === 2, 'open-ended event reported active');
      const ci = await req('POST', '/rewards/checkin', { token: u.tokens.accessToken, body: {} });
      assertEq(ci.json.data.coins, s.checkin_amounts[0] * 2, 'checkin doubled by open-ended event');
    } finally { await req('PATCH', `/admin/events/${evId}`, { admin: true, body: { active: false } }); }
  });

  // 57. watch-time daily cap binds even under a 2x event
  await testCase(57, 'watch-time: payout never exceeds daily cap, even with a 2x event active', async () => {
    const ev = await req('POST', '/admin/events', { admin: true, body: { name: 'Cap Test x2', multiplier: 2, startsAt: new Date(Date.now() - 60000).toISOString(), endsAt: new Date(Date.now() + 3600000).toISOString(), active: true } });
    assertEq(ev.status, 201, 'cap-test event created');
    try {
      await patchSettings({ watch_time_daily_cap_coins: 5 });
      const u = await freshUser('capevent');
      const t = u.tokens.accessToken;
      const eps = await seriesEpisodes(t, seriesId);
      for (let i = 0; i < 6; i++) await watchHonestly(t, seriesId, eps[i], eps[i].durationSeconds);
      const claim = await req('POST', '/rewards/watch-time/claim', { token: t, body: {} });
      assertEq(claim.status, 200, 'cap claim status');
      assertEq(claim.json.data.coins, 5, `payout capped at 5 despite 2x event (got ${claim.json.data.coins})`);
    } finally {
      await patchSettings({ watch_time_daily_cap_coins: 100 });
      await req('PATCH', `/admin/events/${ev.json.data.id}`, { admin: true, body: { active: false } });
    }
  });

  // 58. A starter task cannot be claimed before the thing it asks for is done.
  await testCase(58, 'a task nothing can check is not offered and its claim is refused TASK_UNVERIFIABLE', async () => {
    const u = await req('POST', '/auth/firebase', { body: { idToken: 'starter-gate-token' } });
    const tk = u.json.data.tokens.accessToken;
    const start = (await req('GET', '/me/coins', { token: tk })).json.data.balance;
    for (const slug of ['rate_app', 'enable_notifications']) {
      const blind = await req('POST', `/rewards/tasks/${slug}/complete`, { token: tk, body: {} });
      assertEq(blind.status, 403, `${slug}: claim is refused`);
      assertEq(blind.json.error.code, 'TASK_UNVERIFIABLE', `${slug}: refusal names why`);
    }
    assertEq((await req('POST', '/rewards/tasks/invite_friend/complete', { token: tk, body: {} })).status, 403, 'invite task refused without a share');
    assertEq((await req('GET', '/me/coins', { token: tk })).json.data.balance, start, 'balance untouched by refused claims');
    const state = await req('GET', '/rewards', { token: tk });
    const byslug = Object.fromEntries(state.json.data.tasks.map((t) => [t.slug, t]));
    assertEq(byslug.rate_app, undefined, 'rate_app is not in the list at all');
    assertEq(byslug.enable_notifications, undefined, 'enable_notifications is not in the list at all');
    assertEq(byslug.invite_friend.eligible, false, 'invite is listed but not offered');
  });

  // 59. With the evidence, the same task pays exactly once.
  await testCase(59, 'an evidence row does not buy the task; honor mode does, and pays once', async () => {
    const u = await req('POST', '/auth/firebase', { body: { idToken: 'starter-gate-token-2' } });
    const tk = u.json.data.tokens.accessToken;
    const before = (await req('GET', '/me/coins', { token: tk })).json.data.balance;
    // The route still answers so an installed build does not error, but the row is the
    // client's word and gates nothing any more.
    assertEq((await req('POST', '/rewards/tasks/rate_app/evidence', { token: tk, body: {} })).status, 200, 'evidence still accepted');
    const stillRefused = await req('POST', '/rewards/tasks/rate_app/complete', { token: tk, body: {} });
    assertEq(stillRefused.status, 403, 'an evidence row does not make the task payable');
    assertEq(stillRefused.json.error.code, 'TASK_UNVERIFIABLE', 'and says why');
    assertEq((await req('GET', '/me/coins', { token: tk })).json.data.balance, before, 'nothing paid');
    await req('PATCH', '/admin/settings', { admin: true, body: { reward_honor_tasks: true } });
    try {
      const first = await req('POST', '/rewards/tasks/rate_app/complete', { token: tk, body: {} });
      assertEq(first.status, 200, 'the owner offering honor tasks makes it payable');
      assert(first.json.data.coins > 0, 'coins paid');
      assertEq((await req('GET', '/me/coins', { token: tk })).json.data.balance, before + first.json.data.coins, 'balance moved once');
      const second = await req('POST', '/rewards/tasks/rate_app/complete', { token: tk, body: {} });
      assert(second.json.data.success === false || second.json.data.coins === 0, 'second claim pays nothing');
    } finally {
      await req('PATCH', '/admin/settings', { admin: true, body: { reward_honor_tasks: false } });
    }
  });

  // 60. invite_friend reads a real share, and evidence cannot be bought for it.
  await testCase(60, 'invite_friend pays only after a real share, and has no evidence door', async () => {
    const u = await req('POST', '/auth/firebase', { body: { idToken: 'starter-share-token' } });
    const tk = u.json.data.tokens.accessToken;
    assertEq((await req('POST', '/rewards/tasks/invite_friend/evidence', { token: tk, body: {} })).status, 400, 'invite_friend has no evidence endpoint');
    assertEq((await req('POST', '/rewards/tasks/invite_friend/complete', { token: tk, body: {} })).status, 403, 'refused before sharing');
    assertEq((await req('POST', '/content/share', { token: tk, body: { seriesId } })).status, 200, 'share recorded');
    assertEq((await req('POST', '/rewards/tasks/invite_friend/complete', { token: tk, body: {} })).status, 200, 'pays after a real share');
  });

  // 61. hero values are bounded on the write path, with the app's own bounds
  await testCase(61, 'hero settings: an out-of-range value is refused with its range, a valid one is stored and served unchanged', async () => {
    const before = (await req('GET', '/admin/settings', { admin: true })).json.data.settings.hero_json;
    // Twelve app bounds across seven sections, plus the one field where the server is
    // deliberately tighter than the app (ads.rewardedDailyAds: the app allows 1000, the
    // server's policy is 100).
    const samples = [
      ['ads.rewardedCoins', 1001, 35, '0 to 1000'],
      ['ads.rewardedDailyAds', 101, 100, '0 to 100'],
      ['snake.dailyCapCoins', -1, 200, '0 to 100000'],
      ['arena.episodesPerRound', 21, 4, '1 to 20'],
      ['unlock.freeEpisodes', 1001, 5, '0 to 1000'],
      ['thief.windowMinutes', 29, 60, '30 to 480'],
      ['ads.imageMaxPerSession', 6, 2, '1 to 5'],
      ['search.maxSuggestions', 21, 8, '0 to 20'],
      ['network.slowSeconds', 2, 10, '3 to 120'],
      ['coins.targetHours', 25, 12, '1 to 24'],
      ['arena.peakMultiplier', 11, 3, '1 to 10'],
      ['weather.clouds.count', 5, 2, '1 to 4'],
      ['coins.sources.bubble.dailyCap', 1000000001, 500, '0 to 1000000000'],
    ];
    const setPath = (obj, dotted, v) => {
      const ks = dotted.split('.'); let a = obj;
      for (const k of ks.slice(0, -1)) { if (!a[k] || typeof a[k] !== 'object') a[k] = {}; a = a[k]; }
      a[ks[ks.length - 1]] = v;
    };
    try {
      for (const [dotted, badValue, goodValue, range] of samples) {
        const badBody = {}; setPath(badBody, dotted, badValue);
        const r = await patchSettings({ hero_json: JSON.stringify(badBody) });
        assertEq(r.status, 400, `${dotted}: out-of-range write refused`);
        assertEq(r.json.error.code, 'VALIDATION', `${dotted}: error code`);
        assert(r.json.error.message.includes(dotted), `${dotted}: message names the field (${r.json.error.message})`);
        assert(r.json.error.message.includes(range), `${dotted}: message names the range (${r.json.error.message})`);
        const goodBody = {}; setPath(goodBody, dotted, goodValue);
        assertEq((await patchSettings({ hero_json: JSON.stringify(goodBody) })).status, 200, `${dotted}: valid write accepted`);
        const served = (await req('GET', '/config', {})).json.data.hero;
        const read = dotted.split('.').reduce((a, k) => (a && typeof a === 'object' ? a[k] : undefined), served);
        assertEq(read, goodValue, `${dotted}: stored value served unchanged`);
      }
      // A cleared field means "use the app default": the key is removed, not stored as null.
      assertEq((await patchSettings({ hero_json: JSON.stringify({ ads: { rewardedCoins: null } }) })).status, 200, 'cleared field accepted');
      const cleared = (await req('GET', '/config', {})).json.data.hero;
      assert(!cleared.ads || !('rewardedCoins' in cleared.ads), 'cleared field is removed, not stored as null');
    } finally { await patchSettings({ hero_json: before }); }
  });

  // 62. The arena surface answers. Five endpoints no client calls yet (the app runs the
  // arena locally until a server is configured), exercised here so the server half cannot
  // rot into a mistake: deterministic opponents, real house membership, and neither settle
  // able to pay twice.
  await testCase(62, 'arena: opponents, houses, join and both settles answer, and neither settle pays twice', async () => {
    const u = await req('POST', '/auth/firebase', { body: { idToken: 'arena-surface-token' } });
    const tk = u.json.data.tokens.accessToken;
    const opp = await req('GET', '/arena/opponents', { token: tk });
    assertEq(opp.status, 200, 'opponents 200');
    assertEq(opp.json.data.simulated, true, 'the cast is labelled simulated');
    assertEq(opp.json.data.opponents.length, 3, 'three opponents');
    const roundKey = opp.json.data.roundKey;
    const opponentId = opp.json.data.opponents[0].id;
    const houses = await req('GET', '/arena/houses', { token: tk });
    assertEq(houses.status, 200, 'houses 200');
    assertEq(houses.json.data.houses.length, 4, 'four houses');
    assertEq(houses.json.data.myHouseId, null, 'no house before joining');
    assertEq((await req('POST', '/arena/houses/join', { token: tk, body: { houseId: 't1' } })).json.data.myHouseId, 't1', 'join t1');
    assertEq((await req('GET', '/arena/houses', { token: tk })).json.data.myHouseId, 't1', 'membership is stored, not echoed');
    // A match the server never issued cannot settle.
    const guard = await req('POST', '/auth/firebase', { body: { idToken: 'arena-guard-token' } });
    const gtk = guard.json.data.tokens.accessToken;
    const unissued = await req('POST', '/arena/matches/settle', { token: gtk, body: { roundKey, sourceId: `arena-round:${roundKey}`, opponentId: 'nobody' } });
    assertEq(unissued.status, 409, 'a settle without an issued match is refused');
    assertEq(unissued.json.error.code, 'MATCH_NOT_ISSUED', 'and says why');
    const settle = await req('POST', '/arena/matches/settle', { token: tk, body: { roundKey, sourceId: `arena-round:${roundKey}`, opponentId } });
    assertEq(settle.status, 200, 'the issued match settles');
    assertEq(settle.json.data.duplicate, false, 'first settle is not a duplicate');
    const twice = await req('POST', '/arena/matches/settle', { token: tk, body: { roundKey, sourceId: `arena-round:${roundKey}`, opponentId } });
    assertEq(twice.json.data.duplicate, true, 'second settle pays nothing');
    const social = await req('POST', '/arena/social/settle', { token: tk, body: { roundKey, sourceId: `social:${roundKey}` } });
    assertEq(social.status, 200, 'social challenge settles');
    assertEq(social.json.data.xpAwarded, 20, 'social settle pays its xp once');
    const socialTwice = await req('POST', '/arena/social/settle', { token: tk, body: { roundKey, sourceId: `social:${roundKey}` } });
    assertEq(socialTwice.json.data.duplicate, true, 'second social settle is a duplicate');
  });


  // 63. the two round keys the app added (episodesPerRound, episodeMinutes) reach the server
  // and the tab, and the controls the app no longer reads are off the tab
  await testCase(63, 'arena round keys: episodesPerRound and episodeMinutes are served, bounded and on the tab; the retired controls are gone', async () => {
    const { HERO_DEFAULTS } = await import('../src/hero_defaults.js');
    assertEq(HERO_DEFAULTS.arena.episodesPerRound, 3, 'episodesPerRound default on record');
    assertEq(HERO_DEFAULTS.arena.episodeMinutes, 2, 'episodeMinutes default on record');
    assertEq((await patchSettings({ hero_json: JSON.stringify({ arena: { episodesPerRound: 21 } }) })).status, 400, 'episodesPerRound above 20 refused');
    assertEq((await patchSettings({ hero_json: JSON.stringify({ arena: { episodeMinutes: 0 } }) })).status, 400, 'episodeMinutes below 1 refused');
    assertEq((await patchSettings({ hero_json: JSON.stringify({ arena: { episodesPerRound: 5, episodeMinutes: 3 } }) })).status, 200, 'in-range round keys accepted');
    const after = (await req('GET', '/config', {})).json.data.hero;
    assertEq(after.arena.episodesPerRound, 5, 'episodesPerRound served back');
    assertEq(after.arena.episodeMinutes, 3, 'episodeMinutes served back');
    await patchSettings({ hero_json: JSON.stringify({ arena: { episodesPerRound: null, episodeMinutes: null } }) });
    const admin = ADMIN_TEXT;
    assert(admin.includes("['arena.episodesPerRound'"), 'the tab has an episodesPerRound field');
    assert(admin.includes("['arena.episodeMinutes'"), 'the tab has an episodeMinutes field');
    assert(!admin.includes("['arena.powerCeiling'"), 'the tab has no powerCeiling field');
    assert(!admin.includes("['coins.targetHours'"), 'the tab has no targetHours field');
    assert(!admin.includes("['arena.duelWinPoints'"), 'the tab has no duelWinPoints field');
  });

  // 64. the dealt opponent has to be reachable in the round the app plays. The settle pays
  // the player from watch seconds since issuance, so the most a round of episodesPerRound x
  // episodeMinutes can yield is the app's own yield line, and an opponent above it can never
  // be beaten. Sizing from roundMinutes (30) put every opponent above it.
  await testCase(64, 'arena opponent sizing: every dealt opponent is within the power one episode round can yield', async () => {
    const u = await req('POST', '/auth/firebase', { body: { idToken: 'arena-sizing-token' } });
    const tk = u.json.data.tokens.accessToken;
    const opp = await req('GET', '/arena/opponents', { token: tk });
    assertEq(opp.status, 200, 'opponents dealt');
    const { HERO_DEFAULTS } = await import('../src/hero_defaults.js');
    const a = HERO_DEFAULTS.arena;
    const reachable = Math.ceil(a.episodesPerRound * (a.episodeMinutes + a.completionBonusMaxSec / 60));
    // Scoped to THIS player's deal: an unfiltered read could pass on rows another
    // case issued, which would be a green that says nothing about the deal under
    // test. The non-empty assert comes first, so an empty deal fails here rather
    // than sliding through a max() of nothing.
    const me = (await req('GET', '/auth/me', { token: tk })).json.data.user.id;
    const rows = await sqlRows('SELECT opponentId, pace, finalPower FROM arena_matches WHERE userId=?', me);
    assert(rows.length >= 3, `the deal issued matches (${rows.length})`);
    for (const r of rows) {
      assert(r.finalPower > 0, `opponent ${r.opponentId} has power (${r.finalPower})`);
      assert(r.finalPower <= reachable, `opponent ${r.opponentId} final power ${r.finalPower} is within the ${reachable} a round of ${a.episodesPerRound} x ${a.episodeMinutes} min can yield`);
    }
  });

  // 65. the opponent has to MOVE with the pace, or the ladder is flat and the peak window
  // does nothing. A constant floor above the lowest pace does exactly that, so this asserts a
  // watched player is dealt a stronger opponent than an idle one, at the same defaults.
  await testCase(65, 'arena opponent sizing: a watched player is dealt a stronger opponent than an idle one', async () => {
    // The premise is that the seeded cast is dealt, and the seeded cast is dealt
    // only when nobody is waiting: a real player left in the queue by an earlier
    // case (or by this test's own first deal) pairs instead, and the deal comes
    // back with one match. So the state the test needs - an empty queue - is
    // arranged here, before each deal, rather than the assertion being relaxed to
    // fit whatever came back.
    const deal = async (token) => {
      await sqlExec('DELETE FROM arena_queue');
      const r = await req('GET', '/arena/opponents', { token });
      assertEq(r.status, 200, 'opponents dealt');
      return sqlRows('SELECT pace, finalPower FROM arena_matches WHERE userId=?', (await req('GET', '/auth/me', { token })).json.data.user.id);
    };
    const idle = await req('POST', '/auth/firebase', { body: { idToken: 'arena-idle-token' } });
    const idleRows = await deal(idle.json.data.tokens.accessToken);
    const busy = await req('POST', '/auth/firebase', { body: { idToken: 'arena-busy-token' } });
    const busyId = (await req('GET', '/auth/me', { token: busy.json.data.tokens.accessToken })).json.data.user.id;
    const day = (n) => new Date(Date.now() - n * 86400e3).toISOString().slice(0, 10);
    for (let i = 0; i < 7; i++) await sqlExec('REPLACE INTO watch_time_daily(userId, watchDate, seconds) VALUES(?,?,?)', busyId, day(i), 6750);
    const busyRows = await deal(busy.json.data.tokens.accessToken);
    const low = Math.max(...idleRows.map((r) => r.finalPower));
    const high = Math.max(...busyRows.map((r) => r.finalPower));
    assert(idleRows.length >= 3 && busyRows.length >= 3, 'both deals issued matches');
    assert(low < high, `the watched player's opponent (${high}) is stronger than the idle player's (${low})`);
  });

  // 66. The opponent stays strictly below the ceiling in the peak window too.
  // The settle wins only on strictly greater power, and at max pace the peak
  // bound reached exactly the ceiling (11 against 11), so the heaviest viewer's
  // evening round could be drawn at best. Peak forced on, pace at its maximum,
  // every dealt opponent strictly below what a full round can yield.
  await testCase(66, 'arena opponent sizing: at peak and max pace the dealt opponent is strictly below the round ceiling', async () => {
    const { HERO_DEFAULTS } = await import('../src/hero_defaults.js');
    const a = HERO_DEFAULTS.arena;
    const ceiling = Math.ceil(a.episodesPerRound * (a.episodeMinutes + a.completionBonusMaxSec / 60));
    const before = (await req('GET', '/admin/settings', { admin: true })).json.data.settings.hero_json;
    try {
      // A peak window that covers the whole day, so the multiplier applies
      // whatever hour the suite runs at.
      assertEq((await patchSettings({ hero_json: JSON.stringify({ arena: { peakHourStart: 0, peakHourEnd: 23 } }) })).status, 200, 'peak window forced on');
      const u = await req('POST', '/auth/firebase', { body: { idToken: 'arena-peak-token' } });
      const tk = u.json.data.tokens.accessToken;
      const me = (await req('GET', '/auth/me', { token: tk })).json.data.user.id;
      const day = (n) => new Date(Date.now() - n * 86400e3).toISOString().slice(0, 10);
      // About 150 watched minutes a day for a week: past the pace that reached
      // the ceiling, so every opponent is dealt at the top of the ladder.
      for (let i = 0; i < 7; i++) await sqlExec('REPLACE INTO watch_time_daily(userId, watchDate, seconds) VALUES(?,?,?)', me, day(i), 9000);
      // Same premise as 65: the cast is dealt only when nobody is waiting, so the
      // queue is emptied first. Clearing it does not touch what is asserted - the
      // ceiling still has to hold for every dealt opponent.
      await sqlExec('DELETE FROM arena_queue');
      const deal = await req('GET', '/arena/opponents', { token: tk });
      assertEq(deal.status, 200, 'opponents dealt');
      const rows = await sqlRows('SELECT opponentId, pace, finalPower FROM arena_matches WHERE userId=?', me);
      assert(rows.length >= 3, `the deal issued matches (${rows.length})`);
      for (const r of rows) {
        assert(r.finalPower < ceiling, `opponent ${r.opponentId} final power ${r.finalPower} at pace ${r.pace} is not strictly below the ${ceiling} a round of ${a.episodesPerRound} x ${a.episodeMinutes} min can yield`);
      }
    } finally { await patchSettings({ hero_json: before }); }
  });

  // 67. THE SETTLE PAYS THE LADDER. The app's ladder (arena_ladder.dart) scores a round as
  // (whole watch minutes x arena.pointsPerWatchMinute + finished episodes x
  // arena.pointsPerEpisode) x the peak factor x the round factor, and pays coins at the
  // Arena's own two rates (coins.sources.arena.coinsPerEpisode / coinsPerWatchMinute). The
  // frozen per-result controls are deleted with it, in the same change, not left behind with
  // no reader: an input that moves nothing is a control that lies to the next person.
  await testCase(67, 'arena settle: a round scores the ladder and pays the arena rates; the frozen per-result controls are deleted', async () => {
    const { HERO_DEFAULTS } = await import('../src/hero_defaults.js');
    const a = HERO_DEFAULTS.arena;
    const gone = ['duelWinPoints', 'duelDrawPoints', 'duelLossPoints', 'duelWinViews', 'duelDrawViews', 'arenaPointsPerView', 'roundMinutes', 'powerCeiling'];
    for (const k of gone) assert(!(k in a), `${k} is deleted from hero_defaults.arena`);
    const routes = fs.readFileSync(path.join(__dirname, '../src/routes.js'), 'utf8');
    const admin = ADMIN_TEXT;
    // The six per-result controls must be gone from the code entirely. roundMinutes and
    // powerCeiling may still be NAMED in a comment that explains why they went (that is the
    // history the next reader needs); what must not exist is a reader of them, so the
    // assertion is on the dereference, not on the word.
    for (const k of ['duelWinPoints', 'duelDrawPoints', 'duelLossPoints', 'duelWinViews', 'duelDrawViews', 'arenaPointsPerView']) {
      assert(!routes.includes(k), `routes.js no longer mentions ${k}`);
      assert(!admin.includes(k), `the dashboard no longer mentions ${k}`);
    }
    for (const k of ['roundMinutes', 'powerCeiling']) {
      assert(!new RegExp('\\.' + k + '\\b').test(routes), `routes.js no longer reads ${k}`);
      assert(!admin.includes(`'arena.${k}'`), `the dashboard has no ${k} field`);
    }

    // Peak off, so the expected score is the ladder's own arithmetic and not the clock's.
    const before = (await req('GET', '/admin/settings', { admin: true })).json.data.settings.hero_json;
    await patchSettings({ hero_json: JSON.stringify({ arena: { peakHourStart: 0, peakHourEnd: 0 } }) });
    try {
      const u = await req('POST', '/auth/firebase', { body: { idToken: 'arena-ladder-token' } });
      const tk = u.json.data.tokens.accessToken;
      const uid = (await req('GET', '/auth/me', { token: tk })).json.data.user.id;
      const opp = await req('GET', '/arena/opponents', { token: tk });
      assertEq(opp.status, 200, 'opponents dealt');
      const roundKey = opp.json.data.roundKey;
      const opponentId = opp.json.data.opponents[0].id;

      const day = new Date().toISOString().slice(0, 10);
      const eps = await sqlRows('SELECT id, durationSeconds FROM episodes WHERE durationSeconds > 0 ORDER BY id LIMIT 4');
      assert(eps.length >= 4, `the demo catalogue has episodes to watch (${eps.length})`);
      const ins = 'REPLACE INTO watch_progress(userId, episodeId, eventDate, creditedSeconds) VALUES(?,?,?,?)';
      let credited = 0;
      for (const e of eps.slice(0, 3)) { await sqlExec(ins, uid, e.id, day, e.durationSeconds); credited += e.durationSeconds; }
      // A fourth episode watched but never finished: minutes and episodes are different numbers.
      const partial = Math.max(1, Math.floor(eps[3].durationSeconds * 0.5));
      await sqlExec(ins, uid, eps[3].id, day, partial);
      credited += partial;
      const pinnedRows = await sqlRows('SELECT finalPower FROM arena_matches WHERE userId=? AND opponentId=?', uid, opponentId);
      const pinned = pinnedRows[0];
      assert(pinned && Number.isFinite(pinned.finalPower), 'the opponent power is pinned on the issued match');

      const minutes = Math.floor(credited / 60);
      const episodes = 3;
      const myPower = Math.min(Math.floor(credited * a.wpPerMinute / 60), a.roundPowerCap);
      const outcome = myPower > pinned.finalPower ? 'win' : myPower === pinned.finalPower ? 'draw' : 'loss';
      const factor = outcome === 'win' ? 1.5 : outcome === 'draw' ? 1.25 : 1.0;
      const expected = Math.round((minutes * a.pointsPerWatchMinute + episodes * a.pointsPerEpisode) * factor);

      const settle = await req('POST', '/arena/matches/settle', { token: tk, body: { roundKey, sourceId: `arena-round:${roundKey}`, opponentId } });
      assertEq(settle.status, 200, 'the issued match settles');
      assertEq(settle.json.data.outcome, outcome, `the outcome is the duel's own (${outcome})`);
      assertEq(settle.json.data.factor, factor, 'the ladder factor follows the outcome');
      assertEq(settle.json.data.minutes, minutes, `the ladder counts ${minutes} whole watch minutes`);
      assertEq(settle.json.data.episodes, episodes, 'the ladder counts the 3 finished episodes');
      assertEq(settle.json.data.ladderPoints, expected, `the round scores the ladder's own ${expected} points: ((${minutes} x ${a.pointsPerWatchMinute}) + (${episodes} x ${a.pointsPerEpisode})) x ${factor}`);
      // COINS: the Arena pays for watching, through its own two doors. No points-per-coin
      // conversion and no games-pot row: the pot path is the thing that must not exist.
      const src = HERO_DEFAULTS.coins.sources.arena;
      const doors = settle.json.data.coinDoors || {};
      assertEq(doors.episodes, episodes * src.coinsPerEpisode, `the episode door pays ${episodes} x ${src.coinsPerEpisode}`);
      assertEq(doors.minutes, minutes * src.coinsPerWatchMinute, `the minute door pays ${minutes} x ${src.coinsPerWatchMinute}`);
      assertEq(settle.json.data.coins, doors.episodes + doors.minutes, 'a round pays both doors, and one round does not reach the ceiling');
      assertEq(settle.json.data.ceiling, 2400, 'the response names the one daily ceiling the app enforces');
      assert(!('pointsPerCoin' in settle.json.data), 'the settle reports no points-per-coin conversion: the Arena does not pay match points');
      const lrRows = await sqlRows('SELECT ladderPoints, factor, outcome FROM arena_ladder_rounds WHERE userId=? AND roundKey=?', uid, roundKey);
      const lr = lrRows[0];
      const wallet = await sqlRows('SELECT type, SUM(amount) s FROM coin_transactions WHERE userId=? GROUP BY type', uid);
      assert(lr && lr.ladderPoints === expected, `the ladder row records the same ${expected} points`);
      assertEq(lr.factor, factor, 'and the same factor');
      const byType = Object.fromEntries(wallet.map((r) => [r.type, Number(r.s)]));
      assert(!byType.arena, 'no games-pot arena row was written: the pot path is gone, not renamed');
      assertEq(byType.arena_episode, doors.episodes, 'the episode door is a row in the one wallet');
      assertEq(byType.arena_minute, doors.minutes, 'the minute door is a row in the one wallet');
    } finally { await patchSettings({ hero_json: before }); }
  });

  // 67b. posters are app content: the route must serve one, and must not 500.
  await testCase(6767, 'GET /posters serves a cover and 404s a missing one', async () => {
    const ok = await fetch(`${BASE}/posters/p0001.jpg`);
    assertEq(ok.status, 200, 'known poster status');
    assert(/^image\//.test(ok.headers.get('content-type') || ''), `known poster content type: ${ok.headers.get('content-type')}`);
    const missing = await fetch(`${BASE}/posters/nope-does-not-exist.jpg`);
    assertEq(missing.status, 404, 'missing poster status');
    const traversal = await fetch(`${BASE}/posters/..%2f..%2fpackage.json`);
    assertEq(traversal.status, 404, 'traversal status');
  });

  // 68. One bounds table. The dashboard kept its own copy of backend/src/hero_bounds.js so the
  // form could refuse an out-of-range number before the request; a second hand-kept copy of a
  // generated table drifts, and the copy the owner sees is then the one that is wrong. The
  // server serves the generated table and the page fills its check from it.
  await testCase(68, 'admin: the dashboard bounds table is served from backend/src/hero_bounds.js, not hand-kept in the page', async () => {
    const { HERO_BOUNDS } = await import('../src/hero_bounds.js');
    assert(HERO_BOUNDS && typeof HERO_BOUNDS === 'object', 'hero_bounds.js exports the table it enforces');
    const s = (await req('GET', '/admin/settings', { admin: true })).json.data;
    assert(s.heroBounds && typeof s.heroBounds === 'object', 'GET /admin/settings carries the bounds table');
    const generated = Object.keys(HERO_BOUNDS).sort();
    const served = Object.keys(s.heroBounds).sort();
    assertEq(served.length, generated.length, `every generated bound is served (${served.length} of ${generated.length})`);
    const differ = generated.filter((k) => {
      const g = HERO_BOUNDS[k]; const v = s.heroBounds[k];
      return !v || v.min !== g.min || v.max !== g.max;
    });
    assertEq(differ.length, 0, `served bounds equal the generated ones (${differ.slice(0, 5).join(', ') || 'none differ'})`);
    const admin = ADMIN_TEXT;
    assert(!/const HERO_BOUNDS = \{/.test(admin), 'the page keeps no hand-written bounds literal');
    assert(/HERO_BOUNDS = [^;]*heroBounds/.test(admin), 'the page fills its bounds from the served table');
  });

  // 70. One job, one worker. The queue's claim() is a compare-and-swap, and the
  // stale-lease branch used to condition only on status: a job whose worker died
  // is ALREADY status='running', so every concurrent claimer matched, all of them
  // were told they had won, and attempts inflated by the number of claimers. On a
  // single worker it never fires; on a restart overlap, a second worker process or
  // concurrency above 1 it does, which is the day someone scales. This case fails
  // on that code with 8 winners out of 8 and passes on the fixed one with 1.
  await testCase(70, 'transcode queue: a stale lease is claimed by exactly one worker, not by all of them', async () => {
    const { createJobs } = await import('../src/features/playback/hls/jobs.js');
    const env = testDatabaseEnv(dbName);
    const pool = mysql.createPool({ host: env.DB_HOST, port: Number(env.DB_PORT), user: env.DB_USER, password: env.DB_PASSWORD, database: env.DB_NAME, allowPublicKeyRetrieval: true, connectionLimit: 12 });
    const q = async (sql, params) => { const [r] = await pool.query(sql, params); return r; };
    const dbh = {
      all: async (sql, ...p) => await q(sql, p),
      get: async (sql, ...p) => (await q(sql, p))[0],
      run: async (sql, ...p) => await q(sql, p),
    };
    const jobs = createJobs({ ...dbh, dialect: 'mysql' });
    const episodeId = 'ep-race-case-69-' + Date.now();
    try {
      const { job } = await jobs.enqueue({ episodeId, sourceUrl: 'http://127.0.0.1/media/source.mp4', sourceKey: 'src-case-69' });
      assert(job && job.id, 'the job was queued');
      await dbh.run("UPDATE transcode_jobs SET status='running', workerId='dead-worker', leaseUntil=?, stage='download' WHERE id=?", Date.now() - 60000, job.id);
      // Warm the pool first. On a cold pool the connections open one after
      // another, so each claim finishes before the next one reads and the race
      // never happens - the first version of this case passed on the buggy code
      // for exactly that reason. With the connections already open, all eight
      // claims read the same stale row before any of them writes, which is what
      // two real workers do on a warm server.
      await Promise.all(Array.from({ length: 8 }, () => dbh.get('SELECT 1 AS x')));
      const workers = 8;
      const results = await Promise.all(Array.from({ length: workers }, (_, i) => jobs.claim({ workerId: `case70-worker-${i}`, leaseMs: 60000 })));
      const winners = results.filter((r) => r && r.id);
      const row = await dbh.get('SELECT * FROM transcode_jobs WHERE id=?', job.id);
      assertEq(winners.length, 1, `exactly one of ${workers} concurrent claims wins (got ${winners.length})`);
      assertEq(row.workerId, winners[0].workerId, 'the row belongs to the winner and no other worker');
      assertEq(Number(row.attempts), 1, `the attempt counter moved once, not once per claimer (got ${row.attempts})`);
      const second = await jobs.claim({ workerId: 'case70-late', leaseMs: 60000 });
      assert(second === null, 'a job under a fresh lease is not handed out again');
    } finally {
      await pool.query('DELETE FROM transcode_jobs WHERE episodeId=?', [episodeId]).catch(() => {});
      await pool.end().catch(() => {});
    }
  });

  // 71. The bind address is the process's own business, not the firewall's. HOST
  // defaults to 0.0.0.0 so no existing install changes, and setting it to
  // 127.0.0.1 has to actually keep the server off the network interfaces: on a
  // shared host the firewall should not be the only thing keeping it private.
  await testCase(71, 'HOST=127.0.0.1 binds loopback only, so the server is not reachable on a network address', async () => {
    const bindPort = await freePort();
    const env = { ...process.env, PORT: String(bindPort), HOST: '127.0.0.1', ...testDatabaseEnv(dbName), ADMIN_TOKEN, JWT_SECRET: 'test-jwt-secret-123' };
    const proc = spawn(process.execPath, [path.join(BACKEND, 'src', 'server.js')], { cwd: BACKEND, env, stdio: ['ignore', 'pipe', 'pipe'] });
    let out = '';
    proc.stdout.on('data', (d) => { out += d; });
    proc.stderr.on('data', (d) => { out += d; });
    try {
      let healthy = false;
      for (let i = 0; i < 120 && !healthy; i++) {
        try { const r = await fetch(`http://127.0.0.1:${bindPort}/health`); healthy = r.ok; } catch { /* not up yet */ }
        if (!healthy) await new Promise((r) => setTimeout(r, 100));
      }
      assert(healthy, 'the server answers on 127.0.0.1 when HOST=127.0.0.1. Log: ' + out.slice(-400));
      const external = Object.values(os.networkInterfaces()).flat()
        .filter((n) => n && n.family === 'IPv4' && !n.internal).map((n) => n.address);
      assert(external.length > 0, 'this machine has a network address to try');
      const refused = [];
      for (const addr of external) {
        let reached = false;
        try { const r = await fetch(`http://${addr}:${bindPort}/health`); reached = r.ok; } catch { /* refused is what we want */ }
        refused.push(`${addr}:${reached ? 'REACHED' : 'refused'}`);
      }
      assert(!refused.some((r) => r.includes('REACHED')), `no network address answers: ${refused.join(', ')}`);
      assert(/listening on http:\/\/127\.0\.0\.1:/.test(out), `and it says where it is listening: ${(out.match(/listening on [^\n]*/) || ['no line'])[0]}`);
    } finally {
      proc.kill('SIGTERM');
      await new Promise((r) => setTimeout(r, 400));
      if (!proc.killed) proc.kill('SIGKILL');
    }
  });

  // 72. The public site is server-rendered HTML, so the test that matters is
  // what a client with no JavaScript receives. A page that is an empty shell
  // until site.js runs would pass a "200 and looks big" check and fail a real
  // visitor, so this asserts the catalogue is IN the HTML.
  await testCase(72, 'the public site serves finished server-rendered pages, and the app routes are untouched', async () => {
    const root = await fetch(BASE + '/', { redirect: 'manual' });
    assertEq(root.status, 302, 'the root redirects');
    assertEq(root.headers.get('location'), '/zh', 'and it redirects to the default language');
    const zh = await fetch(BASE + '/zh');
    assertEq(zh.status, 200, '/zh status');
    assert(/text\/html/.test(zh.headers.get('content-type') || ''), `content type: ${zh.headers.get('content-type')}`);
    const zhHtml = await zh.text();
    assert(/<html[^>]+lang="zh/.test(zhHtml), 'the document declares its language');
    const titles = (await sqlRows('SELECT title FROM series')).map((r) => r.title).filter(Boolean);
    assert(titles.length > 0, 'the database has series to render');
    const rendered = titles.filter((t) => zhHtml.includes(t));
    assert(rendered.length >= 3, `series titles from the database are in the HTML (${rendered.length} of ${titles.length}: ${rendered.slice(0, 3).join(' / ')})`);
    assert(!/<div id="(root|app)"\s*>\s*<\/div>/.test(zhHtml), 'the page is not an empty shell waiting for JS');
    assert(zhHtml.includes('/zh/browse'), 'the browse link is in the markup, not built by script');
    const en = await fetch(BASE + '/en');
    assertEq(en.status, 200, '/en status');
    assert((await en.text()).includes('Every story deserves to be felt'), 'the English hero copy is rendered');
    const css = await fetch(BASE + '/site/site.css');
    assertEq(css.status, 200, 'the stylesheet is served');
    assert(/text\/css/.test(css.headers.get('content-type') || ''), 'as CSS');
    const health = await fetch(BASE + '/health');
    assertEq(health.status, 200, '/health still answers');
    assert((await health.json()).ok === true, 'with the health object');
    const api = await req('GET', '/for-you');
    assertEq(api.status, 200, 'the app API is untouched');
  });

  // 73. Browse is where the site earns its keep: pagination and search over the
  // real catalogue, server-side, so a crawler and a no-JS visitor both get the
  // right rows.
  await testCase(73, 'the site browse page paginates and searches the real catalogue, server-side', async () => {
    for (let i = 0; i < 20; i++) {
      const r = await req('POST', '/admin/series', { admin: true, body: { slug: `site-page-${i}`, title: `Site Page Series ${String(i).padStart(2, '0')}`, totalEpisodes: 0 } });
      assert([200, 201].includes(r.status), `created series ${i} (${r.status})`);
    }
    const total = (await sqlRows('SELECT COUNT(*) AS c FROM series'))[0].c;
    assert(total > 24, `enough series to paginate (${total})`);
    const p1 = await (await fetch(BASE + '/en/browse')).text();
    const p2 = await (await fetch(BASE + '/en/browse?page=2')).text();
    assert(p1.includes('class="pager"'), 'page 1 has a pager');
    assert(/rel="next"/.test(p1), 'page 1 links to page 2');
    assert(/rel="prev"/.test(p2), 'page 2 links back');
    const slugs = (html) => [...html.matchAll(/href="\/en\/series\/([^"]+)"/g)].map((m) => m[1]);
    const s1 = new Set(slugs(p1)); const s2 = new Set(slugs(p2));
    assert(s1.size > 0 && s2.size > 0, `both pages list series (${s1.size} and ${s2.size})`);
    assert(s1.size <= 24, `page 1 holds one page of cards (${s1.size})`);
    const overlap = [...s2].filter((x) => s1.has(x));
    assertEq(overlap.length, 0, `no series appears on both pages (${overlap.slice(0, 3).join(', ') || 'none'})`);
    const hit = await (await fetch(BASE + '/en/browse?q=' + encodeURIComponent('Site Page Series 07'))).text();
    assert(hit.includes('Site Page Series 07'), 'the searched title is in the results');
    assert(!hit.includes('Site Page Series 08'), 'and a series that does not match is not');
  });

  // 74. Two series pages that take different paths through the renderer: one
  // with episodes, one with none. The second is the state every imported
  // catalogue row is in until real video arrives, so it has to render as a
  // page rather than a 500 or a blank.
  await testCase(74, 'a series page renders with episodes, without episodes, and 404s an unknown slug', async () => {
    const withEps = (await sqlRows('SELECT s.slug, s.title FROM series s JOIN episodes e ON e.seriesId=s.id GROUP BY s.id ORDER BY s.sortOrder LIMIT 1'))[0];
    assert(withEps && withEps.slug, 'a series with episodes exists');
    const a = await fetch(BASE + '/en/series/' + encodeURIComponent(withEps.slug));
    assertEq(a.status, 200, 'series page with episodes');
    const aHtml = await a.text();
    assert(aHtml.includes(withEps.title), 'it names the series');
    assert(/episode/i.test(aHtml), 'and talks about its episodes');
    const none = await req('POST', '/admin/series', { admin: true, body: { slug: 'site-no-episodes', title: 'Site Series Without Episodes', totalEpisodes: 0 } });
    assert([200, 201].includes(none.status), `created a series with no episodes (${none.status})`);
    const b = await fetch(BASE + '/en/series/site-no-episodes');
    assertEq(b.status, 200, 'a series with no episodes still renders');
    assert((await b.text()).includes('Site Series Without Episodes'), 'and names itself');
    const missing = await fetch(BASE + '/en/series/no-such-slug-here');
    assertEq(missing.status, 404, 'an unknown slug is a 404, not a 200 with an empty page');
  });

  // 75. The dashboard's Website screen is only worth having if a save reaches
  // the next request without a restart: the site reads the setting per request.
  await testCase(75, 'web_site round trip: a dashboard save shows on the next page load, no restart', async () => {
    const marker = 'SITE-COPY-MARKER-' + Date.now();
    const before = await (await fetch(BASE + '/zh')).text();
    assert(!before.includes(marker), 'the marker is not there to begin with');
    const patch = await req('PATCH', '/admin/settings', { admin: true, body: { web_site: { copy: { zh: { hero: { lines: [marker, 'second line'] } } } } } });
    assertEq(patch.status, 200, 'the save is accepted');
    const after = await (await fetch(BASE + '/zh')).text();
    assert(after.includes(marker), 'the next page load carries the new copy, with no restart');
    const stored = (await sqlRows("SELECT `value` FROM settings WHERE `key`='web_site'"))[0];
    assert(stored && stored.value.includes(marker), 'and it is stored as the setting');
    const bad = await req('PATCH', '/admin/settings', { admin: true, body: { web_site: 'not json' } });
    assertEq(bad.status, 400, 'invalid JSON is refused');
    const restore = await req('PATCH', '/admin/settings', { admin: true, body: { web_site: {} } });
    assertEq(restore.status, 200, 'and it can be reset');
    const restored = await (await fetch(BASE + '/zh')).text();
    assert(!restored.includes(marker), 'the marker is gone again');
  });

  // 77. The relationship gate. The owner's rule is that the library does not
  // carry series whose story is a same-sex romance, and it has to be a database
  // consequence rather than an app filter: a row that exists comes back the
  // moment something else renders it. This case proves the row is never created
  // on a reject, and that a held row is invisible in the public catalogue.
  await testCase(78, 'import top-up policy: a shard never overwrites a value a person set, and --force does', async () => {
    const { makePickStored, isEmptyValue } = await import('../scripts/import-policy.mjs');
    const skips = [];
    const pick = makePickStored({ onSkip: (s) => skips.push(s) });
    const stored = { title: 'Title the owner typed', coverImageUrl: '', coinCost: 30 };

    // A stored value survives a shard that carries its own.
    assert(pick('series-x', stored, 'title', 'Shard Title') === 'Title the owner typed',
      'a shard title overwrote the stored one');
    // An empty stored field is filled from the shard.
    assert(pick('series-x', stored, 'coverImageUrl', 'https://cdn/cover.jpg') === 'https://cdn/cover.jpg',
      'an empty cover was not filled from the shard');
    // An empty shard field never erases a stored value.
    assert(pick('series-x', stored, 'title', '') === 'Title the owner typed',
      'an empty shard title erased the stored one');
    // A coin price is money: the same rule applies to episodes.
    assert(pick('ep-1', stored, 'coinCost', 0) === 30, 'a shard coin price overwrote the stored one');
    // Every skip is reported with record, field and both values.
    assert(skips.length === 2, `expected 2 skips, got ${skips.length}`);
    assert(skips[0].record === 'series-x' && skips[0].field === 'title'
      && skips[0].stored === 'Title the owner typed' && skips[0].shard === 'Shard Title',
      'the skip line does not say which series, which field and both values');
    // --force restores the deliberate overwrite.
    const forced = makePickStored({ force: true });
    assert(forced('series-x', stored, 'title', 'Shard Title') === 'Shard Title',
      '--force did not let the shard win');
    // null / '' / undefined are the empty set, 0 and false are values.
    assert(isEmptyValue(null) && isEmptyValue('') && isEmptyValue('   ') && isEmptyValue(undefined),
      'an empty value is not recognised');
    assert(!isEmptyValue(0) && !isEmptyValue(false), '0 and false were treated as empty');
  });

  await testCase(77, 'relationship gate: a same-sex romance series is refused, a held one never reaches the catalogue', async () => {
    const gate = createRequire(import.meta.url)('../src/features/content/relationship-gate.js');
    // Unit level first, because a wrong decision here removes someone's work.
    assertEq(gate.classifyRelationship({ title: 'Love Under His Command' }).decision, 'reject', 'a known title is refused');
    assertEq(gate.classifyRelationship({ title: 'Something', tags: ['boys love'] }).decision, 'reject', 'an explicit tag is refused');
    assertEq(gate.classifyRelationship({ title: '百合之恋' }).decision, 'reject', 'an explicit Chinese marker is refused');
    assertEq(gate.classifyRelationship({ title: 'The Billionaire Heiress', tags: ['romance'] }).decision, 'allow', 'a plain romance is allowed');
    assertEq(gate.classifyRelationship({ title: 'Two Men and a Boat', synopsis: 'A male/male romance at sea.' }).decision, 'review', 'a synopsis-only signal is held, not refused');
    assertEq(gate.classifyRelationship({ title: 'Glory Road', tags: ['sports'] }).decision, 'allow', 'a short word inside another word does not match');

    // Write path: refused, and no row exists afterwards.
    const slug = 'gate-refused-' + Date.now();
    const refused = await req('POST', '/admin/series', { admin: true, body: { slug, title: 'Love Under His Command', tags: ['romance'] } });
    assertEq(refused.status, 422, 'the create is refused');
    const rowsAfterRefuse = await sqlRows('SELECT id FROM series WHERE slug=?', slug);
    assertEq(rowsAfterRefuse.length, 0, 'no row was created for a refused series');

    // Write path: held for review, created inactive, absent from the catalogue.
    const heldSlug = 'gate-held-' + Date.now();
    const held = await req('POST', '/admin/series', { admin: true, body: { slug: heldSlug, title: 'Held For Review', synopsis: 'A male/male romance at sea.' } });
    assertEq(held.status, 201, 'a held series is created rather than dropped');
    const heldRows = await sqlRows('SELECT id, isActive FROM series WHERE slug=?', heldSlug);
    assertEq(heldRows.length, 1, 'the held row exists for a person to look at');
    assertEq(Number(heldRows[0].isActive), 0, 'the held row is inactive, which the catalogue excludes');
    const search = await (await fetch(BASE + '/api/v1/search?q=Held+For+Review')).json();
    const titles = (search.data.series || []).map((x) => x.title);
    assert(!titles.includes('Held For Review'), 'a held series does not appear in the public catalogue');
  });

  // 79. Operations: the stats card and the waitlist export. The numbers come
  // from the tables that already record them, so this case writes rows the way
  // the site does and asks the dashboard's own endpoint what it sees.
  await testCase(79, 'ops stats: today and per-day counts come from site_events and interest_signups, and the waitlist exports as CSV', async () => {
    const today = new Date().toISOString().slice(0, 10);
    const yesterday = new Date(Date.now() - 86400e3).toISOString().slice(0, 10);
    const now = new Date().toISOString();
    await sqlExec('INSERT INTO site_events (day, kind, page, seriesSlug, n, updatedAt) VALUES (?,?,?,?,?,?)', today, 'view', '/ops-test-a', '', 7, now);
    await sqlExec('INSERT INTO site_events (day, kind, page, seriesSlug, n, updatedAt) VALUES (?,?,?,?,?,?)', today, 'view', '/ops-test-b', '', 3, now);
    await sqlExec('INSERT INTO site_events (day, kind, page, seriesSlug, n, updatedAt) VALUES (?,?,?,?,?,?)', today, 'series_click', '/', 'ops-test-series', 2, now);
    await sqlExec('INSERT INTO site_events (day, kind, page, seriesSlug, n, updatedAt) VALUES (?,?,?,?,?,?)', yesterday, 'view', '/ops-test-y', '', 5, now);
    await sqlExec('INSERT INTO interest_signups (id, kind, contact, contactKey, sourcePage, createdAt) VALUES (?,?,?,?,?,?)', 'ops-signup-1', 'email', 'ops-test@example.com', 'ops-test@example.com', 'ops-test', now);

    const r = await req('GET', '/admin/ops/stats?days=7', { admin: true });
    assertEq(r.status, 200, 'the stats endpoint answers');
    const d = r.json.data;
    assertEq(d.today.views, 10, 'page views today are the sum of the rows written today');
    assertEq(d.today.clicks, 2, 'series clicks today');
    assert(d.today.signups >= 1, 'the signup written now is counted today');
    assert(d.waitlist.total >= 1, 'the waitlist total counts the signup');
    assert(d.waitlist.bySource.some((s) => s.source === 'ops-test'), 'the source page is reported');
    const todayRow = d.daily.find((x) => x.day === today);
    const yRow = d.daily.find((x) => x.day === yesterday);
    assert(todayRow && todayRow.views === 10, 'the per-day table carries today');
    assert(yRow && yRow.views === 5, 'and yesterday');
    assert(d.library.seriesOnSite > 0, 'the library counts are filled');

    const csv = await fetch(API + '/admin/interest.csv', { headers: { 'X-Admin-Token': ADMIN_TOKEN } });
    assertEq(csv.status, 200, 'the CSV endpoint answers with the admin header');
    const text = await csv.text();
    assert(text.split('\n')[0].includes('contact'), 'the CSV starts with its header row');
    assert(text.includes('ops-test@example.com'), 'the signup is in the export');
  });

  // 80. Operations: genre and country per series. The gaps are counted, and the
  // country field round-trips through the write path that already exists.
  await testCase(80, 'ops classification: gaps are counted and a country round-trips through PATCH /admin/series/:id', async () => {
    const before = await req('GET', '/admin/ops/classification', { admin: true });
    assertEq(before.status, 200, 'the classification endpoint answers');
    const d = before.json.data;
    const dbNoGenre = Number((await sqlRows('SELECT COUNT(*) AS n FROM series WHERE genreId IS NULL'))[0].n);
    const dbNoCountry = Number((await sqlRows("SELECT COUNT(*) AS n FROM series WHERE country IS NULL OR TRIM(country)=''"))[0].n);
    assertEq(d.counts.noGenre, dbNoGenre, 'the missing-genre count matches the database');
    assertEq(d.counts.noCountry, dbNoCountry, 'the missing-country count matches the database');
    assertEq(d.counts.total, d.items.length, 'every series is listed');
    assert(d.genres.length >= 1, 'the genre list the select is filled from is not empty');
    assert(d.countries.length > 100, 'the country list carries the ISO set');

    const target = d.items[0];
    const bad = await req('PATCH', '/admin/series/' + encodeURIComponent(target.id), { admin: true, body: { country: 'CHN' } });
    assertEq(bad.status, 400, 'a three-letter country is refused');
    const good = await req('PATCH', '/admin/series/' + encodeURIComponent(target.id), { admin: true, body: { country: 'CN' } });
    assertEq(good.status, 200, 'a two-letter code is accepted');
    assertEq(good.json.data.country, 'CN', 'and stored uppercased');
    const after = await req('GET', '/admin/ops/classification', { admin: true });
    const row = after.json.data.items.find((s) => s.id === target.id);
    assert(row && row.country === 'CN' && row.missingCountry === false, 'the gap closes on the next read');
    assertEq(after.json.data.counts.noCountry, dbNoCountry - 1, 'and the count drops by exactly one');
  });

  // 81. Operations: storage against the site. The local provider is a real
  // bucket read through the same interface, so the grouping is exercised for
  // real: a slug with video, subtitles and a cover, a slug with a cover only,
  // and a series in the database with nothing in storage.
  await testCase(81, 'ops storage: reads the bucket, groups by slug, and shows what the site is missing', async () => {
    const fsx = await import('node:fs');
    const put = (rel, body = 'x') => { const full = path.join(OPS_MEDIA_DIR, rel); fsx.mkdirSync(path.dirname(full), { recursive: true }); fsx.writeFileSync(full, body); };
    put('episode-videos/series/ops-fixture/001-a.mp4');
    put('episode-videos/series/ops-fixture/002-b.mp4');
    put('uploads/series/ops-fixture/001-ar.vtt');
    put('series-covers/ops-fixture/poster.jpg');
    put('series-covers/ops-cover-only/poster.jpg');

    const setProvider = await req('POST', '/admin/media/storage', { admin: true, body: { media_provider: 'local' } });
    assertEq(setProvider.status, 200, 'the media provider can be switched to local for this check');
    try {
      const r = await req('GET', '/admin/ops/storage?refresh=1', { admin: true });
      assertEq(r.status, 200, 'the storage endpoint answers');
      const d = r.json.data;
      assertEq(d.summary.provider, 'local', 'it read the provider that is selected');
      assert(d.summary.keysRead >= 5, `it read the bucket (${d.summary.keysRead} keys)`);
      assertEq(d.summary.error, null, 'the bucket read did not fail');

      const fixture = d.storageOnly.find((x) => x.slug === 'ops-fixture');
      assert(fixture, 'a slug with files and no series row is reported as storage-only');
      assertEq(fixture.videos, 2, 'its two videos are counted');
      assertEq(fixture.subs, 1, 'its subtitle is counted');
      assertEq(fixture.covers, 1, 'its cover is counted');
      assert(d.storageOnly.some((x) => x.slug === 'ops-cover-only'), 'a cover-only slug is reported too');

      const seeded = d.items.find((x) => x.slug === 'alpha-fated-mate');
      assert(seeded, 'a series from the database is listed');
      assert(seeded.missing.includes('nothing in storage under this slug'), 'a series with no files says so in words');
      assertEq(seeded.storage.videos, 0, 'and its storage counts are zero');
    } finally {
      await req('POST', '/admin/media/storage', { admin: true, body: { media_provider: 'r2' } });
    }
  });

  // 82. Operations: the import queue. The dashboard only writes a row; the drain
  // is the importer's, and every claim has to end in a recorded outcome.
  await testCase(82, 'ops import queue: one request per series, and the drain records done or refused', async () => {
    const first = await req('POST', '/admin/ops/import/ops-fixture', { admin: true });
    assertEq(first.status, 201, 'the first click queues a request');
    assertEq(first.json.data.queued, true, 'and says it queued it');
    const second = await req('POST', '/admin/ops/import/ops-fixture', { admin: true });
    assertEq(second.status, 200, 'the second click is not an error');
    assertEq(second.json.data.queued, false, 'but it does not stack a second request');
    assert(second.json.data.reason.includes('already queued'), 'and it says why');
    const rows = await sqlRows("SELECT status, requestedBy FROM ops_import_requests WHERE seriesSlug='ops-fixture'");
    assertEq(rows.length, 1, 'exactly one row exists for the series');
    assert(rows[0].requestedBy.length > 0, 'the row records who asked');

    const queue = createRequire(import.meta.url)('../scripts/import-queue.cjs');
    const db = {
      all: (sql, ...p) => sqlRows(sql, ...p),
      get: async (sql, ...p) => (await sqlRows(sql, ...p))[0],
      run: (sql, ...p) => sqlExec(sql, ...p),
    };
    const done = await queue.drainImportQueue({ db, importSeries: async (slug) => ({ imported: [{ slug, episodes: 3, subtitles: 2, cover: true, missing: [] }] }), log: { log: () => {} } });
    assertEq(done.claimed, 1, 'the drain claimed the queued request');
    assertEq(done.done, 1, 'and recorded it done');
    const afterDone = (await sqlRows("SELECT status, result, finishedAt FROM ops_import_requests WHERE seriesSlug='ops-fixture'"))[0];
    assertEq(afterDone.status, 'done', 'the row says done');
    assert(afterDone.result.includes('imported 3 episode(s)'), 'the result is the truth of what happened, not a status code');
    assert(afterDone.finishedAt, 'and it is stamped');

    await req('POST', '/admin/ops/import/ops-second', { admin: true });
    const refused = await queue.drainImportQueue({ db, importSeries: async (slug) => ({ refused: [{ slug, reason: 'no valid episode file; series not created' }] }), log: { log: () => {} } });
    assertEq(refused.refused, 1, 'a refusal is recorded as refused');
    const afterRefused = (await sqlRows("SELECT status, result FROM ops_import_requests WHERE seriesSlug='ops-second'"))[0];
    assertEq(afterRefused.status, 'refused', 'the row says refused');
    assert(afterRefused.result.includes('no valid episode file'), 'with the importer\'s own reason');

    const list = await req('GET', '/admin/ops/imports', { admin: true });
    assertEq(list.status, 200, 'the queue reads back');
    assert(list.json.data.heartbeat && list.json.data.heartbeat.ageSeconds < 600, 'the drain left a fresh heartbeat');
    assertEq(list.json.data.alive, true, 'so the screen can say the importer is alive');
  });

  // 83. Operations: system health. The coin check is the one that would have
  // caught tonight's report, so it is exercised with a planted disagreement.
  await testCase(83, 'ops health: the coin ledger check finds an account whose balance its ledger does not explain', async () => {
    const baseline = (await req('GET', '/admin/ops/health?storage=0', { admin: true })).json.data;
    const baseCoin = baseline.checks.find((c) => c.id === 'coins');
    assert(baseCoin, 'the health page carries a coin check');
    const baseMismatch = Number(baseCoin.extra.mismatched);

    const now = new Date().toISOString();
    await sqlExec('INSERT INTO users (id, firebaseUid, name, coinBalance, createdAt, updatedAt) VALUES (?,?,?,?,?,?)', 'ops-coin-user', 'ops-coin-uid', 'Ops Coin User', 100, now, now);
    await sqlExec('INSERT INTO coin_transactions (id, userId, amount, type, createdAt) VALUES (?,?,?,?,?)', 'ops-coin-tx-1', 'ops-coin-user', 40, 'welcome', now);

    const r = await req('GET', '/admin/ops/health?storage=0', { admin: true });
    assertEq(r.status, 200, 'the health endpoint answers');
    const coin = r.json.data.checks.find((c) => c.id === 'coins');
    assertEq(coin.ok, false, 'a balance its ledger cannot explain is a failed check');
    assertEq(Number(coin.extra.mismatched), baseMismatch + 1, 'exactly one more account disagrees');
    const worst = coin.extra.worst.find((w) => w.id === 'ops-coin-user');
    assert(worst, 'the account is named in the worst list');
    assertEq(Number(worst.balance), 100, 'with its balance');
    assertEq(Number(worst.ledger), 40, 'and the ledger total');
    assertEq(Number(worst.delta), -60, 'and the difference, signed');
    assertEq(r.json.data.checks.find((c) => c.id === 'database').ok, true, 'the database check still passes');

    await sqlExec('UPDATE users SET coinBalance=40 WHERE id=?', 'ops-coin-user');
    const fixed = await req('GET', '/admin/ops/health?storage=0', { admin: true });
    assertEq(Number(fixed.json.data.checks.find((c) => c.id === 'coins').extra.mismatched), baseMismatch, 'fixing the balance closes the check');
  });


} catch (e) {
  failed++;
  log(`FATAL: ${e.message}`);
} finally {
  const total = passed + failed + gaps;
  log('');
  log(`SUMMARY: total=${total} passed=${passed} failed=${failed} known-gaps=${gaps}`);
  if (failures.length) {
    log('FAILURES:');
    failures.forEach((f) => log(`  - ${f}`));
  }
  log(failed === 0 ? 'RESULT: ALL PASS' : 'RESULT: FAILURES PRESENT');
  try { fs.writeFileSync(OUT_FILE, lines.join('\n') + '\n'); } catch { /* ignore */ }
  if (process.env.DUMP_SERVER_LOG) { try { fs.writeFileSync(process.env.DUMP_SERVER_LOG, serverLog); } catch { /* ignore */ } }
  child.kill('SIGTERM');
  await new Promise((r) => setTimeout(r, 300));
  try { await dropTestDatabase(dbName); } catch (e) { log(`WARN could not drop ${dbName}: ${e.message}`); }
  process.exit(failed === 0 ? 0 : 1);
}
