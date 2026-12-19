'use strict';
/**
 * TOTP (RFC 6238) and recovery codes (WS1).
 *
 * Written on node:crypto so the dashboard needs no dependency: base32 secret,
 * HMAC-SHA1, 6 digits, 30 second step, one step of clock drift either way.
 * The same secret is what Google Authenticator / 1Password / Authy read from
 * the otpauth:// URL, so nothing here is proprietary.
 */
const crypto = require('node:crypto');

const ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
const STEP_SECONDS = 30;
const DIGITS = 6;
const DRIFT_STEPS = 1; // accept one step before and after "now"

/** RFC 4648 base32, no padding (what authenticator apps expect). */
function base32Encode(buf) {
  let bits = 0;
  let value = 0;
  let out = '';
  for (const byte of buf) {
    value = (value << 8) | byte;
    bits += 8;
    while (bits >= 5) {
      out += ALPHABET[(value >>> (bits - 5)) & 31];
      bits -= 5;
    }
  }
  if (bits > 0) out += ALPHABET[(value << (5 - bits)) & 31];
  return out;
}

function base32Decode(str) {
  const clean = String(str || '').toUpperCase().replace(/[\s=]/g, '');
  let bits = 0;
  let value = 0;
  const out = [];
  for (const ch of clean) {
    const idx = ALPHABET.indexOf(ch);
    if (idx === -1) throw new Error('invalid base32 character');
    value = (value << 5) | idx;
    bits += 5;
    if (bits >= 8) {
      out.push((value >>> (bits - 8)) & 0xff);
      bits -= 8;
    }
  }
  return Buffer.from(out);
}

/** HOTP: one 6 digit code for a counter (RFC 4226). */
function hotp(key, counter) {
  const buf = Buffer.alloc(8);
  buf.writeUInt32BE(Math.floor(counter / 0x100000000), 0);
  buf.writeUInt32BE(counter % 0x100000000, 4);
  const mac = crypto.createHmac('sha1', key).update(buf).digest();
  const offset = mac[mac.length - 1] & 0x0f;
  const binary = ((mac[offset] & 0x7f) << 24) | (mac[offset + 1] << 16) | (mac[offset + 2] << 8) | mac[offset + 3];
  return String(binary % 10 ** DIGITS).padStart(DIGITS, '0');
}

/** The code for a secret at a given instant (ms). */
function totp(secretBase32, atMs = Date.now()) {
  return hotp(base32Decode(secretBase32), Math.floor(atMs / 1000 / STEP_SECONDS));
}

/** True when `code` is the current code, or one step either side. */
function verifyTotp(secretBase32, code, atMs = Date.now()) {
  const given = String(code == null ? '' : code).replace(/\s/g, '');
  if (!/^\d{6}$/.test(given)) return false;
  let key;
  try { key = base32Decode(secretBase32); } catch { return false; }
  if (!key.length) return false;
  const counter = Math.floor(atMs / 1000 / STEP_SECONDS);
  for (let d = -DRIFT_STEPS; d <= DRIFT_STEPS; d++) {
    const expected = hotp(key, counter + d);
    // constant time compare so a wrong digit position cannot be timed
    if (crypto.timingSafeEqual(Buffer.from(expected), Buffer.from(given))) return true;
  }
  return false;
}

/** A fresh 160-bit secret (the length authenticator apps assume). */
function generateSecret() {
  return base32Encode(crypto.randomBytes(20));
}

/** The otpauth:// URL an authenticator app scans (also shown as text). */
function otpauthUrl(secretBase32, account, issuer = 'HERO DRAMA') {
  const label = encodeURIComponent(`${issuer}:${account}`);
  const params = new URLSearchParams({ secret: secretBase32, issuer, algorithm: 'SHA1', digits: String(DIGITS), period: String(STEP_SECONDS) });
  return `otpauth://totp/${label}?${params.toString()}`;
}

/** Ten single-use recovery codes, formatted xxxx-xxxx. */
function generateRecoveryCodes(count = 10) {
  const out = [];
  for (let i = 0; i < count; i++) {
    const raw = base32Encode(crypto.randomBytes(5)).slice(0, 8);
    out.push(`${raw.slice(0, 4)}-${raw.slice(4, 8)}`);
  }
  return out;
}

/** Recovery codes are compared as hashes; normalise before hashing. */
function normalizeRecoveryCode(code) {
  return String(code || '').toUpperCase().replace(/[^A-Z2-7]/g, '');
}

module.exports = {
  base32Encode, base32Decode, hotp, totp, verifyTotp,
  generateSecret, otpauthUrl, generateRecoveryCodes, normalizeRecoveryCode,
  STEP_SECONDS, DIGITS,
};
