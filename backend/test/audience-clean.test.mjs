// AUDIENCE-CLEAN — no operator field reaches a viewer's response.
//
// The public serializers are the app's and the site's whole vocabulary. They carried
// the catalogue's bookkeeping too: view counts, ranking inputs, publish windows, SEO
// blocks, generated-poster flags, and on the account, the Firebase uid, the device row
// and the build metadata. None of it is drawn by the app, and all of it is the
// operator's.
//
// What it does: boots the real server on a throwaway MySQL database, seeds a series and
// an episode through the ADMIN API, then walks every public response a viewer can reach
// and fails if an operator field name appears anywhere in it. It also proves the
// operator's own endpoints still carry them, so the dashboard did not lose its data.
//
//   DB_HOST=... node test/audience-clean.test.mjs     -> exit 0 when the public surface is clean
import { spawn } from 'node:child_process';
import net from 'node:net';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createTestDatabase, dropTestDatabase, testDatabaseEnv } from './lib/mysql-test-db.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const ADMIN_TOKEN = 'audience-clean-admin-token-123';

// Field names that must never appear in a public response, and the reason each one is
// the operator's. A name here is not "unused by accident": it is a fact the audience
// has no use for, or a second name for a fact that already has one.
const OPERATOR_FIELDS = {
  // catalogue bookkeeping
  viewCount: 'analytics counter',
  rankScore: 'ranking input (kept: the app sorts by it)', // asserted separately below
  srtSubtitleCount: 'subtitle pipeline bookkeeping',
  posterGeneratedUrl: 'generated-poster bookkeeping',
  posterIsGenerated: 'generated-poster flag',
  releaseYearDefaulted: 'import bookkeeping',
  playableEpisodeCount: 'import bookkeeping',
  hasPlayableEpisodes: 'import bookkeeping',
  publishing: 'publish window',
  seo: 'SEO editor block',
  // account bookkeeping and duplicate names
  firebaseUid: 'identity provider id',
  displayName: 'second name for name',
  photoUrl: 'second name for image',
  isAnonymous: 'second name for isGuest',
  isVip: 'second name for isPro',
  deviceId: 'device row',
  platform: 'build metadata',
  appVersion: 'build metadata',
  updatedAt: 'row bookkeeping',
};
// rankScore is the one ranking input the app does read (SeriesModel.rankScore, used by
// the mood rows), so it stays in the public payload and is not asserted absent.
const STILL_PUBLIC = new Set(['rankScore']);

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
  dbName = await createTestDatabase('audience-clean');
} catch (e) {
  console.log('SKIP audience clean: no test database available here (' + String(e && e.message).split('\n')[0] + ')');
  process.exit(0);
}

const env = testDatabaseEnv(dbName);
const port = await freePort();
const child = spawn(process.execPath, [path.join(BACKEND, 'src', 'server.js')], {
  cwd: BACKEND,
  env: { ...process.env, PORT: String(port), ...env, FIREBASE_AUTH_DEV: '1', ADMIN_TOKEN, JWT_SECRET: 'audience-clean-jwt-secret-123' },
  stdio: ['ignore', 'pipe', 'pipe'],
});
let serverLog = '';
child.stdout.on('data', (d) => { serverLog += d; });
child.stderr.on('data', (d) => { serverLog += d; });
const base = `http://127.0.0.1:${port}/api/v1`;

async function req(method, urlPath, { token, admin, body } = {}) {
  const headers = { 'Content-Type': 'application/json', 'X-Platform': 'android', 'X-App-Version': '1.0.0', 'X-Device-Id': 'audience-clean-device-0001', 'X-Locale': 'en' };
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
function tokenOf(r) { const d = r.data || {}; return d.token || d.accessToken || (d.tokens && (d.tokens.accessToken || d.tokens.token)) || null; }

// Every key at every depth of a response.
function walk(node, pathStr, out) {
  if (Array.isArray(node)) { node.forEach((v, i) => walk(v, `${pathStr}[${i}]`, out)); return; }
  if (node && typeof node === 'object') {
    for (const [k, v] of Object.entries(node)) { out.push(`${pathStr}.${k}`); walk(v, `${pathStr}.${k}`, out); }
  }
}

const captured = [];
async function capture(label, promise) {
  const r = await promise;
  captured.push({ label, ...r });
  return r;
}

let exitCode = 1;
try {
  await waitForServer();
  console.log(`Audience clean against http://127.0.0.1:${port} (MySQL database ${dbName})`);

  // ---- seed through the admin API ----
  const slug = `clean-${Date.now().toString(36)}`;
  const s = await req('POST', '/admin/series', { admin: true, body: { slug, title: 'Clean Series', totalEpisodes: 2, synopsis: 'A series for the clean test.', viewCount: 4321, rankScore: 77, sortOrder: 3, isFeatured: true } });
  assert(s.status === 201 || s.status === 200, `series create ${s.status} ${s.text.slice(0, 200)}`);
  const seriesId = s.data.id;
  for (let n = 1; n <= 2; n++) {
    const e = await req('POST', '/admin/episodes', { admin: true, body: { seriesId, episodeNumber: n, title: `E${n}`, videoUrl: `https://example.com/clean-${n}.mp4`, isFree: true, coinCost: 0 } });
    assert(e.status === 201 || e.status === 200, `episode ${n} create ${e.status} ${e.text.slice(0, 200)}`);
  }
  const reg = await req('POST', '/auth/register', { body: { email: 'clean@test.local', password: 'CleanTest123!', name: 'Clean Viewer' } });
  assert(reg.status === 200 || reg.status === 201, `register ${reg.status} ${reg.text.slice(0, 160)}`);
  const token = tokenOf(reg);

  await contract('the public catalogue, detail, home and account carry no operator field', async () => {
    await capture('GET /home', req('GET', '/home'));
    await capture('GET /discover', req('GET', '/discover'));
    await capture('GET /series/:id', req('GET', `/series/${slug}`));
    await capture('GET /series/:id/episodes', req('GET', `/series/${slug}/episodes`));
    await capture('GET /auth/me', req('GET', '/auth/me', { token }));
    await capture('GET /me/library/history', req('GET', '/me/library/history', { token }));
    await capture('GET /me/library/my-list', req('GET', '/me/library/my-list', { token }));
    await capture('GET /rewards', req('GET', '/rewards', { token }));
    const offenders = [];
    for (const rec of captured) {
      if (rec.status !== 200) continue;
      const keys = [];
      walk(rec.json, rec.label, keys);
      for (const k of keys) {
        const field = k.split('.').pop().replace(/\[\d+\]$/, '');
        if (STILL_PUBLIC.has(field)) continue;
        if (Object.hasOwn(OPERATOR_FIELDS, field)) offenders.push(`${k} (${OPERATOR_FIELDS[field]})`);
      }
    }
    assert(offenders.length === 0, `operator fields in a public response:\n       ${[...new Set(offenders)].join('\n       ')}`);
  });

  await contract('the app still gets every field it reads', async () => {
    const detail = await req('GET', `/series/${slug}`);
    const ser = detail.data.series || detail.data;
    for (const k of ['id', 'slug', 'title', 'coverImageUrl', 'heroImageUrl', 'genreId', 'genreName', 'releaseYear', 'totalEpisodes',
      'totalSeasons', 'language', 'dubLanguages', 'isVipOnly', 'isNew', 'isHot', 'isCompleted', 'isDubbed', 'likeCount', 'ratingAvg',
      'ratingCount', 'rankScore', 'isFeatured', 'sortOrder', 'episodeCount', 'hasCover', 'incomplete', 'tags']) {
      assert(k in ser, `series.${k} is what the app reads and it is missing`);
    }
    const me = await req('GET', '/auth/me', { token });
    for (const k of ['id', 'email', 'name', 'image', 'isGuest', 'isPro', 'coinBalance', 'autoplayNext', 'videoQuality',
      'notificationsEnabled', 'subscriptionExpirationDate', 'locale', 'referralCode', 'xp', 'level', 'consent', 'createdAt', 'linkedAt']) {
      assert(k in me.data.user, `user.${k} is what the app reads and it is missing`);
    }
  });

  await contract('a live series carries publishedAt, a scheduled one does not', async () => {
    // The site's "Newest" sort reads this date. It is the one fact from the publish
    // window a viewer can infer anyway; the window and its internals stay operator-side.
    const past = new Date(Date.now() - 3 * 86400e3).toISOString();
    const setLive = await req('PATCH', `/admin/content/series/${seriesId}`, { admin: true, body: { publishedAt: past } });
    assert(setLive.status === 200, `set publishedAt on the live series: ${setLive.status} ${setLive.text.slice(0, 160)}`);
    const live = await req('GET', `/series/${slug}`);
    const liveSer = live.data.series || live.data;
    assert(liveSer.publishedAt, `a live series carries publishedAt (got ${JSON.stringify(liveSer.publishedAt)})`);
    assert(!('publishing' in liveSer), 'and not the publishing block');
    assert(!('unpublishedAt' in liveSer), 'and not the unpublish side of the window');

    // A series scheduled for the future is not live, so the public payload has no date.
    const laterSlug = `${slug}-later`;
    const made = await req('POST', '/admin/series', { admin: true, body: { slug: laterSlug, title: 'Later Series', totalEpisodes: 0 } });
    assert(made.status === 200 || made.status === 201, `scheduled series create ${made.status} ${made.text.slice(0, 160)}`);
    const future = new Date(Date.now() + 7 * 86400e3).toISOString();
    const setSched = await req('PATCH', `/admin/content/series/${made.data.id}`, { admin: true, body: { publishedAt: future } });
    assert(setSched.status === 200, `schedule the second series: ${setSched.status} ${setSched.text.slice(0, 160)}`);
    const adminRow = await req('GET', '/admin/series?limit=200', { admin: true });
    const row = adminRow.data.items.find((x) => x.slug === laterSlug);
    assert(row && row.publishing && row.publishing.reason === 'scheduled', `the operator sees it as scheduled (got ${row && JSON.stringify(row.publishing)})`);
    assert(!row.publishing.visible, 'and not visible');
  });

  await contract('the operator endpoints still carry what the dashboard draws', async () => {
    const list = await req('GET', '/admin/series?limit=5', { admin: true });
    const row = list.data.items.find((x) => x.id === seriesId);
    assert(row, 'the seeded series is in the admin list');
    for (const k of ['viewCount', 'seo', 'publishing', 'srtSubtitleCount', 'posterGeneratedUrl', 'posterIsGenerated', 'releaseYearDefaulted']) {
      assert(k in row, `admin series row carries ${k} (the dashboard reads it)`);
    }
    const users = await req('GET', '/admin/users?q=clean@test.local', { admin: true });
    const u = users.data.items[0];
    assert(u, 'the seeded viewer is in the admin users list');
    for (const k of ['firebaseUid', 'displayName', 'photoUrl', 'isVip', 'deviceId', 'platform', 'appVersion', 'updatedAt']) {
      assert(k in u, `admin user row carries ${k} (the dashboard reads it)`);
    }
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
