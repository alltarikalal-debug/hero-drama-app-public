'use strict';
/* ---------- Orders ---------- */
let ordOffset = 0; const ORD_LIMIT = 50;
async function loadOrders() {
  const uid = $('ordUserId').value.trim();
  const r = await get('/orders?limit=' + ORD_LIMIT + '&offset=' + ordOffset + (uid ? '&userId=' + encodeURIComponent(uid) : ''));
  const money = (c, cur) => (c / 100).toFixed(2) + ' ' + (cur || 'USD');
  $('ordRows').innerHTML = (r.items || []).map((o) => `<tr><td class="small muted">${esc(o.createdAt)}</td><td class="small">${esc(o.userId)}</td><td>${esc(o.productId)}<div class="muted small">${esc([o.subscriptionPlanId, o.coinPackageId].find((x) => x && x !== o.productId) || '')}</div></td><td><span class="badge">${esc(o.kind)}</span></td><td>${esc(money(o.amountCents || 0, o.currency))}</td><td class="small">${esc(o.paymentProvider)}</td><td><span class="badge">${esc(o.status)}</span></td><td class="small muted">${esc(o.periodEnd || '')}</td><td class="small muted mono">${esc(o.id)}</td></tr>`).join('') || emptyState(9, 'No orders yet', 'Orders appear when someone buys a subscription or coins.');
  $('ordTotal').textContent = r.total + ' total';
  $('ordPage').textContent = 'Showing ' + (r.total ? (ordOffset + 1) + '–' + Math.min(ordOffset + ORD_LIMIT, r.total) : '0') + ' of ' + r.total;
  $('ordPrev').disabled = ordOffset === 0; $('ordNext').disabled = ordOffset + ORD_LIMIT >= r.total;
}
$('ordReload').addEventListener('click', () => { ordOffset = 0; loadOrders().catch((e) => toast(e.message, true)); });
$('ordUserId').addEventListener('change', () => { ordOffset = 0; loadOrders().catch((e) => toast(e.message, true)); });
$('ordPrev').addEventListener('click', () => { ordOffset = Math.max(0, ordOffset - ORD_LIMIT); loadOrders().catch((e) => toast(e.message, true)); });
$('ordNext').addEventListener('click', () => { ordOffset += ORD_LIMIT; loadOrders().catch((e) => toast(e.message, true)); });
$('ordCreate').addEventListener('click', async () => {
  const body = { userId: $('ordNewUser').value.trim(), productId: $('ordNewProduct').value.trim(), kind: $('ordNewKind').value, amountCents: Number($('ordNewAmount').value || 0), currency: $('ordNewCurrency').value.trim() || 'USD' };
  if (!body.userId || !body.productId) { $('ordMsg').textContent = 'User id and product id are required.'; $('ordMsg').style.color = 'var(--danger)'; return; }
  if (!Number.isInteger(body.amountCents) || body.amountCents < 0) { $('ordMsg').textContent = 'Amount must be a whole number of cents, 0 or more.'; $('ordMsg').style.color = 'var(--danger)'; return; }
  $('ordCreate').disabled = true;
  try {
    // Read the account before and after: a 201 only says the row was written. A coins
    // order whose product id is not in the server's coin catalog is stored as paid and
    // credits nothing, and the operator must not be told that worked.
    const before = body.kind === 'coins' ? (await get('/users/' + encodeURIComponent(body.userId) + '/summary')).coinBalance : null;
    const o = await post('/orders', body);
    const okLine = 'Created ' + o.id + ' — ' + o.kind + ' ' + o.productId + ', ' + (o.amountCents / 100).toFixed(2) + ' ' + o.currency + ', status ' + o.status + (o.periodEnd ? ', period ends ' + o.periodEnd : '');
    let line;
    if (body.kind === 'coins') {
      const after = (await get('/users/' + encodeURIComponent(body.userId) + '/summary')).coinBalance;
      const got = after - before;
      line = got > 0
        ? okLine + ' — credited ' + got + ' coins, balance ' + after
        : okLine + ' — BUT NO COINS WERE CREDITED: ' + o.productId + ' is not a coin package the server knows (e.g. coins_500), so the order is recorded as paid and the balance stayed at ' + before + '. Fix the product id or delete this order.';
    } else {
      const u = (await get('/users/' + encodeURIComponent(body.userId) + '/summary')).user;
      line = (u && u.isVip)
        ? okLine + ' — account is VIP' + (u.subscriptionExpirationDate ? ' until ' + u.subscriptionExpirationDate : '')
        : okLine + ' — BUT THE ACCOUNT IS NOT VIP: the order is recorded as paid and the account did not change.';
    }
    const good = line.indexOf(' — BUT ') < 0;
    $('ordMsg').textContent = line;
    $('ordMsg').style.color = good ? 'var(--ok)' : 'var(--danger)';
    toast(good ? 'Order created' : 'Order created, but the account did not get it', !good);
    $('ordNewProduct').value = ''; $('ordNewAmount').value = '0';
    ordOffset = 0; await loadOrders();
  } catch (e) { $('ordMsg').textContent = 'Failed: ' + e.message; $('ordMsg').style.color = 'var(--danger)'; }
  $('ordCreate').disabled = false;
});

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'orders', title: 'Orders', nav: 19, load: loadOrders });
