'use strict';
/* ---------- Operations ---------- */
/* Five cards, each loaded from its own endpoint so one failing check cannot blank
   the others: an Operations screen that says "the storage read failed" is useful,
   and one that says nothing at all is what this screen exists to replace. */
const opsState = { storage: null, classification: null };

function opsErr(where, e) {
  const el = $(where);
  if (el) el.innerHTML = `<span class="muted">Could not load: ${esc(e && e.message ? e.message : 'unknown error')}</span>`;
}

async function opsLoadStats() {
  try {
    const d = await get('/ops/stats?days=' + encodeURIComponent($('opsDays').value || '14'));
    const t = d.today;
    $('opsStats').innerHTML = [
      ['Page views today', t.views], ['Series clicks today', t.clicks], ['Signups today', t.signups],
      ['Waitlist total', d.waitlist.total], ['Series published', d.library.seriesOnSite],
      ['Playable episodes', d.library.episodesPlayable], ['Series in the library', d.library.seriesTotal],
    ].map(([k, v]) => `<div class="stat"><div class="num">${fmtNum(v)}</div><div class="lbl">${esc(k)}</div></div>`).join('');
    $('opsDaily').innerHTML = d.daily.slice().reverse().map((r) => `<tr><td>${esc(r.day)}</td><td>${fmtNum(r.views)}</td><td>${fmtNum(r.clicks)}</td><td>${fmtNum(r.signups)}</td></tr>`).join('')
      || emptyState(4, 'Nothing recorded yet', 'The counters fill in as people visit the site and sign up.');
    const kinds = (d.waitlist.byKind || []).map((k) => `${esc(k.kind)}: ${fmtNum(k.n)}`).join(' · ');
    const sources = (d.waitlist.bySource || []).map((s) => `${esc(s.source)}: ${fmtNum(s.n)}`).join(' · ');
    $('opsWaitlist').innerHTML = `<div><strong>Waitlist</strong> ${fmtNum(d.waitlist.total)} — ${kinds || 'no rows'}</div><div class="muted" style="margin-top:4px">Where they came from: ${sources || 'no rows'}</div>`;
  } catch (e) { opsErr('opsStats', e); }
}

async function opsDownloadCsv() {
  try {
    const res = await fetch('/api/v1/admin/interest.csv', { headers: { 'X-Admin-Token': token() } });
    if (!res.ok) throw new Error('the server answered HTTP ' + res.status);
    const blob = await res.blob();
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = 'waitlist-' + new Date().toISOString().slice(0, 10) + '.csv';
    document.body.appendChild(a); a.click(); a.remove();
    setTimeout(() => URL.revokeObjectURL(a.href), 4000);
    toast('Waitlist downloaded');
  } catch (e) { toast(e.message, true); }
}

function opsStorageRows() {
  const d = opsState.storage; if (!d) return;
  const onlyNotLive = $('opsOnlyNotLive').checked;
  const need = $('opsMissingFilter').value;
  const q = $('opsSearch').value.trim().toLowerCase();
  const rows = (d.items || []).filter((r) => {
    if (onlyNotLive && r.live) return false;
    if (need && !(r.missing || []).some((m) => m.toLowerCase().includes(need))) return false;
    if (q && !((r.title || '') + ' ' + r.slug).toLowerCase().includes(q)) return false;
    return true;
  });
  $('opsStorageRows').innerHTML = rows.map((r) => {
    // Five columns. The numbers that used to be four columns sit in one cell as
    // four short lines, because eleven columns in this width pushed the Import
    // button off the right edge - and a screen whose action you cannot see is
    // not a screen.
    const missing = (r.missing || []).length
      ? (r.missing || []).map((m) => {
        // Short label on the badge, the server's own sentence in the tooltip: at
        // 1280 the long one wrapped to six lines and made the row unreadable.
        const short = m === 'nothing in storage under this slug' ? 'not in storage' : m;
        return `<span class="badge" title="${esc(m)}">${esc(short)}</span>`;
      }).join(' ')
      : '<span class="muted">nothing missing</span>';
    const store = d.summary.configured
      ? `${fmtNum(r.storage.videos)}v · ${fmtNum(r.storage.subs)}s · ${fmtNum(r.storage.covers)}c`
      : 'storage not configured';
    const qState = r.queue ? `<div class="muted small">${esc(r.queue.status)}${r.queue.result ? ': ' + esc(String(r.queue.result).slice(0, 60)) : ''}</div>` : '';
    const disabled = r.queue && (r.queue.status === 'queued' || r.queue.status === 'running');
    return `<tr>
      <td><strong>${esc(r.title || r.slug)}</strong><div class="muted small"><code>${esc(r.slug)}</code></div><div class="muted small">${esc(r.genreName || 'no genre')} · ${esc(r.country || 'no country')}</div><div style="margin-top:4px">${qState}<button class="btn secondary small" data-ops-import="${esc(r.slug)}" ${disabled ? 'disabled' : ''}>Import</button></div></td>
      <td>${r.live ? '<span class="badge">live</span>' : '<span class="muted">not live</span>'}</td>
      <td style="max-width:190px">${missing}${r.disagrees ? `<div class="muted small" style="color:var(--danger)">${esc(r.disagrees)}</div>` : ''}</td>
      <td class="small" style="white-space:nowrap">
        <div>${fmtNum(r.episodes.playable)} of ${fmtNum(r.episodes.rows)} playable${r.episodes.declared && r.episodes.declared !== r.episodes.rows ? ` (declared ${fmtNum(r.episodes.declared)})` : ''}</div>
        <div>${fmtNum(r.subtitles.langs)} subtitle lang${r.subtitles.episodes ? `, on ${fmtNum(r.subtitles.episodes)} ep` : ''}</div>
        <div>cover ${r.cover ? 'yes' : 'no'}</div>
        <div class="muted">storage ${store}</div>
      </td>
    </tr>`;
  }).join('') || emptyState(4, 'No series match', 'Change the filters, or re-read the bucket if a delivery just landed.');
  const only = (d.storageOnly || []);
  $('opsStorageOnly').innerHTML = only.length
    ? `<strong>${only.length} slug(s) in storage with no series row</strong> — the delivery nobody imported:<table style="margin-top:6px"><thead><tr><th>Slug</th><th>Videos</th><th>Subs</th><th>Cover</th><th></th></tr></thead><tbody>${only.map((s) => `<tr><td><code>${esc(s.slug)}</code></td><td>${fmtNum(s.videos)}</td><td>${fmtNum(s.subs)}</td><td>${fmtNum(s.covers)}</td><td><button class="btn secondary small" data-ops-import="${esc(s.slug)}" ${s.queue && (s.queue.status === 'queued' || s.queue.status === 'running') ? 'disabled' : ''}>Import</button></td></tr>`).join('')}</tbody></table>`
    : '<span class="muted">Every slug in storage has a series row.</span>';
}

function opsStorageLine(d) {
  const s = d.summary;
  if (!s.configured) { $('opsStorageLine').innerHTML = `<span style="color:var(--danger)">Storage is not configured${s.missingEnv && s.missingEnv.length ? ' — missing ' + esc(s.missingEnv.join(', ')) : ''}. Nothing can be compared until it is.</span>`; return; }
  $('opsStorageLine').innerHTML = `Bucket <strong>${esc(s.bucket || s.provider)}</strong> · ${fmtNum(s.keysRead)} key(s) read${s.truncated ? ' (truncated)' : ''} · ${fmtNum(s.videoFolders)} video folder(s), ${fmtNum(s.subtitleFolders)} subtitle, ${fmtNum(s.coverFolders)} cover · ${fmtNum((d.items || []).filter((r) => r.live).length)} of ${fmtNum((d.items || []).length)} series live${s.error ? ` · <span style="color:var(--danger)">read failed: ${esc(s.error)}</span>` : ''}${d.cached ? ' · cached' : ''}`;
}

async function opsLoadStorage(refresh) {
  try {
    $('opsStorageLine').textContent = 'Reading the bucket…';
    const d = await get('/ops/storage' + (refresh ? '?refresh=1' : ''));
    opsState.storage = d;
    opsStorageLine(d); opsStorageRows();
  } catch (e) { opsState.storage = null; opsErr('opsStorageLine', e); $('opsStorageRows').innerHTML = ''; }
}

function opsClassRows() {
  const d = opsState.classification; if (!d) return;
  const f = $('opsClassFilter').value;
  const q = $('opsClassSearch').value.trim().toLowerCase();
  const rows = (d.items || []).filter((s) => {
    if (f === 'genre' && !s.missingGenre) return false;
    if (f === 'country' && !s.missingCountry) return false;
    if (f === 'both' && !(s.missingGenre && s.missingCountry)) return false;
    if (q && !((s.title || '') + ' ' + (s.titleZh || '') + ' ' + s.slug).toLowerCase().includes(q)) return false;
    return true;
  });
  const genreOpts = (sel) => ['<option value="">— none —</option>'].concat((d.genres || []).map((g) => `<option value="${esc(g.id)}" ${g.id === sel ? 'selected' : ''}>${esc(g.name)}${g.nameZh ? ' ' + esc(g.nameZh) : ''}</option>`)).join('');
  const countryOpts = (sel) => ['<option value="">— none —</option>'].concat((d.countries || []).map((c) => `<option value="${esc(c.code)}" ${c.code === sel ? 'selected' : ''}>${esc(c.name)} (${esc(c.code)})</option>`)).join('');
  $('opsClassRows').innerHTML = rows.slice(0, 400).map((s) => `<tr data-class-row="${esc(s.id)}">
      <td><strong>${esc(s.title || s.slug)}</strong><div class="muted small"><code>${esc(s.slug)}</code>${s.titleZh ? ' · ' + esc(s.titleZh) : ''}</div></td>
      <td><select data-class-genre="${esc(s.id)}" style="max-width:220px">${genreOpts(s.genreId || '')}</select>${s.missingGenre ? '<div class="muted small" style="color:var(--danger)">no genre</div>' : ''}</td>
      <td><select data-class-country="${esc(s.id)}" style="max-width:220px">${countryOpts(s.country || '')}</select>${s.missingCountry ? '<div class="muted small" style="color:var(--danger)">no country</div>' : ''}</td>
      <td><button class="btn secondary small" data-class-save="${esc(s.id)}">Save</button></td>
    </tr>`).join('') || emptyState(4, 'Nothing to fill in', 'Every series has a genre and a country.');
  if (rows.length > 400) $('opsClassRows').innerHTML += `<tr><td colspan="4" class="muted small">Showing 400 of ${rows.length}; narrow the filter to see the rest.</td></tr>`;
}

async function opsLoadClassification() {
  try {
    const d = await get('/ops/classification');
    opsState.classification = d;
    const c = d.counts;
    // Three zeroes are arithmetic, not an answer. When there is nothing to fix the
    // line says so in a sentence; the gaps are named only when there are gaps.
    if (!c.noGenre && !c.noCountry) {
      $('opsClassCounts').textContent = `Every one of the ${fmtNum(c.total)} series has a genre and a country.`;
    } else {
      const bits = [];
      if (c.noGenre) bits.push(`${fmtNum(c.noGenre)} of ${fmtNum(c.total)} have no genre`);
      if (c.noCountry) bits.push(`${fmtNum(c.noCountry)} of ${fmtNum(c.total)} have no country`);
      if (c.both) bits.push(`${fmtNum(c.both)} have neither`);
      $('opsClassCounts').innerHTML = esc(bits.join(' · ')) + '. A series with no genre never appears under a genre chip on the site.';
    }
    opsClassRows();
  } catch (e) { opsErr('opsClassCounts', e); }
}

async function opsSaveClass(id, btn) {
  const g = document.querySelector(`[data-class-genre="${CSS.escape(id)}"]`);
  const c = document.querySelector(`[data-class-country="${CSS.escape(id)}"]`);
  if (!g || !c) return;
  btn.disabled = true;
  try {
    await patch('/series/' + encodeURIComponent(id), { genreId: g.value || null, country: c.value || null });
    toast('Saved');
    await opsLoadClassification();
  } catch (e) { toast(e.message, true); btn.disabled = false; }
}

async function opsLoadUploads() {
  try {
    const d = await get('/ops/uploads?limit=100');
    const t = d.today || {};
    $('opsUploadsLine').innerHTML = `Today: ${fmtNum(t.media)} media row(s), ${fmtNum(t.imports)} import result(s), ${fmtNum(t.reported)} reported import(s), ${t.logLines == null ? '<span style="color:var(--danger)">access log unreadable</span>' : fmtNum(t.logLines) + ' log line(s) read'}.`;
    $('opsUploadRows').innerHTML = (d.items || []).map((r) => `<tr><td>${esc(String(r.at || '').slice(0, 10))}<div class="muted small">${esc(String(r.at || '').slice(11, 19))}</div></td><td>${esc(r.source)}<div class="muted small">${esc(r.who || '—')}</div></td><td><code>${esc(r.what || '')}</code></td><td>${esc(r.where || r.detail || '')}</td></tr>`).join('')
      || emptyState(4, 'Nothing arrived', 'Uploads and imports appear here as they happen.');
    $('opsUploadLog').textContent = (d.log && d.log.length) ? d.log.join('\n') : 'The supplier access log could not be read from this server (' + ((d.sources && d.sources.log && d.sources.log.path) || '') + ').';
  } catch (e) { opsErr('opsUploadsLine', e); }
}

async function opsLoadHealth() {
  try {
    const d = await get('/ops/health');
    $('opsHealthLine').innerHTML = d.ok ? '<span class="badge">all checks pass</span>' : '<span style="color:var(--danger)">something needs a look</span>';
    $('opsHealth').innerHTML = (d.checks || []).map((c) => `<div class="mrow"><div><strong>${esc(c.label)}</strong><div class="muted small">${esc(c.detail || '')}</div></div><div>${c.ok ? '<span class="badge">ok</span>' : '<span class="badge" style="color:var(--danger)">check</span>'}</div></div>`).join('');
    const coin = (d.checks || []).find((c) => c.id === 'coins');
    if (coin && coin.extra && (coin.extra.worst || []).length) {
      $('opsHealth').innerHTML += `<div class="table-scroll" style="margin-top:8px"><table><thead><tr><th>Account</th><th>Balance</th><th>Ledger</th><th>Difference</th></tr></thead><tbody>${coin.extra.worst.map((w) => `<tr><td>${esc(w.name || w.id)}</td><td>${fmtNum(w.balance)}</td><td>${fmtNum(w.ledger)}</td><td>${fmtDelta(w.delta)}</td></tr>`).join('')}</tbody></table></div>`;
    }
    await opsLoadQueue();
  } catch (e) { opsErr('opsHealthLine', e); }
}

async function opsLoadQueue() {
  try {
    const d = await get('/ops/imports?limit=20');
    const hb = d.heartbeat;
    const alive = d.alive ? `<span class="badge">importer alive</span> last drain ${fmtNum(hb.ageSeconds)}s ago` : '<span style="color:var(--danger)">no importer heartbeat in the last 10 minutes</span>';
    const rows = (d.items || []).map((r) => `<tr><td><code>${esc(r.seriesSlug)}</code></td><td>${esc(r.status)}</td><td>${esc(r.requestedBy)}</td><td>${esc(String(r.requestedAt || '').slice(0, 10))}<div class="muted small">${esc(String(r.requestedAt || '').slice(11, 19))}</div></td><td>${esc(r.result || '')}</td></tr>`).join('');
    $('opsImportQueue').innerHTML = `<div>${alive} · ${fmtNum(d.counts.queued)} queued, ${fmtNum(d.counts.running)} running</div>` + (rows ? `<table style="margin-top:6px"><thead><tr><th>Series</th><th>Status</th><th>Asked by</th><th>When</th><th>Result</th></tr></thead><tbody>${rows}</tbody></table>` : '');
  } catch (e) { opsErr('opsImportQueue', e); }
}

async function opsImport(slug, btn) {
  btn.disabled = true;
  try {
    const r = await post('/ops/import/' + encodeURIComponent(slug), {});
    toast(r && r.queued ? 'Import queued for ' + slug : (r && r.reason) || 'Already queued');
    await Promise.all([opsLoadStorage(false), opsLoadQueue()]);
  } catch (e) { toast(e.message, true); btn.disabled = false; }
}

async function loadOps() {
  await Promise.all([opsLoadStats(), opsLoadStorage(false), opsLoadClassification(), opsLoadUploads(), opsLoadHealth()]);
}

$('opsDays').addEventListener('change', () => opsLoadStats().catch((e) => toast(e.message, true)));
$('opsWaitlistCsv').addEventListener('click', opsDownloadCsv);
$('opsStorageRefresh').addEventListener('click', () => opsLoadStorage(true).catch((e) => toast(e.message, true)));
$('opsOnlyNotLive').addEventListener('change', opsStorageRows);
$('opsMissingFilter').addEventListener('change', opsStorageRows);
$('opsSearch').addEventListener('input', opsStorageRows);
$('opsClassFilter').addEventListener('change', opsClassRows);
$('opsClassSearch').addEventListener('input', opsClassRows);
$('opsUploadsRefresh').addEventListener('click', () => opsLoadUploads().catch((e) => toast(e.message, true)));
$('opsHealthRefresh').addEventListener('click', () => opsLoadHealth().catch((e) => toast(e.message, true)));
$('opsStorageRows').addEventListener('click', (e) => { const b = e.target.closest('[data-ops-import]'); if (b) opsImport(b.dataset.opsImport, b); });
$('opsStorageOnly').addEventListener('click', (e) => { const b = e.target.closest('[data-ops-import]'); if (b) opsImport(b.dataset.opsImport, b); });
$('opsClassRows').addEventListener('click', (e) => { const b = e.target.closest('[data-class-save]'); if (b) opsSaveClass(b.dataset.classSave, b); });

/* The screen registers itself: id, nav label and slot, and the loader the shell
   calls when the nav entry opens it. */
HD.register({ id: 'ops', title: 'Operations', nav: 21, load: loadOps });
