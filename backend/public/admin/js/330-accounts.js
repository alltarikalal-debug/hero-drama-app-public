/* ---------- Accounts & Email (WS4) ----------
 *
 * Reads the accounts this stream owns: who signs in with what, whether the
 * email is verified, what the last mails did. Two actions only - mark an email
 * verified (a support action, recorded on the row) and send a password reset.
 * There is deliberately no delete and no password display here: account
 * deletion belongs to the support stream, and a stored password is never
 * readable by anyone, including an admin.
 */
const acctState = { items: [], cursor: null, total: 0 };

/* The shell loads every screen's script whether or not its fragment arrived.
 * Wiring a listener straight onto a missing element throws at top level, which
 * takes the rest of this file with it and leaves the shell reporting a broken
 * script instead of a missing screen. `on` skips a missing element instead, and
 * the registration at the bottom of this file does not happen at all when the
 * fragment is absent. */
const on = (id, event, handler) => {
  const el = document.getElementById(id);
  if (el) el.addEventListener(event, handler);
  return el;
};

/** ISO timestamps are stored in UTC; show them short and local, not raw. */
function when(iso) {
  if (!iso) return '';
  const d = new Date(iso);
  if (isNaN(d.getTime())) return String(iso);
  const p = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())} ${p(d.getHours())}:${p(d.getMinutes())}`;
}

async function loadAccounts(reset = true) {
  if (reset) acctState.items = [];
  const q = ($('acctSearch').value || '').trim();
  const filter = $('acctFilter').value || 'all';
  const qs = new URLSearchParams({ filter, limit: '50' });
  if (q) qs.set('q', q);
  if (!reset && acctState.cursor) qs.set('cursor', acctState.cursor);
  const r = await get('/accounts?' + qs.toString());
  acctState.items = reset ? r.items : acctState.items.concat(r.items);
  acctState.cursor = r.cursor;
  acctState.total = r.total;
  renderAccounts();
}

function providerBadges(p) {
  return (p || []).map((x) => `<span class="badge">${esc(x)}</span>`).join(' ') || '<span class="muted">—</span>';
}

function renderAccounts() {
  const rows = acctState.items;
  $('acctCount').textContent = `${rows.length} of ${acctState.total}`;
  $('acctRows').innerHTML = rows.map((u) => `<tr>
    <td><strong>${esc(u.name || u.email || '(guest)')}</strong><div class="muted small"><code>${esc(u.id)}</code></div></td>
    <td>${providerBadges(u.providers)}</td>
    <td>${u.email ? esc(u.email) : '<span class="muted">no email</span>'}
      ${u.email ? (u.emailVerified ? '<span class="badge vip">verified</span>' : '<span class="muted small">unverified</span>') : ''}</td>
    <td><strong>${esc(u.coinBalance)}</strong>${u.isGuest ? ' <span class="muted small">guest</span>' : ''}</td>
    <td class="muted small">${esc(when(u.createdAt))}</td>
    <td><button class="btn secondary small" data-acct="${esc(u.id)}">Open</button></td></tr>`).join('')
    || '<tr><td colspan="6" class="muted">No accounts match.</td></tr>';
  $('acctMore').style.display = acctState.cursor ? '' : 'none';
}

async function openAccount(id) {
  const d = await get('/accounts/' + encodeURIComponent(id));
  const a = d.account;
  $('acctDetailCard').classList.remove('hidden');
  $('acctDetailTitle').textContent = a.name || a.email || a.id;
  const stat = (label, value) => `<div class="stat"><div class="num" style="font-size:22px">${esc(value)}</div><div class="lbl">${esc(label)}</div></div>`;
  $('acctDetail').innerHTML = `
    <p style="margin-top:0" class="small muted">
      <code>${esc(a.id)}</code>${a.email ? ' · ' + esc(a.email) : ''} ·
      ${a.isGuest ? 'guest account' : 'registered'}${a.isPro ? ' · VIP' : ''}
    </p>
    <div class="grid">
      ${stat('Coins', a.coinBalance)}${stat('Level', a.level)}${stat('Unlocks', d.counts.unlocks)}
      ${stat('Favorites', d.counts.favorites)}${stat('History', d.counts.history)}${stat('Sessions', d.counts.sessions)}
    </div>
    <p class="small" style="margin-bottom:6px">Sign-in methods: ${providerBadges(a.providers)}</p>
    <p class="small muted">Email verified: ${a.emailVerifiedAt ? esc(when(a.emailVerifiedAt)) : 'no'} ·
      Reset link outstanding: ${a.resetTokenExpiry ? esc(when(a.resetTokenExpiry)) : 'no'} ·
      Platform: ${esc(a.platform || '—')} · App: ${esc(a.appVersion || '—')} · Locale: ${esc(a.locale || '—')}</p>
    <div class="row" style="margin:10px 0">
      <button class="btn secondary small" data-verify="${esc(a.id)}">Mark email verified</button>
      <button class="btn secondary small" data-reset="${esc(a.id)}">Send password reset</button>
    </div>
    <h4>Recent transactions</h4>
    ${(d.recentTransactions || []).map((t) => `<div class="row" style="padding:5px 0;border-bottom:1px solid var(--border)">
      <span class="spacer small">${esc(t.type)} · ${esc(when(t.createdAt))}</span>
      <strong style="color:${t.amount >= 0 ? 'var(--ok)' : 'var(--danger)'}">${t.amount >= 0 ? '+' : ''}${esc(t.amount)}</strong></div>`).join('') || '<p class="muted small">None.</p>'}
    <h4>Mail for this account</h4>
    ${(d.recentMail || []).map((m) => `<div class="row" style="padding:5px 0;border-bottom:1px solid var(--border)">
      <span class="spacer small">${esc(m.template)} · ${esc(m.locale)} · ${esc(when(m.createdAt))}</span>
      <span class="small ${m.status === 'failed' ? '' : 'muted'}">${esc(m.status)}${m.error ? ' — ' + esc(String(m.error).slice(0, 80)) : ''}</span></div>`).join('') || '<p class="muted small">None.</p>'}`;
  $('acctDetailCard').scrollIntoView({ behavior: 'smooth' });
}

async function loadMail() {
  const r = await get('/mail?limit=50');
  $('mailSummary').textContent = `${r.items.length} shown · ${r.failed} failed overall`;
  $('mailNote').textContent = r.configured
    ? 'Sending through the configured provider.'
    : 'No provider configured on this server (MAIL_API_URL / MAIL_FROM): messages are written to the server log only, and are recorded here with status dev_console or not_configured.';
  $('mailRows').innerHTML = (r.items || []).map((m) => `<tr>
    <td class="muted small">${esc(when(m.createdAt))}</td>
    <td>${esc(m.toEmail)}</td>
    <td>${esc(m.template)}</td>
    <td>${esc(m.locale)}</td>
    <td>${m.status === 'failed' ? '<span style="color:var(--danger)">failed</span>' : esc(m.status)}</td>
    <td class="muted small">${esc(m.error || m.providerMessageId || '')}</td></tr>`).join('')
    || '<tr><td colspan="6" class="muted">No mail yet.</td></tr>';
}

let acctSearchTimer = null;
on('acctSearch', 'input', () => {
  clearTimeout(acctSearchTimer);
  acctSearchTimer = setTimeout(() => loadAccounts().catch((e) => toast(e.message, true)), 350);
});
on('acctFilter', 'change', () => loadAccounts().catch((e) => toast(e.message, true)));
on('acctReload', 'click', () => loadAccounts().catch((e) => toast(e.message, true)));
on('acctMore', 'click', () => loadAccounts(false).catch((e) => toast(e.message, true)));
on('mailReload', 'click', () => loadMail().catch((e) => toast(e.message, true)));
on('acctRows', 'click', (e) => {
  const b = e.target.closest('[data-acct]');
  if (b) openAccount(b.dataset.acct).catch((err) => toast(err.message, true));
});
on('acctDetail', 'click', async (e) => {
  const v = e.target.closest('[data-verify]'); const r = e.target.closest('[data-reset]');
  try {
    if (v) { await post('/accounts/' + encodeURIComponent(v.dataset.verify) + '/verify-email', {}); toast('Email marked verified'); openAccount(v.dataset.verify); loadAccounts(); }
    if (r) { const out = await post('/accounts/' + encodeURIComponent(r.dataset.reset) + '/send-reset', {}); toast(out.sent ? 'Reset mail sent' : 'Reset created — mail status: ' + out.status); openAccount(r.dataset.reset); loadMail(); }
  } catch (err) { toast(err.message, true); }
});

async function loadAccountsScreen() {
  await loadAccounts();
  await loadMail();
}

// WS4: the shell builds the nav from the registrations, so the title and the
// slot are declared here rather than in index.html.
if (document.getElementById('sec-accounts')) {
  HD.register({ id: 'accounts', title: 'Accounts & Email', nav: 20, load: loadAccountsScreen });
} else if (window.HD && HD.fail) {
  // The fragment never arrived. The shell names the failed screen in its
  // "screens failed to load" indicator instead of the script throwing.
  HD.fail('accounts', 'its screen fragment did not load, so the screen is not registered');
}
