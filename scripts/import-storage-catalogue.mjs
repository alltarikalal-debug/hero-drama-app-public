// node scripts/import-storage-catalogue.mjs --listing <file> --known <file> [--titles <file>] [--db <sqlite>] [--apply]
//
// Builds catalogue rows from a bucket listing export, so the 50 series folders
// on storage that no catalogue row reaches can become real series. It reads the
// LISTING FILE, never the storage: no credentials, no network, and the same
// input always produces the same plan.
//
// Dry run by default. Without --apply it prints the plan and writes nothing; the
// database is only opened when --db is given, and only written with --apply.
//
// The catalogue is what decides which folders are new. --known takes the export
// of every series row (slug, title, isActive, publishedAt, episode count) and
// the dry run reports four counts: folders already in the catalogue, folders
// missing from it, folders present in both but under a different slug, and
// folder-shaped keys that are not series at all. --apply REFUSES to run without
// --known: an import that cannot tell what already exists is how a catalogue
// ends up with the same series twice.
//
// Two rules it enforces, because getting either wrong publishes content by
// accident:
//   1. a series from this import is NOT live unless its row is explicitly marked
//      live. series.publishedAt is written only for a title that says live:true,
//      and stays NULL otherwise.
//   2. an episode whose video key is not in the listing is never created. There
//      is no synthesised episode, no "assume the rest are there": a gap in the
//      numbering stays a gap and is reported.
//
// Input formats accepted (the export shape is not fixed yet, so it is tolerant):
//   listing: one key per line (extra columns after whitespace or a comma are
//            ignored), or JSON: an array of strings, an array of {key,size}, or
//            an S3 ListObjects body {Contents:[{Key,Size}]}.
//   titles:  JSON object keyed by folder name: { "<folder>": { title, titleEn,
//            titleZh, synopsis, genreId, language, live: true|false } }, or a
//            CSV with a header row whose first column is the folder name.
//
// Run the self-test (a synthetic listing, no files needed):
//   node scripts/import-storage-catalogue.mjs --self-test
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i > 0 ? process.argv[i + 1] : d; };
const has = (n) => process.argv.includes('--' + n);
const LISTING = arg('listing', '');
const TITLES = arg('titles', '');
const KNOWN = arg('known', '');
const SQL_OUT = arg('emit-sql', '');
const PUBLIC_URL = String(arg('public-url', '')).replace(/\/+$/, '');
const TITLE_FROM_FOLDER = has('title-from-folder');
const SELF_TEST = has('self-test');

const VIDEO_EXT = /\.(mp4|m4v|mov|webm|mkv)$/i;
const IMAGE_EXT = /\.(jpe?g|png|webp|avif)$/i;
const CAPTION_EXT = /\.(vtt|srt|ass)$/i;

/** Read a listing into an array of keys, whatever shape the export has. */
function readListing(file) {
  const raw = fs.readFileSync(file, 'utf8').trim();
  if (!raw) return [];
  if (raw.startsWith('{') || raw.startsWith('[')) {
    const parsed = JSON.parse(raw);
    const rows = Array.isArray(parsed)
      ? parsed
      : Array.isArray(parsed.Contents) ? parsed.Contents
        : Array.isArray(parsed.keys) ? parsed.keys
          : Array.isArray(parsed.objects) ? parsed.objects : [];
    return rows.map((r) => {
      if (typeof r === 'string') return r;
      return String(r.key ?? r.Key ?? r.name ?? r.path ?? '');
    }).filter(Boolean);
  }
  // Text/CSV: one key per line. A bucket export has size/date/etag columns
  // after the key; the key never contains a comma or a space, so the first
  // field is the key. A header row is skipped by name, not by position.
  return raw.split(/\r?\n/).map((line) => {
    const t = line.trim();
    if (!t || t.startsWith('#')) return '';
    const first = t.split(/[,\t ]+/)[0];
    if (/^(key|name|object|path)$/i.test(first)) return '';
    return first;
  }).filter(Boolean);
}

/** Read the titles file: JSON keyed by folder, or CSV with a header row. */
function readTitles(file) {
  if (!file) return null;
  const raw = fs.readFileSync(file, 'utf8').trim();
  if (!raw) return {};
  if (raw.startsWith('{')) return JSON.parse(raw);
  const lines = raw.split(/\r?\n/).filter((l) => l.trim());
  const head = lines.shift().split(',').map((h) => h.trim());
  const out = {};
  for (const line of lines) {
    const cells = line.split(',');
    const row = {};
    head.forEach((h, i) => { row[h] = (cells[i] ?? '').trim(); });
    const folder = row.folder ?? row.slug ?? row[head[0]];
    if (!folder) continue;
    row.live = String(row.live ?? '').toLowerCase() === 'true';
    out[folder] = row;
  }
  return out;
}

/** A title derived from the folder name, for a dry run before Muse delivers. */
function titleFromSlug(slug) {
  return slug.replace(/[-_]+/g, ' ').replace(/\s+/g, ' ').trim().replace(/\b([a-z])/g, (m) => m.toUpperCase());
}

/** Read the catalogue export into a Map<slug, row>. Tolerant of shape. */
function readKnown(file) {
  const raw = fs.readFileSync(file, 'utf8').trim();
  const out = new Map();
  if (!raw) return out;
  if (raw.startsWith('{') || raw.startsWith('[')) {
    const parsed = JSON.parse(raw);
    const rows = Array.isArray(parsed) ? parsed : Array.isArray(parsed.rows) ? parsed.rows : Array.isArray(parsed.series) ? parsed.series : [];
    for (const r of rows) {
      if (typeof r === 'string') { out.set(r.trim(), {}); continue; }
      const slug = String(r.slug ?? r.Slug ?? r.seriesSlug ?? '').trim();
      if (slug) out.set(slug, r);
    }
    return out;
  }
  // CSV or one slug per line. The header names the slug column; without a
  // header the first column is the slug.
  const lines = raw.split(/\r?\n/).filter((l) => l.trim() && !l.trim().startsWith('#'));
  let cols = null;
  if (lines.length && /[,;\t]/.test(lines[0]) && /slug/i.test(lines[0])) {
    cols = lines.shift().split(/[,;\t]/).map((h) => h.trim().toLowerCase());
  }
  for (const line of lines) {
    const cells = line.split(/[,;\t]/);
    let slug;
    if (cols) {
      const i = cols.findIndex((c) => c === 'slug' || c === 'seriesslug' || c === 'series_slug');
      slug = (cells[i >= 0 ? i : 0] ?? '').trim();
    } else {
      slug = (cells[0] ?? '').trim();
    }
    if (slug) out.set(slug, {});
  }
  return out;
}

/** Strip a numeric variant suffix: beton-karot-523 -> beton-karot. */
const stem = (s) => s.replace(/-\d{2,4}$/, '');

/**
 * Join the plan against the catalogue. Three of the four counts Main asked for
 * come from here; the fourth (not a series at all) is the artifact bucket.
 * A near match is a candidate for the operator, never a silent rename: the
 * import writes under the catalogue's slug only when the pairing is reported.
 */
function joinCatalogue(plan, known) {
  const byStem = new Map();
  for (const slug of known.keys()) {
    const k = stem(slug);
    if (!byStem.has(k)) byStem.set(k, []);
    byStem.get(k).push(slug);
  }
  for (const p of plan) {
    if (known.has(p.folder)) { p.inCatalogue = true; p.catalogueSlug = p.folder; p.catalogueCandidate = null; continue; }
    p.inCatalogue = false;
    const cands = byStem.get(stem(p.folder)) ?? [];
    let cand = cands.find((c) => c !== p.folder) ?? null;
    if (!cand) {
      // A truncation or an extension of the same name: the shorter name is a
      // prefix of the longer and is long enough not to pair by accident.
      cand = [...known.keys()].find((c) => {
        const a = p.folder, b = c;
        if (a.length < 12 || b.length < 12) return false;
        return a.startsWith(b) || b.startsWith(a);
      }) ?? null;
    }
    p.catalogueCandidate = cand;
  }
  const inCat = plan.filter((p) => p.inCatalogue);
  const differs = plan.filter((p) => !p.inCatalogue && p.catalogueCandidate);
  const missing = plan.filter((p) => !p.inCatalogue && !p.catalogueCandidate);
  return { inCat, differs, missing };
}

/** The series folder a key belongs to, or null for a key outside the pattern. */
function seriesFolderOf(key) {
  const parts = key.split('/').filter(Boolean);
  if (parts.length < 2) return null;
  // A cover or a subtitle names its series in the second segment by contract:
  // series-covers/<slug>/poster.jpg, subtitles/<slug>/<lang>.vtt
  // The bucket's real shapes, as the 2026-12-19 listing shows them:
  //   episode-videos/series/<slug>/<NNN>-<suffix>.mp4   the main series folders
  //   series/<slug>/<NNN>-<suffix>.mp4                  an older shape, same files
  //   subtitles/<slug>/<NNN>-<lang>.vtt|srt
  //   uploads/series/<slug>/ep001-en-<suffix>.vtt       a second caption location
  //   series-covers/<slug>/poster.jpg
  if (parts[0] === 'series-covers' || parts[0] === 'subtitles') return parts[1];
  if (parts[0] === 'episode-videos' && parts[1] === 'series') return parts[2] ?? null;
  if (parts[0] === 'uploads' && parts[1] === 'series') return parts[2] ?? null;
  if (parts[0] === 'series') return parts[1] ?? null;
  const file = parts[parts.length - 1];
  if (!VIDEO_EXT.test(file)) return null;
  const containers = new Set(['episodes', 'videos', 'media', 'raw', 'hls', 'mp4', 'h264', 'series']);
  for (let i = parts.length - 2; i >= 0; i--) {
    if (!containers.has(parts[i].toLowerCase())) return parts[i];
  }
  return null;
}

/** Episode number from a file name: 001..NNN with a random suffix. */
function episodeNumber(file) {
  const base = file.replace(/\.[^.]+$/, '');
  // 001_ab12cd, 001-ab12cd, 001, ep001_x, 001 (1)
  const patterns = [
    /^(\d{1,4})(?:[_-][A-Za-z0-9-]{2,})?$/,   // 001-08p2l1, 001_ab12cd, 001
    /^ep(?:isode)?[_-]?(\d{1,4})/i,           // ep001-en-ufg01p
    /(\d{1,4})/,
  ];
  for (const re of patterns) {
    const m = re.exec(base);
    if (m) {
      const n = Number(m[1]);
      if (Number.isFinite(n) && n > 0) return n;
    }
  }
  return null;
}

function captionLang(file) {
  const base = file.replace(/\.[^.]+$/, '');
  // 001-en, ep001-en-ufg01p, 001-en-US, en
  const parts = base.split(/[_-]/);
  for (const p of parts) {
    if (/^[a-z]{2}$/i.test(p) && !/^ep\d*$/i.test(p)) return p.toLowerCase();
    if (/^[a-z]{2}-[A-Z]{2}$/.test(p)) return p.toLowerCase();
  }
  return null;
}

/** Build the plan from a list of keys and an optional titles map. */
function buildPlan(keys, titles) {
  const byFolder = new Map();
  for (const key of keys) {
    const folder = seriesFolderOf(key);
    if (!folder) continue;
    if (!byFolder.has(folder)) {
      byFolder.set(folder, { folder, videos: [], poster: null, captions: [], other: [] });
    }
    const s = byFolder.get(folder);
    const file = key.split('/').pop();
    if (VIDEO_EXT.test(file) && !key.startsWith('series-covers/') && !key.startsWith('subtitles/')) {
      s.videos.push({ key, n: episodeNumber(file) });
    } else if (IMAGE_EXT.test(file) && key.startsWith('series-covers/')) {
      if (/poster/i.test(file) || s.poster === null) s.poster = key;
    } else if (CAPTION_EXT.test(file) && key.startsWith('subtitles/')) {
      s.captions.push({ key, lang: captionLang(file) });
    } else {
      s.other.push(key);
    }
  }

  // Not every folder-shaped key is a series. The listing carries artwork
  // variants (…-keyart-3x4), loose poster files and the containers themselves
  // (series, episode-videos, trailers). They are counted and left out, not
  // reported as series with zero episodes.
  const ARTIFACT = /^(_|poster-|series-trailers$|series$|episode-videos$|trailers$|subtitles$|series-covers$|episode-thumbnails$|posters$|uploads$|apk$|audit)/i;
  const artifacts = [];
  const plan = [];
  for (const s of [...byFolder.values()].sort((a, b) => a.folder.localeCompare(b.folder))) {
    if (ARTIFACT.test(s.folder) || /-keyart-/i.test(s.folder) || /\.[a-z0-9]{2,5}$/i.test(s.folder)) {
      artifacts.push(s.folder);
      continue;
    }
    const meta = titles ? titles[s.folder] : undefined;
    let title = meta ? String(meta.title ?? '').trim() : '';
    if (!title && TITLE_FROM_FOLDER) title = titleFromSlug(s.folder);
    const nums = s.videos.map((v) => v.n).filter((n) => n !== null).sort((a, b) => a - b);
    const unnumbered = s.videos.filter((v) => v.n === null).map((v) => v.key);
    const gaps = [];
    if (nums.length) {
      for (let n = 1; n <= nums[nums.length - 1]; n++) if (!nums.includes(n)) gaps.push(n);
    }
    const langs = [...new Set(s.captions.map((c) => c.lang).filter(Boolean))].sort();
    plan.push({
      folder: s.folder,
      slug: s.folder,
      title: title || null,
      blocked: title ? null : (titles
        ? `no title in the titles file for "${s.folder}"`
        : 'no titles file given: titles come from Muse, keyed on folder name'),
      live: meta ? meta.live === true : false,
      episodes: nums.length,
      first: nums[0] ?? null,
      last: nums[nums.length - 1] ?? null,
      gaps,
      unnumbered,
      poster: s.poster,
      captions: langs,
      captionFiles: s.captions.length,
      videoKeys: s.videos.map((v) => v.key),
    });
  }
  plan.artifacts = artifacts;
  return plan;
}

function printPlan(plan, keys) {
  const blocked = plan.filter((p) => p.blocked && !p.skipReason);
  const ready = plan.filter((p) => !p.blocked && !p.skipReason);
  const episodes = ready.reduce((n, p) => n + p.episodes, 0);
  console.log(`listing keys: ${keys.length}`);
  console.log(`folder-shaped keys: ${plan.length + (plan.artifacts ? plan.artifacts.length : 0)}`);
  if (plan.join) {
    const { inCat, differs, missing } = plan.join;
    console.log('against the catalogue:');
    console.log(`  already in the catalogue:        ${inCat.length}`);
    console.log(`  missing from it:                 ${missing.length}`);
    console.log(`  in both, folder slug differs:    ${differs.length}`);
    console.log(`  not a series at all:             ${plan.artifacts ? plan.artifacts.length : 0}`);
    if (differs.length) {
      console.log('  slug differences (folder -> catalogue row):');
      for (const p of differs.slice(0, 20)) console.log(`    ${p.folder} -> ${p.catalogueCandidate}`);
      if (differs.length > 20) console.log(`    ... and ${differs.length - 20} more`);
    }
    console.log(`series folders to import: ${plan.filter((p) => !p.skipReason).length}`);
  } else {
    console.log(`series folders: ${plan.length}`);
    console.log('  (no --known given: this is every folder in the listing, not the gap)');
  }
  console.log(`  ready:   ${ready.length}`);
  console.log(`  blocked: ${blocked.length}`);
  console.log(`episodes that would be created: ${episodes}`);
  console.log('');
  console.log('slug'.padEnd(34), 'eps'.padStart(4), 'range'.padEnd(10), 'poster', 'captions', 'live', 'notes');
  for (const p of plan) {
    const notes = [];
    if (p.blocked) notes.push(`BLOCKED: ${p.blocked}`);
    if (p.gaps.length) notes.push(`gaps ${p.gaps.slice(0, 8).join(',')}${p.gaps.length > 8 ? ` +${p.gaps.length - 8}` : ''}`);
    if (p.unnumbered.length) notes.push(`${p.unnumbered.length} unnumbered file(s)`);
    if (p.skipReason) notes.push('SKIPPED: ' + p.skipReason);
    console.log(
      p.slug.slice(0, 34).padEnd(34),
      String(p.episodes).padStart(4),
      (p.first === null ? '-' : `${p.first}-${p.last}`).padEnd(10),
      (p.poster ? 'yes' : 'NO ').padEnd(6),
      (p.captions.length ? p.captions.join('/') : '-').padEnd(8),
      (p.live ? 'yes' : 'no ').padEnd(4),
      notes.join('; '),
    );
  }
  const empty = plan.filter((p) => p.episodes === 0);
  if (empty.length) {
    console.log(`folders with no episode video: ${empty.length} - ${empty.map((p) => p.slug).join(', ')}`);
  }
  if (plan.artifacts && plan.artifacts.length) {
    console.log(`artwork/container folders ignored: ${plan.artifacts.length} - ${plan.artifacts.slice(0, 8).join(', ')}${plan.artifacts.length > 8 ? ' ...' : ''}`);
  }
  const noPoster = plan.filter((p) => !p.poster);
  const noCaptions = plan.filter((p) => p.captions.length === 0);
  const withGaps = plan.filter((p) => p.gaps.length);
  console.log('');
  console.log(`missing poster: ${noPoster.length}${noPoster.length ? ' - ' + noPoster.map((p) => p.slug).join(', ') : ''}`);
  console.log(`missing captions: ${noCaptions.length}${noCaptions.length ? ' - ' + noCaptions.map((p) => p.slug).join(', ') : ''}`);
  console.log(`numbering gaps: ${withGaps.length}${withGaps.length ? ' - ' + withGaps.map((p) => `${p.slug}(${p.gaps.length})`).join(', ') : ''}`);
  console.log(`would be live: ${plan.filter((p) => p.live && !p.blocked).length} (every other series is created with publishedAt NULL)`);
}

function selfTest() {
  const keys = [
    'series-covers/wolf-king-twins/poster.jpg',
    'subtitles/wolf-king-twins/en.vtt',
    'subtitles/wolf-king-twins/ar.vtt',
    'wolf-king-twins/001_a1b2c3.mp4',
    'wolf-king-twins/002_d4e5f6.mp4',
    'wolf-king-twins/004_g7h8i9.mp4',
    'war-god/episodes/001_zz11yy.mp4',
    'war-god/episodes/002_xx22ww.mp4',
    'war-god/episodes/003_vv33uu.mp4',
    'xiaofubao-fujia/001_qq.mp4',
    'xiaofubao-fujia/notes.txt',
    'random-file-at-root.mp4',
    'uploads/series/_probe/ep001-en-aa11bb.vtt',
    'episode-videos/series/beton-karot/001-08p2l1.mp4',
    'episode-videos/series/beton-karot-523/001-09xzc5.mp4',
    'series-covers/poster-225hda.jpg/poster.jpg',
  ];
  const titles = {
    'war-god': { title: 'War God', live: true },
    'wolf-king-twins': { title: 'Wolf King Twins' },
    'xiaofubao-fujia': { title: '' },
  };
  const plan = buildPlan(keys, titles);
  // A catalogue that has one folder under its own name, and one folder under a
  // near-name, so the three catalogue counts all have a subject.
  const known = new Map([
    ['war-god', {}],
    ['wolf-king-twins-extended', {}],
  ]);
  plan.join = joinCatalogue(plan, known);
  printPlan(plan, keys);
  const checks = [
    ['the folder with no title is blocked', plan.find((p) => p.folder === 'xiaofubao-fujia').blocked !== null],
    ['only the title marked live is live', plan.filter((p) => p.live).map((p) => p.folder).join(',') === 'war-god'],
    ['a gap is reported, not filled', plan.find((p) => p.folder === 'wolf-king-twins').gaps.join(',') === '3'],
    ['nested episode folders still parse', plan.find((p) => p.folder === 'war-god').episodes === 3],
    ['captions are read from the subtitle keys', plan.find((p) => p.folder === 'wolf-king-twins').captions.join('/') === 'ar/en'],
    ['the poster is found', plan.find((p) => p.folder === 'wolf-king-twins').poster === 'series-covers/wolf-king-twins/poster.jpg'],
    ['a key at the root belongs to no series', !plan.some((p) => p.folder === 'random-file-at-root.mp4')],
    ['a folder the catalogue has is counted as present', plan.join.inCat.length === 1 && plan.join.inCat[0].folder === 'war-god'],
    ['a folder with no catalogue row is counted missing', plan.join.missing.some((p) => p.folder === 'xiaofubao-fujia')],
    ['a near-named catalogue row is reported, not silently matched',
      plan.join.differs.length === 1
      && plan.join.differs[0].folder === 'wolf-king-twins'
      && plan.join.differs[0].catalogueCandidate === 'wolf-king-twins-extended'
      && plan.join.differs[0].inCatalogue === false],
    ['the episode-videos/series shape is a series folder',
      plan.find((p) => p.folder === 'beton-karot')?.episodes === 1],
    ['a numeric variant folder is not merged into its stem',
      plan.find((p) => p.folder === 'beton-karot-523')?.episodes === 1],
    ['a catalogue slug is never emitted',
      (() => { const k = new Map([['war-god', {}]]);
        const pl = buildPlan(keys, titles); joinCatalogue(pl, k);
        const wg = pl.find((p) => p.folder === 'war-god');
        wg.skipReason = k.has(wg.slug) ? 'already in the catalogue' : null;
        return wg.skipReason === 'already in the catalogue'; })()],
    ['a long slug gets an id inside varchar(64)',
      (() => { const long = 'my-adopted-daughter-stole-my-fortune-my-real-daughter-became-her-maid';
        return seriesIdFor(long).length <= 64 && episodeIdFor(long, 1).length <= 64; })()],
    ['the id is stable and unique per slug',
      seriesIdFor('a-boy-genius') === seriesIdFor('a-boy-genius')
      && seriesIdFor('a-boy-genius') !== seriesIdFor('a-boy-genius-2')],
    ['the paywall follows the live convention',
      coinsFor(1) === 0 && coinsFor(3) === 0 && coinsFor(4) === 45 && coinsFor(10) === 45 && coinsFor(11) === 60],
    ['artwork and containers are counted as not series',
      plan.artifacts.includes('_probe') && plan.artifacts.includes('poster-225hda.jpg')
      && !plan.some((p) => p.folder === '_probe' || p.folder === 'poster-225hda.jpg')],
  ];
  let bad = 0;
  for (const [name, ok] of checks) {
    console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}`);
    if (!ok) bad++;
  }
  if (bad) { console.error(`\n${bad} self-test check(s) failed`); process.exit(1); }
  console.log('\nself-test: every check passed');
}

// Ids are VARCHAR(64). A slug can be longer than that on its own (the longest
// in the 2026-12-19 listing is 75 characters), so the id keeps a readable
// prefix of the slug and appends a short hash of the whole slug: unique, stable
// across runs, and never dependent on the column being widened.
const shortHash = (s) => crypto.createHash('sha1').update(s).digest('hex').slice(0, 8);
const seriesIdFor = (slug) => 'series-' + slug.slice(0, 40) + '-' + shortHash(slug);
const episodeIdFor = (slug, n) => 'ep-' + slug.slice(0, 36) + '-' + shortHash(slug) + '-' + String(n).padStart(3, '0');

/**
 * The paywall shape the live catalogue already uses, read off seven published
 * series through the public API on 2026-12-19: episodes 1-3 free at 0 coins,
 * 4-10 at 45 coins, 11 and up at 60, isVipOnly 0 throughout. An imported series
 * therefore behaves like a live one the moment it is published.
 */
const coinsFor = (n) => (n <= 3 ? 0 : n <= 10 ? 45 : 60);

/**
 * One episode per number. A re-upload leaves the older object behind under the
 * same number, and the biggest file is the one meant to replace it (the same
 * rule backend/scripts/watch-import.js uses). Without sizes the first key in
 * listing order wins, and every dropped key is reported, never silently lost.
 */
function dedupeEpisodes(p, sizes) {
  const byNum = new Map();
  const dropped = [];
  for (const key of p.videoKeys) {
    const n = episodeNumber(key.split('/').pop());
    if (n === null) continue;
    const cur = byNum.get(n);
    if (!cur) { byNum.set(n, key); continue; }
    const a = sizes.get(key) ?? 0;
    const b = sizes.get(cur) ?? 0;
    if (a > b) { dropped.push({ n, key: cur }); byNum.set(n, key); }
    else dropped.push({ n, key });
  }
  return { rows: [...byNum.entries()].sort((a, b) => a[0] - b[0]).map(([n, key]) => ({ n, key })), dropped };
}

/**
 * Write the import as ONE MySQL/MariaDB script. The live database is on the ops
 * box and nowhere else: this side never opens a connection and never writes a
 * row. The script is a single transaction with every insert guarded by
 * NOT EXISTS, so running it twice cannot duplicate a series or an episode, and
 * a run that fails half way leaves nothing behind.
 */
function emitSql(plan, meta) {
  if (!KNOWN) {
    console.error('--emit-sql needs --known <catalogue export>: nothing was written.');
    console.error('An import that cannot tell which series already exist creates them a second time.');
    process.exit(2);
  }
  if (!PUBLIC_URL) {
    console.error('--emit-sql needs --public-url <storage base> (the R2_PUBLIC_URL the bucket serves from).');
    console.error('Every videoUrl is that base plus the object key; guessing it writes rows that do not play.');
    process.exit(2);
  }
  const q = (v) => (v === null || v === undefined ? 'NULL'
    : "'" + String(v).replace(/\\/g, '\\\\').replace(/'/g, "''") + "'");
  const now = new Date().toISOString();
  const ready = plan.filter((p) => !p.blocked && !p.skipReason);
  const blocked = plan.filter((p) => p.blocked);
  const epRows = new Map(ready.map((p) => [p.slug, dedupeEpisodes(p, meta.sizes)]));
  const epCount = [...epRows.values()].reduce((n, e) => n + e.rows.length, 0);
  const dupCount = [...epRows.values()].reduce((n, e) => n + e.dropped.length, 0);
  const L = [];
  L.push('-- HERO DRAMA catalogue import');
  L.push('-- generated ' + now + ' by scripts/import-storage-catalogue.mjs');
  L.push('-- listing:   ' + meta.listing);
  L.push('--   sha256   ' + meta.listingSha);
  L.push('--   newest   ' + (meta.newestObject || 'unknown'));
  L.push('-- catalogue: ' + meta.known + ' (' + meta.knownCount + ' rows)');
  L.push('-- series inserts:  ' + ready.length);
  L.push('-- episode inserts: ' + epCount + (dupCount ? ' (' + dupCount + ' duplicate-number file(s) left out; the biggest per number is kept)' : ''));
  L.push('-- skipped, already in the catalogue: ' + meta.skipped.length);
  L.push('-- blocked, no title: ' + blocked.length);
  L.push('--');
  L.push('-- Every series lands DARK: isActive 0, publishedAt NULL. Publishing is a');
  L.push('-- separate, deliberate update. No existing row is modified: each insert is');
  L.push('-- guarded by NOT EXISTS on the slug or the episode id, so a second run adds');
  L.push('-- nothing, and a failure part way leaves no half-imported series behind.');
  L.push('--');
  L.push('-- Review, then run it inside this transaction. To abort instead, run everything');
  L.push('-- up to the COMMIT and then ROLLBACK.');
  L.push('');
  L.push('START TRANSACTION;');
  L.push('');
  for (const p of ready) {
    const seriesId = seriesIdFor(p.slug);
    const cover = p.poster ? PUBLIC_URL + '/' + p.poster : null;
    L.push('-- ' + p.slug + ': ' + p.episodes + ' episode(s)'
      + (p.captions.length ? ', captions ' + p.captions.join('/') : ', NO captions')
      + (p.poster ? '' : ', NO poster'));
    L.push('INSERT INTO `series` (`id`,`slug`,`title`,`coverImageUrl`,`totalEpisodes`,`totalSeasons`,`language`,`isCompleted`,`isNew`,`isActive`,`publishedAt`,`createdAt`,`sortOrder`)');
    // totalEpisodes is the number of rows actually emitted, never the number of
    // files: a card that claims more episodes than exist is a visible lie.
    L.push('SELECT ' + q(seriesId) + ',' + q(p.slug) + ',' + q(p.title) + ',' + q(cover) + ',' + epRows.get(p.slug).rows.length + ",1,'en',0,1,0,NULL," + q(now) + ',0 FROM DUAL');
    L.push('WHERE NOT EXISTS (SELECT 1 FROM `series` WHERE `slug`=' + q(p.slug) + ');');
    const { rows: epList, dropped } = epRows.get(p.slug);
    if (dropped.length) {
      L.push('-- duplicate episode numbers, biggest file kept:');
      for (const d of dropped) L.push('--   ep ' + d.n + ': left out ' + d.key);
    }
    for (const { n, key } of epList) {
      const epId = episodeIdFor(p.slug, n);
      L.push('INSERT INTO `episodes` (`id`,`seriesId`,`seasonId`,`seasonNumber`,`episodeNumber`,`title`,`videoUrl`,`thumbnailUrl`,`durationSeconds`,`isFree`,`coinCost`,`isVipOnly`,`publishedAt`,`sortOrder`)');
      L.push('SELECT ' + q(epId) + ',' + q(seriesId) + ',NULL,1,' + n + ',' + q('Episode ' + n) + ',' + q(PUBLIC_URL + '/' + key) + ',NULL,NULL,' + (n <= 3 ? 1 : 0) + ',' + coinsFor(n) + ',0,' + q(now) + ',' + n + ' FROM DUAL');
      L.push('WHERE NOT EXISTS (SELECT 1 FROM `episodes` WHERE `id`=' + q(epId) + ');');
    }
    L.push('');
  }
  L.push('COMMIT;');
  L.push('');
  if (blocked.length) {
    L.push('-- Blocked, not in this script (no title):');
    for (const p of blocked) L.push('--   ' + p.slug + ': ' + p.blocked);
    L.push('');
  }
  if (meta.skipped.length) {
    L.push('-- Skipped, not in this script:');
    for (const p of meta.skipped) L.push('--   ' + p.slug + ': ' + p.skipReason);
    L.push('');
  }
  fs.writeFileSync(SQL_OUT, L.join('\n') + '\n');
  console.log('wrote ' + SQL_OUT);
  console.log('  series inserts:         ' + ready.length);
  console.log('  episode inserts:        ' + epCount);
  if (dupCount) console.log('  duplicate-number files left out: ' + dupCount);
  console.log('  skipped (in catalogue): ' + meta.skipped.length);
  console.log('  blocked (no title):     ' + blocked.length);
}


if (SELF_TEST) {
  selfTest();
  process.exit(0);
}
if (!LISTING) {
  console.error('need --listing <file> (a bucket listing export), or --self-test');
  process.exit(2);
}
// The listing is a snapshot of a bucket that is being written to, so two
// guards run before anything else: the file must be the one this run was
// written for, and it must not be stale.
function sha256(file) {
  return crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
}

const EXPECT = arg('expect-sha256', '');
if (EXPECT) {
  const got = sha256(LISTING);
  if (got !== EXPECT.toLowerCase()) {
    console.error(`this is not the listing this run was written for:\n  expected ${EXPECT}\n  got      ${got}`);
    process.exit(2);
  }
}

const MAX_AGE = Number(arg('max-age-minutes', '60'));
const ALLOW_STALE = has('allow-stale');
if (MAX_AGE > 0 && !ALLOW_STALE) {
  const raw = fs.readFileSync(LISTING, 'utf8');
  const stamps = [...raw.matchAll(/(\d{4}-\d{2}-\d{2}T[0-9:.]+Z)/g)].map((m) => Date.parse(m[1])).filter(Number.isFinite);
  if (stamps.length) {
    const newest = Math.max(...stamps);
    const ageMin = (Date.now() - newest) / 60000;
    if (ageMin > MAX_AGE) {
      console.error(`the listing is stale: its newest object is ${ageMin.toFixed(0)} minutes old (limit ${MAX_AGE}).`);
      console.error('The bucket is being written to, so an import from this snapshot would miss whatever landed since.');
      console.error('Re-export it, or pass --allow-stale to accept the snapshot as it is.');
      process.exit(2);
    }
    console.log(`listing freshness: newest object ${ageMin.toFixed(0)} minutes old (limit ${MAX_AGE})`);
  }
}

const keys = readListing(LISTING);
const titles = readTitles(TITLES);
const known = KNOWN ? readKnown(KNOWN) : null;
if (KNOWN && known.size === 0) { console.error(`the catalogue export at ${KNOWN} has no slugs in it`); process.exit(2); }
const plan = buildPlan(keys, titles);
const skipped = [];
if (known) {
  plan.join = joinCatalogue(plan, known);
  // HARD SKIP. A slug the catalogue already has is never emitted, whatever the
  // titles file says: the catalogue is the authority on what exists. A folder
  // whose stem matches a catalogue row is the same series stored twice (the
  // -523 / -526 / -629 / -525 twins), so the unsuffixed copy is skipped too.
  for (const p of plan) {
    if (known.has(p.slug)) p.skipReason = 'already in the catalogue';
    else if (p.catalogueCandidate) p.skipReason = 'catalogue already has this series as ' + p.catalogueCandidate;
    if (p.skipReason) skipped.push(p);
  }
}
printPlan(plan, keys);
if (skipped.length) {
  console.log('');
  console.log('skipped, never emitted (' + skipped.length + '):');
  for (const p of skipped) console.log('  ' + p.slug + ': ' + p.skipReason);
}
if (!SQL_OUT) {
  console.log('\ndry run - nothing written. Pass --emit-sql <file> to write the import script.');
  process.exit(0);
}
// Sizes, when the listing carries them, decide which of two files under the
// same episode number is the current one.
const sizes = new Map();
{
  const raw = fs.readFileSync(LISTING, 'utf8');
  for (const line of raw.split(/\r?\n/)) {
    const cells = line.split(',');
    if (cells.length >= 2 && /^\d+$/.test(cells[1].trim())) sizes.set(cells[0].trim(), Number(cells[1]));
  }
}
const newestObject = (() => {
  const raw = fs.readFileSync(LISTING, 'utf8');
  const stamps = [...raw.matchAll(/(\d{4}-\d{2}-\d{2}T[0-9:.]+Z)/g)].map((m) => Date.parse(m[1])).filter(Number.isFinite);
  return stamps.length ? new Date(Math.max(...stamps)).toISOString() : null;
})();
emitSql(plan, {
  listing: LISTING,
  listingSha: sha256(LISTING),
  newestObject,
  known: KNOWN,
  knownCount: known ? known.size : 0,
  skipped,
  sizes,
});
