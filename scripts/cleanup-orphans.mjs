// node scripts/cleanup-orphans.mjs --db <path> [--apply]
// Removes rows that point at a series or an episode that no longer exists. Deleting a
// series or an episode now cascades (backend/src/routes.js), so this is for the rows that
// were left behind before that: episode progress, unlocks, comments, ratings, library
// rows, watch history, home shelf items, dubs, captions and watch events whose parent is
// gone. Dry run by default; --apply deletes them in one transaction.
//
// Coin transactions are never touched: they are the money record, and a refund or a
// purchase that refers to a deleted episode still has to reconcile.
import fs from 'node:fs';
import { DatabaseSync } from 'node:sqlite';

const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i > 0 ? process.argv[i + 1] : d; };
const APPLY = process.argv.includes('--apply');
const DB = arg('db', process.env.DB_PATH || '');
if (!DB || !fs.existsSync(DB)) { console.error('need --db <path to a hero drama sqlite file>'); process.exit(2); }

// table, the column that points at the parent, the parent table
const REFS = [
  ['episodes', 'seriesId', 'series'],
  ['episode_progress', 'seriesId', 'series'],
  ['episode_progress', 'episodeId', 'episodes'],
  ['episode_unlocks', 'episodeId', 'episodes'],
  ['episode_dubs', 'episodeId', 'episodes'],
  ['caption_tracks', 'episodeId', 'episodes'],
  ['watch_events', 'episodeId', 'episodes'],
  ['watch_history', 'seriesId', 'series'],
  ['watch_history', 'episodeId', 'episodes'],
  ['series_comments', 'seriesId', 'series'],
  ['series_ratings', 'seriesId', 'series'],
  ['user_series', 'seriesId', 'series'],
  ['home_section_items', 'seriesId', 'series'],
];

const db = new DatabaseSync(DB);
const count = (t, c, p) => db.prepare(`SELECT COUNT(*) n FROM ${t} WHERE ${c} IS NOT NULL AND ${c} <> '' AND ${c} NOT IN (SELECT id FROM ${p})`).get().n;
const del = (t, c, p) => db.prepare(`DELETE FROM ${t} WHERE ${c} IS NOT NULL AND ${c} <> '' AND ${c} NOT IN (SELECT id FROM ${p})`).run().changes;

let total = 0;
const found = [];
for (const [t, c, p] of REFS) {
  let n = 0;
  try { n = count(t, c, p); } catch (e) { console.error(`skip ${t}.${c}: ${e.message}`); continue; }
  if (!n) continue;
  found.push([t, c, p, n]);
  total += n;
  console.log(`${APPLY ? 'delete' : 'would delete'} ${n} row(s) in ${t} where ${c} is not in ${p}`);
}
if (!total) { console.log('no orphan rows'); process.exit(0); }
if (!APPLY) { console.log(`\n${total} orphan row(s). Re-run with --apply to delete them.`); process.exit(0); }
db.exec('BEGIN IMMEDIATE');
try {
  let gone = 0;
  for (const [t, c, p] of found) gone += del(t, c, p);
  db.exec('COMMIT');
  console.log(`\ndeleted ${gone} row(s)`);
} catch (e) {
  try { db.exec('ROLLBACK'); } catch { /* nothing to roll back */ }
  console.error('rollback, nothing deleted: ' + e.message);
  process.exit(1);
}
