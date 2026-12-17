'use strict';
/* ---------- Genres ---------- */
function genreOptions(sel) { return '<option value="">— none —</option>' + cache.genres.map((g) => `<option value="${esc(g.id)}" ${g.id === sel ? 'selected' : ''}>${esc(g.name)}</option>`).join(''); }
async function refreshGenres() { const r = await get('/genres'); cache.genres = r.items || []; }
async function loadGenres() {
  await refreshGenres();
  $('genreRows').innerHTML = cache.genres.map((g) => `<tr>
    <td>${g.iconUrl ? `<img class="thumb" style="width:36px;height:36px" src="${esc(g.iconUrl)}" alt="">` : ''}</td>
    <td><strong>${esc(g.name)}</strong><div class="muted small">${esc(g.description || '')}</div></td>
    <td><code>${esc(g.slug)}</code></td><td>${esc(g.sortOrder)}</td>
    <td>${g.colorHex ? `<span class="badge" style="border-color:${esc(g.colorHex)}">${esc(g.colorHex)}</span>` : ''}</td>
    <td class="row"><button class="btn secondary small" data-edit-genre="${esc(g.id)}">Edit</button><button class="btn danger small" data-del-genre="${esc(g.id)}">Delete</button></td></tr>`).join('') || emptyState(6, 'No genres yet', 'Genres group the series on the app. The first one you add appears here.', 'Add a genre', 'g_name');
}
function resetGenreForm() { $('genreForm').reset(); $('g_id').value = ''; $('genreFormTitle').textContent = 'New Genre'; }
$('genreReset').addEventListener('click', resetGenreForm);
$('genreForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  const body = { name: str('g_name'), slug: str('g_slug'), description: str('g_description') || null, iconUrl: str('g_iconUrl') || null, colorHex: str('g_colorHex') || null, sortOrder: num('g_sortOrder') || 0 };
  try { if ($('g_id').value) { await patch('/genres/' + encodeURIComponent($('g_id').value), body); toast('Genre updated'); } else { await post('/genres', body); toast('Genre created'); } resetGenreForm(); loadGenres(); }
  catch (err) { toast(err.message, true); }
});
$('genreRows').addEventListener('click', async (e) => {
  const ed = e.target.closest('[data-edit-genre]'), dl = e.target.closest('[data-del-genre]');
  if (ed) { const g = cache.genres.find((x) => x.id === ed.dataset.editGenre); if (!g) return;
    $('g_id').value = g.id; $('g_name').value = g.name || ''; $('g_slug').value = g.slug || ''; $('g_description').value = g.description || ''; $('g_iconUrl').value = g.iconUrl || ''; $('g_colorHex').value = g.colorHex || ''; $('g_sortOrder').value = g.sortOrder ?? 0; $('genreFormTitle').textContent = 'Edit Genre'; window.scrollTo({top:0,behavior:'smooth'}); }
  if (dl) { if (!(await confirmDialog('Delete genre', '*Delete* this genre?', 'Delete', true))) return; try { await del('/genres/' + encodeURIComponent(dl.dataset.delGenre)); toast('Genre deleted'); loadGenres(); } catch (err) { toast(err.message, true); } }
});

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'genres', title: 'Genres', nav: 1, load: loadGenres });
