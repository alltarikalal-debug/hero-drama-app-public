'use strict';
/* ---------- Image Ads ---------- */
let _ia = [];
function iaReset() { $('iaForm').reset(); $('ia_id').value = ''; $('ia_skip').value = 15; $('iaad_every').value = 1; $('ia_max').value = 3; $('ia_active').checked = true; }
async function loadImageAds() {
  const r = await get('/image-ads'); _ia = r.items || [];
  const PL = { app_open: 'App opens', home: 'Home tab', between_episodes: 'Between episodes' };
  $('iaRows').innerHTML = _ia.map((a) => `<tr><td>${a.imageUrl ? `<img src="${esc(a.imageUrl)}" alt="" style="height:48px;border-radius:6px">` : '-'}</td><td>${esc(a.title)}</td><td>${esc(PL[a.placement] || a.placement)}</td><td>${a.skipSeconds === 0 ? 'at once' : a.skipSeconds + ' s'}</td><td>every ${a.everyN} / max ${a.maxPerDay} per day${a.repeatSeconds ? ' / repeat ' + a.repeatSeconds + ' s' : ''}</td><td>${a.active ? 'On' : 'Off'}</td><td class="row"><button class="btn secondary small" data-edit-ia="${esc(a.id)}">Edit</button><button class="btn secondary small" data-tog-ia="${esc(a.id)}">${a.active ? 'Turn off' : 'Turn on'}</button><button class="btn secondary small" data-del-ia="${esc(a.id)}">Delete</button></td></tr>`).join('') || emptyState(7, 'No image ads yet', 'Image ads run in the placement you choose. Add one above.', 'Add an image ad', 'ia_title');
}
$('iaReset').addEventListener('click', iaReset);
$('iaForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  const body = { title: $('ia_title').value.trim(), linkUrl: $('ia_link').value.trim(), skipSeconds: Math.min(120, Math.max(0, parseInt($('ia_skip').value, 10) || 0)), placement: $('ia_place').value, everyN: Math.max(1, parseInt($('iaad_every').value, 10) || 1), maxPerDay: Math.max(1, parseInt($('ia_max').value, 10) || 3), repeatSeconds: Math.max(0, parseInt($('ia_repeat').value, 10) || 0), sortOrder: parseInt($('ia_sort').value, 10) || 0, active: $('ia_active').checked };
  try {
    let row; if ($('ia_id').value) row = await patch('/image-ads/' + encodeURIComponent($('ia_id').value), body); else row = await post('/image-ads', body);
    const f = $('ia_file').files[0];
    if (f) await post('/image-ads/' + encodeURIComponent(row.id) + '/image', { dataBase64: await shrinkImage(f, false, 1080) });
    toast('Saved'); iaReset(); loadImageAds();
  } catch (err) { toast(err.message, true); }
});
$('iaRows').addEventListener('click', async (e) => {
  const ed = e.target.closest('[data-edit-ia]'), tg = e.target.closest('[data-tog-ia]'), dl = e.target.closest('[data-del-ia]');
  try {
    if (ed) { const a = _ia.find((x) => x.id === ed.dataset.editIa); $('ia_id').value = a.id; $('ia_title').value = a.title; $('ia_link').value = a.linkUrl || ''; $('ia_skip').value = a.skipSeconds; $('ia_place').value = a.placement; $('iaad_every').value = a.everyN; $('ia_max').value = a.maxPerDay; $('ia_repeat').value = a.repeatSeconds || 0; $('ia_sort').value = a.sortOrder; $('ia_active').checked = a.active; window.scrollTo(0, 0); }
    if (tg) { const a = _ia.find((x) => x.id === tg.dataset.togIa); await patch('/image-ads/' + encodeURIComponent(a.id), { active: !a.active }); loadImageAds(); }
    if (dl) { if (!(await confirmDialog('Delete ad', '*Delete* this ad?', 'Delete', true))) return; await del('/image-ads/' + encodeURIComponent(dl.dataset.delIa)); toast('Deleted'); loadImageAds(); }
  } catch (err) { toast(err.message, true); }
});

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'imageads', title: 'Image Ads', nav: 9, load: loadImageAds });
