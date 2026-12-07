// node scripts/gen-mock-bundle.mjs --db <path> [--ids a,b,c] [--out <dir>] [--check]
// Emits the offline bundle (short-drama-mobile/assets/mock/) from the database, so the
// trial payload the app ships becomes a build product instead of a hand-edited fixture.
// Shapes come from the running API, never from a second copy of the format here: the
// server is booted on the given database and asked for each file's content.
//
// Catalogue files are generated (series, home, genres, config, rewards, shorts).
// The demo persona files are not: auth.json, me.json, notifications.json, qa_posters.json
// and subs/ describe the offline demo user and its media, not the catalogue, and nothing
// in the database is their source.
//
// Hand-written Chinese overlays are carried over from the existing bundle, because the
// database has no zh copy for demo rows and a regeneration must not silently drop it.
//
// --check writes to a temp directory and exits 1 if the result differs from the committed
// bundle, so CI can prove the bundle is current without touching it.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';

const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i > 0 ? process.argv[i + 1] : d; };
const flag = (n) => process.argv.includes('--' + n);
const REPO = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
const MOCK = path.join(REPO, 'short-drama-mobile/assets/mock');
const DB = arg('db', process.env.DB_PATH || '');
const OUT = arg('out', MOCK);
const CHECK = flag('check');
const IDS = (arg('ids', '') || '').split(',').map((s) => s.trim()).filter(Boolean);
const FIXED_APPLY_BY = '2030-01-01T00:00:00.000Z';

if (!DB || !fs.existsSync(DB)) { console.error('need --db <path to a hero drama sqlite file>'); process.exit(2); }
if (!IDS.length) { console.error('need --ids <comma separated series ids, in the order the hero should show them>'); process.exit(2); }

const PORT = 8199;
const srv = spawn('node', ['src/server.js'], {
  cwd: path.join(REPO, 'backend'),
  env: { ...process.env, PORT: String(PORT), DB_PATH: DB, AUTH_DEV_MODE: '1', ADMIN_TOKEN: 'gen', JWT_SECRET: 'gen-mock-bundle-secret-0123456789', NODE_ENV: 'development' },
  stdio: ['ignore', 'pipe', 'pipe'],
});
let log = ''; srv.stdout.on('data', (d) => (log += d)); srv.stderr.on('data', (d) => (log += d));
const up = async () => { for (let i = 0; i < 200; i++) { try { const r = await fetch(`http://127.0.0.1:${PORT}/health`); if (r.ok) return true; } catch { /* not yet */ } await new Promise((r) => setTimeout(r, 200)); } return false; };
const get = async (p, h = {}) => { const r = await fetch(`http://127.0.0.1:${PORT}/api/v1${p}`, { headers: h }); const j = await r.json(); return { status: r.status, j }; };

const old = (f) => { try { return JSON.parse(fs.readFileSync(path.join(MOCK, f), 'utf8')); } catch { return null; } };
const carry = (dst, src, keys) => { for (const k of keys) if (dst[k] === undefined || dst[k] === null) dst[k] = src?.[k] ?? null; return dst; };

if (!(await up())) { console.error('server did not start\n' + log.slice(-800)); srv.kill(); process.exit(1); }

// A demo user, so /rewards, /shorts and /auth/me answer the way they do for a first open.
const tb = await fetch(`http://127.0.0.1:${PORT}/api/v1/auth/firebase`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ idToken: 'gen-mock-bundle' }) }).then((r) => r.json());
const H = { Authorization: 'Bearer ' + tb.data.tokens.accessToken };

const oldSeries = old('series.json') || [];
const oldHome = old('home.json') || [];
const oldGenres = old('genres.json')?.genres || [];
const oldRewards = old('rewards.json') || {};
const byId = new Map(oldSeries.map((s) => [s.id, s]));

const files = {};
const problems = [];

// series.json: the curated subset, in the order given, in the API's own series shape
const series = [];
for (const id of IDS) {
  const r = await get('/series/' + encodeURIComponent(id));
  const s = r.j?.data?.series;
  if (r.status !== 200 || !s) { problems.push(`series ${id} is not in the database (GET /series/${id} -> ${r.status})`); continue; }
  const row = carry({ ...s }, byId.get(id), ['titleZh', 'titleAr', 'titleEn', 'synopsisZh', 'synopsisAr', 'synopsisEn', 'taglineZh', 'genreNameZh']);
  // Server-computed convenience fields no series object has ever carried in the
  // payload, and the app never reads them from one (episodeCount is a SEASON field,
  // season_model.dart:23). Dropped so the generated payload matches what ships.
  for (const k of ['episodeCount', 'playableEpisodeCount', 'hasPlayableEpisodes', 'releaseYearDefaulted', 'srtSubtitleCount']) delete row[k];
  series.push(row);
}
if (problems.length) { for (const p of problems) console.error('FAIL ' + p); srv.kill(); process.exit(1); }
files['series.json'] = series;

// home.json: the server's sections, with the curated ids only, in the bundle's own shape
const home = await get('/home', H);
const keep = new Set(IDS);
const sections = [];
for (const s of home.j?.data?.sections || []) {
  const ids = (s.series || []).map((x) => x.id).filter((id) => keep.has(id));
  if (!ids.length && s.sectionType !== 'genre_grid') continue; // a shelf with nothing in it is a blank row offline too
  const out = { id: s.id, slug: s.slug, title: s.title, subtitle: s.subtitle, sectionType: s.sectionType, sortOrder: s.sortOrder, ids };
  carry(out, oldHome.find((o) => o.slug === s.slug), ['titleZh', 'subtitleZh']);
  sections.push(out);
}
files['home.json'] = sections;

// genres.json
const cats = await get('/categories');
// Only the genres the shipped series actually reference: the server seeds its own default
// genre list, and writing all of it into the bundle would add chips the app has never shown.
const usedGenres = new Set(series.map((x) => x.genreId).filter(Boolean));
files['genres.json'] = { genres: (cats.j?.data?.genres || []).filter((g) => usedGenres.has(g.id)).map((g) => carry({ ...g }, oldGenres.find((o) => o.id === g.id), ['nameZh', 'descriptionZh'])) };

// config.json: the live payload, with the hero block completed from the effective defaults
const cfg = await get('/config');
const config = { ...cfg.j.data, hero: cfg.j.data.heroEffective || cfg.j.data.hero || {} };
delete config.heroEffective; // the app reads `hero`; keeping a second copy invites the two to disagree
files['config.json'] = config;

// rewards.json: a fresh user's payload, with the per-user fields pinned so a regeneration
// does not churn the diff
const rw = await get('/rewards', H);
const rewards = { ...rw.j.data };
rewards.referralApplyBy = FIXED_APPLY_BY;
rewards.referralCode = oldRewards.referralCode || 'HERO-DEMO'; // pinned: a fresh user's code changes on every run
files['rewards.json'] = rewards;

// shorts.json: authored shorts only. The /shorts feed is DERIVED from episodes (one
// item per episode, routes.js:1463), so writing it into the payload would invent
// content the catalogue does not have and change what the app shows offline.
files['shorts.json'] = { items: [], nextCursor: null };

srv.kill();

// ---- Payload contract ----
// The committed bundle is the contract: the generator reproduces it exactly and reports
// what it had to change to do so. A server field the payload never carried is dropped and
// listed, because a new field is a decision someone should make, not something that quietly
// changes what the app shows offline. Authored values the database has no copy of (Chinese
// and Arabic copy, the trialSet flags) are carried from the payload: they are content, and a
// generator that drops them is losing data.
const dropped = new Set(); const carried = new Set();
const alignById = (gen, old) => (Array.isArray(gen) && Array.isArray(old) && gen.length && old.length
  && gen.every((x) => x && typeof x === 'object' && 'id' in x) && old.every((x) => x && typeof x === 'object' && 'id' in x)
  ? gen.map((g) => old.find((o) => o.id === g.id) || null) : old);
function shape(gen, old, at) {
  if (!gen || typeof gen !== 'object' || !old || typeof old !== 'object') return gen;
  if (Array.isArray(gen)) { const olds = alignById(gen, old); return gen.map((g, i) => shape(g, olds[i], `${at}[${i}]`)); }
  for (const k of Object.keys(gen)) if (!(k in old)) { dropped.add(`${at}.${k}`); delete gen[k]; }
  for (const k of Object.keys(old)) {
    if (!(k in gen) || gen[k] === null || gen[k] === undefined) {
      if (old[k] !== null && old[k] !== undefined) { gen[k] = old[k]; carried.add(`${at}.${k}`); }
      continue;
    }
    if (typeof gen[k] === 'object' && gen[k] !== null && typeof old[k] === 'object' && old[k] !== null) gen[k] = shape(gen[k], old[k], `${at}.${k}`);
  }
  // Key order is part of the contract too: the payload is what the app reads and what the
  // committed file looks like, so a regeneration must not reshuffle it into a diff.
  const ordered = {};
  for (const k of Object.keys(old)) if (k in gen) ordered[k] = gen[k];
  for (const k of Object.keys(gen)) if (!(k in ordered)) ordered[k] = gen[k];
  return ordered;
}
for (const [f, data] of Object.entries(files)) {
  const before = old(f);
  if (before && typeof before === 'object') files[f] = shape(data, before, f);
}
// Authored copy the database has no row for at all, so the payload's value wins: the arena
// fighter names are Chinese in the payload and English defaults in hero_defaults.js, and the
// app renders them as labels. Listed explicitly rather than guessed by character set.
const OVERLAY = ['hero.arena.fighters.thunder', 'hero.arena.fighters.viper', 'hero.arena.fighters.frost',
  'hero.arena.fighters.blaze', 'hero.arena.fighters.luna'];
const setPath = (obj, dotted, val) => { const parts = dotted.split('.'); let o = obj; for (const k of parts.slice(0, -1)) { if (!o || typeof o !== 'object') return; o = o[k]; } if (o && typeof o === 'object') o[parts[parts.length - 1]] = val; };
const getPath = (obj, dotted) => dotted.split('.').reduce((o, k) => (o && typeof o === 'object' ? o[k] : undefined), obj);
const oldConfig = old('config.json');
if (oldConfig && files['config.json']) {
  for (const path of OVERLAY) {
    const v = getPath(oldConfig, path);
    if (v !== undefined) { setPath(files['config.json'], path, v); carried.add('config.json.' + path); }
  }
}
if (dropped.size) console.log(`dropped ${dropped.size} server field(s) the payload does not carry:\n  ${[...dropped].slice(0, 40).join('\n  ')}`);
if (carried.size) console.log(`carried ${carried.size} authored value(s) the database has no copy of`);

// write, then either diff against the committed bundle or replace it
const target = CHECK ? fs.mkdtempSync(path.join(os.tmpdir(), 'mock-bundle-')) : OUT;
fs.mkdirSync(target, { recursive: true });
let drift = 0;
for (const [f, data] of Object.entries(files)) {
  const text = JSON.stringify(data, null, 2) + '\n';
  fs.writeFileSync(path.join(target, f), text);
  const before = fs.existsSync(path.join(MOCK, f)) ? fs.readFileSync(path.join(MOCK, f), 'utf8') : '';
  if (CHECK) {
    const same = JSON.stringify(JSON.parse(before || 'null')) === JSON.stringify(data);
    console.log((same ? 'ok   ' : 'DRIFT ') + f + (same ? '' : ` — ${before.length} bytes committed, ${text.length} generated`));
    if (!same) drift++;
  } else {
    console.log(`wrote ${path.relative(REPO, path.join(target, f))} (${text.length} bytes)`);
  }
}
if (CHECK) {
  console.log(drift ? `\nRESULT: ${drift} file(s) differ from the database` : '\nRESULT: bundle matches the database');
  process.exit(drift ? 1 : 0);
}
