'use strict';
/* ---------- Notifications ---------- */
async function loadNotifications() {
  await refreshSeries(); $('bc_link').innerHTML = '<option value="">The app (notifications inbox)</option><option value="tab:rewards">Rewards tab</option>' + cache.series.slice(0, 300).map((s) => `<option value="series:${esc(s.id)}">Series: ${esc(s.title)}</option>`).join('');
  try { const sc = (await get('/push/scheduled')).items || []; $('bcSched').innerHTML = sc.map((s) => `<tr><td><strong>${esc(s.title)}</strong></td><td class="small">${esc(new Date(s.sendAt).toLocaleString())}</td><td>${esc(s.status)}</td><td>${s.status === 'pending' ? `<button class="btn secondary small" data-cancel-sch="${esc(s.id)}">Cancel</button>` : ''}</td></tr>`).join('') || emptyState(4, 'Nothing scheduled', 'Scheduled broadcasts appear here until they send.'); } catch (e) { /* older server */ }
  const r = await get('/push/log'); const items = r.items || [];
  $('bcRows').innerHTML = items.map((b) => `<tr><td><strong>${esc(b.title)}</strong></td><td class="small">${esc(b.body || '')}</td><td>${esc(b.inboxCount)}${b.pushSent ? ' + phone push' : ''}</td><td class="small muted">${esc(b.createdAt)}</td></tr>`).join('') || emptyState(4, 'No broadcasts sent yet', 'Sent broadcasts and their inbox counts are listed here.', 'Write a broadcast', 'bc_title');
}
$('bcForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  $('bcResult').textContent = 'Sending…'; $('bcResult').style.color = '';
  try {
    const f = $('bc_file').files[0]; if (f) { const up = await post('/push/image', { dataBase64: await shrinkImage(f, false, 1080) }); $('bc_img').value = up.url; }
    const at = $('bc_at').value ? new Date($('bc_at').value).toISOString() : '';
    const r = await post('/push/send', { title: str('bc_title'), body: str('bc_body') || str('bc_title'), deepLink: $('bc_link').value, imageUrl: str('bc_img'), sendAt: at });
    if (r.scheduled) { $('bcResult').textContent = '✓ Scheduled for ' + new Date(r.sendAt).toLocaleString(); $('bcResult').style.color = 'var(--ok)'; $('bcForm').reset(); toast('Scheduled'); loadNotifications(); return; }
    r.sent = r.inboxRecipients;
    $('bcResult').textContent = `✓ Added to ${r.inboxRecipients} user inbox(es). Phone push: ` + (r.push.sent ? 'sent' : ('not sent. ' + r.push.reason)); $('bcResult').style.color = 'var(--ok)'; $('bcForm').reset(); toast('Broadcast sent to ' + r.sent + ' user(s)'); loadNotifications();
  } catch (err) { $('bcResult').textContent = 'Failed: ' + err.message; $('bcResult').style.color = 'var(--danger)'; }
});

$('bcSched').addEventListener('click', async (e) => { const b = e.target.closest('[data-cancel-sch]'); if (!b) return; try { await del('/push/scheduled/' + encodeURIComponent(b.dataset.cancelSch)); toast('Cancelled'); loadNotifications(); } catch (err) { toast(err.message, true); } });

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'notifications', title: 'Notifications', nav: 10, load: loadNotifications });
