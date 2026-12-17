/* ---------- Pages & footer links (WS3) ---------- */
const PG = { items: [], links: [], locales: [] };

async function pgLoadLocales() {
  if (PG.locales.length) return;
  const r = await get('/locales');
  PG.locales = r.items || [];
  const options = PG.locales.filter((l) => l.isActive)
    .map((l) => `<option value="${esc(l.code)}">${esc(l.name)} (${esc(l.code)})</option>`).join('');
  $('pg_locale').innerHTML = options;
  $('fl_locale').innerHTML = options;
  const def = PG.locales.find((l) => l.default) || PG.locales[0];
  if (def) { $('pg_locale').value = def.code; $('fl_locale').value = def.code; }
}

async function pgLoadPages() {
  const r = await get('/pages');
  PG.items = r.items || [];
  $('pg_rows').innerHTML = PG.items.map((p) => `<tr>
    <td><code>${esc(p.slug)}</code></td><td>${esc(p.locale)}</td>
    <td dir="auto">${esc(p.title)}</td>
    <td>${p.isActive ? '<span class="badge free">Published</span>' : '<span class="badge">Hidden</span>'}</td>
    <td>${esc(p.sortOrder)}</td>
    <td class="row"><button class="btn secondary small" type="button" data-pg-edit="${esc(p.id)}">Edit</button>
      <button class="btn danger small" type="button" data-pg-del="${esc(p.id)}">Delete</button></td>
  </tr>`).join('') || '<tr><td colspan="6" class="muted">No pages yet.</td></tr>';
}

async function pgLoadLinks() {
  const r = await get('/footer-links');
  PG.links = r.items || [];
  $('fl_rows').innerHTML = PG.links.map((l) => `<tr>
    <td dir="auto">${esc(l.label)}</td><td><code>${esc(l.url)}</code></td><td>${esc(l.section)}</td>
    <td>${esc(l.locale)}</td><td>${esc(l.sortOrder)}</td>
    <td>${l.isActive ? '<span class="badge free">Shown</span>' : '<span class="badge">Hidden</span>'}</td>
    <td><button class="btn danger small" type="button" data-fl-del="${esc(l.id)}">Delete</button></td>
  </tr>`).join('') || '<tr><td colspan="7" class="muted">No footer links yet.</td></tr>';
}

function pgReset() {
  $('pg_form').reset();
  $('pg_id').value = '';
  $('pg_sortOrder').value = 0;
  $('pg_isActive').checked = true;
  $('pg_formTitle').textContent = 'New page';
}

function pgFill(p) {
  $('pg_id').value = p.id;
  $('pg_slug').value = p.slug || '';
  $('pg_locale').value = p.locale || 'ar';
  $('pg_title').value = p.title || '';
  $('pg_body').value = p.body || '';
  $('pg_sortOrder').value = p.sortOrder || 0;
  $('pg_isActive').checked = !!p.isActive;
  const seo = p.seo || {};
  $('pg_seoTitle').value = seo.title || '';
  $('pg_seoDescription').value = seo.description || '';
  $('pg_seoKeywords').value = (seo.keywords || []).join(', ');
  $('pg_seoImageUrl').value = seo.imageUrl || '';
  $('pg_seoCanonical').value = seo.canonical || '';
  $('pg_seoNoindex').checked = !!seo.noindex;
  $('pg_formTitle').textContent = 'Edit page — ' + p.slug + ' (' + p.locale + ')';
  window.scrollTo({ top: 0, behavior: 'smooth' });
}

async function loadPagesScreen() {
  await pgLoadLocales();
  await Promise.all([pgLoadPages(), pgLoadLinks()]);
}

$('pg_reset').addEventListener('click', pgReset);

$('pg_form').addEventListener('submit', async (e) => {
  e.preventDefault();
  const body = {
    slug: $('pg_slug').value.trim().toLowerCase(),
    locale: $('pg_locale').value,
    title: $('pg_title').value.trim(),
    body: $('pg_body').value,
    sortOrder: Number($('pg_sortOrder').value) || 0,
    isActive: $('pg_isActive').checked,
    seoTitle: $('pg_seoTitle').value.trim(),
    seoDescription: $('pg_seoDescription').value.trim(),
    seoKeywords: $('pg_seoKeywords').value.trim(), // comma separated; the admin guard refuses arrays here
    seoImageUrl: $('pg_seoImageUrl').value.trim(),
    seoCanonical: $('pg_seoCanonical').value.trim(),
    seoNoindex: $('pg_seoNoindex').checked,
  };
  try {
    const id = $('pg_id').value;
    if (id) await patch('/pages/' + encodeURIComponent(id), body);
    else await post('/pages', body);
    await pgLoadPages();
    pgReset();
    $('pg_msg').textContent = '✓ Saved';
    $('pg_msg').style.color = 'var(--ok)';
    toast('Page saved');
  } catch (err) {
    $('pg_msg').textContent = 'Failed: ' + err.message;
    $('pg_msg').style.color = 'var(--danger)';
  }
});

$('pg_rows').addEventListener('click', async (e) => {
  const ed = e.target.closest('[data-pg-edit]');
  const dl = e.target.closest('[data-pg-del]');
  if (ed) { const p = PG.items.find((x) => x.id === ed.dataset.pgEdit); if (p) pgFill(p); }
  if (dl) {
    if (!confirm('Delete this page? The app will answer 404 for it.')) return;
    try { await del('/pages/' + encodeURIComponent(dl.dataset.pgDel)); await pgLoadPages(); toast('Page deleted'); }
    catch (err) { toast(err.message, true); }
  }
});

$('fl_form').addEventListener('submit', async (e) => {
  e.preventDefault();
  try {
    await post('/footer-links', {
      label: $('fl_label').value.trim(),
      url: $('fl_url').value.trim(),
      section: $('fl_section').value.trim() || 'site',
      locale: $('fl_locale').value,
      sortOrder: Number($('fl_sortOrder').value) || 0,
      isActive: $('fl_isActive').checked,
    });
    $('fl_form').reset();
    $('fl_sortOrder').value = 0;
    $('fl_isActive').checked = true;
    await pgLoadLinks();
    $('fl_msg').textContent = '✓ Added';
    $('fl_msg').style.color = 'var(--ok)';
  } catch (err) {
    $('fl_msg').textContent = 'Failed: ' + err.message;
    $('fl_msg').style.color = 'var(--danger)';
  }
});

$('fl_rows').addEventListener('click', async (e) => {
  const b = e.target.closest('[data-fl-del]');
  if (!b) return;
  if (!confirm('Delete this footer link?')) return;
  try { await del('/footer-links/' + encodeURIComponent(b.dataset.flDel)); await pgLoadLinks(); toast('Link deleted'); }
  catch (err) { toast(err.message, true); }
});

// The shell builds the nav from this registration (title is optional there and
// falls back to a label derived from the id), so the screen must not add its own
// nav button — that would be a duplicate entry.
HD.register({ id: 'pages', title: 'Pages & Footer', load: loadPagesScreen });

