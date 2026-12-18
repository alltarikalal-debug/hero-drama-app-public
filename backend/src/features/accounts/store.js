'use strict';
/**
 * Account storage (WS4).
 *
 * Everything that reads or writes the identity columns of `users` lives here:
 * the payload shape the app parses, the two ways an account comes into
 * existence (new email account, guest upgraded in place), verification codes
 * and password reset.
 *
 * `userPayload` below is a mirror of `userJson` in src/routes.js. That function
 * is not exported by the shared file, and this stream may not edit it, so the
 * shape is reproduced here field for field and `test/stream-accounts.mjs`
 * asserts key-by-key parity against a real POST /auth/firebase response. If
 * someone adds a field to the Firebase path, that test fails and points here.
 */
const crypto = require('node:crypto');
const auth = require('../../auth');
const settings = require('../../settings');
const passwords = require('./passwords');
const secrets = require('./secrets');

const now = () => new Date().toISOString();
const referralCodeFor = (id) => 'HD' + crypto.createHash('sha256').update(String(id)).digest('hex').slice(0, 10).toUpperCase();
const isPro = (u) => !!u && !!u.isPro && !(u.subscriptionExpirationDate && u.subscriptionExpirationDate < now());
const xpForLevel = (L) => 100 * (L - 1) * (L - 1);
function levelFromXp(xp) { let L = 1; while (xpForLevel(L + 1) <= (xp || 0)) L++; return L; }

/** Exactly the object POST /auth/firebase returns as `user`. */
function userPayload(u) {
  const xp = u.xp || 0;
  let consent = null;
  if (u.consentJson) { try { consent = JSON.parse(u.consentJson); } catch { consent = null; } }
  return { id: u.id, firebaseUid: u.firebaseUid, email: u.email, name: u.name, displayName: u.name, image: u.image, photoUrl: u.image,
    deviceId: u.deviceId, isGuest: !!u.isGuest, isAnonymous: !!u.isGuest, isPro: isPro(u), isVip: isPro(u),
    coinBalance: u.coinBalance, autoplayNext: !!u.autoplayNext, videoQuality: u.videoQuality || 'auto',
    notificationsEnabled: u.notificationsEnabled == null ? true : !!u.notificationsEnabled,
    subscriptionExpirationDate: u.subscriptionExpirationDate, platform: u.platform, appVersion: u.appVersion, locale: u.locale,
    referralCode: u.referralCode || referralCodeFor(u.id), xp, level: levelFromXp(xp), consent,
    createdAt: u.createdAt, updatedAt: u.updatedAt, linkedAt: u.linkedAt || u.updatedAt };
}

/** Coin grant with a ledger row — the same shape routes.js writes. */
async function grantCoins(db, userId, amount, type, refId) {
  await db.run('UPDATE users SET coinBalance=coinBalance+? WHERE id=?', amount, userId);
  const u = await db.get('SELECT coinBalance FROM users WHERE id=?', userId);
  await db.run('INSERT INTO coin_transactions(id,userId,amount,type,refId,balanceAfter,createdAt) VALUES(?,?,?,?,?,?,?)',
    await auth.uid(), userId, amount, type, refId || null, u.coinBalance, now());
  return u.coinBalance;
}

// ---------- email ----------

/** Login email, normalized. The unique index is on this exact form. */
function emailKey(email) { return String(email || '').trim().toLowerCase(); }

function emailProblem(email) {
  const v = String(email || '').trim();
  if (!v) return 'email is required';
  if (v.length > 191) return 'email is too long';
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(v)) return 'email is not a valid address';
  return null;
}

async function findByEmail(db, email) {
  const key = emailKey(email);
  if (!key) return null;
  return await db.get('SELECT * FROM users WHERE emailKey=?', key);
}

async function byId(db, id) { return await db.get('SELECT * FROM users WHERE id=?', id); }

/**
 * A brand-new account with email and password, created the way the Firebase
 * path creates one: same columns, same welcome bonus, same welcome message.
 */
async function createAccount(db, { email, passwordHash, name = null, deviceId = null }) {
  const key = emailKey(email);
  const id = await auth.uid();
  const t = now();
  await db.run(
    'INSERT INTO users(id,firebaseUid,email,emailKey,passwordHash,name,image,deviceId,isGuest,coinBalance,createdAt,updatedAt,linkedAt,referralCode,xp) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
    id, null, String(email).trim(), key, passwordHash, name || null, null, deviceId || null, 0, 0, t, t, t, referralCodeFor(id), 0,
  );
  const welcome = settings.getSetting('welcome_coin_bonus') || 0;
  await grantCoins(db, id, welcome, 'welcome_bonus', null);
  await db.run('INSERT INTO notifications(id,userId,type,title,body,createdAt) VALUES(?,?,?,?,?,?)',
    await auth.uid(), id, 'welcome', 'Welcome to HERO DRAMA!', `You received ${welcome} free coins. Start watching now!`, t);
  return await byId(db, id);
}

/**
 * Guest upgrade: the SAME row becomes a full account.
 *
 * Nothing moves, because nothing has to: the row already owns the guest's
 * episode_unlocks, user_series, watch_history and coin_transactions. The
 * balance is not touched. This is the whole point of the in-place upgrade —
 * a second account is never created, so there is nothing to merge and nothing
 * to lose.
 */
async function upgradeGuest(db, guest, { email, passwordHash, name = null }) {
  const key = emailKey(email);
  const t = now();
  await db.run(
    'UPDATE users SET email=?, emailKey=?, passwordHash=?, name=COALESCE(NULLIF(?,\'\'), name), isGuest=0, firebaseUid=COALESCE(firebaseUid, NULL), linkedAt=?, updatedAt=? WHERE id=?',
    String(email).trim(), key, passwordHash, name || null, t, t, guest.id,
  );
  return await byId(db, guest.id);
}

// ---------- device guest ----------

/**
 * The guest row a device already owns, if any.
 *
 * A guest is a real row in `users`: isGuest=1, no email, no firebaseUid. It
 * owns its own unlocks, history and coins exactly as any other account does,
 * and [upgradeGuest] turns it into a full account in place later, so a device
 * guest never has to be a second identity system.
 */
async function findGuestByDevice(db, deviceId) {
  const d = String(deviceId || '').trim();
  if (!d) return null;
  return await db.get('SELECT * FROM users WHERE deviceId=? AND isGuest=1 ORDER BY createdAt ASC LIMIT 1', d);
}

/**
 * A guest account for a device, created the way the Firebase anonymous path
 * creates one: same columns, same welcome bonus, same welcome notification.
 * Nothing about it is fake - it is a user row the server issued, and the app
 * holds a session token for it.
 */
async function createGuest(db, { deviceId, platform = null, appVersion = null, locale = null }) {
  const id = await auth.uid();
  const t = now();
  await db.run(
    'INSERT INTO users(id,firebaseUid,email,name,image,deviceId,isGuest,coinBalance,createdAt,updatedAt,linkedAt,referralCode,xp,platform,appVersion,locale) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
    id, null, null, null, null, String(deviceId).trim(), 1, 0, t, t, t, referralCodeFor(id), 0, platform || null, appVersion || null, locale || null,
  );
  const welcome = settings.getSetting('welcome_coin_bonus') || 0;
  await grantCoins(db, id, welcome, 'welcome_bonus', null);
  await db.run('INSERT INTO notifications(id,userId,type,title,body,createdAt) VALUES(?,?,?,?,?,?)',
    await auth.uid(), id, 'welcome', 'Welcome to HERO DRAMA!', `You received ${welcome} free coins. Start watching now!`, t);
  return await byId(db, id);
}

/** Attach a password to an account that already exists (reset flow). */
async function setPassword(db, userId, passwordHash) {
  await db.run('UPDATE users SET passwordHash=?, updatedAt=? WHERE id=?', passwordHash, now(), userId);
}

// ---------- verification codes ----------

const CODE_TTL_MIN = 15;

/**
 * Issue a verification code for an address. Any earlier unconsumed code for
 * the same purpose is consumed first, so only the newest code works.
 */
async function issueVerificationCode(db, { userId, email, purpose = 'email_verify', ttlMinutes = CODE_TTL_MIN }) {
  const code = secrets.numericCode(6);
  const t = now();
  const expiresAt = new Date(Date.now() + ttlMinutes * 60e3).toISOString();
  await db.run('UPDATE email_verifications SET consumedAt=? WHERE userId=? AND purpose=? AND consumedAt IS NULL', t, userId, purpose);
  await db.run('INSERT INTO email_verifications(id,userId,email,codeHash,purpose,attempts,expiresAt,consumedAt,createdAt) VALUES(?,?,?,?,?,?,?,?,?)',
    await auth.uid(), userId, String(email).slice(0, 191), secrets.hmac(code), purpose, 0, expiresAt, null, t);
  return { code, expiresAt, ttlMinutes };
}

/**
 * Check a code. Returns { ok, reason }. Wrong guesses are counted on the row
 * itself, so the limit survives a restart (the in-memory limiter does not).
 */
async function checkVerificationCode(db, { userId, code, purpose = 'email_verify', maxAttempts = 6 }) {
  if (typeof code !== 'string' || !/^\d{4,8}$/.test(code.trim())) return { ok: false, reason: 'invalid' };
  const row = await db.get(
    'SELECT * FROM email_verifications WHERE userId=? AND purpose=? AND consumedAt IS NULL ORDER BY createdAt DESC, id DESC LIMIT 1',
    userId, purpose,
  );
  if (!row) return { ok: false, reason: 'missing' };
  if (row.attempts >= maxAttempts) return { ok: false, reason: 'too_many' };
  if (row.expiresAt <= now()) return { ok: false, reason: 'expired' };
  const given = secrets.hmac(code.trim());
  if (!secrets.sameDigest(given, row.codeHash)) {
    await db.run('UPDATE email_verifications SET attempts=attempts+1 WHERE id=?', row.id);
    return { ok: false, reason: 'invalid' };
  }
  await db.run('UPDATE email_verifications SET consumedAt=? WHERE id=?', now(), row.id);
  return { ok: true, row };
}

async function markEmailVerified(db, userId) {
  const t = now();
  await db.run('UPDATE users SET emailVerifiedAt=COALESCE(emailVerifiedAt,?), updatedAt=? WHERE id=?', t, t, userId);
  return t;
}

// ---------- password reset ----------

const RESET_TTL_MIN = 60;

/** Create a reset token for the account; only its SHA-256 is stored. */
async function issueResetToken(db, user, ttlMinutes = RESET_TTL_MIN) {
  const token = secrets.randomToken(32);
  const expires = new Date(Date.now() + ttlMinutes * 60e3).toISOString();
  await db.run('UPDATE users SET resetToken=?, resetTokenExpiry=?, updatedAt=? WHERE id=?', secrets.sha256(token), expires, now(), user.id);
  return { token, expires, ttlMinutes };
}

/** Find the account a reset token belongs to, or null when it is spent/expired. */
async function userForResetToken(db, token) {
  if (typeof token !== 'string' || token.length < 16) return null;
  const row = await db.get('SELECT * FROM users WHERE resetToken=?', secrets.sha256(token));
  if (!row) return null;
  if (!row.resetTokenExpiry || row.resetTokenExpiry <= now()) return null;
  return row;
}

/** Spend the token and set the new password in one transaction. */
async function completeReset(db, user, passwordHash) {
  await db.tx(async (t) => {
    await t.run('UPDATE users SET passwordHash=?, resetToken=NULL, resetTokenExpiry=NULL, updatedAt=? WHERE id=?', passwordHash, now(), user.id);
    // Every session the account held is revoked: a reset is also "sign out everywhere".
    await t.run('UPDATE refresh_tokens SET revoked=1 WHERE userId=?', user.id);
  });
  return await byId(db, user.id);
}

module.exports = {
  findGuestByDevice, createGuest,
  now, userPayload, grantCoins, isPro, levelFromXp,
  emailKey, emailProblem, findByEmail, byId, createAccount, upgradeGuest, setPassword,
  issueVerificationCode, checkVerificationCode, markEmailVerified, CODE_TTL_MIN,
  issueResetToken, userForResetToken, completeReset, RESET_TTL_MIN,
  hashPassword: passwords.hashPassword, verifyPassword: passwords.verifyPassword, passwordProblem: passwords.passwordProblem, dummyHash: passwords.dummyHash,
};
