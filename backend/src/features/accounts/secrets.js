'use strict';
/**
 * Tokens and codes (WS4).
 *
 * Nothing here is reversible from the database: reset tokens are stored as
 * SHA-256, verification codes as an HMAC keyed with the server secret (a
 * 6-digit code is far too small to survive a plain hash against a dump).
 */
const crypto = require('node:crypto');

// The same secret the JWT signer uses, so a deployment has one server secret.
const pepper = () => process.env.JWT_SECRET || 'dev-only-change-me-jwt-secret';

/** URL-safe random token for password reset links. */
function randomToken(bytes = 32) { return crypto.randomBytes(bytes).toString('base64url'); }

/** Zero-padded numeric code, uniformly distributed. */
function numericCode(digits = 6) {
  const max = 10 ** digits;
  return String(crypto.randomInt(0, max)).padStart(digits, '0');
}

function sha256(value) { return crypto.createHash('sha256').update(String(value)).digest('hex'); }

function hmac(value) { return crypto.createHmac('sha256', pepper()).update(String(value)).digest('hex'); }

/** Constant-time comparison of two hex digests (length checked first). */
function sameDigest(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string') return false;
  const ba = Buffer.from(a); const bb = Buffer.from(b);
  if (ba.length !== bb.length) return false;
  return crypto.timingSafeEqual(ba, bb);
}

module.exports = { randomToken, numericCode, sha256, hmac, sameDigest };
