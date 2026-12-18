'use strict';
/**
 * Password hashing (WS4).
 *
 * scrypt from node:crypto, no dependency. The stored string carries its own
 * parameters, so the cost can be raised later without invalidating old rows:
 *
 *   scrypt$N$r$p$<salt base64>$<key base64>
 *
 * Verification re-derives with the parameters recorded in the row and compares
 * with timingSafeEqual. The async form is used everywhere: scryptSync would
 * block the event loop for every login.
 */
const crypto = require('node:crypto');

const DEFAULTS = { N: 16384, r: 8, p: 1, keylen: 64 };
const MAX_PASSWORD_BYTES = 400; // scrypt cost grows with input; cap it

function scryptAsync(password, salt, keylen, options) {
  return new Promise((resolve, reject) => {
    crypto.scrypt(password, salt, keylen, options, (e, dk) => (e ? reject(e) : resolve(dk)));
  });
}

/** Returns a stored-form hash string for the password. */
async function hashPassword(password) {
  const { N, r, p, keylen } = DEFAULTS;
  const salt = crypto.randomBytes(16);
  const key = await scryptAsync(String(password), salt, keylen, { N, r, p, maxmem: 64 * 1024 * 1024 });
  return ['scrypt', N, r, p, salt.toString('base64'), key.toString('base64')].join('$');
}

/** True when the password matches the stored form. Never throws on a bad row. */
async function verifyPassword(password, stored) {
  if (typeof stored !== 'string' || !stored.startsWith('scrypt$')) return false;
  const parts = stored.split('$');
  if (parts.length !== 6) return false;
  const N = parseInt(parts[1], 10); const r = parseInt(parts[2], 10); const p = parseInt(parts[3], 10);
  if (!Number.isInteger(N) || !Number.isInteger(r) || !Number.isInteger(p)) return false;
  let salt; let expected;
  try { salt = Buffer.from(parts[4], 'base64'); expected = Buffer.from(parts[5], 'base64'); } catch { return false; }
  if (!salt.length || !expected.length) return false;
  let derived;
  try { derived = await scryptAsync(String(password), salt, expected.length, { N, r, p, maxmem: 64 * 1024 * 1024 }); } catch { return false; }
  return derived.length === expected.length && crypto.timingSafeEqual(derived, expected);
}

/**
 * A hash of a throwaway password, used when a login names an address that has
 * no account: the caller verifies against this so a missing account costs the
 * same time as a wrong password (no account-existence oracle by timing).
 */
let dummy = null;
async function dummyHash() {
  if (!dummy) dummy = await hashPassword(crypto.randomBytes(24).toString('hex'));
  return dummy;
}

/** null when acceptable, else a message the client can show. */
function passwordProblem(password) {
  if (typeof password !== 'string') return 'password must be a string';
  if (password.length < 8) return 'password must be at least 8 characters';
  if (Buffer.byteLength(password, 'utf8') > MAX_PASSWORD_BYTES) return 'password is too long';
  return null;
}

module.exports = { hashPassword, verifyPassword, passwordProblem, dummyHash, MAX_PASSWORD_BYTES };
