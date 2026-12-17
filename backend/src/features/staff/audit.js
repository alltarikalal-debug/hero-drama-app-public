'use strict';
/**
 * The staff audit trail (WS1).
 *
 * One row per administrative act, written by whoever performs it:
 *   - this feature's handlers log their own action (login, staff.create, ...);
 *   - the shared-token path logs the request itself, because no person is
 *     behind that token and its handler belongs to another file.
 *
 * Rows are append-only. Nothing in this codebase updates or deletes one, and
 * the dashboard screen reads them newest first.
 */
const crypto = require('node:crypto');
const db = require('../../db');

const MAX_LABEL = 191;

function clip(v, n = MAX_LABEL) {
  if (v == null) return null;
  const s = String(v);
  return s.length > n ? s.slice(0, n) : s;
}

/**
 * Write one audit row. Never throws: an audit write must not turn a successful
 * admin action into a 500, so a failure is logged and the action stands.
 */
async function writeAudit({
  staffId = null, actorLabel = null, action, targetType = null, targetId = null,
  result = 'ok', ip = null, userAgent = null, meta = null,
}) {
  try {
    await db.run(
      'INSERT INTO staff_audit(id,staffId,actorLabel,action,targetType,targetId,result,ip,userAgent,meta,createdAt) VALUES(?,?,?,?,?,?,?,?,?,?,?)',
      crypto.randomUUID(), staffId, clip(actorLabel), clip(action, 64), clip(targetType, 32), clip(targetId),
      clip(result, 16), clip(ip, 64), clip(userAgent, 255), meta == null ? null : JSON.stringify(meta).slice(0, 60000),
      new Date().toISOString(),
    );
    return true;
  } catch (e) {
    console.error(`[staff] audit write failed for ${action}: ${e.message}`);
    return false;
  }
}

/** The most recent rows, newest first. */
async function recentAudit(limit = 100) {
  const n = Math.min(Math.max(parseInt(limit, 10) || 100, 1), 500);
  return db.all('SELECT id,staffId,actorLabel,action,targetType,targetId,result,ip,meta,createdAt FROM staff_audit ORDER BY createdAt DESC, id DESC LIMIT ?', n);
}

/** Count of one action for one target since an ISO instant (used by the lockout). */
async function countAudit({ action, targetId, since }) {
  const row = await db.get('SELECT COUNT(*) c FROM staff_audit WHERE action=? AND targetId=? AND createdAt>=?', action, targetId, since);
  return row ? Number(row.c) : 0;
}

module.exports = { writeAudit, recentAudit, countAudit };
