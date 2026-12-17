'use strict';
/**
 * Shared plumbing for feature modules (WS7).
 *
 * A feature handler runs at the END of the legacy handler chain
 * (`extensions.dispatch`), so it never sees the `user` that `routes.js`
 * resolved for itself. Rather than let every feature repeat that work, this
 * module does it once:
 *
 *   const { q, resolveUser } = require('../_shared/session');
 *
 * `q` tolerates both data layers this repository has carried: the synchronous
 * `node:sqlite` module on the app line and the async MySQL module on the WS0
 * branch. Awaiting a value that is not a promise costs nothing, so a feature
 * written as `await q.get(...)` runs unchanged on either.
 *
 * Handlers must RETURN TRUE once they have written a response. The dispatcher
 * treats anything else as "not handled" and falls through to the 404, which
 * would write a second response onto the same socket.
 */
const auth = require('../../auth');

const settle = (v) => (v && typeof v.then === 'function' ? v : Promise.resolve(v));

/** Wrap a db module so every call can be awaited. */
function wrapDb(db) {
  const call = (name) => (sql, ...params) => {
    if (typeof db[name] !== 'function') return Promise.reject(new Error(`db.${name} is not available`));
    return settle(db[name](sql, ...params));
  };
  return { all: call('all'), get: call('get'), run: call('run') };
}

/** The bearer token on the request, or null. */
function bearer(req) {
  const header = String((req && req.headers && req.headers.authorization) || '');
  const m = /^Bearer\s+(.+)$/i.exec(header);
  return m ? m[1].trim() : null;
}

/**
 * The signed-in user row, or null.
 *
 * `ctx.user` is used when the host already resolved one (a future registry may
 * pass it); otherwise the access token is verified and the row is read. A
 * refresh token is refused: only an access token identifies a caller.
 */
async function resolveUser(ctx, db) {
  if (ctx && ctx.user) return ctx.user;
  const token = bearer(ctx && ctx.req);
  if (!token) return null;
  let payload = null;
  try { payload = auth.verify(token); } catch { return null; }
  if (!payload || !payload.sub || payload.type === 'refresh') return null;
  return (await settle(db.get('SELECT * FROM users WHERE id=?', payload.sub))) || null;
}

module.exports = { wrapDb, resolveUser, bearer };
