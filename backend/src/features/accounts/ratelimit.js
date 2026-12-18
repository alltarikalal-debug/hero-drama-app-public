'use strict';
/**
 * Per-account attempt limits (WS4).
 *
 * src/ratelimit.js already limits by client IP for every POST /auth/*. That is
 * not enough for the two cases this stream introduces:
 *
 *   - password guessing against one address, spread over many IPs;
 *   - verification-code guessing on one account.
 *
 * Both are counted per account (or per email that has no account) in process
 * memory, with the same caveats as src/ratelimit.js: the counters reset on
 * restart and do not coordinate across replicas, so keep the proxy limits on
 * as well.
 */
const buckets = new Map();

function window_(key, max, windowMs) {
  const nowMs = Date.now();
  let b = buckets.get(key);
  if (!b) { b = { hits: [] }; buckets.set(key, b); }
  b.hits = b.hits.filter((t) => t > nowMs - windowMs);
  return { b, nowMs };
}

/** Count one attempt against `key`. */
function attempt(key, max, windowMs) {
  if (buckets.size > 20000) {
    const cutoff = Date.now() - 24 * 3600e3;
    for (const [k, v] of buckets) if (!v.hits.length || v.hits[v.hits.length - 1] < cutoff) buckets.delete(k);
  }
  const { b, nowMs } = window_(key, max, windowMs);
  if (b.hits.length >= max) {
    return { allowed: false, retryAfterSec: Math.max(1, Math.ceil((b.hits[0] + windowMs - nowMs) / 1000)) };
  }
  b.hits.push(nowMs);
  return { allowed: true, retryAfterSec: 0 };
}

/** True when the key is currently blocked, without counting a new attempt. */
function blocked(key, max, windowMs) {
  const { b } = window_(key, max, windowMs);
  return b.hits.length >= max;
}

/** Forget a key's history (a successful login clears the failure count). */
function clear(key) { buckets.delete(key); }

const intEnv = (name, dflt) => { const v = parseInt(process.env[name] || '', 10); return Number.isFinite(v) && v > 0 ? v : dflt; };

module.exports = {
  attempt, blocked, clear,
  LOGIN_MAX: intEnv('AUTH_LOGIN_MAX_FAILURES', 5),
  LOGIN_WINDOW_MS: intEnv('AUTH_LOGIN_WINDOW_MS', 15 * 60e3),
  CODE_MAX: intEnv('AUTH_CODE_MAX_ATTEMPTS', 6),
  CODE_WINDOW_MS: intEnv('AUTH_CODE_WINDOW_MS', 15 * 60e3),
  RESEND_MAX: intEnv('AUTH_RESEND_MAX', 3),
  RESEND_WINDOW_MS: intEnv('AUTH_RESEND_WINDOW_MS', 3600e3),
  RESEND_COOLDOWN_MS: intEnv('AUTH_RESEND_COOLDOWN_MS', 60e3),
};
