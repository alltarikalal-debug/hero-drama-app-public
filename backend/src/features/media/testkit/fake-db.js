'use strict';
/**
 * Boot the REAL server without MySQL (test only).
 *
 *   node -r ./src/features/media/testkit/fake-db.js src/server.js
 *
 * Preloaded with `-r`, so it replaces src/db.js in the module cache before
 * server.js requires it. Every query answers an empty result, so the server
 * boots, the migration runner and the seed run as no-ops, and the parts that do
 * not need data — the routing chain, the auth gate in front of it, the feature
 * dispatch, and the storage adapter — run for real.
 *
 * That is exactly the layer the app media route failed on: the gate answered
 * before the feature route was reached. A boot like this catches that class of
 * failure without a database.
 *
 * It must never be used outside a test: it answers every query with nothing.
 */
const path = require('node:path');

const dbPath = require.resolve(path.join(__dirname, '..', '..', '..', 'db.js'));

// A row that answers every field with 0, so a seed that reads `row.c` or
// `row.id` does not throw while it is being skipped.
function emptyRow() {
  return new Proxy({}, {
    get: (t, key) => {
      if (key === Symbol.toPrimitive || key === 'toString') return () => '0';
      if (key === 'then') return undefined;
      return 0;
    },
    has: () => true,
  });
}

// A test can pin settings rows (the media provider, say) without a database:
//   FAKE_DB_SETTINGS='{"media_provider":"local"}'
const pinnedSettings = (() => {
  try { return JSON.parse(process.env.FAKE_DB_SETTINGS || '{}') || {}; } catch { return {}; }
})();

const fake = {
  all: async (sql) => {
    if (/FROM settings/i.test(String(sql))) {
      return Object.entries(pinnedSettings).map(([key, value]) => ({ key, value: JSON.stringify(value) }));
    }
    return [];
  },
  get: async () => emptyRow(),
  run: async () => ({ affectedRows: 0, insertId: 0, changedRows: 0 }),
  tx: async (fn) => fn({ all: async () => [], get: async () => emptyRow(), run: async () => ({ affectedRows: 0 }) }),
  assertReachable: async () => {},
  close: async () => {},
  pool: { query: async () => [[], []], getConnection: async () => ({ query: async () => [[], []], release() {} }) },
  config: { host: 'fake', port: 0, database: 'fake' },
  // Features read db.dialect to pick dialect-specific SQL; the real module
  // exports it, so the stub must too or a feature's constructor throws at boot.
  dialect: 'mysql',
};

require.cache[dbPath] = { id: dbPath, filename: dbPath, loaded: true, exports: fake };
