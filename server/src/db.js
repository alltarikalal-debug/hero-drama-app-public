'use strict';
/**
 * Data layer for the Cloudflare Workers build.
 *
 * The Node build used `node:sqlite` (DatabaseSync), whose API is SYNCHRONOUS.
 * Cloudflare D1's API is async-only, and routes.js has ~350 synchronous DB call
 * sites plus 13 transaction blocks that read and write inside the same atomic
 * section — rewriting those to async/await would have put the coin ledger at
 * risk for no benefit. Durable Object SQLite storage is the same SQLite dialect
 * with a synchronous API (ctx.storage.sql.exec) and real transactions
 * (ctx.storage.transactionSync), so this file keeps the exact same surface:
 *
 *   const { all, get, run, tx, DB_PATH } = require('./db');
 *
 * Nothing above this file changed. What changed is where the bytes live.
 */
const DB_PATH = '/data/app.db';

let STORAGE = null;

/** Bound once per Durable Object instance, before any request is handled. */
function setStorage(storage) {
  STORAGE = storage;
}

function store() {
  if (!STORAGE) throw new Error('db: storage not initialised (setStorage was not called)');
  return STORAGE;
}

// DO SQL bindings accept null, number, bigint, string, ArrayBuffer/ArrayBufferView.
// The Node code sometimes passes undefined or a boolean; normalise both so a
// missing optional field cannot throw a binding-type error mid-request.
function bind(args) {
  return args.map((v) => {
    if (v === undefined) return null;
    if (typeof v === 'boolean') return v ? 1 : 0;
    if (v instanceof Date) return v.toISOString();
    return v;
  });
}

const all = (sql, ...p) => store().sql.exec(sql, ...bind(p)).toArray();
const get = (sql, ...p) => {
  const rows = store().sql.exec(sql, ...bind(p)).toArray();
  return rows.length ? rows[0] : undefined;
};
const run = (sql, ...p) => {
  const cursor = store().sql.exec(sql, ...bind(p));
  return { changes: cursor.rowsWritten };
};
/** Run fn inside a single transaction (all-or-nothing), same contract as before. */
function tx(fn) {
  return store().transactionSync(fn);
}
/** Multi-statement DDL helper (migrations only). */
function exec(sql) {
  store().sql.exec(sql);
}

module.exports = { db: { exec }, all, get, run, tx, DB_PATH, setStorage, store };
