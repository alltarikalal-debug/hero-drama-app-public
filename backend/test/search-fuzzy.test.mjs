// B5 regression: GET /search answered 500 on any query that reached the
// fuzzy/pinyin pass. routes.js built that one SQL statement in a
// single-quoted string, so SQLite received the literal "${PLAYABLE_SQL}".
// The seeded dev catalogue has no episodes, so nothing is playable and the
// fuzzy candidate list stays empty - the broken line never runs and every
// query looks healthy. This test makes series playable first, the way a real
// catalogue is.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const BACKEND = path.join(__dirname, '..');
const ADMIN_TOKEN = 'test-admin-token-123';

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

const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'dramanow-search-'));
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
async function search(q) {
  const r = await fetch(`${API}/search?q=${encodeURIComponent(q)}`);
  const text = await r.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* keep null */ }
  return { status: r.status, json, text };
}

function makePlayable() {
  const db = new DatabaseSync(dbPath);
  const rows = db.prepare('SELECT id, title FROM series LIMIT 3').all();
  const ins = db.prepare('INSERT OR IGNORE INTO episodes (id, seriesId, episodeNumber, title, videoUrl) VALUES (?,?,?,?,?)');
  for (const r of rows) ins.run(`${r.id}-ep1`, r.id, 1, 'Ep 1', 'https://cdn.example.com/x.mp4');
  db.prepare("UPDATE series SET titleEn='Married to the CEO' WHERE id=?").run(rows[0].id);
  db.close();
  return rows[0].title;
}

try {
  await waitForHealth();
  const zhTitle = makePlayable();
  const droppedComma = zhTitle.replace('，', '');

  await testCase(1, 'a plain spelling answers 200 with the series', async () => {
    const r = await search('married');
    assert(r.status === 200, `status ${r.status}: ${r.text.slice(0, 120)}`);
    assert(Array.isArray(r.json?.data?.series) && r.json.data.series.length > 0, 'expected at least one series');
  });

  await testCase(2, 'a typo that reaches the fuzzy pass answers 200, not 500', async () => {
    const r = await search('maried');
    assert(r.status !== 500, `500 from the fuzzy pass: ${r.text.slice(0, 200)}`);
    assert(r.status === 200, `status ${r.status}`);
    assert(r.json?.data?.series?.length > 0, 'expected the fuzzy match to come back');
  });

  await testCase(3, 'a Chinese title with its comma dropped answers 200', async () => {
    const r = await search(droppedComma);
    assert(r.status !== 500, `500 from the fuzzy pass: ${r.text.slice(0, 200)}`);
    assert(r.status === 200, `status ${r.status}`);
  });

  await testCase(4, 'partial words on the way to a full one answer 200', async () => {
    for (const q of ['mari', 'mar', 'marr']) {
      const r = await search(q);
      assert(r.status !== 500, `500 for q=${q}`);
    }
  });

  await testCase(5, 'a typo that matches nothing answers 200 with total 0', async () => {
    const r = await search('zzzqx');
    assert(r.status === 200, `status ${r.status}: ${r.text.slice(0, 160)}`);
    assert(r.json?.data?.total === 0, `total ${r.json?.data?.total}`);
    assert((r.json?.data?.series || []).length === 0, 'expected no rows');
  });

  await testCase(6, 'a junk query of wildcards matches nothing and stays 200', async () => {
    for (const q of ['%', '_', '%%']) {
      const r = await search(q);
      assert(r.status === 200, `status ${r.status} for q=${q}`);
      assert(r.json?.data?.total === 0, `total ${r.json?.data?.total} for q=${q}`);
    }
  });

  await testCase(7, 'suggestions and paging keep their shape after the fuzzy pass', async () => {
    const r = await search('maried');
    assert(r.status === 200, `status ${r.status}`);
    assert(Array.isArray(r.json?.data?.suggestions), 'suggestions must be an array');
    assert(typeof r.json?.data?.hasMore === 'boolean', 'hasMore must be a boolean');
    assert(typeof r.json?.data?.total === 'number', 'total must be a number');
  });
} finally {
  child.kill();
  if (failed) { console.log(`\n${failed} failed:`); for (const f of failures) console.log(' - ' + f); }
  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
}
