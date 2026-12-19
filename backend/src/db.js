'use strict';
/**
 * Data layer: MySQL (WS0).
 *
 * Everything about the server comes from the environment, so the owner's own
 * MySQL drops in without a code change:
 *
 *   DB_HOST        default 127.0.0.1
 *   DB_PORT        default 3306
 *   DB_USER        default root
 *   DB_PASSWORD    default ''
 *   DB_NAME        required in production, default hero_drama
 *   DB_SOCKET_PATH optional unix socket (overrides host/port)
 *   DB_POOL_MAX    default 10
 *   DB_CONNECT_TIMEOUT_MS default 10000
 *   DB_SSL         '1' to require TLS (self-hosted local: leave unset)
 *   DB_ALLOW_PUBLIC_KEY_RETRIEVAL
 *                  default '1'. MySQL 8 authenticates with caching_sha2_password,
 *                  which over a plain connection needs the server's public key.
 *                  Fine when the app and MySQL are on the same host or a private
 *                  network; set DB_SSL=1 (or use mysql_native_password for the
 *                  app user) when the connection crosses an untrusted network.
 *
 * The exported helpers are async on purpose. SQLite was synchronous, so every
 * call site now awaits; that conversion is the reason this file is small and
 * the rest of the port is mechanical.
 *
 *   const { all, get, run, tx } = require('./db');
 *   const rows  = await all('SELECT * FROM series WHERE genreId=?', id);
 *   const row   = await get('SELECT * FROM users WHERE id=?', id);
 *   const info  = await run('UPDATE users SET coinBalance=coinBalance+? WHERE id=?', n, id);
 *   const value = await tx(async (t) => {          // t.all / t.get / t.run
 *     const u = await t.get('SELECT * FROM users WHERE id=? FOR UPDATE', id);
 *     await t.run('UPDATE users SET coinBalance=? WHERE id=?', u.coinBalance - 5, id);
 *     return u.coinBalance - 5;
 *   });
 *
 * Inside tx() use ONLY the t.* helpers: the module-level ones use the pool and
 * would run outside the transaction.
 */
const mysql = require('mysql2/promise');
const { AsyncLocalStorage } = require('node:async_hooks');

function env(name, dflt) {
  const v = process.env[name];
  return v === undefined || v === '' ? dflt : v;
}

const config = {
  host: env('DB_HOST', '127.0.0.1'),
  port: parseInt(env('DB_PORT', '3306'), 10),
  user: env('DB_USER', 'root'),
  password: env('DB_PASSWORD', ''),
  database: env('DB_NAME', 'hero_drama'),
  socketPath: env('DB_SOCKET_PATH', '') || undefined,
  waitForConnections: true,
  connectionLimit: parseInt(env('DB_POOL_MAX', '10'), 10),
  maxIdle: parseInt(env('DB_POOL_MAX', '10'), 10),
  idleTimeout: 60000,
  connectTimeout: parseInt(env('DB_CONNECT_TIMEOUT_MS', '10000'), 10),
  charset: 'utf8mb4_unicode_ci',
  timezone: 'Z',
  // MySQL drops idle connections; a stale pooled connection would surface as
  // an app error on the next query, so keep idle connections short-lived and
  // TCP keepalive on.
  enableKeepAlive: true,
  keepAliveInitialDelay: 10000,
  supportBigNumbers: true,
  bigNumberStrings: false,
  // SUM()/DECIMAL comes back as a string by default; every caller here treats
  // the result as a number (stats counters, wallet totals, watch seconds).
  decimalNumbers: true,
  dateStrings: true,
  multipleStatements: false,
};
if (env('DB_SSL', '0') === '1') config.ssl = { rejectUnauthorized: true };
config.allowPublicKeyRetrieval = env('DB_ALLOW_PUBLIC_KEY_RETRIEVAL', '1') === '1';

const pool = mysql.createPool(config);

// The SQLite backend had ONE connection, so a module-level run()/get()/all()
// called from inside tx() was automatically part of that transaction. The pool
// broke that: those calls took a second connection, saw pre-transaction rows and
// deadlocked against the transaction's own locks. AsyncLocalStorage carries the
// active transaction to every nested call, so tx() keeps SQLite's semantics.
const txStore = new AsyncLocalStorage();

function q(sql, params) {
  const active = txStore.getStore();
  return (active ? active.conn : pool).query(sql, params);
}

/** Run a query on the pool and return every row. */
async function all(sql, ...params) {
  const [rows] = await q(sql, params);
  return rows;
}
/** Run a query on the pool and return the first row (undefined when none). */
async function get(sql, ...params) {
  const [rows] = await q(sql, params);
  return rows[0];
}
/**
 * Run a statement on the pool. Returns the driver's result header:
 * affectedRows, insertId, changedRows. (SQLite callers used `.changes`;
 * on MySQL that is `affectedRows`.)
 */
async function run(sql, ...params) {
  const [result] = await q(sql, params);
  return result;
}

/**
 * One transaction on one connection. The callback gets scoped helpers so a
 * statement can never escape the transaction by accident. Rolls back on a
 * throw and re-throws.
 */
async function tx(fn) {
  const outer = txStore.getStore();
  // Nested tx: join the open transaction instead of opening a second one on a
  // second connection (SQLite had no nested transactions either).
  if (outer) return fn(outer.scoped);
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const scoped = {
      all: async (sql, ...p) => (await conn.query(sql, p))[0],
      get: async (sql, ...p) => (await conn.query(sql, p))[0][0],
      run: async (sql, ...p) => (await conn.query(sql, p))[0],
      connection: conn,
    };
    const out = await txStore.run({ conn, scoped }, () => fn(scoped));
    await conn.commit();
    return out;
  } catch (e) {
    try { await conn.rollback(); } catch { /* connection already dead */ }
    throw e;
  } finally {
    conn.release();
  }
}

/** Fail fast at boot with a clear message instead of a 500 on the first request. */
async function assertReachable() {
  try {
    const conn = await pool.getConnection();
    try { await conn.query('SELECT 1'); } finally { conn.release(); }
  } catch (e) {
    throw new Error(`cannot reach MySQL at ${config.host}:${config.port}/${config.database}: ${e.message}`);
  }
}

async function close() { await pool.end(); }

// Which engine this build talks to. Features that need dialect-specific SQL read
// it from here instead of defaulting to one and being wrong on the other.
const dialect = 'mysql';

module.exports = { pool, all, get, run, tx, assertReachable, close, config, dialect };
