// ADMIN PAGING — every admin list returns one page plus the total.
//
// The dashboard restyle draws "1-50 of N" and a next button, so a list that stops at a
// fixed cap with no count cannot be drawn honestly. GET /admin/series, /admin/episodes,
// /admin/transactions and /admin/orders already page; this covers the two that did not
// (users, the push log) and pins the envelope on all of them.
//
// The envelope, on every paged list:
//   { items, total, limit, offset, hasMore }
// No params keeps the old behaviour (the first page, at the old default size), so an
// existing caller is unaffected.
//
//   DB_HOST=... node test/admin-paging.test.mjs     -> exit 0 when every case holds
import { spawn } from 'node:child_process';
import net from 'node:net';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createTestDatabase, dropTestDatabase, testDatabaseEnv } from './lib/mysql-test-db.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const ADMIN_TOKEN = 'admin-paging-admin-token-123';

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
  dbName = await createTestDatabase('admin-paging');
} catch (e) {
  console.log('SKIP admin paging: no test database available here (' + String(e && e.message).split('\n')[0] + ')');
  process.exit(0);
}

const env = testDatabaseEnv(dbName);
const port = await freePort();
const child = spawn(process.execPath, [path.join(BACKEND, 'src', 'server.js')], {
  cwd: BACKEND,
  env: { ...process.env, PORT: String(port), ...env, FIREBASE_AUTH_DEV: '1', ADMIN_TOKEN, JWT_SECRET: 'admin-paging-jwt-secret-123' },
  stdio: ['ignore', 'pipe', 'pipe'],
});
let serverLog = '';
child.stdout.on('data', (d) => { serverLog += d; });
child.stderr.on('data', (d) => { serverLog += d; });
const base = `http://127.0.0.1:${port}/api/v1`;

async function req(method, urlPath, { token, admin, device, body } = {}) {
  const headers = { 'Content-Type': 'application/json', 'X-Platform': 'android', 'X-App-Version': '1.0.0', 'X-Locale': 'en' };
  headers['X-Device-Id'] = device || 'admin-paging-device-0001';
  if (token) headers.Authorization = `Bearer ${token}`;
  if (admin) headers['X-Admin-Token'] = ADMIN_TOKEN;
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
function assertEnvelope(d, label) {
  assert(d && typeof d === 'object', `${label}: no data`);
  for (const k of ['items', 'total', 'limit', 'offset', 'hasMore']) assert(k in d, `${label}: envelope is missing ${k}`);
  assert(Array.isArray(d.items), `${label}: items is a list`);
  assert(Number.isInteger(Number(d.total)) && Number(d.total) >= 0, `${label}: total is a count`);
  assert(Number(d.limit) >= 1, `${label}: limit is a page size`);
  assert(Number(d.offset) >= 0, `${label}: offset is an offset`);
  assert(typeof d.hasMore === 'boolean', `${label}: hasMore is a boolean`);
  const expectedHasMore = Number(d.offset) + d.items.length < Number(d.total);
  assert(d.hasMore === expectedHasMore, `${label}: hasMore agrees with offset + items vs total (expected ${expectedHasMore}, got ${d.hasMore})`);
}
function assertEq(a, b, msg) { if (a !== b) throw new Error(`${msg} (expected ${JSON.stringify(b)}, got ${JSON.stringify(a)})`); }

let exitCode = 1;
try {
  await waitForServer();
  console.log(`Admin paging against http://127.0.0.1:${port} (MySQL database ${dbName})`);

  // Five accounts, one of them on two devices, so a page has something to cut.
  const users = [];
  for (let i = 1; i <= 5; i++) {
    const r = await req('POST', '/auth/register', { device: `admin-paging-device-${String(i).padStart(4, '0')}`, body: { email: `pager${i}@test.local`, password: 'PagerTest123!', name: `Pager ${i}` } });
    assert(r.status === 200 || r.status === 201, `register ${i}: ${r.status} ${r.text.slice(0, 160)}`);
    users.push(r.data.user);
  }
  // Two devices on the first account: one call from each, with a real token (the
  // device row is written by an authenticated request, not by the sign-up).
  const login = await req('POST', '/auth/login', { device: 'admin-paging-device-0001', body: { email: 'pager1@test.local', password: 'PagerTest123!' } });
  assert(login.status === 200, `login for the device rows: ${login.status} ${login.text.slice(0, 160)}`);
  const pagerToken = login.data.tokens.accessToken;
  await req('GET', '/auth/me', { token: pagerToken, device: 'admin-paging-device-0001' });
  await req('GET', '/auth/me', { token: pagerToken, device: 'admin-paging-device-9999' });

  await contract('users: no params returns the first page with the whole count', async () => {
    const r = await req('GET', '/admin/users', { admin: true });
    assertEq(r.status, 200, `status (${r.text.slice(0, 160)})`);
    assertEnvelope(r.data, '/admin/users');
    assertEq(Number(r.data.total), 5, 'total counts every account');
    assertEq(Number(r.data.limit), 500, 'the default page size is the old cap');
    assertEq(Number(r.data.offset), 0, 'the default offset is 0');
    assertEq(r.data.items.length, 5, 'five accounts on the page');
    assertEq(r.data.hasMore, false, 'no more after five');
  });

  await contract('users: a page is a page, and the second one does not repeat the first', async () => {
    const p1 = await req('GET', '/admin/users?limit=2&offset=0', { admin: true });
    const p2 = await req('GET', '/admin/users?limit=2&offset=2', { admin: true });
    assertEnvelope(p1.data, 'users page 1');
    assertEnvelope(p2.data, 'users page 2');
    assertEq(p1.data.items.length, 2, 'page 1 has two rows');
    assertEq(p2.data.items.length, 2, 'page 2 has two rows');
    assertEq(Number(p1.data.total), 5, 'page 1 total');
    assertEq(Number(p2.data.total), 5, 'page 2 total');
    assertEq(p1.data.hasMore, true, 'page 1 has more');
    const ids1 = p1.data.items.map((u) => u.id), ids2 = p2.data.items.map((u) => u.id);
    assert(ids1.every((id) => !ids2.includes(id)), `the pages do not overlap (${ids1} vs ${ids2})`);
  });

  await contract('users: offset without limit applies the default page size', async () => {
    const r = await req('GET', '/admin/users?offset=2', { admin: true });
    assertEnvelope(r.data, 'users offset only');
    assertEq(Number(r.data.limit), 500, 'a limit is applied when only offset is given');
    assertEq(Number(r.data.offset), 2, 'the offset is honoured');
    assertEq(r.data.items.length, 3, 'the remaining three rows');
    assertEq(r.data.hasMore, false, 'nothing after them');
  });

  await contract('users: q filters, and the total counts the filter', async () => {
    const r = await req('GET', '/admin/users?q=pager3&limit=1', { admin: true });
    assertEnvelope(r.data, 'users q');
    assertEq(Number(r.data.total), 1, 'total respects q');
    assertEq(r.data.items.length, 1, 'one row matches');
    assert(String(r.data.items[0].email).includes('pager3'), `the row is the match (got ${r.data.items[0].email})`);
    assertEq(r.data.hasMore, false, 'nothing after it');
  });

  await contract('users: a page carries every device of each account, not just the first', async () => {
    const r = await req('GET', '/admin/users?q=pager1', { admin: true });
    const u = r.data.items[0];
    assert(u && Array.isArray(u.devices), 'the row carries devices');
    const ids = u.devices.map((d) => d.deviceId);
    assert(ids.includes('admin-paging-device-0001') && ids.includes('admin-paging-device-9999'), `both devices are listed (got ${ids.join(', ')})`);
  });

  await contract('the push log pages with the same envelope', async () => {
    const r = await req('GET', '/admin/notifications', { admin: true });
    assertEq(r.status, 200, `status (${r.text.slice(0, 160)})`);
    assertEnvelope(r.data, '/admin/notifications');
    assertEq(Number(r.data.limit), 200, 'the default page size is the old cap');
    const one = await req('GET', '/admin/notifications?limit=1', { admin: true });
    assertEnvelope(one.data, 'push log limit 1');
    assert(one.data.items.length <= 1, 'at most one row');
    assertEq(Number(one.data.limit), 1, 'the limit is honoured');
  });

  await contract('the lists that already paged keep the envelope', async () => {
    const s = await req('GET', '/admin/series?limit=2', { admin: true });
    assertEnvelope(s.data, '/admin/series');
    assertEq(Number(s.data.limit), 2, 'series honours the limit');
    const e = await req('GET', '/admin/episodes?limit=2', { admin: true });
    assertEnvelope(e.data, '/admin/episodes');
    assertEq(Number(e.data.limit), 2, 'episodes honours the limit');
    const t = await req('GET', '/admin/transactions?limit=2', { admin: true });
    assert(t.data && 'total' in t.data && 'limit' in t.data && 'offset' in t.data, 'transactions carries total/limit/offset');
    const o = await req('GET', '/admin/orders?limit=2', { admin: true });
    assert(o.data && 'total' in o.data && 'limit' in o.data && 'offset' in o.data, 'orders carries total/limit/offset');
  });

  exitCode = failures.length ? 1 : 0;
} catch (e) {
  console.error('HARNESS ERROR: ' + (e && e.message));
  console.error(serverLog.slice(-2000));
} finally {
  child.kill();
  await dropTestDatabase(dbName);
  console.log(`\n${passed} passed, ${failures.length} failed`);
  process.exit(exitCode);
}
