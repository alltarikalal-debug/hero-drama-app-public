'use strict';
/* ---------- Subtitle editor: one episode, one language track ----------
 *
 * The versions table (220-captions-subtitles.js) decides WHICH file is live.
 * This editor is where a human fixes the file itself: cue timing, cue wording,
 * a deleted line, a line added at the playhead. It draws the active cue over
 * the episode's own video so the timing is checked by eye, not by arithmetic.
 *
 * Two rules are the feature, not decoration:
 *   1. Ready files only. Nothing here generates or translates text. Import
 *      stores the file a human made, as a new version; the editor only edits
 *      what is already there.
 *   2. Publishing is explicit. Saving cues never publishes. The player is
 *      served a track only while it is live, and Unpublish takes it off the air
 *      without deleting it.
 */
let subEd = null;           // { episodeId, trackId, episode, track, cues:[{start,end,text}], dirty }
const SUBED_LANG = (l) => (typeof subLangLabel === 'function' ? subLangLabel(l) : l);
const pad3 = (n) => String(Math.max(0, Math.round(n))).padStart(3, '0');
function msToTc(ms) {
  const t = Math.max(0, Math.round(Number(ms) || 0));
  return `${Math.floor(t / 3600000)}:${String(Math.floor((t % 3600000) / 60000)).padStart(2, '0')}:${String(Math.floor((t % 60000) / 1000)).padStart(2, '0')}.${pad3(t % 1000)}`;
}
/* Accepts 1:02:03.400, 02:03,400, 02:03.4 or a plain number of seconds. */
function tcToMs(v) {
  const s = String(v == null ? '' : v).trim().replace(',', '.');
  if (!s) return null;
  if (/^\d+(\.\d+)?$/.test(s)) return Math.round(Number(s) * 1000);
  const m = /^(?:(\d+):)?(\d{1,2}):(\d{1,2})(?:\.(\d{1,3}))?$/.exec(s);
  if (!m) return null;
  const h = Number(m[1] || 0), mi = Number(m[2]), se = Number(m[3]);
  const frac = m[4] ? Number((m[4] + '00').slice(0, 3)) : 0;
  return ((h * 60 + mi) * 60 + se) * 1000 + frac;
}
const subEdVideo = () => $('subEdVideo');

function subEdRenderCues() {
  const host = $('subEdCues');
  if (!subEd.cues.length) {
    // Empty is a fact about the library, not a broken screen: nothing here is
    // generated, so a language with no imported file has no cues. Say that where
    // the person is looking instead of leaving a blank box.
    host.innerHTML = '<div class="subed-msg" style="padding:10px;line-height:1.5">'
      + 'No cues in this track yet.<br>'
      + 'A track only exists after someone imports a file: nothing here is generated or translated. '
      + 'Import a .srt or .vtt a person made, or add a cue at the playhead to start one by hand.</div>';
    return;
  }
  host.innerHTML = subEd.cues.map((c, i) => `<div class="subed-cue" data-i="${i}">
    <div class="n">${i + 1}</div>
    <input class="mono" data-f="start" value="${esc(msToTc(c.start))}" aria-label="Cue ${i + 1} start">
    <input class="mono" data-f="end" value="${esc(msToTc(c.end))}" aria-label="Cue ${i + 1} end">
    <textarea data-f="text" rows="2" class="${/[\u0600-\u06FF\u4e00-\u9fff]/.test(c.text) ? '' : 'ltr'}" aria-label="Cue ${i + 1} text">${esc(c.text)}</textarea>
    <div class="mini"><button class="btn secondary small" type="button" data-act="play" title="Play from this cue">▶</button>
      <button class="btn danger small" type="button" data-act="del" title="Delete this cue">×</button></div>
  </div>`).join('');
}
function subEdMarkDirty() {
  if (!subEd) return;
  subEd.dirty = true;
  $('subEdMsg').textContent = 'Unsaved changes.';
}
function subEdOverlay() {
  const v = subEdVideo();
  const t = (v.currentTime || 0) * 1000;
  const active = subEd && subEd.cues.find((c) => t >= c.start && t < c.end);
  const ov = $('subEdOverlay');
  ov.textContent = active ? active.text : '';
  ov.classList.toggle('empty', !active);
  $('subEdTime').textContent = msToTc(t);
  const rows = $('subEdCues').querySelectorAll('.subed-cue');
  rows.forEach((row) => {
    const c = subEd.cues[Number(row.dataset.i)];
    row.classList.toggle('active', !!(c && active === c));
  });
}
function subEdPublishLabel() {
  const live = !!(subEd && subEd.track && subEd.track.isLive);
  const st = $('subEdState');
  st.textContent = live ? 'Published: the player serves this track' : 'Not published: the player does not serve it';
  st.classList.toggle('live', live);
  $('subEdPublish').textContent = live ? 'Unpublish' : 'Publish';
}

async function subEditorOpen(episodeId, trackId) {
  $('subEdMsg').textContent = '';
  $('subEditor').classList.remove('hidden');
  $('subEdCues').innerHTML = '<div class="subed-msg" style="padding:10px">Loading the track…</div>';
  const d = await get('/episodes/' + encodeURIComponent(episodeId) + '/subtitles/' + encodeURIComponent(trackId));
  subEd = { episodeId, trackId, episode: d.episode, track: d.track, cues: d.cues || [], dirty: false, tracks: d.tracks || [] };
  $('subEdTitle').textContent = 'Subtitles · ' + SUBED_LANG(d.track.lang);
  $('subEdMeta').textContent = `Episode ${d.episode.episodeNumber}${d.episode.title ? ' · ' + d.episode.title : ''} · ${d.track.label || 'no file name'} · ${(d.cues || []).length} cues`;
  // The server says what the browser can actually play. An HLS-only episode has
  // no preview the dashboard can show, and saying so is the difference between
  // "this format cannot preview here" and a black rectangle that reads as
  // "this episode has no file".
  const v = subEdVideo();
  const pv = d.episode.preview || {};
  const stage = v.parentElement;
  const noPreview = $('subEdNoPreview');
  if (pv.url) {
    stage.classList.remove('no-preview');
    $('subEdPlay').classList.remove('hidden');
    $('subEdTime').classList.remove('hidden');
    noPreview.classList.add('hidden');
    noPreview.textContent = '';
    v.src = pv.url;
    $('subEdVideoNote').textContent = 'The preview plays the episode itself'
      + (pv.label ? ' (' + pv.label + ')' : '')
      + ', so the cues can be checked against the picture.';
  } else {
    // No player chrome at all: a dead <video> reads as "this episode has no
    // file", which is the wrong conclusion and the one the person would draw.
    v.removeAttribute('src');
    if (v.load) v.load();
    stage.classList.add('no-preview');
    // The transport controls go too: a play button that plays nothing is the
    // same lie as a black rectangle.
    $('subEdPlay').classList.add('hidden');
    $('subEdTime').classList.add('hidden');
    noPreview.classList.remove('hidden');
    noPreview.textContent = pv.reason || 'There is no preview for this episode. The timing can still be fixed by the numbers.';
    $('subEdVideoNote').textContent = '';
  }
  subEdRenderCues();
  subEdPublishLabel();
  subEdOverlay();
}

function subEditorClose() {
  if (subEd && subEd.dirty && !confirm('Close the editor and lose the unsaved cue changes?')) return;
  const v = subEdVideo();
  try { v.pause(); } catch (e) { /* nothing playing */ }
  v.removeAttribute('src'); v.load();
  $('subEditor').classList.add('hidden');
  subEd = null;
}

async function subEdSave() {
  if (!subEd) return;
  const cues = subEd.cues.map((c) => ({ start: Math.round(c.start), end: Math.round(c.end), text: String(c.text || '').trim() })).filter((c) => c.text !== '' || c.start || c.end);
  const r = await post('/episodes/' + encodeURIComponent(subEd.episodeId) + '/subtitles/' + encodeURIComponent(subEd.trackId) + '/cues', { cues });
  subEd.dirty = false;
  subEd.track.cueCount = r.cueCount;
  $('subEdMsg').innerHTML = esc(`Saved: ${r.cueCount} cues, ${r.firstTimecode} to ${r.lastTimecode} (${fmtDur(r.durationMs)}). ` + (r.isLive ? 'This track is published, so the player serves the fixed file now.' : 'This track is not published, so nothing changed for the player.'))
    // The upload path warns when a language drifts far from the English cue
    // count; a save can drift the same way, so the same warning rides here.
    + (r.warning ? '<br><span style="color:var(--warn)">' + esc(r.warning) + '</span>' : '');
  toast('Cues saved');
  if (typeof loadSubVersions === 'function' && $('subEpisode').value) loadSubVersions().catch(() => {});
}

async function subEdSetPublished(want) {
  if (!subEd) return;
  const r = await post('/subtitles/' + encodeURIComponent(subEd.trackId) + '/' + (want ? 'publish' : 'unpublish'), {});
  subEd.track.isLive = !!r.isLive;
  subEdPublishLabel();
  $('subEdMsg').textContent = r.isLive
    ? 'Published. The player is served this track for ' + SUBED_LANG(subEd.track.lang) + ' on this episode.'
    : 'Unpublished. The player is served nothing for ' + SUBED_LANG(subEd.track.lang) + ' on this episode; the cues stay here.';
  toast(r.isLive ? 'Track published' : 'Track unpublished');
  if (typeof loadSubVersions === 'function' && $('subEpisode').value) loadSubVersions().catch(() => {});
}

async function subEdImport() {
  if (!subEd) return;
  const f = $('subEdImport').files[0];
  if (!f) return toast('Choose a .srt or .vtt file first', true);
  $('subEdMsg').textContent = 'Checking ' + f.name + '…';
  const r = await post('/episodes/' + encodeURIComponent(subEd.episodeId) + '/subtitles', {
    lang: subEd.track.lang, filename: f.name, dataBase64: await fileToBase64(f), makeLive: false,
  });
  $('subEdImport').value = '';
  $('subEdMsg').textContent = `Stored as a new version: ${r.cueCount} cues, ${r.firstTimecode} to ${r.lastTimecode}. It is not published; open it below to fix it, then publish.`;
  toast('Imported as a new version');
  // Open the version that was just stored, so the next edit is on the new file.
  if (r.trackId) await subEditorOpen(subEd.episodeId, r.trackId);
}

async function subEdExport(format) {
  if (!subEd) return;
  const res = await fetch(API + '/subtitles/' + encodeURIComponent(subEd.trackId) + '/export?format=' + format, { headers: { 'X-Admin-Token': token() } });
  if (!res.ok) { toast('Could not export the track (HTTP ' + res.status + ')', true); return; }
  const blob = await res.blob();
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = 'ep' + (subEd.episode.episodeNumber || '') + '.' + subEd.track.lang + '.' + format;
  document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 4000);
  toast('Exported ' + a.download);
}

/* ---- wiring (all ids live in screens/030-episodes.html) ---- */
$('subEdClose').addEventListener('click', subEditorClose);
$('subEditor').addEventListener('click', (e) => { if (e.target === $('subEditor')) subEditorClose(); });
document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && subEd) { e.preventDefault(); subEditorClose(); } });
subEdVideo().addEventListener('timeupdate', subEdOverlay);
subEdVideo().addEventListener('seeked', subEdOverlay);
$('subEdPlay').addEventListener('click', () => { const v = subEdVideo(); if (v.paused) v.play().catch(() => {}); else v.pause(); });
$('subEdSave').addEventListener('click', () => { subEdSave().catch((e) => toast(e.message, true)); });
$('subEdPublish').addEventListener('click', () => { subEdSetPublished(!(subEd && subEd.track.isLive)).catch((e) => toast(e.message, true)); });
$('subEdImportBtn').addEventListener('click', () => { subEdImport().catch((e) => { $('subEdMsg').textContent = e.message + '. Nothing was stored.'; toast(e.message, true); }); });
$('subEdExportSrt').addEventListener('click', () => { subEdExport('srt').catch((e) => toast(e.message, true)); });
$('subEdExportVtt').addEventListener('click', () => { subEdExport('vtt').catch((e) => toast(e.message, true)); });
$('subEdAddCue').addEventListener('click', () => {
  if (!subEd) return;
  const t = Math.round((subEdVideo().currentTime || 0) * 1000);
  subEd.cues.push({ start: t, end: t + 2000, text: '' });
  subEd.cues.sort((a, b) => a.start - b.start);
  subEdRenderCues(); subEdMarkDirty();
  const rows = $('subEdCues').querySelectorAll('.subed-cue textarea');
  if (rows.length) rows[rows.length - 1].focus();
});
$('subEdCues').addEventListener('input', (e) => {
  if (!subEd) return;
  const row = e.target.closest('.subed-cue'); if (!row) return;
  const c = subEd.cues[Number(row.dataset.i)]; if (!c) return;
  const f = e.target.dataset.f;
  if (f === 'start' || f === 'end') {
    const ms = tcToMs(e.target.value);
    if (ms === null) { e.target.style.borderColor = 'var(--danger)'; return; }
    e.target.style.borderColor = '';
    c[f] = ms;
  } else if (f === 'text') c.text = e.target.value;
  subEdMarkDirty();
});
$('subEdCues').addEventListener('click', (e) => {
  if (!subEd) return;
  const btn = e.target.closest('[data-act]'); if (!btn) return;
  const row = btn.closest('.subed-cue'); const i = Number(row.dataset.i);
  const c = subEd.cues[i]; if (!c) return;
  if (btn.dataset.act === 'play') { const v = subEdVideo(); v.currentTime = c.start / 1000; v.play().catch(() => {}); }
  if (btn.dataset.act === 'del') {
    subEd.cues.splice(i, 1); subEdRenderCues(); subEdMarkDirty();
  }
});
$('subEditor').querySelectorAll('[data-shift]').forEach((b) => b.addEventListener('click', () => {
  if (!subEd) return;
  const d = Number(b.dataset.shift);
  subEd.cues = subEd.cues.map((c) => ({ ...c, start: Math.max(0, c.start + d), end: Math.max(0, c.end + d) }));
  subEdRenderCues(); subEdMarkDirty();
  $('subEdMsg').textContent = `All cues moved by ${d > 0 ? '+' : ''}${d} ms. Save to store it.`;
}));
