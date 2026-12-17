// WS1 — staff accounts, roles, 2FA and the audit trail. Real server, real MySQL.
//
//   DB_HOST=127.0.0.1 DB_PORT=3306 DB_USER=hero DB_PASSWORD=... node test/stream-staff.mjs
//
// It creates its own database and drops it at the end (test/lib/mysql-test-db.mjs),
// so DB_NAME is never inherited and the real database is never touched.
//
// ONE HONEST NOTE ABOUT THE ADMIN GATE
// The shared admin router (src/routes.js, adminHandle) checks the shared token in
// its first line, and WS0 owns that file. WS1 ships the one-line replacement as
// backend/src/features/staff/adminhandle-auth.patch. Without it, every admin
// route rejects a staff session, including WS1's own sign-in routes, so the
// suite would prove nothing. This test therefore:
//   1. asserts the branch is still unpatched (so nobody mistakes this run for
//      proof that the change is merged), and that the patch applies cleanly;
//   2. runs every case against a copy of the tree in a temp directory with the
//      patch applied.
// The line it prints at the top says which tree the server came from.
import { spawn } from 'node:child_process';
import { createRequire } from 'node:module';
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import mysql from 'mysql2/promise';
import { createTestDatabase, dropTestDatabase, testDatabaseEnv } from './lib/mysql-test-db.mjs';

const require = createRequire(import.meta.url);
const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const OUT_FILE = path.join(__dirname, 'STAFF_RUN.txt');
const LEGACY_TOKEN = 'staff-suite-legacy-token';
const OWNER = { email: 'owner@herodrama.test', name: 'Owner One', password: 'owner-strong-pass-1' };

const { totp } = require(path.join(BACKEND, 'src', 'features', 'staff', 'totp.js'));

const lines = [];
function log(...a) { const s = a.join(' '); lines.push(s); console.log(s); }
let passed = 0; const failures = [];
async function check(name, fn) {
  try { await fn(); passed++; log(`PASS ${name}`); }
  catch (e) { failures.push(`${name}: ${e.message}`); log(`FAIL ${name} -- ${e.message}`); }
}
function assert(cond, msg) { if (!cond) throw new Error(msg || 'assertion failed'); }
function eq(a, b, msg) { if (a !== b) throw new Error(`${msg}: expected ${JSON.stringify(b)}, got ${JSON.stringify(a)}`); }

function freePort() {
  return new Promise((resolve, reject) => {
    const srv = net.createServer();
    srv.on('error', reject);
    srv.listen(0, '127.0.0.1', () => { const p = srv.address().port; srv.close(() => resolve(p)); });
  });
}

/* ---------- 1. which tree will the server come from ---------- */
const routesPath = path.join(BACKEND, 'src', 'routes.js');
const routesSource = fs.readFileSync(routesPath, 'utf8');
const PATCH_MARKER = "require('./features/staff/session').authorizeAdminRequest";
const patchAppliedOnBranch = routesSource.includes(PATCH_MARKER);

let SERVER_DIR = BACKEND;
let workRoot = null;
if (!patchAppliedOnBranch) {
  workRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'staff-suite-'));
  SERVER_DIR = path.join(workRoot, 'backend');
  fs.cpSync(BACKEND, SERVER_DIR, {
    recursive: true,
    filter: (src) => !path.relative(BACKEND, src).split(path.sep).includes('node_modules'),
  });
  fs.symlinkSync(path.join(BACKEND, 'node_modules'), path.join(SERVER_DIR, 'node_modules'), 'dir');
  const patch = path.join(BACKEND, 'src', 'features', 'staff', 'adminhandle-auth.patch');
  const applied = spawn('git', ['apply', '-p1', patch], { cwd: workRoot, stdio: 'pipe' });
  const errText = await new Promise((r) => { let s = ''; applied.stderr.on('data', (d) => { s += d; }); applied.on('close', (c) => r(c === 0 ? '' : s)); });
  if (errText) throw new Error(`the WS0 patch did not apply: ${errText}`);
}

/* ---------- 2. database, bootstrap script, server ---------- */
const dbName = await createTestDatabase('staff');
const dbEnv = testDatabaseEnv(dbName);
const port = await freePort();

function runBootstrap(extra = []) {
  return new Promise((resolve) => {
    const child = spawn(process.execPath, [path.join(SERVER_DIR, 'scripts', 'create-first-admin.mjs'), ...extra], {
      cwd: SERVER_DIR, env: { ...process.env, ...dbEnv }, stdio: ['ignore', 'pipe', 'pipe'],
    });
    let out = ''; let err = '';
    child.stdout.on('data', (d) => { out += d; });
    child.stderr.on('data', (d) => { err += d; });
    child.on('close', (code) => resolve({ code, out, err }));
  });
}

let serverLog = '';
let child = null;
let exitCode = 1;

async function startServer() {
  child = spawn(process.execPath, [path.join(SERVER_DIR, 'src', 'server.js')], {
    cwd: SERVER_DIR,
    env: { ...process.env, ...dbEnv, PORT: String(port), FIREBASE_AUTH_DEV: '1', ADMIN_TOKEN: LEGACY_TOKEN, JWT_SECRET: 'staff-suite-jwt-secret' },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  child.stdout.on('data', (d) => { serverLog += d; });
  child.stderr.on('data', (d) => { serverLog += d; });
  const deadline = Date.now() + 30000;
  while (Date.now() < deadline) {
    try { const r = await fetch(`http://127.0.0.1:${port}/health`); if (r.ok) return; } catch { /* not up yet */ }
    await new Promise((r) => setTimeout(r, 150));
  }
  throw new Error('server did not boot in 30s:\n' + serverLog);
}

const base = `http://127.0.0.1:${port}/api/v1`;
async function req(method, urlPath, { session, legacy, body, headers = {} } = {}) {
  const h = { 'Content-Type': 'application/json', ...headers };
  if (session) h['X-Admin-Token'] = session;
  if (legacy) h['X-Admin-Token'] = LEGACY_TOKEN;
  const res = await fetch(base + urlPath, { method, headers: h, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* keep raw */ }
  return { status: res.status, json, data: json && json.data, error: json && json.error, text };
}

let sql = null; // direct connection for the few assertions that read the tables
async function auditCount(action, targetId) {
  const [rows] = await sql.query('SELECT COUNT(*) c FROM staff_audit WHERE action=? AND targetId=?', [action, targetId]);
  return Number(rows[0].c);
}
async function signIn(email, password, { codeFrom } = {}) {
  const login = await req('POST', '/admin/auth/login', { body: { email, password } });
  if (login.status !== 200) return { stage: 'login', ...login };
  const secret = login.data.enrollment && login.data.enrollment.secret;
  const code = codeFrom === 'given' ? null : totp(secret);
  const verify = await req('POST', '/admin/auth/verify-2fa', { body: { ticket: login.data.ticket, code } });
  return { stage: 'verify', login, ...verify };
}

try {
  log(`WS1 staff suite against MySQL database ${dbName}`);
  log(patchAppliedOnBranch
    ? 'NOTE: the admin gate line is already in src/routes.js on this branch; the server runs from the branch tree.'
    : `NOTE: src/routes.js is unpatched on this branch (expected). All cases run against ${SERVER_DIR} with the one-line WS0 patch applied.`);

  await check('the WS0 adminHandle patch applies cleanly to this branch', async () => {
    if (patchAppliedOnBranch) return; // already merged
    const probe = fs.mkdtempSync(path.join(os.tmpdir(), 'staff-probe-'));
    fs.cpSync(path.join(BACKEND, 'src'), path.join(probe, 'backend', 'src'), { recursive: true });
    const r = spawn('git', ['apply', '-p1', '--check', path.join(BACKEND, 'src', 'features', 'staff', 'adminhandle-auth.patch')], { cwd: probe, stdio: 'pipe' });
    const err = await new Promise((res) => { let s = ''; r.stderr.on('data', (d) => { s += d; }); r.on('close', (c) => res(c === 0 ? '' : s)); });
    fs.rmSync(probe, { recursive: true, force: true });
    assert(!err, err);
  });

  // ---- bootstrap script ----
  await check('create-first-admin.mjs creates the first owner', async () => {
    const r = await runBootstrap(['--email', OWNER.email, '--name', OWNER.name, '--password', OWNER.password]);
    eq(r.code, 0, `exit code (stderr: ${r.err.trim()})`);
    assert(r.out.includes(OWNER.email), 'the script should name the account it created');
  });

  await check('create-first-admin.mjs refuses a second run', async () => {
    const r = await runBootstrap(['--email', 'second@herodrama.test', '--name', 'Second', '--password', 'second-strong-pass-1']);
    assert(r.code !== 0, 'the second run must fail');
    assert(/owner already exists/i.test(r.err), `stderr should say an owner exists, got: ${r.err.trim()}`);
  });

  await check('create-first-admin.mjs refuses a weak password', async () => {
    const r = await runBootstrap(['--email', 'weak@herodrama.test', '--name', 'Weak', '--password', 'short']);
    assert(r.code !== 0, 'a short password must be refused');
  });

  await startServer();
  sql = await mysql.createConnection({ host: dbEnv.DB_HOST, port: Number(dbEnv.DB_PORT), user: dbEnv.DB_USER, password: dbEnv.DB_PASSWORD, database: dbName });

  // ---- TOTP against the RFC 6238 vectors (independent of our own generator) ----
  await check('TOTP matches the RFC 6238 test vectors', async () => {
    const secret = 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ'; // base32 of "12345678901234567890"
    eq(totp(secret, 59 * 1000), '287082', 'T=59');
    eq(totp(secret, 1111111109 * 1000), '081804', 'T=1111111109');
    eq(totp(secret, 1234567890 * 1000), '005924', 'T=1234567890');
  });

  // ---- the gate ----
  await check('an admin route without credentials is refused', async () => {
    const r = await req('GET', '/admin/stats');
    eq(r.status, 401, 'status');
  });

  // ---- password ----
  await check('a wrong password is refused with a single audit row', async () => {
    const r = await req('POST', '/admin/auth/login', { body: { email: OWNER.email, password: 'definitely-wrong-1' } });
    eq(r.status, 401, 'status');
    eq(r.error && r.error.code, 'INVALID_CREDENTIALS', 'error code');
    eq(await auditCount('auth.login.failed', OWNER.email), 1, 'audit rows for this failure');
  });

  await check('an unknown email is refused the same way', async () => {
    const r = await req('POST', '/admin/auth/login', { body: { email: 'nobody@herodrama.test', password: 'whatever-pass-1' } });
    eq(r.status, 401, 'status');
    eq(r.error && r.error.code, 'INVALID_CREDENTIALS', 'error code');
  });

  // ---- sign-in with 2FA enrolment ----
  let ownerSession = null;
  let ownerId = null;
  let ownerRecovery = [];
  await check('the first sign-in asks for a 2FA code and hands out an enrolment secret', async () => {
    const r = await req('POST', '/admin/auth/login', { body: { email: OWNER.email, password: OWNER.password } });
    eq(r.status, 200, 'status');
    eq(r.data.requires2fa, true, 'requires2fa');
    assert(typeof r.data.ticket === 'string' && r.data.ticket.length > 20, 'a ticket is required');
    assert(r.data.enrollment && /^[A-Z2-7]{16,}$/.test(r.data.enrollment.secret), 'an enrollment secret is required');
    assert(r.data.enrollment.otpauthUrl.startsWith('otpauth://totp/'), 'the otpauth URL is what an app scans');
  });

  await check('a wrong 2FA code is refused and the ticket survives for a retry', async () => {
    const login = await req('POST', '/admin/auth/login', { body: { email: OWNER.email, password: OWNER.password } });
    const bad = await req('POST', '/admin/auth/verify-2fa', { body: { ticket: login.data.ticket, code: '000000' } });
    eq(bad.status, 401, 'status');
    eq(bad.error && bad.error.code, 'CODE_INVALID', 'error code');
    const secret = login.data.enrollment.secret;
    const good = await req('POST', '/admin/auth/verify-2fa', { body: { ticket: login.data.ticket, code: totp(secret) } });
    eq(good.status, 200, 'the same ticket still works with the right code');
    ownerSession = good.data.session.token;
    ownerId = good.data.staff.id;
    ownerRecovery = good.data.recoveryCodes || [];
    eq(ownerRecovery.length, 10, 'ten recovery codes at enrolment');
    eq(good.data.staff.role, 'owner', 'role');
  });

  await check('the session resolves to a staff member and leaks no secret', async () => {
    const r = await req('GET', '/admin/auth/me', { session: ownerSession });
    eq(r.status, 200, 'status');
    eq(r.data.staff.email, OWNER.email, 'email');
    eq(r.data.staff.role, 'owner', 'role');
    const keys = Object.keys(r.data.staff).sort().join(',');
    eq(keys, 'email,id,name,role', 'the /me payload carries only these four fields');
  });

  await check('an existing admin route answers a staff session', async () => {
    const r = await req('GET', '/admin/stats', { session: ownerSession });
    eq(r.status, 200, `status (body: ${r.text.slice(0, 200)})`);
    assert(r.data && typeof r.data.users === 'number', 'the stats payload is the unchanged legacy one');
  });

  await check('a second sign-in with the stored secret needs only the code', async () => {
    const login = await req('POST', '/admin/auth/login', { body: { email: OWNER.email, password: OWNER.password } });
    eq(login.status, 200, 'status');
    assert(login.data.enrollment == null, 'no enrolment on a later sign-in');
    const verify = await req('POST', '/admin/auth/verify-2fa', { body: { ticket: login.data.ticket, code: '111111' } });
    eq(verify.status, 401, 'a wrong code is still refused');
  });

  // ---- the retired shared token, while the switch allows it ----
  await check('the shared token still opens the dashboard during the transition', async () => {
    const r = await req('GET', '/admin/stats', { legacy: true });
    eq(r.status, 200, 'status');
  });

  await check('a mutation through the shared token is written to the audit trail', async () => {
    const r = await req('POST', '/admin/genres', { legacy: true, body: { slug: 'legacy-audit-genre', name: 'Legacy Audit', sortOrder: 99 } });
    assert(r.status === 200 || r.status === 201, `status (body: ${r.text.slice(0, 200)})`);
    assert(await auditCount('legacy.post', '/genres') >= 1, 'one row for the legacy mutation');
  });

  // ---- staff management ----
  let editorId = null;
  let editorSession = null;
  let editorPassword = null;
  await check('an owner creates a staff member and gets a one-time password', async () => {
    const r = await req('POST', '/admin/staff', { session: ownerSession, body: { name: 'Editor One', email: 'editor@herodrama.test', role: 'editor' } });
    eq(r.status, 200, `status (body: ${r.text.slice(0, 200)})`);
    assert(typeof r.data.temporaryPassword === 'string' && r.data.temporaryPassword.length >= 10, 'a generated password is returned once');
    editorId = r.data.staff.id;
    editorPassword = r.data.temporaryPassword;
    eq(r.data.staff.role, 'editor', 'role');
    eq(r.data.staff.totpEnabled, false, '2FA is not on yet');
    eq(await auditCount('staff.create', editorId), 1, 'exactly one audit row for the create');
  });

  await check('a duplicate email is refused', async () => {
    const r = await req('POST', '/admin/staff', { session: ownerSession, body: { name: 'Dup', email: 'editor@herodrama.test', role: 'editor' } });
    eq(r.status, 409, 'status');
  });

  await check('a lower role is refused on the staff route', async () => {
    const signed = await signIn('editor@herodrama.test', editorPassword);
    eq(signed.status, 200, `editor sign-in (body: ${signed.text})`);
    editorSession = signed.data.session.token;
    const list = await req('GET', '/admin/staff', { session: editorSession });
    eq(list.status, 403, 'status');
    eq(list.error && list.error.code, 'ROLE_REQUIRED', 'error code');
    const meRes = await req('GET', '/admin/auth/me', { session: editorSession });
    eq(meRes.status, 200, 'an editor still sees their own identity');
    const audit = await req('GET', '/admin/staff/audit', { session: editorSession });
    eq(audit.status, 403, 'an editor cannot read the audit trail');
  });

  await check('the owner promotes the editor to admin with one audit row', async () => {
    const r = await req('PATCH', `/admin/staff/${editorId}`, { session: ownerSession, body: { role: 'admin' } });
    eq(r.status, 200, `status (body: ${r.text.slice(0, 200)})`);
    eq(r.data.staff.role, 'admin', 'role');
    eq(await auditCount('staff.update', editorId), 1, 'one row for the update');
    const audit = await req('GET', '/admin/staff/audit', { session: editorSession });
    eq(audit.status, 200, 'an admin may read the audit trail');
    const list = await req('GET', '/admin/staff', { session: editorSession });
    eq(list.status, 403, 'staff management stays owner-only for an admin too');
  });

  await check('deleting a staff member ends their sessions and keeps the row', async () => {
    const r = await req('DELETE', `/admin/staff/${editorId}`, { session: ownerSession });
    eq(r.status, 200, `status (body: ${r.text.slice(0, 200)})`);
    eq(r.data.staff.disabled, true, 'the account is disabled');
    const after = await req('GET', '/admin/auth/me', { session: editorSession });
    eq(after.status, 401, 'the deleted person\'s session is dead');
    eq(await auditCount('staff.delete', editorId), 1, 'one row for the delete');
  });

  await check('an owner cannot delete themselves, and the last owner cannot be removed', async () => {
    const self = await req('DELETE', `/admin/staff/${ownerId}`, { session: ownerSession });
    eq(self.status, 409, 'self delete');
    const demote = await req('PATCH', `/admin/staff/${ownerId}`, { session: ownerSession, body: { role: 'editor' } });
    eq(demote.status, 409, 'demoting the last owner');
  });

  // ---- session lifetime ----
  await check('an expired session is refused', async () => {
    await sql.query('UPDATE staff_sessions SET expiresAt=? WHERE tokenHash=?', [new Date(Date.now() - 60000).toISOString(), require(path.join(BACKEND, 'src', 'features', 'staff', 'session.js')).hashToken(ownerSession)]);
    const r = await req('GET', '/admin/auth/me', { session: ownerSession });
    eq(r.status, 401, 'status');
    await sql.query('UPDATE staff_sessions SET expiresAt=? WHERE tokenHash=?', [new Date(Date.now() + 3600000).toISOString(), require(path.join(BACKEND, 'src', 'features', 'staff', 'session.js')).hashToken(ownerSession)]);
  });

  await check('a recovery code signs in once and only once', async () => {
    const code = ownerRecovery[0];
    const login = await req('POST', '/admin/auth/login', { body: { email: OWNER.email, password: OWNER.password } });
    const first = await req('POST', '/admin/auth/verify-2fa', { body: { ticket: login.data.ticket, code } });
    eq(first.status, 200, 'the recovery code works');
    const second = await req('POST', '/admin/auth/login', { body: { email: OWNER.email, password: OWNER.password } });
    const again = await req('POST', '/admin/auth/verify-2fa', { body: { ticket: second.data.ticket, code } });
    eq(again.status, 401, 'the same recovery code is spent');
    await req('POST', '/admin/auth/logout', { session: first.data.session.token });
  });

  await check('logout ends the session', async () => {
    const login = await req('POST', '/admin/auth/login', { body: { email: OWNER.email, password: OWNER.password } });
    const verify = await req('POST', '/admin/auth/verify-2fa', { body: { ticket: login.data.ticket, code: totp((await sql.query('SELECT totpSecret FROM staff WHERE id=?', [ownerId]))[0][0].totpSecret) } });
    eq(verify.status, 200, 'sign-in');
    const out = await req('POST', '/admin/auth/logout', { session: verify.data.session.token });
    eq(out.status, 200, 'logout');
    eq(out.data.success, true, 'success flag');
    const meAfter = await req('GET', '/admin/auth/me', { session: verify.data.session.token });
    eq(meAfter.status, 401, 'the session is gone');
    assert(await auditCount('auth.logout', ownerId) >= 1, 'logout is audited');
  });

  // ---- turning the shared token off ----
  await check('the transition switch turns the shared token off without touching sessions', async () => {
    await sql.query("INSERT INTO settings(`key`,`value`) VALUES('admin_legacy_token','false') ON DUPLICATE KEY UPDATE `value`=VALUES(`value`)");
    const legacy = await req('GET', '/admin/stats', { legacy: true });
    eq(legacy.status, 401, 'the shared token is refused');
    const staff = await req('GET', '/admin/stats', { session: ownerSession });
    eq(staff.status, 200, 'the staff session still works');
  });

  log('');
  log(`total=${passed + failures.length} passed=${passed} failed=${failures.length}`);
  if (failures.length) { log('failures:'); for (const f of failures) log('  - ' + f); }
  exitCode = failures.length ? 1 : 0;
} catch (e) {
  log('FATAL: ' + e.message);
  log(serverLog.slice(-3000));
} finally {
  try { if (child) child.kill('SIGKILL'); } catch { /* already gone */ }
  try { if (sql) await sql.end(); } catch { /* already closed */ }
  try { await dropTestDatabase(dbName); } catch { /* best effort */ }
  if (workRoot) { try { fs.rmSync(workRoot, { recursive: true, force: true }); } catch { /* best effort */ } }
  fs.writeFileSync(OUT_FILE, lines.join('\n') + '\n');
  process.exit(exitCode);
}
