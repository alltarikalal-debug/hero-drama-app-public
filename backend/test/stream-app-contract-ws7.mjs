// HERO DRAMA / WS7 app-parity gate.
//
// The app calls thirteen routes that the deployed Worker does not serve. This
// gate covers all thirteen plus the X-Server-Time-Ms header the client clock
// anchors on, so a merge that drops one fails here instead of on a phone.
//
//   node test/stream-app-contract-ws7.mjs        -> exit 0 when every case passes
//
// Plain node, no dependencies. It boots the real server on a random port
// against its own throwaway MySQL database, builds its own fixture through the
// admin API, then checks shapes and payout rules.
//
// The three routes WS7 adds (GET /comments/:id, GET /missions, POST
// /missions/claim) live in src/features/ and are reached through the feature
// registry (src/extensions.js), the same way the app reaches them.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import net from 'node:net';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createTestDatabase, dropTestDatabase, testDatabaseEnv } from './lib/mysql-test-db.mjs';
import mysql from 'mysql2/promise';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const ADMIN_TOKEN = 'ws7-gate-admin-token-123456';
const JWT_SECRET = 'ws7-gate-jwt-secret-0123456789abcdef';
const OUT_FILE = path.join(__dirname, 'WS7_GATE_RUN.txt');

const lines = [];
function log(...a) { const s = a.join(' '); lines.push(s); console.log(s); }

let passed = 0; const failures = []; const skipped = [];
async function contract(name, fn) {
  try {
    const detail = await fn();
    if (detail && detail.skip) { skipped.push(`${name}: ${detail.skip}`); log(`SKIP ${name} -- ${detail.skip}`); return; }
    passed++; log(`PASS ${name}${detail ? ` -- ${detail}` : ''}`);
  } catch (e) { failures.push(`${name}: ${e.message}`); log(`FAIL ${name} -- ${e.message}`); }
}
function assert(cond, msg) { if (!cond) throw new Error(msg || 'assertion failed'); }
const isNum = (v, m) => assert(typeof v === 'number' && Number.isFinite(v), `${m}: expected number, got ${JSON.stringify(v)}`);
const isStr = (v, m) => assert(typeof v === 'string' && v.length > 0, `${m}: expected non-empty string, got ${JSON.stringify(v)}`);
const isBool = (v, m) => assert(typeof v === 'boolean', `${m}: expected boolean, got ${JSON.stringify(v)}`);
const isArr = (v, m) => assert(Array.isArray(v), `${m}: expected array, got ${JSON.stringify(v)}`);
function hasKeys(obj, keys, where) {
  assert(obj && typeof obj === 'object', `${where}: expected object`);
  const missing = keys.filter((k) => !(k in obj));
  assert(missing.length === 0, `${where}: missing ${missing.join(', ')}`);
}
function freePort() {
  return new Promise((resolve, reject) => {
    const srv = net.createServer();
    srv.on('error', reject);
    srv.listen(0, '127.0.0.1', () => { const p = srv.address().port; srv.close(() => resolve(p)); });
  });
}

// Its own MySQL database per run, dropped at the end. DB_NAME is never inherited,
// so a gate run can never touch the real database.
const dbName = await createTestDatabase('ws7');
const port = await freePort();
const child = spawn(process.execPath, [path.join(BACKEND, 'src', 'server.js')], {
  cwd: BACKEND,
  env: {
    ...process.env,
    PORT: String(port),
    ...testDatabaseEnv(dbName),
    FIREBASE_AUTH_DEV: '1',
    ADMIN_TOKEN,
    JWT_SECRET,
    NODE_ENV: 'test',
  },
  stdio: ['ignore', 'pipe', 'pipe'],
});
let serverLog = '';
child.stdout.on('data', (d) => { serverLog += d; });
child.stderr.on('data', (d) => { serverLog += d; });
const base = `http://127.0.0.1:${port}/api/v1`;

async function req(method, urlPath, { token, admin, body } = {}) {
  const headers = { 'Content-Type': 'application/json', 'X-Platform': 'android', 'X-App-Version': '1.1.22', 'X-Device-Id': 'ws7-gate-device', 'X-Locale': 'en' };
  if (token) headers.Authorization = `Bearer ${token}`;
  if (admin) headers['X-Admin-Token'] = ADMIN_TOKEN;
  const res = await fetch(base + urlPath, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* keep raw */ }
  return { status: res.status, json, text, headers: res.headers };
}

async function waitForServer() {
  const deadline = Date.now() + 30000;
  while (Date.now() < deadline) {
    try { const r = await fetch(`http://127.0.0.1:${port}/health`); if (r.ok) return; } catch { /* not up yet */ }
    await new Promise((r) => setTimeout(r, 150));
  }
  throw new Error('server did not boot in 30s:\n' + serverLog);
}

let exitCode = 1;
try {
  await waitForServer();
  log(`WS7 app-parity gate against http://127.0.0.1:${port} (MySQL database ${dbName})`);

  // ---------- fixture through the admin API ----------
  const genre = await req('POST', '/admin/genres', { admin: true, body: { slug: 'ws7-genre', name: 'WS7 Genre', sortOrder: 1 } });
  assert(genre.status === 201 || genre.status === 200, `genre create ${genre.status} ${genre.text}`);
  const genreId = (genre.json.data.id || genre.json.data.slug);
  const series = await req('POST', '/admin/series', {
    admin: true,
    body: {
      slug: 'ws7-series', title: 'WS7 Series', genreId, releaseYear: 2026, language: 'zh', country: 'CN',
      totalEpisodes: 2, totalSeasons: 1, tags: ['ws7'],
    },
  });
  assert(series.status === 201, `series create ${series.status} ${series.text}`);
  const seriesId = series.json.data.id;
  const freeEp = await req('POST', '/admin/episodes', { admin: true, body: { seriesId, episodeNumber: 1, title: 'Free One', videoUrl: 'https://cdn.example.com/free.mp4', isFree: true, coinCost: 0, durationSeconds: 60 } });
  assert(freeEp.status === 201, `episode create ${freeEp.status} ${freeEp.text}`);
  const mission = await req('POST', '/admin/missions', { admin: true, body: { slug: 'ws7-mission', title: 'Check in today', metric: 'checkin', target: 1, coins: 5, sortOrder: 1 } });
  assert(mission.status === 201 || mission.status === 200, `mission create ${mission.status} ${mission.text}`);

  const login = await req('POST', '/auth/firebase', { body: { idToken: 'ws7-gate-user-token' } });
  assert(login.status === 200, `login ${login.status} ${login.text}`);
  const token = login.json.data.tokens.accessToken;
  const userId = login.json.data.user.id;
  const balanceOf = async () => (await req('GET', '/me/coins', { token })).json.data.balance;

  // ---------- the header the client clock anchors on ----------
  await contract('X-Server-Time-Ms on every response (client clock anchor)', async () => {
    const r = await req('GET', '/home', { token });
    const raw = r.headers.get('x-server-time-ms');
    assert(raw, 'no X-Server-Time-Ms header — TimeService never anchors, so every client-side daily mechanic runs on the device clock');
    const ms = Number(raw);
    isNum(ms, 'X-Server-Time-Ms');
    const drift = Math.abs(Date.now() - ms);
    assert(drift < 10 * 60 * 1000, `X-Server-Time-Ms is ${Math.round(drift / 1000)}s from the runner clock`);
    return `${ms}`;
  });

  // ---------- 1. catalogue facets ----------
  await contract('GET /catalogue/facets: real countries, years and genres', async () => {
    const r = await req('GET', '/catalogue/facets', { token });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    const d = r.json.data;
    isArr(d.countries, 'facets.countries');
    isArr(d.years, 'facets.years');
    isArr(d.genres, 'facets.genres');
    for (const c of d.countries) assert(typeof c === 'string' && c.length > 0, `facets.countries holds a non-string: ${JSON.stringify(c)}`);
    assert(d.countries.includes('CN'), `facets.countries must carry the fixture's country CN, got ${JSON.stringify(d.countries)} — a language code here is the wrong field`);
    assert(d.years.includes('2026'), `facets.years must carry 2026, got ${JSON.stringify(d.years)}`);
    assert(d.genres.some((g) => g.id === genreId), `facets.genres must carry the fixture genre ${genreId}`);
    return `${d.countries.length} countries, ${d.years.length} years, ${d.genres.length} genres`;
  });

  // ---------- 2. arena standing ----------
  await contract('GET /arena/standing: real rows, me, and every row flagged simulated or not', async () => {
    const r = await req('GET', '/arena/standing?tab=weekly', { token });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    const d = r.json.data;
    isArr(d.top, 'arena.top');
    assert(d.top.length >= 1, 'arena.top is empty: the board has no rows at all');
    for (const row of d.top) {
      hasKeys(row, ['id', 'name', 'level', 'bond', 'weeklyPoints', 'simulated'], 'arena.top[]');
      isStr(row.id, 'arena.top[].id');
      isNum(row.level, 'arena.top[].level');
      isNum(row.bond, 'arena.top[].bond');
      isNum(row.weeklyPoints, 'arena.top[].weeklyPoints');
      isBool(row.simulated, 'arena.top[].simulated');
    }
    hasKeys(d.me, ['id', 'weeklyPoints', 'isMe'], 'arena.me');
    assert(d.me.isMe === true, 'arena.me.isMe must be true');
    isNum(d.myRank, 'arena.myRank');
    isNum(d.total, 'arena.total');
    assert(d.myRank >= 1, `arena.myRank is ${d.myRank}`);
    assert(d.total >= d.top.length, `arena.total ${d.total} < rows ${d.top.length}`);
    const simulated = d.top.filter((x) => x.simulated).length;
    return `${d.top.length} rows, ${simulated} flagged simulated, me at ${d.myRank}/${d.total}`;
  });

  // ---------- 3-4. game status ----------
  for (const game of ['snake', 'match3']) {
    await contract(`GET /games/${game}/status: today's earnings, cap and rate from the server`, async () => {
      const r = await req('GET', `/games/${game}/status`, { token });
      assert(r.status === 200, `status ${r.status} ${r.text}`);
      hasKeys(r.json.data, ['earnedToday', 'dailyCap', 'pointsPerCoin'], `games/${game}/status`);
      isNum(r.json.data.earnedToday, 'earnedToday');
      isNum(r.json.data.dailyCap, 'dailyCap');
      isNum(r.json.data.pointsPerCoin, 'pointsPerCoin');
      return `earned ${r.json.data.earnedToday}/${r.json.data.dailyCap} at ${r.json.data.pointsPerCoin} pts a coin`;
    });
  }

  // ---------- 5-6. game score ----------
  await contract('POST /games/snake/score: a plausible run pays from the server', async () => {
    const before = await balanceOf();
    const r = await req('POST', '/games/snake/score', { token, body: { score: 30, durationMs: 10000 } });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    const d = r.json.data;
    hasKeys(d, ['success', 'coins', 'balance', 'pointsPerCoin', 'dailyCap', 'earnedToday'], 'snake score');
    assert(d.success === true, `success is ${d.success}, expected true for a plausible run`);
    isNum(d.coins, 'snake.coins');
    assert(d.coins > 0, 'a plausible run paid nothing');
    assert(d.balance === before + d.coins, `balance ${d.balance} != ${before} + ${d.coins}`);
    return `${d.coins} coins, balance ${d.balance}`;
  });

  await contract('POST /games/match3/score: an implausible score pays nothing', async () => {
    const before = await balanceOf();
    const r = await req('POST', '/games/match3/score', { token, body: { score: 100000, durationMs: 1000 } });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    assert(r.json.data.success === false, 'an impossible score was accepted');
    assert(r.json.data.coins === 0, `an impossible score paid ${r.json.data.coins}`);
    assert((await balanceOf()) === before, 'the balance moved on a rejected score');
    return 'rejected, balance unchanged';
  });

  // ---------- 7. coin bubble ----------
  await contract('POST /rewards/bubble: pays once per sourceId, then answers duplicate', async () => {
    const before = await balanceOf();
    const first = await req('POST', '/rewards/bubble', { token, body: { sourceId: 'ws7-bubble-1', points: 3 } });
    assert(first.status === 200, `status ${first.status} ${first.text}`);
    hasKeys(first.json.data, ['success', 'coins', 'balance', 'duplicate'], 'bubble');
    assert(first.json.data.success === true && first.json.data.duplicate === false, 'the first bubble did not pay');
    const paid = first.json.data.coins;
    assert(paid > 0 && paid <= 5, `a bubble paid ${paid}, expected 1..5`);
    const afterFirst = await balanceOf();
    assert(afterFirst === before + paid, `balance ${afterFirst} != ${before} + ${paid}`);
    const replay = await req('POST', '/rewards/bubble', { token, body: { sourceId: 'ws7-bubble-1', points: 3 } });
    assert(replay.json.data.duplicate === true, 'a replayed bubble was not marked duplicate');
    assert(replay.json.data.coins === 0, `a replayed bubble paid ${replay.json.data.coins}`);
    assert((await balanceOf()) === afterFirst, 'a replayed bubble moved the balance');
    return `${paid} coins, replay answered duplicate`;
  });

  // ---------- 8. lantern ----------
  await contract('POST /rewards/lantern: one coin a tap up to the server cap, then capped', async () => {
    let paid = 0; let capped = false; let cap = null;
    for (let i = 0; i < 12; i++) {
      const r = await req('POST', '/rewards/lantern', { token });
      assert(r.status === 200, `status ${r.status} ${r.text}`);
      const d = r.json.data;
      hasKeys(d, ['success', 'coins', 'balance'], 'lantern');
      if (d.success === true) { paid += d.coins; assert(d.coins === 1, `a lantern tap paid ${d.coins}, expected 1`); }
      else { capped = d.capped === true; cap = paid; break; }
    }
    assert(capped, 'the lantern never capped: 12 taps all paid');
    assert(paid === 5, `the lantern paid ${paid} coins before capping, expected the default cap of 5`);
    return `${paid} taps paid, then capped`;
  });

  // ---------- 9. rewarded-ad session ----------
  await contract('POST /rewards/ad/session: mints a single-use token the claim requires', async () => {
    const s = await req('POST', '/rewards/ad/session', { token });
    assert(s.status === 200, `status ${s.status} ${s.text}`);
    assert(s.json.data.success === true, `session refused: ${JSON.stringify(s.json.data)}`);
    isStr(s.json.data.adToken, 'adToken');
    const bare = await req('POST', '/rewards/ad', { token, body: { amount: 999999 } });
    assert(bare.status === 403 && bare.json.error && bare.json.error.code === 'AD_TOKEN_INVALID',
      `a bare claim answered ${bare.status} ${bare.text}: it must be refused without the session token`);
    const advance = await req('POST', '/admin/clock/advance', { admin: true, body: { seconds: 20 } });
    assert(advance.status === 200, `clock advance ${advance.status} ${advance.text}`);
    const claim = await req('POST', '/rewards/ad', { token, body: { amount: 999999, adToken: s.json.data.adToken } });
    assert(claim.status === 200, `claim ${claim.status} ${claim.text}`);
    assert(claim.json.data.success === true, `claim refused: ${JSON.stringify(claim.json.data)}`);
    const paid = claim.json.data.coins;
    isNum(paid, 'ad.coins');
    assert(paid > 0 && paid !== 999999, `the client's amount was used as the payout: ${paid}`);
    return `${paid} coins from the server's own amount`;
  });

  // ---------- 10. missions list ----------
  await contract('GET /missions: the server mission list, same rows /rewards carries', async () => {
    const r = await req('GET', '/missions', { token });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    const items = r.json.data.items;
    isArr(items, 'missions.items');
    const mine = items.find((m) => m.slug === 'ws7-mission');
    assert(mine, 'the fixture mission is missing from the list');
    hasKeys(mine, ['slug', 'title', 'coins', 'progress', 'target', 'completed', 'claimed'], 'missions.items[]');
    isNum(mine.coins, 'mission.coins'); isNum(mine.progress, 'mission.progress'); isNum(mine.target, 'mission.target');
    const rewards = await req('GET', '/rewards', { token });
    const fromRewards = (rewards.json.data.missions || []).map((m) => m.slug).sort();
    const fromRoute = items.map((m) => m.slug).sort();
    assert(JSON.stringify(fromRewards) === JSON.stringify(fromRoute), 'GET /missions and /rewards disagree about the mission list');
    return `${items.length} missions, identical to /rewards`;
  });

  // ---------- 11. missions claim ----------
  await contract('POST /missions/claim: refuses before the target, pays once, then ALREADY_CLAIMED', async () => {
    const early = await req('POST', '/missions/claim', { token, body: { slug: 'ws7-mission' } });
    assert(early.status === 403 && early.json.error.code === 'MISSION_INCOMPLETE',
      `a claim before the target answered ${early.status} ${early.text}`);
    const checkin = await req('POST', '/rewards/checkin', { token });
    assert(checkin.status === 200, `checkin ${checkin.status} ${checkin.text}`);
    const before = await balanceOf();
    const claim = await req('POST', '/missions/claim', { token, body: { slug: 'ws7-mission' } });
    assert(claim.status === 200, `claim ${claim.status} ${claim.text}`);
    assert(claim.json.data.success === true, 'the claim did not pay');
    isNum(claim.json.data.coins, 'claim.coins');
    assert(claim.json.data.coins === 5, `paid ${claim.json.data.coins}, the mission is worth 5`);
    assert(claim.json.data.balance === before + 5, `balance ${claim.json.data.balance} != ${before} + 5`);
    const again = await req('POST', '/missions/claim', { token, body: { slug: 'ws7-mission' } });
    assert(again.status === 409 && again.json.error.code === 'ALREADY_CLAIMED', `a second claim answered ${again.status} ${again.text}`);
    return 'refused, paid 5, then 409';
  });

  // ---------- 12. accessories purchase ----------
  // The price is the server's. Before this case was rewritten, the endpoint
  // charged parseInt(body.cost) and this case asserted exactly that, so a client
  // could buy a 250-coin item for 1 coin and the gate called it a coin sink that
  // cannot overdraw. The old case is not weakened here: it is replaced by one
  // that asks for the cheap price and checks what was actually charged.
  await contract('POST /accessories/purchase: the server prices it, and an item is bought once', async () => {
    const grant = await req('POST', `/admin/users/${userId}/coins`, { admin: true, body: { amount: 500 } });
    assert(grant.status === 200, `grant ${grant.status} ${grant.text}`);
    const before = await balanceOf();
    // A client that asks for 1 coin is charged the catalogue price of 250.
    const cheap = await req('POST', '/accessories/purchase', { token, body: { itemId: 'earrings', cost: 1 } });
    assert(cheap.status === 200, `status ${cheap.status} ${cheap.text}`);
    assert(cheap.json.data.success === true, `purchase refused: ${JSON.stringify(cheap.json.data)}`);
    assert(cheap.json.data.coins === 250, `charged ${cheap.json.data.coins}, the catalogue price of the earrings is 250`);
    const after = await balanceOf();
    assert(after === before - 250, `balance ${after} != ${before} - 250: a client-supplied price was honoured`);
    assert(cheap.json.data.balance === after, `response balance ${cheap.json.data.balance} != /me/coins ${after}`);
    // The second purchase is refused and charges nothing.
    const again = await req('POST', '/accessories/purchase', { token, body: { itemId: 'earrings', cost: 1 } });
    assert(again.status === 409, `a second purchase answered ${again.status} ${again.text}`);
    assert(again.json.error.code === 'ALREADY_OWNED', `code ${again.json.error.code}, expected ALREADY_OWNED`);
    assert((await balanceOf()) === after, 'a refused second purchase changed the balance');
    // An item nobody priced is refused, and nothing is charged.
    const unknown = await req('POST', '/accessories/purchase', { token, body: { itemId: 'no-such-item', cost: 1 } });
    assert(unknown.status === 404, `an unknown item answered ${unknown.status} ${unknown.text}`);
    assert(unknown.json.error.code === 'UNKNOWN_ITEM', `code ${unknown.json.error.code}, expected UNKNOWN_ITEM`);
    assert((await balanceOf()) === after, 'an unknown item changed the balance');
    // Too poor for a real item: put the balance at 25, then try the 400-coin
    // necklace. The balance is drained deliberately rather than assumed, because
    // the first version of this case guessed it would be 250 and the purchase
    // succeeded at a balance of 325 - a test that depends on what the account
    // happened to hold is a test that passes or fails for the wrong reason.
    const beforeDrain = await balanceOf();
    const drain = await req('POST', `/admin/users/${userId}/coins`, { admin: true, body: { amount: 25 - beforeDrain } });
    assert(drain.status === 200, `drain ${drain.status} ${drain.text}`);
    assert(drain.json.data.balance === 25, `balance ${drain.json.data.balance} != 25 after the drain`);
    const necklace = await req('POST', '/accessories/purchase', { token, body: { itemId: 'necklace', cost: 1 } });
    assert(necklace.status === 402, `a purchase beyond the balance answered ${necklace.status} ${necklace.text}`);
    assert(necklace.json.error.code === 'INSUFFICIENT_COINS', `code ${necklace.json.error.code}, expected INSUFFICIENT_COINS`);
    assert((await balanceOf()) === 25, 'a refused purchase changed the balance');
    return `asked for 1, charged 250, refused a repeat, an unknown id and an overdraw; balance 25`;
  });

  // ---------- 12b. one device key, more than one guest row ----------
  // On 2026-12-19 one test device owned 18 guest rows under a single key, with
  // balances from 30 to 58, because the app sent Android Build.ID as its deviceId
  // and every anonymous Firebase uid minted a new row under it. This route used
  // to answer with the OLDEST row, so an install could be handed an account it
  // never used. The case below is the one that fails on that code.
  await contract('POST /auth/guest: a key that owns several rows answers with the one that has activity', async () => {
    const key = 'ws7-shared-device-key';
    const first = await req('POST', '/auth/guest', { body: { deviceId: key } });
    assert(first.status === 200, `first guest ${first.status} ${first.text}`);
    const oldestId = first.json.data.user.id;

    // A second row under the same key: newer, and with real ledger activity. That
    // is the shape the field produced, and the row a person actually earned on.
    const env = testDatabaseEnv(dbName);
    const conn = await mysql.createConnection({ host: env.DB_HOST, port: Number(env.DB_PORT), user: env.DB_USER, password: env.DB_PASSWORD, database: env.DB_NAME });
    const activeId = 'ws7-guest-active';
    const t = new Date().toISOString();
    await conn.query(
      'INSERT INTO users(id,firebaseUid,email,name,image,deviceId,isGuest,coinBalance,createdAt,updatedAt,linkedAt,referralCode,xp) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)',
      [activeId, null, null, null, null, key, 1, 480, t, t, t, 'WS7ACTIVE', 0]);
    for (let i = 0; i < 3; i++) {
      await conn.query(
        'INSERT INTO coin_transactions(id,userId,amount,type,refId,balanceAfter,createdAt) VALUES(?,?,?,?,?,?,?)',
        [`ws7-active-tx-${i}`, activeId, 10, 'test', null, 10 * (i + 1), t]);
    }

    const again = await req('POST', '/auth/guest', { body: { deviceId: key } });
    assert(again.status === 200, `second guest ${again.status} ${again.text}`);
    assert(again.json.data.user.id === activeId,
      `answered with ${again.json.data.user.id}; the key owns two rows and the answer has to be the one with ledger activity (${activeId}), not the oldest (${oldestId})`);
    assert(again.json.data.deviceRows === 2,
      `deviceRows is ${again.json.data.deviceRows}; an ambiguous key has to say so rather than pick silently`);

    // And nothing was deleted: the older row is still there with its own balance.
    const [stillThere] = await conn.query('SELECT id, coinBalance FROM users WHERE id=?', [oldestId]);
    await conn.end();
    assert(stillThere.length === 1, 'the older row was deleted, which is not this route\'s decision to make');

    return `two rows under one key, answered with the active one, deviceRows 2, the older row still present`;
  });

  // ---------- 13. one comment ----------
  await contract('the three added routes answer 401 UNAUTHORIZED without a token', async () => {
    for (const [method, path] of [['GET', '/missions'], ['POST', '/missions/claim'], ['GET', '/comments/ws7-any']]) {
      const r = await req(method, path, { body: method === 'POST' ? { slug: 'ws7-mission' } : undefined });
      assert(r.status === 401, `${method} ${path} answered ${r.status} without a token, expected 401`);
      assert(r.json && r.json.error && r.json.error.code === 'UNAUTHORIZED', `${method} ${path} error code is ${r.json && r.json.error && r.json.error.code}`);
      assert(typeof r.json.error.message === 'string' && r.json.error.message.length > 0, `${method} ${path} has no error message`);
    }
    return 'all three refuse an anonymous caller';
  });

  await contract('GET /comments/:id: reads the comment the app just posted', async () => {
    const post = await req('POST', `/series/${seriesId}/comments`, { token, body: { body: 'ws7 gate comment' } });
    assert(post.status === 201, `comment create ${post.status} ${post.text}`);
    const id = post.json.data.comment.id;
    const read = await req('GET', `/comments/${encodeURIComponent(id)}`, { token });
    assert(read.status === 200, `status ${read.status} ${read.text}`);
    hasKeys(read.json.data.comment, ['id', 'body', 'createdAt', 'userName', 'mine'], 'comment');
    assert(read.json.data.comment.body === 'ws7 gate comment', 'the comment body came back different');
    assert(read.json.data.comment.mine === true, 'the author was not recognised as mine');
    const missing = await req('GET', '/comments/ws7-no-such-comment', { token });
    assert(missing.status === 404 && missing.json.error.code === 'NOT_FOUND', `an unknown id answered ${missing.status} ${missing.text}`);
    return 'read back, unknown id 404';
  });
  // ---------- 14. the Coin Thief's door ----------
  // The server has had the thief machine since F7 and no route ever called it:
  // the client ran its own copy over a device-local ledger, so a win paid coins
  // the account never received. A route with no case here is a route a merge can
  // drop without anyone noticing, so this is the check that it exists and that
  // its numbers are the server's.
  await contract('POST /thief/state: the server answers the machine it owns', async () => {
    const r = await req('POST', '/thief/state', { token });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    const d = r.json.data;
    assert(d.enabled === true, 'the thief is disabled in the default config');
    assert(typeof d.phase === 'string', 'phase is not a string');
    assert(['none', 'warning', 'active', 'protectedWin', 'robbed', 'spared'].includes(d.phase),
      `phase ${d.phase} is not one the client can render`);
    isNum(d.needed, 'thief.needed');
    isNum(d.balance, 'thief.balance');
    assert(d.balance === await balanceOf(), `thief.balance ${d.balance} is not the account balance`);
    isArr(d.history, 'thief.history');
    // A brand-new account cannot be armed yet: the quest starts on day
    // startDay, and this user was created seconds ago. The case asserts the
    // machine ran and answered, not a payout it cannot have earned.
    assert(d.phase === 'none', `a fresh account came back ${d.phase}; day one is not a quest day`);
    const anon = await req('POST', '/thief/state', {});
    assert(anon.status === 401, `an anonymous caller got ${anon.status}, expected 401`);
    return `phase ${d.phase}, needed ${d.needed}, balance ${d.balance}, anonymous 401`;
  });
  // ---------- 15. the web player stops at the preview ----------
  // On 19 December /api/v1/watch/<slug>/<n>/video.mp4 served any episode of any
  // series to a caller with no session: one URL per episode number and the whole
  // catalogue was watchable from a browser. The rule now: the free preview needs
  // no session, everything past the free episodes needs a session and that
  // episode's unlock, and a refusal is a 403 that says why rather than a redirect
  // that plays.
  //
  // Episode 5, not episode 2, on purpose: the preview length is the
  // web_preview_episodes setting, and a case that assumed it was 1 would pass or
  // fail on that setting rather than on the rule.
  await contract('GET /watch/:slug/:n/video.mp4: the preview is free, the rest is not', async () => {
    const ep5 = await req('POST', '/admin/episodes', { admin: true, body: { seriesId, episodeNumber: 5, title: 'Paid Five', videoUrl: 'https://cdn.example.com/paid.mp4', isFree: false, coinCost: 50, durationSeconds: 60 } });
    assert(ep5.status === 201, `episode 5 create ${ep5.status} ${ep5.text}`);
    const anon5 = await req('GET', '/watch/ws7-series/5/video.mp4');
    assert(anon5.status === 403, `episode 5 without a session answered ${anon5.status}, expected 403`);
    assert(anon5.json && anon5.json.error && anon5.json.error.code === 'EPISODE_LOCKED', `episode 5 error code is ${anon5.json && anon5.json.error && anon5.json.error.code}`);
    assert(!anon5.headers.get('location'), 'the refusal carries a Location header, so it still sends the caller to a video');
    const tok5 = await req('GET', '/watch/ws7-series/5/video.mp4', { token });
    assert(tok5.status === 403, `episode 5 with a session but no unlock answered ${tok5.status}, expected 403`);
    const anon1 = await req('GET', '/watch/ws7-series/1/video.mp4');
    assert(anon1.status !== 403 && anon1.status !== 401, `episode 1 without a session answered ${anon1.status}; the free preview must be reachable without a session`);
    return `ep5 anon 403, ep5 session-no-unlock 403, ep1 anon ${anon1.status}`;
  });
  // ---------- 16. the caption track is gated the same way ----------
  // The handler this replaces served the video and the caption files from one
  // route, so gating the video alone would have taken episode 1's subtitles with
  // it. This case proves the caption path is reachable without a session, that
  // it refuses an episode past the free ones, and that it serves .vtt only. The
  // bytes of a real track are not provable here: this fixture uploads no
  // captions, so a language with no track must answer 404 and not 500.
  await contract('GET /watch/:slug/:n/:lang.vtt: reachable for the preview, refused past it', async () => {
    const anon1 = await req('GET', '/watch/ws7-series/1/en.vtt');
    assert(anon1.status === 404, `episode 1 captions with no track answered ${anon1.status}, expected 404 (the path must be reachable, not 401)`);
    const anon5 = await req('GET', '/watch/ws7-series/5/en.vtt');
    assert(anon5.status === 403, `episode 5 captions without a session answered ${anon5.status}, expected 403`);
    assert(anon5.json && anon5.json.error && anon5.json.error.code === 'EPISODE_LOCKED', `episode 5 caption error code is ${anon5.json && anon5.json.error && anon5.json.error.code}`);
    // Only .vtt is served. A .srt is not in the public gate's pattern at all, so
    // the gate refuses it before the route sees it (401); a .vtt in a language
    // with no track reaches the route and gets a 404. Either refusal is the
    // requirement; what must never happen is 200 with a subtitle body.
    const notVtt = await req('GET', '/watch/ws7-series/1/en.srt');
    assert(notVtt.status === 401 || notVtt.status === 404,
      `a .srt request answered ${notVtt.status}; only .vtt is served, so it must be refused`);
    assert(!/text\/vtt/i.test(String(notVtt.headers.get('content-type') || '')),
      'a .srt request came back with a subtitle content type');
    const tok5 = await req('GET', '/watch/ws7-series/5/en.vtt', { token });
    assert(tok5.status === 403, `episode 5 captions with a session but no unlock answered ${tok5.status}, expected 403`);
    return `ep1 404 (no track), ep5 anon 403, ep5 session-no-unlock 403, .srt 404`;
  });
} catch (e) {
  failures.push('harness: ' + e.message);
  log('FATAL ' + e.message);
} finally {
  child.kill('SIGTERM');
  await new Promise((r) => setTimeout(r, 300));
  const summary = `\nSUMMARY: passed=${passed} failed=${failures.length} skipped=${skipped.length}`
    + (failures.length ? `\nFAILURES:\n- ${failures.join('\n- ')}` : '')
    + (skipped.length ? `\nSKIPPED:\n- ${skipped.join('\n- ')}` : '')
    + (failures.length ? '\nRESULT: FAILURES PRESENT' : '\nRESULT: EVERY CASE THAT COULD RUN PASSED');
  log(summary);
  fs.writeFileSync(OUT_FILE, lines.join('\n') + '\n');
  try { await dropTestDatabase(dbName); } catch (e) { log(`WARN could not drop ${dbName}: ${e.message}`); }
  exitCode = failures.length === 0 ? 0 : 1;
  process.exit(exitCode);
}
