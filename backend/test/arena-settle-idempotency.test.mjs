// ARENA SETTLE IDEMPOTENCY — a settle answers for ITS OWN match, never another's.
//
// The bug this guards: the duplicate check keyed on sourceId (arena-round:<roundKey>),
// so settling a SECOND opponent in the same round returned the FIRST duel's outcome,
// points and coins. A client that settled two duels in one slot was shown another
// duel's result - the bar saying one thing and the settlement row saying another.
//
// What it drives, on a real server and a throwaway MySQL database:
//   deal                    -> the round's matches are issued (three cast opponents)
//   settle match 1          -> a row for match 1, its own numbers
//   settle match 2, same round -> 409 ROUND_ALREADY_SETTLED, no data block, no row,
//                                match 2 still unsettled, nothing paid
//   settle match 1 again    -> duplicate:true repeating MATCH 1's own numbers
//   a second player, dealt and never settled -> no row, no grant, balance unchanged
//
// Plain node, no test framework:
//   DB_HOST=... node test/arena-settle-idempotency.test.mjs   -> exit 0 when it holds
import { spawn } from 'node:child_process';
import net from 'node:net';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import mysql from 'mysql2/promise';
import { createTestDatabase, dropTestDatabase, testDatabaseEnv } from './lib/mysql-test-db.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const ADMIN_TOKEN = 'arena-idem-admin-token-123';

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

// A machine that cannot provision a test schema says so and passes; the gate is for
// CI and dev boxes that can.
let dbName = null;
try {
  dbName = await createTestDatabase('arena-idem');
} catch (e) {
  console.log('SKIP arena settle idempotency: no test database available here (' + String(e && e.message).split('\n')[0] + ')');
  process.exit(0);
}

const env = testDatabaseEnv(dbName);
const port = await freePort();
const child = spawn(process.execPath, [path.join(BACKEND, 'src', 'server.js')], {
  cwd: BACKEND,
  env: { ...process.env, PORT: String(port), ...env, FIREBASE_AUTH_DEV: '1', ADMIN_TOKEN, JWT_SECRET: 'arena-idem-jwt-secret-123' },
  stdio: ['ignore', 'pipe', 'pipe'],
});
let serverLog = '';
child.stdout.on('data', (d) => { serverLog += d; });
child.stderr.on('data', (d) => { serverLog += d; });
const base = `http://127.0.0.1:${port}/api/v1`;

async function req(method, urlPath, { token, body } = {}) {
  const headers = { 'Content-Type': 'application/json', 'X-Platform': 'android', 'X-App-Version': '1.0.0', 'X-Device-Id': 'arena-idem-device', 'X-Locale': 'en' };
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

const conn = await mysql.createConnection({ host: env.DB_HOST, port: Number(env.DB_PORT), user: env.DB_USER, password: env.DB_PASSWORD, database: dbName });
const rows = async (sql, ...p) => { const [r] = await conn.query(sql, p); return r; };

let exitCode = 1;
try {
  await waitForServer();
  console.log(`Arena settle idempotency against http://127.0.0.1:${port} (MySQL database ${dbName})`);

  const regA = await req('POST', '/auth/register', { body: { email: 'idem-a@test.local', password: 'ArenaTest123!', name: 'Idem Alpha' } });
  const regB = await req('POST', '/auth/register', { body: { email: 'idem-b@test.local', password: 'ArenaTest123!', name: 'Idem Beta' } });
  assert(regA.status === 200 || regA.status === 201, `register A ${regA.status} ${regA.text}`);
  assert(regB.status === 200 || regB.status === 201, `register B ${regB.status} ${regB.text}`);
  const tokenA = tokenOf(regA), tokenB = tokenOf(regB);
  const idA = regA.data.user.id, idB = regB.data.user.id;
  assert(tokenA && tokenB && idA && idB, 'both registrations return a token and a user id');

  let roundKey = null;
  let match1 = null, match2 = null;
  let firstRow = null;

  await contract('A deals alone: three issued matches, one round slot', async () => {
    const r = await req('GET', '/arena/opponents', { token: tokenA });
    assert(r.status === 200, `status ${r.status} ${r.text}`);
    roundKey = r.data.roundKey;
    const dealt = await rows('SELECT opponentId, finalPower, settledAt FROM arena_matches WHERE userId=? AND roundKey=? ORDER BY opponentId', idA, roundKey);
    assert(dealt.length === 3, `three match rows issued, got ${dealt.length}`);
    match1 = dealt[0].opponentId;
    match2 = dealt[1].opponentId;
    assert(match1 && match2 && match1 !== match2, 'two distinct opponents to settle');
  });

  await contract('match 1 settles and writes its own row', async () => {
    const r = await req('POST', '/arena/matches/settle', { token: tokenA, body: { roundKey, sourceId: `arena-round:${roundKey}`, opponentId: match1, mode: 'ladder' } });
    assert(r.status === 200, `settle match 1: ${r.status} ${r.text}`);
    assert(r.data.duplicate === false, 'the first settle is not a duplicate');
    const got = await rows('SELECT * FROM arena_settlements WHERE userId=?', idA);
    assert(got.length === 1, `one settlement row, got ${got.length}`);
    firstRow = got[0];
    assert(firstRow.opponentId === match1, `the row names match 1 (${match1}), got ${firstRow.opponentId}`);
    assert(firstRow.outcome === r.data.outcome, 'the row outcome is the response outcome');
    assert(Number(firstRow.coins) === Number(r.data.coins), 'the row coins are the response coins');
  });

  await contract('match 2 in the same round is refused by name, not answered with match 1', async () => {
    const r = await req('POST', '/arena/matches/settle', { token: tokenA, body: { roundKey, sourceId: `arena-round:${roundKey}`, opponentId: match2, mode: 'ladder' } });
    assert(r.status === 409, `expected 409, got ${r.status} ${r.text}`);
    assert(r.json && r.json.error && r.json.error.code === 'ROUND_ALREADY_SETTLED', `expected ROUND_ALREADY_SETTLED, got ${r.text}`);
    assert(r.data === undefined || r.data === null, 'the refusal carries no data block');
    assert(!r.text.includes('"outcome"') && !r.text.includes('"coins"'), 'the refusal repeats neither the outcome nor the coins of match 1');
    const stillOne = await rows('SELECT * FROM arena_settlements WHERE userId=?', idA);
    assert(stillOne.length === 1, `still one settlement row, got ${stillOne.length}`);
    const m2 = await rows('SELECT settledAt FROM arena_matches WHERE userId=? AND roundKey=? AND opponentId=?', idA, roundKey, match2);
    assert(m2[0] && !m2[0].settledAt, 'match 2 is left unsettled');
  });

  await contract('settling match 1 again repeats MATCH 1 numbers and pays nothing twice', async () => {
    const balanceBefore = (await req('GET', '/me/coins', { token: tokenA })).data.balance;
    const grantsBefore = await rows("SELECT COUNT(*) c FROM coin_transactions WHERE userId=? AND type LIKE 'arena%'", idA);
    const r = await req('POST', '/arena/matches/settle', { token: tokenA, body: { roundKey, sourceId: `arena-round:${roundKey}`, opponentId: match1, mode: 'ladder' } });
    assert(r.status === 200, `duplicate settle: ${r.status} ${r.text}`);
    assert(r.data.duplicate === true, 'the same match again is a duplicate');
    assert(r.data.outcome === firstRow.outcome, `duplicate repeats match 1's outcome (${firstRow.outcome}), got ${r.data.outcome}`);
    assert(Number(r.data.coins) === Number(firstRow.coins), `duplicate repeats match 1's coins (${firstRow.coins}), got ${r.data.coins}`);
    assert(Number(r.data.ladderPoints) === Number(firstRow.ladderPoints), 'duplicate repeats match 1 ladder points');
    const balanceAfter = (await req('GET', '/me/coins', { token: tokenA })).data.balance;
    const grantsAfter = await rows("SELECT COUNT(*) c FROM coin_transactions WHERE userId=? AND type LIKE 'arena%'", idA);
    assert(Number(balanceAfter) === Number(balanceBefore), `a duplicate pays nothing (${balanceBefore} -> ${balanceAfter})`);
    assert(Number(grantsAfter[0].c) === Number(grantsBefore[0].c), 'a duplicate writes no second grant');
  });

  await contract('a second player dealt in the same round, never settled: no row, no grant, no balance change', async () => {
    const before = (await req('GET', '/me/coins', { token: tokenB })).data.balance;
    const r = await req('GET', '/arena/opponents', { token: tokenB });
    assert(r.status === 200, `B deal: ${r.status} ${r.text}`);
    const dealtB = await rows('SELECT opponentId FROM arena_matches WHERE userId=?', idB);
    assert(dealtB.length >= 1, `B has issued matches, got ${dealtB.length}`);
    const st = await rows('SELECT * FROM arena_settlements WHERE userId=?', idB);
    const grants = await rows("SELECT * FROM coin_transactions WHERE userId=? AND type LIKE 'arena%'", idB);
    const after = (await req('GET', '/me/coins', { token: tokenB })).data.balance;
    assert(st.length === 0, `no settlement row for the unsettled player, got ${st.length}`);
    assert(grants.length === 0, `no arena grant for the unsettled player, got ${grants.length}`);
    assert(Number(after) === Number(before), `balance unchanged for the unsettled player (${before} -> ${after})`);
  });

  exitCode = failures.length ? 1 : 0;
} catch (e) {
  console.error('HARNESS ERROR: ' + (e && e.message));
  console.error(serverLog.slice(-2000));
} finally {
  try { await conn.end(); } catch { /* already closed */ }
  child.kill();
  await dropTestDatabase(dbName);
  console.log(`\n${passed} passed, ${failures.length} failed`);
  process.exit(exitCode);
}
