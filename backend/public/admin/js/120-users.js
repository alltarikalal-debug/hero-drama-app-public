'use strict';
/* ---------- Users ---------- */
async function loadUsers() {
  const q = ($('userSearch').value || '').trim();
  const r = await get('/users' + (q ? '?q=' + encodeURIComponent(q) : '')); cache.users = r.items || []; renderUsers();
}
function renderUsers() {
  const rows = cache.users;
  $('userRows').innerHTML = rows.map((u) => `<tr>
    <td><strong>${esc(u.name || u.email || '(guest)')}</strong><div class="muted small">${esc(u.email || '')} ${u.isGuest ? '· guest' : ''}</div><div class="muted small"><code>${esc(u.id)}</code></div></td>
    <td>${esc(u.platform || '—')}</td><td>${esc(u.appVersion || '—')}</td><td>${esc(u.locale || '—')}</td>
    <td><strong>${fmtNum(u.coinBalance)}</strong></td>
    <td>${u.isVip ? '<span class="badge vip">VIP</span>' : '<span class="muted">—</span>'}</td>
    <td><div class="row"><input type="number" value="50" style="width:90px" id="coins-${esc(u.id)}"><button class="btn small" data-coins="${esc(u.id)}">Grant</button></div></td>
    <td><div class="row"><button class="btn secondary small" data-vip="${esc(u.id)}" data-isvip="${u.isVip ? '1' : '0'}">${u.isVip ? 'Remove VIP' : 'Make VIP'}</button><button class="btn secondary small" data-summary="${esc(u.id)}">Summary</button><button class="btn danger small" data-del-user="${esc(u.id)}">Delete</button></div></td></tr>`).join('') || emptyState(8, 'No users found', 'No user matches this search. Widen it to see more.');
}
let userSearchTimer = null;
$('userSearch').addEventListener('input', () => { clearTimeout(userSearchTimer); userSearchTimer = setTimeout(() => loadUsers().catch((e) => toast(e.message, true)), 350); });
$('usersReload').addEventListener('click', () => loadUsers().catch((e) => toast(e.message, true)));
$('userRows').addEventListener('click', async (e) => {
  const c = e.target.closest('[data-coins]'), v = e.target.closest('[data-vip]'), sm = e.target.closest('[data-summary]'), du = e.target.closest('[data-del-user]');
  if (c) { const amt = parseInt(document.getElementById('coins-' + c.dataset.coins).value, 10); if (isNaN(amt)) { toast('Enter an amount', true); return; }
    try { const r = await post('/users/' + encodeURIComponent(c.dataset.coins) + '/coins', { amount: amt }); toast('Coins adjusted. New balance: ' + r.balance); loadUsers(); } catch (err) { toast(err.message, true); } }
  if (v) { const makeVip = v.dataset.isvip !== '1';
    try { await post('/users/' + encodeURIComponent(v.dataset.vip) + '/vip', { isVip: makeVip }); toast(makeVip ? 'VIP granted' : 'VIP removed'); loadUsers(); } catch (err) { toast(err.message, true); } }
  if (sm) { try { const s = await get('/users/' + encodeURIComponent(sm.dataset.summary) + '/summary'); const u = s.user;
      $('userSummaryCard').classList.remove('hidden');
      $('userSummary').innerHTML = `<p style="margin-top:0"><strong>${esc(u.name || u.email || '(guest)')}</strong> <span class="muted small">${esc(u.email || '')} · <code>${esc(u.id)}</code></span></p>
      <div class="grid">${[['Coin Balance', s.coinBalance], ['Favorites', s.favorites], ['Following', s.following], ['Liked', s.liked], ['History Entries', s.historyEntries], ['Episode Unlocks', s.unlocks]].map(([l, val]) => `<div class="stat"><div class="num" style="font-size:24px">${fmtNum(val)}</div><div class="lbl">${l}</div></div>`).join('')}</div>
      <h4>Recent Transactions</h4>${(s.recentTransactions || []).map((t) => `<div class="row" style="padding:5px 0;border-bottom:1px solid var(--border)"><span class="spacer small">${esc(t.type)} · ${esc(t.createdAt)}</span><strong style="color:${t.amount >= 0 ? 'var(--ok)' : 'var(--danger)'}">${fmtDelta(t.amount)}</strong></div>`).join('') || '<p class="muted small">None.</p>'}`;
      $('userSummaryCard').scrollIntoView({behavior:'smooth'});
    } catch (err) { toast(err.message, true); } }
  if (du) { const u = cache.users.find((x) => x.id === du.dataset.delUser); if (!(await confirmDialog('Delete user', '*DELETE* user ' + (u ? (u.email || u.name || u.id) : du.dataset.delUser) + ' and all their data? This cannot be undone.', 'Delete', true))) return;
    try { await del('/users/' + encodeURIComponent(du.dataset.delUser)); toast('User deleted'); $('userSummaryCard').classList.add('hidden'); loadUsers(); } catch (err) { toast(err.message, true); } }
});

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'users', title: 'Users', nav: 5, load: loadUsers });
