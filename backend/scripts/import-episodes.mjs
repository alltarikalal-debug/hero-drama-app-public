#!/usr/bin/env node
/**
 * import-episodes.mjs — attach real episode videos to series, without guessing.
 *
 * The uploader drops files into the bucket flat: 171 videos in episode-videos/
 * and 311 subtitles in uploads/, names like 001-08p2l1.mp4. Those names carry a
 * series number and nothing else - within a series the files have no episode
 * order at all - so a file name alone cannot say which episode it is, and this
 * script refuses to invent one.
 *
 * Two inputs, and nothing else:
 *
 *   A. ordered filenames
 *        <series>-e<episode>-<random>.<ext>          001-e001-08p2l1.mp4
 *        <series>-e<episode>-<lang>-<random>.<ext>   001-e001-en-08p2l1.srt
 *
 *   B. a manifest.json in the bucket root
 *        { "series": [ { "number": 1, "title": "...", "titleEn": "...",
 *                        "episodes": [ { "episode": 1, "video": "episode-videos/...",
 *                                        "subtitles": { "en": "uploads/..." } } ] } ] }
 *
 * Rules this file exists to keep:
 *   - a file that matches neither shape is reported as unparseable, never guessed at
 *   - a video is never attached to a series it cannot identify: the series number
 *     has to resolve through --series-map, --series-map-from-site-catalog, or the
 *     manifest's own title
 *   - episode numbering is 1-based and contiguous; a gap is reported, never
 *     renumbered, because a gap usually means a missing upload, not a typo
 *   - dry run writes nothing; --apply is idempotent and updates in place
 *
 * Usage:
 *   node scripts/import-episodes.mjs --dir <path> [--series-map map.json]
 *   node scripts/import-episodes.mjs --manifest <path> [--series-map map.json]
 *   node scripts/import-episodes.mjs --dir <path> --series-map-from-site-catalog
 *   ... add --apply to write
 *
 *   --dir is a directory that mirrors the bucket layout (flat, or with
 *   episode-videos/ and uploads/ inside). Nothing here touches the bucket: no
 *   list, no download, no upload. Pointing it at a real mirror is the caller's
 *   decision.
 */
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const backend = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');

const args = process.argv.slice(2);
const flag = (name) => args.includes(name);
const opt = (name, dflt) => {
  const i = args.indexOf(name);
  return i >= 0 && args[i + 1] ? args[i + 1] : dflt;
};

const dir = opt('--dir', '');
const manifestPath = opt('--manifest', '');
const seriesMapPath = opt('--series-map', '');
const fromSiteCatalog = flag('--series-map-from-site-catalog');
const apply = flag('--apply');

if (!dir && !manifestPath) {
  console.error('nothing to read: pass --dir <mirror of the bucket> or --manifest <manifest.json>');
  process.exit(2);
}
if (!process.env.DB_HOST && !process.env.DB_SOCKET_PATH) {
  console.error('DB_HOST (or DB_SOCKET_PATH) is required: this script writes to the real database.');
  process.exit(2);
}

const db = require(path.join(backend, 'src/db.js'));
const captions = require(path.join(backend, 'src/captions.js'));

const VIDEO_EXT = new Set(['.mp4', '.mov', '.m4v', '.mkv', '.webm']);
const SUB_EXT = new Set(['.srt', '.vtt', '.ass']);

const ORDERED_VIDEO = /^(\d+)-e(\d+)-([a-z0-9]+)(\.[a-z0-9]+)$/i;
const ORDERED_SUB = /^(\d+)-e(\d+)-([a-z]{2}(?:-[A-Za-z]{2})?)-([a-z0-9]+)(\.[a-z0-9]+)$/i;

const report = {
  input: dir ? `dir:${dir}` : `manifest:${manifestPath}`,
  applied: false,
  files: 0,
  parsedVideos: 0,
  parsedSubtitles: 0,
  unparseable: [],
  unreferenced: [],
  unattached: [],
  seriesResolved: [],
  seriesUnknown: [],
  numberingGaps: [],
  conflicts: [],
  episodesCreated: 0,
  episodesUpdated: 0,
  subtitlesLinked: [],
  subtitlesSkipped: [],
  errors: [],
};

/** Every file in the mirror, relative to it, with its basename. */
function walk(root) {
  const out = [];
  const visit = (current) => {
    for (const entry of fs.readdirSync(current, { withFileTypes: true })) {
      const full = path.join(current, entry.name);
      if (entry.isDirectory()) visit(full);
      else out.push({ full, rel: path.relative(root, full).split(path.sep).join('/'), name: entry.name });
    }
  };
  visit(root);
  return out.sort((a, b) => a.rel.localeCompare(b.rel));
}

/** series number -> slug or title, from a JSON map or from the site catalogue. */
function loadSeriesMap() {
  const map = new Map();
  if (seriesMapPath) {
    const raw = JSON.parse(fs.readFileSync(seriesMapPath, 'utf8'));
    for (const [number, value] of Object.entries(raw)) {
      map.set(String(Number(number)), String(value));
    }
    report.seriesMapSource = seriesMapPath;
  }
  if (fromSiteCatalog) {
    const catalog = path.join(backend, 'data', 'site-catalog.json');
    if (!fs.existsSync(catalog)) {
      console.error(`--series-map-from-site-catalog: missing ${catalog}`);
      process.exit(2);
    }
    for (const item of JSON.parse(fs.readFileSync(catalog, 'utf8'))) {
      const slug = String(item.englishTitle || '').toLowerCase().replace(/[’'"]/g, '').replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 90)
        || `series-${item.sourceId}`;
      map.set(String(Number(item.sourceId)), slug);
    }
    report.seriesMapSource = report.seriesMapSource ? `${report.seriesMapSource} + site-catalog.json` : 'data/site-catalog.json';
  }
  return map;
}

async function resolveSeries(identifier) {
  if (!identifier) return null;
  return await db.get('SELECT id, slug, title FROM series WHERE slug=? OR id=? OR title=? OR titleEn=? LIMIT 1', identifier, identifier, identifier, identifier);
}

async function main() {
  await db.assertReachable();
  await require(path.join(backend, 'src/migrate.js')).runMigrations(db);

  const seriesMap = loadSeriesMap();
  /** key `${seriesKey}:${episode}` -> { seriesKey, episode, video, subtitles: Map(lang -> key) } */
  const plan = new Map();
  const addEpisode = (seriesKey, episode, videoKey, lang, subtitleKey, localPath) => {
    const key = `${seriesKey}:${episode}`;
    if (!plan.has(key)) plan.set(key, { seriesKey, episode, video: null, subtitles: new Map() });
    const entry = plan.get(key);
    if (videoKey) {
      if (entry.video && entry.video !== videoKey) {
        report.conflicts.push(`${seriesKey} episode ${episode}: two different videos (${entry.video} and ${videoKey})`);
      }
      entry.video = videoKey;
    }
    if (subtitleKey && lang) {
      entry.subtitles.set(lang.toLowerCase(), { key: subtitleKey, localPath: localPath || '' });
    }
  };

  /** A manifest names keys; the bytes are only here if the mirror holds the same key. */
  const mirrorRoot = dir || (manifestPath ? path.dirname(manifestPath) : '');
  const localFor = (key) => {
    if (!mirrorRoot || !key) return '';
    const candidate = path.join(mirrorRoot, key);
    return fs.existsSync(candidate) ? candidate : '';
  };

  // ---- shape B: the manifest, if there is one -----------------------------
  const manifestFile = manifestPath || (dir && fs.existsSync(path.join(dir, 'manifest.json')) ? path.join(dir, 'manifest.json') : '');
  if (manifestFile) {
    report.shape = 'manifest';
    const manifest = JSON.parse(fs.readFileSync(manifestFile, 'utf8'));
    const referenced = new Set(['manifest.json']);
    for (const s of manifest.series || []) {
      const seriesKey = s.titleEn || s.title || `#${s.number}`;
      for (const e of s.episodes || []) {
        if (!e.video) { report.unattached.push(`${seriesKey} episode ${e.episode}: no video key in the manifest`); continue; }
        referenced.add(e.video);
        addEpisode(seriesKey, Number(e.episode), e.video, null, null);
        for (const [lang, key] of Object.entries(e.subtitles || {})) {
          referenced.add(key);
          addEpisode(seriesKey, Number(e.episode), null, lang, key, localFor(key));
        }
      }
    }
    // The manifest is authoritative, so a file it does not name is not attached -
    // but it is still reported, rather than silently left out of the count.
    if (dir) {
      for (const file of walk(dir)) {
        report.files++;
        if (!referenced.has(file.rel)) report.unreferenced.push(`${file.rel}: not named by manifest.json, nothing attached`);
      }
    }
  } else {
    // ---- shape A: ordered filenames --------------------------------------
    report.shape = 'ordered-filenames';
    for (const file of walk(dir)) {
      report.files++;
      const ext = path.extname(file.name).toLowerCase();
      if (VIDEO_EXT.has(ext)) {
        const m = ORDERED_VIDEO.exec(file.name);
        if (!m) { report.unparseable.push(`${file.rel}: not <series>-e<episode>-<random>${ext}`); continue; }
        report.parsedVideos++;
        addEpisode(String(Number(m[1])), Number(m[2]), file.rel, null, null);
      } else if (SUB_EXT.has(ext)) {
        const m = ORDERED_SUB.exec(file.name);
        if (!m) { report.unparseable.push(`${file.rel}: not <series>-e<episode>-<lang>-<random>${ext}`); continue; }
        report.parsedSubtitles++;
        addEpisode(String(Number(m[1])), Number(m[2]), null, m[3], file.rel, file.full);
      } else {
        report.unparseable.push(`${file.rel}: not a video or subtitle extension`);
      }
    }
  }

  // ---- numbering: report gaps, never renumber -----------------------------
  const bySeries = new Map();
  for (const entry of plan.values()) {
    if (!bySeries.has(entry.seriesKey)) bySeries.set(entry.seriesKey, []);
    bySeries.get(entry.seriesKey).push(entry.episode);
  }
  for (const [seriesKey, numbers] of bySeries) {
    const sorted = [...new Set(numbers)].sort((a, b) => a - b);
    const missing = [];
    for (let n = 1; n <= sorted[sorted.length - 1]; n++) if (!sorted.includes(n)) missing.push(n);
    if (missing.length) report.numberingGaps.push(`${seriesKey}: has ${sorted.join(',')} and is missing ${missing.join(',')}`);
    if (sorted[0] !== 1) report.numberingGaps.push(`${seriesKey}: starts at ${sorted[0]}, not 1`);
  }

  // ---- resolve every series before writing anything ------------------------
  const resolved = new Map();
  for (const seriesKey of bySeries.keys()) {
    const identifier = seriesMap.get(seriesKey) || seriesKey;
    const row = await resolveSeries(identifier);
    if (row) {
      resolved.set(seriesKey, row);
      report.seriesResolved.push(`${seriesKey} -> ${row.slug}`);
    } else {
      report.seriesUnknown.push(`${seriesKey}: no series matches "${identifier}" (pass --series-map or --series-map-from-site-catalog)`);
    }
  }

  // ---- write, only when asked --------------------------------------------
  for (const entry of plan.values()) {
    const series = resolved.get(entry.seriesKey);
    if (!series) {
      report.unattached.push(`${entry.seriesKey} episode ${entry.episode}: series not identified, nothing attached`);
      continue;
    }
    if (!entry.video) {
      report.unattached.push(`${entry.seriesKey} episode ${entry.episode}: subtitles but no video, no episode row created`);
      continue;
    }
    if (!apply) continue;
    try {
      const existing = await db.get('SELECT id FROM episodes WHERE seriesId=? AND episodeNumber=?', series.id, entry.episode);
      const now = new Date().toISOString();
      if (existing) {
        await db.run('UPDATE episodes SET videoUrl=?, publishedAt=COALESCE(publishedAt, ?) WHERE id=?', entry.video, now, existing.id);
        report.episodesUpdated++;
      } else {
        const id = `ep-${series.slug}-${entry.episode}`.slice(0, 64);
        await db.run(
          'INSERT INTO episodes(id,seriesId,episodeNumber,title,videoUrl,isFree,coinCost,publishedAt,sortOrder) VALUES(?,?,?,?,?,?,?,?,?)',
          id, series.id, entry.episode, `Episode ${entry.episode}`, entry.video, entry.episode === 1 ? 1 : 0, 0, now, entry.episode
        );
        report.episodesCreated++;
      }
      const episodeId = existing ? existing.id : `ep-${series.slug}-${entry.episode}`.slice(0, 64);
      for (const [lang, sub] of entry.subtitles) {
        if (!sub.localPath) {
          report.subtitlesSkipped.push(`${entry.seriesKey} episode ${entry.episode} ${lang}: key ${sub.key} named but no file here to convert, so no caption track was written`);
          continue;
        }
        const already = await db.get(
          "SELECT id FROM caption_tracks WHERE episodeId=? AND lang=? AND status='ready' AND label=? LIMIT 1",
          episodeId, lang, sub.key
        );
        if (already) { report.subtitlesSkipped.push(`${entry.seriesKey} episode ${entry.episode} ${lang}: track already there for ${sub.key}`); continue; }
        const raw = fs.readFileSync(sub.localPath);
        const parsed = captions.subtitleReport(raw.toString('utf8'));
        if (!parsed.ok) {
          report.subtitlesSkipped.push(`${entry.seriesKey} episode ${entry.episode} ${lang}: ${sub.key} did not parse (${parsed.error})`);
          continue;
        }
        const track = await captions.insertUploadedTrack({
          episodeId, lang, vtt: parsed.vtt, label: sub.key, bytes: raw.length,
          cueCount: parsed.cueCount, firstMs: parsed.firstMs, lastMs: parsed.lastMs, durationMs: parsed.durationMs,
        });
        report.subtitlesLinked.push(`${entry.seriesKey} episode ${entry.episode} ${lang}: ${parsed.cueCount} cues from ${sub.key}${track.isLive ? ' (live)' : ''}`);
      }
    } catch (e) {
      report.errors.push(`${entry.seriesKey} episode ${entry.episode}: ${e.message}`);
    }
  }

  report.applied = apply;
  report.seriesInPlan = bySeries.size;
  report.episodesInPlan = plan.size;
  console.log(JSON.stringify(report, null, 2));
  if (!apply) console.log('\nDRY RUN: nothing written. Re-run with --apply.');
  const failed = report.errors.length > 0;
  process.exit(failed ? 1 : 0);
}

await main();
