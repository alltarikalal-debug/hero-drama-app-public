'use strict';
/* ---------- Transactions ---------- */
let txOffset = 0; const TX_LIMIT = 50;
// Every type grantCoins() can write (routes.js) — the filter must offer all of them,
// not just the types that happen to appear on the first page of results.
const TX_TYPES = ['admin_adjust','ad_reward','checkin','chest','episode_unlock','mission','referral','relink_merge','reward_task','watch_time','welcome_bonus','wheel','wheel_spin_cost'];
// The types the ledger actually holds, taken from the server's own grouping (the
// analytics read covers every row, not just page 1). TX_TYPES is only the fallback
// when that read fails: it drifted from what the server writes once already, and a
// type the filter cannot offer is a row the operator cannot reach.
let txTypeSource = null;
async function txLedgerTypes() {
  if (txTypeSource) return txTypeSource;
  try { const a = await get('/analytics'); txTypeSource = (a.coinsByType || []).map((c) => c.type); } catch (e) { txTypeSource = []; }
  return txTypeSource;
}
async function loadTransactions() {
  const type = $('txType').value;
  const r = await get('/transactions?limit=' + TX_LIMIT + '&offset=' + txOffset + (type ? '&type=' + encodeURIComponent(type) : ''));
  const have = new Set([...$('txType').options].map((o) => o.value));
  const types = [...new Set([...(await txLedgerTypes()), ...TX_TYPES, ...(r.items || []).map((t) => t.type)])].filter((t) => t && !have.has(t)).sort();
  types.forEach((t) => { const o = document.createElement('option'); o.value = t; o.textContent = t; $('txType').appendChild(o); });
  if (type) $('txType').value = type;
  $('txRows').innerHTML = (r.items || []).map((t) => `<tr><td class="small muted">${esc(t.createdAt)}</td><td>${esc(t.userName || t.userEmail || '')}<div class="muted small">${esc(t.userEmail || '')}</div></td>
    <td><span class="badge">${esc(t.type)}</span></td><td><strong style="color:${t.amount >= 0 ? 'var(--ok)' : 'var(--danger)'}">${fmtDelta(t.amount)}</strong></td><td>${fmtNum(t.balanceAfter)}</td><td class="small muted mono">${esc(t.refId || '')}</td></tr>`).join('') || emptyState(6, 'No transactions yet', 'Coin transactions appear here once users earn or spend.');
  $('txTotal').textContent = r.total + ' total';
  $('txPage').textContent = 'Showing ' + (r.total ? (txOffset + 1) + '–' + Math.min(txOffset + TX_LIMIT, r.total) : '0') + ' of ' + r.total;
  $('txPrev').disabled = txOffset === 0; $('txNext').disabled = txOffset + TX_LIMIT >= r.total;
}
$('txReload').addEventListener('click', () => { txOffset = 0; loadTransactions().catch((e) => toast(e.message, true)); });
$('txType').addEventListener('change', () => { txOffset = 0; loadTransactions().catch((e) => toast(e.message, true)); });
$('txPrev').addEventListener('click', () => { txOffset = Math.max(0, txOffset - TX_LIMIT); loadTransactions().catch((e) => toast(e.message, true)); });
$('txNext').addEventListener('click', () => { txOffset += TX_LIMIT; loadTransactions().catch((e) => toast(e.message, true)); });

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'transactions', title: 'Transactions', nav: 18, load: loadTransactions });
