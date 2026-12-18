'use strict';
/* ---------- Cast (per series, inside Episodes) ---------- */
let castCache = [];
async function loadCast() {
  const sid = $('epSeriesPick').value; const s = cache.series.find((x) => x.id === sid);
  $('castSeriesName').textContent = s ? s.title : 'pick a series above';
  if (!sid) { $('castRows').innerHTML = ''; return; }
  const r = await get('/series/' + encodeURIComponent(sid) + '/cast'); castCache = r.items || [];
  $('castRows').innerHTML = castCache.map((c) => `<tr><td>${c.photoUrl ? `<img class="thumb" style="width:36px;height:36px;border-radius:50%" src="${esc(c.photoUrl)}" alt="">` : ''}</td>
    <td><strong>${esc(c.name)}</strong></td><td>${esc(c.characterName || '')}</td><td>${esc(c.sortOrder)}</td>
    <td class="row"><button class="btn secondary small" data-edit-cast="${esc(c.id)}">Edit</button><button class="btn danger small" data-del-cast="${esc(c.id)}">Delete</button></td></tr>`).join('') || emptyState(5, 'No cast members yet', 'Cast you add for this series is listed here.', 'Add a cast member', 'c_name');
}
function resetCastForm() { $('castForm').reset(); $('c_id').value = ''; $('c_sortOrder').value = 0; }
$('castReset').addEventListener('click', resetCastForm);
$('castForm').addEventListener('submit', async (e) => {
  e.preventDefault(); const sid = $('epSeriesPick').value; if (!sid) { toast('Pick a series first', true); return; }
  const body = { name: str('c_name'), characterName: str('c_characterName') || null, photoUrl: str('c_photoUrl') || null, sortOrder: num('c_sortOrder') || 0 };
  if (!body.name && !$('c_id').value) { toast('Actor name is required', true); return; }
  try { if ($('c_id').value) { await patch('/series/' + encodeURIComponent(sid) + '/cast/' + encodeURIComponent($('c_id').value), body); toast('Cast member updated'); } else { await post('/series/' + encodeURIComponent(sid) + '/cast', body); toast('Cast member added'); } resetCastForm(); loadCast(); }
  catch (err) { toast(err.message, true); }
});
$('castRows').addEventListener('click', async (e) => {
  const ed = e.target.closest('[data-edit-cast]'), dl = e.target.closest('[data-del-cast]'); const sid = $('epSeriesPick').value;
  if (ed) { const c = castCache.find((x) => x.id === ed.dataset.editCast); if (!c) return;
    $('c_id').value = c.id; $('c_name').value = c.name || ''; $('c_characterName').value = c.characterName || ''; $('c_photoUrl').value = c.photoUrl || ''; $('c_sortOrder').value = c.sortOrder ?? 0; window.scrollTo({top: document.body.scrollHeight, behavior:'smooth'}); }
  if (dl) { if (!(await confirmDialog('Remove cast member', '*Remove* this cast member from the series?', 'Remove', true))) return; try { await del('/series/' + encodeURIComponent(sid) + '/cast/' + encodeURIComponent(dl.dataset.delCast)); toast('Cast member removed'); loadCast(); } catch (err) { toast(err.message, true); } }
});
$('epReload').addEventListener('click', () => loadEpisodesSection().catch((e) => toast(e.message, true)));
/* Episode pictures: shrink in the browser (max 720px wide JPEG) then upload. */
async function shrinkImage(file, png, maxW) {
  const url = URL.createObjectURL(file);
  try {
    const img = await new Promise((ok, no) => { const i = new Image(); i.onload = () => ok(i); i.onerror = () => no(new Error('Could not read that image')); i.src = url; });
    const k = Math.min(1, (maxW || 720) / img.width); const c = document.createElement('canvas');
    c.width = Math.round(img.width * k); c.height = Math.round(img.height * k);
    c.getContext('2d').drawImage(img, 0, 0, c.width, c.height);
    return png ? c.toDataURL('image/png') : c.toDataURL('image/jpeg', 0.86);
  } finally { URL.revokeObjectURL(url); }
}
async function uploadEpPicture(epId, file) { return post('/episodes/' + encodeURIComponent(epId) + '/thumbnail', { dataBase64: await shrinkImage(file) }); }
$('e_thumbFile').addEventListener('change', async (e) => { const f = e.target.files[0]; const pv = $('e_thumbPreview'); if (!f) { pv.classList.add('hidden'); return; } try { pv.src = await shrinkImage(f); pv.classList.remove('hidden'); } catch (err) { toast(err.message, true); } });
function resetEpForm() { $('e_thumbPreview').classList.add('hidden'); $('epForm').reset(); $('e_id').value = ''; $('e_episodeNumber').value = 1; $('e_seasonNumber').value = 1; $('dubRows').innerHTML = ''; $('blurRows').innerHTML = ''; $('epFormTitle').textContent = 'New Episode'; }
$('epReset').addEventListener('click', resetEpForm);
$('epForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  const sid = $('epSeriesPick').value; if (!sid) { toast('Pick a series first', true); return; }
  const body = { seriesId: sid, episodeNumber: num('e_episodeNumber'), seasonNumber: num('e_seasonNumber') || 1, title: str('e_title') || null,
    description: str('e_description') || null, videoUrl: str('e_videoUrl') || null, qualityUrls: (() => { const o = {}; $('e_qualityUrls').value.split('\n').forEach((l) => { const m = /^\s*(\d{3,4}p)\s*[,= ]\s*(https?:\/\/\S+)/i.exec(l); if (m) o[m[1].toLowerCase()] = m[2]; }); return o; })(), thumbnailUrl: str('e_thumbnailUrl') || null,
    durationSeconds: num('e_durationSeconds'), coinCost: num('e_coinCost') || 0, sortOrder: num('e_sortOrder'), isFree: $('e_isFree').checked, isVipOnly: $('e_isVipOnly').checked, dubs: collectDubs(), blurSegments: collectBlur() };
  Object.keys(body).forEach((k) => body[k] === undefined && delete body[k]);
  try { let epId = $('e_id').value; if (epId) { await patch('/episodes/' + encodeURIComponent(epId), body); toast('Episode updated'); } else { const created = await post('/episodes', body); epId = created && created.id; toast('Episode created'); }
    const f = $('e_thumbFile').files[0]; if (f && epId) { await uploadEpPicture(epId, f); toast('Episode picture uploaded'); }
    resetEpForm(); loadEpisodes(); }
  catch (err) { toast(err.message, true); }
});
$('epRows').addEventListener('click', async (e) => {
  const ed = e.target.closest('[data-edit-ep]'), dl = e.target.closest('[data-del-ep]'), pic = e.target.closest('[data-pic-ep]');
  if (pic) { const inp = document.createElement('input'); inp.type = 'file'; inp.accept = 'image/jpeg,image/png,image/webp'; inp.onchange = async () => { if (!inp.files[0]) return; try { await uploadEpPicture(pic.dataset.picEp, inp.files[0]); toast('Episode picture uploaded'); loadEpisodes(); } catch (err) { toast(err.message, true); } }; inp.click(); return; }
  if (ed) { const ep = epCache.find((x) => x.id === ed.dataset.editEp); if (!ep) return;
    $('e_id').value = ep.id; $('e_episodeNumber').value = ep.episodeNumber ?? 1; $('e_seasonNumber').value = ep.seasonNumber ?? 1; $('e_title').value = ep.title || ''; $('e_description').value = ep.description || '';
    $('e_videoUrl').value = ep.videoUrl || ''; try { const qm = ep.qualityUrls ? JSON.parse(ep.qualityUrls) : {}; $('e_qualityUrls').value = Object.entries(qm).map(([k, v]) => k + ', ' + v).join('\n'); } catch (e) { $('e_qualityUrls').value = ''; } $('e_thumbnailUrl').value = ep.thumbnailUrl || ''; $('e_durationSeconds').value = ep.durationSeconds ?? ''; $('e_coinCost').value = ep.coinCost ?? 0; $('e_sortOrder').value = ep.sortOrder ?? '';
    $('e_isFree').checked = !!ep.isFree; $('e_isVipOnly').checked = !!ep.isVipOnly; $('dubRows').innerHTML = ''; (ep.dubs || []).forEach((d) => $('dubRows').appendChild(dubRow(d.lang, d.videoUrl))); $('blurRows').innerHTML = ''; (ep.blurSegments || []).forEach((b) => $('blurRows').appendChild(blurRow(b)));
    $('epFormTitle').textContent = 'Edit Episode'; window.scrollTo({top:0,behavior:'smooth'}); }
  if (dl) { if (!(await confirmDialog('Delete episode', '*Delete* this episode?', 'Delete', true))) return; try { await del('/episodes/' + encodeURIComponent(dl.dataset.delEp)); toast('Episode deleted'); loadEpisodes(); } catch (err) { toast(err.message, true); } }
});
