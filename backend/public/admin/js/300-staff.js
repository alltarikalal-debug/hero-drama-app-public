/* ---------- WS1: staff sign-in, roles and the audit trail ---------- */
/*
 * Two jobs in one file:
 *
 *   1. Sign-in. The shell still carries the old "paste the shared admin token"
 *      form; this replaces it with a real staff sign-in (password, then the
 *      6-digit authenticator code, or a recovery code). A staff member with no
 *      authenticator yet enrols on their first sign-in and gets ten recovery
 *      codes once.
 *
 *   2. The Staff screen: who can open the dashboard, what role they have,
 *      whether 2FA is on, and the audit trail of what was done.
 *
 * The session token lives in sessionStorage under the same key the rest of the
 * dashboard already sends as X-Admin-Token, so every existing screen works on
 * a staff session without touching a single one of them.
 */
(function staffModule() {
  const TOKEN_KEY = 'heroDramaAdminToken';
  let me = null;      // { id, name, email, role } of the signed-in person
  let ticket = null;  // pending 2FA ticket for this sign-in
  let pendingToken = null;

  function raw(path, body, token) {
    const headers = { 'Content-Type': 'application/json' };
    if (token) headers['X-Admin-Token'] = token;
    return fetch('/api/v1/admin' + path, {
      method: body === undefined ? 'GET' : 'POST',
      headers,
      body: body === undefined ? undefined : JSON.stringify(body),
    }).then(async (res) => {
      let json = null;
      try { json = await res.json(); } catch (e) { /* empty body */ }
      return { status: res.status, data: (json && json.data) || null, error: (json && json.error) || null };
    });
  }

  /* ---------------- nav ----------------
   * The shell builds #nav from the registrations at the bottom of this file, so
   * there is nothing to append here: the label and the slot come from the
   * registration. (Written against the old static nav this file appended its own
   * button; the shell now drops anything that is not a registration.)
   */

  /* ---------------- sign-in overlay ---------------- */
  function overlay() {
    const host = document.getElementById('login');
    if (!host) return null;
    let box = document.getElementById('staffLoginBox');
    if (box) return box;
    const shellBox = host.querySelector('.box');
    if (shellBox) shellBox.style.display = 'none';
    box = document.createElement('div');
    box.className = 'box';
    box.id = 'staffLoginBox';
    box.style.display = 'none';
    box.innerHTML = `
      <img class="logo" src="/admin/logo.png" alt="HERO DRAMA logo">
      <h1>HERO DRAMA</h1>
      <p id="staffLoginSub">Staff sign-in</p>
      <form id="staffLoginForm" style="text-align:left;display:grid;gap:12px">
        <div id="staffCredFields">
          <div><label for="staffEmail">Email</label><input id="staffEmail" type="email" autocomplete="username" placeholder="you@example.com"></div>
          <div><label for="staffPassword">Password</label><input id="staffPassword" type="password" autocomplete="current-password"></div>
        </div>
        <div id="staffTotpFields" style="display:none">
          <div id="staffEnroll" class="note hidden" style="text-align:left"></div>
          <div><label for="staffCode">6-digit code, or a recovery code</label><input id="staffCode" inputmode="numeric" autocomplete="one-time-code" placeholder="123456"></div>
        </div>
        <div id="staffLoginError" class="small" style="color:var(--danger)"></div>
        <button class="btn" type="submit" id="staffLoginSubmit">Sign in</button>
        <div class="small muted"><a href="#" id="staffUseLegacy">Use the shared admin token instead</a></div>
      </form>
      <div id="staffRecovery" class="note hidden" style="text-align:left;margin-top:12px"></div>`;
    host.appendChild(box);
    box.querySelector('#staffLoginForm').addEventListener('submit', onSubmit);
    box.querySelector('#staffUseLegacy').addEventListener('click', (e) => {
      e.preventDefault();
      box.style.display = 'none';
      if (shellBox) shellBox.style.display = '';
    });
    return box;
  }

  function showOverlay(message) {
    const box = overlay();
    if (!box) return;
    box.style.display = '';
    const app = document.getElementById('app');
    if (app) app.classList.add('hidden');
    document.getElementById('login').classList.remove('hidden');
    if (message) document.getElementById('staffLoginError').textContent = message;
    const email = document.getElementById('staffEmail');
    if (email && !email.value) email.focus();
  }

  function hideOverlay() {
    const box = document.getElementById('staffLoginBox');
    if (box) box.style.display = 'none';
    const shellBox = document.querySelector('#login .box:not(#staffLoginBox)');
    if (shellBox) shellBox.style.display = 'none';
  }

  function setStep(step) {
    document.getElementById('staffCredFields').style.display = step === 'credentials' ? '' : 'none';
    document.getElementById('staffTotpFields').style.display = step === 'code' ? '' : 'none';
    document.getElementById('staffLoginSub').textContent = step === 'code' ? 'Two-factor code' : 'Staff sign-in';
    document.getElementById('staffLoginSubmit').textContent = step === 'code' ? 'Verify' : 'Sign in';
    if (step === 'code') {
      const code = document.getElementById('staffCode');
      if (code) { code.value = ''; code.focus(); }
    }
  }

  function showEnrollment(enrollment) {
    const box = document.getElementById('staffEnroll');
    if (!box) return;
    box.classList.remove('hidden');
    box.innerHTML = `<strong>First sign-in: set up your authenticator</strong>
      <div class="small" style="margin:8px 0">Add this key to Google Authenticator, 1Password or Authy, then type the 6-digit code it shows.</div>
      <div class="small" style="margin-bottom:6px">Key: <code>${esc(enrollment.secret)}</code></div>
      <div class="small" style="word-break:break-all">or open: <a href="${esc(enrollment.otpauthUrl)}">${esc(enrollment.otpauthUrl)}</a></div>`;
  }

  async function onSubmit(e) {
    e.preventDefault();
    const errBox = document.getElementById('staffLoginError');
    errBox.textContent = '';
    if (!ticket) {
      const email = document.getElementById('staffEmail').value.trim();
      const password = document.getElementById('staffPassword').value;
      if (!email || !password) { errBox.textContent = 'Email and password are required.'; return; }
      const r = await raw('/auth/login', { email, password });
      if (r.status !== 200 || !r.data) {
        errBox.textContent = (r.error && r.error.message) || 'Sign-in failed.';
        return;
      }
      ticket = r.data.ticket;
      if (r.data.enrollment) showEnrollment(r.data.enrollment);
      setStep('code');
      return;
    }
    const code = document.getElementById('staffCode').value.trim();
    if (!code) { errBox.textContent = 'Enter the code from your authenticator.'; return; }
    const r = await raw('/auth/verify-2fa', { ticket, code });
    if (r.status !== 200 || !r.data) {
      errBox.textContent = (r.error && r.error.message) || 'That code was not accepted.';
      if (r.error && r.error.code === 'TICKET_INVALID') { ticket = null; setStep('credentials'); }
      return;
    }
    ticket = null;
    pendingToken = r.data.session.token;
    me = r.data.staff;
    if (r.data.recoveryCodes && r.data.recoveryCodes.length) {
      const box = document.getElementById('staffRecovery');
      box.classList.remove('hidden');
      box.innerHTML = `<strong>Save these recovery codes now</strong>
        <div class="small" style="margin:6px 0">Each one signs you in once if you lose your phone. They are shown only this once.</div>
        <div class="small" style="font-family:monospace;line-height:1.9">${r.data.recoveryCodes.map((c) => esc(c)).join('<br>')}</div>
        <button class="btn secondary small" id="staffRecoveryDone" style="margin-top:10px">I have saved them</button>`;
      document.getElementById('staffRecoveryDone').addEventListener('click', finishSignIn);
      return;
    }
    finishSignIn();
  }

  function finishSignIn() {
    sessionStorage.setItem(TOKEN_KEY, pendingToken || '');
    document.getElementById('staffPassword').value = '';
    document.getElementById('staffCode').value = '';
    document.getElementById('staffRecovery').classList.add('hidden');
    hideOverlay();
    if (typeof window.showApp === 'function') window.showApp();
    loadSection('overview');
    toast('Signed in as ' + (me ? me.email : 'staff'));
  }

  /* ---------------- staff screen ---------------- */
  /** 2026-12-17T12:30:24.409Z -> 2026-12-17 12:30 (local), so the column reads. */
  function when(iso) {
    if (!iso) return '—';
    const d = new Date(iso);
    if (Number.isNaN(d.getTime())) return String(iso);
    const p = (n) => String(n).padStart(2, '0');
    return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())} ${p(d.getHours())}:${p(d.getMinutes())}`;
  }

  function roleBadge(role) {
    const cls = role === 'owner' ? 'vip' : role === 'admin' ? 'free' : '';
    return `<span class="badge ${cls}">${esc(role)}</span>`;
  }

  function renderStaff(items) {
    const canManage = me && me.role === 'owner';
    const myId = me && me.id;
    document.getElementById('staffCount').textContent = `${items.length} account${items.length === 1 ? '' : 's'}`;
    document.getElementById('staffRows').innerHTML = items.map((s) => `<tr>
      <td><strong>${esc(s.name)}</strong>${s.id === myId ? ' <span class="muted small">(you)</span>' : ''}</td>
      <td>${esc(s.email)}</td>
      <td>${canManage && s.id !== myId
        ? `<select data-role="${esc(s.id)}" style="width:auto">${['owner', 'admin', 'editor'].map((r) => `<option value="${r}"${r === s.role ? ' selected' : ''}>${r}</option>`).join('')}</select>`
        : roleBadge(s.role)}</td>
      <td>${s.totpEnabled ? '<span class="chip ok">on</span>' : '<span class="chip warn">not set</span>'}</td>
      <td class="small muted">${s.lastLoginAt ? esc(when(s.lastLoginAt)) : 'never'}</td>
      <td>${s.disabled ? '<span class="chip err">disabled</span>' : '<span class="chip ok">active</span>'}</td>
      <td>${canManage && s.id !== myId ? `<div class="row">
        <button class="btn secondary small" data-toggle="${esc(s.id)}" data-disabled="${s.disabled ? '1' : '0'}">${s.disabled ? 'Enable' : 'Disable'}</button>
        <button class="btn danger small" data-del="${esc(s.id)}">Delete</button></div>` : '<span class="muted small">—</span>'}</td>
    </tr>`).join('') || '<tr><td colspan="7" class="muted">No staff accounts yet.</td></tr>';
  }

  /* Data loading.
   *
   * These call the API through raw() instead of the shell's api() on purpose.
   * The shell turns any non-2xx into a thrown error, and a screen load that
   * throws becomes a red toast on whatever screen the person happens to be on.
   * A 403 here is the normal state for an editor, not a failure, so it is
   * rendered inside this screen as a plain sentence and the load resolves.
   */
  function staffNote(html, isError) {
    const box = document.getElementById('staffPermNote');
    if (!box) return;
    if (!html) { box.classList.add('hidden'); box.innerHTML = ''; return; }
    box.classList.remove('hidden');
    box.innerHTML = html;
    box.style.borderColor = isError ? 'var(--danger)' : '';
  }

  async function staffCall(path) {
    const r = await raw(path, undefined, sessionStorage.getItem(TOKEN_KEY) || '');
    if (r.status === 401) { showOverlay('Your session ended. Sign in again.'); return { stop: true }; }
    return r;
  }

  async function loadStaffList() {
    const r = await staffCall('/staff');
    if (r.stop) return;
    if (r.status === 403) {
      staffNote(`<strong>Only an owner can manage staff.</strong>
        <div class="small" style="margin-top:6px">You are signed in as <strong>${esc((me && me.role) || 'staff')}</strong>. Everything else in the dashboard works as normal; ask an owner if you need a different role.</div>`);
      document.getElementById('staffRows').innerHTML = '<tr><td colspan="7" class="muted">Not available for your role.</td></tr>';
      return;
    }
    if (r.status !== 200 || !r.data) {
      staffNote(esc((r.error && r.error.message) || 'Could not load the staff list.'), true);
      document.getElementById('staffRows').innerHTML = '<tr><td colspan="7" class="muted">Nothing to show.</td></tr>';
      return;
    }
    staffNote(null);
    renderStaff(r.data.items || []);
  }

  async function loadStaffAudit() {
    const r = await staffCall('/staff/audit?limit=100');
    if (r.stop) return;
    if (r.status === 403) {
      document.getElementById('staffAuditRows').innerHTML = '<tr><td colspan="5" class="muted">An owner or an admin can read the audit trail. Your role does not include it.</td></tr>';
      return;
    }
    if (r.status !== 200 || !r.data) {
      document.getElementById('staffAuditRows').innerHTML = `<tr><td colspan="5" class="muted">${esc((r.error && r.error.message) || 'Could not load the audit trail.')}</td></tr>`;
      return;
    }
    document.getElementById('staffAuditRows').innerHTML = (r.data.items || []).map((a) => `<tr>
        <td class="small muted">${esc(when(a.createdAt))}</td>
        <td class="small">${esc(a.actorLabel || (a.staffId ? a.staffId : 'shared admin token'))}</td>
        <td class="small"><code>${esc(a.action)}</code></td>
        <td class="small muted">${esc(a.targetId || '')}</td>
        <td class="small">${a.result === 'denied' ? '<span class="chip err">denied</span>' : '<span class="chip ok">ok</span>'}</td>
      </tr>`).join('') || '<tr><td colspan="5" class="muted">Nothing recorded yet.</td></tr>';
  }

  async function loadStaffScreen() {
    // Boot costs a registration; the fetch happens here, when the screen opens.
    document.getElementById('staffCreateCard').style.display = me && me.role === 'owner' ? '' : 'none';
    const note = document.getElementById('staffLegacyNote');
    if (me && me.legacy) note.classList.remove('hidden'); else note.classList.add('hidden');
    await Promise.all([loadStaffList(), loadStaffAudit()]);
  }

  document.getElementById('staffReload').addEventListener('click', () => {
    loadStaffScreen().catch((e) => { if (e.message !== 'Unauthorized') toast(e.message, true); });
  });

  document.getElementById('staffRows').addEventListener('change', async (e) => {
    const sel = e.target.closest('select[data-role]');
    if (!sel) return;
    try {
      await patch('/staff/' + encodeURIComponent(sel.dataset.role), { role: sel.value });
      toast('Role updated');
      loadStaffScreen();
    } catch (err) { toast(err.message, true); loadStaffScreen(); }
  });

  document.getElementById('staffRows').addEventListener('click', async (e) => {
    const toggleBtn = e.target.closest('button[data-toggle]');
    const delBtn = e.target.closest('button[data-del]');
    if (toggleBtn) {
      const disable = toggleBtn.dataset.disabled !== '1';
      try {
        await patch('/staff/' + encodeURIComponent(toggleBtn.dataset.toggle), { disabled: disable });
        toast(disable ? 'Account disabled' : 'Account enabled');
        loadStaffScreen();
      } catch (err) { toast(err.message, true); }
    }
    if (delBtn) {
      if (!confirm('Delete this staff account? Their sessions end immediately; the audit trail keeps their name.')) return;
      try {
        await del('/staff/' + encodeURIComponent(delBtn.dataset.del));
        toast('Staff account deleted');
        loadStaffScreen();
      } catch (err) { toast(err.message, true); }
    }
  });

  document.getElementById('staffCreateBtn').addEventListener('click', async () => {
    const name = document.getElementById('staffNewName').value.trim();
    const email = document.getElementById('staffNewEmail').value.trim();
    const role = document.getElementById('staffNewRole').value;
    const password = document.getElementById('staffNewPassword').value;
    const out = document.getElementById('staffCreateResult');
    out.classList.add('hidden');
    if (!name || !email) { toast('Name and email are required', true); return; }
    try {
      const body = { name, email, role };
      if (password) body.password = password;
      const r = await post('/staff', body);
      document.getElementById('staffNewName').value = '';
      document.getElementById('staffNewEmail').value = '';
      document.getElementById('staffNewPassword').value = '';
      out.classList.remove('hidden');
      out.innerHTML = r.temporaryPassword
        ? `<strong>${esc(r.staff.name)} created.</strong><div class="small" style="margin:6px 0">Give them this one-time password; it is shown once:</div><div style="font-family:monospace;font-size:15px">${esc(r.temporaryPassword)}</div><div class="small" style="margin-top:6px">They enrol an authenticator on their first sign-in.</div>`
        : `<strong>${esc(r.staff.name)} created.</strong><div class="small" style="margin-top:6px">They sign in with the password you set and enrol an authenticator on their first sign-in.</div>`;
      loadStaffScreen();
    } catch (err) { toast(err.message, true); }
  });

  /* ---------------- boot ---------------- */
  (async function boot() {
    overlay();
    const token = sessionStorage.getItem(TOKEN_KEY) || '';
    if (token) {
      const r = await raw('/auth/me', undefined, token);
      if (r.status === 200 && r.data && r.data.staff && r.data.staff.id) {
        me = r.data.staff;
        window.__STAFF__ = me;
        hideOverlay();
        if (typeof window.showApp === 'function') window.showApp();
        return;
      }
      if (r.status === 200 && r.data && r.data.legacy) {
        // The shared token still opens the dashboard during the transition;
        // the Staff screen says so instead of pretending a person is behind it.
        me = { id: null, name: 'Shared admin token', email: null, role: 'legacy', legacy: true };
        window.__STAFF__ = me;
        hideOverlay();
        if (typeof window.showApp === 'function') window.showApp();
        return;
      }
      sessionStorage.removeItem(TOKEN_KEY);
    }
    setStep('credentials');
    showOverlay('');
  })();

  // The shell builds the nav from this registration: title is the label the owner
  // sees, nav 20 puts it after the twenty screens that shipped in the single-file
  // dashboard, and loadSection toggles #sec-staff from the registry.
  if (window.HD && typeof window.HD.register === 'function') {
    window.HD.register({ id: 'staff', title: 'Staff & Access', nav: 20, load: loadStaffScreen });
  }
})();
