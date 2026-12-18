'use strict';
/**
 * Migration runner for MySQL (WS0).
 *
 * Schema changes are ordered .sql files in backend/migrations/, applied once
 * and recorded in schema_migrations. Files are applied in filename order.
 *
 * Unlike SQLite, MySQL cannot roll back DDL: a CREATE TABLE commits itself.
 * So the runner records progress per FILE and, if a file fails, reports the
 * exact statement index that broke. Write one change per file and keep each
 * file small; that is the only real protection DDL gives you here.
 *
 * Rules for a new migration:
 *   - numbered after the last file, one change per file;
 *   - never edit a file that already shipped (it is recorded as applied);
 *   - plain SQL, one statement per `;`, no triggers or procedures;
 *   - use IF NOT EXISTS on CREATE TABLE so a re-run against a database that
 *     already has the table is harmless.
 */
const fs = require('node:fs');
const path = require('node:path');

const MIGRATIONS_DIR = path.join(__dirname, '..', 'migrations');

/** Split a .sql file into statements, ignoring `;` inside quotes and `--` comments. */
function splitStatements(sql) {
  const out = [];
  let cur = '';
  let quote = null;
  let inLineComment = false;
  let inBlockComment = false;
  for (let i = 0; i < sql.length; i++) {
    const ch = sql[i];
    const next = sql[i + 1];
    if (inLineComment) { if (ch === '\n') inLineComment = false; cur += ch; continue; }
    if (inBlockComment) { if (ch === '*' && next === '/') { inBlockComment = false; i++; } continue; }
    if (!quote) {
      if (ch === '-' && next === '-') { inLineComment = true; cur += ch; continue; }
      if (ch === '/' && next === '*') { inBlockComment = true; i++; continue; }
    }
    if (quote) {
      if (ch === '\\') { cur += ch + (next || ''); i++; continue; }
      if (ch === quote) {
        if (next === quote) { cur += ch + ch; i++; continue; } // '' escape
        quote = null;
      }
      cur += ch;
      continue;
    }
    if (ch === "'" || ch === '"' || ch === '`') { quote = ch; cur += ch; continue; }
    if (ch === ';') { const s = cur.trim(); if (s) out.push(s); cur = ''; continue; }
    cur += ch;
  }
  const last = cur.trim();
  if (last) out.push(last);
  return out;
}

async function ensureTable(db) {
  await db.run(`CREATE TABLE IF NOT EXISTS schema_migrations(
    version VARCHAR(191) PRIMARY KEY,
    appliedAt VARCHAR(40) NOT NULL,
    statements INT NOT NULL DEFAULT 0
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci`);
}

async function appliedVersions(db) {
  await ensureTable(db);
  return db.all('SELECT version, appliedAt, statements FROM schema_migrations ORDER BY version');
}

/**
 * Apply every pending migration. Returns the list applied in this call.
 * Safe to call on every boot: an already-applied file is skipped by name.
 */
async function runMigrations(db, { dir = MIGRATIONS_DIR, log = console } = {}) {
  await ensureTable(db);
  const done = new Set((await db.all('SELECT version FROM schema_migrations')).map((r) => r.version));
  let files = [];
  try { files = fs.readdirSync(dir).filter((f) => f.endsWith('.sql')).sort(); }
  catch (e) { log.warn(`[migrate] no migrations directory at ${dir}: ${e.message}`); return []; }
  const applied = [];
  for (const file of files) {
    if (done.has(file)) continue;
    const statements = splitStatements(fs.readFileSync(path.join(dir, file), 'utf8'));
    for (let i = 0; i < statements.length; i++) {
      try {
        await db.run(statements[i]);
      } catch (e) {
        const preview = statements[i].replace(/\s+/g, ' ').slice(0, 160);
        throw new Error(`migration ${file} failed at statement ${i + 1}/${statements.length}: ${e.message}\n  SQL: ${preview}`);
      }
    }
    await db.run('INSERT INTO schema_migrations(version, appliedAt, statements) VALUES(?,?,?)',
      file, new Date().toISOString(), statements.length);
    applied.push(file);
    log.log(`[migrate] applied ${file} (${statements.length} statements)`);
  }
  return applied;
}

module.exports = { runMigrations, appliedVersions, splitStatements, MIGRATIONS_DIR };
