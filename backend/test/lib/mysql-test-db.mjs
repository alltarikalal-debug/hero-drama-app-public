// Throwaway MySQL database for the test harnesses (WS0).
//
// The suites used to point DB_PATH at a temp SQLite file. MySQL has no file:
// each run creates its own database, and drops it afterwards.
//
// Connection settings come from the same env the server uses (DB_HOST,
// DB_PORT, DB_USER, DB_PASSWORD). DB_NAME is chosen here, never inherited, so a
// run can never touch the real database:
//
//   DB_HOST=127.0.0.1 DB_USER=hero DB_PASSWORD=... npm test
//
// DB_HOST is required, deliberately. It used to default to 127.0.0.1:3306 as
// root with no password, which is a destructive default: on any machine running
// a local MySQL, a suite would create and drop databases there without being
// asked, and the developer would find out from the wreckage. A harness that
// cannot tell which server it is talking to has to say so instead of guessing.
//
import mysql from 'mysql2/promise';

const explicitHost = (process.env.DB_HOST || '').trim();

// Exit rather than throw: the suites call this at top level, and a stack trace
// buries the one line a person needs to read.
function refuseToGuess(what) {
  console.error(`\n${what} needs a database and DB_HOST is not set.`);
  console.error('The harness will not guess one: a default of 127.0.0.1:3306 as root would');
  console.error('create and drop databases on any local MySQL running on this machine.');
  console.error('Set DB_HOST (and DB_PORT, DB_USER, DB_PASSWORD if they are not 3306/root/empty),');
  console.error('or leave it unset and let the suite report the skip.');
  process.exit(1);
}

const base = {
  host: explicitHost || '127.0.0.1',
  port: parseInt(process.env.DB_PORT || '3306', 10),
  user: process.env.DB_USER || 'root',
  password: process.env.DB_PASSWORD || '',
  socketPath: process.env.DB_SOCKET_PATH || undefined,
  allowPublicKeyRetrieval: (process.env.DB_ALLOW_PUBLIC_KEY_RETRIEVAL || '1') === '1',
};

let activeName = null;

/** Create an empty database for this run and return its name. */
export async function createTestDatabase(label = 'test') {
  if (!explicitHost) refuseToGuess('createTestDatabase');
  const name = `hero_drama_${label}_${Date.now().toString(36)}_${Math.floor(Math.random() * 1e4)}`;
  const conn = await mysql.createConnection(base);
  try {
    await conn.query(`DROP DATABASE IF EXISTS \`${name}\``);
    await conn.query(`CREATE DATABASE \`${name}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`);
  } finally {
    await conn.end();
  }
  activeName = name;
  return name;
}

/** Drop the database this run created. Safe to call twice. */
export async function dropTestDatabase(name = activeName) {
  if (!name) return;
  // Only ever drop what this harness names. A caller that passes a real database
  // name gets refused rather than obeyed.
  if (!/^hero_drama_/.test(name)) throw new Error(`refusing to drop "${name}": test databases are named hero_drama_*`);
  const conn = await mysql.createConnection(base);
  try { await conn.query(`DROP DATABASE IF EXISTS \`${name}\``); }
  finally { await conn.end(); }
  if (name === activeName) activeName = null;
}

/** The env a spawned server needs to talk to the test database. */
export function testDatabaseEnv(name) {
  return {
    DB_HOST: base.host,
    DB_PORT: String(base.port),
    DB_USER: base.user,
    DB_PASSWORD: base.password,
    DB_NAME: name,
    DB_ALLOW_PUBLIC_KEY_RETRIEVAL: base.allowPublicKeyRetrieval ? '1' : '0',
  };
}

/** True when the env points at a reachable server; used to skip loudly, never silently. */
export async function mysqlReachable() {
  if (!explicitHost) {
    console.error('no DB_HOST set, so there is no database to check: suites that need one will refuse to guess');
    return false;
  }
  try {
    const conn = await mysql.createConnection(base);
    try { await conn.query('SELECT 1'); } finally { await conn.end(); }
    return true;
  } catch (e) {
    console.error(`MySQL not reachable at ${base.host}:${base.port} as ${base.user}: ${e.message}`);
    return false;
  }
}
