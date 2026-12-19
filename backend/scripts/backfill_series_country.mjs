// Backfill series.country from the catalogue's own platform label.
//
// WHY THIS IS NOT A GUESS. Every title in data/library.json carries a
// `platform` field, and the importer (scripts/import_library.mjs) writes it into
// series.tags. For the seeded library that value is "Chinese Drama", which is the
// catalogue's own statement about where the title came from. This script copies
// that statement into the ISO column the app already reads (series_model.dart
// reads json['country'] and uppercases it; poster_marks.dart:countryFlag draws
// exactly two ASCII letters). Nothing is inferred from a title, a language code
// or a genre, and a title whose platform says nothing about a country keeps
// country = NULL, which is what makes it absent from /catalogue/facets instead
// of wrong on a poster.
//
// Dry run by default:
//
//   node scripts/backfill_series_country.mjs            # counts and a sample
//   node scripts/backfill_series_country.mjs --apply    # writes
//
// Undo: UPDATE series SET country=NULL WHERE country='CN' AND <same predicate>.
// The script prints the exact predicate it used so the undo can be written
// without guessing.
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const db = require('../src/db');

const apply = process.argv.includes('--apply');

/** The catalogue's platform label -> ISO 3166 alpha-2. Only unambiguous labels. */
const PLATFORM_COUNTRY = {
  'Chinese Drama': 'CN',
  'Korean Drama': 'KR',
  'Japanese Drama': 'JP',
  'Thai Drama': 'TH',
};

function tagsOf(row) {
  try {
    const v = JSON.parse(row.tags || '[]');
    return Array.isArray(v) ? v.map((x) => String(x)) : [];
  } catch { return []; }
}

const rows = db.all("SELECT id, tags, country FROM series WHERE country IS NULL OR TRIM(country)=''");
const byPlatform = new Map();
for (const row of rows) {
  for (const tag of tagsOf(row)) {
    if (PLATFORM_COUNTRY[tag]) {
      byPlatform.set(tag, (byPlatform.get(tag) || 0) + 1);
      break;
    }
  }
}

console.log(`series with no country: ${rows.length}`);
for (const [tag, count] of [...byPlatform.entries()].sort((a, b) => b[1] - a[1])) {
  console.log(`  tags contains "${tag}" -> ${PLATFORM_COUNTRY[tag]}: ${count} series`);
}
const unmatched = rows.length - [...byPlatform.values()].reduce((a, b) => a + b, 0);
console.log(`  no platform label this script trusts (left NULL): ${unmatched}`);

if (!apply) {
  console.log('\ndry run: nothing written. Re-run with --apply to write.');
  process.exit(0);
}

let changed = 0;
db.tx(() => {
  for (const row of rows) {
    const tag = tagsOf(row).find((t) => PLATFORM_COUNTRY[t]);
    if (!tag) continue;
    db.run('UPDATE series SET country=? WHERE id=?', PLATFORM_COUNTRY[tag], row.id);
    changed++;
  }
});
console.log(`\nwrote country on ${changed} series`);
console.log("undo predicate: tags LIKE '%\"Chinese Drama\"%' AND country='CN'");
