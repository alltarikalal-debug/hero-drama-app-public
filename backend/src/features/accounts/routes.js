'use strict';
/**
 * WS4 — accounts: email and password BESIDE Firebase.
 *
 * The Firebase path is untouched. POST /auth/firebase, its verification modes,
 * its tokens and its user object are exactly what they were before this stream;
 * these routes add a second way in for the same account, never a replacement:
 *
 *   POST /auth/register             public, rate limited   -> { tokens, user }
 *   POST /auth/login                public, rate limited   -> { tokens, user }
 *   POST /auth/email/verify         public (code)          -> { success, user }
 *   POST /auth/email/verify/resend  public, strict limit   -> { success }
 *   POST /auth/password/forgot      public, constant reply -> { success: true }
 *   POST /auth/password/reset       public (token)         -> { tokens, user }
 *
 * `{ tokens, user }` is byte-for-byte the shape POST /auth/firebase returns:
 * the payload comes from store.userPayload, which mirrors userJson in
 * src/routes.js field for field, and test/stream-accounts.mjs compares the two
 * key by key against a live Firebase response.
 *
 * GUEST UPGRADE. A guest that registers is upgraded IN PLACE: the same users
 * row gets the email, the password and isGuest=0. Nothing is copied, so
 * episode_unlocks, user_series, watch_history and coin_transactions stay on
 * the account that already owned them and the balance is untouched. If the
 * address already belongs to an account the request is refused with 409
 * EMAIL_TAKEN instead of merging into someone else's account; the existing
 * POST /auth/relink remains the one explicit, credential-proving merge path.
 *
 * PUBLIC PATHS AND routes.js. The legacy chain in src/routes.js runs an auth
 * gate before the feature registry is dispatched, so the four routes that must
 * work WITHOUT a token are unreachable until that one line changes. This stream
 * may not edit a shared file, so the change is a patch in this folder:
 *
 *   backend/src/features/accounts/routes-public-auth.patch
 *   backend/src/features/accounts/PATCH-REQUEST-routes.md
 *
 * Until it is applied those four answer 401 UNAUTHORIZED from the legacy gate.
 * Register and the two verification routes also work WITH a guest's bearer
 * token, so the guest-upgrade flow is live either way.
 */
const auth = require('../../auth');
const store = require('./store');
const mailer = require('./mailer');
const limits = require('./ratelimit');

const MINUTE = 60e3;

/** Wrap a handler so the registry always knows the request was answered. */
const handle = (fn) => async (ctx) => { await fn(ctx); return true; };

function localeOf(ctx) {
  const fromBody = ctx.body && typeof ctx.body.locale === 'string' ? ctx.body.locale : '';
  const fromHeader = String(ctx.req.headers['x-locale'] || '');
  const v = (fromBody || fromHeader || 'en').toLowerCase();
  return v.startsWith('ar') ? 'ar' : 'en';
}

/** The account making this request, from the bearer token or a body token. */
async function callerUser(ctx) {
  const { db } = ctx;
  const m = /^Bearer\s+(.+)$/i.exec(ctx.req.headers.authorization || '');
  const candidates = [];
  if (m) candidates.push(m[1]);
  for (const field of ['accessToken', 'guestAccessToken']) {
    if (ctx.body && typeof ctx.body[field] === 'string' && ctx.body[field]) candidates.push(ctx.body[field]);
  }
  for (const token of candidates) {
    const payload = await auth.verify(token);
    if (payload && payload.type === 'access') {
      const user = await store.byId(db, payload.sub);
      if (user) return user;
    }
  }
  return null;
}

function tooMany(res, err, retryAfterSec, what) {
  return err(res, 429, 'RATE_LIMITED', `Too many ${what} attempts — try again in ${retryAfterSec} seconds`);
}

/**
 * Issue a verification code and mail it. Returns the mailer result.
 *
 * Sending also starts the resend cooldown: the clock runs from the last code
 * that actually left, whether that was a registration or a resend, so a user
 * cannot get two messages a second apart by registering and then hammering
 * resend.
 */
async function sendVerification(ctx, user, locale) {
  const issued = await store.issueVerificationCode(ctx.db, { userId: user.id, email: user.email, purpose: 'email_verify' });
  const result = await mailer.sendVerificationCode({
    db: ctx.db, to: user.email, code: issued.code, expiresMinutes: issued.ttlMinutes,
    name: user.name || null, locale, userId: user.id,
  });
  if (result.status !== 'failed') limits.attempt('resend-cd:' + user.id, 1, limits.RESEND_COOLDOWN_MS);
  return { issued, result };
}

const MAIL_BLOCKED_IN_PRODUCTION = () => !mailer.configured() && process.env.NODE_ENV === 'production';

function register({ app, admin }) {
  // ---------------------------------------------------------------- register
  app.post('/auth/register', handle(async (ctx) => {
    const { body, res, ok, err, db } = ctx;
    const email = String(body.email || '').trim();
    const password = body.password;

    const emailIssue = store.emailProblem(email);
    if (emailIssue) return err(res, 400, 'VALIDATION', emailIssue);
    const passwordIssue = store.passwordProblem(password);
    if (passwordIssue) return err(res, 400, 'VALIDATION', passwordIssue);

    const caller = await callerUser(ctx);
    if (caller && !caller.isGuest) {
      // An account that already exists cannot "register" again on the same token.
      return err(res, 409, 'ALREADY_REGISTERED', 'This session already belongs to a registered account');
    }
    const taken = await store.findByEmail(db, email);
    if (taken) return err(res, 409, 'EMAIL_TAKEN', 'An account with this email already exists. Sign in, or use "forgot password".');

    const passwordHash = await store.hashPassword(password);
    const name = typeof body.name === 'string' && body.name.trim() ? body.name.trim().slice(0, 255) : null;

    let user;
    if (caller && caller.isGuest) {
      // In-place upgrade: same row, same id, same balance, same unlocks.
      user = await store.upgradeGuest(db, caller, { email, passwordHash, name });
    } else {
      user = await store.createAccount(db, { email, passwordHash, name, deviceId: typeof body.deviceId === 'string' ? body.deviceId : null });
    }

    const locale = localeOf(ctx);
    if (!MAIL_BLOCKED_IN_PRODUCTION()) await sendVerification(ctx, user, locale);

    const tokens = await auth.issueTokens(user.id);
    const fresh = await store.byId(db, user.id);
    return ok(res, { tokens, user: store.userPayload(fresh) });
  }));

  // ------------------------------------------------------------------- login
  app.post('/auth/login', handle(async (ctx) => {
    const { body, res, ok, err, db } = ctx;
    const email = String(body.email || '').trim();
    const password = body.password;
    if (!email || typeof password !== 'string' || !password) return err(res, 400, 'VALIDATION', 'email and password are required');

    const key = 'login:' + store.emailKey(email);
    if (limits.blocked(key, limits.LOGIN_MAX, limits.LOGIN_WINDOW_MS)) {
      const probe = limits.attempt(key, limits.LOGIN_MAX, limits.LOGIN_WINDOW_MS);
      return tooMany(res, err, probe.retryAfterSec, 'sign-in');
    }

    const user = await store.findByEmail(db, email);
    // Verify against a throwaway hash when there is no account or no password,
    // so a missing account and a wrong password cost the same time.
    const stored = user && user.passwordHash ? user.passwordHash : await store.dummyHash();
    const okPassword = await store.verifyPassword(password, stored);

    if (!user || !user.passwordHash || !okPassword) {
      const verdict = limits.attempt(key, limits.LOGIN_MAX, limits.LOGIN_WINDOW_MS);
      if (!verdict.allowed) return tooMany(res, err, verdict.retryAfterSec, 'sign-in');
      return err(res, 401, 'INVALID_CREDENTIALS', 'Email or password is incorrect');
    }

    limits.clear(key);
    const tokens = await auth.issueTokens(user.id);
    const fresh = await store.byId(db, user.id);
    return ok(res, { tokens, user: store.userPayload(fresh) });
  }));

  // ----------------------------------------------------------- device guest
  //
  // The way in without Firebase. A device generates an identifier once and
  // keeps it; this exchanges it for the same `{ tokens, user }` every other
  // auth route returns. The row it finds or creates is a real user (isGuest=1,
  // no email, no firebaseUid) with its own coins, unlocks and history, and
  // POST /auth/register upgrades it in place, so nothing is lost when the
  // viewer later makes an account.
  //
  // Why it exists: the Firebase API key in the shipped build is denied by
  // Identity Toolkit (403 on every endpoint, recaptchaParams included), so
  // anonymous Firebase sign-in cannot open a session and the app dead-ends on
  // the login screen. This route is the same door, on our own server.
  app.post('/auth/guest', handle(async (ctx) => {
    const { body, res, ok, err, db } = ctx;
    const deviceId = String(body.deviceId || '').trim();
    if (deviceId.length < 8 || deviceId.length > 128) {
      return err(res, 400, 'VALIDATION', 'deviceId is required (8 to 128 characters)');
    }

    // Same budget as a sign-in attempt: a device that hammers this gets the
    // same cool-off, and the answer never says whether the device was known.
    const key = 'guest:' + deviceId;
    if (limits.blocked(key, limits.LOGIN_MAX, limits.LOGIN_WINDOW_MS)) {
      const probe = limits.attempt(key, limits.LOGIN_MAX, limits.LOGIN_WINDOW_MS);
      return tooMany(res, err, probe.retryAfterSec, 'guest sign-in');
    }
    limits.attempt(key, limits.LOGIN_MAX, limits.LOGIN_WINDOW_MS);

    // Which row this device is.
    //
    // A device key can own more than one guest row. On 2026-12-19 one test device
    // owned 18, balances 30 to 58, because the app sent Android Build.ID as its
    // deviceId: every install of that build shared the key, and every new
    // anonymous Firebase uid minted a fresh row under it. This route used to
    // answer with the OLDEST row, which on such a device is not the account the
    // caller was using - not a wrong balance, a wrong account, with someone
    // else's coins and history.
    //
    // Order of authority, and why:
    //   1. A token the caller presents. It is the only statement of which account
    //      this install actually holds, so if the caller names a row, that is the
    //      row, whatever the device key says.
    //   2. The row with real ledger activity (see findGuestsByDevice), not the
    //      oldest. That keeps the coins somebody earned instead of handing back
    //      an abandoned row.
    //   3. Otherwise a new guest.
    // No balance is ever copied and no row is ever deleted: a merge of two
    // ledgers is a money operation that cannot be undone. What does happen is a
    // fold - mergeDeviceGuests keeps the row with real state, retires the others
    // by re-pointing their deviceId at it, and leaves every coin where it was -
    // so the key stops being ambiguous without anyone's balance moving. The
    // count is reported in the response (deviceRows) and in the log.
    const caller = await callerUser(ctx);
    const legacyId = String(body.legacyDeviceId || '').trim();
    const rowsHere = await store.findGuestsByDevice(db, deviceId);
    let user = null;
    let mergedFrom = 0;
    if (legacyId && legacyId !== deviceId) {
      // The one-time move off the shared build key: fold the rows that key owns
      // onto the one with real state, then let that row answer to this install's
      // own key. Nothing is copied between balances; see mergeDeviceGuests.
      const legacyRows = await store.findGuestsByDevice(db, legacyId);
      if (legacyRows.length) {
        mergedFrom = legacyRows.length;
        user = await store.mergeDeviceGuests(db, legacyId, caller ? caller.id : null);
        if (user) {
          await store.adoptDevice(db, user.id, deviceId);
          user = await store.byId(db, user.id);
        }
      }
    }
    if (!user && rowsHere.length) {
      mergedFrom = rowsHere.length;
      user = await store.mergeDeviceGuests(db, deviceId, caller ? caller.id : null);
    }
    if (!user) {
      user = await store.createGuest(db, {
        deviceId,
        platform: typeof body.platform === 'string' ? body.platform.slice(0, 32) : null,
        appVersion: typeof body.appVersion === 'string' ? body.appVersion.slice(0, 32) : null,
        locale: localeOf(ctx),
      });
    }

    const tokens = await auth.issueTokens(user.id);
    const fresh = await store.byId(db, user.id);
    return ok(res, {
      tokens,
      user: store.userPayload(fresh),
      // Present only when the key was ambiguous, so a client (and a person
      // reading a log) can see that this device owned more than one row.
      ...(mergedFrom > 1 ? { deviceRows: mergedFrom } : {}),
    });
  }));

  // ----------------------------------------------------------- email verify
  app.post('/auth/email/verify', handle(async (ctx) => {
    const { body, res, ok, err, db } = ctx;
    const user = await callerUser(ctx) || (body.email ? await store.findByEmail(db, body.email) : null);
    if (!user) return err(res, 404, 'NOT_FOUND', 'No account for this email');

    const key = 'code:' + user.id;
    const verdict = limits.attempt(key, limits.CODE_MAX, limits.CODE_WINDOW_MS);
    if (!verdict.allowed) return tooMany(res, err, verdict.retryAfterSec, 'code');

    const check = await store.checkVerificationCode(db, { userId: user.id, code: body.code, purpose: 'email_verify', maxAttempts: limits.CODE_MAX });
    if (!check.ok) {
      const message = check.reason === 'expired' ? 'The code has expired — ask for a new one'
        : check.reason === 'missing' ? 'There is no code waiting for this account — ask for a new one'
          : check.reason === 'too_many' ? 'Too many wrong codes — ask for a new one'
            : 'The code is not correct';
      return err(res, 400, 'INVALID_CODE', message);
    }

    limits.clear(key);
    await store.markEmailVerified(db, user.id);
    const fresh = await store.byId(db, user.id);
    return ok(res, { success: true, user: store.userPayload(fresh) });
  }));

  // -------------------------------------------------- email verify: resend
  app.post('/auth/email/verify/resend', handle(async (ctx) => {
    const { body, res, ok, err, db } = ctx;
    const user = await callerUser(ctx) || (body.email ? await store.findByEmail(db, body.email) : null);
    if (!user) return err(res, 404, 'NOT_FOUND', 'No account for this email');
    if (!user.email) return err(res, 400, 'VALIDATION', 'This account has no email address');
    if (user.emailVerifiedAt) return ok(res, { success: true });
    if (MAIL_BLOCKED_IN_PRODUCTION()) return err(res, 503, 'MAIL_NOT_CONFIGURED', 'Email sending is not configured on this server');

    const cooldownKey = 'resend-cd:' + user.id;
    const cooldown = limits.attempt(cooldownKey, 1, limits.RESEND_COOLDOWN_MS);
    if (!cooldown.allowed) return tooMany(res, err, cooldown.retryAfterSec, 'code request');
    const windowKey = 'resend:' + user.id;
    const windowVerdict = limits.attempt(windowKey, limits.RESEND_MAX, limits.RESEND_WINDOW_MS);
    if (!windowVerdict.allowed) {
      limits.clear(cooldownKey);
      return tooMany(res, err, windowVerdict.retryAfterSec, 'code request');
    }

    const { result } = await sendVerification(ctx, user, localeOf(ctx));
    if (result.status === 'failed') {
      // Nothing reached the user, so let them retry immediately instead of
      // making them wait a minute for a mail that never left.
      limits.clear(cooldownKey);
      return err(res, 502, 'MAIL_SEND_FAILED', 'The mail server did not accept the message — try again shortly');
    }
    return ok(res, { success: true });
  }));

  // ------------------------------------------------------- password forgot
  app.post('/auth/password/forgot', handle(async (ctx) => {
    const { body, res, ok, db } = ctx;
    const email = String(body.email || '').trim();
    // Constant reply: the same body for a known and an unknown address, so this
    // endpoint cannot be used to find out who has an account.
    const reply = () => ok(res, { success: true });

    if (!email) return reply();
    const key = 'forgot:' + store.emailKey(email);
    if (!limits.attempt(key, 5, 60 * MINUTE).allowed) return reply();

    const user = await store.findByEmail(db, email);
    if (!user || !user.email) return reply();

    const reset = await store.issueResetToken(db, user);
    await mailer.sendPasswordReset({
      db, to: user.email, token: reset.token, expiresMinutes: reset.ttlMinutes,
      name: user.name || null, locale: localeOf(ctx), userId: user.id,
    });
    return reply();
  }));

  // -------------------------------------------------------- password reset
  app.post('/auth/password/reset', handle(async (ctx) => {
    const { body, res, ok, err, db } = ctx;
    const token = typeof body.token === 'string' ? body.token.trim() : '';
    if (!token) return err(res, 400, 'VALIDATION', 'token is required');
    const passwordIssue = store.passwordProblem(body.password);
    if (passwordIssue) return err(res, 400, 'VALIDATION', passwordIssue);

    const user = await store.userForResetToken(db, token);
    if (!user) return err(res, 400, 'INVALID_TOKEN', 'This reset code is invalid or has expired — ask for a new one');

    const passwordHash = await store.hashPassword(body.password);
    const updated = await store.completeReset(db, user, passwordHash);
    // The reset proves control of the address, so the wrong-password counter
    // that locked this account is cleared with it; otherwise a person who
    // locked themselves out would still be refused after resetting.
    limits.clear('login:' + store.emailKey(updated.email));
    const tokens = await auth.issueTokens(updated.id);
    return ok(res, { tokens, user: store.userPayload(await store.byId(db, updated.id)) });
  }));

  // ------------------------------------------------------------- admin read
  admin.get('/accounts', handle(async (ctx) => {
    const { url, res, ok, db } = ctx;
    const q = String(url.searchParams.get('q') || '').trim();
    const filter = String(url.searchParams.get('filter') || 'all');
    const limit = Math.min(Math.max(parseInt(url.searchParams.get('limit') || '50', 10) || 50, 1), 200);
    const offset = Math.max(parseInt(url.searchParams.get('cursor') || '0', 10) || 0, 0);

    const where = [];
    const params = [];
    if (q) {
      where.push('(email LIKE ? OR name LIKE ? OR id LIKE ?)');
      const like = `%${q}%`;
      params.push(like, like, like);
    }
    if (filter === 'guests') where.push('isGuest=1');
    else if (filter === 'verified') where.push('emailVerifiedAt IS NOT NULL');
    else if (filter === 'unverified') where.push('emailKey IS NOT NULL AND emailVerifiedAt IS NULL');
    else if (filter === 'password') where.push('passwordHash IS NOT NULL');
    else if (filter === 'firebase') where.push('firebaseUid IS NOT NULL');
    const clause = where.length ? ' WHERE ' + where.join(' AND ') : '';

    const total = (await db.get(`SELECT COUNT(*) c FROM users${clause}`, ...params)).c;
    const rows = await db.all(
      `SELECT id,email,name,isGuest,isPro,coinBalance,xp,createdAt,linkedAt,platform,locale,
              passwordHash IS NOT NULL AS hasPassword,
              firebaseUid IS NOT NULL AS hasFirebase,
              googleId IS NOT NULL AS hasGoogle,
              appleId IS NOT NULL AS hasApple,
              emailVerifiedAt, resetTokenExpiry
       FROM users${clause} ORDER BY createdAt DESC, id DESC LIMIT ? OFFSET ?`,
      ...params, limit, offset,
    );
    const items = rows.map((r) => ({
      id: r.id, email: r.email, name: r.name, isGuest: !!r.isGuest, isPro: !!r.isPro,
      coinBalance: r.coinBalance || 0, xp: r.xp || 0, createdAt: r.createdAt, linkedAt: r.linkedAt,
      platform: r.platform, locale: r.locale,
      providers: [r.hasPassword ? 'password' : null, r.hasFirebase ? 'firebase' : null, r.hasGoogle ? 'google' : null, r.hasApple ? 'apple' : null].filter(Boolean),
      emailVerified: !!r.emailVerifiedAt, emailVerifiedAt: r.emailVerifiedAt,
      resetPending: !!r.resetTokenExpiry,
    }));
    const next = offset + items.length < total ? String(offset + items.length) : null;
    return ok(res, { items, total, cursor: next });
  }));

  admin.get('/accounts/:id', handle(async (ctx) => {
    const { params, res, ok, err, db } = ctx;
    const u = await store.byId(db, params.id);
    if (!u) return err(res, 404, 'NOT_FOUND', 'User not found');
    const count = async (sql, ...p) => (await db.get(sql, ...p)).c;
    return ok(res, {
      account: {
        id: u.id, email: u.email, name: u.name, isGuest: !!u.isGuest, isPro: store.isPro(u),
        coinBalance: u.coinBalance || 0, xp: u.xp || 0, level: store.levelFromXp(u.xp || 0),
        createdAt: u.createdAt, updatedAt: u.updatedAt, linkedAt: u.linkedAt,
        platform: u.platform, appVersion: u.appVersion, locale: u.locale,
        providers: [u.passwordHash ? 'password' : null, u.firebaseUid ? 'firebase' : null, u.googleId ? 'google' : null, u.appleId ? 'apple' : null].filter(Boolean),
        emailVerifiedAt: u.emailVerifiedAt || null, resetTokenExpiry: u.resetTokenExpiry || null,
      },
      counts: {
        unlocks: await count('SELECT COUNT(*) c FROM episode_unlocks WHERE userId=?', u.id),
        favorites: await count('SELECT COUNT(*) c FROM user_series WHERE userId=?', u.id),
        history: await count('SELECT COUNT(*) c FROM watch_history WHERE userId=?', u.id),
        transactions: await count('SELECT COUNT(*) c FROM coin_transactions WHERE userId=?', u.id),
        sessions: await count('SELECT COUNT(*) c FROM refresh_tokens WHERE userId=? AND revoked=0', u.id),
      },
      recentTransactions: await db.all('SELECT id,amount,type,refId,balanceAfter,createdAt FROM coin_transactions WHERE userId=? ORDER BY createdAt DESC, id DESC LIMIT 10', u.id),
      recentMail: await db.all('SELECT id,template,locale,subject,status,error,createdAt FROM mail_log WHERE userId=? ORDER BY createdAt DESC, id DESC LIMIT 10', u.id),
    });
  }));

  admin.post('/accounts/:id/verify-email', handle(async (ctx) => {
    const { params, res, ok, err, db } = ctx;
    const u = await store.byId(db, params.id);
    if (!u) return err(res, 404, 'NOT_FOUND', 'User not found');
    await store.markEmailVerified(db, u.id);
    return ok(res, { success: true });
  }));

  admin.post('/accounts/:id/send-reset', handle(async (ctx) => {
    const { params, res, ok, err, db } = ctx;
    const u = await store.byId(db, params.id);
    if (!u) return err(res, 404, 'NOT_FOUND', 'User not found');
    if (!u.email) return err(res, 400, 'VALIDATION', 'This account has no email address');
    const reset = await store.issueResetToken(db, u);
    const result = await mailer.sendPasswordReset({
      db, to: u.email, token: reset.token, expiresMinutes: reset.ttlMinutes,
      name: u.name || null, locale: localeOf(ctx), userId: u.id,
    });
    return ok(res, { success: result.status !== 'failed', sent: result.sent, status: result.status, expiresAt: reset.expires });
  }));

  admin.get('/mail', handle(async (ctx) => {
    const { url, res, ok, db } = ctx;
    const limit = Math.min(Math.max(parseInt(url.searchParams.get('limit') || '50', 10) || 50, 1), 200);
    const items = await db.all(
      `SELECT m.id, m.userId, m.toEmail, m.template, m.locale, m.subject, m.status, m.providerMessageId, m.error, m.createdAt,
              u.email AS userEmail
       FROM mail_log m LEFT JOIN users u ON u.id = m.userId
       ORDER BY m.createdAt DESC, m.id DESC LIMIT ?`, limit,
    );
    const failed = (await db.get("SELECT COUNT(*) c FROM mail_log WHERE status='failed'")).c;
    return ok(res, { items, failed, configured: mailer.configured() });
  }));
}

module.exports = { id: 'accounts', register };
