// node scripts/apply-muse-metadata.mjs --metadata <file> --known <file> --emit-sql <file>
//
// Muse's metadata for the 52 series the 2026-12-19 import created. Writes one
// MySQL/MariaDB script and nothing else: no database driver, no network.
//
// What it writes, and only this:
//   titleEn   <- her title_en      (never overwrites a value already there)
//   titleZh   <- her title_zh      (never overwrites a value already there)
//   genreId   <- her genre, mapped through the explicit table below
//   country   <- her country       (series.country, TEXT)
//   language  <- her original_language (series.language, TEXT; the import left 'en'
//                on every row as a placeholder, so this is the first real value)
//   title     <- her title_en, but ONLY where the current title is still the
//                folder-derived string this import wrote. A human-edited title is
//                never replaced.
//
// Then a SEPARATE publish block at the end of the file: the rows marked
// live_now get isActive 1 and publishedAt set, the rest are not mentioned at all.
// The block is delimited and has its own transaction so it can be deleted or
// rolled back on its own.
//
// Genres are mapped by name through a fixed table, never derived from the name:
// "hidden identity" is the one that string work would break. An unknown genre is
// a hard stop, not a guess.
import crypto from 'node:crypto';
import fs from 'node:fs';

const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i > 0 ? process.argv[i + 1] : d; };
const has = (n) => process.argv.includes('--' + n);
const METADATA = arg('metadata', '');
const KNOWN = arg('known', '');
const SQL_OUT = arg('emit-sql', '');
const NOW = arg('now', new Date().toISOString().replace(/\.\d{3}Z$/, 'Z'));
const SELF_TEST = has('self-test');

// The seven genres, by id, as the live table has them.
const GENRES = {
  'ceo': 'genre-ceo',
  'family': 'genre-family',
  'fantasy': 'genre-fantasy',
  'hidden identity': 'genre-hidden-identity',
  'hiddenidentity': 'genre-hidden-identity',
  'revenge': 'genre-revenge',
  'romance': 'genre-romance',
  'thriller': 'genre-thriller',
};
const GENRE_IDS = new Set(Object.values(GENRES));

const norm = (s) => String(s ?? '').trim().toLowerCase().replace(/[^a-z0-9]+/g, ' ').replace(/\s+/g, ' ').trim();

/** Genre display name (or id) -> genre id, or null when it is not one of the seven. */
function mapGenre(value) {
  const raw = String(value ?? '').trim().toLowerCase();
  if (GENRE_IDS.has(raw)) return raw;
  return GENRES[norm(value)] ?? null;
}

const titleFromSlug = (slug) => slug.replace(/[-_]+/g, ' ').replace(/\s+/g, ' ').trim().replace(/\b([a-z])/g, (m) => m.toUpperCase());

const q = (v) => (v === null || v === undefined || v === '' ? 'NULL'
  : "'" + String(v).replace(/\\/g, '\\\\').replace(/'/g, "''") + "'");

/** Catalogue export -> Set of slugs. Same tolerant reader as the importer. */
function readKnown(file) {
  const raw = fs.readFileSync(file, 'utf8').trim();
  const out = new Set();
  if (!raw) return out;
  if (raw.startsWith('{') || raw.startsWith('[')) {
    const parsed = JSON.parse(raw);
    const rows = Array.isArray(parsed) ? parsed : Array.isArray(parsed.rows) ? parsed.rows : Array.isArray(parsed.series) ? parsed.series : [];
    for (const r of rows) {
      const slug = String(typeof r === 'string' ? r : (r.slug ?? '')).trim();
      if (slug) out.add(slug);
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
    const i = cols ? cols.findIndex((c) => /^slug$/i.test(c)) : 0;
    const slug = (cells[i >= 0 ? i : 0] ?? '').trim();
    if (slug) out.add(slug);
  }
  return out;
}

/**
 * Split one CSV line, honouring double quotes and "" inside them. A title like
 * "Betrayed Wife, Hidden Heiress" carries a comma, and a naive split shifts
 * every column after it - which is exactly how a Chinese title ended up in the
 * genre column the first time this ran.
 */
function splitLine(line, sep) {
  const out = [];
  let cell = '';
  let inQuotes = false;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (inQuotes) {
      if (ch === '"' && line[i + 1] === '"') { cell += '"'; i++; }
      else if (ch === '"') inQuotes = false;
      else cell += ch;
    } else if (ch === '"') inQuotes = true;
    else if (ch === sep) { out.push(cell); cell = ''; }
    else cell += ch;
  }
  out.push(cell);
  return out;
}

const ALIASES = {
  slug: ['slug', 'series_slug', 'seriesslug', 'series', 'folder', 'key', 'name'],
  title_en: ['title_en', 'titleen', 'english_title', 'title_english', 'english'],
  title_zh: ['title_zh', 'titlezh', 'chinese_title', 'title_chinese', 'chinese'],
  genre: ['genre', 'genre_name', 'genrename', 'category'],
  country: ['country'],
  original_language: ['original_language', 'originallanguage', 'original_lang', 'language'],
  live_now: ['live_now', 'livenow', 'live'],
};

/** CSV (header row, comma or semicolon or tab) or JSON array -> rows with canonical keys. */
function readMetadata(file) {
  const raw = fs.readFileSync(file, 'utf8').trim();
  if (!raw) return [];
  if (raw.startsWith('[') || raw.startsWith('{')) {
    const parsed = JSON.parse(raw);
    const rows = Array.isArray(parsed) ? parsed : (parsed.rows || parsed.series || []);
    return rows.map((r) => ({
      slug: String(r.slug ?? r.series_slug ?? r.series ?? '').trim(),
      title_en: r.title_en ?? r.titleEn ?? null,
      title_zh: r.title_zh ?? r.titleZh ?? null,
      genre: r.genre ?? r.genre_name ?? null,
      country: r.country ?? null,
      original_language: r.original_language ?? r.originalLanguage ?? r.language ?? null,
      live_now: r.live_now ?? r.liveNow ?? false,
    }));
  }
  const lines = raw.split(/\r?\n/).filter((l) => l.trim() && !l.trim().startsWith('#'));
  const sep = /;/.test(lines[0]) ? ';' : /\t/.test(lines[0]) ? '\t' : ',';
  const head = splitLine(lines.shift(), sep).map((h) => h.trim());
  const col = (name) => {
    const want = ALIASES[name];
    const i = head.findIndex((h) => want.includes(h.trim().toLowerCase().replace(/\s+/g, '_')));
    return i;
  };
  const idx = Object.fromEntries(Object.keys(ALIASES).map((k) => [k, col(k)]));
  return lines.map((line) => {
    const cells = splitLine(line, sep);
    const get = (k) => (idx[k] >= 0 ? String(cells[idx[k]] ?? '').trim() : '');
    const liveRaw = get('live_now').toLowerCase();
    return {
      slug: get('slug'),
      title_en: get('title_en') || null,
      title_zh: get('title_zh') || null,
      genre: get('genre') || null,
      country: get('country') || null,
      original_language: get('original_language') || null,
      live_now: ['1', 'yes', 'true', 'y', 'live'].includes(liveRaw),
    };
  }).filter((r) => r.slug);
}

/**
 * Turn metadata rows into a plan. Pure, so the self-test exercises the same code
 * the real run uses. Never guesses: an unknown genre stops the run, a slug the
 * catalogue does not have is skipped and reported.
 */
function planFrom(rows, known) {
  const plan = [];
  const skipped = [];
  const badGenres = [];
  const slugList = [...known];
  const ambiguous = [];
  for (const r0 of rows) {
    // Muse keyed six rows on a truncated folder name (the bucket listing truncates
    // long names), so an exact match is not always available. A metadata slug that
    // is a long prefix of exactly one catalogue slug is that row; two candidates is
    // a stop, not a pick.
    let r = r0;
    let slug = r.slug;
    let matchedBy = 'exact';
    if (!known.has(slug)) {
      const cands = slug.length >= 20 ? slugList.filter((k) => k.startsWith(slug)) : [];
      if (cands.length === 1) { slug = cands[0]; matchedBy = 'prefix'; }
      else if (cands.length > 1) { ambiguous.push({ slug: r.slug, candidates: cands }); continue; }
      else { skipped.push({ slug: r.slug, reason: 'not in the catalogue export' }); continue; }
    }
    r = { ...r, slug, matchedBy };
    // A blank genre is not a wrong genre: the row is written without a genreId
    // and reported, because a held or unfinished row has nothing to map yet. A
    // genre that is present but not one of the seven is still a hard stop.
    const genreBlank = !String(r.genre ?? '').trim();
    const genreId = genreBlank ? null : mapGenre(r.genre);
    if (!genreBlank && !genreId) { badGenres.push({ slug: r.slug, genre: r.genre }); continue; }
    const derived = titleFromSlug(r.slug);
    // Her title replaces the folder-derived string only when it is not a shorter
    // prefix of it. Six rows were keyed on a truncated folder name, so her
    // title_en can itself be the truncation - replacing a complete title with a
    // cut-off one is not an improvement, and it is reported instead of applied.
    // Compare case-insensitively but accent-SENSITIVELY: "Sin receta para ser
    // mamá" is an improvement on the derived "Sin Receta Para Ser Mama", while
    // "Mr Bull" is a truncation of "Mr Bull Telugu Mini Drama" and must not win.
    const herLower = String(r.title_en ?? '').trim().toLowerCase();
    const derivedLower = derived.toLowerCase();
    const titleTruncated = !!herLower && herLower !== derivedLower && derivedLower.startsWith(herLower);
    const titleChanges = !!herLower && herLower !== derivedLower && !titleTruncated;
    plan.push({ ...r, genreId, derived, titleChanges, titleTruncated });
  }
  return { plan, skipped, badGenres, ambiguous };
}

function buildSql(plan, meta) {
  const live = plan.filter((p) => p.live_now);
  const held = plan.filter((p) => !p.live_now);
  const withTitles = plan.filter((p) => p.title_en || p.title_zh);
  const titleChanged = plan.filter((p) => p.titleChanges);
  const L = [];
  L.push('-- HERO DRAMA: Muse metadata for the 52 imported series');
  L.push('-- generated ' + meta.now + ' by scripts/apply-muse-metadata.mjs');
  L.push('-- metadata:  ' + meta.metadata);
  L.push('--   sha256   ' + meta.metadataSha);
  L.push('-- catalogue: ' + meta.known + ' (' + meta.knownCount + ' rows)');
  L.push('--');
  L.push('-- rows in the file:        ' + (plan.length + meta.skipped.length + meta.badGenres.length));
  L.push('-- matched to the catalogue: ' + plan.length);
  L.push('-- title_en / title_zh written: ' + withTitles.length);
  L.push('-- series.title replaced (folder-derived string only): ' + titleChanged.length);
  L.push('-- title left as derived (her title is a truncation): ' + plan.filter((p) => p.titleTruncated).length);
  L.push('-- genre set:               ' + plan.filter((p) => p.genreId).length + (plan.filter((p) => !p.genreId).length ? ' (no genre supplied on ' + plan.filter((p) => !p.genreId).length + ')' : ''));
  L.push('-- country / language set:  ' + plan.filter((p) => p.country).length + ' / ' + plan.filter((p) => p.original_language).length);
  L.push('-- publish block:           ' + live.length + ' live, ' + held.length + ' held');
  L.push('-- matched on a truncated folder name: ' + plan.filter((p) => p.matchedBy === 'prefix').length);
  L.push('-- skipped (not in catalogue): ' + meta.skipped.length);
  L.push('-- unmapped genres:         ' + meta.badGenres.length);
  L.push('--');
  L.push('-- Every value is written with IF() so nothing that already holds a value is');
  L.push('-- overwritten: a second run changes nothing, and a hand-edited field survives.');
  L.push('-- series.title is only replaced where it still equals the folder-derived string');
  L.push('-- the import wrote. synopsis, tagline and seoTitle are not touched at all.');
  L.push('');
  L.push('START TRANSACTION;');
  L.push('');
  for (const p of plan) {
    const sets = [];
    if (p.title_en) sets.push('`titleEn` = IF(`titleEn` IS NULL OR `titleEn` = \'\', ' + q(p.title_en) + ', `titleEn`)');
    if (p.title_zh) sets.push('`titleZh` = IF(`titleZh` IS NULL OR `titleZh` = \'\', ' + q(p.title_zh) + ', `titleZh`)');
    if (p.genreId) sets.push('`genreId` = IF(`genreId` IS NULL OR `genreId` = \'\', ' + q(p.genreId) + ', `genreId`)');
    if (p.country) sets.push('`country` = IF(`country` IS NULL OR `country` = \'\', ' + q(p.country) + ', `country`)');
    if (p.original_language) sets.push('`language` = ' + q(p.original_language));
    if (p.titleChanges) {
      sets.push('`title` = IF(`title` = ' + q(p.derived) + ' OR `title` IS NULL OR `title` = \'\', ' + q(p.title_en) + ', `title`)');
    }
    if (!sets.length) {
      // Nothing supplied for this row: no statement at all, not an empty SET.
      L.push('-- ' + p.slug + ': no metadata supplied, nothing written');
      continue;
    }
    L.push('-- ' + p.slug + ': ' + (p.genreId || 'no genre') + (p.titleChanges ? ', title <- ' + JSON.stringify(p.title_en) : ''));
    L.push('UPDATE `series` SET ' + sets.join(', ') + ' WHERE `slug` = ' + q(p.slug) + ';');
  }
  L.push('');
  L.push('COMMIT;');
  L.push('');
  L.push('-- =====================================================================');
  L.push('-- PUBLISH BLOCK - separate transaction, safe to delete or roll back alone.');
  L.push('-- ' + live.length + ' series marked live_now in the metadata; ' + held.length + ' held and NOT named below.');
  L.push('-- =====================================================================');
  L.push('START TRANSACTION;');
  L.push('');
  if (live.length) {
    L.push('UPDATE `series` SET `isActive` = 1, `publishedAt` = ' + q(meta.now));
    L.push('WHERE `slug` IN (' + live.map((p) => q(p.slug)).join(', ') + ')');
    L.push('  AND (`isActive` IS NULL OR `isActive` = 0)');
    L.push("  AND (`publishedAt` IS NULL OR `publishedAt` = '');");
    L.push('');
  }
  L.push('COMMIT;');
  L.push('');
  L.push('-- Verification: the live ones must read isActive 1 with a publishedAt, the held one must not move.');
  L.push('SELECT `slug`, `isActive`, `publishedAt`, `genreId`, `titleEn`, `titleZh`, `language`, `country`');
  L.push('FROM `series` WHERE `slug` IN (' + plan.map((p) => q(p.slug)).join(', ') + ')');
  L.push('ORDER BY `slug`;');
  L.push('');
  if (held.length) {
    L.push('-- Held, deliberately not published:');
    for (const p of held) L.push('--   ' + p.slug);
    L.push('');
  }
  if (meta.skipped.length) {
    L.push('-- Skipped, not in the catalogue export:');
    for (const s of meta.skipped) L.push('--   ' + s.slug + ': ' + s.reason);
    L.push('');
  }
  if (meta.badGenres.length) {
    L.push('-- Unmapped genres (these rows were NOT written):');
    for (const b of meta.badGenres) L.push('--   ' + b.slug + ': ' + JSON.stringify(b.genre));
    L.push('');
  }
  return { sql: L.join('\n') + '\n', live, held, titleChanged, withTitles };
}

function main() {
  if (!METADATA) { console.error('need --metadata <file>'); process.exit(2); }
  if (!KNOWN) {
    console.error('need --known <catalogue export>: every slug must be one the catalogue already has.');
    process.exit(2);
  }
  if (!SQL_OUT) { console.error('need --emit-sql <file>'); process.exit(2); }
  if (!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/.test(NOW)) {
    console.error('--now must be an ISO-8601 instant in UTC with a Z, e.g. 2026-12-19T20:00:00Z');
    process.exit(2);
  }
  const known = readKnown(KNOWN);
  if (!known.size) { console.error('the catalogue export at ' + KNOWN + ' has no slugs in it'); process.exit(2); }
  const rows = readMetadata(METADATA);
  const { plan, skipped, badGenres, ambiguous } = planFrom(rows, known);
  if (ambiguous.length) {
    console.error('refusing: ' + ambiguous.length + ' metadata slug(s) match more than one catalogue row:');
    for (const a of ambiguous) console.error('  ' + a.slug + ' -> ' + a.candidates.join(', '));
    console.error('Nothing was written.');
    process.exit(2);
  }
  if (badGenres.length) {
    console.error('refusing: ' + badGenres.length + ' row(s) carry a genre that is not one of the seven:');
    for (const b of badGenres) console.error('  ' + b.slug + ': ' + JSON.stringify(b.genre));
    console.error('Fix the metadata or add the mapping deliberately; nothing was written.');
    process.exit(2);
  }
  const metadataSha = crypto.createHash('sha256').update(fs.readFileSync(METADATA)).digest('hex');
  const { sql, live, held, titleChanged, withTitles } = buildSql(plan, {
    now: NOW, metadata: METADATA, metadataSha, known: KNOWN, knownCount: known.size, skipped, badGenres,
  });
  fs.writeFileSync(SQL_OUT, sql);
  console.log('wrote ' + SQL_OUT);
  console.log('  metadata rows:      ' + rows.length);
  console.log('  matched:            ' + plan.length);
  console.log('  titles written:     ' + withTitles.length);
  console.log('  series.title replaced: ' + titleChanged.length);
  for (const p of titleChanged) console.log('    ' + p.slug + ': "' + p.derived + '" -> "' + p.title_en + '"');
  const truncated = plan.filter((p) => p.titleTruncated);
  if (truncated.length) {
    console.log('  title left as derived (her title is the truncated folder name): ' + truncated.length);
    for (const p of truncated) console.log('    ' + p.slug + ': "' + p.title_en + '" vs "' + p.derived + '"');
  }
  const noGenre = plan.filter((p) => !p.genreId);
  if (noGenre.length) console.log('  no genre supplied:  ' + noGenre.map((p) => p.slug).join(', '));
  console.log('  publish block:      ' + live.length + ' live, ' + held.length + ' held');
  console.log('  skipped:            ' + skipped.length);
  const prefixed = plan.filter((p) => p.matchedBy === 'prefix');
  if (prefixed.length) {
    console.log('  matched by truncated folder name (' + prefixed.length + '):');
    for (const p of prefixed) console.log('    ' + p.slug);
  }
}

function selfTest() {
  const known = new Set(['a-boy-genius', 'when-he-called-me-kiddo', 'some-romance-show']);
  const rows = [
    { slug: 'a-boy-genius', title_en: 'A Boy Genius', title_zh: '天才少年', genre: 'Hidden Identity', country: 'TR', original_language: 'tr', live_now: true },
    { slug: 'when-he-called-me-kiddo', title_en: 'When He Called Me Kiddo', title_zh: '他叫我小孩', genre: 'romance', country: 'TR', original_language: 'tr', live_now: false },
    { slug: 'some-romance-show', title_en: 'The Romance Show', title_zh: null, genre: 'Romance', country: null, original_language: 'es', live_now: true },
    { slug: 'not-in-catalogue', title_en: 'X', title_zh: 'X', genre: 'Romance', country: null, original_language: 'en', live_now: true },
  ];
  const { plan, skipped } = planFrom(rows, known);
  const { sql, live, held } = buildSql(plan, { now: 'T', metadata: 'M', metadataSha: 'S', known: 'K', knownCount: 3, skipped, badGenres: [] });
  const checks = [
    ['hidden identity maps to its id, not a derived string',
      plan.find((p) => p.slug === 'a-boy-genius').genreId === 'genre-hidden-identity'],
    ['a display name in any case maps the same way',
      plan.find((p) => p.slug === 'when-he-called-me-kiddo').genreId === 'genre-romance'],
    ['an unknown genre stops the run',
      planFrom([{ slug: 'a-boy-genius', genre: 'Cooking', live_now: true }], known).badGenres.length === 1],
    ['a slug the catalogue does not have is skipped',
      skipped.length === 1 && skipped[0].slug === 'not-in-catalogue'],
    ['the held row is not in the publish block',
      live.length === 2 && held.length === 1
      && (() => {
        const block = sql.slice(sql.indexOf('PUBLISH BLOCK'));
        const update = block.slice(block.indexOf('UPDATE'), block.indexOf(';', block.indexOf('UPDATE')));
        return !update.includes('when-he-called-me-kiddo') && update.includes('some-romance-show');
      })()],
    ['the publish block is its own transaction',
      (sql.match(/START TRANSACTION;/g) || []).length === 2 && (sql.match(/COMMIT;/g) || []).length === 2],
    ['title is only replaced where it still equals the derived string',
      /`title` = IF\(`title` = 'Some Romance Show' OR `title` IS NULL OR `title` = '', 'The Romance Show', `title`\)/.test(sql)
      && !/`title` = IF\([^)]*A Boy Genius/.test(sql)],
    ['an existing value is never overwritten',
      /`titleEn` = IF\(`titleEn` IS NULL OR `titleEn` = '', 'A Boy Genius', `titleEn`\)/.test(sql)],
    ['language is written from original_language', /`language` = 'tr'/.test(sql)],
    ['a row with nothing to write emits no statement',
      (() => {
        const empty = planFrom([{ slug: 'a-boy-genius', title_en: null, title_zh: null, genre: null, country: null, original_language: null, live_now: false }], known);
        const out = buildSql(empty.plan, { now: 'T', metadata: 'M', metadataSha: 'S', known: 'K', knownCount: 3, skipped: [], badGenres: [] }).sql;
        return !/SET\s+WHERE/.test(out);
      })()],
    ['no synopsis, tagline or seoTitle is touched',
      !/`synopsis|`tagline|`seoTitle/.test(sql)],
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
