'use strict';
/**
 * Admin shell loader.
 *
 * index.html is a shell: login, frame, nav, and an empty <div id="screens">.
 * This file asks the server which screen fragments and scripts exist, injects
 * the fragments in filename order, then loads the scripts in the same order.
 *
 * The order is what preserves the old behaviour: every screen's top-level
 * wiring runs after ALL markup exists, exactly as it did when the whole
 * dashboard was one file. Scripts are appended with async=false and awaited
 * one by one, so they execute in the order the server listed them.
 *
 * Adding a screen: drop screens/NNN-name.html and js/NNN-name.js in place, and
 * have the script call HD.register({id, title, nav, load}). No edit to this
 * file, to index.html, or to another screen's files.
 */
(function bootAdmin() {
  const base = '/admin/';
  function fail(msg) {
    const d = document.createElement('div');
    d.style.cssText = 'position:fixed;inset:0;z-index:99999;display:flex;align-items:center;justify-content:center;background:#12121a;color:#ff6b6b;font:14px/1.6 system-ui,sans-serif;padding:24px;text-align:center;white-space:pre-wrap';
    d.textContent = 'Admin failed to load: ' + msg;
    document.body.appendChild(d);
  }
  // One bad screen must not be a dead dashboard: a script that throws, or that
  // fails to load, is recorded by name and skipped, and the rest still load.
  let loadingSrc = null;
  function noteFailure(src, message) {
    (window.HD && window.HD.fail ? window.HD.fail : function (id, m) { console.error('[admin] ' + id + ' failed: ' + m); })(src, message);
  }
  window.addEventListener('error', (ev) => {
    // A runtime error thrown by the top-level code of the script being loaded.
    // Attribution is exact because the scripts are loaded one at a time.
    if (!loadingSrc) return;
    noteFailure(loadingSrc, (ev && ev.error && ev.error.message) || (ev && ev.message) || 'threw while loading');
    loadingSrc = null;
  });
  function loadScript(src) {
    return new Promise((resolve) => {
      const el = document.createElement('script');
      el.src = base + src;
      el.async = false; // dynamically inserted scripts are async by default; keep the order
      loadingSrc = src;
      el.onload = () => { loadingSrc = null; resolve(); };
      el.onerror = () => { noteFailure(src, 'the file did not load'); loadingSrc = null; resolve(); };
      document.body.appendChild(el);
    });
  }
  // The failure is shown, not swallowed: a named, persistent line in the shell.
  function showIssues(list) {
    if (!list.length) return;
    const names = list.map((f) => f.id + ' (' + f.message + ')');
    let box = document.getElementById('adminLoadIssues');
    if (!box) {
      box = document.createElement('div');
      box.id = 'adminLoadIssues';
      box.setAttribute('role', 'alert');
      box.style.cssText = 'position:fixed;left:12px;bottom:12px;z-index:9999;max-width:min(60ch,calc(100vw - 24px));'
        + 'background:#3a1013;border:1px solid #ff5468;color:#ffd9dd;border-radius:10px;padding:10px 14px;'
        + 'font:13px/1.45 system-ui,-apple-system,sans-serif;box-shadow:0 10px 30px rgba(0,0,0,.5)';
      document.body.appendChild(box);
    }
    box.textContent = (list.length === 1 ? '1 screen failed to load: ' : list.length + ' screens failed to load: ') + names.join('; ')
      + '. The rest of the dashboard is working.';
  }
  // The login form exists in the shell before any script has run. Until 000-core.js
  // attaches the real handler, a submit would be a native form GET that reloads the
  // page and drops what was typed. Hold it here, and run it once the scripts are in,
  // so an early click is answered instead of swallowed.
  const loginForm = document.getElementById('loginForm');
  let coreUp = false, pendingSubmit = false;
  if (loginForm) loginForm.addEventListener('submit', (e) => {
    if (coreUp) return;
    e.preventDefault();
    pendingSubmit = true;
  });

  (async () => {
    const res = await fetch(base + '_screens.json', { cache: 'no-store' });
    if (!res.ok) throw new Error('screen manifest HTTP ' + res.status);
    const manifest = await res.json();
    for (const href of manifest.styles || []) {
      const link = document.createElement('link');
      link.rel = 'stylesheet';
      link.href = base + href;
      document.head.appendChild(link);
    }
    const host = document.getElementById('screens');
    for (const fragment of manifest.fragments || []) {
      try {
        const r = await fetch(base + fragment, { cache: 'no-store' });
        if (!r.ok) throw new Error('HTTP ' + r.status);
        host.insertAdjacentHTML('beforeend', await r.text());
      } catch (e) { noteFailure(fragment, 'the fragment did not load (' + ((e && e.message) || e) + ')'); }
    }
    for (const src of manifest.scripts || []) await loadScript(src);
    // A screen written against the old static nav may have appended its own nav
    // button; the registry is the single source, so settle the nav one last time.
    if (window.HD && window.HD.syncNav) window.HD.syncNav();
    showIssues((window.HD && window.HD.failures) || []);
    if (window.HD) window.HD.onFail = () => showIssues(window.HD.failures);
    coreUp = true;
    if (pendingSubmit && loginForm) loginForm.requestSubmit();
    window.__ADMIN_READY__ = true;
  })().catch((e) => fail((e && e.message) || String(e)));
})();
