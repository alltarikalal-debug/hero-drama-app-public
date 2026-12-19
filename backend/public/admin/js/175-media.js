/* ---------- Media Library (WS2) ----------
 * Registered with the admin shell: the shell injects screens/175-media.html,
 * then loads this file, then calls the loader when the section is opened.
 */
let mdOffset = 0;
const MD_LIMIT = 25;
let mdStorage = null;
let mdItems = [];

const mdBytes = (n) => {
  const v = Number(n) || 0;
  if (v < 1024) return v + ' B';
  if (v < 1024 * 1024) return (v / 1024).toFixed(1) + ' KB';
  return (v / 1024 / 1024).toFixed(2) + ' MB';
};

async function loadMediaSettings() {
  // The storage endpoint reports what the server will actually use; the numeric
  // limits come from the same place so the form can never drift from it.
  const s = await get('/media/storage');
  mdStorage = s;
  $('mdProvider').value = s.provider;
  $('mdCdn').value = s.cdn.cdn;
  $('mdMaxKb').value = s.limits.maxKilobytes;
  $('mdQuality').value = s.imageVariants.quality;
  $('mdVariants').value = JSON.stringify(s.imageVariants.sizes);
  $('mdCdnUrl').value = s.cdn.source === 'media_cdn_base_url' ? s.cdn.base : '';
  const r2 = s.providers.find((p) => p.id === 'r2');
  $('mdStorageHint').textContent = r2.configured
    ? `Bucket ${r2.bucket} at ${r2.endpointHost}`
    : `R2 is not configured yet: missing ${r2.missing.join(', ')}`;
  $('mdStorageHint').style.color = r2.configured ? '' : 'var(--warn)';
  if (!s.imageVariants.available) {
    $('mdHealthOut').classList.remove('hidden');
    $('mdHealthOut').innerHTML = '<div class="note">Derivatives are off: ' + esc(s.imageVariants.reason || 'the image library is not installed') + '</div>';
  }
  return s;
}

async function saveMediaStorage() {
  let variants;
  try { variants = JSON.parse($('mdVariants').value || '{}'); }
  catch { toast('Derivative widths must be valid JSON', true); return; }
  const body = {
    media_provider: $('mdProvider').value,
    media_cdn: $('mdCdn').value,
    media_cdn_base_url: $('mdCdnUrl').value.trim(),
    media_max_kilobytes: Number($('mdMaxKb').value),
    media_webp_quality: Number($('mdQuality').value),
    media_image_variants: variants,
  };
  const out = await post('/media/storage', body);
  mdStorage = out.storage;
  $('mdSavedNote').textContent = 'Saved ' + new Date().toLocaleTimeString();
  toast('Storage settings saved');
  loadMediaSettings().catch(() => {});
}

async function runMediaHealth() {
  const box = $('mdHealthOut');
  box.classList.remove('hidden');
  box.innerHTML = '<div class="small muted">Talking to the bucket…</div>';
  let r;
  try { r = await post('/media/health', {}); }
  catch (e) { box.innerHTML = '<div class="note">The check itself failed: ' + esc(e.message) + '</div>'; return; }
  const rows = (r.checks || []).map((c) => {
    const cls = c.ok ? 'ok' : 'err';
    const detail = c.detail ? '<div class="small muted">' + esc(c.detail) + '</div>' : '';
    return '<div class="flag-row"><span class="chip ' + cls + '">' + (c.ok ? 'ok' : 'failed') + '</span>' +
      '<span>' + esc(c.name) + '</span>' + (c.code ? '<span class="chip">' + esc(c.code) + '</span>' : '') +
      '<span class="spacer"></span></div>' + detail;
  }).join('');
  const head = r.ok
    ? '<div class="chip ok">healthy</div>'
    : '<div class="chip err">not healthy</div>';
  const cdnWarn = r.cdn && r.cdn.warning ? '<div class="note" style="margin-top:8px">' + esc(r.cdn.warning) + '</div>' : '';
  const deriv = r.derivatives && !r.derivatives.available
    ? '<div class="note" style="margin-top:8px">Derivatives are off: ' + esc(r.derivatives.reason) + '</div>' : '';
  box.innerHTML = '<div class="row" style="margin-bottom:8px">' + head + '<span class="small">' + esc(r.message) + '</span>' +
    '<span class="spacer"></span><span class="small muted">' + esc(r.durationMs) + ' ms</span></div>' + rows + cdnWarn + deriv;
}

function mdRow(item) {
  const thumb = item.thumbUrl || item.url;
  const img = item.kind === 'image' && thumb
    ? '<img class="thumb" src="' + esc(thumb) + '" alt="" loading="lazy" onerror="this.style.visibility=\'hidden\'">'
    : '<div class="thumb" style="display:flex;align-items:center;justify-content:center;font-size:11px">' + esc(item.kind) + '</div>';
  const variants = item.imageVariants
    ? Object.keys(item.imageVariants).map((n) => '<span class="chip">' + esc(n) + ' ' + esc(item.imageVariants[n].width || '') + '</span>').join('')
    : (item.optimizeError ? '<span class="chip err" title="' + esc(item.optimizeError) + '">none</span>' : '<span class="chip miss">none</span>');
  const where = '<div><strong>' + esc(item.provider) + '</strong></div>' +
    '<div class="small muted" style="word-break:break-all">' + esc(item.storagePath) + '</div>';
  return '<tr data-id="' + esc(item.id) + '">' +
    '<td>' + img + '</td>' +
    '<td class="md-name"><div>' + esc(item.fileName) + '</div><div class="small muted"><span class="badge">' + esc(item.kind) + '</span> ' + esc(item.mime) + (item.width ? ' · ' + item.width + '×' + item.height : '') + '</div></td>' +
    '<td class="small">' + mdBytes(item.sizeBytes) + '</td>' +
    '<td class="small">' + where + '</td>' +
    '<td>' + variants + (item.blurHash ? '<div class="small muted" style="font-family:monospace">' + esc(item.blurHash.slice(0, 14)) + '…</div>' : '') + '</td>' +
    '<td class="small muted">' + esc(String(item.createdAt || '').slice(0, 16).replace('T', ' ')) + '</td>' +
    '<td class="md-actions"><div class="row" style="flex-wrap:nowrap"><button class="btn secondary small" data-act="detail">Details</button>' +
    '<button class="btn secondary small" data-act="replace">Replace</button>' +
    '<button class="btn danger small" data-act="delete">Unlink</button></div></td></tr>';
}

async function loadMedia() {
  const q = $('mdSearch').value.trim();
  const kind = $('mdKind').value;
  const r = await get('/media?limit=' + MD_LIMIT + '&offset=' + mdOffset +
    (q ? '&q=' + encodeURIComponent(q) : '') + (kind ? '&kind=' + encodeURIComponent(kind) : ''));
  mdItems = r.items || [];
  $('mdRows').innerHTML = mdItems.map(mdRow).join('') ||
    '<tr><td colspan="7" class="muted">No files yet. Upload one above, or import what is already in the bucket.</td></tr>';
  const s = r.stats || { total: 0, bytes: 0, byKind: {}, imagesWithoutDerivatives: 0 };
  const kinds = Object.entries(s.byKind || {}).map(([k, v]) => k + ': ' + v.count).join(' · ');
  $('mdStats').innerHTML = '<span>' + s.total + ' files</span><span class="muted">·</span><span>' + mdBytes(s.bytes) + '</span>' +
    (kinds ? '<span class="muted">·</span><span>' + esc(kinds) + '</span>' : '') +
    (s.imagesWithoutDerivatives ? '<span class="muted">·</span><span style="color:var(--warn)">' + s.imagesWithoutDerivatives + ' image(s) without derivatives</span>' : '');
  $('mdPage').textContent = 'Showing ' + (r.total ? (mdOffset + 1) + '–' + Math.min(mdOffset + MD_LIMIT, r.total) : '0') + ' of ' + r.total;
  $('mdPrev').disabled = mdOffset === 0;
  $('mdNext').disabled = mdOffset + MD_LIMIT >= r.total;
}

function readFileBase64(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result || '').replace(/^data:[^;,]+;base64,/, ''));
    reader.onerror = () => reject(new Error('could not read ' + file.name));
    reader.readAsDataURL(file);
  });
}

function logUpload(html) {
  const box = $('mdUploadLog');
  box.insertAdjacentHTML('afterbegin', '<div>' + html + '</div>');
}

async function uploadOne(file) {
  const dir = $('mdDir').value.trim();
  const isVideo = /^video\//.test(file.type) || /\.(mp4|webm|mov|m4v)$/i.test(file.name);
  if (isVideo) {
    // Direct to the bucket: the bytes never pass through this server.
    const signed = await post('/media/presign', { fileName: file.name, dir, mime: file.type || undefined, sizeBytes: file.size });
    const put = await fetch(signed.uploadUrl, { method: signed.method, headers: signed.headers, body: file });
    if (!put.ok) throw new Error('bucket refused the upload: HTTP ' + put.status);
    const done = await post('/media/complete', { key: signed.key, mime: file.type || undefined });
    return done;
  }
  const dataBase64 = await readFileBase64(file);
  return post('/media/upload', { fileName: file.name, dir, dataBase64, mime: file.type || undefined });
}

async function uploadSelected() {
  const files = Array.from($('mdFiles').files || []);
  if (!files.length) { toast('Choose a file first', true); return; }
  $('mdUpload').disabled = true;
  for (const file of files) {
    try {
      const item = await uploadOne(file);
      logUpload('<span class="chip ok">uploaded</span> ' + esc(file.name) +
        ' → <span class="small muted">' + esc(item.storagePath) + '</span>' +
        (item.imageVariants ? ' <span class="chip">' + Object.keys(item.imageVariants).join('/') + '</span>' : '') +
        (item.optimizeError ? ' <span class="chip err" title="' + esc(item.optimizeError) + '">no derivatives</span>' : ''));
    } catch (e) {
      logUpload('<span class="chip err">failed</span> ' + esc(file.name) + ' — ' + esc(e.message));
    }
  }
  $('mdUpload').disabled = false;
  $('mdFiles').value = '';
  await loadMedia();
}

async function showMediaDetail(id) {
  const d = await get('/media/' + encodeURIComponent(id));
  $('mdDetail').classList.remove('hidden');
  $('mdDetailTitle').textContent = d.fileName;
  const v = d.imageVariants || {};
  const variantRows = Object.entries(v).map(([name, e]) =>
    '<tr><td>' + esc(name) + '</td><td class="small muted" style="word-break:break-all">' + esc(e.key) + '</td><td>' +
    esc(e.width) + '×' + esc(e.height) + '</td><td>' + mdBytes(e.bytes) + '</td>' +
    '<td><a href="' + esc((d.variantUrls && d.variantUrls[name]) || '#') + '" target="_blank" rel="noopener">open</a></td></tr>').join('');
  const refs = (d.inUse && d.inUse.references || []).map((r) =>
    '<span class="chip warn">' + esc(r.label) + ' · ' + esc(r.id) + '</span>').join('');
  $('mdDetailBody').innerHTML =
    '<div class="form-grid">' +
      '<div><label>Where it lives</label><div><strong>' + esc(d.physical.provider) + '</strong> ' +
        (d.physical.bucket ? '· bucket ' + esc(d.physical.bucket) : '') +
        (d.physical.endpointHost ? '<div class="small muted">' + esc(d.physical.endpointHost) + (d.physical.region ? ' · ' + esc(d.physical.region) : '') + '</div>' : '') + '</div></div>' +
      '<div><label>Object key (the full path)</label><div class="small" style="word-break:break-all">' + esc(d.physical.key) + '</div></div>' +
      '<div><label>Public URL</label><div class="small" style="word-break:break-all"><a href="' + esc(d.url) + '" target="_blank" rel="noopener">' + esc(d.url) + '</a></div></div>' +
      '<div><label>Size</label><div>' + mdBytes(d.sizeBytes) + (d.width ? ' · ' + d.width + '×' + d.height : '') + '</div></div>' +
      '<div><label>Blurhash</label><div class="small" style="font-family:monospace">' + esc(d.blurHash || '—') + '</div></div>' +
      '<div><label>Checksum (sha256)</label><div class="small" style="word-break:break-all">' + esc(d.checksum || '—') + '</div></div>' +
      '<div><label>Added</label><div class="small">' + esc(d.createdAt) + ' · ' + esc(d.origin) + '</div></div>' +
      '<div><label>Used by</label><div>' + (refs || '<span class="chip miss">nothing</span>') + '</div></div>' +
    '</div>' +
    (variantRows ? '<h3 style="margin:16px 0 8px;font-size:15px">Derivatives</h3><table><thead><tr><th>Name</th><th>Key</th><th>Size</th><th>Bytes</th><th></th></tr></thead><tbody>' + variantRows + '</tbody></table>' : '') +
    (d.optimizeError ? '<div class="note" style="margin-top:10px">' + esc(d.optimizeError) + '</div>' : '');
}

async function replaceMedia(id) {
  const input = document.createElement('input');
  input.type = 'file';
  input.onchange = async () => {
    const file = input.files && input.files[0];
    if (!file) return;
    if (!confirm('Replace "' + file.name + '" at the same key? The current object is overwritten.')) return;
    try {
      const dataBase64 = await readFileBase64(file);
      await post('/media/' + encodeURIComponent(id) + '/replace', { dataBase64, mime: file.type || undefined });
      toast('Replaced');
      await loadMedia();
    } catch (e) { toast(e.message, true); }
  };
  input.click();
}

async function deleteMedia(id) {
  if (!confirm('Remove this file from the media library? The original and derivatives stay in storage.')) return;
  try {
    await del('/media/' + encodeURIComponent(id));
    toast('Unlinked. Files kept in storage.');
    await loadMedia();
  } catch (e) {
    // The server refuses while the catalog still points at the file, and says
    // exactly where. There is no override.
    toast(e.message, true);
  }
}

async function importFromBucket() {
  const prefix = prompt('Only import keys starting with (leave empty for everything):', '');
  if (prefix === null) return;
  try {
    const preview = await post('/media/import', { prefix, dryRun: true });
    const list = (preview.added || []).slice(0, 10).map((a) => '• ' + a.key).join('\n');
    const more = preview.added.length > 10 ? '\n… and ' + (preview.added.length - 10) + ' more' : '';
    if (!preview.added.length) { toast('Nothing new in the bucket under that prefix'); return; }
    if (!confirm(preview.added.length + ' object(s) are in the bucket and not in the library:\n\n' + list + more +
      '\n\nRegister them? Nothing is moved, downloaded or deleted.')) return;
    const done = await post('/media/import', { prefix, dryRun: false });
    toast('Imported ' + done.added.length + ' file(s)');
    await loadMedia();
  } catch (e) { toast(e.message, true); }
}

function wireMediaScreen() {
  if (wireMediaScreen.done) return;
  wireMediaScreen.done = true;
  $('mdSaveStorage').addEventListener('click', () => saveMediaStorage().catch((e) => toast(e.message, true)));
  $('mdHealth').addEventListener('click', () => runMediaHealth());
  $('mdReload').addEventListener('click', () => { mdOffset = 0; loadMedia().catch((e) => toast(e.message, true)); });
  $('mdSearch').addEventListener('change', () => { mdOffset = 0; loadMedia().catch((e) => toast(e.message, true)); });
  $('mdKind').addEventListener('change', () => { mdOffset = 0; loadMedia().catch((e) => toast(e.message, true)); });
  $('mdPrev').addEventListener('click', () => { mdOffset = Math.max(0, mdOffset - MD_LIMIT); loadMedia().catch((e) => toast(e.message, true)); });
  $('mdNext').addEventListener('click', () => { mdOffset += MD_LIMIT; loadMedia().catch((e) => toast(e.message, true)); });
  $('mdUpload').addEventListener('click', () => uploadSelected().catch((e) => toast(e.message, true)));
  $('mdImportPreview').addEventListener('click', () => importFromBucket());
  $('mdDetailClose').addEventListener('click', () => $('mdDetail').classList.add('hidden'));
  $('mdRows').addEventListener('click', (e) => {
    const btn = e.target.closest('button[data-act]');
    if (!btn) return;
    const id = btn.closest('tr').dataset.id;
    const act = btn.dataset.act;
    if (act === 'detail') showMediaDetail(id).catch((err) => toast(err.message, true));
    if (act === 'replace') replaceMedia(id);
    if (act === 'delete') deleteMedia(id);
  });

}

async function loadMediaScreen() {
  wireMediaScreen();
  await loadMediaSettings();
  await loadMedia();
}

HD.register({ id: 'media', title: 'Media Library', nav: 20, load: loadMediaScreen });
