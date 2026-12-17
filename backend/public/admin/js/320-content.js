/* ---------- Content & CMS: publishing windows, SEO, translations (WS3) ---------- */
const CT = { series: [], locales: [], current: null, translations: [] };

// The dashboard speaks the operator's own timezone; the API stores UTC.
function ctToLocalInput(iso) {
  if (!iso) return '';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  return new Date(d.getTime() - d.getTimezoneOffset() * 60000).toISOString().slice(0, 16);
}
function ctToIso(value) {
  if (!value) return null;
  const d = new Date(value);
  return Number.isNaN(d.getTime()) ? null : d.toISOString();
}
function ctFmt(iso) {
  if (!iso) return '—';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return esc(iso);
  return esc(d.toLocaleString()) + '<div class="muted small">' + esc(iso) + '</div>';
}
function ctStateBadge(state) {
  const map = { live: ['free', 'Live'], scheduled: ['vip', 'Scheduled'], expired: ['', 'Hidden'], inactive: ['', 'Inactive'] };
  const [cls, label] = map[(state && state.reason) || 'live'] || ['', 'Unknown'];
  return `<span class="badge ${cls}">${label}</span>`;
}

async function ctLoadSeries() {
  const q = $('ct_q').value.trim();
  const r = await get('/content/series' + (q ? '?q=' + encodeURIComponent(q) : ''));
  CT.series = r.items || [];
  $('ct_rows').innerHTML = CT.series.map((s) => `<tr>
    <td>${s.coverImageUrl ? `<img class="thumb" src="${esc(s.coverImageUrl)}" alt="">` : ''}</td>
    <td><strong>${esc(s.title)}</strong><div class="muted small"><code>${esc(s.slug)}</code>${s.titleAr ? ' · <span dir="rtl">' + esc(s.titleAr) + '</span>' : ''}</div></td>
    <td>${ctStateBadge(s.state)}</td>
    <td class="small">${ctFmt(s.publishedAt)}</td>
    <td class="small">${ctFmt(s.unpublishedAt)}</td>
    <td class="small">${s.seo && s.seo.title ? '✓' : '<span class="muted">—</span>'}</td>
    <td><button class="btn secondary small" type="button" data-ct-edit="${esc(s.id)}">Edit</button></td>
  </tr>`).join('') || '<tr><td colspan="7" class="muted">No series found.</td></tr>';
}

async function ctLoadLocales() {
  if (CT.locales.length) return;
  const r = await get('/locales');
  CT.locales = r.items || [];
  $('ct_trLocale').innerHTML = CT.locales.filter((l) => l.isActive).map((l) => `<option value="${esc(l.code)}">${esc(l.name)} (${esc(l.code)})${l.default ? ' — default' : ''}</option>`).join('');
  const nonDefault = CT.locales.find((l) => l.isActive && !l.default);
  if (nonDefault) $('ct_trLocale').value = nonDefault.code;
}

function ctShowEditor() {
  const s = CT.current;
  if (!s) return;
  $('ct_id').value = s.id;
  $('ct_editorTitle').textContent = 'Publishing & SEO — ' + s.title;
  $('ct_editorHint').textContent = 'Times use your device timezone (' + Intl.DateTimeFormat().resolvedOptions().timeZone + ').';
  $('ct_isActive').checked = !!s.isActive;
  $('ct_publishedAt').value = ctToLocalInput(s.publishedAt);
  $('ct_unpublishedAt').value = ctToLocalInput(s.unpublishedAt);
  const seo = s.seo || {};
  $('ct_seoTitle').value = seo.title || '';
  $('ct_seoDescription').value = seo.description || '';
  $('ct_seoKeywords').value = (seo.keywords || []).join(', ');
  $('ct_seoImageUrl').value = seo.imageUrl || '';
  $('ct_seoCanonical').value = seo.canonical || '';
  $('ct_seoNoindex').checked = !!seo.noindex;
  ctStateLine(s);
  ctLoadTranslations();
}

function ctStateLine(s) {
  const st = s.state || {};
  const text = st.visible ? 'Visible in the app now.' : `Not visible now (${st.reason}).`;
  $('ct_stateLine').textContent = text;
}

async function ctLoadTranslations() {
  const s = CT.current;
  if (!s) return;
  const locale = $('ct_trLocale').value;
  const r = await get('/content/translations?entity=series&entityId=' + encodeURIComponent(s.id) + '&locale=' + encodeURIComponent(locale));
  CT.translations = r.items || [];
  const mine = {};
  CT.translations.forEach((t) => { if (t.locale === locale) mine[t.field] = t.value; });
  $('ct_trTitle').value = mine.title || '';
  $('ct_trSynopsis').value = mine.synopsis || '';
  $('ct_trRows').innerHTML = CT.translations.length ? CT.translations.map((t) => `<tr>
      <td>${esc(t.locale)}</td><td>${esc(t.field)}</td><td dir="auto">${esc(t.value)}</td>
      <td><button class="btn danger small" type="button" data-ct-tr-del="${esc(t.id)}">Delete</button></td>
    </tr>`).join('') : '<tr><td colspan="4" class="muted">No translations for this series yet.</td></tr>';
  const res = r.resolved || { fields: {} };
  const title = res.fields && res.fields.title;
  if (title) {
    $('ct_trPreview').textContent = title.fallback
      ? `For ${locale}: no translation, the app shows “${title.value || ''}” (from ${title.source}).`
      : `For ${locale}: “${title.value || ''}” (translation).`;
  }
}

async function loadContentScreen() {
  await ctLoadLocales();
  await ctLoadSeries();
}

$('ct_reload').addEventListener('click', () => { ctLoadSeries().catch((e) => toast(e.message, true)); });
$('ct_q').addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); ctLoadSeries().catch((err) => toast(err.message, true)); } });

$('ct_rows').addEventListener('click', (e) => {
  const b = e.target.closest('[data-ct-edit]');
  if (!b) return;
  CT.current = CT.series.find((s) => s.id === b.dataset.ctEdit) || null;
  ctShowEditor();
});

$('ct_form').addEventListener('submit', async (e) => {
  e.preventDefault();
  const id = $('ct_id').value;
  if (!id) return toast('Pick a series first', true);
  const body = {
    isActive: $('ct_isActive').checked,
    publishedAt: ctToIso($('ct_publishedAt').value),
    unpublishedAt: ctToIso($('ct_unpublishedAt').value),
    // Flat SEO fields: the admin write guard refuses nested objects for keys
    // that are not JSON columns.
    seoTitle: $('ct_seoTitle').value.trim(),
    seoDescription: $('ct_seoDescription').value.trim(),
    seoKeywords: $('ct_seoKeywords').value.trim(), // comma separated; the admin guard refuses arrays here
    seoImageUrl: $('ct_seoImageUrl').value.trim(),
    seoCanonical: $('ct_seoCanonical').value.trim(),
    seoNoindex: $('ct_seoNoindex').checked,
  };
  try {
    const r = await patch('/content/series/' + encodeURIComponent(id), body);
    CT.current = r.series;
    ctShowEditor();
    await ctLoadSeries();
    $('ct_msg').textContent = '✓ Saved';
    $('ct_msg').style.color = 'var(--ok)';
    toast('Content saved');
  } catch (err) {
    $('ct_msg').textContent = 'Failed: ' + err.message;
    $('ct_msg').style.color = 'var(--danger)';
  }
});

$('ct_trLocale').addEventListener('change', () => { ctLoadTranslations().catch((e) => toast(e.message, true)); });

$('ct_trSave').addEventListener('click', async () => {
  const s = CT.current;
  if (!s) return toast('Pick a series first', true);
  const locale = $('ct_trLocale').value;
  const fields = [
    { field: 'title', value: $('ct_trTitle').value.trim() },
    { field: 'synopsis', value: $('ct_trSynopsis').value.trim() },
  ];
  try {
    for (const f of fields) {
      await api('/content/translations', { method: 'PUT', body: JSON.stringify({ entity: 'series', entityId: s.id, field: f.field, locale, value: f.value }) });
    }
    await ctLoadTranslations();
    $('ct_trMsg').textContent = '✓ Saved';
    $('ct_trMsg').style.color = 'var(--ok)';
  } catch (err) {
    $('ct_trMsg').textContent = 'Failed: ' + err.message;
    $('ct_trMsg').style.color = 'var(--danger)';
  }
});

$('ct_trRows').addEventListener('click', async (e) => {
  const b = e.target.closest('[data-ct-tr-del]');
  if (!b) return;
  if (!confirm('Delete this translation? The app falls back to Arabic/English.')) return;
  try { await del('/content/translations/' + encodeURIComponent(b.dataset.ctTrDel)); await ctLoadTranslations(); toast('Translation deleted'); }
  catch (err) { toast(err.message, true); }
});

$('ct_langAdd').addEventListener('click', async () => {
  const code = $('ct_langCode').value.trim().toLowerCase();
  const name = $('ct_langName').value.trim();
  if (!code || !name) return toast('A language code and a name are required', true);
  try {
    await post('/locales', { code, name, dir: $('ct_langDir').value });
    CT.locales = [];
    await ctLoadLocales();
    $('ct_trLocale').value = code;
    await ctLoadTranslations();
    $('ct_langMsg').textContent = '✓ Added';
    $('ct_langMsg').style.color = 'var(--ok)';
    $('ct_langCode').value = ''; $('ct_langName').value = '';
  } catch (err) {
    $('ct_langMsg').textContent = 'Failed: ' + err.message;
    $('ct_langMsg').style.color = 'var(--danger)';
  }
});

// WS0: this screen registers itself; the shell and core never list it.
// The shell builds the nav from this registration (title is optional there and
// falls back to a label derived from the id), so the screen must not add its own
// nav button — that would be a duplicate entry.
HD.register({ id: 'content', title: 'Content & CMS', load: loadContentScreen });

