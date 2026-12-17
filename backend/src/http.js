'use strict';
/**
 * Shared HTTP helpers (WS0).
 *
 * These were previously defined inside routes.js. They are the single
 * implementation now: routes.js requires them, and every feature module under
 * src/features/<name>/routes.js uses them, so a stream never has to copy the
 * response envelope or the CORS headers.
 *
 * The wire format is unchanged and must stay unchanged:
 *   success -> { data: <payload> }
 *   failure -> { error: { code, message } }
 */
function send(res, status, obj) {
  const body = JSON.stringify(obj);
  res.writeHead(status, { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*', 'Access-Control-Expose-Headers': 'X-Server-Time-Ms', 'X-Server-Time-Ms': String(Date.now()), 'Access-Control-Allow-Headers': 'Authorization, Content-Type, X-Platform, X-Locale, X-App-Version, X-Device-Id, X-Admin-Token', 'Access-Control-Allow-Methods': 'GET,POST,PATCH,DELETE,OPTIONS' });
  res.end(body);
}
function ok(res, data, status = 200) { send(res, status, { data }); }
function err(res, status, code, message) { send(res, status, { error: { code, message } }); }
/** Throwable that the server turns into an error response. */
function httpError(status, code, message) {
  return Object.assign(new Error(message), { httpStatus: status, code });
}
module.exports = { send, ok, err, httpError };
