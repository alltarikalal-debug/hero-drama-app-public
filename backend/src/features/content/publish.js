'use strict';
/**
 * Publication windows (WS3).
 *
 * A series is visible in the app only when all three hold:
 *
 *   isActive = 1
 *   publishedAt    is empty, or at/before now   (the "do not show before" edge)
 *   unpublishedAt  is empty, or after now       (the "hide after" edge)
 *
 * Instants are stored as UTC ISO-8601 strings ('2026-12-17T18:00:00Z'), so a
 * plain string compare orders them chronologically; LEFT(x,19) keeps that
 * compare exact even if a caller stored milliseconds or a numeric offset.
 *
 * `publishSql(alias)` is the single definition of the rule. The catalogue
 * queries in src/routes.js are a shared file, so they are not edited here: the
 * exact one-line-per-query change that wires this in is in
 * src/features/content/patches/routes-ws3.patch (request to WS0).
 */
const { httpError } = require('../../http');

const NOW_SQL = "DATE_FORMAT(UTC_TIMESTAMP(),'%Y-%m-%dT%H:%i:%s')";
const HAS_ZONE = /(?:Z|[+-]\d{2}:?\d{2})$/i;

/** SQL predicate for a series alias; carries no bound parameters on purpose. */
function publishSql(alias = 's') {
  const a = /^[A-Za-z_][A-Za-z0-9_]*$/.test(String(alias)) ? alias : 's';
  return `(${a}.isActive=1`
    + ` AND (${a}.publishedAt IS NULL OR ${a}.publishedAt='' OR LEFT(${a}.publishedAt,19)<=${NOW_SQL})`
    + ` AND (${a}.unpublishedAt IS NULL OR ${a}.unpublishedAt='' OR LEFT(${a}.unpublishedAt,19)>${NOW_SQL}))`;
}

/**
 * Normalize an operator-supplied instant to UTC second precision.
 *
 * A bare 'YYYY-MM-DDTHH:MM' is rejected: the API cannot know which zone the
 * operator meant, and guessing would schedule a series at the wrong hour.
 * The dashboard sends `new Date(localInput).toISOString()`, so the browser's
 * own zone is what the owner sees.
 */
function normalizeInstant(value, field) {
  if (value === null || value === undefined) return null;
  const s = String(value).trim();
  if (s === '') return null;
  if (!HAS_ZONE.test(s)) {
    throw httpError(400, 'VALIDATION',
      `${field} must be an ISO-8601 instant with a timezone (for example 2026-12-17T20:00:00Z); got "${s}"`);
  }
  const ms = Date.parse(s);
  if (!Number.isFinite(ms)) throw httpError(400, 'VALIDATION', `${field} is not a valid date`);
  return new Date(ms).toISOString().replace(/\.\d{3}Z$/, 'Z');
}

/** Where a row stands right now: live | scheduled | expired | inactive. */
function publishState(row, at = new Date()) {
  const active = row.isActive === undefined || row.isActive === null ? true : Number(row.isActive) === 1;
  const publishedAt = row.publishedAt || null;
  const unpublishedAt = row.unpublishedAt || null;
  const t = at.getTime();
  const pubMs = publishedAt ? Date.parse(publishedAt) : NaN;
  const unpubMs = unpublishedAt ? Date.parse(unpublishedAt) : NaN;
  let reason = 'live';
  if (!active) reason = 'inactive';
  else if (Number.isFinite(pubMs) && pubMs > t) reason = 'scheduled';
  else if (Number.isFinite(unpubMs) && unpubMs <= t) reason = 'expired';
  return { isActive: active, publishedAt, unpublishedAt, visible: reason === 'live', reason };
}

module.exports = { publishSql, normalizeInstant, publishState, NOW_SQL };
