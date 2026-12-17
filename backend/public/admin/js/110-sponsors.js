'use strict';
/* ---------- Sponsors & Promos ---------- */
async function loadSponsors() {
  await refreshSeries();
  $('sp_series').innerHTML = '<option value="">All series / app-wide</option>' + cache.series.map((s) => `<option value="${esc(s.id)}">${esc(s.title)}</option>`).join('');
  const st = (await get('/settings')).settings;
  $('sp_enabled').checked = !!st.sponsors_enabled; $('sp_promoOn').checked = !!st.promo_enabled; $('sp_interval').value = st.promo_interval_seconds ?? 10;
  const r = await get('/sponsors'); const items = r.items || [];
  const areaName = { both: 'Home + series', home: 'Home', series: 'Series pages', promo: 'Promo banner', overlay: 'Video watermark (3 s)' };
  $('spRows').innerHTML = items.map((s) => `<tr><td>${s.logoUrl ? `<img src="${esc(s.logoUrl)}" alt="" style="height:34px;max-width:90px;object-fit:contain;background:#fff;border-radius:6px;padding:2px">` : '<span class="muted">none</span>'}</td>
    <td><strong>${esc(s.name)}</strong><div class="muted small">${esc(s.body || '')}</div></td>
    <td class="small">${esc(areaName[s.area] || s.area)}${s.seriesId ? '<div class="muted">' + esc(seriesTitle(s.seriesId)) + '</div>' : ''}${s.showInPlayer ? '<div class="muted">+ player strip</div>' : ''}${s.area === 'overlay' ? '<div class="muted">' + (s.episodeNumber ? 'ep ' + s.episodeNumber : 'all episodes') + ' · at ' + (s.atSeconds || 0) + 's · ' + esc(s.position) + '</div>' : ''}</td>
    <td class="small">${s.linkUrl ? `<a href="${esc(s.linkUrl)}" target="_blank" rel="noopener" style="color:inherit">${esc(s.linkUrl)}</a>` : '<span class="muted">no link</span>'}</td>
    <td>${esc(s.sortOrder)}</td><td><span class="badge">${s.active ? 'on' : 'off'}</span></td>
    <td class="row"><button class="btn secondary small" data-edit-sp="${esc(s.id)}">Edit</button><button class="btn secondary small" data-tog-sp="${esc(s.id)}">${s.active ? 'Turn off' : 'Turn on'}</button><button class="btn danger small" data-del-sp="${esc(s.id)}">Delete</button></td></tr>`).join('') || emptyState(7, 'No sponsors yet', 'Sponsors and promos show in the app once you add one.', 'Add a sponsor', 'sp_name');
  $('spRows').dataset.json = JSON.stringify(items);
}
function resetSpForm() { $('spForm').reset(); $('sp_id').value = ''; $('sp_active').checked = true; $('sp_prev').style.display = 'none'; $('spFormTitle').textContent = 'New Sponsor / Promo'; }
$('spReset').addEventListener('click', resetSpForm);
$('sp_file').addEventListener('change', () => { const f = $('sp_file').files[0]; if (f) { $('sp_prev').src = URL.createObjectURL(f); $('sp_prev').style.display = 'block'; } });
$('sp_saveSettings').addEventListener('click', async () => {
  try { await patch('/settings', { sponsors_enabled: $('sp_enabled').checked, promo_enabled: $('sp_promoOn').checked, promo_interval_seconds: Math.max(5, num('sp_interval') || 10) }); toast('Switches saved'); } catch (err) { toast(err.message, true); }
});
$('spForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  const body = { name: str('sp_name'), area: $('sp_area').value, seriesId: $('sp_series').value, linkUrl: str('sp_link'), body: str('sp_body'), sortOrder: num('sp_sort') || 0, active: $('sp_active').checked, showInPlayer: $('sp_player').checked, episodeNumber: $('sp_ep').value || '', atSeconds: $('sp_at').value || 0, position: $('sp_pos').value };
  try {
    let row; if ($('sp_id').value) row = await patch('/sponsors/' + encodeURIComponent($('sp_id').value), body); else row = await post('/sponsors', body);
    const f = $('sp_file').files[0];
    if (f) await post('/sponsors/' + encodeURIComponent(row.id) + '/logo', { dataBase64: await shrinkImage(f, true, 600) });
    toast('Saved'); resetSpForm(); loadSponsors();
  } catch (err) { toast(err.message, true); }
});
$('spRows').addEventListener('click', async (e) => {
  const ed = e.target.closest('[data-edit-sp]'), tg = e.target.closest('[data-tog-sp]'), dl = e.target.closest('[data-del-sp]');
  const items = JSON.parse($('spRows').dataset.json || '[]');
  try {
    if (ed) { const s = items.find((x) => x.id === ed.dataset.editSp); if (!s) return;
      $('sp_id').value = s.id; $('sp_name').value = s.name || ''; $('sp_area').value = s.area; $('sp_series').value = s.seriesId || ''; $('sp_link').value = s.linkUrl || ''; $('sp_body').value = s.body || ''; $('sp_sort').value = s.sortOrder ?? 0; $('sp_active').checked = !!s.active; $('sp_player').checked = !!s.showInPlayer; $('sp_ep').value = s.episodeNumber || ''; $('sp_at').value = s.atSeconds || 0; $('sp_pos').value = s.position || 'bottom-right';
      if (s.logoUrl) { $('sp_prev').src = s.logoUrl; $('sp_prev').style.display = 'block'; } $('spFormTitle').textContent = 'Edit Sponsor / Promo'; window.scrollTo({ top: 0, behavior: 'smooth' }); }
    if (tg) { const s = items.find((x) => x.id === tg.dataset.togSp); await patch('/sponsors/' + encodeURIComponent(s.id), { active: !s.active }); loadSponsors(); }
    if (dl) { if (!(await confirmDialog('Delete sponsor', '*Delete* this sponsor?', 'Delete', true))) return; await del('/sponsors/' + encodeURIComponent(dl.dataset.delSp)); toast('Deleted'); loadSponsors(); }
  } catch (err) { toast(err.message, true); }
});

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'sponsors', title: 'Sponsors & Promos', nav: 8, load: loadSponsors });
