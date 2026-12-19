// node scripts/topup-storage-episodes.mjs --listing <file> --known <file> --public-url <base> --emit-sql <file>
//
// Second half of the 2026-12-19 import. Four series exist in the catalogue under
// a suffixed slug (la-signature-578, le-milliardaire-incognito-471,
// le-prix-du-mepris-or-et-sang-626, le-prix-du-silence-631) with their episode
// rows already in place - number, paywall, duration, thumbnail - and an empty
// videoUrl, while the actual files sit in the unsuffixed folder. This script
// links those files to the rows that already exist.
//
// What it will NOT do, because getting any of it wrong is worse than doing
// nothing:
//   - it never creates a series row. There is no INSERT INTO `series` in the
//     output and the script fails its own self-test if one appears.
//   - it never creates an episode row. Every statement is an UPDATE against the
//     series row found BY SLUG at run time, so a slug the catalogue does not
//     have updates nothing at all.
//   - it never touches a row that already has a videoUrl: the WHERE clause
//     requires videoUrl to be NULL or empty, so a second run changes nothing and
//     a hand-fixed row is never overwritten.
//   - it never changes paywall, duration, title, thumbnail or publish state.
//     videoUrl is the only column in the SET clause.
//
// Same guards as the importer: the listing must match --expect-sha256 when
// given, must not be older than --max-age-minutes, and every slug it works on
// must be in the --known catalogue export. No database driver: the output is
// one SQL file for ops to review and run inside a transaction.
//
//   node scripts/topup-storage-episodes.mjs --self-test
import crypto from 'node:crypto';
import fs from 'node:fs';

const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i > 0 ? process.argv[i + 1] : d; };
const has = (n) => process.argv.includes('--' + n);
const LISTING = arg('listing', '');
const KNOWN = arg('known', '');
const SQL_OUT = arg('emit-sql', '');
const PUBLIC_URL = String(arg('public-url', '')).replace(/\/+$/, '');
const EXPECT = arg('expect-sha256', '');
const MAX_AGE = Number(arg('max-age-minutes', '60'));
const ALLOW_STALE = has('allow-stale');
const SELF_TEST = has('self-test');

const VIDEO_EXT = /\.(mp4|m4v|mov|webm|mkv)$/i;

const sha256 = (file) => crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');

/** Keys from a listing: one per line, first field, header row skipped. */
function readListing(file) {
  const raw = fs.readFileSync(file, 'utf8').trim();
  if (!raw) return [];
  if (raw.startsWith('{') || raw.startsWith('[')) {
    const parsed = JSON.parse(raw);
    const rows = Array.isArray(parsed) ? parsed
      : Array.isArray(parsed.Contents) ? parsed.Contents
        : Array.isArray(parsed.keys) ? parsed.keys : [];
    return rows.map((r) => (typeof r === 'string' ? r : String(r.key ?? r.Key ?? ''))).filter(Boolean);
  }
  return raw.split(/\r?\n/).map((line) => {
    const t = line.trim();
    if (!t || t.startsWith('#')) return '';
    const first = t.split(/[,\t ]+/)[0];
    if (/^(key|name|object|path)$/i.test(first)) return '';
    return first;
  }).filter(Boolean);
}

/** Catalogue export -> Map<slug, {episodeCount}>. CSV with a header, or JSON. */
function readKnown(file) {
  const raw = fs.readFileSync(file, 'utf8').trim();
  const out = new Map();
  if (!raw) return out;
  if (raw.startsWith('{') || raw.startsWith('[')) {
    const parsed = JSON.parse(raw);
    const rows = Array.isArray(parsed) ? parsed : Array.isArray(parsed.rows) ? parsed.rows : Array.isArray(parsed.series) ? parsed.series : [];
    for (const r of rows) {
      if (typeof r === 'string') { out.set(r.trim(), { episodeCount: null }); continue; }
      const slug = String(r.slug ?? '').trim();
      if (slug) out.set(slug, { episodeCount: r.episodeCount ?? r.episode_count ?? null });
    }
    return out;
  }
  const lines = raw.split(/\r?\n/).filter((l) => l.trim() && !l.trim().startsWith('#'));
  let cols = null;
  if (lines.length && /[,;\t]/.test(lines[0]) && /slug/i.test(lines[0])) {
    cols = lines.shift().split(/[,;\t]/).map((h) => h.trim());
  }
  for (const line of lines) {
    const cells = line.split(/[,;\t]/);
    let slug = (cells[0] ?? '').trim();
    let count = null;
    if (cols) {
      const si = cols.findIndex((c) => /^slug$/i.test(c));
      const ci = cols.findIndex((c) => /^episodecount$/i.test(c));
      slug = (cells[si >= 0 ? si : 0] ?? '').trim();
      if (ci >= 0 && /^\d+$/.test((cells[ci] ?? '').trim())) count = Number(cells[ci].trim());
    }
    if (slug) out.set(slug, { episodeCount: count });
  }
  return out;
}

/** The folder a video key belongs to, in the bucket's two series shapes. */
function folderOf(key) {
  const parts = key.split('/').filter(Boolean);
  if (parts[0] === 'episode-videos' && parts[1] === 'series') return parts[2] ?? null;
  if (parts[0] === 'series') return parts[1] ?? null;
  return null;
}

const episodeNumber = (file) => {
  const base = file.replace(/\.[^.]+$/, '');
  const m = /^(\d{1,4})(?:[_-][A-Za-z0-9-]{2,})?$/.exec(base) || /^ep(?:isode)?[_-]?(\d{1,4})/i.exec(base);
  return m ? Number(m[1]) : null;
};

/** beton-karot-523 -> beton-karot */
const stem = (s) => s.replace(/-\d{2,4}$/, '');

/**
 * Pair each folder with the catalogue row it duplicates. A folder that is in
 * the catalogue under its own name is not a twin: it needs no top-up.
 */
function pairTwins(keys, known, sizes) {
  const byStem = new Map();
  for (const slug of known.keys()) {
    const k = stem(slug);
    if (!byStem.has(k)) byStem.set(k, []);
    byStem.get(k).push(slug);
  }
  const folders = new Map();
  for (const key of keys) {
    const folder = folderOf(key);
    if (!folder || !VIDEO_EXT.test(key.split('/').pop())) continue;
    if (!folders.has(folder)) folders.set(folder, []);
    folders.get(folder).push(key);
  }
  const pairs = [];
  const ignored = [];
  for (const [folder, videoKeys] of [...folders].sort((a, b) => a[0].localeCompare(b[0]))) {
    if (known.has(folder)) { ignored.push({ folder, reason: 'already in the catalogue under this slug' }); continue; }
    const cands = byStem.get(stem(folder)) ?? [];
    const target = cands.find((c) => c !== folder) ?? null;
    if (!target) { ignored.push({ folder, reason: 'no catalogue row with this name' }); continue; }
    // One row per episode number, biggest file kept: the same rule the importer
    // and the bucket watcher use.
    const byNum = new Map();
    const dropped = [];
    for (const key of videoKeys) {
      const n = episodeNumber(key.split('/').pop());
      if (n === null) continue;
      const cur = byNum.get(n);
      if (!cur) { byNum.set(n, key); continue; }
      if ((sizes.get(key) ?? 0) > (sizes.get(cur) ?? 0)) { dropped.push({ n, key: cur }); byNum.set(n, key); }
      else dropped.push({ n, key });
    }
    pairs.push({
      folder,
      slug: target,
      rows: [...byNum.entries()].sort((a, b) => a[0] - b[0]).map(([n, key]) => ({ n, key })),
      dropped,
      episodeCount: known.get(target).episodeCount,
    });
  }
  return { pairs, ignored };
}

const q = (v) => (v === null || v === undefined ? 'NULL'
  : "'" + String(v).replace(/\\/g, '\\\\').replace(/'/g, "''") + "'");

/** Build the SQL text. Pure: takes the pairs, returns a string. */
function buildSql(pairs, meta) {
  const L = [];
  const toUpdate = pairs.reduce((n, p) => n + p.rows.filter((r) => p.episodeCount === null || r.n <= p.episodeCount).length, 0);
  const beyond = pairs.flatMap((p) => p.rows.filter((r) => p.episodeCount !== null && r.n > p.episodeCount).map((r) => ({ slug: p.slug, n: r.n, key: r.key })));
  L.push('-- HERO DRAMA episode top-up: link files to episode rows that already exist');
  L.push('-- generated ' + meta.now + ' by scripts/topup-storage-episodes.mjs');
  L.push('-- listing:   ' + meta.listing);
  L.push('--   sha256   ' + meta.listingSha);
  L.push('--   newest   ' + (meta.newest || 'unknown'));
  L.push('-- catalogue: ' + meta.known + ' (' + meta.knownCount + ' rows)');
  L.push('--');
  L.push('-- series paired:   ' + pairs.length);
  L.push('-- episodes updated: ' + toUpdate);
  L.push('-- files beyond the catalogue episode count (NOT emitted): ' + beyond.length);
  L.push('--');
  L.push('-- This file contains no insert statement. It creates no series and no episode. Each');
  L.push('-- statement finds its series row by slug at run time, so a slug the catalogue');
  L.push('-- does not have updates nothing. videoUrl is the only column changed, and only');
  L.push('-- where it is still NULL or empty, so a second run is a no-op.');
  L.push('');
  L.push('START TRANSACTION;');
  L.push('');
  for (const p of pairs) {
    L.push('-- ' + p.slug + ': ' + p.rows.length + ' file(s) for a series the catalogue says has ' + (p.episodeCount ?? 'an unknown number of') + ' episode(s)');
    for (const { n, key } of p.rows) {
      if (p.episodeCount !== null && n > p.episodeCount) {
        L.push('--   ep ' + n + ': the catalogue has no row for it, not emitted (' + key + ')');
        continue;
      }
      L.push('UPDATE `episodes` e JOIN `series` s ON s.`id` = e.`seriesId`');
      L.push('SET e.`videoUrl` = ' + q(PUBLIC_URL + '/' + key));
      L.push('WHERE s.`slug` = ' + q(p.slug) + ' AND e.`episodeNumber` = ' + n
        + " AND (e.`videoUrl` IS NULL OR TRIM(e.`videoUrl`) = '');");
    }
    for (const d of p.dropped) L.push('--   ep ' + d.n + ': duplicate file left out, biggest kept (' + d.key + ')');
    L.push('');
  }
  L.push('COMMIT;');
  L.push('');
  L.push('-- After the COMMIT, this must read one row per series with every episode linked:');
  L.push('SELECT s.`slug`, COUNT(*) AS episodes,');
  L.push("       SUM(CASE WHEN e.`videoUrl` IS NOT NULL AND TRIM(e.`videoUrl`) <> '' THEN 1 ELSE 0 END) AS with_media");
  L.push('FROM `series` s JOIN `episodes` e ON e.`seriesId` = s.`id`');
  L.push('WHERE s.`slug` IN (' + pairs.map((p) => q(p.slug)).join(', ') + ')');
  L.push('GROUP BY s.`slug`;');
  L.push('');
  if (beyond.length) {
    L.push('-- Files with no catalogue row, for a decision, not an insert:');
    for (const b of beyond) L.push('--   ' + b.slug + ' ep ' + b.n + ': ' + b.key);
    L.push('');
  }
  return { sql: L.join('\n') + '\n', toUpdate, beyond };
}

function main() {
  if (!LISTING) { console.error('need --listing <file>'); process.exit(2); }
  if (!KNOWN) {
    console.error('need --known <catalogue export>: this script only touches series the catalogue already has.');
    process.exit(2);
  }
  if (!SQL_OUT) { console.error('need --emit-sql <file>'); process.exit(2); }
  if (!PUBLIC_URL) {
    console.error('need --public-url <storage base>: every videoUrl is that base plus the object key.');
    process.exit(2);
  }
  if (EXPECT) {
    const got = sha256(LISTING);
    if (got !== EXPECT.toLowerCase()) {
      console.error('this is not the listing this run was written for:\n  expected ' + EXPECT + '\n  got      ' + got);
      process.exit(2);
    }
  }
  const raw = fs.readFileSync(LISTING, 'utf8');
  const stamps = [...raw.matchAll(/(\d{4}-\d{2}-\d{2}T[0-9:.]+Z)/g)].map((m) => Date.parse(m[1])).filter(Number.isFinite);
  const newest = stamps.length ? Math.max(...stamps) : null;
  if (MAX_AGE > 0 && !ALLOW_STALE && newest) {
    const ageMin = (Date.now() - newest) / 60000;
    if (ageMin > MAX_AGE) {
      console.error('the listing is stale: its newest object is ' + ageMin.toFixed(0) + ' minutes old (limit ' + MAX_AGE + ').');
      console.error('Re-export it, or pass --allow-stale to accept the snapshot as it is.');
      process.exit(2);
    }
    console.log('listing freshness: newest object ' + ageMin.toFixed(0) + ' minutes old (limit ' + MAX_AGE + ')');
  }
  const sizes = new Map();
  for (const line of raw.split(/\r?\n/)) {
    const cells = line.split(',');
    if (cells.length >= 2 && /^\d+$/.test(cells[1].trim())) sizes.set(cells[0].trim(), Number(cells[1]));
  }
  const keys = readListing(LISTING);
  const known = readKnown(KNOWN);
  if (!known.size) { console.error('the catalogue export at ' + KNOWN + ' has no slugs in it'); process.exit(2); }
  const { pairs, ignored } = pairTwins(keys, known, sizes);
  const { sql, toUpdate, beyond } = buildSql(pairs, {
    now: new Date().toISOString(),
    listing: LISTING,
    listingSha: sha256(LISTING),
    newest: newest ? new Date(newest).toISOString() : null,
    known: KNOWN,
    knownCount: known.size,
  });
  if (/INSERT\s+INTO/i.test(sql)) {
    console.error('refusing: the generated SQL contains an insert statement. This script must never create a row.');
    process.exit(1);
  }
  fs.writeFileSync(SQL_OUT, sql);
  console.log('wrote ' + SQL_OUT);
  console.log('  series paired:    ' + pairs.length);
  for (const p of pairs) console.log('    ' + p.folder + ' -> ' + p.slug + ' (' + p.rows.length + ' file(s), catalogue says ' + p.episodeCount + ')');
  console.log('  episodes updated: ' + toUpdate);
  console.log('  beyond the catalogue count, not emitted: ' + beyond.length);
  console.log('  folders left alone: ' + ignored.length);
}

/** Synthetic check: the pairing, the no-INSERT rule, and the count ceiling. */
function selfTest() {
  const keys = [
    'episode-videos/series/la-signature/001-aaaaaa.mp4',
    'episode-videos/series/la-signature/002-bbbbbb.mp4',
    'episode-videos/series/la-signature/011-cccccc.mp4',
    'episode-videos/series/la-signature-578/001-dddddd.mp4',
    'episode-videos/series/a-boy-genius/001-eeeeee.mp4',
    'episode-videos/series/unknown-show/001-ffffff.mp4',
  ];
  const known = new Map([
    ['la-signature-578', { episodeCount: 10 }],
    ['a-boy-genius', { episodeCount: 30 }],
  ]);
  const sizes = new Map();
  const { pairs, ignored } = pairTwins(keys, known, sizes);
  const { sql, toUpdate, beyond } = buildSql(pairs, {
    now: 'T', listing: 'L', listingSha: 'S', newest: null, known: 'K', knownCount: 2,
  });
  const checks = [
    ['the unsuffixed folder is paired to the suffixed catalogue row',
      pairs.length === 1 && pairs[0].slug === 'la-signature-578'],
    ['a folder already in the catalogue is left alone',
      ignored.some((i) => i.folder === 'a-boy-genius')],
    ['a folder with no catalogue row is left alone',
      ignored.some((i) => i.folder === 'unknown-show')],
    ['no INSERT is ever emitted', !/INSERT\s+INTO/i.test(sql)],
    ['only videoUrl is set', /SET e\.`videoUrl` = '[^']+'/.test(sql) && !/SET[^;]*`isFree`/.test(sql)],
    ['the update requires an empty videoUrl',
      /AND \(e\.`videoUrl` IS NULL OR TRIM\(e\.`videoUrl`\) = ''\)/.test(sql)],
    ['an episode number beyond the catalogue count is reported, not emitted',
      beyond.length === 1 && beyond[0].n === 11 && toUpdate === 2],
    ['the series is found by slug at run time',
      /WHERE s\.`slug` = 'la-signature-578'/.test(sql)],
  ];
  let bad = 0;
  for (const [name, ok] of checks) {
    console.log((ok ? 'ok   ' : 'FAIL ') + name);
    if (!ok) bad++;
  }
  if (bad) { console.error('\n' + bad + ' self-test check(s) failed'); process.exit(1); }
  console.log('\nself-test: every check passed');
}

if (SELF_TEST) selfTest();
else main();
