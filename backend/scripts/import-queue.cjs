'use strict';
/**
 * The import queue's drain, owned by the importer.
 *
 * The dashboard writes a row into ops_import_requests; nothing else executes.
 * This module claims one request at a time (a conditional UPDATE, so two drains
 * cannot take the same row), runs the importer's own single-series pass, and
 * writes back what actually happened. It is CommonJS because watch-import.js is,
 * and it takes its database helpers as an argument so the suite can exercise it
 * against a real database without a running importer.
 *
 * Contract:
 *   drainImportQueue({ db: {all, get, run}, importSeries(slug) -> passResult })
 *     -> { claimed, done, refused, failed, results[] }
 *
 * Every claim ends in exactly one of done / refused / failed with a sentence in
 * `result`. A request that silently never runs is the failure mode this exists
 * to prevent, so a drain that throws still records `failed` on the row it took.
 */
const crypto = require('node:crypto');

const HEARTBEAT_KEY = 'ops.import.heartbeat';
const MAX_PER_DRAIN = 3;

const isoNow = () => new Date().toISOString();

/** What the importer's pass result says happened to one slug. */
function verdictFromResult(slug, result) {
  const r = result || {};
  const imported = (r.imported || []).find((x) => x && x.slug === slug);
  if (imported) {
    const bits = [`imported ${Number(imported.episodes || 0)} episode(s)`, `${Number(imported.subtitles || 0)} subtitle(s)`, `cover ${imported.cover ? 'yes' : 'no'}`];
    if ((imported.missing || []).length) bits.push('missing: ' + imported.missing.join(', '));
    return { status: 'done', result: bits.join(', ') };
  }
  const topup = (r.topup || []).find((x) => x && x.slug === slug);
  if (topup) {
    return { status: 'done', result: `added ${Number(topup.inserted || 0)} episode(s); ${Number(topup.after || 0)} of ${Number(topup.storage || 0)} in storage` };
  }
  const refused = (r.refused || []).find((x) => x && x.slug === slug);
  if (refused) return { status: 'refused', result: String(refused.reason || 'refused by the importer').slice(0, 500) };
  const skipped = (r.skipped || []).filter((x) => x && x.slug === slug);
  if (skipped.length) {
    const reason = String(skipped[0].reason || 'skipped');
    if (/^top-up: complete/i.test(reason)) return { status: 'done', result: reason.slice(0, 500) };
    return { status: 'refused', result: reason.slice(0, 500) };
  }
  return { status: 'failed', result: 'the pass ended without a line for this series' };
}

async function claim(db) {
  const rows = await db.all("SELECT id, seriesSlug FROM ops_import_requests WHERE status='queued' ORDER BY requestedAt ASC LIMIT 1");
  const row = rows && rows[0];
  if (!row) return null;
  const res = await db.run("UPDATE ops_import_requests SET status='running', startedAt=?, attempt=attempt+1 WHERE id=? AND status='queued'", isoNow(), row.id);
  if (!res || !res.affectedRows) return null;   // another drain took it
  return row;
}

async function finish(db, id, status, result) {
  await db.run('UPDATE ops_import_requests SET status=?, finishedAt=?, result=? WHERE id=?', status, isoNow(), String(result).slice(0, 2000), id);
}

async function heartbeat(db, extra) {
  const value = JSON.stringify({ at: isoNow(), ...extra });
  await db.run('INSERT INTO meta (`key`, value) VALUES (?, ?) ON DUPLICATE KEY UPDATE value=VALUES(value)', HEARTBEAT_KEY, value);
}

async function drainImportQueue({ db, importSeries, log = console, max = MAX_PER_DRAIN } = {}) {
  if (!db || typeof db.all !== 'function') throw new Error('drainImportQueue needs db {all,get,run}');
  if (typeof importSeries !== 'function') throw new Error('drainImportQueue needs importSeries(slug)');
  const out = { claimed: 0, done: 0, refused: 0, failed: 0, results: [] };
  for (let i = 0; i < max; i++) {
    const row = await claim(db);
    if (!row) break;
    out.claimed++;
    let verdict;
    try {
      const pass = await importSeries(row.seriesSlug);
      verdict = verdictFromResult(row.seriesSlug, pass);
    } catch (e) {
      verdict = { status: 'failed', result: String((e && e.message) || e).slice(0, 500) };
    }
    await finish(db, row.id, verdict.status, verdict.result);
    out[verdict.status] = (out[verdict.status] || 0) + 1;
    out.results.push({ id: row.id, slug: row.seriesSlug, status: verdict.status, result: verdict.result });
    if (log && log.log) log.log(`queue: ${row.seriesSlug} -> ${verdict.status}: ${verdict.result}`);
  }
  await heartbeat(db, { claimed: out.claimed, done: out.done, refused: out.refused, failed: out.failed });
  return out;
}

module.exports = { drainImportQueue, verdictFromResult, heartbeat, HEARTBEAT_KEY };
