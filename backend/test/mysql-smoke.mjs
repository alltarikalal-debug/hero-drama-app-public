// MySQL data layer smoke test (WS0).
//
// Proves the layer works against a REAL MySQL server before any route is
// ported: connection, migrations, utf8mb4 round-trip, transactions with
// rollback, and the unique constraint that protects firebaseUid.
//
// THIS SUITE DROPS EVERY TABLE IN THE TARGET DATABASE.
// It refuses to run unless DB_NAME is set and names a throwaway database.
//
// Required environment (nothing is defaulted, nothing is inherited):
//   DB_HOST     127.0.0.1
//   DB_PORT     3306
//   DB_USER     a user allowed to create and drop tables in the target database
//   DB_PASSWORD its password
//   DB_NAME     a test database, e.g. hero_drama_test_smoke
//               must match /(^|[_-])(test|smoke|scratch|ci)([_-]|$)/i
//
// Do NOT source /etc/herodrama/herodrama.env into this process: that file
// carries the production database name. The suite refuses the production name
// even if it is handed to it.
//
// Run it through bin/run-smoke.sh, which sets the environment above and
// refuses to touch the live database.
//
// Exits non-zero on the first failed check.
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import fs from 'node:fs';

const require = createRequire(import.meta.url);

const TEST_DB_PATTERN = /(^|[_-])(test|smoke|scratch|ci)([_-]|$)/i;
const LIVE_ENV_FILE = '/etc/herodrama/herodrama.env';
const PROTECTED = new Set(['herodrama_app', 'herodrama', 'mysql', 'information_schema', 'performance_schema', 'sys', 'mysql_innodb_cluster_metadata']);

const dbName = String(process.env.DB_NAME || '').trim();

function refuse(reason) {
  console.error('');
  console.error('REFUSED - this suite did not run and nothing was dropped.');
  console.error(`  ${reason}`);
  console.error('');
  console.error('  It resets the database it is pointed at. Point DB_NAME at a throwaway');
  console.error('  database such as hero_drama_test_smoke, and do not source the live env.');
  console.error('');
  process.exit(2);
}

// Refusal 1: DB_NAME must be present and must look like a test database.
if (!dbName) {
  refuse('DB_NAME is not set. This suite drops every table in the target database.');
}
if (PROTECTED.has(dbName.toLowerCase())) {
  refuse(`DB_NAME="${dbName}" is a protected database name.`);
}
if (!TEST_DB_PATTERN.test(dbName)) {
  refuse(`DB_NAME="${dbName}" does not match the test-database pattern (^|_-)(test|smoke|scratch|ci)(_-|$).`);
}

// Refusal 2: refuse when the live env has been sourced into this process.
// The live file is read only to compare names; it is never sourced here.
if (fs.existsSync(LIVE_ENV_FILE)) {
  const liveName = (fs.readFileSync(LIVE_ENV_FILE, 'utf8').match(/^\s*DB_NAME\s*=\s*"?([^"\n]+)"?/m) || [])[1];
  if (liveName && liveName.trim() === dbName) {
    refuse(`DB_NAME="${dbName}" is the production database named in ${LIVE_ENV_FILE}. The live env has been sourced into this process.`);
  }
}

// Refusal 3: say which database is about to be reset, before anything touches it.
console.log('');
console.log(`>>> ABOUT TO DROP EVERY TABLE IN DATABASE "${dbName}"`);
console.log(`>>> server ${process.env.DB_HOST || '127.0.0.1'}:${process.env.DB_PORT || '3306'} as ${process.env.DB_USER || '(unset user)'}`);
console.log('');

const db = require('../src/db.js');
const { runMigrations, appliedVersions } = require('../src/migrate.js');

// Every table the code needs, by name. Replaces the old "count = 44" check,
// which broke silently as migrations added tables.
const REQUIRED_TABLES = [
  'ad_rewards', 'arena_house_members', 'arena_ladder_rounds', 'arena_matches', 'arena_queue',
  'arena_settlements', 'arena_social_settlements', 'broadcasts', 'caption_jobs', 'caption_tracks',
  'cast_members', 'checkins', 'chest_claims', 'coin_transactions', 'countries',
  'email_verifications', 'episodes', 'episode_dubs', 'episode_hls', 'episode_progress',
  'episode_unlocks', 'events', 'faqs', 'footer_links', 'genres',
  'home_sections', 'home_section_items', 'image_ads', 'interest_signups', 'lantern_claims',
  'locales', 'mail_log', 'media_assets', 'media_audit', 'meta',
  'missions', 'mission_claims', 'notifications', 'ops_import_requests', 'orders',
  'pages', 'persons', 'push_log', 'refresh_tokens', 'reward_tasks',
  'reward_task_evidence', 'scheduled_push', 'seasons', 'series', 'series_comments',
  'series_ratings', 'settings', 'share_events', 'site_events', 'sponsors',
  'staff', 'staff_audit', 'staff_recovery_codes', 'staff_sessions', 'thief_log',
  'thief_state', 'transcode_jobs', 'translations', 'users', 'user_daily_events',
  'user_devices', 'user_reward_tasks', 'user_series', 'watch_events', 'watch_history',
  'watch_progress', 'watch_time_daily', 'wheel_spins',
];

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
    // MySQL 8.x and 5.7 are what the layer was written for; MariaDB 10/11 is
    // what production actually runs, so it passes too.
    const v = String(row.v);
    const ok = /^8\./.test(v) || /^5\.7/.test(v) || /MariaDB/i.test(v) || /^1[01]\./.test(v);
    assert.ok(ok, `unexpected server version ${v}`);
    console.log(`     server ${v} database ${row.d}`);
    assert.equal(row.d, dbName, `connected to "${row.d}" but DB_NAME is "${dbName}"`);
  });

  await check('drops the target database clean so the migration runs from zero', async () => {
    const row = await db.get('SELECT DATABASE() AS d');
    assert.equal(row.d, dbName, `about to drop "${row.d}" but DB_NAME is "${dbName}"`);
    console.log(`     dropping every table in "${row.d}"`);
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

  await check(`every table the code needs exists (${REQUIRED_TABLES.length} named tables)`, async () => {
    const rows = await db.all(
      'SELECT table_name AS t FROM information_schema.tables WHERE table_schema = DATABASE()');
    const have = new Set(rows.map((r) => r.t));
    const missing = REQUIRED_TABLES.filter((t) => !have.has(t));
    assert.equal(missing.length, 0, `missing tables: ${missing.join(', ')}`);
    assert.ok(have.has('schema_migrations'), 'schema_migrations missing');
    console.log(`     ${REQUIRED_TABLES.length} required tables present, ${have.size} in the database`);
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
} finally {
  const summary = failures.length
    ? `\nSUMMARY: passed=${passed} failed=${failures.length}\nFAILURES:\n- ${failures.join('\n- ')}`
    : `\nSUMMARY: passed=${passed} failed=0 - the MySQL data layer works`;
  console.log(summary);
  await db.close().catch(() => {});
  process.exit(failures.length ? 1 : 0);
}
