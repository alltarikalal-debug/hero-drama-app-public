'use strict';
/* ---------- Live preview dock ---------- */
const PV_URL = '/admin/preview/index.html';
const PV_KEY = 'pv_collapsed';
let pvDirty = true, pvBooted = false;

function pvCollapsed() { const d = $('pvDock'); return d && d.classList.contains('collapsed'); }
function pvSetStatus(text, stale) {
  const st = $('pvStatus'), dot = $('pvDot');
  if (st) st.textContent = text;
  if (dot) dot.classList.toggle('stale', !!stale);
  // The footer is sized by this text, and a longer line makes it taller. Re-measure after the frame so the phone is scaled to the room that is actually left.
  if (window.requestAnimationFrame) requestAnimationFrame(() => pvSize()); else pvSize();
}
function pvSize() {
  const sel = $('pvDevice'), f = $('pvFrame'), ph = $('pvPhone');
  if (!f || !ph) return;
  if (pvCollapsed()) return;
  const [w, h] = (sel ? sel.value : '390x844').split('x').map(Number);
  f.style.width = w + 'px'; f.style.height = h + 'px';
  // The stage takes the room left over once the footer and its label have taken theirs, so measure that instead of guessing how tall the footer will be. A negative bottom margin only guessed at the painted edge of the scaled phone, and a guess that came up short put the footer underneath it.
  const stage = ph.parentElement;
  const avail = Math.max(240, stage && stage.clientHeight ? stage.clientHeight : window.innerHeight - 200);
  const scale = Math.min(1, avail / (h + 20));
  ph.style.transform = 'scale(' + scale.toFixed(3) + ')';
  ph.style.marginBottom = '';
  ph.style.marginLeft = (-(w + 20) * (1 - scale) / 2).toFixed(0) + 'px';
  ph.style.marginRight = (-(w + 20) * (1 - scale) / 2).toFixed(0) + 'px';
}
// The stage's height comes from the layout, not from pvSize, so watch it: when the footer's text or the dock's size changes the room, rescale to it instead of waiting for the next resize.
if (window.ResizeObserver) {
  const pvStageEl = document.querySelector('#pvDock .pv-stage');
  if (pvStageEl) new ResizeObserver(() => {
    const h = pvStageEl.clientHeight;
    if (h === window.__pvStageH) return;
    window.__pvStageH = h;
    pvSize();
  }).observe(pvStageEl);
}
async function pvBuildInfo() {
  // The build writes BUILD_INFO.json next to the web app. No file, no build: a directory that exists without it is a stale copy, not a preview.
  try {
    const r = await fetch('/admin/preview/BUILD_INFO.json', { cache: 'no-store' });
    if (!r.ok) return { ok: false, why: 'BUILD_INFO.json missing (HTTP ' + r.status + ')' };
    const j = await r.json();
    if (!j || !j.commit || !j.builtAt) return { ok: false, why: 'BUILD_INFO.json is incomplete (needs commit and builtAt)' };
    return { ok: true, info: j };
  } catch (e) { return { ok: false, why: 'no answer from the preview build' }; }
}
function pvBuildLabel(j) {
  const sha = String(j.commit).slice(0, 8);
  let when = '';
  try { when = new Date(j.builtAt).toLocaleString([], { month: 'short', day: 'numeric', hour: '2-digit', minute: '2-digit' }); } catch (e) { when = String(j.builtAt); }
  return 'showing build ' + sha + (j.mode ? ' (' + j.mode + ')' : '') + ' from ' + when + (j.appVersion ? ' · app ' + j.appVersion : '');
}
function pvNoBuild(detail) {
  // What the operator reads is the sentence; the filename and status code live on the footer's title and in the console.
  const f = $('pvFrame'); if (f) f.removeAttribute('src');
  const empty = $('pvEmpty'); if (empty) empty.hidden = false;
  const st = $('pvStatus'); if (st) st.title = detail;
  console.debug('[preview] no build to show yet - ' + detail);
  pvSetStatus('no build to show yet', true);
}
async function pvLoad(reason) {
  const f = $('pvFrame'); if (!f) return;
  pvSize();
  pvSetStatus(reason || 'loading the app…', false);
  const b = await pvBuildInfo();
  if (!b.ok) { pvNoBuild(b.why); return; }
  // A frame fires onload for an error page too, so the build has to answer before the status may claim it is showing.
  let code = 0;
  try { const r = await fetch(PV_URL, { method: 'HEAD', cache: 'no-store' }); code = r.status; if (!r.ok) { pvNoBuild('the app page answers HTTP ' + code); return; } }
  catch (e) { pvNoBuild('the app page did not answer'); return; }
  const empty = $('pvEmpty'); if (empty) empty.hidden = true;
  const st0 = $('pvStatus'); if (st0) st0.removeAttribute('title');
  f.src = PV_URL + '?t=' + Date.now();
  pvDirty = false; pvBooted = true;
  f.onload = () => { pvSetStatus(pvBuildLabel(b.info), false); pvSize(); };
}
function pvMarkDirty() {
  pvDirty = true;
  const auto = $('pvAuto');
  if (auto && auto.checked && !pvCollapsed()) {
    clearTimeout(window.__pvTimer);
    window.__pvTimer = setTimeout(() => pvLoad('reloading after save…'), 450);
  } else {
    pvSetStatus('a save changed data - reload to see it', true);
  }
}
function pvSetCollapsed(v, explicit) {
  const d = $('pvDock'); if (!d) return;
  d.classList.toggle('collapsed', !!v);
  document.body.classList.toggle('pv-open', !v);
  if (explicit) window.__pvUserSet = true;
  try { localStorage.setItem(PV_KEY, v ? '1' : '0'); } catch (_) {}
  if (!v) { pvSize(); const shell = $('app'); if (shell && !shell.classList.contains('hidden') && (!pvBooted || pvDirty)) pvLoad('loading the app…'); }
}
if ($('pvCollapse')) $('pvCollapse').addEventListener('click', () => pvSetCollapsed(true, true));
if ($('pvRail')) $('pvRail').addEventListener('click', () => pvSetCollapsed(false, true));
if ($('pvFab')) $('pvFab').addEventListener('click', () => pvSetCollapsed(false, true));
if ($('pvReload')) $('pvReload').addEventListener('click', () => pvLoad('reloading…'));
if ($('pvDevice')) $('pvDevice').addEventListener('change', () => { pvSize(); pvLoad(); });
window.addEventListener('resize', () => {
  if (!pvCollapsed()) pvSize();
  // Crossing into the drawer width with no room beside a table: fold it away
  // unless he has opened it himself in this session.
  if (window.innerWidth <= 1040 && !pvCollapsed() && !window.__pvUserSet) pvSetCollapsed(true);
});

/* Start the app only once the admin shell is actually on screen. */
(function pvWatchShell() {
  const app = $('app'); if (!app) return;
  let saved = null; try { saved = localStorage.getItem(PV_KEY); } catch (_) {}
  const narrow = window.innerWidth <= 1040;
  pvSetCollapsed(saved === '1' || (saved === null && narrow));
  const boot = () => { if (!app.classList.contains('hidden') && !pvCollapsed() && !pvBooted) pvLoad('loading the app…'); };
  new MutationObserver(boot).observe(app, { attributes: true, attributeFilter: ['class'] });
  if (!app.classList.contains('hidden')) setTimeout(boot, 300);
})();

/* A successful admin write marks the preview stale - no existing screen is touched. */
(function pvHookWrites() {
  const orig = window.fetch;
  window.fetch = function (input, init) {
    const pr = orig.apply(this, arguments);
    try {
      const url = typeof input === 'string' ? input : (input && input.url) || '';
      const method = String((init && init.method) || (input && input.method) || 'GET').toUpperCase();
      if (method !== 'GET' && url.indexOf('/api/v1/admin/') !== -1) {
        pr.then((r) => { if (r && r.ok) pvMarkDirty(); }).catch(() => {});
      }
    } catch (_) {}
    return pr;
  };
})();
