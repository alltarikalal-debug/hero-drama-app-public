'use strict';
/**
 * Staff password hashing (WS1).
 *
 * scrypt from node:crypto, no dependency. The stored string carries its own
 * parameters, so the cost can be raised later without invalidating existing
 * passwords:
 *
 *   scrypt$16384$8$1$<salt base64>$<key base64>
 *
 * scrypt is deliberately slow and memory-hungry, which is the point: a stolen
 * `staff` table must not turn into a password list. Verification is a constant
 * time compare of the derived keys.
 */
const crypto = require('node:crypto');

const N = 16384; // CPU/memory cost
const R = 8; // block size
const P = 1; // parallelisation
const KEYLEN = 64;
const MAXMEM = 64 * 1024 * 1024; // scrypt needs ~128*N*r bytes; give it room
const MIN_LENGTH = 10;

function scryptAsync(password, salt, keylen, opts) {
  return new Promise((resolve, reject) => {
    crypto.scrypt(password, salt, keylen, opts, (e, key) => (e ? reject(e) : resolve(key)));
  });
}

/** Minimum rules for a staff password. Returns an error message or null. */
function checkPolicy(password) {
  const pw = String(password == null ? '' : password);
  if (pw.length < MIN_LENGTH) return `password must be at least ${MIN_LENGTH} characters`;
  if (pw.length > 200) return 'password must be at most 200 characters';
  if (/^\s|\s$/.test(pw)) return 'password must not start or end with a space';
  return null;
}

async function hashPassword(password) {
  const salt = crypto.randomBytes(16);
  const key = await scryptAsync(String(password), salt, KEYLEN, { N, r: R, p: P, maxmem: MAXMEM });
  return `scrypt$${N}$${R}$${P}$${salt.toString('base64')}$${key.toString('base64')}`;
}

/** Constant-time verify. Returns false (never throws) on a malformed hash. */
async function verifyPassword(password, stored) {
  try {
    const parts = String(stored || '').split('$');
    if (parts.length !== 6 || parts[0] !== 'scrypt') return false;
    const n = parseInt(parts[1], 10);
    const r = parseInt(parts[2], 10);
    const p = parseInt(parts[3], 10);
    const salt = Buffer.from(parts[4], 'base64');
    const expected = Buffer.from(parts[5], 'base64');
    if (!n || !r || !p || !salt.length || !expected.length) return false;
    const actual = await scryptAsync(String(password), salt, expected.length, { N: n, r, p, maxmem: MAXMEM });
    return actual.length === expected.length && crypto.timingSafeEqual(actual, expected);
  } catch {
    return false;
  }
}

/** A readable, high-entropy password for a staff member the owner is inviting. */
function generatePassword() {
  // base64url of 15 random bytes: 20 chars, ~120 bits, no ambiguous quoting.
  return crypto.randomBytes(15).toString('base64url');
}

module.exports = { checkPolicy, hashPassword, verifyPassword, generatePassword, MIN_LENGTH };
