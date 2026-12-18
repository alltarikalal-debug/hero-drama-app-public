/* ---------- FAQ (WS3) ---------- */
const FQ = { items: [], locales: [] };

async function fqLoadLocales() {
  if (FQ.locales.length) return;
  const r = await get('/locales');
  FQ.locales = (r.items || []).filter((l) => l.isActive);
  const options = FQ.locales.map((l) => `<option value="${esc(l.code)}">${esc(l.name)} (${esc(l.code)})</option>`).join('');
  $('fq_locale').innerHTML = options;
  $('fq_filter').innerHTML = '<option value="">All languages</option>' + options;
  const def = FQ.locales.find((l) => l.default) || FQ.locales[0];
  if (def) $('fq_locale').value = def.code;
}

async function fqLoad() {
  const locale = $('fq_filter').value;
  const r = await get('/faqs' + (locale ? '?locale=' + encodeURIComponent(locale) : ''));
  FQ.items = r.items || [];
  $('fq_rows').innerHTML = FQ.items.map((f) => `<tr>
    <td>${esc(f.sortOrder)}</td><td>${esc(f.locale)}</td>
    <td dir="auto"><strong>${esc(f.q)}</strong></td>
    <td dir="auto" class="small">${esc((f.a || '').slice(0, 160))}${(f.a || '').length > 160 ? '…' : ''}</td>
    <td>${f.isActive ? '<span class="badge free">Shown</span>' : '<span class="badge">Hidden</span>'}</td>
    <td class="row"><button class="btn secondary small" type="button" data-fq-edit="${esc(f.id)}">Edit</button>
      <button class="btn danger small" type="button" data-fq-del="${esc(f.id)}">Delete</button></td>
  </tr>`).join('') || '<tr><td colspan="6" class="muted">No questions yet.</td></tr>';
}

function fqReset() {
  $('fq_form').reset();
  $('fq_id').value = '';
  $('fq_sortOrder').value = 0;
  $('fq_isActive').checked = true;
  $('fq_formTitle').textContent = 'New question';
  const def = FQ.locales.find((l) => l.default) || FQ.locales[0];
  if (def) $('fq_locale').value = def.code;
}

async function loadFaqsScreen() {
  await fqLoadLocales();
  await fqLoad();
}

$('fq_filter').addEventListener('change', () => { fqLoad().catch((e) => toast(e.message, true)); });
$('fq_reset').addEventListener('click', fqReset);

$('fq_form').addEventListener('submit', async (e) => {
  e.preventDefault();
  const body = {
    locale: $('fq_locale').value,
    q: $('fq_q').value.trim(),
    a: $('fq_a').value.trim(),
    sortOrder: Number($('fq_sortOrder').value) || 0,
    isActive: $('fq_isActive').checked,
  };
  try {
    const id = $('fq_id').value;
    if (id) await patch('/faqs/' + encodeURIComponent(id), body);
    else await post('/faqs', body);
    await fqLoad();
    fqReset();
    $('fq_msg').textContent = '✓ Saved';
    $('fq_msg').style.color = 'var(--ok)';
  } catch (err) {
    $('fq_msg').textContent = 'Failed: ' + err.message;
    $('fq_msg').style.color = 'var(--danger)';
  }
});

$('fq_rows').addEventListener('click', async (e) => {
  const ed = e.target.closest('[data-fq-edit]');
  const dl = e.target.closest('[data-fq-del]');
  if (ed) {
    const f = FQ.items.find((x) => x.id === ed.dataset.fqEdit);
    if (!f) return;
    $('fq_id').value = f.id;
    $('fq_locale').value = f.locale;
    $('fq_q').value = f.q || '';
    $('fq_a').value = f.a || '';
    $('fq_sortOrder').value = f.sortOrder || 0;
    $('fq_isActive').checked = !!f.isActive;
    $('fq_formTitle').textContent = 'Edit question';
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }
  if (dl) {
    if (!confirm('Delete this question?')) return;
    try { await del('/faqs/' + encodeURIComponent(dl.dataset.fqDel)); await fqLoad(); toast('Question deleted'); }
    catch (err) { toast(err.message, true); }
  }
});

// The shell builds the nav from this registration (title is optional there and
// falls back to a label derived from the id), so the screen must not add its own
// nav button — that would be a duplicate entry.
HD.register({ id: 'faqs', title: 'FAQ', load: loadFaqsScreen });

