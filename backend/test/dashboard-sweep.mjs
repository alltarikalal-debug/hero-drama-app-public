// Dashboard sweep (WS4): open every admin screen in a real browser and assert
// the dashboard is whole.
//
// The numeric gates (contract, wip suite, per-stream suites) all talk to the API.
// None of them opens the dashboard, which is how a boot fetch that returns 403
// and a burst of /posters 500s shipped past every one of them: the page looked
// fine, the API was fine, and the only place the damage showed was the browser.
// This test is that missing gate. It fails on:
//
//   1. an empty screen manifest (a 200 with no fragments is not a pass);
//   2. a screen that does not open when its nav entry is clicked;
//   3. a page title that does not follow the section it opened;
//   4. any page error attributable to a section (window error, unhandled
//      rejection, console.error - which is where HD.fail writes);
//   5. any error toast raised while a section loads;
//   6. the shell's "N screens failed to load" indicator being present.
//
// It also asserts the manifest and the registry agree: every fragment the server
// lists must have registered a screen, and every nav entry must have a section
// element. A fragment that loads but never registers is exactly the failure the
// indicator exists for, so it must not pass here either.
//
//   DB_HOST=127.0.0.1 DB_PORT=3306 DB_USER=hero DB_PASSWORD=... \
//   node test/dashboard-sweep.mjs
//
// Needs a headless Chrome or Chromium. It looks for CHROME_BIN first, then the
// usual binary names; with none found it says so loudly and exits 0 with
// "RESULT: SKIPPED (no headless browser)" so a machine without one is visible
// rather than silently green. Set CHROME_BIN to make it run there.
//
// Wiring: package.json is a shared file, so the one-line change that adds this
// to `npm test` (and a `test:dashboard` alias) is a patch in this folder,
// test/dashboard-sweep.patch, for the suite owner to apply.
//
// The database is the same throwaway MySQL database the other suites use
// (test/lib/mysql-test-db.mjs): created for this run, migrated by the server at
// boot, seeded by this file with the one thing the app's own seed does not make
// (accounts and mail), and dropped at the end.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { createTestDatabase, dropTestDatabase, testDatabaseEnv, mysqlReachable } from './lib/mysql-test-db.mjs';

const require = createRequire(import.meta.url);
const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const ADMIN_TOKEN = 'dashboard-sweep-token';
const JWT_SECRET = 'dashboard-sweep-secret';

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const startedAt = Date.now();

let passed = 0;
const failures = [];
function check(name, fn) {
  return Promise.resolve()
    .then(fn)
    .then(() => { passed++; console.log(`PASS ${name}`); })
    .catch((e) => { failures.push(`${name}: ${e.message}`); console.log(`FAIL ${name} -- ${e.message}`); });
}
function assert(cond, msg) { if (!cond) throw new Error(msg || 'assertion failed'); }

function freePort() {
  return new Promise((resolve, reject) => {
    const s = net.createServer();
    s.on('error', reject);
    s.listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => resolve(p)); });
  });
}

/** The browser this machine has, or null. */
function findChrome() {
  if (process.env.CHROME_BIN) return fs.existsSync(process.env.CHROME_BIN) ? process.env.CHROME_BIN : null;
  const candidates = [
    '/usr/bin/google-chrome', '/usr/bin/google-chrome-stable', '/usr/bin/chromium', '/usr/bin/chromium-browser',
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  ];
  for (const c of candidates) if (fs.existsSync(c)) return c;
  return null;
}

if (!(await mysqlReachable())) {
  console.error('SKIPPING THE WHOLE SUITE: no MySQL. Point DB_HOST/DB_PORT/DB_USER/DB_PASSWORD at a server that can CREATE DATABASE.');
  process.exit(1);
}
const chromePath = findChrome();
if (!chromePath) {
  console.error('SKIPPING THE WHOLE SUITE: no headless browser found. Set CHROME_BIN to a Chrome or Chromium binary to run the dashboard sweep.');
  console.log('\nSUMMARY: passed=0 failed=0 skipped=1');
  console.log('RESULT: SKIPPED (no headless browser)');
  process.exit(0);
}

// ---------- fixture ----------
const dbName = await createTestDatabase('dashboard');
Object.assign(process.env, testDatabaseEnv(dbName));
process.env.ADMIN_TOKEN = ADMIN_TOKEN;
process.env.JWT_SECRET = JWT_SECRET;

const db = require('../src/db.js');
const { runMigrations } = require('../src/migrate.js');
await runMigrations(db, { log: { log: () => {}, warn: () => {} } });

// The app's own seed fills genres, series and episodes at boot. What it does not
// create is people, and the accounts screen is the one this file's author owns,
// so the fixture is exactly that: one account of each sign-in shape, plus mail.
const HASH = 'scrypt$16384$8$1$c2FsdHNhbHRzYWx0c2E=$' + Buffer.alloc(64, 7).toString('base64');
const people = [
  { id: 'sweep-guest-1', fb: 'sweep-fb-guest-1', email: null, name: null, guest: 1, coins: 0, verified: null, pw: null, google: null, platform: 'android', locale: 'ar' },
  { id: 'sweep-pass-1', fb: null, email: 'sweep.sara@example.com', name: 'Sara Ahmed', guest: 0, coins: 240, verified: '2026-12-17T07:40:00.000Z', pw: HASH, google: null, platform: 'ios', locale: 'ar' },
  { id: 'sweep-mixed-1', fb: 'sweep-fb-mixed-1', email: 'sweep.omar@example.com', name: 'Omar Khaled', guest: 0, coins: 30, verified: null, pw: HASH, google: null, platform: 'android', locale: 'en' },
  { id: 'sweep-google-1', fb: null, email: 'sweep.mona@example.com', name: 'Mona Farid', guest: 0, coins: 500, verified: '2026-12-10T09:00:00.000Z', pw: null, google: 'sweep-g-88213', platform: 'android', locale: 'en' },
];
const created = '2026-12-17T06:12:00.000Z';
for (const p of people) {
  await db.run(
    `INSERT INTO users(id,firebaseUid,email,emailKey,passwordHash,name,googleId,isGuest,coinBalance,createdAt,updatedAt,linkedAt,referralCode,xp,platform,locale,emailVerifiedAt,appVersion)
     VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,
    p.id, p.fb, p.email, p.email, p.pw, p.name, p.google, p.guest, p.coins, created, created, created,
    'HD' + p.id.slice(-4).toUpperCase(), 120, p.platform, p.locale, p.verified, '1.1.22',
  );
}
const mails = [
  ['sweep-m1', 'sweep-pass-1', 'sweep.sara@example.com', 'verify_code', 'ar', 'رمز التحقق من بريدك — Hero Drama', 'sent', 'mail-1', null, '2026-12-17T07:39:30.000Z'],
  ['sweep-m2', 'sweep-mixed-1', 'sweep.omar@example.com', 'verify_code', 'en', 'Your Hero Drama verification code', 'dev_console', null, null, '2026-12-17T05:31:02.000Z'],
  ['sweep-m3', 'sweep-google-1', 'sweep.mona@example.com', 'reset_password', 'en', 'Reset your Hero Drama password', 'failed', null, 'HTTP 422: invalid from address', '2026-12-17T09:15:00.000Z'],
];
for (const m of mails) {
  await db.run('INSERT INTO mail_log(id,userId,toEmail,template,locale,subject,status,providerMessageId,error,createdAt) VALUES(?,?,?,?,?,?,?,?,?,?)', ...m);
}
await db.close();

// ---------- server ----------
const port = await freePort();
const server = spawn(process.execPath, [path.join(BACKEND, 'src', 'server.js')], {
  cwd: BACKEND,
  env: { ...process.env, PORT: String(port), ADMIN_TOKEN, JWT_SECRET, NODE_ENV: 'test' },
  stdio: ['ignore', 'pipe', 'pipe'],
});
let serverLog = '';
server.stdout.on('data', (d) => { serverLog += d; });
server.stderr.on('data', (d) => { serverLog += d; });
const base = `http://127.0.0.1:${port}`;

// ---------- browser ----------
let chrome = null;
let ws = null;
const shotDir = fs.mkdtempSync(path.join(os.tmpdir(), 'dashboard-sweep-'));
let exitCode = 1;

try {
  let up = false;
  for (let i = 0; i < 150; i++) {
    try { const r = await fetch(`${base}/health`); if (r.ok) { up = true; break; } } catch { /* booting */ }
    await sleep(200);
  }
  assert(up, 'the server did not come up in 30s:\n' + serverLog.slice(-1500));

  // ---------- 1. the manifest ----------
  const manifest = await (await fetch(`${base}/admin/_screens.json`)).json();
  const fragments = manifest.fragments || [];
  const scripts = manifest.scripts || [];
  let manifestInfo = '';
  await check('the screen manifest is not empty', () => {
    manifestInfo = `${fragments.length} fragments, ${scripts.length} scripts`;
    assert(fragments.length > 0, `the manifest served no fragments (${manifestInfo}) - a 200 with an empty list is not a dashboard`);
    assert(scripts.length > 0, `the manifest served no scripts (${manifestInfo})`);
    // Scripts outnumber fragments: the shell also loads shared helpers
    // (000-core, 170-shared-helpers, 990-brand and friends). Every fragment must
    // have at least one script, never the reverse.
    assert(scripts.length >= fragments.length, `fewer scripts than fragments: ${fragments.length} fragments, ${scripts.length} scripts`);
  });

  // ---------- 2. the browser ----------
  const cdpPort = await freePort();
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'dashboard-chrome-'));
  chrome = spawn(chromePath, [
    '--headless=new', '--disable-gpu', '--no-sandbox', '--disable-dev-shm-usage', '--hide-scrollbars',
    `--user-data-dir=${profile}`, `--remote-debugging-port=${cdpPort}`, '--window-size=1500,1400', 'about:blank',
  ], { stdio: ['ignore', 'pipe', 'pipe'] });
  let chromeErr = '';
  chrome.stderr.on('data', (d) => { chromeErr += d; });
  let version = null;
  for (let i = 0; i < 150; i++) {
    try { const r = await fetch(`http://127.0.0.1:${cdpPort}/json/version`); if (r.ok) { version = await r.json(); break; } } catch { /* booting */ }
    await sleep(200);
  }
  assert(version, 'the browser did not expose a debugging port:\n' + chromeErr.slice(-1200));

  ws = new WebSocket(version.webSocketDebuggerUrl);
  await new Promise((resolve, reject) => { ws.onopen = resolve; ws.onerror = reject; });
  let msgId = 0;
  const pending = new Map();
  ws.onmessage = (ev) => {
    const m = JSON.parse(ev.data);
    if (m.id && pending.has(m.id)) { const { resolve, reject } = pending.get(m.id); pending.delete(m.id); m.error ? reject(new Error(JSON.stringify(m.error))) : resolve(m.result); }
  };
  const send = (method, params = {}, sessionId) => {
    const id = ++msgId;
    return new Promise((resolve, reject) => { pending.set(id, { resolve, reject }); ws.send(JSON.stringify({ id, method, params, ...(sessionId ? { sessionId } : {}) })); });
  };
  const { targetId } = await send('Target.createTarget', { url: 'about:blank' });
  const { sessionId } = await send('Target.attachToTarget', { targetId, flatten: true });
  const S = (m, p) => send(m, p, sessionId);
  await S('Page.enable');
  await S('Runtime.enable');
  await S('Emulation.setDeviceMetricsOverride', { width: 1500, height: 1400, deviceScaleFactor: 1, mobile: false });
  // One buffer for everything that went wrong on the page, including HD.fail,
  // which reports through console.error.
  await S('Page.addScriptToEvaluateOnNewDocument', {
    source: `
      window.__ERRS__ = [];
      const push = (kind, msg) => window.__ERRS__.push(kind + ': ' + msg);
      window.addEventListener('error', (e) => push('error', (e && e.message) || 'unknown'));
      window.addEventListener('unhandledrejection', (e) => push('unhandled', String((e.reason && e.reason.message) || e.reason)));
      const origErr = console.error.bind(console);
      console.error = (...a) => { push('console', a.map((x) => String(x && x.message ? x.message : x)).join(' ')); origErr(...a); };
    `,
  });

  const evaluate = async (expression) => {
    const r = await S('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true });
    if (r.exceptionDetails) throw new Error(r.exceptionDetails.text + ' ' + JSON.stringify(r.exceptionDetails.exception && r.exceptionDetails.exception.description));
    return r.result.value;
  };
  const shot = async (name) => {
    const { data } = await S('Page.captureScreenshot', { format: 'png' });
    const file = path.join(shotDir, name);
    fs.writeFileSync(file, Buffer.from(data, 'base64'));
    return file;
  };

  await S('Page.navigate', { url: `${base}/admin/` });
  let ready = false;
  for (let i = 0; i < 150; i++) { if (await evaluate('!!window.__ADMIN_READY__')) { ready = true; break; } await sleep(200); }
  await check('the dashboard shell boots', () => {
    assert(ready, 'window.__ADMIN_READY__ never became true');
  });

  // ---------- 3. every listed fragment registered a screen ----------
  const registered = await evaluate('(window.HD && window.HD.order) ? window.HD.order.slice() : []');
  const failuresAtBoot = await evaluate('(window.HD && window.HD.failures) ? window.HD.failures.slice() : []');
  await check('every screen the manifest lists registered itself', () => {
    assert(registered.length === fragments.length,
      `${fragments.length} fragments were served but ${registered.length} screens registered`
      + (failuresAtBoot.length ? ` - reported: ${failuresAtBoot.map((f) => `${f.id} (${f.message})`).join(', ')}` : ''));
    assert(failuresAtBoot.length === 0, `the shell reported failed screens at boot: ${JSON.stringify(failuresAtBoot)}`);
  });

  // ---------- 4. sign in ----------
  await evaluate(`(() => { const i = document.getElementById('tokenInput'); i.value = ${JSON.stringify(ADMIN_TOKEN)}; document.getElementById('loginForm').dispatchEvent(new Event('submit', { cancelable: true })); return true; })()`);
  let signedIn = false;
  for (let i = 0; i < 60; i++) { if (await evaluate('!document.getElementById("app").classList.contains("hidden")')) { signedIn = true; break; } await sleep(200); }
  await check('the dashboard accepts the admin token', () => {
    assert(signedIn, 'the app frame never became visible after submitting the login form');
  });

  const nav = await evaluate('Array.from(document.querySelectorAll("#nav button")).map(b => ({ id: b.dataset.section, label: b.textContent.trim() }))');
  await check('the nav has an entry for every registered screen', () => {
    assert(nav.length > 0, 'the nav is empty');
    assert(nav.length === registered.length, `${registered.length} screens registered but the nav has ${nav.length} entries`);
    for (const s of registered) assert(nav.some((n) => n.id === s), `screen "${s}" is registered but has no nav entry`);
  });

  // ---------- 5. the sweep ----------
  const results = [];
  for (const n of nav) {
    await evaluate('window.__ERRS__.length = 0; document.querySelectorAll(".toast.err").forEach(t => t.remove()); true');
    await evaluate(`document.querySelector('#nav button[data-section="${n.id}"]').click(); true`);
    // Wait for the section to be shown and its title to land, then a beat for its
    // own first fetch to fail if it is going to.
    let state = null;
    for (let i = 0; i < 12; i++) {
      await sleep(200);
      state = await evaluate(`(() => {
        const el = document.getElementById('sec-${n.id}');
        const active = document.querySelector('#nav button.active');
        return {
          exists: !!el,
          hidden: el ? el.classList.contains('hidden') : null,
          nodes: el ? el.querySelectorAll('*').length : 0,
          active: active ? active.dataset.section : null,
          title: document.getElementById('pageTitle').textContent.trim(),
        };
      })()`);
      if (state.exists && !state.hidden && state.title) break;
    }
    await sleep(400); // let a failing fetch surface as a toast or an error
    const after = await evaluate(`(() => ({
      errors: window.__ERRS__.slice(),
      toasts: Array.from(document.querySelectorAll('.toast.err')).map(t => t.textContent),
    }))()`);
    results.push({ ...n, ...state, ...after });
  }

  const sectionsBad = [];
  for (const r of results) {
    const why = [];
    if (!r.exists) why.push('no section element was rendered');
    if (r.hidden) why.push('the section stayed hidden');
    if (r.active !== r.id) why.push(`the nav marked "${r.active}" active instead`);
    if (!r.title) why.push('the page title did not follow');
    else if (r.title !== r.label) why.push(`the page title reads "${r.title}" but the nav entry says "${r.label}"`);
    if (r.errors.length) why.push(`page errors: ${r.errors.join(' / ')}`);
    if (r.toasts.length) why.push(`error toast: ${r.toasts.join(' / ')}`);
    if (why.length) sectionsBad.push({ id: r.id, label: r.label, why });
  }

  let failureShot = null;
  if (sectionsBad.length) failureShot = await shot('failed-section.png');
  await check(`every one of the ${nav.length} sections opens cleanly`, () => {
    assert(sectionsBad.length === 0, sectionsBad.map((b) => `"${b.label}" (${b.id}): ${b.why.join('; ')}`).join(' | ')
      + (failureShot ? ` [screenshot: ${failureShot}]` : ''));
  });

  // ---------- 6. the shell's own indicator ----------
  const indicator = await evaluate("Array.from(document.body.children).map(e => e.textContent || '').filter(t => /screens? failed to load/.test(t))");
  const finalFailures = await evaluate('(window.HD && window.HD.failures) ? window.HD.failures.slice() : []');
  const finalErrors = await evaluate('window.__ERRS__.slice()');
  await check('the "screens failed to load" indicator is absent', () => {
    assert(indicator.length === 0, `the shell is showing: ${indicator.join(' / ')}`);
    assert(finalFailures.length === 0, `the shell recorded failed screens: ${JSON.stringify(finalFailures)}`);
    assert(finalErrors.length === 0, `the page still holds errors after the sweep: ${finalErrors.join(' / ')}`);
  });

  // ---------- 7. the accounts screen has its own data ----------
  const hasAccounts = nav.some((n) => n.id === 'accounts');
  if (hasAccounts) await evaluate(`document.querySelector('#nav button[data-section="accounts"]').click(); true`);
  let accounts = { rows: 0, mails: 0, heading: '' };
  for (let i = 0; i < 40; i++) {
    await sleep(250);
    accounts = await evaluate(`(() => ({ rows: document.querySelectorAll('#acctRows tr').length, mails: document.querySelectorAll('#mailRows tr').length, heading: document.getElementById('pageTitle').textContent.trim() }))()`);
    if (accounts.rows >= people.length && accounts.mails >= mails.length) break;
  }
  await check('the accounts screen renders the seeded accounts and mail', () => {
    assert(hasAccounts, 'the accounts screen did not register, so there is nothing to render');
    assert(accounts.rows >= people.length, `${people.length} accounts were seeded but the table shows ${accounts.rows} rows`);
    assert(accounts.mails >= mails.length, `${mails.length} mail rows were seeded but the log shows ${accounts.mails}`);
  });

  exitCode = failures.length ? 1 : 0;
  console.log(`\nmanifest: ${manifestInfo}; screens: ${nav.length}; sections clean: ${nav.length - sectionsBad.length}/${nav.length}`);
  console.log(`elapsed: ${((Date.now() - startedAt) / 1000).toFixed(1)}s`);
} catch (e) {
  console.error('FATAL: ' + (e && e.stack ? e.stack : e));
  if (serverLog) console.error('--- server log (tail) ---\n' + serverLog.slice(-2500));
  exitCode = 1;
} finally {
  try { if (ws) ws.close(); } catch { /* already closed */ }
  try { if (chrome) chrome.kill('SIGTERM'); } catch { /* already gone */ }
  try { server.kill('SIGTERM'); } catch { /* already gone */ }
  await sleep(300);
  try { await dropTestDatabase(dbName); } catch (e) { console.error('could not drop the test database: ' + e.message); }
}

console.log(`\nSUMMARY: passed=${passed} failed=${failures.length}`);
if (failures.length) { console.log('FAILURES:'); for (const f of failures) console.log('  - ' + f); }
console.log(exitCode === 0 ? 'RESULT: ALL DASHBOARD CHECKS PASS' : 'RESULT: FAILURES');
process.exit(exitCode);
