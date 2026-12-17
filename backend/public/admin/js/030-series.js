'use strict';
/* ---------- Series ---------- */
async function refreshSeries() { const r = await get('/series'); cache.series = r.items || []; }
async function loadSeriesSection() {
  await Promise.all([refreshGenres(), refreshSeries()]);
  $('s_genreId').innerHTML = genreOptions($('s_genreId').value);
  $('seriesRows').innerHTML = cache.series.map((s) => { const flags = [['VIP', s.isVipOnly], ['Exclusive', s.isExclusive], ['New', s.isNew], ['Hot', s.isHot], ['Done', s.isCompleted], ['Featured', s.isFeatured]].filter(([, v]) => v).map(([l]) => `<span class="badge">${l}</span>`).join(' ');
    return `<tr><td>${s.coverImageUrl ? `<img class="thumb" src="${esc(s.coverImageUrl)}" alt="">` : ''}</td>
    <td><strong>${esc(s.title)}</strong><div class="muted small"><code>${esc(s.slug)}</code> · ${esc(s.language || '')}</div></td>
    <td>${esc(s.genreName || '')}</td><td>${esc(s.releaseYear ?? '')}</td><td>${fmtNum(s.totalEpisodes)}${s.episodeCount !== undefined && Number(s.episodeCount) !== Number(s.totalEpisodes) ? `<div class="muted small" style="color:var(--danger)">${fmtNum(s.episodeCount)} uploaded</div>` : ''}</td><td>${fmtNum(s.viewCount)}</td><td>${flags}</td>
    <td class="row"><button class="btn secondary small" data-edit-series="${esc(s.id)}">Edit</button><button class="btn danger small" data-del-series="${esc(s.id)}">Delete</button></td></tr>`; }).join('') || emptyState(8, 'No series yet', 'A series holds its episodes and its cast. Start one above.', 'Add a series', 's_title');
}
function resetSeriesForm() { $('seriesForm').reset(); $('s_id').value = ''; $('s_language').value = 'en'; $('s_totalSeasons').value = 1; $('seriesFormTitle').textContent = 'New Series'; $('s_totalEpisodes_hint').textContent = ''; }
$('seriesReset').addEventListener('click', resetSeriesForm);
$('seriesForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  const body = { title: str('s_title'), slug: str('s_slug'), synopsis: str('s_synopsis') || null, titleAr: str('s_titleAr') || null, titleEn: str('s_titleEn') || null, synopsisAr: str('s_synopsisAr') || null, synopsisEn: str('s_synopsisEn') || null, tagline: str('s_tagline') || null,
    coverImageUrl: str('s_coverImageUrl') || null, heroImageUrl: str('s_heroImageUrl') || null, trailerUrl: str('s_trailerUrl') || null,
    genreId: $('s_genreId').value || null, releaseYear: num('s_releaseYear'), totalEpisodes: num('s_totalEpisodes') || 0, totalSeasons: num('s_totalSeasons') || 1,
    language: str('s_language') || 'en', ratingAvg: num('s_ratingAvg'), rankScore: num('s_rankScore'), sortOrder: num('s_sortOrder') || 0,
    tags: str('s_tags') ? str('s_tags').split(',').map((t) => t.trim()).filter(Boolean) : [],
    dubLanguages: str('s_dubLanguages') ? str('s_dubLanguages').split(',').map((t) => t.trim()).filter(Boolean) : [],
    isVipOnly: $('s_isVipOnly').checked, isExclusive: $('s_isExclusive').checked, isNew: $('s_isNew').checked, isHot: $('s_isHot').checked,
    isCompleted: $('s_isCompleted').checked, isFeatured: $('s_isFeatured').checked, isDubbed: $('s_isDubbed').checked };
  Object.keys(body).forEach((k) => body[k] === undefined && delete body[k]);
  try { if ($('s_id').value) { await patch('/series/' + encodeURIComponent($('s_id').value), body); toast('Series updated'); } else { await post('/series', body); toast('Series created'); } resetSeriesForm(); loadSeriesSection(); }
  catch (err) { toast(err.message, true); }
});
$('seriesRows').addEventListener('click', async (e) => {
  const ed = e.target.closest('[data-edit-series]'), dl = e.target.closest('[data-del-series]');
  if (ed) { const s = cache.series.find((x) => x.id === ed.dataset.editSeries); if (!s) return;
    $('s_id').value = s.id; $('s_title').value = s.title || ''; $('s_slug').value = s.slug || ''; $('s_genreId').innerHTML = genreOptions(s.genreId); $('s_genreId').value = s.genreId || '';
    $('s_titleAr').value = s.titleAr || ''; $('s_titleEn').value = s.titleEn || ''; $('s_synopsisAr').value = s.synopsisAr || ''; $('s_synopsisEn').value = s.synopsisEn || ''; { const L = s.sourceLinks || {}; $('s_sourceLinks').innerHTML = s.sourceLinks ? 'Source: ' + esc(L.resolution || '') + ' ' + esc(L.size || '') + ' ' + '' : ''; }
    $('s_tagline').value = s.tagline || ''; $('s_synopsis').value = s.synopsis || ''; $('s_coverImageUrl').value = s.coverImageUrl || ''; $('s_heroImageUrl').value = s.heroImageUrl || ''; $('s_trailerUrl').value = s.trailerUrl || '';
    $('s_releaseYear').value = s.releaseYear ?? ''; $('s_totalEpisodes').value = s.totalEpisodes ?? 0; $('s_totalSeasons').value = s.totalSeasons ?? 1; $('s_language').value = s.language || 'en';
    // Nuclear audit D-A6: the declared count stays the operator's number, and the
    // uploaded count sits beside it so a declared 50 with 3 rows is visible here
    // instead of only in the app.
    { const up = Number(s.episodeCount || 0); const declared = Number(s.totalEpisodes || 0); const hint = $('s_totalEpisodes_hint');
      hint.textContent = s.id ? (up === declared ? `${up} uploaded` : `${up} uploaded — differs from declared`) : '';
      hint.style.color = s.id && up !== declared ? 'var(--danger)' : ''; }
    $('s_ratingAvg').value = s.ratingAvg ?? ''; $('s_rankScore').value = s.rankScore ?? ''; $('s_sortOrder').value = s.sortOrder ?? 0;
    $('s_tags').value = (s.tags || []).join(', '); $('s_dubLanguages').value = (s.dubLanguages || []).join(', ');
    $('s_isVipOnly').checked = !!s.isVipOnly; $('s_isExclusive').checked = !!s.isExclusive; $('s_isNew').checked = !!s.isNew; $('s_isHot').checked = !!s.isHot; $('s_isCompleted').checked = !!s.isCompleted; $('s_isFeatured').checked = !!s.isFeatured; $('s_isDubbed').checked = !!s.isDubbed;
    $('seriesFormTitle').textContent = 'Edit Series'; window.scrollTo({top:0,behavior:'smooth'}); }
  if (dl) { if (!(await confirmDialog('Delete series', '*Delete* this series and *all its episodes*?', 'Delete', true))) return; try { await del('/series/' + encodeURIComponent(dl.dataset.delSeries)); toast('Series deleted'); loadSeriesSection(); } catch (err) { toast(err.message, true); } }
});

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'series', title: 'Series', nav: 2, load: loadSeriesSection });
