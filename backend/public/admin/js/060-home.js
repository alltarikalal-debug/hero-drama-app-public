'use strict';
/* ---------- Home Sections ---------- */
function seriesTitle(id) { const s = cache.series.find((x) => x.id === id); return s ? s.title : id; }
function renderHomePicked() {
  $('homePicked').innerHTML = cache.homePicked.map((id, i) => `<div class="picker-item"><span class="badge">${i + 1}</span><span class="spacer">${esc(seriesTitle(id))}</span>
    <button type="button" class="btn secondary small" data-up="${i}" ${i === 0 ? 'disabled' : ''}>↑</button>
    <button type="button" class="btn secondary small" data-down="${i}" ${i === cache.homePicked.length - 1 ? 'disabled' : ''}>↓</button>
    <button type="button" class="btn danger small" data-rm="${i}">Remove</button></div>`).join('') || '<p class="empty-p">No series picked yet. Add series from the list on the left.</p>';
}
$('homePicked').addEventListener('click', (e) => {
  const up = e.target.closest('[data-up]'), dn = e.target.closest('[data-down]'), rm = e.target.closest('[data-rm]'); const a = cache.homePicked;
  if (up) { const i = +up.dataset.up; [a[i-1], a[i]] = [a[i], a[i-1]]; } else if (dn) { const i = +dn.dataset.down; [a[i+1], a[i]] = [a[i], a[i+1]]; } else if (rm) { a.splice(+rm.dataset.rm, 1); } else return;
  renderHomePicked();
});
$('homeAddBtn').addEventListener('click', () => { const v = $('homeAddPick').value; if (v && !cache.homePicked.includes(v)) { cache.homePicked.push(v); renderHomePicked(); } });
async function loadHome() {
  await refreshSeries();
  $('homeAddPick').innerHTML = cache.series.map((s) => `<option value="${esc(s.id)}">${esc(s.title)}</option>`).join('');
  const r = await get('/home-sections'); const items = r.items || [];
  $('homeRows').innerHTML = items.map((s) => `<tr><td><strong>${esc(s.title)}</strong><div class="muted small">${esc(s.subtitle || '')}</div></td><td><code>${esc(s.slug)}</code></td>
    <td><span class="badge">${esc(s.sectionType)}</span></td><td>${esc(s.sortOrder)}</td><td class="small">${(s.seriesIds || []).map(esc).length} series<div class="muted">${(s.seriesIds || []).map((id) => esc(seriesTitle(id))).join(' · ')}</div></td>
    <td class="row"><button class="btn secondary small" data-edit-home="${esc(s.id)}">Edit</button><button class="btn danger small" data-del-home="${esc(s.id)}">Delete</button></td></tr>`).join('') || emptyState(6, 'No home sections yet', 'Home sections are the rows on the app home screen, in the order you set.', 'Add a home section', 'h_title');
  $('homeRows').dataset.json = JSON.stringify(items);
}
function resetHomeForm() { $('homeForm').reset(); $('h_id').value = ''; cache.homePicked = []; renderHomePicked(); $('homeFormTitle').textContent = 'New Home Section'; }
$('homeReset').addEventListener('click', resetHomeForm);
$('homeForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  const body = { slug: str('h_slug'), title: str('h_title'), subtitle: str('h_subtitle') || null, sectionType: $('h_sectionType').value, sortOrder: num('h_sortOrder') || 0, seriesIds: cache.homePicked.slice() };
  try { if ($('h_id').value) { await patch('/home-sections/' + encodeURIComponent($('h_id').value), body); toast('Section updated'); } else { await post('/home-sections', body); toast('Section created'); } resetHomeForm(); loadHome(); }
  catch (err) { toast(err.message, true); }
});
$('homeRows').addEventListener('click', async (e) => {
  const ed = e.target.closest('[data-edit-home]'), dl = e.target.closest('[data-del-home]');
  const items = JSON.parse($('homeRows').dataset.json || '[]');
  if (ed) { const s = items.find((x) => x.id === ed.dataset.editHome); if (!s) return;
    $('h_id').value = s.id; $('h_title').value = s.title || ''; $('h_slug').value = s.slug || ''; $('h_subtitle').value = s.subtitle || ''; $('h_sectionType').value = s.sectionType; $('h_sortOrder').value = s.sortOrder ?? 0;
    cache.homePicked = (s.seriesIds || []).slice(); renderHomePicked(); $('homeFormTitle').textContent = 'Edit Home Section'; window.scrollTo({top:0,behavior:'smooth'}); }
  if (dl) { if (!(await confirmDialog('Delete home section', '*Delete* this home section?', 'Delete', true))) return; try { await del('/home-sections/' + encodeURIComponent(dl.dataset.delHome)); toast('Section deleted'); loadHome(); } catch (err) { toast(err.message, true); } }
});

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'home', title: 'Home Sections', nav: 4, load: loadHome });
