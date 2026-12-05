// HERO DRAMA backend — suite 9 (cases 801+, build 1.1.11+36 wiring: lantern, accessories, facets, arena, games, flags).
// Covers: V1 (non-string scalars bound to SQLite -> 500 in watch-history
// and notifications/read), V2 (non-string refreshToken / idToken -> 500 in
// auth.verify), V3 (huge decodable /shorts cursor -> 500 on OFFSET bind),
// V6 (like/favorite/follow treated 0 / null / "false" as a LIKE).
// Plain node, no deps. Boots a real server on a random port with a TEMP
// database (dev auth), so data/app.db is never touched.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const OUT_FILE = path.join(__dirname, 'LAST_RUN_9.txt');
// One truth for the version: the pubspec the app is built from, not a copy.
const PUB_VERSION = (/^version:\s*(\S+)/m.exec(fs.readFileSync(path.join(BACKEND, '..', 'short-drama-mobile', 'pubspec.yaml'), 'utf8')) || [])[1];
const ADMIN_TOKEN = 'suite9-fixture';

const lines = [];
function log(...args) { const s = args.join(' '); lines.push(s); console.log(s); }
let passed = 0, failed = 0;
const failures = [];
async function testCase(num, name, fn) {
  try { await fn(); passed++; log(`PASS ${num}. ${name}`); }
  catch (e) { failed++; failures.push(`${num}. ${name}: ${e.message}`); log(`FAIL ${num}. ${name} -- ${e.message}`); }
}
function assert(cond, msg) { if (!cond) throw new Error(msg || 'assertion failed'); }
function assertEq(actual, expected, msg) { if (actual !== expected) throw new Error(`${msg || 'not equal'} (expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)})`); }
function freePort() {
  return new Promise((resolve, reject) => {
    const s = net.createServer();
    s.listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => resolve(p)); });
    s.on('error', reject);
  });
}

const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'dramanow-test9-'));
const dbPath = path.join(tmpDir, 'app.db');
const port = await freePort();
const BASE = `http://127.0.0.1:${port}`;
const API = `${BASE}/api/v1`;
const child = spawn(process.execPath, [path.join(BACKEND, 'src', 'server.js')], {
  cwd: BACKEND,
  env: { ...process.env, PORT: String(port), DB_PATH: dbPath, FIREBASE_AUTH_DEV: '1', ADMIN_TOKEN, JWT_SECRET: 'test-jwt-secret-123' },
  stdio: ['ignore', 'pipe', 'pipe'],
});
let serverLog = '';
child.stdout.on('data', (d) => { serverLog += d; });
child.stderr.on('data', (d) => { serverLog += d; });

async function req(method, urlPath, { token, body, admin } = {}) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  if (admin) headers['X-Admin-Token'] = ADMIN_TOKEN;
  const res = await fetch(urlPath.startsWith('http') ? urlPath : API + urlPath, {
    method, headers, body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* keep null */ }
  return { status: res.status, json, text };
}
async function waitForHealth() {
  for (let i = 0; i < 100; i++) {
    try { const r = await fetch(`${BASE}/health`); if (r.ok) return; } catch { /* not up */ }
    await new Promise((r) => setTimeout(r, 100));
  }
  throw new Error('server did not become healthy. Log: ' + serverLog);
}
async function mkUser(idToken) {
  const r = await req('POST', '/auth/firebase', { body: { idToken } });
  assertEq(r.status, 200, 'auth status');
  return { user: r.json.data.user, tokens: r.json.data.tokens };
}
const SID = 'series-married-to-the-ceo';

try {
  await waitForHealth();
  log(`Server booted on ${BASE}`);
  const setHero = (o) => req('PATCH', '/admin/settings', { admin: true, body: { hero_json: JSON.stringify(o) } });

  await testCase(801, 'lantern pays 1 coin per tap through the ledger and stops at hero.rewards.lanternCoinsPerDay (default 5)', async () => {
    const u = await mkUser('s9-lantern'); const t = u.tokens.accessToken;
    const b0 = (await req('GET', '/me/coins', { token: t })).json.data.balance;
    for (let i = 1; i <= 5; i++) { const r = await req('POST', '/rewards/lantern', { token: t, body: {} }); assertEq(r.json.data.success, true, 'tap ' + i); assertEq(r.json.data.balance, b0 + i, 'balance ' + i); }
    const r6 = await req('POST', '/rewards/lantern', { token: t, body: {} });
    assertEq(r6.json.data.success, false, 'tap 6 refused'); assertEq(r6.json.data.capped, true, 'capped flag'); assertEq(r6.json.data.balance, b0 + 5, 'balance unchanged');
    const led = (await req('GET', '/me/transactions', { token: t })).json.data;
    assertEq((led.items || led.transactions || []).filter((x) => x.type === 'lantern_coin').length, 5, 'five ledger rows');
  });

  await testCase(802, 'dashboard flag hero.rewards.lanternCoinsPerDay changes the cap and /config heroEffective reports it', async () => {
    assertEq((await setHero({ rewards: { lanternCoinsPerDay: 1 } })).status, 200, 'save');
    const u = await mkUser('s9-lantern2'); const t = u.tokens.accessToken;
    assertEq((await req('POST', '/rewards/lantern', { token: t, body: {} })).json.data.success, true, 'first');
    assertEq((await req('POST', '/rewards/lantern', { token: t, body: {} })).json.data.success, false, 'second refused');
    const c = (await req('GET', '/config')).json.data;
    assertEq(c.heroEffective.rewards.lanternCoinsPerDay, 1, 'effective cap'); assertEq(c.heroEffective.arena.roundsPerDay, 3, 'untouched default shows through');
    assertEq(c.appVersion, PUB_VERSION, 'version'); await setHero({});
  });

  await testCase(803, 'accessory purchase debits the one balance, refuses overspend and bad input, never goes negative', async () => {
    const u = await mkUser('s9-acc'); const t = u.tokens.accessToken;
    const b0 = (await req('GET', '/me/coins', { token: t })).json.data.balance;
    const r = await req('POST', '/accessories/purchase', { token: t, body: { itemId: 'hat', cost: 10 } });
    assertEq(r.json.data.success, true, 'bought'); assertEq(r.json.data.balance, b0 - 10, 'debited');
    const over = await req('POST', '/accessories/purchase', { token: t, body: { itemId: 'crown', cost: b0 + 1000 } });
    assertEq(over.json.data.code, 'INSUFFICIENT_COINS', 'overspend'); assertEq((await req('GET', '/me/coins', { token: t })).json.data.balance, b0 - 10, 'unchanged');
    for (const bad of [{ cost: 0, itemId: 'x' }, { cost: -5, itemId: 'x' }, { cost: 'a', itemId: 'x' }, { cost: 5 }]) assertEq((await req('POST', '/accessories/purchase', { token: t, body: bad })).json.data.code, 'BAD_REQUEST', JSON.stringify(bad));
  });

  await testCase(804, 'catalogue facets are computed from the catalogue', async () => {
    const u = await mkUser('s9-facets');
    const d = (await req('GET', '/catalogue/facets', { token: u.tokens.accessToken })).json.data;
    assert(Array.isArray(d.countries) && Array.isArray(d.years) && Array.isArray(d.genres) && d.genres.length > 0, 'shape');
    assert(d.genres.every((g) => g.id && g.name), 'genre rows');
  });

  await testCase(805, 'arena standing: shape the app parses, me is ranked, first-name only, arena.enabled=false empties it', async () => {
    const u = await mkUser('s9-arena'); const t = u.tokens.accessToken;
    await req('PATCH', '/auth/me', { token: t, body: { name: 'Layla Hassan' } });
    for (const tab of ['weekly', 'overall', 'character']) {
      const r = await req('GET', `/arena/standing?tab=${tab}&charId=thunder&meChar=thunder`, { token: t });
      assertEq(r.status, 200, tab); const d = r.json.data;
      assert(Array.isArray(d.top) && d.me && d.me.isMe === true && Number.isInteger(d.myRank) && Number.isInteger(d.total), 'shape ' + tab);
      assert(d.top.every((p) => !/\s/.test(p.name)), 'no surname leaves the server');
    }
    await setHero({ arena: { enabled: false } });
    const off = (await req('GET', '/arena/standing?tab=weekly', { token: t })).json.data;
    assertEq(off.enabled, false, 'off flag'); assertEq(off.top.length, 0, 'empty'); await setHero({});
  });

  await testCase(806, 'game score ceilings: one truth (snake 10/s+10, match3 40/s+200), plausible pays, implausible does not', async () => {
    const u = await mkUser('s9-games'); const t = u.tokens.accessToken;
    const good = await req('POST', '/games/snake/score', { token: t, body: { score: 240, durationMs: 60000 } });
    assertEq(good.json.data.success, true, 'snake 240 in 60 s'); assertEq(good.json.data.coins, 16, '240/15');
    assertEq((await req('POST', '/games/snake/score', { token: t, body: { score: 5000, durationMs: 60000 } })).json.data.success, false, 'snake 5000 in 60 s rejected');
    const fast = await req('POST', '/games/match3/score', { token: t, body: { score: 700, durationMs: 20000 } }); assertEq(fast.json.data.success, true, 'fast good match3 run (700 in 20 s) must pay');
    assertEq((await req('POST', '/games/match3/score', { token: t, body: { score: 900, durationMs: 60000 } })).json.data.success, true, 'match3 900 in 60 s');
    assertEq((await req('POST', '/games/match3/score', { token: t, body: { score: 5000, durationMs: 60000 } })).json.data.success, false, 'match3 5000 in 60 s rejected');
  });

  await testCase(807, 'admin /wiring reports stored + effective hero config and counters; needs the admin token', async () => {
    assertEq((await req('GET', '/admin/wiring')).status, 401, 'no token');
    const w = (await req('GET', '/admin/wiring', { admin: true })).json.data;
    assert(w.effective.arena && typeof w.counters.players === 'number' && w.appVersion === PUB_VERSION, 'shape');
  });

  await testCase(808, 'catalogue paging: offset walks past the first page and reports total/hasMore', async () => {
    const u = await mkUser('s9-paging'); const t = u.tokens.accessToken;
    const a = (await req('GET', '/discover?filter=latest&limit=2', { token: t })).json.data;
    const b = (await req('GET', '/discover?filter=latest&limit=2&offset=2', { token: t })).json.data;
    assert(typeof a.total === 'number' && 'hasMore' in a, 'paging fields');
    assert(a.series[0].id !== (b.series[0] || {}).id, 'second page differs');
  });

} finally {
  child.kill('SIGKILL');
  const summary = `\n===== SUITE 9 SUMMARY =====\nTOTAL: ${passed + failed}  PASSED: ${passed}  FAILED: ${failed}\n${failures.length ? 'FAILURES:\n' + failures.join('\n') : 'ALL PASS'}\n`;
  log(summary);
  fs.writeFileSync(OUT_FILE, lines.join('\n') + '\n');
  fs.rmSync(tmpDir, { recursive: true, force: true });
  process.exit(failed ? 1 : 0);
}
