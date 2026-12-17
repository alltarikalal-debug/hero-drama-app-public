'use strict';
/**
 * Staff sessions and the admin gate (WS1).
 *
 * The dashboard used to authenticate with one shared ADMIN_TOKEN: everyone who
 * knew it was "the admin", and nothing said who did what. This module is the
 * replacement. It answers exactly one question for the shared admin router:
 * "is this request from a signed-in staff member?"
 *
 * HOW IT PLUGS IN
 * The legacy admin router (src/routes.js, adminHandle) checks the shared token
 * in its first line. WS0 owns that file, so this workstream does not edit it:
 * the change is one line, shipped as a patch next to this file
 * (WS0-REQUEST-adminHandle.md). Until it lands, every admin route — including
 * the staff routes below — still demands the old token.
 *
 *   // src/routes.js, adminHandle, replacing the single token check:
 *   if (!(await require('./features/staff/session').authorizeAdminRequest(req, url))) return err(res, 401, 'UNAUTHORIZED', 'Invalid X-Admin-Token');
 *
 * WHAT IT ACCEPTS
 *   1. the two public sign-in paths (they authenticate themselves);
 *   2. a staff session token, in `X-Admin-Token` (what the dashboard shell
 *      already sends) or `Authorization: Bearer`;
 *   3. the old shared token, while the transition switch allows it.
 *
 * THE TRANSITION SWITCH
 * `admin_legacy_token` in the settings store, or ADMIN_TOKEN_ENABLED=0/1 in the
 * environment. With neither set, the shared token works only when ADMIN_TOKEN
 * is configured to something other than the built-in dev default. Dropping
 * ADMIN_TOKEN from the deployment is what turns it off for good; the switch
 * exists so it can be turned off (or back on) without a code change.
 */
const crypto = require('node:crypto');
const db = require('../../db');
const { writeAudit } = require('./audit');

const SESSION_TTL_SECONDS = parseInt(process.env.STAFF_SESSION_TTL_SECONDS || '', 10) || 12 * 3600;
const DEV_ADMIN_TOKEN = 'dev-admin-token-change-me';

/** Paths under /api/v1/admin that authenticate themselves and need no session. */
const PUBLIC_ADMIN_PATHS = new Set(['/auth/login', '/auth/verify-2fa']);

/** Paths this feature audits itself, so the shared-token fallback must not double-log them. */
const SELF_AUDITED = [/^\/auth(\/|$)/, /^\/staff(\/|$)/];

function hashToken(token) {
  return crypto.createHash('sha256').update(String(token)).digest('hex');
}

/** The bearer/session token a request presents, whichever header carries it. */
function presentedToken(req) {
  const header = req.headers['x-admin-token'];
  if (header) return String(header);
  const auth = req.headers.authorization || '';
  const m = /^Bearer\s+(.+)$/i.exec(auth);
  return m ? m[1] : null;
}

/** Issue a session and return the token. Only its hash is stored. */
async function createSession(staffId, { ip = null, userAgent = null, ttlSeconds = SESSION_TTL_SECONDS } = {}) {
  const token = crypto.randomBytes(32).toString('base64url');
  const now = new Date();
  const expiresAt = new Date(now.getTime() + ttlSeconds * 1000).toISOString();
  await db.run(
    'INSERT INTO staff_sessions(id,staffId,tokenHash,createdAt,expiresAt,lastSeenAt,ip,userAgent) VALUES(?,?,?,?,?,?,?,?)',
    crypto.randomUUID(), staffId, hashToken(token), now.toISOString(), expiresAt, now.toISOString(),
    ip ? String(ip).slice(0, 64) : null, userAgent ? String(userAgent).slice(0, 255) : null,
  );
  return { token, expiresAt, ttlSeconds };
}

/** Resolve a token to a live staff member, or null. */
async function verifySession(token) {
  if (!token || String(token).length < 20) return null;
  const row = await db.get(
    `SELECT s.id AS sessionId, s.expiresAt, s.staffId, st.name, st.email, st.role, st.disabledAt
       FROM staff_sessions s JOIN staff st ON st.id = s.staffId
      WHERE s.tokenHash = ? AND s.revokedAt IS NULL`,
    hashToken(token),
  );
  if (!row) return null;
  if (row.disabledAt) return null;
  if (new Date(row.expiresAt).getTime() <= Date.now()) return null;
  // Cheap liveness stamp; failure to write it must not fail the request.
  db.run('UPDATE staff_sessions SET lastSeenAt=? WHERE id=?', new Date().toISOString(), row.sessionId).catch(() => {});
  return { sessionId: row.sessionId, id: row.staffId, name: row.name, email: row.email, role: row.role };
}

async function revokeSession(sessionId) {
  await db.run('UPDATE staff_sessions SET revokedAt=? WHERE id=? AND revokedAt IS NULL', new Date().toISOString(), sessionId);
}

async function revokeAllSessions(staffId) {
  const r = await db.run('UPDATE staff_sessions SET revokedAt=? WHERE staffId=? AND revokedAt IS NULL', new Date().toISOString(), staffId);
  return r.affectedRows || 0;
}

/** Is the retired shared token still accepted? See the header comment. */
async function legacyTokenEnabled() {
  const envValue = process.env.ADMIN_TOKEN_ENABLED;
  if (envValue === '0') return false;
  if (envValue === '1') return true;
  try {
    const row = await db.get('SELECT `value` FROM settings WHERE `key` = ?', 'admin_legacy_token');
    if (row && row.value != null) {
      try { return JSON.parse(row.value) === true; } catch { return false; }
    }
  } catch { /* settings store not ready: fall through to the environment */ }
  const configured = process.env.ADMIN_TOKEN;
  return !!configured && configured !== DEV_ADMIN_TOKEN;
}

function legacyTokenMatches(provided) {
  const configured = process.env.ADMIN_TOKEN;
  if (!configured || !provided) return false;
  const a = Buffer.from(String(provided), 'utf8');
  const b = Buffer.from(configured, 'utf8');
  if (a.length !== b.length) return false;
  return crypto.timingSafeEqual(a, b);
}

function clientInfo(req) {
  const ip = (req.socket && req.socket.remoteAddress) || null;
  const ua = req.headers['user-agent'] || null;
  return { ip, userAgent: ua };
}

/**
 * The gate the shared admin router calls. Returns true when the request may
 * proceed, and stamps `req.staff` with who it is. Returns false for anything
 * it cannot authenticate.
 */
async function authorizeAdminRequest(req, url) {
  const p = url.pathname.replace(/^\/api\/v1\/admin/, '') || '/';
  if (PUBLIC_ADMIN_PATHS.has(p)) return true;

  const presented = presentedToken(req);
  if (presented) {
    const staff = await verifySession(presented);
    if (staff) { req.staff = staff; return true; }
  }

  if (await legacyTokenEnabled() && legacyTokenMatches(presented)) {
    req.staff = { id: null, name: 'Shared admin token', email: null, role: 'legacy', legacy: true };
    // The shared token has no person behind it, so the request itself is the
    // only thing that can be recorded. Mutations on routes this feature does
    // not own are logged here; everything under /auth and /staff logs itself.
    if (req.method !== 'GET' && !SELF_AUDITED.some((rx) => rx.test(p))) {
      const { ip, userAgent } = clientInfo(req);
      await writeAudit({
        staffId: null, actorLabel: 'shared-admin-token',
        action: `legacy.${req.method.toLowerCase()}`, targetType: 'route', targetId: p,
        result: 'allowed', ip, userAgent,
      });
    }
    return true;
  }
  return false;
}

module.exports = {
  authorizeAdminRequest, createSession, verifySession, revokeSession, revokeAllSessions,
  legacyTokenEnabled, presentedToken, clientInfo, hashToken, PUBLIC_ADMIN_PATHS, SESSION_TTL_SECONDS,
};
