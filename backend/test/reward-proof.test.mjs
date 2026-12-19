// REWARD PROOF — no reward task pays without a condition the server can check.
//
// The rule: a task pays only when the server can evaluate its condition from records it
// wrote itself. Where nothing can check it (a store rating, a notification switch), the
// task is not offered and its claim pays nothing, unless the owner sets
// reward_honor_tasks - and then the tile says in plain words that it is on trust.
//
// What it drives, on a real server and a throwaway MySQL database:
//   honor off (default)  rate_app and enable_notifications are absent from GET /rewards
//                        and their claim is refused TASK_UNVERIFIABLE, with no ledger row
//   invite_friend        offered, refused before a share, refused after a share of a
//                        series that does not exist, paid once after a real share
//   connect_email        a guest is refused EMAIL_LINK_REQUIRED; an email account is paid
//   series_watch_3       refused at zero progress, paid once the watched episodes exist
//   a task added later   an actionType nothing checks is not offered and pays nothing
//   honor on             the two tasks appear with honor:true and the owner's note, and
//                        pay once; turned back off, a claim is refused again
//
// Plain node, no test framework:
//   DB_HOST=... node test/reward-proof.test.mjs     -> exit 0 when every case holds
import { spawn } from 'node:child_process';
import net from 'node:net';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import mysql from 'mysql2/promise';
import { createTestDatabase, dropTestDatabase, testDatabaseEnv } from './lib/mysql-test-db.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const ADMIN_TOKEN = 'reward-proof-admin-token-123';
const NOTE = 'Paid on trust: nothing here can check this yet.';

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

let dbName = null;
try {
  dbName = await createTestDatabase('reward-proof');
} catch (e) {
  console.log('SKIP reward proof: no test database available here (' + String(e && e.message).split('\n')[0] + ')');
  process.exit(0);
}

const env = testDatabaseEnv(dbName);
const port = await freePort();
const child = spawn(process.execPath, [path.join(BACKEND, 'src', 'server.js')], {
  cwd: BACKEND,
  env: { ...process.env, PORT: String(port), ...env, FIREBASE_AUTH_DEV: '1', ADMIN_TOKEN, JWT_SECRET: 'reward-proof-jwt-secret-123' },
  stdio: ['ignore', 'pipe', 'pipe'],
});
let serverLog = '';
child.stdout.on('data', (d) => { serverLog += d; });
child.stderr.on('data', (d) => { serverLog += d; });
const base = `http://127.0.0.1:${port}/api/v1`;

async function req(method, urlPath, { token, admin, body } = {}) {
  const headers = { 'Content-Type': 'application/json', 'X-Platform': 'android', 'X-App-Version': '1.0.0', 'X-Device-Id': 'reward-proof-device', 'X-Locale': 'en' };
  if (token) headers.Authorization = `Bearer ${token}`;
  if (admin) headers['X-Admin-Token'] = ADMIN_TOKEN;
  const res = await fetch(base + urlPath, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* keep raw */ }
  return { status: res.status, json, text, data: json && json.data, error: json && json.error };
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
const balanceOf = async (token) => (await req('GET', '/me/coins', { token })).data.balance;
const tasksOf = async (token) => (await req('GET', '/rewards', { token })).data.tasks;
const claim = (token, slug) => req('POST', `/rewards/tasks/${slug}/complete`, { token, body: {} });
const setSetting = (body) => req('PATCH', '/admin/settings', { admin: true, body });
const taskLedger = async (userId, slug) => rows("SELECT * FROM coin_transactions WHERE userId=? AND type='reward_task' AND refId=?", userId, slug);

let exitCode = 1;
try {
  await waitForServer();
  console.log(`Reward proof against http://127.0.0.1:${port} (MySQL database ${dbName})`);

  // ---- fixtures: one series with three episodes, one email account, one guest ----
  let seriesId = null;
  const episodes = [];
  const mkSeries = async () => {
    const slug = `proof-${Date.now().toString(36)}`;
    const s = await req('POST', '/admin/series', { admin: true, body: { slug, title: 'Proof Series', totalEpisodes: 3 } });
    assert(s.status === 201 || s.status === 200, `series create ${s.status} ${s.text.slice(0, 160)}`);
    seriesId = s.data.id;
    for (let n = 1; n <= 3; n++) {
      const e = await req('POST', '/admin/episodes', { admin: true, body: { seriesId, episodeNumber: n, title: `E${n}`, videoUrl: `https://example.com/proof-${n}.mp4`, isFree: true, coinCost: 0 } });
      assert(e.status === 201 || e.status === 200, `episode ${n} create ${e.status} ${e.text.slice(0, 160)}`);
      episodes.push(e.data.id);
    }
  };
  await mkSeries();
  const regA = await req('POST', '/auth/register', { body: { email: 'reward-a@test.local', password: 'RewardTest123!', name: 'Reward A' } });
  assert(regA.status === 200 || regA.status === 201, `register A ${regA.status} ${regA.text.slice(0, 160)}`);
  const tokenA = tokenOf(regA), idA = regA.data.user.id;
  assert(tokenA && idA, 'registration returns a token and a user id');

  await contract('honor off by default: the two uncheckable tasks are not offered', async () => {
    const tasks = await tasksOf(tokenA);
    const slugs = tasks.map((t) => t.slug);
    assert(!slugs.includes('rate_app'), `rate_app must not be offered (offered: ${slugs.join(', ')})`);
    assert(!slugs.includes('enable_notifications'), `enable_notifications must not be offered (offered: ${slugs.join(', ')})`);
    for (const s of ['invite_friend', 'connect_email', 'series_watch_3']) {
      assert(slugs.includes(s), `${s} should still be offered (offered: ${slugs.join(', ')})`);
    }
  });

  await contract('honor off: their claim is refused and writes no ledger row', async () => {
    for (const slug of ['rate_app', 'enable_notifications']) {
      const before = await balanceOf(tokenA);
      const r = await claim(tokenA, slug);
      assert(r.status === 403, `${slug}: expected 403, got ${r.status} ${r.text.slice(0, 200)}`);
      assert(r.error && r.error.code === 'TASK_UNVERIFIABLE', `${slug}: expected TASK_UNVERIFIABLE, got ${JSON.stringify(r.error)}`);
      assert(Number(await balanceOf(tokenA)) === Number(before), `${slug}: balance unchanged`);
      assert((await taskLedger(idA, slug)).length === 0, `${slug}: no coin_transactions row`);
    }
  });

  await contract('invite_friend: offered, unpaid before a share, unpaid after a share of a series that does not exist', async () => {
    const before = await balanceOf(tokenA);
    const r = await claim(tokenA, 'invite_friend');
    assert(r.status === 403, `before any share: expected 403, got ${r.status} ${r.text.slice(0, 160)}`);
    const bad = await req('POST', '/content/share', { token: tokenA, body: { seriesId: 'no-such-series' } });
    assert(bad.status === 400, `a share of a series that does not exist is refused (got ${bad.status})`);
    const r2 = await claim(tokenA, 'invite_friend');
    assert(r2.status === 403, `after a refused share: expected 403, got ${r2.status}`);
    assert(Number(await balanceOf(tokenA)) === Number(before), 'balance unchanged by the refused claims');
  });

  await contract('invite_friend: a real share makes it payable, once', async () => {
    const share = await req('POST', '/content/share', { token: tokenA, body: { seriesId } });
    assert(share.status === 200, `share status ${share.status} ${share.text.slice(0, 160)}`);
    const before = await balanceOf(tokenA);
    const r = await claim(tokenA, 'invite_friend');
    assert(r.status === 200 && r.data.success === true, `claim after a real share: ${r.status} ${r.text.slice(0, 200)}`);
    assert(Number(r.data.coins) === 10, `invite_friend pays its catalogue amount (10), got ${r.data.coins}`);
    assert(Number(await balanceOf(tokenA)) === Number(before) + 10, 'balance +10');
    const again = await claim(tokenA, 'invite_friend');
    assert(!(again.status === 200 && again.data && again.data.success === true && Number(again.data.coins) > 0), 'a second claim pays nothing');
    assert(Number(await balanceOf(tokenA)) === Number(before) + 10, 'balance unchanged by the second claim');
  });

  await contract('connect_email: a guest is refused, an email account is paid', async () => {
    const g = await req('POST', '/auth/guest', { body: { deviceId: 'reward-proof-guest-device' } });
    assert(g.status === 200 || g.status === 201, `guest sign-in ${g.status} ${g.text.slice(0, 160)}`);
    const gToken = tokenOf(g);
    assert(gToken, 'guest sign-in returns a token');
    const gb = await balanceOf(gToken);
    const gr = await claim(gToken, 'connect_email');
    assert(gr.status === 403, `guest claim: expected 403, got ${gr.status} ${gr.text.slice(0, 160)}`);
    assert(gr.error && gr.error.code === 'EMAIL_LINK_REQUIRED', `guest code EMAIL_LINK_REQUIRED, got ${JSON.stringify(gr.error)}`);
    assert(Number(await balanceOf(gToken)) === Number(gb), 'guest balance unchanged');

    const before = await balanceOf(tokenA);
    const r = await claim(tokenA, 'connect_email');
    assert(r.status === 200 && r.data.success === true, `email account claim: ${r.status} ${r.text.slice(0, 200)}`);
    assert(Number(r.data.coins) === 5, `connect_email pays 5, got ${r.data.coins}`);
    assert(Number(await balanceOf(tokenA)) === Number(before) + 5, 'balance +5');
  });

  await contract('series_watch_3: refused at zero progress, paid once the watched episodes exist', async () => {
    const before = await balanceOf(tokenA);
    const early = await claim(tokenA, 'series_watch_3');
    assert(early.status === 403, `at zero progress: expected 403, got ${early.status} ${early.text.slice(0, 160)}`);
    assert(early.error && early.error.code === 'TASK_INCOMPLETE', `at zero progress: TASK_INCOMPLETE, got ${JSON.stringify(early.error)}`);
    // The watched-episode record is the server's own table; the claim reads it.
    const day = new Date().toISOString().slice(0, 10);
    for (const ep of episodes) await rows('INSERT IGNORE INTO watch_events(userId,episodeId,eventDate) VALUES(?,?,?)', idA, ep, day);
    const task = (await tasksOf(tokenA)).find((t) => t.slug === 'series_watch_3');
    assert(task && Number(task.progress) >= 3, `progress counts the watched episodes (got ${task && task.progress})`);
    const r = await claim(tokenA, 'series_watch_3');
    assert(r.status === 200 && r.data.success === true, `at 3/3: ${r.status} ${r.text.slice(0, 200)}`);
    assert(Number(r.data.coins) === 15, `series_watch_3 pays 15, got ${r.data.coins}`);
    assert(Number(await balanceOf(tokenA)) === Number(before) + 15, 'balance +15');
    const again = await claim(tokenA, 'series_watch_3');
    assert(!(again.status === 200 && again.data && again.data.success === true && Number(again.data.coins) > 0), 'a second claim pays nothing');
  });

  await contract('a task added later with an actionType nothing checks is not offered and pays nothing', async () => {
    const made = await req('POST', '/admin/reward-tasks', { admin: true, body: { slug: 'mystery_task', title: 'Mystery', description: 'Nothing can check this.', coins: 999, actionType: 'mystery', sortOrder: 99, target: 1 } });
    assert(made.status === 200 || made.status === 201, `admin create: ${made.status} ${made.text.slice(0, 200)}`);
    try {
      const slugs = (await tasksOf(tokenA)).map((t) => t.slug);
      assert(!slugs.includes('mystery_task'), 'an uncheckable task is not offered');
      const before = await balanceOf(tokenA);
      const r = await claim(tokenA, 'mystery_task');
      assert(r.status === 403, `claim: expected 403, got ${r.status} ${r.text.slice(0, 160)}`);
      assert(Number(await balanceOf(tokenA)) === Number(before), 'no coins for a task nothing can check');
      assert((await taskLedger(idA, 'mystery_task')).length === 0, 'no ledger row for it');
    } finally {
      await req('DELETE', '/admin/reward-tasks/mystery_task', { admin: true });
    }
  });

  await contract('honor on: the tasks appear marked as trust, pay once, and are refused again when turned off', async () => {
    const regB = await req('POST', '/auth/register', { body: { email: 'reward-b@test.local', password: 'RewardTest123!', name: 'Reward B' } });
    const tokenB = tokenOf(regB);
    assert(tokenB, 'second account signs up');
    const offTasks = await tasksOf(tokenB);
    assert(!offTasks.some((t) => t.slug === 'rate_app'), 'rate_app is hidden while honor mode is off');

    const on = await setSetting({ reward_honor_tasks: true });
    assert(on.status === 200, `turn honor on: ${on.status} ${on.text.slice(0, 200)}`);
    try {
      const tasks = await tasksOf(tokenB);
      const rate = tasks.find((t) => t.slug === 'rate_app');
      const notif = tasks.find((t) => t.slug === 'enable_notifications');
      assert(rate && notif, `both honor tasks are offered (offered: ${tasks.map((t) => t.slug).join(', ')})`);
      assert(rate.honor === true && notif.honor === true, 'both carry honor:true');
      assert(String(rate.description).includes(NOTE), `the tile carries the owner's note (got ${JSON.stringify(rate.description)})`);
      const checkable = tasks.find((t) => t.slug === 'invite_friend');
      assert(checkable && checkable.honor === false, 'a checkable task is not marked as honor');
      assert(!String(checkable.description).includes(NOTE), 'a checkable task does not carry the trust note');

      const before = await balanceOf(tokenB);
      const r = await claim(tokenB, 'rate_app');
      assert(r.status === 200 && r.data.success === true, `honor claim: ${r.status} ${r.text.slice(0, 200)}`);
      assert(Number(r.data.coins) === 5, `rate_app pays 5, got ${r.data.coins}`);
      assert(Number(await balanceOf(tokenB)) === Number(before) + 5, 'balance +5');
      const again = await claim(tokenB, 'rate_app');
      assert(!(again.status === 200 && again.data && again.data.success === true && Number(again.data.coins) > 0), 'an honor task still pays once');
    } finally {
      await setSetting({ reward_honor_tasks: false });
    }
    const regC = await req('POST', '/auth/register', { body: { email: 'reward-c@test.local', password: 'RewardTest123!', name: 'Reward C' } });
    const tokenC = tokenOf(regC);
    const cb = await balanceOf(tokenC);
    const refused = await claim(tokenC, 'rate_app');
    assert(refused.status === 403, `after turning honor off: expected 403, got ${refused.status} ${refused.text.slice(0, 160)}`);
    assert(Number(await balanceOf(tokenC)) === Number(cb), 'no coins once honor mode is off again');
  });

  await contract('the ledger holds no reward_task row that no check produced', async () => {
    // The only honor payment in this run is the one the honor-mode case made on purpose,
    // and it belongs to that account. An account that never had honor mode on has none.
    const honor = await rows("SELECT userId, refId FROM coin_transactions WHERE type='reward_task' AND refId IN ('rate_app','enable_notifications')");
    assert(honor.length === 1, `exactly one honor payment in the whole run, got ${JSON.stringify(honor)}`);
    assert(honor[0].refId === 'rate_app', `the honor payment is rate_app, got ${honor[0].refId}`);
    assert(honor[0].userId !== idA, 'it does not belong to the account that never had honor mode on');
    const paid = await rows("SELECT refId FROM coin_transactions WHERE userId=? AND type='reward_task' ORDER BY refId", idA);
    const refs = paid.map((r) => r.refId).sort();
    assert(refs.join(',') === 'connect_email,invite_friend,series_watch_3', `the account's task ledger is exactly the checked ones, got ${refs.join(',')}`);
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
