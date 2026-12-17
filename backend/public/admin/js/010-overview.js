'use strict';
/* ---------- Overview ---------- */
async function loadStats() {
  const s = await get('/stats');
  const cards = [['Users', s.users], ['New Users Today', s.newUsersToday], ['VIP Users', s.vipUsers], ['Series', s.series], ['Episodes', s.episodes], ['Total Views', s.views], ['Coins Granted', s.coinsGranted], ['Coins in Circulation', s.coinsInCirculation]];
  $('statsGrid').innerHTML = cards.map(([l, v]) => `<div class="stat"><div class="num">${fmtNum(v)}</div><div class="lbl">${l}</div></div>`).join('');
  $('topSeries').innerHTML = (s.topSeries || []).map((t, i) => `<div class="row" style="padding:6px 0;border-bottom:1px solid var(--border)"><span class="badge">${i + 1}</span><span class="spacer">${esc(t.title)}</span><strong>${fmtNum(t.viewCount)}</strong></div>`).join('') || '<p class="muted small">No series yet.</p>';
  $('recentTx').innerHTML = (s.recentTransactions || []).map((t) => `<div class="row" style="padding:6px 0;border-bottom:1px solid var(--border)"><span class="spacer small">${esc(t.userEmail || t.userName || t.userId)} · ${esc(t.type)}</span><strong style="color:${t.amount >= 0 ? 'var(--ok)' : 'var(--danger)'}">${fmtDelta(t.amount)}</strong></div>`).join('') || '<p class="muted small">No transactions yet.</p>';
}

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'overview', title: 'Overview', nav: 0, load: loadStats });
