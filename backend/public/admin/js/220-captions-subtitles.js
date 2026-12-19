'use strict';
/* ---------- Subtitles: per-episode upload, check, versions, make live ---------- */
const SUB_LANG_NAME = { zh: 'Chinese', en: 'English', ar: 'Arabic', fr: 'French', es: 'Spanish', tr: 'Turkish', de: 'German', pt: 'Portuguese', ru: 'Russian', id: 'Indonesian', ja: 'Japanese', ko: 'Korean', hi: 'Hindi', ur: 'Urdu', fa: 'Persian', it: 'Italian', orig: 'Original' };
const subLangLabel = (l) => (SUB_LANG_NAME[l] ? SUB_LANG_NAME[l] + ' (' + l + ')' : l);
const fmtDur = (ms) => (ms === null || ms === undefined || isNaN(ms)) ? '' : Math.floor(ms / 60000) + ':' + String(Math.floor((ms % 60000) / 1000)).padStart(2, '0') + '.' + String(Math.round(ms % 1000)).padStart(3, '0');
const fmtBytes = (n) => !n ? '' : (n < 1024 ? n + ' B' : (n / 1024).toFixed(1) + ' KB');
const subSourceLabel = (s) => (s === 'upload' ? 'upload' : 'legacy ' + String(s || '').toUpperCase());
// The file goes up as base64 so the server sees the real bytes. Decoding it in
// the browser first would turn a wrong-encoding file into replacement
// characters and lose the reason to refuse it.
async function fileToBase64(file) {
  const buf = new Uint8Array(await file.arrayBuffer());
  let out = '';
  for (let i = 0; i < buf.length; i += 0x8000) out += String.fromCharCode.apply(null, buf.subarray(i, i + 0x8000));
  return btoa(out);
}
function fillSubEpisodes() {
  const sel = $('subEpisode'); const prev = sel.value;
  sel.innerHTML = epCache.length ? epCache.map((ep) => `<option value="${esc(ep.id)}">EP ${esc(ep.episodeNumber)}${ep.title ? ' · ' + esc(ep.title) : ''}</option>`).join('') : '<option value="">No episodes yet</option>';
  if (prev && epCache.some((ep) => ep.id === prev)) sel.value = prev;
}
function subResultLine(r) {
  let html = [`<strong>${esc(r.filename || '')}</strong>`, r.format ? r.format.toUpperCase() : '', (r.cueCount || 0) + ' cues', r.firstTimecode ? esc(r.firstTimecode) + ' to ' + esc(r.lastTimecode || '') : '', fmtDur(r.durationMs), fmtBytes(r.bytes)].filter(Boolean).join(' · ');
  if (r.enCueCount) html += `<br>English track: ${r.enCueCount} cues. This file: ${r.cueCount} cues (${r.cueDelta > 0 ? '+' : ''}${r.cueDelta}).`;
  if (r.warning) html += `<br><span style="color:var(--danger)">${esc(r.warning)}</span>`;
  if (r.isLive) html += '<br>Stored as a new version, and it is live now.';
  else if (r.liveNow) html += `<br>Stored as a new version, not live. The player still uses ${esc(r.liveNow.source === 'upload' ? (r.liveNow.label || 'an earlier upload') : subSourceLabel(r.liveNow.source))} (${r.liveNow.cueCount || 0} cues). Press "Make live" below to switch.`;
  return html;
}
async function loadSubVersions() {
  const id = $('subEpisode').value;
  if (!id) { $('subVersionRows').innerHTML = emptyState(10, 'No episode picked', 'Choose an episode to see its subtitle versions.', 'Pick an episode', 'subEpisode'); $('subEnNote').textContent = ''; return; }
  const r = await get('/episodes/' + encodeURIComponent(id) + '/subtitles');
  const tracks = r.tracks || [];
  $('subEnNote').textContent = r.enCueCount
    ? 'English track for this episode: ' + r.enCueCount + ' cues. The comparison column is against it.'
    : 'No English track for this episode yet, so there is nothing to compare cue counts with.';
  $('subVersionRows').innerHTML = tracks.map((t) => {
    const delta = (t.lang !== 'en' && r.enCueCount && t.cueCount) ? (t.cueCount - r.enCueCount) : null;
    return `<tr><td>${esc(subLangLabel(t.lang))}</td><td>${esc(subSourceLabel(t.source))}</td><td class="small">${esc(t.label || '')}</td><td>${t.cueCount || 0}</td>
      <td>${delta === null ? '' : (delta > 0 ? '+' : '') + delta}</td><td class="small">${esc(t.firstTimecode || '')}</td><td class="small">${esc(t.lastTimecode || '')}</td><td class="small">${fmtDur(t.durationMs)}</td>
      <td>${t.isLive ? '<span class="badge free">Live</span>' : ''}</td>
      <td class="row"><button class="btn secondary small" data-edit-sub="${esc(t.id)}">Edit cues</button>${t.isLive ? '' : `<button class="btn secondary small" data-make-live="${esc(t.id)}">Make live</button>`}<button class="btn danger small" data-del-sub="${esc(t.id)}">Delete</button></td></tr>`;
  }).join('') || emptyState(10, 'No subtitle tracks yet', 'Upload a subtitle file above to create the first version for this episode.');
}
$('subEpisode').addEventListener('change', () => { loadSubVersions().catch((e) => toast(e.message, true)); });
$('subVersionsReload').addEventListener('click', () => { loadSubVersions().then(() => toast('Subtitles refreshed')).catch((e) => toast(e.message, true)); });
$('subUploadOne').addEventListener('click', async () => {
  const id = $('subEpisode').value; const f = $('subFileOne').files[0]; const lang = $('subLang').value;
  if (!id) return toast('Pick an episode first', true);
  if (!f) return toast('Choose a .srt or .vtt file first', true);
  $('subOneResult').textContent = 'Checking ' + f.name + '…';
  try {
    const r = await post('/episodes/' + encodeURIComponent(id) + '/subtitles', { lang, filename: f.name, dataBase64: await fileToBase64(f), makeLive: $('subMakeLive').checked });
    $('subOneResult').innerHTML = subResultLine({ ...r, filename: f.name });
    toast(r.isLive ? 'Saved and live: ' + r.cueCount + ' cues' : 'Saved as a version, not live');
    $('subFileOne').value = '';
    await loadSubVersions();
  } catch (err) {
    $('subOneResult').innerHTML = '<span style="color:#c0392b">' + esc(err.message) + '</span>. Nothing was saved.';
    toast(err.message, true);
  }
});
$('subVersionRows').addEventListener('click', async (e) => {
  const mk = e.target.closest('[data-make-live]'), dl = e.target.closest('[data-del-sub]'), ed = e.target.closest('[data-edit-sub]');
  if (ed) { try { await subEditorOpen($('subEpisode').value, ed.dataset.editSub); } catch (err) { toast(err.message, true); } }
  if (mk) { try { await post('/subtitles/' + encodeURIComponent(mk.dataset.makeLive) + '/live', {}); toast('That version is live now'); await loadSubVersions(); } catch (err) { toast(err.message, true); } }
  if (dl) { if (!(await confirmDialog('Delete subtitle version', '*Delete* this subtitle version? The other versions stay.', 'Delete', true))) return; try { await del('/subtitles/' + encodeURIComponent(dl.dataset.delSub)); toast('Version deleted'); await loadSubVersions(); } catch (err) { toast(err.message, true); } }
});
$('subUpload').addEventListener('click', async () => {
  const sid = $('epSeriesPick').value; const files = [...$('subFiles').files];
  if (!sid) return toast('Pick a series first', true); if (!files.length) return toast('Choose subtitle files first', true);
  try {
    let saved = 0; const lines = [];
    for (let i = 0; i < files.length; i += 10) {
      const chunk = await Promise.all(files.slice(i, i + 10).map(async (f) => ({ name: f.name, dataBase64: await fileToBase64(f) })));
      const r = await post('/series/' + encodeURIComponent(sid) + '/subtitles', { lang: $('subDefLang').value, files: chunk });
      saved += r.saved;
      (r.results || []).forEach((x) => {
        lines.push(x.ok
          ? `${esc(x.name)}: ${x.cueCount} cues, ${esc(x.firstTimecode || '')} to ${esc(x.lastTimecode || '')}, ${fmtDur(x.durationMs)}${x.enCueCount ? ' (English: ' + x.enCueCount + ')' : ''}${x.isLive ? ', live' : ', kept as a version, not live'}${x.warning ? ', ' + esc(x.warning) : ''}`
          : `${esc(x.name)}: rejected. ${esc(x.reason || '')}`);
      });
    }
    $('subResult').innerHTML = `Saved ${saved} of ${files.length}.<br>` + lines.join('<br>');
    toast('Subtitles uploaded: ' + saved);
    await loadSubVersions();
  } catch (err) { toast(err.message, true); }
});
$('bulkImport').addEventListener('click', async () => {
  const sid = $('epSeriesPick').value; if (!sid) return toast('Pick a series first', true);
  const raw = $('bulkLinks').value.split('\n');
  const items = [], rejected = [], seen = {}, dups = [];
  raw.forEach((line, i) => {
    const n = i + 1, text = line.trim();
    if (!text) return;
    const m = /^(\d+)\s*[,;\t ]\s*(https?:\/\/\S+)/i.exec(text);
    if (!m) {
      const rest = text.replace(/^\d+\s*[,;\t ]\s*/, '');
      const otherScheme = /^[a-z][a-z0-9+.-]*:\/\//i.test(rest);
      rejected.push({ n, text, why: otherScheme ? 'the link is not an http or https address' : 'no episode number and link (expected "12, https://...")' });
      return;
    }
    const ep = Number(m[1]);
    if (seen[ep]) dups.push({ n, ep, first: seen[ep] }); else seen[ep] = n;
    items.push({ episodeNumber: ep, videoUrl: m[2] });
  });
  const pasted = raw.filter((l) => l.trim()).length;
  if (!items.length) {
    $('bulkResult').textContent = 'Nothing imported: ' + pasted + ' line(s) pasted, 0 could be read. ' + rejected.map((x) => 'Line ' + x.n + ': ' + x.why).join('; ');
    return toast('No valid lines (episodeNumber, https link)', true);
  }
  if (dups.length) {
    const d = dups.map((x) => 'line ' + x.n + ' repeats episode ' + x.ep + ' from line ' + x.first + ', the later one wins').join('; ');
    $('bulkResult').textContent = 'Check before sending: ' + d;
    if (!(await confirmDialog('Check before sending', d + '\n\nSend anyway?', 'Send', false))) { $('bulkResult').textContent = 'Not sent. ' + d; return; }
  }
  try {
    const r = await post('/series/' + encodeURIComponent(sid) + '/episodes/import', { items });
    const out = [pasted + ' lines pasted, ' + (r.created + r.updated) + ' applied, ' + rejected.length + ' ignored',
      'created ' + r.created + ', updated ' + r.updated];
    if (r.totalEpisodes !== undefined) out.push('the series now has ' + r.totalEpisodes + ' episodes');
    const lines = [out.join(' - ')];
    if (rejected.length) lines.push('Ignored: ' + rejected.map((x) => 'line ' + x.n + ' (' + x.why + ')').join('; '));
    if (Array.isArray(r.skipped) && r.skipped.length) lines.push('The server refused: ' + r.skipped.map((x) => (x.episodeNumber !== undefined ? 'episode ' + x.episodeNumber : 'a row') + (x.reason ? ' (' + x.reason + ')' : '')).join('; '));
    if (dups.length) lines.push('Duplicates: ' + dups.map((x) => 'line ' + x.n + ' repeated episode ' + x.ep).join('; '));
    $('bulkResult').textContent = lines.join(' | ');
    toast('Imported ' + (r.created + r.updated) + ' of ' + pasted + ' lines');
    loadEpisodes();
  } catch (err) { $('bulkResult').textContent = 'Nothing imported. ' + err.message; toast(err.message, true); }
});

/* boot */
if (token()) { get('/stats').then(() => { showApp(); loadSection('overview'); }).catch(() => showLogin('')); } else showLogin('');
