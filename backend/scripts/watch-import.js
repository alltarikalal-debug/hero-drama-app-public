'use strict';
/**
 * Bucket watcher: turns series/<slug>/ uploads into a real series, with no
 * manual step.
 *
 * What it does, in one bounded pass:
 *   - lists episode-videos/ and groups the keys by the slug in the path
 *     (episode-videos/series/<slug>/<NNN>-name.mp4)
 *   - ignores every slug it has already imported, and refuses to touch a series
 *     it did not create itself (an existing slug is reported, never modified)
 *   - validates every file before a row points at it: the object is downloaded
 *     and ffprobe must report a video stream with a positive duration, so a
 *     truncated upload is refused and reported instead of being imported dead
 *   - creates the series, its episodes (number from the filename prefix), its
 *     subtitles from uploads/series/<slug>/ and its cover from
 *     series-covers/<slug>/ when they exist; a series missing either is still
 *     imported and reported as incomplete
 *
 * Cadence: one pass per invocation. The systemd timer decides how often. With
 * --watch it loops internally instead, bounded by --max-minutes and stopped
 * early after --quiet-runs passes that found nothing new.
 *
 * Usage:
 *   node watch-import.js --once [--dry-run]
 *   node watch-import.js --watch --max-minutes 8 --quiet-runs 3 --interval 120
 */
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawnSync } = require('child_process');
const { all, get, run } = require('/opt/herodrama/current/backend/src/db');
const captions = require('/opt/herodrama/current/backend/src/captions');
const storageModule = require('/opt/herodrama/current/backend/src/features/media/storage.js');
// The dashboard's Import button writes a row; this script is the only thing that
// runs it (scripts/import-queue.cjs). Required by its own directory so the same
// file works in a checkout and in the deployed release.
const { drainImportQueue } = require(path.join(__dirname, 'import-queue.cjs'));

const STATE_FILE = '/opt/herodrama/import-state.json';
const REPORT_FILE = '/opt/herodrama/import-report.jsonl';
const PROGRESS_FILE = '/opt/herodrama/import-progress.log';
const PUBLIC_URL = String(process.env.R2_PUBLIC_URL || '').replace(/\/+$/, '');
const FFPROBE = '/opt/herodrama/bin/ffprobe';
const MIN_SECONDS = 5;         // shorter than this is a truncated or broken file
const MAX_NEW_PER_PASS = 2;    // never build more than two series in one pass

const arg = (name, dflt) => { const i = process.argv.indexOf(name); return i > 0 ? process.argv[i + 1] : dflt; };
const has = (name) => process.argv.includes(name);
const DRY = has('--dry-run');
const WATCH = has('--watch');
const MAX_MINUTES = Number(arg('--max-minutes', 8));
const QUIET_RUNS = Number(arg('--quiet-runs', 3));
const INTERVAL_S = Number(arg('--interval', 120));
let SLUG_ONLY = arg('--slug', null);   // prove or repair one slug without touching the rest

// The catalogue is not built from whatever a bucket happens to contain. Only a
// slug named here may create a new series; anything else is refused and logged.
// Empty means nothing new is created, which is the safe default.
let IMPORT_ONLY = String(arg('--only', process.env.IMPORT_ONLY || '') || '')
  .split(',').map((x) => x.trim()).filter(Boolean);
// Top-up of an existing series. Bounded per pass so the guard's hard timeout is
// never the thing that decides where a pass stops.
const TOPUP_MAX_PROBES = Number(arg('--topup-max-probes', 120));
const TOPUP_MAX_SECONDS = Number(arg('--topup-max-seconds', 420));
const TOPUP_STATE = '/opt/herodrama/topup-state.json';

function log(msg) { const line = new Date().toISOString() + ' ' + msg; console.log(line); }
/** One timestamped line per step, appended as it happens. A pass that hangs
 *  leaves the last step it reached here instead of nothing at all. */
let STEP = 'starting';
function step(msg) {
  STEP = msg;
  const line = new Date().toISOString() + ' ' + msg;
  try { fs.appendFileSync(PROGRESS_FILE, line + '\n'); } catch { /* best effort */ }
  console.log(line);
}
function state() { try { return JSON.parse(fs.readFileSync(STATE_FILE, 'utf8')); } catch { return { created: {} }; } }
function saveState(s) { fs.writeFileSync(STATE_FILE, JSON.stringify(s, null, 2)); }
function report(entry) { fs.appendFileSync(REPORT_FILE, JSON.stringify({ at: new Date().toISOString(), ...entry }) + '\n'); }

function titleFromSlug(slug) {
  return slug.replace(/[-_]+/g, ' ').replace(/\s+/g, ' ').trim().replace(/\b([a-z])/g, (m) => m.toUpperCase());
}

const SERIES_SEG = /(?:^|\/)series\/([^/]+)\//;
const COVER_SEG = /^series-covers\/([^/]+)\//;
// 001-name.mp4 and ep001-name.mp4 are both episode 1: Muse has used both.
const EP_PREFIX = /^(?:ep)?(\d{1,4})[._\- ]/i;
const VIDEO_EXT = /\.(mp4|m4v|mov|webm)$/i;
const CAP_EXT = /\.(vtt|srt)$/i;
const IMG_EXT = /\.(jpg|jpeg|png|webp)$/i;
// Where Muse puts a series. episode-videos/series/<slug>/ is the shape
// everything else uses; series/<slug>/ is the newer one, and it is also where
// his captions sit next to the videos. Both are read; neither is assumed.
const ROOT_PRIMARY = 'episode-videos/series';
const ROOT_ALT = 'series';

function episodeNumber(name) {
  const m = EP_PREFIX.exec(name);
  return m ? parseInt(m[1], 10) : null;
}
/** The language a caption file declares: the token after the episode number.
 *  001-ar-x.vtt and ep001-ar-x.vtt both give 'ar'. Nothing is invented - a file
 *  with no language token is 'und', never English by default. */
function langFromName(name) {
  const stem = name.replace(/\.[a-z0-9]+$/i, '');
  const m = /^(?:ep)?\d{1,4}[._\- ]+([A-Za-z]{2,8})(?:[._\- ]|$)/i.exec(stem);
  return m ? m[1].toLowerCase() : "und";
}
/** Can this pass record what it builds? A pass that imports 30 episodes and
 *  then finds the state file unwritable has done damage it cannot describe. */
function writable(file) {
  try { fs.accessSync(file, fs.constants.W_OK); return true; }
  catch { try { fs.accessSync(path.dirname(file), fs.constants.W_OK); return !fs.existsSync(file); } catch { return false; } }
}

async function listAll(store, prefix) {
  const out = [];
  let token = null;
  do {
    const page = await store.listObjects({ prefix, maxKeys: 1000, token });
    for (const it of page.items || []) out.push(it);
    token = page.nextToken || null;
  } while (token);
  return out;
}

/** A cover must be a readable image with at least 600px on its short side.
 *  Shape is not quality: a landscape key art with the title composed into it is
 *  a better cover than a portrait snapshot, and nothing here can tell the two
 *  apart. Quality is a human decision elsewhere; this only stops a thumbnail or
 *  a corrupt file from becoming a cover. */
const COVER_MIN_SHORT = 600;
async function probeImage(key) {
  const tmp = path.join(os.tmpdir(), 'cover-' + Date.now() + '-' + Math.random().toString(16).slice(2));
  try {
    const res = await fetch(PUBLIC_URL + '/' + key, { signal: AbortSignal.timeout(60000) });
    if (!res.ok) return { ok: false, reason: 'fetch HTTP ' + res.status };
    const buf = Buffer.from(await res.arrayBuffer());
    if (buf.length < 5000) return { ok: false, reason: 'image is only ' + buf.length + ' bytes' };
    fs.writeFileSync(tmp, buf);
    const p = spawnSync(FFPROBE, ['-v', 'error', '-show_entries', 'stream=width,height', '-of', 'json', tmp], { encoding: 'utf8' });
    if (p.status !== 0) return { ok: false, reason: 'not a readable image: ' + (p.stderr || '').trim().slice(0, 120) };
    const st = (JSON.parse(p.stdout || '{}').streams || [])[0] || {};
    const w = Number(st.width || 0), h = Number(st.height || 0);
    if (!w || !h) return { ok: false, reason: 'image has no readable dimensions' };
    if (Math.min(w, h) < COVER_MIN_SHORT) return { ok: false, reason: 'too small (' + w + 'x' + h + ', need ' + COVER_MIN_SHORT + 'px on the short side)' };
    return { ok: true, width: w, height: h };
  } catch (e) {
    return { ok: false, reason: 'cannot read the cover: ' + String(e && e.message).slice(0, 120) };
  } finally {
    try { fs.unlinkSync(tmp); } catch { /* already gone */ }
  }
}

/** Download and ffprobe. Returns {ok, seconds, codec} or {ok:false, reason}. */
async function probe(key) {
  const tmp = path.join(os.tmpdir(), 'watch-' + Date.now() + '-' + Math.random().toString(16).slice(2) + '.mp4');
  try {
    const res = await fetch(PUBLIC_URL + '/' + key, { signal: AbortSignal.timeout(180000) });
    if (!res.ok) return { ok: false, reason: 'fetch HTTP ' + res.status };
    const buf = Buffer.from(await res.arrayBuffer());
    if (buf.length < 10000) return { ok: false, reason: 'file is only ' + buf.length + ' bytes' };
    fs.writeFileSync(tmp, buf);
    const p = spawnSync(FFPROBE, ['-v', 'error', '-show_entries', 'format=duration:stream=codec_type,codec_name', '-of', 'json', tmp], { encoding: 'utf8' });
    if (p.status !== 0) return { ok: false, reason: 'ffprobe failed: ' + (p.stderr || '').trim().slice(0, 160) };
    const j = JSON.parse(p.stdout || '{}');
    const streams = j.streams || [];
    const video = streams.find((s) => s.codec_type === 'video');
    const secs = parseFloat((j.format || {}).duration || '0');
    if (!video) return { ok: false, reason: 'no video stream' };
    if (!(secs >= MIN_SECONDS)) return { ok: false, reason: 'duration ' + secs + 's is under the ' + MIN_SECONDS + 's floor' };
    return { ok: true, seconds: secs, codec: video.codec_name };
  } catch (e) {
    return { ok: false, reason: 'cannot read the object: ' + String(e && e.message).slice(0, 160) };
  } finally {
    try { fs.unlinkSync(tmp); } catch { /* already gone */ }
  }
}

/** Top-up bookkeeping: one record per slug, rewritten as the work happens, so a
 *  pass killed mid-series leaves that series marked in-progress with the count
 *  it reached, instead of leaving nothing behind at all. */
function loadTopup() {
  try {
    const t = JSON.parse(fs.readFileSync(TOPUP_STATE, 'utf8'));
    if (!t || typeof t !== 'object') return { series: {} };
    t.series = t.series || {};
    return t;
  } catch { return { series: {} }; }
}
function saveTopup(t) {
  t.updatedAt = new Date().toISOString();
  try { fs.writeFileSync(TOPUP_STATE, JSON.stringify(t, null, 2)); } catch { /* the progress log still has every step */ }
}

/** The free window a series already has: the run of episodes from 1 upwards
 *  that are free. A topped-up episode follows its own series, so no paid
 *  episode is made free and no free one is made paid. */
async function freePrefixFor(seriesId) {
  const rows = await all('SELECT episodeNumber, isFree FROM episodes WHERE seriesId=? ORDER BY episodeNumber ASC', seriesId);
  let n = 0;
  for (const r of rows) { if (Number(r.episodeNumber) === n + 1 && Number(r.isFree) === 1) n++; else break; }
  return n;
}

/** One caption per language for one episode, .vtt over .srt: the same rule the
 *  new-series path uses. */
function pickSubsFor(subsBySlug, slug, n) {
  const picked = new Map();
  for (const s of subsBySlug.get(slug) || []) {
    if (s.n !== n) continue;
    const prev = picked.get(s.lang);
    if (!prev || (/\.vtt$/i.test(s.key) && !/\.vtt$/i.test(prev.key))) picked.set(s.lang, s);
  }
  return [...picked.values()];
}

async function onePass() {
  const store = storageModule.getStorage('r2', process.env);
  step('pass start');
  step(IMPORT_ONLY.length ? 'IMPORT_ONLY allowlist: ' + IMPORT_ONLY.length + ' slug(s)' : 'IMPORT_ONLY EMPTY: no new series will be created this pass');
  for (const f of [STATE_FILE, REPORT_FILE, TOPUP_STATE]) {
    if (!writable(f)) { step('NOT WRITABLE: ' + f + ' - pass refused before it writes anything'); throw new Error('not writable: ' + f); }
  }
  const st = state();
  const rootAList = await listAll(store, ROOT_PRIMARY + '/');
  step('listed ' + ROOT_PRIMARY + '/: ' + rootAList.length + ' keys');
  const rootBList = await listAll(store, ROOT_ALT + '/');
  step('listed ' + ROOT_ALT + '/: ' + rootBList.length + ' keys');
  const covers = await listAll(store, 'series-covers/');
  step('listed series-covers/: ' + covers.length + ' keys');
  const subs = await listAll(store, 'uploads/');
  step('listed uploads/: ' + subs.length + ' keys');

  const byRoot = new Map([[ROOT_PRIMARY, new Map()], [ROOT_ALT, new Map()]]);
  const unattributed = [];
  const addVideo = (rootName, it) => {
    const name = it.key.slice(it.key.lastIndexOf('/') + 1);
    if (!VIDEO_EXT.test(name)) return;
    const slug = decodeURIComponent(it.key.slice(rootName.length + 1).split('/')[0]);
    const n = episodeNumber(name);
    if (!slug || n === null) { unattributed.push(it.key); return; }
    const map = byRoot.get(rootName);
    if (!map.has(slug)) map.set(slug, []);
    map.get(slug).push({ key: it.key, n, size: Number(it.size || 0) });
  };
  for (const it of rootAList) addVideo(ROOT_PRIMARY, it);
  for (const it of rootBList) addVideo(ROOT_ALT, it);

  // Two roots, one series: never merge them. Different counts mean two
  // different sets of files, so take the fuller root and say so loudly.
  const bySlug = new Map();
  const rootUsed = new Map();
  const conflicts = [];
  const allSlugs = new Set([...byRoot.get(ROOT_PRIMARY).keys(), ...byRoot.get(ROOT_ALT).keys()]);
  for (const slug of allSlugs) {
    const a = byRoot.get(ROOT_PRIMARY).get(slug) || [];
    const b = byRoot.get(ROOT_ALT).get(slug) || [];
    let use = ROOT_PRIMARY;
    if (a.length && b.length && a.length !== b.length) {
      use = a.length > b.length ? ROOT_PRIMARY : ROOT_ALT;
      conflicts.push({ slug, [ROOT_PRIMARY]: a.length, [ROOT_ALT]: b.length, used: use });
      step('CONFLICT ' + slug + ': ' + ROOT_PRIMARY + ' has ' + a.length + ' file(s), ' + ROOT_ALT + ' has ' + b.length + ' - not merging, using ' + use);
    } else if (!a.length) use = ROOT_ALT;
    bySlug.set(slug, use === ROOT_PRIMARY ? a : b);
    rootUsed.set(slug, use);
  }
  for (const [slug, root] of rootUsed) step('root for ' + slug + ': ' + root + ' (' + bySlug.get(slug).length + ' episode file(s))');

  const coverBySlug = new Map();
  for (const it of covers) {
    const m = COVER_SEG.exec(it.key);
    if (!m) continue;
    const slug = decodeURIComponent(m[1]);
    if (IMG_EXT.test(it.key)) coverBySlug.set(slug, it.key);
  }
  // A poster next to the videos in the series/ root is a fallback only; the
  // probe still has to accept it (readable image, 600px on the short side).
  for (const it of rootBList) {
    const name = it.key.slice(it.key.lastIndexOf('/') + 1);
    if (!IMG_EXT.test(name) || !/^poster/i.test(name)) continue;
    const slug = decodeURIComponent(it.key.slice(ROOT_ALT.length + 1).split('/')[0]);
    if (slug && !coverBySlug.has(slug)) { coverBySlug.set(slug, it.key); step('cover from ' + ROOT_ALT + '/ root for ' + slug + ': ' + it.key); }
  }

  const subsBySlug = new Map();
  const addSub = (it) => {
    const name = it.key.slice(it.key.lastIndexOf('/') + 1);
    if (!CAP_EXT.test(name)) return;
    const m = SERIES_SEG.exec(it.key);
    if (!m) return;                       // flat uploads/ep001-... carries no slug: not attributable
    const slug = decodeURIComponent(m[1]);
    const n = episodeNumber(name);
    if (n === null) return;
    if (!subsBySlug.has(slug)) subsBySlug.set(slug, []);
    subsBySlug.get(slug).push({ key: it.key, n, lang: langFromName(name) });
  };
  for (const it of rootAList) addSub(it);
  for (const it of rootBList) addSub(it);
  for (const it of subs) addSub(it);

  step('grouped: ' + bySlug.size + ' slug(s) from 2 roots, ' + unattributed.length + ' unattributed video key(s), ' + subsBySlug.size + ' slug(s) with captions');
  const result = { pass: true, scannedVideos: rootAList.length + rootBList.length, slugs: bySlug.size, roots: Object.fromEntries(rootUsed), conflicts, imported: [], skipped: [], refused: [], unattributed: unattributed.length };
  let built = 0;

  // ---- PHASE 1: top up existing live series -------------------------------
  // This watcher used to build only series it created itself, so a series that
  // already had a row - including one an interrupted pass left half-done -
  // could never gain another episode, however many passes ran. This phase reads
  // the episode numbers storage holds, subtracts the numbers the database
  // already has, and adds the rest. It breaks none of the old rules: every file
  // is probed before a row points at it, no existing row is edited or deleted,
  // and a series that is inactive or unpublished is flagged, never touched.
  const topup = loadTopup();
  const topupStarted = Date.now();
  let topupProbes = 0;
  let topupInserted = 0;
  const handled = new Set();
  const topupPlan = [];
  for (const [slug, eps] of bySlug) {
    if (SLUG_ONLY && slug !== SLUG_ONLY) continue;
    const s = await get('SELECT id, isActive, publishedAt FROM series WHERE slug=?', slug);
    if (!s) continue;                        // no series row yet: phase 2 creates it
    handled.add(slug);
    const nums = new Set(eps.map((e) => e.n));
    const rows = await all('SELECT episodeNumber FROM episodes WHERE seriesId=?', s.id);
    const have = new Set(rows.map((r) => Number(r.episodeNumber)));
    let short = 0;
    for (const n of nums) if (!have.has(n)) short++;
    if (Number(s.isActive) !== 1 || s.publishedAt == null) {
      topup.series[slug] = { seriesId: s.id, storage: nums.size, rows: have.size, short, status: short ? 'unfinished-inactive' : 'complete-inactive', lastRunAt: new Date().toISOString(), note: 'inactive or unpublished: flagged, never topped up' };
      result.skipped.push({ slug, reason: 'existing but not live (' + (Number(s.isActive) !== 1 ? 'inactive' : 'unpublished') + ')' + (short ? ', ' + short + ' short of storage - flagged' : '') });
      continue;
    }
    topupPlan.push({ slug, seriesId: s.id, eps, nums, have, missing: [...nums].filter((n) => !have.has(n)).sort((a, b) => a - b) });
  }
  saveTopup(topup);
  topupPlan.sort((a, b) => b.missing.length - a.missing.length);
  for (const p of topupPlan) {
    if (!p.missing.length) {
      topup.series[p.slug] = { seriesId: p.seriesId, storage: p.nums.size, rows: p.have.size, short: 0, status: 'complete', lastRunAt: new Date().toISOString() };
      saveTopup(topup);
      result.skipped.push({ slug: p.slug, reason: 'top-up: complete, ' + p.have.size + ' row(s) = ' + p.nums.size + ' in storage' });
      continue;
    }
    if (topupProbes >= TOPUP_MAX_PROBES || Date.now() - topupStarted > TOPUP_MAX_SECONDS * 1000) {
      topup.series[p.slug] = { seriesId: p.seriesId, storage: p.nums.size, rows: p.have.size, short: p.missing.length, status: 'waiting', lastRunAt: new Date().toISOString() };
      saveTopup(topup);
      result.skipped.push({ slug: p.slug, reason: 'top-up: pass budget spent, ' + p.missing.length + ' still missing' });
      continue;
    }
    // One file per episode number: a re-upload leaves the older, smaller object
    // behind, and the biggest is the one meant to replace it.
    const byNum = new Map();
    for (const e of p.eps) { const cur = byNum.get(e.n); if (!cur || Number(e.size || 0) > Number(cur.size || 0)) byNum.set(e.n, e); }
    if (DRY) {
      result.topup = result.topup || [];
      result.topup.push({ slug: p.slug, dryRun: true, before: p.have.size, storage: p.nums.size, wouldAdd: p.missing.length });
      step('top-up ' + p.slug + ' DRY: ' + p.have.size + ' row(s), ' + p.nums.size + ' in storage, would add ' + p.missing.length);
      continue;
    }
    const freePrefix = await freePrefixFor(p.seriesId);
    topup.series[p.slug] = { seriesId: p.seriesId, storage: p.nums.size, rows: p.have.size, short: p.missing.length, status: 'in-progress', startedAt: new Date().toISOString(), freePrefix };
    saveTopup(topup);
    step('top-up ' + p.slug + ': ' + p.have.size + ' row(s), ' + p.nums.size + ' in storage, ' + p.missing.length + ' missing, free window ' + freePrefix);
    const refused = [];
    let added = 0, subs = 0;
    for (const n of p.missing) {
      if (topupProbes >= TOPUP_MAX_PROBES || Date.now() - topupStarted > TOPUP_MAX_SECONDS * 1000) { refused.push({ n, reason: 'not reached: pass budget spent' }); continue; }
      const e = byNum.get(n);
      if (!e) continue;
      topupProbes++;
      step('  probe ' + e.key);
      const pr = await probe(e.key);
      if (!pr.ok) { refused.push({ key: e.key, reason: pr.reason }); result.refused.push({ slug: p.slug, key: e.key, reason: pr.reason }); step('  probe refused ' + e.key + ': ' + pr.reason); continue; }
      step('  probe ok ' + e.key + ' (' + pr.seconds.toFixed(1) + 's)');
      const epId = 'ep-' + p.slug + '-' + String(n).padStart(3, '0');
      const clash = await get('SELECT id FROM episodes WHERE id=?', epId);
      if (clash) { refused.push({ key: e.key, reason: 'id ' + epId + ' is already a row: not overwritten' }); continue; }
      const now = new Date().toISOString();
      await run("INSERT INTO episodes(id,seriesId,seasonId,seasonNumber,episodeNumber,title,videoUrl,thumbnailUrl,durationSeconds,isFree,coinCost,isVipOnly,publishedAt,sortOrder) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
        epId, p.seriesId, null, 1, n, 'Episode ' + n, PUBLIC_URL + '/' + e.key, null, Math.round(pr.seconds), n <= freePrefix ? 1 : 0, 0, 0, now, n);
      step('  inserted episode ' + epId);
      added++;
      for (const s of pickSubsFor(subsBySlug, p.slug, n)) {
        step('  subtitle ' + s.key + ' lang=' + s.lang);
        try {
          const vtt = await (await fetch(PUBLIC_URL + '/' + s.key, { signal: AbortSignal.timeout(60000) })).text();
          const rep = await captions.subtitleReport(vtt);
          if (!rep || !rep.cueCount) { result.skipped.push({ slug: p.slug, key: s.key, reason: 'subtitle has no cues' }); continue; }
          await captions.insertUploadedTrack({ episodeId: epId, lang: s.lang, vtt, label: s.lang.toUpperCase(), bytes: Buffer.byteLength(vtt), cueCount: rep.cueCount, firstMs: rep.firstMs, lastMs: rep.lastMs, durationMs: rep.durationMs, makeLive: true });
          subs++;
        } catch (err) { result.skipped.push({ slug: p.slug, key: s.key, reason: 'subtitle rejected: ' + String(err && err.message).slice(0, 120) }); }
      }
    }
    topupInserted += added;
    const after = Number((await get('SELECT COUNT(*) AS c FROM episodes WHERE seriesId=?', p.seriesId)).c);
    const left = Math.max(0, p.nums.size - after);
    topup.series[p.slug] = { seriesId: p.seriesId, storage: p.nums.size, rows: after, short: left, status: left ? 'unfinished' : 'complete', inserted: added, subtitles: subs, refused, freePrefix, lastRunAt: new Date().toISOString() };
    saveTopup(topup);
    result.topup = result.topup || [];
    result.topup.push({ slug: p.slug, before: p.have.size, after, storage: p.nums.size, inserted: added, subtitles: subs, refused: refused.length, status: left ? 'unfinished' : 'complete' });
    step('top-up ' + p.slug + ': ' + p.have.size + ' -> ' + after + ' row(s) of ' + p.nums.size + ' in storage, ' + added + ' added, ' + refused.length + ' refused');
  }

  // ---- PHASE 2: series that have no row yet -------------------------------
  for (const [slug, eps] of bySlug) {
    if (SLUG_ONLY && slug !== SLUG_ONLY) continue;
    if (!IMPORT_ONLY.length) { result.skipped.push({ slug, reason: 'no IMPORT_ONLY allowlist: nothing new is created' }); continue; }
    if (!IMPORT_ONLY.includes(slug)) { result.refused.push({ slug, reason: 'not in the IMPORT_ONLY allowlist' }); step('  refused ' + slug + ': not in the IMPORT_ONLY allowlist'); continue; }
    if (handled.has(slug)) continue;         // an existing series belongs to phase 1
    if (built >= MAX_NEW_PER_PASS) { result.skipped.push({ slug, reason: 'pass limit of ' + MAX_NEW_PER_PASS + ' new series reached' }); continue; }
    if (st.created[slug]) { result.skipped.push({ slug, reason: 'already imported by the watcher' }); continue; }
    step('slug ' + slug + ': ' + eps.length + ' episode file(s) to validate');
    const existing = await get('SELECT id FROM series WHERE slug=?', slug);
    if (existing) { result.skipped.push({ slug, reason: 'a series with this slug already exists and the watcher did not create it - left untouched' }); continue; }

    // Refuse to create a second row for a show that is already here under a
    // suffixed slug. le-milliardaire-incognito-471 is the same show as
    // le-milliardaire-incognito, and on 19 Dec this pass created a clean-slug
    // twin beside three such rows and double-counted 33 episodes. The importer
    // never decides that: it refuses and lists the collision for a human.
    {
      const stem = slug.replace(/-\d{2,4}$/, '');
      const near = await all("SELECT slug FROM series WHERE slug = ? OR slug LIKE CONCAT(?, '-%')", stem, stem);
      const safe = stem.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      const re = new RegExp('^' + safe + '-[0-9]{2,4}$');
      // Search BOTH shapes every time: the exact stem and the stem plus a
      // numeric suffix. The first version of this check stopped as soon as it
      // found an exact row, which is precisely the case that produced the
      // duplicates on 19 Dec (a clean slug created beside a suffixed one).
      // Do not reintroduce that short-circuit: collect every twin, then refuse.
      const twins = near.map((r) => r.slug).filter((s) => s !== slug && (s === stem || re.test(s)));
      if (twins.length) {
        result.refused.push({ slug, reason: 'slug stem collides with existing series ' + twins.join(', ') + ' - a human must decide, no row created' });
        step('  refused ' + slug + ': slug stem collides with ' + twins.join(', '));
        continue;
      }
    }

    // Validate EVERY file before a row points at it.
    const good = [];
    for (const e of eps.sort((a, b) => a.n - b.n)) {
      step('  probe ' + e.key);
      const pr = await probe(e.key);
      if (pr.ok) { good.push({ ...e, seconds: pr.seconds }); step('  probe ok ' + e.key + ' (' + pr.seconds.toFixed(1) + 's)'); }
      else { result.refused.push({ slug, key: e.key, reason: pr.reason }); step('  probe refused ' + e.key + ': ' + pr.reason); }
    }
    if (!good.length) { result.refused.push({ slug, reason: 'no valid episode file; series not created' }); continue; }
    let coverKey = coverBySlug.get(slug) || null;
    if (coverKey) {
      step('  cover probe ' + coverKey);
      const ci = await probeImage(coverKey);
      if (!ci.ok) { result.refused.push({ slug, key: coverKey, reason: 'cover refused: ' + ci.reason }); coverKey = null; }
      else result.covers = (result.covers || []).concat([{ slug, key: coverKey, width: ci.width, height: ci.height }]);
    }
    // One track per episode per language. Muse ships both .vtt and .srt of the
    // same caption; storing both would double the track count for no gain, and
    // .vtt is the form the player reads.
    const picked = new Map();
    for (const s of subsBySlug.get(slug) || []) {
      if (!good.some((g) => g.n === s.n)) continue;
      const k = s.n + '|' + s.lang;
      const prev = picked.get(k);
      if (!prev || (/\.vtt$/i.test(s.key) && !/\.vtt$/i.test(prev.key))) picked.set(k, s);
    }
    const seriesSubs = [...picked.values()];
    const missing = [];
    if (!coverKey) missing.push('cover');
    if (seriesSubs.length < good.length) missing.push('subtitles for ' + (good.length - seriesSubs.length) + ' episode(s)');

    if (DRY) { result.imported.push({ slug, dryRun: true, episodes: good.length, subtitles: seriesSubs.length, cover: !!coverKey, missing }); built++; continue; }

    step('  inserting series ' + slug + ' with ' + good.length + ' episode(s)');
    const seriesId = 'series-' + slug;
    const now = new Date().toISOString();
    // A new series is held inactive until it has a Chinese title: the app's
    // catalogue and the /zh pages must never show an English heading where a
    // Chinese one belongs. Titles are named by the owner in batches, not here.
    await run('INSERT INTO series(id,slug,title,coverImageUrl,totalEpisodes,totalSeasons,language,isCompleted,isNew,isActive,publishedAt,createdAt,sortOrder) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)',
      seriesId, slug, titleFromSlug(slug), coverKey ? PUBLIC_URL + '/' + coverKey : null, good.length, 1, 'en', 0, 1, 0, now, now, 0);
    try {
      fs.appendFileSync('/opt/herodrama/pending-titles.jsonl', JSON.stringify({ at: now, slug, title: titleFromSlug(slug), episodes: good.length, seriesId }) + '\n');
      step('  held for a Chinese title: ' + slug);
    } catch { /* the queue file is best effort; the row is inactive either way */ }
    let subCount = 0;
    for (const e of good) {
      const epId = 'ep-' + slug + '-' + String(e.n).padStart(3, '0');
      await run("INSERT INTO episodes(id,seriesId,seasonId,seasonNumber,episodeNumber,title,videoUrl,thumbnailUrl,durationSeconds,isFree,coinCost,isVipOnly,publishedAt,sortOrder) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
        epId, seriesId, null, 1, e.n, 'Episode ' + e.n, PUBLIC_URL + '/' + e.key, null, Math.round(e.seconds), e.n <= 3 ? 1 : 0, 0, 0, now, e.n);
      step('  inserted episode ' + epId);
      for (const s of seriesSubs.filter((x) => x.n === e.n)) {
        step('  subtitle ' + s.key + ' lang=' + s.lang);
        try {
          const vtt = await (await fetch(PUBLIC_URL + '/' + s.key, { signal: AbortSignal.timeout(60000) })).text();
          const rep = await captions.subtitleReport(vtt);
          if (!rep || !rep.cueCount) { result.skipped.push({ slug, key: s.key, reason: 'subtitle has no cues' }); continue; }
          await captions.insertUploadedTrack({ episodeId: epId, lang: s.lang, vtt, label: s.lang.toUpperCase(), bytes: Buffer.byteLength(vtt), cueCount: rep.cueCount, firstMs: rep.firstMs, lastMs: rep.lastMs, durationMs: rep.durationMs, makeLive: true });
          subCount++;
        } catch (err) { result.skipped.push({ slug, key: s.key, reason: 'subtitle rejected: ' + String(err && err.message).slice(0, 120) }); }
      }
    }
    step('  saving state for ' + slug);
    st.created[slug] = { seriesId, root: rootUsed.get(slug), importedAt: now, episodes: good.length, subtitles: subCount, cover: !!coverKey, missing, heldForTitle: true };
    saveState(st);
    result.imported.push({ slug, seriesId, title: titleFromSlug(slug), episodes: good.length, subtitles: subCount, cover: !!coverKey, missing, incomplete: missing.length > 0 });
    built++;
    report(result.imported[result.imported.length - 1]);
  }
  step('pass end: imported ' + result.imported.length + ', topped up ' + topupInserted + ', refused ' + result.refused.length + ', skipped ' + result.skipped.length);
  if (result.imported.length || result.refused.length || result.skipped.length) report({ pass: result });
  return result;
}

/** A hung pass used to be silent: no sockets, no timers, no output. A 30s
 *  heartbeat keeps saying which step it is on, so the next hang names itself.
 *  unref() so the heartbeat never holds the process open by itself. */
function heartbeat() {
  const t = setInterval(() => {
    try { fs.appendFileSync(PROGRESS_FILE, new Date().toISOString() + ' heartbeat: ' + STEP + '\n'); } catch { /* best effort */ }
  }, 30000);
  t.unref();
  return t;
}

/** Drain one queued import request, if any, through the same pass this script
 *  already runs. The queue cannot import anything the importer would refuse on
 *  its own: it is the same code path with the allowlist set to one slug. */
async function drainQueue() {
  try {
    const r = await drainImportQueue({
      db: { all, get, run },
      importSeries: async (slug) => {
        const prevSlug = SLUG_ONLY;
        const prevOnly = IMPORT_ONLY;
        SLUG_ONLY = slug;
        IMPORT_ONLY = [slug];
        try { return await onePass(); } finally { SLUG_ONLY = prevSlug; IMPORT_ONLY = prevOnly; }
      },
      log: { log },
    });
    if (r.claimed) log('queue: claimed ' + r.claimed + ' request(s) - done ' + r.done + ', refused ' + r.refused + ', failed ' + r.failed);
  } catch (e) {
    // A broken queue must not stop the normal sweep: the sweep is what imports
    // everything else, and the next drain retries the queue.
    log('queue drain failed: ' + (e && e.message));
  }
}

async function main() {
  heartbeat();
  if (!WATCH) {
    await drainQueue();
    const r = await onePass();
    console.log(JSON.stringify(r, null, 2));
    // Exit explicitly: the storage client keeps its sockets alive, so a pass
    // that has finished would otherwise sit there holding the import lock
    // until the guard's timeout kills it - which looks exactly like a hang.
    process.exit(0);
  }
  const started = Date.now();
  let quiet = 0;
  let passes = 0;
  while (Date.now() - started < MAX_MINUTES * 60000) {
    passes++;
    await drainQueue();
    const r = await onePass();
    log('pass ' + passes + ': imported ' + r.imported.length + ', refused ' + r.refused.length + ', skipped ' + r.skipped.length);
    if (r.imported.length || r.refused.length) quiet = 0; else quiet++;
    if (quiet >= QUIET_RUNS) { log('quiet for ' + quiet + ' passes: stopping'); break; }
    await new Promise((res) => setTimeout(res, INTERVAL_S * 1000));
  }
  log('watch finished after ' + passes + ' passes');
}

main().catch((e) => { console.error('FAILED ' + (e && e.message)); console.error(e && e.stack); process.exit(1); });
