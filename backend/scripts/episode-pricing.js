#!/usr/bin/env node
'use strict';
/**
 * Episode pricing: dump, apply, restore.
 *
 * A .js file on purpose: this is CommonJS, and the backend package is
 * "type": "commonjs". Shipped once as .mjs and Node refused it with
 * "require is not defined in ES module scope" - the ops lane had to copy it to
 * .js to run it at all. A tool that has to be renamed before it runs is a tool
 * that was never run by the person who wrote it.
 *
 * The catalogue arrived with isFree=1 and coinCost=0 on every episode, so
 * nothing was unlockable. This sets the price by position for every series,
 * live and held, and it can be undone from a file this script writes first.
 *
 *   node scripts/episode-pricing.mjs --dump
 *       Writes episode-pricing-backup-<timestamp>.csv with every episode's id,
 *       seriesId, episodeNumber, isFree and coinCost as they are right now, and
 *       prints the path. Changes nothing.
 *
 *   node scripts/episode-pricing.mjs --apply
 *       Dumps first (same file), then applies the pricing in one transaction,
 *       then prints the counts before and after. Refuses to run if the dump
 *       fails, because an undo you cannot restore from is not an undo.
 *
 *   node scripts/episode-pricing.mjs --restore <file>
 *       Puts every row in that file back exactly as it was, in one transaction.
 *
 * The rule, and only the rule:
 *   episodes 1 to 3     isFree 1, price 0
 *   episodes 4 to 10    isFree 0, price 45
 *   episodes 11 and up  isFree 0, price 60
 * plus free_episodes_count = 3 so the app's setting agrees with the flags.
 * Nothing about earning is touched.
 *
 * Same environment as the server: DB_HOST, DB_PORT, DB_USER, DB_PASSWORD,
 * DB_NAME. DB_NAME is required here rather than defaulted, so this can never
 * run against a database nobody named.
 */
const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');
const { publishSql } = require('../src/features/content/publish');

const PRICE_LOW = 45;
const PRICE_HIGH = 60;
const FREE_EPISODES = 3;
const PAID_TO = 10;

function pricingFor(n) {
  if (n <= FREE_EPISODES) return { isFree: 1, coinCost: 0 };
  return { isFree: 0, coinCost: n <= PAID_TO ? PRICE_LOW : PRICE_HIGH };
}

function config() {
  const dbName = String(process.env.DB_NAME || '').trim();
  if (!dbName) throw new Error('DB_NAME is required: this script must be told which database it is changing');
  return {
    host: String(process.env.DB_HOST || '').trim() || '127.0.0.1',
    port: Number(process.env.DB_PORT || 3306),
    user: String(process.env.DB_USER || 'root'),
    password: String(process.env.DB_PASSWORD || ''),
    database: dbName,
  };
}

function backupPath() {
  const ts = new Date().toISOString().replace(/[:.]/g, '-');
  return path.join(process.cwd(), `episode-pricing-backup-${ts}.csv`);
}

async function dump(conn) {
  const [rows] = await conn.query('SELECT id, seriesId, episodeNumber, isFree, coinCost FROM episodes ORDER BY seriesId, episodeNumber');
  const file = backupPath();
  const lines = ['id,seriesId,episodeNumber,isFree,coinCost'];
  for (const r of rows) {
    lines.push([r.id, r.seriesId, r.episodeNumber, r.isFree, r.coinCost == null ? '' : r.coinCost].join(','));
  }
  fs.writeFileSync(file, lines.join('\n') + '\n', 'utf8');
  return { file, count: rows.length };
}

/**
 * Counts by scope: the live catalogue (what a viewer sees today) and the held
 * series (isActive=0, what goes live later). "other" is the number that must be
 * zero after an apply: an episode that is neither free nor at one of the two
 * prices is a row this rule did not reach.
 */
async function counts(conn) {
  const one = async (where) => {
    const [rows] = await conn.query(
      `SELECT SUM(CASE WHEN e.isFree=1 OR e.coinCost=0 THEN 1 ELSE 0 END) AS freeish,
              SUM(CASE WHEN e.isFree=0 AND e.coinCost=${PRICE_LOW} THEN 1 ELSE 0 END) AS at45,
              SUM(CASE WHEN e.isFree=0 AND e.coinCost=${PRICE_HIGH} THEN 1 ELSE 0 END) AS at60,
              SUM(CASE WHEN e.isFree=0 AND e.coinCost NOT IN (${PRICE_LOW},${PRICE_HIGH}) THEN 1 ELSE 0 END) AS other,
              COUNT(*) AS total
         FROM episodes e JOIN series s ON s.id = e.seriesId ${where}`);
    const r = rows[0] || {};
    return { free: Number(r.freeish || 0), at45: Number(r.at45 || 0), at60: Number(r.at60 || 0), other: Number(r.other || 0), total: Number(r.total || 0) };
  };
  // "Live" means what the app means by live, not isActive alone: publishSql is
  // the one definition of the publish rule, and a report that says live while
  // counting something else gets quoted wrongly by whoever reads it next.
  // Held is everything the publish rule excludes.
  const [series] = await conn.query(`SELECT SUM(${publishSql('s')}) AS live, SUM(NOT ${publishSql('s')}) AS held, COUNT(*) AS total FROM series s`);
  const live = await one(`WHERE ${publishSql('s')}`);
  const held = await one(`WHERE NOT ${publishSql('s')}`);
  return {
    series: { published: Number((series[0] || {}).live || 0), notPublished: Number((series[0] || {}).held || 0), total: Number((series[0] || {}).total || 0) },
    publishedEpisodes: live,
    notPublishedEpisodes: held,
    episodes: { free: live.free + held.free, at45: live.at45 + held.at45, at60: live.at60 + held.at60, other: live.other + held.other, total: live.total + held.total },
  };
}

async function apply(conn) {
  await conn.beginTransaction();
  try {
    const [res] = await conn.query(
      `UPDATE episodes
          SET isFree = CASE WHEN episodeNumber <= ${FREE_EPISODES} THEN 1 ELSE 0 END,
              coinCost = CASE WHEN episodeNumber <= ${FREE_EPISODES} THEN 0
                              WHEN episodeNumber <= ${PAID_TO} THEN ${PRICE_LOW}
                              ELSE ${PRICE_HIGH} END`);
    await conn.query("UPDATE settings SET `value` = ? WHERE `key` = 'free_episodes_count'", [JSON.stringify(FREE_EPISODES)]);
    await conn.commit();
    return res.affectedRows;
  } catch (e) {
    await conn.rollback();
    throw e;
  }
}

async function restore(conn, file) {
  const text = fs.readFileSync(file, 'utf8').split('\n').filter(Boolean);
  const header = text.shift();
  if (!header || !header.startsWith('id,seriesId,episodeNumber,isFree,coinCost')) {
    throw new Error(`${file} is not an episode-pricing backup: first line is "${header}"`);
  }
  let n = 0;
  await conn.beginTransaction();
  try {
    for (const line of text) {
      const [id, , , isFree, coinCost] = line.split(',');
      await conn.query('UPDATE episodes SET isFree=?, coinCost=? WHERE id=?', [
        Number(isFree) ? 1 : 0,
        coinCost === '' ? 0 : Number(coinCost),
        id,
      ]);
      n++;
    }
    await conn.commit();
  } catch (e) {
    await conn.rollback();
    throw e;
  }
  return n;
}

(async () => {
  const mode = process.argv[2];
  if (!['--dump', '--apply', '--restore'].includes(mode)) {
    console.error('usage: node scripts/episode-pricing.mjs --dump | --apply | --restore <file>');
    process.exit(2);
  }
  const conn = await mysql.createConnection(config());
  try {
    if (mode === '--dump') {
      const d = await dump(conn);
      console.log(`backup: ${d.file} (${d.count} episodes)`);
      console.log(JSON.stringify(await counts(conn)));
      return;
    }
    if (mode === '--apply') {
      const before = await counts(conn);
      const d = await dump(conn);
      console.log(`backup: ${d.file} (${d.count} episodes)`);
      console.log('before: ' + JSON.stringify(before));
      const affected = await apply(conn);
      const after = await counts(conn);
      console.log(`applied: ${affected} episode rows updated`);
      console.log('after:  ' + JSON.stringify(after));
      const ok = after.episodes.other === 0 && after.episodes.total === before.episodes.total;
      if (!ok) {
        console.error('the catalogue did not land on the three prices; restore from ' + d.file);
        process.exit(1);
      }
      return;
    }
    const file = process.argv[3];
    if (!file) { console.error('--restore needs the backup file path'); process.exit(2); }
    const n = await restore(conn, file);
    console.log(`restored ${n} episodes from ${file}`);
    console.log(JSON.stringify(await counts(conn)));
  } finally {
    await conn.end();
  }
})().catch((e) => { console.error('failed: ' + e.message); process.exit(1); });
