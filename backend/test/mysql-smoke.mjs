// MySQL data layer smoke test (WS0).
//
// Proves the layer works against a REAL MySQL server before any route is
// ported: connection, migrations, utf8mb4 round-trip, transactions with
// rollback, and the unique constraint that protects firebaseUid.
//
// It drops every table in the target database first, so point it at a
// throwaway database, never at production:
//
//   DB_HOST=127.0.0.1 DB_PORT=3306 DB_USER=hero DB_PASSWORD=... \
//   DB_NAME=hero_drama_test node test/mysql-smoke.mjs
//
// Exits non-zero on the first failed check.
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
process.env.DB_NAME = process.env.DB_NAME || 'hero_drama_test';

const db = require('../src/db.js');
const { runMigrations, appliedVersions } = require('../src/migrate.js');

let passed = 0;
const failures = [];
async function check(name, fn) {
  try { await fn(); passed++; console.log(`PASS ${name}`); }
  catch (e) { failures.push(`${name}: ${e.message}`); console.log(`FAIL ${name} -- ${e.message}`); }
}

async function dropEverything() {
  const rows = await db.all(
    'SELECT table_name AS t FROM information_schema.tables WHERE table_schema = DATABASE()');
  if (!rows.length) return 0;
  await db.run('SET FOREIGN_KEY_CHECKS=0');
  for (const { t } of rows) await db.run('DROP TABLE IF EXISTS `' + t + '`');
  await db.run('SET FOREIGN_KEY_CHECKS=1');
  return rows.length;
}

try {
  await check('connects to MySQL and reports its version', async () => {
    await db.assertReachable();
    const row = await db.get('SELECT VERSION() AS v, DATABASE() AS d');
    assert.ok(row.v.startsWith('8.') || row.v.startsWith('5.7'), `unexpected version ${row.v}`);
    console.log(`     server ${row.v} database ${row.d}`);
  });

  await check('drops the target database clean so the migration runs from zero', async () => {
    const dropped = await dropEverything();
    console.log(`     dropped ${dropped} tables`);
  });

  await check('applies every migration file', async () => {
    const applied = await runMigrations(db, { log: { log: () => {}, warn: () => {} } });
    assert.ok(applied.length >= 2, `expected at least 2 migrations, got ${applied.length}`);
    const versions = await appliedVersions(db);
    assert.equal(versions.length, applied.length);
  });

  await check('a second run applies nothing (idempotent by file name)', async () => {
    const again = await runMigrations(db, { log: { log: () => {}, warn: () => {} } });
    assert.equal(again.length, 0, `re-ran ${again.join(', ')}`);
  });

  await check('all 44 application tables exist', async () => {
    const rows = await db.all(
      "SELECT table_name AS t FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name <> 'schema_migrations'");
    assert.equal(rows.length, 44, `expected 44 tables, found ${rows.length}`);
  });

  await check('episode_unlocks carries the new coinsSpent and reason columns', async () => {
    const cols = await db.all(
      "SELECT column_name AS c, is_nullable AS n, column_default AS d FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'episode_unlocks'");
    const names = cols.map((c) => c.c);
    assert.ok(names.includes('coinsSpent'), 'coinsSpent missing');
    assert.ok(names.includes('reason'), 'reason missing');
    assert.equal(cols.find((c) => c.c === 'coinsSpent').n, 'NO', 'coinsSpent must be NOT NULL');
  });

  await check('Arabic text survives the round trip (utf8mb4)', async () => {
    await db.run('INSERT INTO genres(id, slug, name, description, sortOrder) VALUES(?,?,?,?,?)',
      'genre-smoke', 'smoke', 'رومانسي', 'قصص حب تُذيب القلوب', 1);
    const row = await db.get('SELECT name, description FROM genres WHERE id=?', 'genre-smoke');
    assert.equal(row.name, 'رومانسي');
    assert.equal(row.description, 'قصص حب تُذيب القلوب');
  });

  await check('emitted id and affectedRows come back from run()', async () => {
    const info = await db.run('UPDATE genres SET sortOrder=? WHERE id=?', 7, 'genre-smoke');
    assert.equal(info.affectedRows, 1);
    const row = await db.get('SELECT sortOrder FROM genres WHERE id=?', 'genre-smoke');
    assert.equal(row.sortOrder, 7);
  });

  await check('tx() commits when the callback returns', async () => {
    await db.tx(async (t) => {
      await t.run('INSERT INTO genres(id, slug, name, sortOrder) VALUES(?,?,?,?)', 'genre-tx-ok', 'tx-ok', 'Committed', 2);
      const row = await t.get('SELECT name FROM genres WHERE id=?', 'genre-tx-ok');
      assert.equal(row.name, 'Committed');
    });
    const after = await db.get('SELECT name FROM genres WHERE id=?', 'genre-tx-ok');
    assert.equal(after.name, 'Committed', 'row missing after commit');
  });

  await check('tx() rolls back every statement when the callback throws', async () => {
    await assert.rejects(async () => {
      await db.tx(async (t) => {
        await t.run('INSERT INTO genres(id, slug, name, sortOrder) VALUES(?,?,?,?)', 'genre-tx-bad', 'tx-bad', 'Rolled back', 3);
        throw new Error('deliberate');
      });
    }, /deliberate/);
    const after = await db.get('SELECT name FROM genres WHERE id=?', 'genre-tx-bad');
    assert.equal(after, undefined, 'row survived a rolled-back transaction');
  });

  await check('the unique index on users.firebaseUid rejects a duplicate', async () => {
    await db.run('INSERT INTO users(id, firebaseUid, createdAt, updatedAt) VALUES(?,?,?,?)', 'user-a', 'fb-same', '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z');
    await assert.rejects(
      () => db.run('INSERT INTO users(id, firebaseUid, createdAt, updatedAt) VALUES(?,?,?,?)', 'user-b', 'fb-same', '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z'),
      /Duplicate entry/);
  });

  await check('a coin unlock records coinsSpent and reason', async () => {
    await db.run('INSERT INTO series(id, slug, title, createdAt) VALUES(?,?,?,?)', 'series-smoke', 'smoke-series', 'مسلسل', '2026-01-01T00:00:00Z');
    await db.run('INSERT INTO episodes(id, seriesId, episodeNumber, title) VALUES(?,?,?,?)', 'ep-smoke', 'series-smoke', 1, 'حلقة');
    await db.run('INSERT INTO episode_unlocks(userId, episodeId, createdAt, coinsSpent, reason) VALUES(?,?,?,?,?)',
      'user-a', 'ep-smoke', '2026-01-01T00:00:00Z', 30, 'coins');
    const row = await db.get('SELECT coinsSpent, reason FROM episode_unlocks WHERE userId=? AND episodeId=?', 'user-a', 'ep-smoke');
    assert.equal(row.coinsSpent, 30);
    assert.equal(row.reason, 'coins');
  });
} finally {
  const summary = failures.length
    ? `\nSUMMARY: passed=${passed} failed=${failures.length}\nFAILURES:\n- ${failures.join('\n- ')}`
    : `\nSUMMARY: passed=${passed} failed=0 — the MySQL data layer works`;
  console.log(summary);
  await db.close().catch(() => {});
  process.exit(failures.length ? 1 : 0);
}
