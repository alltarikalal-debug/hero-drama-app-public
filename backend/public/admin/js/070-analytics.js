'use strict';
/* ---------- Analytics ---------- */
async function loadAnalytics(seriesId) {
  const d = await get('/analytics' + (seriesId ? '?seriesId=' + encodeURIComponent(seriesId) : ''));
  const t = d.totals;
  $('anStats').innerHTML = [['Users', t.users], ['VIP', t.vip], ['Active today', t.activeToday], ['Active 7 days', t.active7d], ['Watch minutes today', t.watchMinutesToday], ['Watch minutes total', t.watchMinutesTotal], ['Episode unlocks', t.episodeUnlocks], ['Coins in circulation', t.coinsInCirculation]].map(([k, v]) => `<div class="stat"><div class="num">${fmtNum(v)}</div><div class="lbl">${esc(k)}</div></div>`).join('');
  const mx = Math.max(1, ...d.daily.map((x) => Math.max(x.signups, x.activeUsers)));
  $('anDaily').innerHTML = '<div style="display:flex;gap:6px;align-items:flex-end;height:120px">' + d.daily.map((x) => `<div style="flex:1;text-align:center" title="${esc(x.date)}: ${x.signups} new, ${x.activeUsers} active"><div style="display:flex;gap:2px;align-items:flex-end;height:96px;justify-content:center"><div style="width:35%;background:#E50914;height:${Math.round(x.signups / mx * 96)}px;min-height:2px;border-radius:3px"></div><div style="width:35%;background:#FF9F5A;height:${Math.round(x.activeUsers / mx * 96)}px;min-height:2px;border-radius:3px"></div></div><div class="muted" style="font-size:10px">${esc(x.date.slice(5))}</div></div>`).join('') + '</div><div class="muted small" style="margin-top:6px"><span style="color:#E50914">&#9632;</span> new users &nbsp; <span style="color:#FF9F5A">&#9632;</span> active viewers</div>';
  $('anTop').innerHTML = d.topSeries.map((s) => `<tr><td><strong>${esc(s.title)}</strong></td><td>${fmtNum(s.viewCount)}</td><td>${fmtNum(s.watchers)}</td><td>${fmtNum(s.saves)}</td><td><button class="btn secondary small" data-an-series="${esc(s.id)}">Drop-off</button></td></tr>`).join('') || emptyState(5, 'No data yet', 'This table fills in once there is activity to show.');
  await refreshSeries();
  $('anSeries').innerHTML = cache.series.map((s) => `<option value="${esc(s.id)}" ${s.id === d.dropOff.seriesId ? 'selected' : ''}>${esc(s.title)}</option>`).join('');
  const eps = d.dropOff.episodes; const mv = Math.max(1, ...eps.map((e) => e.viewers));
  $('anDrop').innerHTML = eps.length ? '<div style="display:flex;gap:3px;align-items:flex-end;height:130px;overflow-x:auto">' + eps.map((e) => `<div style="min-width:12px;flex:1" title="Ep ${e.n}: ${e.viewers} viewers, ${e.completed} finished"><div style="background:#E50914;height:${Math.round(e.viewers / mv * 110)}px;min-height:2px;border-radius:3px 3px 0 0"></div><div class="muted" style="font-size:9px;text-align:center">${e.n}</div></div>`).join('') + '</div>' : '<span class="muted">No episodes.</span>';
  $('anCoins').innerHTML = d.coinsByType.map((c) => `<tr><td><code>${esc(c.type)}</code></td><td>${fmtNum(c.earned)}</td><td>${fmtNum(c.spent)}</td><td>${esc(c.n)}</td></tr>`).join('') || emptyState(4, 'No coin activity yet', 'Coin activity appears once users earn or spend coins.');
  $('anRef').innerHTML = `<strong>${esc(d.referrals.total)}</strong> users joined with an invite code.` + (d.referrals.topReferrers.length ? '<table style="margin-top:8px"><thead><tr><th>Top inviters</th><th>Code</th><th>Invited</th></tr></thead><tbody>' + d.referrals.topReferrers.map((r) => `<tr><td>${esc(r.who)}</td><td><code>${esc(r.code)}</code></td><td>${esc(r.invited)}</td></tr>`).join('') + '</tbody></table>' : ' Reward amounts are set in Engagement Lab.');
}
$('anSeries').addEventListener('change', () => loadAnalytics($('anSeries').value).catch((e) => toast(e.message, true)));
$('anTop').addEventListener('click', (e) => { const b = e.target.closest('[data-an-series]'); if (b) loadAnalytics(b.dataset.anSeries).catch((x) => toast(x.message, true)); });

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'analytics', title: 'Analytics', nav: 7, load: loadAnalytics });
