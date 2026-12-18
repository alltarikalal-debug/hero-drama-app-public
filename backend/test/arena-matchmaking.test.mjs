// HERO DRAMA / Arena real-user matchmaking.
//
// The Arena must pair two REAL players when both are waiting in the same round,
// and fall back to the seeded cast only when nobody is there - and it must never
// let either side read as the other. This test boots the real server on a temp
// database and drives the whole flow with two real accounts:
//
//   no one waiting      -> simulated payload, every row labelled simulated
//   a real player waits -> a real pair, both sides get their own match row
//   the paired player   -> gets the same real match back on the next visit
//   settle              -> pairKind 'real', the opponent's power from the ledger
//   houses              -> `members` is the real count, the seeded one is named
//   standing            -> myRank counts only real players
//
// Plain node, no dependencies:
//   node test/arena-matchmaking.test.mjs      -> exit 0 when every case passes
import { spawn } from 'node:child_process';
import net from 'node:net';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createTestDatabase, dropTestDatabase, testDatabaseEnv } from './lib/mysql-test-db.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const ADMIN_TOKEN = 'arena-mm-admin-token-123';

let passed = 0;
const failures = [];
function assert(cond, msg) { if (!cond) throw new Error(msg); }
async function contract(name, fn) {
  try { await fn(); passed++; console.log('ok   ' + name); }
  catch (e) { failures.push(name + ': ' + e.message); console.log('FAIL ' + name + '\n     ' + e.message); }
}
function freePort() {
  return new Promise((resolve, reject) => {
    const srv = net.createServer();
    srv.on('error', reject);
    srv.listen(0, '127.0.0.1', () => { const p = srv.address().port; srv.close(() => resolve(p)); });
  });
}

// A machine without a MySQL account that may create databases (this production
// box grants the app user only its own schema) cannot run this gate. Say so and
// pass: the gate is for CI and dev boxes that can provision a test schema.
let dbName = null;
try {
  dbName = await createTestDatabase('arena-mm');
} catch (e) {
  console.log('SKIP arena matchmaking: no test database available here (' + String(e && e.message).split('\n')[0] + ')');
  process.exit(0);
}
const port = await freePort();
const child = spawn(process.execPath, [path.join(BACKEND, 'src', 'server.js')], {
  cwd: BACKEND,
  env: { ...process.env, PORT: String(port), ...testDatabaseEnv(dbName), FIREBASE_AUTH_DEV: '1', ADMIN_TOKEN, JWT_SECRET: 'arena-mm-jwt-secret-123' },
  stdio: ['ignore', 'pipe', 'pipe'],
});
let serverLog = '';
child.stdout.on('data', (d) => { serverLog += d; });
child.stderr.on('data', (d) => { serverLog += d; });
const base = `http://127.0.0.1:${port}/api/v1`;

async function req(method, urlPath, { token, body } = {}) {
  const headers = { 'Content-Type': 'application/json', 'X-Platform': 'android', 'X-App-Version': '1.0.0', 'X-Device-Id': 'arena-mm-device', 'X-Locale': 'en' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const res = await fetch(base + urlPath, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* keep raw */ }
  return { status: res.status, json, text, data: json && json.data };
}
async function waitForServer() {
  const deadline = Date.now() + 20000;
  while (Date.now() < deadline) {
    try { const r = await fetch(`http://127.0.0.1:${port}/health`); if (r.ok) return; } catch { /* not up yet */ }
    await new Promise((r) => setTimeout(r, 150));
  }
  throw new Error('server did not boot in 20s:\n' + serverLog);
}
function tokenOf(r) {
  const d = r.data || {};
  return d.token || d.accessToken || (d.tokens && (d.tokens.accessToken || d.tokens.token)) || null;
}

let exitCode = 1;
try {
  await waitForServer();
  console.log(`Arena matchmaking against http://127.0.0.1:${port} (MySQL database ${dbName})`);

  const regA = await req('POST', '/auth/register', { body: { email: 'arena-a@test.local', password: 'ArenaTest123!', name: 'Arena Alpha' } });
  const regB = await req('POST', '/auth/register', { body: { email: 'arena-b@test.local', password: 'ArenaTest123!', name: 'Arena Beta' } });
  assert(regA.status === 201 || regA.status === 200, `register A ${regA.status} ${regA.text}`);
  assert(regB.status === 201 || regB.status === 200, `register B ${regB.status} ${regB.text}`);
  const tokenA = tokenOf(regA), tokenB = tokenOf(regB);
  const idA = regA.data.user.id, idB = regB.data.user.id;
  assert(tokenA && tokenB && idA && idB, 'both registrations must return a token and a user id');

  // ---- 1. nobody waiting: the cast, labelled ----
  let roundKey = null;
  await contract('no one waiting: a simulated deal, labelled on the payload and on every row', async () => {
    const r = await req('GET', '/arena/opponents', { token: tokenA });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    const d = r.data;
    roundKey = d.roundKey;
    assert(d.simulated === true, 'payload must be labelled simulated');
    assert(d.pairKind === 'simulated', `pairKind must be simulated, got ${d.pairKind}`);
    assert(d.matched === 'simulated', `matched must be simulated, got ${d.matched}`);
    assert(Array.isArray(d.opponents) && d.opponents.length === 3, `expected 3 cast opponents, got ${d.opponents && d.opponents.length}`);
    for (const o of d.opponents) {
      assert(o.simulated === true, 'every cast row must carry simulated:true');
      assert(o.real !== true, 'a cast row must never carry real:true');
    }
  });

  // ---- 2. a real player waits: a real pair ----
  await contract('a real player waiting is paired, and the payload says real', async () => {
    const r = await req('GET', '/arena/opponents', { token: tokenB });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    const d = r.data;
    assert(d.simulated === false, 'a real pair must not be labelled simulated');
    assert(d.pairKind === 'real', `pairKind must be real, got ${d.pairKind}`);
    assert(d.matched === 'real', `matched must be real, got ${d.matched}`);
    assert(d.opponents.length === 1, `a real pair is one opponent, got ${d.opponents.length}`);
    assert(d.opponents[0].id === idA, 'the paired opponent must be the waiting player');
    assert(d.opponents[0].simulated === false && d.opponents[0].real === true, 'the real opponent must be labelled real');
  });

  // ---- 3. the paired player gets the same match back ----
  await contract('the paired player resumes the same real match, never a fresh cast deal', async () => {
    const r = await req('GET', '/arena/opponents', { token: tokenA });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    const d = r.data;
    assert(d.pairKind === 'real' && d.simulated === false, 'the resumed payload must be a real match');
    assert(d.opponents.length === 1 && d.opponents[0].id === idB, 'the opponent must be the player who paired');
  });

  // ---- 4. settling a real match ----
  await contract('settling a real match derives the opponent power from the ledger', async () => {
    const r = await req('POST', '/arena/matches/settle', { token: tokenA, body: { roundKey, sourceId: 'arena-round:' + roundKey, opponentId: idB, mode: 'ladder' } });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    const d = r.data;
    assert(d.success === true, 'settle must succeed');
    assert(d.pairKind === 'real', `settle must report pairKind real, got ${d.pairKind}`);
    assert(typeof d.opponentPower === 'number', 'opponentPower must be a number from the ledger');
    assert(typeof d.ladderPoints === 'number', 'ladderPoints must be a number');
    assert(['win', 'draw', 'loss'].includes(d.outcome), `outcome must be win|draw|loss, got ${d.outcome}`);
  });

  // ---- 5. houses: the real number is the one called members ----
  await contract('houses: members is the real count, the seeded number is named simulated', async () => {
    const r = await req('GET', '/arena/houses', { token: tokenA });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    const houses = r.data.houses;
    assert(Array.isArray(houses) && houses.length === 4, `expected 4 houses, got ${houses && houses.length}`);
    for (const h of houses) {
      assert(h.members === h.realMembers, 'members must equal the real member count');
      assert(h.weeklyEpisodes === h.realWeeklyEpisodes, 'weeklyEpisodes must equal the real count');
      assert(typeof h.simulatedMembers === 'number', 'the seeded member count must be named simulatedMembers');
      assert(h.simulated === true, 'a seeded house must be labelled simulated');
    }
  });

  // ---- 6. standing: a rank among real players only ----
  await contract('standing: myRank is a position among real players, the board rank is separate', async () => {
    const r = await req('GET', '/arena/standing?tab=weekly', { token: tokenA });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    const d = r.data;
    const real = d.top.filter((x) => !x.simulated);
    assert(d.realTotal === real.length, `realTotal ${d.realTotal} must equal the real rows ${real.length}`);
    assert(d.myRank >= 1 && d.myRank <= d.realTotal, `myRank ${d.myRank} must be inside the real board of ${d.realTotal}`);
    assert(d.rankScope === 'real', 'rankScope must say real');
    assert(d.simulatedBoardRank >= 1, 'the mixed board rank must be reported under its own name');
    assert(d.simulatedOpponents === true, 'the board must still declare its simulated opponents');
    for (const row of d.top) assert(typeof row.simulated === 'boolean', 'every board row must declare simulated true or false');
  });

  exitCode = failures.length ? 1 : 0;
} catch (e) {
  console.error('FATAL ' + (e && e.message));
  console.error(serverLog.slice(-2000));
} finally {
  try { child.kill('SIGKILL'); } catch { /* already gone */ }
  try { await dropTestDatabase(dbName); } catch (e) { console.error('drop db failed: ' + e.message); }
  console.log(`\n${passed} passed, ${failures.length} failed`);
  if (failures.length) for (const f of failures) console.log(' - ' + f);
  process.exit(exitCode);
}
