'use strict';
/**
 * Mail templates (WS4) — Arabic and English.
 *
 * One function per template, returning { subject, html, text }. Both languages
 * always exist: `locale` picks one, anything that is not Arabic falls back to
 * English, and the Arabic body is right-to-left with dir="rtl" on the wrapper
 * so the client does not have to guess.
 *
 * Every template is plain HTML with inline styles only: mail clients strip
 * stylesheets, and an external font or image would also leak a read receipt.
 * The text part is not an afterthought - it is what a plain-text client and a
 * spam filter actually read.
 */

const APP_NAME = () => process.env.MAIL_APP_NAME || 'Hero Drama';
const PUBLIC_URL = () => (process.env.APP_PUBLIC_URL || '').replace(/\/$/, '');

function escapeHtml(v) {
  return String(v == null ? '' : v).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

function wrap({ locale, title, bodyHtml }) {
  const dir = locale === 'ar' ? 'rtl' : 'ltr';
  const align = locale === 'ar' ? 'right' : 'left';
  return `<!doctype html>
<html dir="${dir}" lang="${locale}">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${escapeHtml(title)}</title></head>
<body style="margin:0;padding:0;background:#0f0f14;color:#f2f2f5;font-family:-apple-system,Segoe UI,Roboto,Arial,sans-serif">
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#0f0f14;padding:24px 12px">
    <tr><td align="center">
      <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:520px;background:#17171f;border-radius:14px;padding:28px">
        <tr><td style="text-align:${align}">
          <div style="font-size:18px;font-weight:700;letter-spacing:.3px;color:#e50914">${escapeHtml(APP_NAME())}</div>
          <h1 style="font-size:20px;margin:16px 0 8px;color:#fff">${escapeHtml(title)}</h1>
          ${bodyHtml}
          <p style="margin:24px 0 0;font-size:12px;color:#8a8a99">${locale === 'ar' ? 'إذا لم تطلب هذا، تجاهل الرسالة — لن يتغير شيء في حسابك.' : 'If you did not ask for this, ignore this message - nothing on your account changes.'}</p>
        </td></tr>
      </table>
    </td></tr>
  </table>
</body></html>`;
}

/** Verification code mail. */
function verifyCode({ locale, code, expiresMinutes, name }) {
  const ar = locale === 'ar';
  const subject = ar ? `رمز التحقق من بريدك — ${APP_NAME()}` : `Your ${APP_NAME()} verification code`;
  const title = ar ? 'تحقق من بريدك الإلكتروني' : 'Verify your email address';
  const hi = name ? (ar ? `أهلًا ${name}،` : `Hi ${name},`) : (ar ? 'أهلًا،' : 'Hi,');
  const lead = ar
    ? 'أدخل الرمز التالي في التطبيق لإكمال إنشاء حسابك:'
    : 'Enter this code in the app to finish setting up your account:';
  const valid = ar ? `الرمز صالح لمدة ${expiresMinutes} دقيقة.` : `The code is valid for ${expiresMinutes} minutes.`;
  const bodyHtml = `
    <p style="margin:0 0 14px;font-size:14px;color:#c9c9d4">${escapeHtml(hi)}</p>
    <p style="margin:0 0 14px;font-size:14px;line-height:1.7;color:#c9c9d4">${escapeHtml(lead)}</p>
    <div style="font-size:34px;font-weight:700;letter-spacing:10px;color:#fff;background:#0f0f14;border-radius:10px;padding:14px 0;text-align:center;direction:ltr">${escapeHtml(code)}</div>
    <p style="margin:14px 0 0;font-size:13px;color:#8a8a99">${escapeHtml(valid)}</p>`;
  const text = [hi, '', lead, '', code, '', valid].join('\n');
  return { subject, html: wrap({ locale: ar ? 'ar' : 'en', title, bodyHtml }), text };
}

/** Password reset mail. */
function resetPassword({ locale, token, link, expiresMinutes, name }) {
  const ar = locale === 'ar';
  const subject = ar ? `إعادة تعيين كلمة المرور — ${APP_NAME()}` : `Reset your ${APP_NAME()} password`;
  const title = ar ? 'إعادة تعيين كلمة المرور' : 'Reset your password';
  const hi = name ? (ar ? `أهلًا ${name}،` : `Hi ${name},`) : (ar ? 'أهلًا،' : 'Hi,');
  const lead = ar
    ? 'وصلنا طلب لإعادة تعيين كلمة المرور على حسابك. استخدم الرمز التالي في التطبيق:'
    : 'We received a request to reset the password on your account. Use this code in the app:';
  const valid = ar ? `الرمز صالح لمدة ${expiresMinutes} دقيقة ولمرة واحدة.` : `The code is valid for ${expiresMinutes} minutes and can be used once.`;
  const linkHtml = link
    ? `<p style="margin:16px 0 0"><a href="${escapeHtml(link)}" style="display:inline-block;background:#e50914;color:#fff;text-decoration:none;padding:11px 18px;border-radius:8px;font-weight:600;font-size:14px">${ar ? 'إعادة التعيين الآن' : 'Reset now'}</a></p>`
    : '';
  const bodyHtml = `
    <p style="margin:0 0 14px;font-size:14px;color:#c9c9d4">${escapeHtml(hi)}</p>
    <p style="margin:0 0 14px;font-size:14px;line-height:1.7;color:#c9c9d4">${escapeHtml(lead)}</p>
    <div style="font-size:16px;font-weight:600;color:#fff;background:#0f0f14;border-radius:10px;padding:14px;text-align:center;direction:ltr;word-break:break-all">${escapeHtml(token)}</div>
    ${linkHtml}
    <p style="margin:14px 0 0;font-size:13px;color:#8a8a99">${escapeHtml(valid)}</p>`;
  const text = [hi, '', lead, '', token, link ? '' : null, link || null, '', valid].filter((x) => x !== null).join('\n');
  return { subject, html: wrap({ locale: ar ? 'ar' : 'en', title, bodyHtml }), text };
}

/**
 * Staff invitation mail. This is the template WS1 (staff and permissions)
 * uses through the mailer interface; the invite link is built by the caller
 * because only the staff feature knows its own accept route.
 */
function staffInvite({ locale, inviteUrl, staffName, role, inviterName, expiresHours }) {
  const ar = locale === 'ar';
  const subject = ar ? `دعوة للانضمام إلى لوحة ${APP_NAME()}` : `You are invited to the ${APP_NAME()} admin`;
  const title = ar ? 'دعوة إلى لوحة الإدارة' : 'Admin invitation';
  const hi = staffName ? (ar ? `أهلًا ${staffName}،` : `Hi ${staffName},`) : (ar ? 'أهلًا،' : 'Hi,');
  const who = inviterName
    ? (ar ? `دعاك ${inviterName} للانضمام إلى لوحة إدارة ${APP_NAME()}.` : `${inviterName} invited you to the ${APP_NAME()} admin dashboard.`)
    : (ar ? `تمت دعوتك للانضمام إلى لوحة إدارة ${APP_NAME()}.` : `You have been invited to the ${APP_NAME()} admin dashboard.`);
  const roleLine = role ? (ar ? `دورك: ${role}` : `Your role: ${role}`) : '';
  const valid = ar ? `الرابط صالح لمدة ${expiresHours} ساعة ولمرة واحدة.` : `The link is valid for ${expiresHours} hours and works once.`;
  const bodyHtml = `
    <p style="margin:0 0 14px;font-size:14px;color:#c9c9d4">${escapeHtml(hi)}</p>
    <p style="margin:0 0 10px;font-size:14px;line-height:1.7;color:#c9c9d4">${escapeHtml(who)}</p>
    ${roleLine ? `<p style="margin:0 0 10px;font-size:13px;color:#8a8a99">${escapeHtml(roleLine)}</p>` : ''}
    <p style="margin:16px 0 0"><a href="${escapeHtml(inviteUrl)}" style="display:inline-block;background:#e50914;color:#fff;text-decoration:none;padding:11px 18px;border-radius:8px;font-weight:600;font-size:14px">${ar ? 'قبول الدعوة' : 'Accept invitation'}</a></p>
    <p style="margin:14px 0 0;font-size:13px;color:#8a8a99">${escapeHtml(valid)}</p>`;
  const text = [hi, '', who, roleLine, '', inviteUrl, '', valid].filter(Boolean).join('\n');
  return { subject, html: wrap({ locale: ar ? 'ar' : 'en', title, bodyHtml }), text };
}

const TEMPLATES = { verify_code: verifyCode, reset_password: resetPassword, staff_invite: staffInvite };

/** Render a template by name. Throws on an unknown name (a bug, not a user error). */
function render(template, locale, data = {}) {
  const fn = TEMPLATES[template];
  if (!fn) throw new Error(`unknown mail template: ${template}`);
  const lang = locale === 'ar' ? 'ar' : 'en';
  return fn({ locale: lang, ...data });
}

module.exports = { render, templates: Object.keys(TEMPLATES), publicUrl: PUBLIC_URL };
