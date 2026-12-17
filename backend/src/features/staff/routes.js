'use strict';
/**
 * WS1 — staff accounts, roles, 2FA and the audit trail.
 *
 * Mounted on the shared admin router, so every path here answers under
 * /api/v1/admin. The router is only reached after the admin gate
 * (./session.js) has let the request through.
 *
 *   POST   /auth/login          public, rate limited  -> {requires2fa, ticket, enrollment?}
 *   POST   /auth/verify-2fa     ticket                -> {staff, session, recoveryCodes?}
 *   POST   /auth/logout         staff session         -> {success:true}
 *   GET    /auth/me             staff session         -> {staff:{id,name,email,role}}
 *   GET    /staff               owner                 -> {items}
 *   POST   /staff               owner                 -> {staff, temporaryPassword?}
 *   PATCH  /staff/:id           owner                 -> {staff}
 *   DELETE /staff/:id           owner                 -> {staff}   (disables, keeps the trail)
 *   GET    /staff/audit         owner or admin        -> {items}
 *
 * Roles: owner manages staff and everything else; admin works the dashboard;
 * editor works the dashboard but cannot manage staff.
 */
const crypto = require('node:crypto');
const { checkPolicy, hashPassword, verifyPassword, generatePassword } = require('./password');
const { generateSecret, verifyTotp, otpauthUrl, generateRecoveryCodes, normalizeRecoveryCode } = require('./totp');
const { writeAudit, recentAudit, countAudit } = require('./audit');
const { createSession, revokeSession, revokeAllSessions, clientInfo, presentedToken, verifySession } = require('./session');

const ROLES = ['owner', 'admin', 'editor'];
const ISSUER = 'HERO DRAMA';
const TICKET_TTL_MS = 5 * 60 * 1000;
const TICKET_MAX_ATTEMPTS = 5;
const LOGIN_WINDOW_MS = 15 * 60 * 1000;
const LOGIN_MAX_PER_EMAIL = 8;
const LOGIN_MAX_PER_IP = 30;

const nowIso = () => new Date().toISOString();

/**
 * Reply and report "handled".
 *
 * The shared feature router treats a handler's `true` return as "this request
 * was answered"; anything else falls through to the legacy chain and its 404.
 * http.js's ok()/err() return undefined, so every reply goes through these two
 * wrappers and no handler can answer twice.
 */
function replyOk(ctx, payload, status = 200) {
  ctx.ok(ctx.res, payload, status);
  return true;
}
function replyErr(ctx, status, code, message) {
  ctx.err(ctx.res, status, code, message);
  return true;
}

/* ------------------------------------------------------------------ */
/* 2FA tickets: short-lived, single use, bound to one staff member.    */
/* They live in this process: a restart costs a half-finished sign-in, */
/* nothing else.                                                       */
/* ------------------------------------------------------------------ */
const tickets = new Map(); // ticket -> { staffId, expiresAt, attempts }

function issueTicket(staffId) {
  const ticket = crypto.randomBytes(32).toString('base64url');
  const t = Date.now();
  for (const [k, v] of tickets) if (v.expiresAt <= t) tickets.delete(k); // opportunistic cleanup
  tickets.set(ticket, { staffId, expiresAt: t + TICKET_TTL_MS, attempts: 0 });
  return ticket;
}

function readTicket(ticket) {
  const t = tickets.get(String(ticket || ''));
  if (!t) return null;
  if (t.expiresAt <= Date.now()) { tickets.delete(String(ticket)); return null; }
  if (t.attempts >= TICKET_MAX_ATTEMPTS) { tickets.delete(String(ticket)); return null; }
  return t;
}

/* ------------------------------------------------------------------ */
/* Login throttling: an in-memory burst limit plus a durable count of  */
/* recent failures per email, so a restart does not reset a lockout.   */
/* ------------------------------------------------------------------ */
const hits = new Map(); // key -> [timestamps]

function burstLimited(key, max) {
  const t = Date.now();
  let arr = (hits.get(key) || []).filter((x) => x > t - LOGIN_WINDOW_MS);
  if (arr.length >= max) { hits.set(key, arr); return true; }
  arr.push(t);
  hits.set(key, arr);
  if (hits.size > 5000) for (const [k, v] of hits) if (!v.length || v[v.length - 1] <= t - LOGIN_WINDOW_MS) hits.delete(k);
  return false;
}

/* ------------------------------------------------------------------ */
/* Shapes                                                             */
/* ------------------------------------------------------------------ */
function publicStaff(row) {
  return {
    id: row.id,
    name: row.name,
    email: row.email,
    role: row.role,
    totpEnabled: !!row.totpSecret,
    disabled: !!row.disabledAt,
    lastLoginAt: row.lastLoginAt || null,
    createdAt: row.createdAt,
  };
}

function badRole(role) {
  return !ROLES.includes(String(role || ''));
}

/** Owner-only guard. Returns true when the caller may proceed. */
function requireOwner(ctx, action, targetId) {
  if (ctx.req.staff && ctx.req.staff.role === 'owner') return true;
  writeAudit({
    staffId: ctx.req.staff ? ctx.req.staff.id : null,
    actorLabel: ctx.req.staff ? ctx.req.staff.email : null,
    action, targetType: 'staff', targetId: targetId || null, result: 'denied',
    ...clientInfo(ctx.req), meta: { role: ctx.req.staff ? ctx.req.staff.role : null },
  });
  ctx.err(ctx.res, 403, 'ROLE_REQUIRED', 'Only an owner can manage staff');
  return false;
}

/** A dummy hash so a missing email costs the same scrypt time as a wrong password. */
let dummyHash = null;
async function burnPasswordTime(password) {
  if (!dummyHash) dummyHash = await hashPassword('not-a-real-password-4f7c1d');
  await verifyPassword(password, dummyHash);
}

/* ------------------------------------------------------------------ */
/* Handlers                                                           */
/* ------------------------------------------------------------------ */
async function login(ctx) {
  const { db, res, ok, err } = ctx;
  const body = ctx.body || {};
  const email = String(body.email || '').trim().toLowerCase();
  const password = String(body.password || '');
  const { ip, userAgent } = clientInfo(ctx.req);
  if (!email || !password) return replyErr(ctx, 400, 'MISSING_FIELDS', 'email and password are required');

  if (burstLimited(`ip:${ip}`, LOGIN_MAX_PER_IP) || burstLimited(`email:${email}`, LOGIN_MAX_PER_EMAIL)) {
    await writeAudit({ actorLabel: email, action: 'auth.login.throttled', targetType: 'staff', targetId: email, result: 'denied', ip, userAgent });
    return replyErr(ctx, 429, 'TOO_MANY_ATTEMPTS', 'Too many sign-in attempts. Try again in a few minutes.');
  }
  const since = new Date(Date.now() - LOGIN_WINDOW_MS).toISOString();
  if (await countAudit({ action: 'auth.login.failed', targetId: email, since }) >= LOGIN_MAX_PER_EMAIL) {
    await writeAudit({ actorLabel: email, action: 'auth.login.throttled', targetType: 'staff', targetId: email, result: 'denied', ip, userAgent, meta: { reason: 'recent_failures' } });
    return replyErr(ctx, 429, 'TOO_MANY_ATTEMPTS', 'Too many failed sign-ins for this account. Try again later.');
  }

  const staff = await db.get('SELECT * FROM staff WHERE email = ?', email);
  if (!staff) {
    await burnPasswordTime(password);
    await writeAudit({ actorLabel: email, action: 'auth.login.failed', targetType: 'staff', targetId: email, result: 'denied', ip, userAgent, meta: { reason: 'no_such_email' } });
    return replyErr(ctx, 401, 'INVALID_CREDENTIALS', 'Email or password is incorrect');
  }
  const passwordOk = await verifyPassword(password, staff.passwordHash);
  if (!passwordOk || staff.disabledAt) {
    await writeAudit({
      staffId: staff.id, actorLabel: email, action: 'auth.login.failed', targetType: 'staff', targetId: email,
      result: 'denied', ip, userAgent, meta: { reason: staff.disabledAt ? 'disabled' : 'bad_password' },
    });
    return replyErr(ctx, 401, 'INVALID_CREDENTIALS', 'Email or password is incorrect');
  }

  // 2FA is mandatory. A staff member with no authenticator yet enrols on this
  // very sign-in: the pending secret is stored, and only a correct code from it
  // promotes it to the real secret.
  let enrollment = null;
  if (!staff.totpSecret) {
    const secret = generateSecret();
    await db.run('UPDATE staff SET totpPendingSecret=?, updatedAt=? WHERE id=?', secret, nowIso(), staff.id);
    enrollment = {
      secret,
      otpauthUrl: otpauthUrl(secret, staff.email, ISSUER),
      issuer: ISSUER,
      account: staff.email,
      digits: 6,
      period: 30,
    };
  }
  const ticket = issueTicket(staff.id);
  await writeAudit({
    staffId: staff.id, actorLabel: staff.email, action: 'auth.password.ok', targetType: 'staff', targetId: staff.id,
    result: 'ok', ip, userAgent, meta: { enrollment: !!enrollment },
  });
  return replyOk(ctx, { requires2fa: true, ticket, enrollment });
}

async function verifySecondFactor(ctx) {
  const { db, res, ok, err } = ctx;
  const body = ctx.body || {};
  const { ip, userAgent } = clientInfo(ctx.req);
  const ticket = readTicket(body.ticket);
  if (!ticket) return replyErr(ctx, 401, 'TICKET_INVALID', 'This sign-in attempt expired. Start again.');

  const staff = await db.get('SELECT * FROM staff WHERE id = ?', ticket.staffId);
  if (!staff || staff.disabledAt) return replyErr(ctx, 401, 'TICKET_INVALID', 'This sign-in attempt is no longer valid.');
  const code = String(body.code == null ? '' : body.code).trim();

  let recoveryCodes = null;
  let usedRecovery = false;

  if (staff.totpPendingSecret) {
    // First sign-in: the code proves the authenticator holds the new secret.
    if (!verifyTotp(staff.totpPendingSecret, code)) {
      ticket.attempts += 1;
      await writeAudit({ staffId: staff.id, actorLabel: staff.email, action: 'auth.2fa.failed', targetType: 'staff', targetId: staff.id, result: 'denied', ip, userAgent, meta: { phase: 'enrollment' } });
      return replyErr(ctx, 401, 'CODE_INVALID', 'That code is not valid. Check the authenticator and try again.');
    }
    await db.run('UPDATE staff SET totpSecret=?, totpPendingSecret=NULL, totpConfirmedAt=?, updatedAt=? WHERE id=?',
      staff.totpPendingSecret, nowIso(), nowIso(), staff.id);
    // Fresh recovery codes, shown once. Old ones (if any) are dropped.
    await db.run('DELETE FROM staff_recovery_codes WHERE staffId=?', staff.id);
    recoveryCodes = generateRecoveryCodes(10);
    for (const c of recoveryCodes) {
      await db.run('INSERT INTO staff_recovery_codes(id,staffId,codeHash,usedAt,createdAt) VALUES(?,?,?,NULL,?)',
        crypto.randomUUID(), staff.id, crypto.createHash('sha256').update(normalizeRecoveryCode(c)).digest('hex'), nowIso());
    }
  } else if (/^\d{6}$/.test(code)) {
    if (!verifyTotp(staff.totpSecret, code)) {
      ticket.attempts += 1;
      await writeAudit({ staffId: staff.id, actorLabel: staff.email, action: 'auth.2fa.failed', targetType: 'staff', targetId: staff.id, result: 'denied', ip, userAgent, meta: { phase: 'totp' } });
      return replyErr(ctx, 401, 'CODE_INVALID', 'That code is not valid. Check the authenticator and try again.');
    }
  } else {
    // Recovery code: single use, matched by hash.
    const hash = crypto.createHash('sha256').update(normalizeRecoveryCode(code)).digest('hex');
    const row = await db.get('SELECT id FROM staff_recovery_codes WHERE staffId=? AND codeHash=? AND usedAt IS NULL', staff.id, hash);
    if (!row) {
      ticket.attempts += 1;
      await writeAudit({ staffId: staff.id, actorLabel: staff.email, action: 'auth.2fa.failed', targetType: 'staff', targetId: staff.id, result: 'denied', ip, userAgent, meta: { phase: 'recovery' } });
      return replyErr(ctx, 401, 'CODE_INVALID', 'That code is not valid. Check the authenticator and try again.');
    }
    await db.run('UPDATE staff_recovery_codes SET usedAt=? WHERE id=?', nowIso(), row.id);
    usedRecovery = true;
  }

  tickets.delete(String(body.ticket));
  const session = await createSession(staff.id, { ip, userAgent });
  await db.run('UPDATE staff SET lastLoginAt=?, updatedAt=? WHERE id=?', nowIso(), nowIso(), staff.id);
  await writeAudit({
    staffId: staff.id, actorLabel: staff.email, action: 'auth.login', targetType: 'staff', targetId: staff.id,
    result: 'ok', ip, userAgent, meta: usedRecovery ? { method: 'recovery_code' } : { method: 'totp' },
  });
  const fresh = await db.get('SELECT * FROM staff WHERE id=?', staff.id);
  return replyOk(ctx, { staff: publicStaff(fresh), session, ...(recoveryCodes ? { recoveryCodes } : {}) });
}

async function logout(ctx) {
  const { res, ok } = ctx;
  const staff = ctx.req.staff;
  if (staff && staff.sessionId) await revokeSession(staff.sessionId);
  if (staff && staff.id) {
    await writeAudit({ staffId: staff.id, actorLabel: staff.email, action: 'auth.logout', targetType: 'staff', targetId: staff.id, result: 'ok', ...clientInfo(ctx.req) });
  }
  return replyOk(ctx, { success: true });
}

async function me(ctx) {
  const { res, ok, err } = ctx;
  const staff = ctx.req.staff;
  if (!staff) return replyErr(ctx, 401, 'UNAUTHORIZED', 'Staff session required');
  // The shared token has no person behind it; it reports itself as such so the
  // shell can tell the difference instead of showing a made-up name.
  return replyOk(ctx, { staff: { id: staff.id, name: staff.name, email: staff.email, role: staff.role }, legacy: !!staff.legacy });
}

async function listStaff(ctx) {
  const { db, res, ok } = ctx;
  if (!requireOwner(ctx, 'staff.list')) return true;
  const rows = await db.all('SELECT * FROM staff ORDER BY createdAt ASC');
  return replyOk(ctx, { items: rows.map(publicStaff) });
}

async function createStaff(ctx) {
  const { db, res, ok, err } = ctx;
  if (!requireOwner(ctx, 'staff.create')) return true;
  const body = ctx.body || {};
  const email = String(body.email || '').trim().toLowerCase();
  const name = String(body.name || '').trim();
  const role = String(body.role || 'editor');
  if (!email || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return replyErr(ctx, 400, 'BAD_EMAIL', 'A valid email is required');
  if (!name) return replyErr(ctx, 400, 'BAD_NAME', 'A name is required');
  if (badRole(role)) return replyErr(ctx, 400, 'BAD_ROLE', `role must be one of ${ROLES.join(', ')}`);

  const existing = await db.get('SELECT id FROM staff WHERE email=?', email);
  if (existing) return replyErr(ctx, 409, 'EMAIL_TAKEN', 'That email already has a staff account');

  const provided = body.password == null ? '' : String(body.password);
  const temporaryPassword = provided ? null : generatePassword();
  const password = provided || temporaryPassword;
  const policy = checkPolicy(password);
  if (policy) return replyErr(ctx, 400, 'WEAK_PASSWORD', policy);

  const id = crypto.randomUUID();
  const t = nowIso();
  await db.run('INSERT INTO staff(id,email,name,passwordHash,role,createdAt,updatedAt) VALUES(?,?,?,?,?,?,?)',
    id, email, name, await hashPassword(password), role, t, t);
  await writeAudit({
    staffId: ctx.req.staff.id, actorLabel: ctx.req.staff.email, action: 'staff.create', targetType: 'staff', targetId: id,
    result: 'ok', ...clientInfo(ctx.req), meta: { email, role },
  });
  const row = await db.get('SELECT * FROM staff WHERE id=?', id);
  return replyOk(ctx, { staff: publicStaff(row), ...(temporaryPassword ? { temporaryPassword } : {}) });
}

async function patchStaff(ctx) {
  const { db, res, ok, err } = ctx;
  const id = ctx.params.id;
  if (!requireOwner(ctx, 'staff.update', id)) return true;
  const row = await db.get('SELECT * FROM staff WHERE id=?', id);
  if (!row) return replyErr(ctx, 404, 'NOT_FOUND', 'No such staff member');
  const body = ctx.body || {};
  const sets = [];
  const params = [];
  const changed = {};

  if (body.name != null) {
    const name = String(body.name).trim();
    if (!name) return replyErr(ctx, 400, 'BAD_NAME', 'Name cannot be empty');
    sets.push('name=?'); params.push(name); changed.name = name;
  }
  if (body.role != null) {
    const role = String(body.role);
    if (badRole(role)) return replyErr(ctx, 400, 'BAD_ROLE', `role must be one of ${ROLES.join(', ')}`);
    if (row.role === 'owner' && role !== 'owner') {
      const owners = await db.get("SELECT COUNT(*) c FROM staff WHERE role='owner' AND disabledAt IS NULL");
      if (Number(owners.c) <= 1) return replyErr(ctx, 409, 'LAST_OWNER', 'There must always be at least one owner');
    }
    sets.push('role=?'); params.push(role); changed.role = role;
  }
  if (body.disabled != null) {
    const disabled = !!body.disabled;
    if (disabled && row.id === ctx.req.staff.id) return replyErr(ctx, 409, 'SELF_DISABLE', 'You cannot disable your own account');
    if (disabled && row.role === 'owner') {
      const owners = await db.get("SELECT COUNT(*) c FROM staff WHERE role='owner' AND disabledAt IS NULL");
      if (Number(owners.c) <= 1) return replyErr(ctx, 409, 'LAST_OWNER', 'There must always be at least one owner');
    }
    sets.push('disabledAt=?'); params.push(disabled ? nowIso() : null); changed.disabled = disabled;
  }
  if (body.password != null) {
    const policy = checkPolicy(String(body.password));
    if (policy) return replyErr(ctx, 400, 'WEAK_PASSWORD', policy);
    sets.push('passwordHash=?'); params.push(await hashPassword(String(body.password)));
    changed.password = true;
  }
  if (!sets.length) return replyErr(ctx, 400, 'NOTHING_TO_CHANGE', 'Send name, role, disabled or password');
  sets.push('updatedAt=?'); params.push(nowIso());
  params.push(id);
  await db.run(`UPDATE staff SET ${sets.join(', ')} WHERE id=?`, ...params);

  // A password change or a disable ends every open session for that person.
  if (changed.password || changed.disabled) await revokeAllSessions(id);
  await writeAudit({
    staffId: ctx.req.staff.id, actorLabel: ctx.req.staff.email, action: 'staff.update', targetType: 'staff', targetId: id,
    result: 'ok', ...clientInfo(ctx.req), meta: changed,
  });
  const fresh = await db.get('SELECT * FROM staff WHERE id=?', id);
  return replyOk(ctx, { staff: publicStaff(fresh) });
}

async function deleteStaff(ctx) {
  const { db, res, ok, err } = ctx;
  const id = ctx.params.id;
  if (!requireOwner(ctx, 'staff.delete', id)) return true;
  const row = await db.get('SELECT * FROM staff WHERE id=?', id);
  if (!row) return replyErr(ctx, 404, 'NOT_FOUND', 'No such staff member');
  if (row.id === ctx.req.staff.id) return replyErr(ctx, 409, 'SELF_DELETE', 'You cannot delete your own account');
  if (row.role === 'owner' && !row.disabledAt) {
    const owners = await db.get("SELECT COUNT(*) c FROM staff WHERE role='owner' AND disabledAt IS NULL");
    if (Number(owners.c) <= 1) return replyErr(ctx, 409, 'LAST_OWNER', 'There must always be at least one owner');
  }
  // Deleting means disabling: the audit trail must keep pointing at a real row.
  if (!row.disabledAt) await db.run('UPDATE staff SET disabledAt=?, updatedAt=? WHERE id=?', nowIso(), nowIso(), id);
  const revoked = await revokeAllSessions(id);
  await writeAudit({
    staffId: ctx.req.staff.id, actorLabel: ctx.req.staff.email, action: 'staff.delete', targetType: 'staff', targetId: id,
    result: 'ok', ...clientInfo(ctx.req), meta: { email: row.email, sessionsRevoked: revoked },
  });
  const fresh = await db.get('SELECT * FROM staff WHERE id=?', id);
  return replyOk(ctx, { staff: publicStaff(fresh) });
}

async function auditLog(ctx) {
  const { res, ok } = ctx;
  const role = ctx.req.staff && ctx.req.staff.role;
  if (role !== 'owner' && role !== 'admin') {
    ctx.err(res, 403, 'ROLE_REQUIRED', 'Only an owner or an admin can read the audit log');
    return true;
  }
  const limit = ctx.url.searchParams.get('limit');
  return replyOk(ctx, { items: await recentAudit(limit || 100) });
}

/* ------------------------------------------------------------------ */
function register({ admin }) {
  admin.post('/auth/login', login);
  admin.post('/auth/verify-2fa', verifySecondFactor);
  admin.post('/auth/logout', logout);
  admin.get('/auth/me', me);
  admin.get('/staff', listStaff);
  admin.post('/staff', createStaff);
  admin.get('/staff/audit', auditLog);
  admin.patch('/staff/:id', patchStaff);
  admin.delete('/staff/:id', deleteStaff);
}

module.exports = { id: 'staff', register, ROLES };
