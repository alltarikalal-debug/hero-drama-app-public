// C5 regression: the search candidate pool must stay bounded at catalogue
// scale. Before this, the fuzzy/pinyin pass hydrated every candidate it found
// and ranked them all, so on a catalogue the size of the 2,000-series launch
// target one broad query pulled the whole catalogue into JS and read it back
// row by row - the cap stopped capping exactly where it mattered.
//
// The fixture is 1,900 shared-phrase series, which keeps the light scan
// (SEARCH_LIGHT_CAP = 2,000) complete: that is the regime where the page the
// API returns must be exactly the page the unbounded algorithm returns. The
// last case adds 400 more series, past both caps, and checks the answer stays
// bounded and correct in the part of the catalogue the scan can still see.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);
const searchRank = require('../src/search_rank.js');
const BACKEND = path.join(__dirname, '..');
const ADMIN_TOKEN = 'test-admin-token-123';
const FIXTURES = 1900;

let passed = 0, failed = 0;
const failures = [];
function assert(cond, msg) { if (!cond) throw new Error(msg || 'assertion failed'); }
async function testCase(num, name, fn) {
  try { await fn(); passed++; console.log(`PASS ${num}. ${name}`); }
  catch (e) { failed++; failures.push(`${num}. ${name}: ${e.message}`); console.log(`FAIL ${num}. ${name} -- ${e.message}`); }
}
function freePort() {
  return new Promise((resolve, reject) => {
    const s = net.createServer();
    s.listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => resolve(p)); });
    s.on('error', reject);
  });
}

const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'dramanow-bound-'));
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

async function waitForHealth() {
  for (let i = 0; i < 100; i++) {
    try { const r = await fetch(`${BASE}/health`); if (r.ok) return; } catch { /* not up yet */ }
    await new Promise((r) => setTimeout(r, 100));
  }
  throw new Error('server did not become healthy: ' + serverLog);
}
async function search(qs) {
  const r = await fetch(`${API}/search?${qs}`);
  const text = await r.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* keep null */ }
  return { status: r.status, data: json?.data || {}, text };
}
const ids = (r) => (r.data.series || []).map((s) => s.id);

function insertFixtures(from, count) {
  const db = new DatabaseSync(dbPath);
  const g = db.prepare('SELECT id FROM genres LIMIT 1').get();
  const gid = g ? g.id : null;
  const now = new Date().toISOString();
  const insS = db.prepare('INSERT INTO series (id,slug,title,synopsis,tags,genreId,rankScore,sortOrder,viewCount,createdAt) VALUES (?,?,?,?,?,?,?,?,?,?)');
  const insE = db.prepare('INSERT INTO episodes (id,seriesId,episodeNumber,videoUrl,isFree) VALUES (?,?,?,?,?)');
  for (let i = from; i < from + count; i++) {
    const n = String(i).padStart(4, '0');
    insS.run(`b${n}`, `bs${n}`, `Bound Fixture ${n}`, `syn ${n}`, 'drama', gid, 5000 - i, i, 100 + (i % 97), now);
    insE.run(`be${n}`, `b${n}`, 1, 'https://cdn.example.com/x.mp4', 1);
  }
  db.close();
}

function seed() {
  insertFixtures(0, FIXTURES);
  const db = new DatabaseSync(dbPath);
  const g = db.prepare('SELECT id FROM genres LIMIT 1').get();
  const gid = g ? g.id : null;
  const now = new Date().toISOString();
  const insS = db.prepare('INSERT INTO series (id,slug,title,synopsis,tags,genreId,rankScore,sortOrder,viewCount,createdAt) VALUES (?,?,?,?,?,?,?,?,?,?)');
  const insE = db.prepare('INSERT INTO episodes (id,seriesId,episodeNumber,videoUrl,isFree) VALUES (?,?,?,?,?)');
  for (let i = 0; i < 20; i++) {
    const n = String(i).padStart(4, '0');
    insS.run(`c${n}`, `cs${n}`, `Cobalt Harbor ${n}`, 'syn', 'mystery', gid, 4000 - i, 9000 + i, 50 + i, now);
    insE.run(`ce${n}`, `c${n}`, 1, 'https://cdn.example.com/x.mp4', 1);
  }
  insS.run('zebra', 'zebra', 'Zebra Crossing', 'syn', 'misc', gid, 1, 9999, 5, now);
  insE.run('ze', 'zebra', 1, 'https://cdn.example.com/x.mp4', 1);
  db.close();
}
// Browse counts the playable catalogue, not every series row: the default seed
// adds a metadata-only library with no episodes, so a raw COUNT(*) over series
// overstates what /search?q= can page through.
const catalogueCount = () => {
  const db = new DatabaseSync(dbPath);
  const c = db.prepare(`SELECT COUNT(*) c FROM series WHERE EXISTS (SELECT 1 FROM episodes pe WHERE pe.seriesId = series.id AND ((pe.videoUrl IS NOT NULL AND TRIM(pe.videoUrl) <> '') OR EXISTS (SELECT 1 FROM episode_dubs pd WHERE pd.episodeId = pe.id AND pd.videoUrl IS NOT NULL AND TRIM(pd.videoUrl) <> '')))`).get().c;
  db.close();
  return c;
};

// The unbounded algorithm this patch must not change: every LIKE match, every
// pinyin/fuzzy candidate, all hydrated, ranked in JS. The fixture is fully
// playable, so no PLAYABLE_SQL filter is needed here.
function reference(q, sort = 'relevance') {
  const needle = searchRank.normalizeText(q);
  const pq = searchRank.pinyinQueryOf(q);
  const budget = searchRank.fuzzyBudget(needle);
  const db = new DatabaseSync(dbPath);
  const rows = db.prepare('SELECT id, title, titleAr, titleEn, titleZh, tags, synopsis, synopsisAr, synopsisZh, viewCount, ratingAvg, ratingCount, createdAt FROM series').all();
  db.close();
  const lower = q.toLowerCase();
  const fields = ['title', 'titleAr', 'titleEn', 'titleZh', 'synopsis', 'synopsisAr', 'synopsisZh', 'tags'];
  const hit = (s) => fields.some((f) => String(s[f] || '').toLowerCase().includes(lower));
  const inPool = new Set();
  const pool = [];
  for (const s of rows) if (hit(s)) { inPool.add(s.id); pool.push(s); }
  if (needle && (pq || budget > 0)) {
    for (const s of rows) {
      if (inPool.has(s.id)) continue;
      if (searchRank.pinyinHit(s, pq) || searchRank.fuzzyTitleHit(s, needle, budget)) { inPool.add(s.id); pool.push(s); }
    }
  }
  const num = (v) => (typeof v === 'number' && isFinite(v) ? v : 0);
  const tierOf = (s) => searchRank.tierOf(s, needle, pq);
  const matched = pool.filter((s) => tierOf(s) >= 0);
  matched.sort((a, b) => {
    if (sort === 'newest') return String(b.createdAt || '').localeCompare(String(a.createdAt || ''));
    if (sort === 'rating') return (num(b.ratingAvg) - num(a.ratingAvg)) || (num(b.ratingCount) - num(a.ratingCount));
    if (sort === 'views') return num(b.viewCount) - num(a.viewCount);
    return searchRank.compareRelevance(tierOf(a), tierOf(b), a, b);
  });
  return { ids: matched.map((s) => s.id), total: matched.length };
}

try {
  await waitForHealth();
  seed();
  const catalogue = catalogueCount();

  await testCase(1, 'a query matching the whole catalogue answers 200, one page, a floor total, capped', async () => {
    const r = await search('q=bound%20fixture&limit=40');
    assert(r.status === 200, `status ${r.status}: ${r.text.slice(0, 160)}`);
    assert(r.data.series.length === 40, `expected 40 rows, got ${r.data.series.length}`);
    assert(r.data.total >= FIXTURES, `total ${r.data.total} must be at least the ${FIXTURES} real matches`);
    assert(r.data.candidatesCapped === true, 'a capped candidate set must say so');
  });

  await testCase(2, 'both pages are exactly the pages the unbounded algorithm returns', async () => {
    const ref = reference('bound fixture');
    const p1 = await search('q=bound%20fixture&limit=40');
    assert(ids(p1).join(',') === ref.ids.slice(0, 40).join(','), 'page 1 ids/order differ from the unbounded algorithm');
    const p2 = await search('q=bound%20fixture&limit=40&offset=40');
    assert(ids(p2).join(',') === ref.ids.slice(40, 80).join(','), 'page 2 ids/order differ from the unbounded algorithm');
  });

  await testCase(3, 'a query only the fuzzy pass can answer reports the real match count', async () => {
    const ref = reference('bound fixturee');
    const r = await search('q=bound%20fixturee&limit=40');
    assert(r.status === 200, `status ${r.status}`);
    assert(r.data.total >= FIXTURES, `total ${r.data.total} must be at least ${FIXTURES}`);
    assert(r.data.candidatesCapped === true, 'fuzzy-only capped set must say so');
    assert(ids(r).join(',') === ref.ids.slice(0, 40).join(','), 'top 40 differ from the unbounded algorithm');
  });

  await testCase(4, 'sorted broad pages match the unbounded algorithm', async () => {
    for (const sort of ['views', 'newest', 'rating']) {
      const ref = reference('bound fixture', sort);
      const r = await search(`q=bound%20fixture&limit=40&sort=${sort}`);
      assert(ids(r).join(',') === ref.ids.slice(0, 40).join(','), `top 40 differ for sort=${sort}`);
    }
  });

  await testCase(5, 'a narrow query is exact and not flagged', async () => {
    const r = await search('q=Zebra%20Crossing');
    assert(r.status === 200, `status ${r.status}`);
    assert(r.data.total === 1, `expected total 1, got ${r.data.total}`);
    assert(r.data.candidatesCapped === false, 'a complete scan must not flag a single exact match as capped');
    assert(ids(r).join(',') === 'zebra', `expected the zebra series, got ${ids(r).join(',')}`);
  });

  await testCase(6, 'an empty query still browses the whole catalogue', async () => {
    const r = await search('q=&limit=40');
    assert(r.status === 200, `status ${r.status}`);
    assert(r.data.total === catalogue, `browse total ${r.data.total} must equal the catalogue ${catalogue}`);
    assert(r.data.hasMore === true, 'first browse page should have more');
    const tail = await search(`q=&limit=40&offset=${catalogue - 40}`);
    assert(tail.data.series.length === 40, `tail page returned ${tail.data.series.length} rows`);
    assert(tail.data.hasMore === false, 'tail page must not claim more rows');
  });

  await testCase(7, 'paging past the served pool ends cleanly', async () => {
    const r = await search('q=bound%20fixture&limit=40&offset=600');
    assert(r.status === 200, `status ${r.status}`);
    assert(r.data.series.length === 0, `expected an empty page, got ${r.data.series.length} rows`);
    assert(r.data.hasMore === false, 'past the served pool there is nothing more to promise');
  });

  await testCase(8, 'past the scan cap the answer stays bounded, unique and honest', async () => {
    insertFixtures(FIXTURES, 400);
    const r = await search('q=bound%20fixture&limit=40');
    assert(r.status === 200, `status ${r.status}`);
    assert(r.data.series.length === 40, `expected 40 rows, got ${r.data.series.length}`);
    assert(new Set(ids(r)).size === 40, 'the page must not repeat a series');
    assert(r.data.total >= FIXTURES, `total ${r.data.total} must still be at least ${FIXTURES}`);
    assert(r.data.candidatesCapped === true, 'a catalogue past the scan cap must report capped');
    const narrow = await search('q=Zebra%20Crossing');
    assert(narrow.data.total === 1 && ids(narrow).join(',') === 'zebra', 'a narrow query must still be exact past the scan cap');
  });
} finally {
  child.kill();
  if (failed) { console.log(`\n${failed} failed:`); for (const f of failures) console.log(' - ' + f); }
  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
}
