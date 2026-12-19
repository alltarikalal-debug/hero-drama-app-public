'use strict';
const API = '/api/v1/admin';
const TOKEN_KEY = 'heroDramaAdminToken';
const $ = (id) => document.getElementById(id);
const esc = (v) => String(v == null ? '' : v).replace(/[&<>"']/g, (c) => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
/* Counts the way the app prints them (lib/core/coin_format.dart): plain thousands separators,
   no abbreviation, and a ledger delta carries a sign only when it is not zero. */
const fmtNum = (v) => { if (v === null || v === undefined || v === '') return ''; const n = Number(v); if (!isFinite(n)) return esc(v); return n.toLocaleString('en-US', { maximumFractionDigits: 2 }); };
const fmtDelta = (v) => { const n = Number(v); if (!isFinite(n)) return esc(v); return (n > 0 ? '+' : '') + n.toLocaleString('en-US', { maximumFractionDigits: 2 }); };
/* Shared themed confirmation. Resolves true on confirm, false on cancel, Escape or backdrop.
   The destructive word goes red inside the body; the confirm button stays the coral primary. */
function dlgBodyHtml(body, danger) {
  const safe = esc(body);
  return danger ? safe.replace(/\*([^*]+)\*/g, '<span class="danger-word">$1</span>') : safe.replace(/\*([^*]+)\*/g, '$1');
}
function confirmDialog(title, body, confirmLabel, danger) {
  return new Promise((resolve) => {
    const prev = document.activeElement;
    const back = document.createElement('div');
    back.className = 'dlg-back';
    back.innerHTML = '<div class="dlg" role="dialog" aria-modal="true" aria-labelledby="dlgTitle" aria-describedby="dlgBody">'
      + '<h3 id="dlgTitle">' + esc(title) + '</h3>'
      + '<p id="dlgBody">' + dlgBodyHtml(body, danger) + '</p>'
      + '<div class="row dlg-actions"><button type="button" class="btn" data-dlg-cancel>Cancel</button>'
      + '<button type="button" class="btn danger" data-dlg-ok>' + esc(confirmLabel) + '</button></div></div>';
    const onKey = (e) => {
      if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); done(false); }
    };
    function done(v) {
      document.removeEventListener('keydown', onKey, true);
      back.remove();
      try { if (prev && prev.focus) prev.focus(); } catch (e) { /* the trigger may be gone after a delete */ }
      resolve(v);
    }
    back.addEventListener('click', (e) => { if (e.target === back) done(false); });
    back.querySelector('[data-dlg-cancel]').addEventListener('click', () => done(false));
    back.querySelector('[data-dlg-ok]').addEventListener('click', () => done(true));
    document.addEventListener('keydown', onKey, true);
    document.body.appendChild(back);
    back.querySelector('[data-dlg-cancel]').focus();
  });
}
/* Empty table state: heading, one sentence, and one action when the section has an obvious one.
   actionTarget is a field id to focus, or section:<name> to move to that section. */
function emptyState(colspan, heading, sentence, actionLabel, actionTarget) {
  const btn = (actionLabel && actionTarget)
    ? '<button type="button" class="btn secondary small" data-empty-target="' + esc(actionTarget) + '">' + esc(actionLabel) + '</button>'
    : '';
  return '<tr><td colspan="' + colspan + '"><div class="empty"><div class="empty-h">' + esc(heading) + '</div>'
    + '<p class="empty-p">' + esc(sentence) + '</p>' + btn + '</div></td></tr>';
}
document.addEventListener('click', (e) => {
  const b = e.target && e.target.closest ? e.target.closest('[data-empty-target]') : null;
  if (!b) return;
  const t = b.dataset.emptyTarget;
  if (t.indexOf('section:') === 0) { loadSection(t.slice(8)); return; }
  const el = $(t);
  if (el) { if (el.scrollIntoView) el.scrollIntoView({ block: 'center', behavior: 'smooth' }); el.focus(); }
});

const num = (id) => { const v = $(id).value.trim(); return v === '' ? undefined : Number(v); };
const str = (id) => $(id).value.trim();
let cache = { genres: [], series: [], users: [], homePicked: [] };

let toastEl = null; let toastTimer = null;
function toast(msg, isErr) {
  // One toast at a time: a new message replaces the one on screen instead of stacking beside it, so a refusal can never sit next to an older success.
  if (toastEl) { toastEl.remove(); toastEl = null; }
  if (toastTimer) { clearTimeout(toastTimer); toastTimer = null; }
  const t = document.createElement('div'); t.className = 'toast' + (isErr ? ' err' : ''); t.textContent = msg;
  document.body.appendChild(t); toastEl = t;
  toastTimer = setTimeout(() => { if (toastEl === t) { t.remove(); toastEl = null; } }, 4000);
}
function token() { return sessionStorage.getItem(TOKEN_KEY) || ''; }
const API_NOUNS = { subtitles: 'subtitle versions', 'home-sections': 'home sections', 'image-ads': 'image ads', 'reward-tasks': 'reward tasks', missions: 'missions', 'sub-series': 'series list', wiring: 'wiring', stats: 'stats', cast: 'cast', coins: 'coins' };
function apiNoun(path) {
  const parts = String(path).split('?')[0].split('/').filter(Boolean);
  const last = parts[parts.length - 1] || 'data';
  const prev = parts[parts.length - 2] || '';
  if (API_NOUNS[last]) return API_NOUNS[last];
  if (API_NOUNS[prev]) return API_NOUNS[prev];
  if (/^[0-9a-f-]{8,}$/i.test(last) || /^\d+$/.test(last)) return prev.replace(/-/g, ' ') || 'data';
  return API_NOUNS[last] || last.replace(/-/g, ' ');
}
// A message the server wrote for a person is the answer to 'why', so it is shown.
// A route dump, a stack or a JSON blob is not: it replaces the sentence with the
// dashboard's own wording, and the raw text stays in the console for a developer.
function readableDetail(detail) {
  const s = String(detail || '').replace(/\s+/g, ' ').trim();
  if (!s || s.length > 200) return '';
  if (/^No admin route/i.test(s)) return '';
  if (/\b(GET|POST|PATCH|PUT|DELETE)\s+\//.test(s)) return '';
  if (/\bat\s+[\w$.<>]+\s+\(|\.js:\d+|\/src\/|\bstack\b/i.test(s)) return '';
  if (/^[[{]/.test(s)) return '';
  return s;
}
function plainApiError(method, path, status, detail) {
  const verb = method === 'GET' ? 'load' : (method === 'DELETE' ? 'delete' : 'save');
  const said = readableDetail(detail);
  return 'Could not ' + verb + ' ' + apiNoun(path) + (said ? ': ' + said : '') + ' (HTTP ' + status + ')';
}
async function api(path, opts = {}) {
  const res = await fetch(API + path, { ...opts, headers: { 'Content-Type': 'application/json', 'X-Admin-Token': token(), ...(opts.headers || {}) } });
  let data = null; try { data = await res.json(); } catch (e) {}
  if (res.status === 401) { showLogin('Session expired or invalid token.'); throw new Error('Unauthorized'); }
  if (!res.ok) {
    // The operator reads what the dashboard could not do, plus the server's own sentence when it is one a person wrote; raw router wording stays in the console.
    const method = String(opts.method || 'GET').toUpperCase();
    const detail = (data && data.error && data.error.message) || '';
    console.warn('[api] ' + method + ' ' + path + ' answered HTTP ' + res.status + (detail ? ' - ' + detail : ''));
    const e = new Error(plainApiError(method, path, res.status, detail));
    e.status = res.status; e.detail = detail;
    throw e;
  }
  return data ? data.data : null;
}
const get = (p) => api(p);
const post = (p, b) => api(p, { method: 'POST', body: JSON.stringify(b || {}) });
const patch = (p, b) => api(p, { method: 'PATCH', body: JSON.stringify(b || {}) });
const del = (p) => api(p, { method: 'DELETE' });

function showLogin(msg) {
  sessionStorage.removeItem(TOKEN_KEY);
  $('app').classList.add('hidden'); $('login').classList.remove('hidden');
  $('loginError').textContent = msg || '';
}
function showApp() { $('login').classList.add('hidden'); $('app').classList.remove('hidden'); }

$('loginForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  const t = str('tokenInput'); if (!t) return;
  sessionStorage.setItem(TOKEN_KEY, t);
  try { await get('/stats'); showApp(); loadSection((location.hash || '').replace(/^#/, '') || 'overview'); toast('Signed in'); }
  catch (err) { showLogin('Invalid admin token.'); }
});
$('logoutBtn').addEventListener('click', () => { showLogin(''); $('tokenInput').value = ''; });

/* The left nav is a drawer below 1040px: open with the Menu button, close on a section, the backdrop or Escape. */
function navSet(open) {
  document.body.classList.toggle('nav-open', !!open);
  const t = $('navToggle'); if (t) t.setAttribute('aria-expanded', open ? 'true' : 'false');
}
if ($('navToggle')) $('navToggle').addEventListener('click', () => navSet(!document.body.classList.contains('nav-open')));
if ($('navBackdrop')) $('navBackdrop').addEventListener('click', () => navSet(false));
document.addEventListener('keydown', (e) => { if (e.key === 'Escape') navSet(false); });
window.addEventListener('resize', () => { if (window.innerWidth > 1040) navSet(false); });

/* navigation + screen registry */
// A screen is a pair of files: screens/NNN-id.html and js/NNN-id.js. Its script
// registers itself here, and the shell builds the nav entry from that
// registration, so adding a screen never edits this file or another screen's.
const HD = window.HD = { screens: {}, order: [] };
let hdPending = null; // a section asked for before its script has registered
function hdNavLabel(screen) {
  if (screen.title) return screen.title;
  if (screen.label) return screen.label;
  return String(screen.id).replace(/[-_]/g, ' ').replace(/\b[a-z]/g, (c) => c.toUpperCase());
}
function hdSyncNav() {
  // Nav order: a screen may claim a slot with nav: N (the twenty screens that
  // came out of the single-file dashboard do, to keep the order they shipped
  // in); anything else follows in registration order after them.
  const items = HD.order.map((id, i) => ({ id, i, at: Number.isFinite(HD.screens[id].nav) ? HD.screens[id].nav : 1000 + i }));
  items.sort((a, b) => (a.at - b.at) || (a.i - b.i));
  const nav = $('nav'); if (!nav) return;
  nav.textContent = '';
  items.forEach((it) => {
    const b = document.createElement('button');
    b.dataset.section = it.id;
    b.textContent = hdNavLabel(HD.screens[it.id]);
    nav.appendChild(b);
  });
}
// One source of truth for the nav: a screen that still appends its own nav button
// (the streams written against the old static nav do) does not get a duplicate,
// because every sync rebuilds the list from the registrations and drops the rest.
HD.syncNav = hdSyncNav;
// A screen that cannot register must not take the dashboard with it: the failure
// is recorded, named, and the rest of the screens still load and still get a nav.
HD.failures = [];
HD.fail = function (id, message) {
  HD.failures.push({ id: String(id || 'unknown'), message: String(message || 'failed') });
  console.error('[admin] screen ' + id + ' failed: ' + message);
  if (HD.onFail) HD.onFail();
};
HD.register = function (screen) {
  if (!screen || !screen.id) { HD.fail((screen && screen.id) || 'unnamed', 'HD.register needs an id'); return; }
  if (HD.screens[screen.id]) { HD.fail(screen.id, 'duplicate screen id - the first registration is kept'); return; }
  HD.screens[screen.id] = screen;
  HD.order.push(screen.id);
  hdSyncNav();
  if (hdPending === screen.id) { hdPending = null; loadSection(screen.id); }
};
// Kept under its original name: js/990-brand.js wraps window.loadSection.
function loadSection(name) {
  document.querySelectorAll('#nav button').forEach((b) => b.classList.toggle('active', b.dataset.section === name));
  HD.order.forEach((s) => { const el = $('sec-' + s); if (el) el.classList.toggle('hidden', s !== name); });
  const screen = HD.screens[name];
  if (!screen) { hdPending = name; return; }
  if (!screen.load) return;
  const p = screen.load();
  if (p && typeof p.catch === 'function') p.catch((e) => { if (e.message !== 'Unauthorized') toast(e.message, true); });
}
$('nav').addEventListener('click', (e) => { const b = e.target.closest('button[data-section]'); if (b) { navSet(false); loadSection(b.dataset.section); } });

/* A reload used to drop a signed-in operator back to the login screen even
   though the token was still in sessionStorage, and no screen could be linked
   to. Both are the same two lines: with a token already there, sign in silently
   and open the screen named in the hash, or Overview. A bad token is answered by
   api()'s 401 path, which puts the login screen back. */
(async () => {
  if (!token()) return;
  // Wait for the shell to finish loading its screens, so the nav exists and the
  // brand script has wrapped loadSection: opening the screen through its nav
  // button is what also sets the page title.
  for (let i = 0; i < 200 && !window.__ADMIN_READY__; i++) await new Promise((r) => setTimeout(r, 50));
  try {
    await get('/stats');
    showApp();
    const want = (location.hash || '').replace(/^#/, '') || 'overview';
    const btn = document.querySelector('#nav button[data-section="' + want + '"]');
    if (btn) btn.click(); else loadSection(want);
  } catch (e) { /* showLogin already ran inside api() */ }
})();
