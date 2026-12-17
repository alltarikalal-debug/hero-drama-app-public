'use strict';
/**
 * Mailer (WS4) — one HTTP sender, used by this stream and by WS1.
 *
 * Configuration comes from the environment only (rule 2); no provider host,
 * key or address is written in this file:
 *
 *   MAIL_PROVIDER   'resend' (default) | 'brevo'
 *   MAIL_API_URL    the provider's send endpoint; required to send at all
 *   MAIL_API_KEY    the provider key (Bearer for Resend, api-key for Brevo)
 *   MAIL_FROM       the From address, e.g. no-reply@herodramaapp.com
 *   MAIL_FROM_NAME  display name, default 'Hero Drama'
 *   MAIL_APP_NAME   product name in the templates, default 'Hero Drama'
 *   APP_PUBLIC_URL  public site root used to build links, e.g. https://herodramaapp.com
 *
 * Behaviour when no provider is configured: the message is NOT claimed as
 * sent. It is rendered, written to the process log with a clear DEV marker and
 * recorded in mail_log with status 'dev_console' outside production, or
 * 'not_configured' in production. Callers decide what to tell the user; the
 * resend endpoint returns 503 MAIL_NOT_CONFIGURED rather than a false success.
 *
 * Every attempt is recorded in `mail_log` (recipient, template, locale,
 * subject, status, provider id, error). The body and the code are never
 * stored there: a mail log is not a place to keep live credentials.
 *
 * Interface for other streams:
 *
 *   const mailer = require('../accounts/mailer');
 *   await mailer.send({ to, template: 'staff_invite', locale: 'ar', data: { inviteUrl } });
 *   await mailer.sendStaffInvite({ to, inviteUrl, staffName, role, inviterName, locale });
 *
 * `send` resolves to { sent, status, id, error } and never throws for a
 * provider failure, so a caller can decide whether a mail failure should fail
 * its own request.
 */
const { randomToken } = require('./secrets');
const templates = require('./templates');

const cfg = () => ({
  provider: (process.env.MAIL_PROVIDER || 'resend').toLowerCase(),
  url: process.env.MAIL_API_URL || '',
  key: process.env.MAIL_API_KEY || '',
  from: process.env.MAIL_FROM || '',
  fromName: process.env.MAIL_FROM_NAME || process.env.MAIL_APP_NAME || 'Hero Drama',
  appName: process.env.MAIL_APP_NAME || 'Hero Drama',
});

const configured = () => { const c = cfg(); return !!(c.url && c.from); };

function payloadFor(c, { to, subject, html, text }) {
  if (c.provider === 'brevo') {
    return {
      headers: { 'api-key': c.key, 'Content-Type': 'application/json', Accept: 'application/json' },
      body: {
        sender: { email: c.from, name: c.fromName },
        to: [{ email: to }],
        subject,
        htmlContent: html,
        textContent: text,
      },
    };
  }
  // Resend and any Resend-compatible endpoint.
  return {
    headers: { Authorization: `Bearer ${c.key}`, 'Content-Type': 'application/json' },
    body: { from: `${c.fromName} <${c.from}>`, to: [to], subject, html, text },
  };
}

async function deliver({ to, subject, html, text }) {
  const c = cfg();
  if (!configured()) {
    const dev = process.env.NODE_ENV !== 'production';
    if (dev) {
      // Visible in the server log so a developer can finish a sign-up locally.
      console.log(`[mail:dev] to=${to} subject=${JSON.stringify(subject)}\n${text}\n[/mail:dev]`);
    }
    return { sent: false, status: dev ? 'dev_console' : 'not_configured', providerMessageId: null, error: null };
  }
  const { headers, body } = payloadFor(c, { to, subject, html, text });
  try {
    const res = await fetch(c.url, {
      method: 'POST',
      headers,
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(12000),
    });
    const raw = await res.text();
    let parsed = null;
    try { parsed = JSON.parse(raw); } catch { /* provider answered with plain text */ }
    if (!res.ok) {
      const msg = (parsed && (parsed.message || parsed.error || parsed.errors)) || raw.slice(0, 300) || `HTTP ${res.status}`;
      return { sent: false, status: 'failed', providerMessageId: null, error: `HTTP ${res.status}: ${typeof msg === 'string' ? msg : JSON.stringify(msg)}` };
    }
    const id = (parsed && (parsed.id || parsed.messageId || (Array.isArray(parsed.messageIds) ? parsed.messageIds[0] : null))) || null;
    return { sent: true, status: 'sent', providerMessageId: id ? String(id) : null, error: null };
  } catch (e) {
    const reason = e && e.name === 'TimeoutError' ? 'provider timed out after 12s' : String((e && e.message) || e);
    return { sent: false, status: 'failed', providerMessageId: null, error: reason };
  }
}

/**
 * Render, send, record. Never throws for provider problems.
 * `db` is the shared data layer from the feature context; pass it in so this
 * module does not create a second pool.
 */
async function send({ db, to, template, locale = 'en', data = {}, userId = null }) {
  const rendered = templates.render(template, locale, data);
  const result = await deliver({ to, subject: rendered.subject, html: rendered.html, text: rendered.text });
  const id = randomToken(12);
  try {
    await db.run(
      'INSERT INTO mail_log(id,userId,toEmail,template,locale,subject,status,providerMessageId,error,createdAt) VALUES(?,?,?,?,?,?,?,?,?,?)',
      id, userId, String(to).slice(0, 191), template, locale === 'ar' ? 'ar' : 'en', String(rendered.subject).slice(0, 255),
      result.status, result.providerMessageId, result.error ? String(result.error).slice(0, 1000) : null, new Date().toISOString(),
    );
  } catch (e) {
    // A log failure must not lose the fact that the mail went out; report it.
    console.error('[mailer] could not record mail_log row: ' + e.message);
  }
  return { sent: result.sent, status: result.status, id, error: result.error };
}

/** Verification code mail. */
function sendVerificationCode({ db, to, code, expiresMinutes, name, locale, userId }) {
  return send({ db, to, template: 'verify_code', locale, userId, data: { code, expiresMinutes, name } });
}

/** Password reset mail: a code the app accepts, plus a link when a site root is set. */
function sendPasswordReset({ db, to, token, expiresMinutes, name, locale, userId }) {
  const base = templates.publicUrl();
  const link = base ? `${base}/reset-password?token=${encodeURIComponent(token)}` : null;
  return send({ db, to, template: 'reset_password', locale, userId, data: { token, link, expiresMinutes, name } });
}

/** Staff invitation, for WS1. */
function sendStaffInvite({ db, to, inviteUrl, staffName, role, inviterName, expiresHours = 48, locale, userId = null }) {
  return send({ db, to, template: 'staff_invite', locale, userId, data: { inviteUrl, staffName, role, inviterName, expiresHours } });
}

module.exports = { send, sendVerificationCode, sendPasswordReset, sendStaffInvite, render: templates.render, configured, templates: templates.templates };
