#!/usr/bin/env node
/**
 * Seeds a running HERO DRAMA server with the real catalogue
 * (data/library.json — 1,000 series imported from the owner's master library).
 *
 *   node scripts/seed-catalogue.mjs --url http://127.0.0.1:8787 --token <ADMIN_TOKEN>
 *   node scripts/seed-catalogue.mjs --url https://xxx.workers.dev --token ... --episodes 10 --episodes-series 20
 *
 * It talks to the public admin API (X-Admin-Token), so it works against a local
 * `wrangler dev`, a deployed Worker, or the Node build — same endpoints.
 * Re-running is safe: series that already exist are skipped.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.dirname(path.dirname(fileURLToPath(import.meta.url)));

function arg(name, dflt) {
  const i = process.argv.indexOf('--' + name);
  return i > -1 && process.argv[i + 1] ? process.argv[i + 1] : dflt;
}

const BASE = (arg('url', process.env.API_URL || 'http://127.0.0.1:8787')).replace(/\/$/, '');
const TOKEN = arg('token', process.env.ADMIN_TOKEN || '');
const LIMIT = parseInt(arg('limit', '1000'), 10);
const EPISODES = parseInt(arg('episodes', '0'), 10); // episodes per series (0 = catalogue only)
const EPISODE_SERIES = parseInt(arg('episodes-series', '10'), 10); // how many series get episodes
const SAMPLE_VIDEO = arg('video', process.env.SAMPLE_VIDEO_URL || 'https://storage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4');
const FILE = arg('file', path.join(root, 'data', 'library.json'));

if (!TOKEN) {
  console.error('Missing --token (or ADMIN_TOKEN env). Get it from the server operator.');
  process.exit(1);
}

const headers = { 'Content-Type': 'application/json', 'X-Admin-Token': TOKEN };
const api = (p) => `${BASE}/api/v1${p}`;

async function call(method, p, body, attempt = 1) {
  const res = await fetch(api(p), { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* non-JSON */ }
  // The server rate-limits the public API (600 requests / 10 min per IP).
  // Honour Retry-After instead of hammering it.
  if (res.status === 429 && attempt <= 6) {
    const wait = Math.min(60, parseInt(res.headers.get('retry-after') || '5', 10) + 1);
    await new Promise((r) => setTimeout(r, wait * 1000));
    return call(method, p, body, attempt + 1);
  }
  return { status: res.status, json, text };
}

function slugify(title, n) {
  const a = String(title || '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 40);
  return (a ? a + '-' : '') + n;
}

// Same heuristic the Node seed used, so genre rails look the same.
function guessGenre(t) {
  if (t.section === 'kids') return 'genre-kids';
  const x = (t.title + ' ' + (t.synopsis || '')).toLowerCase();
  if (/总裁|霸总|首富|千金|豪门|少爷/.test(x)) return 'genre-ceo';
  if (/复仇|重生|逆袭|离婚|恨|报复|打脸/.test(x)) return 'genre-revenge';
  if (/狼|兽|魔|龙|妖|仙|神|帝|王妃|穿越|修/.test(x)) return 'genre-fantasy';
  if (/谜|案|探|杀|凶|悬/.test(x)) return 'genre-suspense';
  if (/ceo|billionaire|tycoon|president|boss/.test(x)) return 'genre-ceo';
  if (/love|marry|wife|husband|romance|heart/.test(x)) return 'genre-romance';
  return 'genre-romance';
}

const lib = JSON.parse(fs.readFileSync(FILE, 'utf8')).slice(0, LIMIT);
console.log(`Seeding ${lib.length} series into ${BASE}`);

const existing = await call('GET', '/admin/series');
if (existing.status !== 200) {
  console.error(`Admin API not reachable (HTTP ${existing.status}): ${existing.text.slice(0, 200)}`);
  process.exit(1);
}
const haveIds = new Set((existing.json.data.items || []).map((s) => s.id));

let created = 0, skipped = 0, failed = 0;
const errors = [];
const bodies = [];

for (let i = 0; i < lib.length; i++) {
  const t = lib[i];
  const id = 'series-lib-' + (i + 1);
  if (haveIds.has(id)) { skipped++; continue; }
  const total = t.episodes || 0;
  bodies.push({
    id,
    slug: slugify(t.title, i + 1),
    title: t.title,
    synopsis: t.synopsis || (total ? `${total} episodes` : ''),
    tagline: t.platform || '',
    gradientStart: '#1b1e26',
    gradientEnd: '#E63A6E',
    genreId: guessGenre(t),
    releaseYear: 2025,
    totalEpisodes: total,
    totalSeasons: 1,
    language: 'zh',
    tags: [t.platform, t.section].filter(Boolean),
    isCompleted: true,
    isNew: i < 12,
    isHot: i < 8,
    isFeatured: i < 5,
    rankScore: Math.max(0, 100 - i),
    sortOrder: i + 1,
  });
}

// Preferred path: one bulk request per 200 series (idempotent per id).
for (let i = 0; i < bodies.length; i += 200) {
  const chunk = bodies.slice(i, i + 200);
  const r = await call('POST', '/admin/import/series', { items: chunk });
  if (r.status === 200 && r.json && r.json.data) {
    created += r.json.data.created || 0;
    failed += r.json.data.failed || 0;
    if (r.json.data.errors && r.json.data.errors.length) errors.push(...r.json.data.errors.slice(0, 3));
  } else if (r.status === 404 || r.status === 400) {
    // Older server without the bulk endpoint: fall back to one POST per series.
    for (const b of chunk) {
      const one = await call('POST', '/admin/series', b);
      if (one.status === 201) created++; else { failed++; if (errors.length < 5) errors.push(`${b.id}: HTTP ${one.status} ${one.text.slice(0, 140)}`); }
    }
  } else {
    failed += chunk.length;
    errors.push(`batch ${i / 200 + 1}: HTTP ${r.status} ${r.text.slice(0, 140)}`);
  }
  console.log(`  imported ${Math.min(i + 200, bodies.length)}/${bodies.length} (created ${created})`);
}

// Episodes for the first N series, so playback/captions have something to serve.
if (EPISODES > 0) {
  const targets = bodies.slice(0, EPISODE_SERIES);
  for (const b of targets) {
    const n = Math.min(EPISODES, b.totalEpisodes || EPISODES);
    for (let ep = 1; ep <= n; ep++) {
      const er = await call('POST', '/admin/episodes', {
        id: `${b.id}-ep${ep}`,
        seriesId: b.id,
        seasonNumber: 1,
        episodeNumber: ep,
        title: `Episode ${ep}`,
        description: b.title,
        videoUrl: SAMPLE_VIDEO,
        durationSeconds: 600,
        isFree: ep === 1,
        coinCost: 0,
        publishedAt: new Date().toISOString(),
      });
      if (er.status !== 201 && errors.length < 8) errors.push(`${b.id}-ep${ep}: HTTP ${er.status} ${er.text.slice(0, 120)}`);
    }
  }
}

const after = await call('GET', '/admin/stats');
console.log(`\nDone. created=${created} skipped=${skipped} failed=${failed}`);
if (errors.length) { console.log('First errors:'); errors.forEach((e) => console.log('  - ' + e)); }
if (after.status === 200) console.log(`Server now reports series=${after.json.data.series} episodes=${after.json.data.episodes} users=${after.json.data.users}`);
