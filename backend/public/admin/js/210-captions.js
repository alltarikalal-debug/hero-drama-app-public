'use strict';
/* ---------- Captions & Translation ---------- */
let capTargets = ['ar','en'];
async function loadCaptionsSection() {
  const r = await get('/settings'); const s = r.settings || {};
  capTargets = (s.caption_target_languages && s.caption_target_languages.length) ? s.caption_target_languages : ['ar','en'];
  $('cap_langs').value = capTargets.join(', ');
  $('cap_enabled').checked = !!s.captions_enabled;
  await loadCaptionsMatrix();
}
$('capForm').addEventListener('submit', async (e) => { e.preventDefault();
  capTargets = parseCsv($('cap_langs').value).map((l) => l.toLowerCase());
  try { await patchSettings({ caption_target_languages: capTargets, captions_enabled: $('cap_enabled').checked }, 'Caption settings saved'); }
  catch (err) { toast(err.message, true); } });
function trackChip(ep, lang) {
  const t = (ep.tracks || []).find((x) => x.lang === lang);
  if (!t) return `<span class="chip miss">${esc(lang)} · missing</span>`;
  const cls = chipFor(t.status);
  const delBtn = ` <button type="button" data-del-track="${esc(t.id)}" title="Delete ${esc(lang)} track">×</button>`;
  return `<span class="chip ${cls}">${esc(lang)} · ${esc(t.status || '')}${t.source ? ' (' + esc(t.source) + ')' : ''}${delBtn}</span>`;
}
async function loadCaptionsMatrix() {
  const [r, epsR] = await Promise.all([get('/captions'), get('/episodes')]);
  // GET /captions only returns episodes that ALREADY have tracks (routes.js joins caption_tracks);
  // merge in every episode from GET /episodes so an episode with no upload yet is visible as missing.
  const byEp = new Map(((r && r.episodes) || []).map((ep) => [ep.episodeId, ep]));
  (epsR.items || []).forEach((e) => { if (!byEp.has(e.id)) byEp.set(e.id, { episodeId: e.id, seriesId: e.seriesId, episodeNumber: e.episodeNumber, title: e.title, tracks: [] }); });
  const episodes = [...byEp.values()];
  $('capRows').innerHTML = episodes.map((ep) => {
    const langs = [...new Set(['orig', ...capTargets, ...(ep.tracks || []).map((t) => t.lang)])];
    return `<tr><td><code>${esc(String(ep.seriesId || '').slice(0, 8))}</code></td><td>${esc(ep.episodeNumber)}</td>
    <td><strong>${esc(ep.title || '')}</strong></td><td>${langs.map((l) => trackChip(ep, l)).join(' ')}</td>
    </tr>`; }).join('') || emptyState(5, 'No episodes found', 'Add episodes to a series and they show up here for captions.', 'Go to Episodes', 'section:episodes');
}
$('capReload').addEventListener('click', () => loadCaptionsMatrix().then(() => toast('Captions refreshed')).catch((e) => toast(e.message, true)));
$('capRows').addEventListener('click', async (e) => {
  const dt = e.target.closest('[data-del-track]');
  if (dt) { if (!(await confirmDialog('Delete caption track', '*Delete* this caption track?', 'Delete', true))) return; try { await del('/captions/' + encodeURIComponent(dt.dataset.delTrack)); toast('Caption track deleted'); loadCaptionsMatrix(); } catch (err) { toast(err.message, true); } }
});

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'captions', title: 'Captions & Translation', nav: 17, load: loadCaptionsSection });
