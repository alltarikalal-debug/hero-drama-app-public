'use strict';
/**
 * Captions: ready-made subtitle files only.
 *
 * The owner's ruling is ready-made files, never machine translation. This module
 * therefore has no ASR, no translation provider and no generator of any kind: a
 * track is a file someone uploaded, parsed strictly, and stored as a version.
 * The audio-to-captions pipeline that used to live here (a demo ASR that invented
 * plausible-but-fake cue text from the episode description, plus OpenAI/whisper
 * and DeepL/Google translation providers) is gone, not merely switched off, so
 * no setting can turn it back on and demo mode cannot invent a caption.
 */
const { all, get, run } = require('./db');
const auth = require('./auth');
const settings = require('./settings');

/**
 * SSRF guard for the ASR downloader (security audit C1/C2): episode videoUrls
 * are admin-set, but a stolen admin token must not turn the server into a
 * proxy into the private network (loopback, RFC1918, link-local, cloud
 * metadata 169.254.169.254). Every URL — including redirect hops — is
 * validated before fetching. TOCTOU note: the DNS answer is checked at
 * validation time; fetch may resolve again, so this is defense-in-depth,
 * not a guarantee against a hostile DNS.
 */
function isBlockedIp(ip) {
  if (net.isIP(ip) === 4) {
    const [a, b] = ip.split('.').map(Number);
    if (a === 0 || a === 10 || a === 127) return true; // 0/8, 10/8, loopback
    if (a === 169 && b === 254) return true; // link-local incl. cloud metadata
    if (a === 172 && b >= 16 && b <= 31) return true; // 172.16/12
    if (a === 192 && b === 168) return true; // 192.168/16
    if (a === 100 && b >= 64 && b <= 127) return true; // 100.64/10 CGNAT
    if (a >= 224) return true; // multicast + reserved
    return false;
  }
  if (net.isIP(ip) === 6) {
    const low = ip.toLowerCase();
    if (low === '::1' || low === '::') return true;
    if (/^fe[89ab][0-9a-f]*:/.test(low)) return true; // fe80::/10 link-local
    if (/^f[cd][0-9a-f]*:/.test(low)) return true; // fc00::/7 unique-local
    if (low.startsWith('::ffff:')) { const v4 = low.slice(7); if (net.isIP(v4) === 4) return isBlockedIp(v4); }
    return false;
  }
  return true; // not an IP at all -> blocked (defensive)
}
async function assertPublicHttpUrl(raw) {
  let u;
  try { u = new URL(raw); } catch { throw new Error('Invalid video URL for ASR'); }
  if (u.protocol !== 'http:' && u.protocol !== 'https:') throw new Error('Video URL for ASR must be http(s)');
  const host = u.hostname.toLowerCase();
  if (host === 'localhost' || host.endsWith('.localhost') || host.endsWith('.local')) throw new Error('Video URL host is not public (localhost)');
  if (net.isIP(host)) {
    if (isBlockedIp(host)) throw new Error('Video URL resolves to a private/loopback address — blocked (SSRF guard)');
    return u.toString();
  }
  let addrs;
  try { addrs = await dns.lookup(host, { all: true }); } catch { throw new Error('Video URL host could not be resolved'); }
  if (!addrs.length) throw new Error('Video URL host could not be resolved');
  for (const a of addrs) if (isBlockedIp(a.address)) throw new Error('Video URL resolves to a private/loopback address — blocked (SSRF guard)');
  return u.toString();
}

// Language-code shape for caption targets: 2-3 letter code, optional region.
const LANG_RE = /^[a-z]{2,3}(-[a-zA-Z]{2,4})?$/;
const now = () => new Date().toISOString();

// ------------------------------------------------------- Subtitle parsing ---
// One strict parser for uploaded files. It returns the cues and the numbers the
// dashboard shows (cue count, first and last timecode, duration) or a reason it
// cannot be used. Nothing is repaired silently: a file whose cues do not parse
// is rejected, because a half-stored track looks fine in the list and fails in
// the player.
const TC_RE = /^(?:(\d+):)?(\d{1,2}):(\d{2})[.,](\d{1,3})$/;
function parseTimecodeMs(s) {
  const m = TC_RE.exec(String(s || '').trim());
  if (!m) return null;
  return (Number(m[1] || 0) * 3600 + Number(m[2]) * 60 + Number(m[3])) * 1000 + Number(m[4].padEnd(3, '0'));
}
function msToTimecode(ms) {
  if (ms === null || ms === undefined || !Number.isFinite(ms)) return null;
  const t = Math.max(0, Math.round(ms));
  const h = Math.floor(t / 3600000); const m = Math.floor((t % 3600000) / 60000); const s = Math.floor((t % 60000) / 1000); const f = t % 1000;
  return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}.${String(f).padStart(3, '0')}`;
}
/** UTF-8 only, by the book: invalid bytes are rejected, never replaced. */
function decodeUtf8Strict(buf) {
  try {
    const text = new TextDecoder('utf-8', { fatal: true }).decode(buf);
    return { text };
  } catch {
    const b0 = buf && buf.length ? buf[0] : 0; const b1 = buf && buf.length > 1 ? buf[1] : 0;
    if ((b0 === 0xFF && b1 === 0xFE) || (b0 === 0xFE && b1 === 0xFF)) {
      return { error: 'This file is UTF-16, not UTF-8. Save it as UTF-8 and upload it again.' };
    }
    return { error: 'The file is not valid UTF-8, so its text would be stored as mojibake. Save it as UTF-8 and upload it again.' };
  }
}
// ASS/SSA: a Dialogue line's timecodes are h:mm:ss.cc (centiseconds), the field
// order is declared by the Format: line in [Events], and the text is the last
// field so it may itself contain commas. Styling and positioning are dropped on
// purpose: the player draws its own captions, and honouring a typeset's fonts,
// colours and \pos would fight the app's own layout.
const ASS_TC_RE = /^(\d+):(\d{1,2}):(\d{1,2})[.,](\d{1,2})$/;
function parseAssTimecode(s) {
  const m = ASS_TC_RE.exec(String(s || '').trim());
  if (!m) return null;
  return (Number(m[1]) * 3600 + Number(m[2]) * 60 + Number(m[3])) * 1000 + Number(m[4].padEnd(2, '0')) * 10;
}
function cleanAssText(t) {
  return String(t || '')
    // Vector drawing commands carry coordinates in plain text between a \p1
    // block and its \p0 terminator: remove the whole run, or the coordinates
    // would be stored as a cue.
    .replace(/\{[^}]*\\p[1-9][^}]*\}[\s\S]*?\{[^}]*\\p0[^}]*\}/g, '')
    .replace(/\{[^}]*\}/g, '')
    .replace(/\\[Nn]/g, '\n')
    .replace(/\\h/g, ' ')
    .replace(/<[^>]*>/g, '')
    .trim();
}
function parseAssCues(src) {
  const cues = []; const badBlocks = [];
  let inEvents = false;
  let fields = ['Layer', 'Start', 'End', 'Style', 'Name', 'MarginL', 'MarginR', 'MarginV', 'Effect', 'Text'];
  const idx = (name) => fields.findIndex((f) => f.toLowerCase() === name);
  for (const rawLine of src.split('\n')) {
    const line = rawLine.trim();
    if (/^\[.*\]$/.test(line)) { inEvents = /^\[events\]$/i.test(line); continue; }
    if (!inEvents) continue;
    if (/^Format\s*:/i.test(line)) {
      const f = line.slice(line.indexOf(':') + 1).split(',').map((x) => x.trim());
      if (f.some((x) => /^start$/i.test(x)) && f.some((x) => /^end$/i.test(x)) && f.some((x) => /^text$/i.test(x))) fields = f;
      continue;
    }
    if (!/^Dialogue\s*:/i.test(line)) continue;
    const parts = [];
    let rest = line.slice(line.indexOf(':') + 1);
    for (let i = 0; i < fields.length - 1; i++) {
      const k = rest.indexOf(',');
      if (k < 0) { parts.push(rest); rest = ''; break; }
      parts.push(rest.slice(0, k)); rest = rest.slice(k + 1);
    }
    parts.push(rest);
    const startMs = parseAssTimecode(parts[idx('start')]);
    const endMs = parseAssTimecode(parts[idx('end')]);
    const text = cleanAssText(parts[idx('text')]);
    if (startMs === null || endMs === null || !text) { badBlocks.push(line.slice(0, 60)); continue; }
    cues.push({ startMs, endMs: Math.max(endMs, startMs + 300), text });
  }
  return { cues, badBlocks };
}
/** Parse SRT, WebVTT or ASS/SSA into cues plus the stats the dashboard reports. */
function subtitleReport(raw) {
  const src = String(raw || '').replace(/^\uFEFF/, '').replace(/\r\n?/g, '\n');
  if (!src.trim()) return { ok: false, error: 'The file is empty.' };
  const looksAss = /^\s*\[(Script Info|Events|V4\+? Styles|V4 Styles)\]/im.test(src) || /^\s*Dialogue\s*:/im.test(src);
  const isVtt = /^WEBVTT/.test(src.trim().slice(0, 7));
  let cues = []; let badBlocks = [];
  if (looksAss) {
    ({ cues, badBlocks } = parseAssCues(src));
  } else {
    for (const block of src.split(/\n{2,}/)) {
      const lines = block.split('\n').filter((l) => l.trim() !== '');
      if (!lines.length || /^WEBVTT/.test(lines[0]) || /^(NOTE|STYLE|REGION)\b/.test(lines[0])) continue;
      const i = lines.findIndex((l) => l.includes('-->'));
      if (i < 0) { if (lines.length > 1) badBlocks.push(lines[0].slice(0, 40)); continue; }
      const [aRaw, bRaw] = lines[i].split('-->');
      const startMs = parseTimecodeMs(aRaw);
      const endMs = parseTimecodeMs(String(bRaw || '').trim().split(/\s+/)[0]);
      const text = lines.slice(i + 1).join('\n').replace(/<(?!\/?(?:b|i|u)>)[^>]*>/g, '').replace(/\{\\[^}]*\}/g, '').trim();
      if (startMs === null || endMs === null || !text) { badBlocks.push(lines[i].slice(0, 40)); continue; }
      cues.push({ startMs, endMs: Math.max(endMs, startMs + 300), text });
    }
  }
  if (!cues.length) {
    if (looksAss) {
      return { ok: false, error: badBlocks.length
        ? 'No cue parsed. ' + badBlocks.length + ' Dialogue line(s) had a timecode that is not h:mm:ss.cc (first: "' + badBlocks[0] + '").'
        : 'This looks like an .ass/.ssa file but it has no [Events] Dialogue line with text in it.' };
    }
    return { ok: false, error: badBlocks.length
      ? 'No cue parsed. ' + badBlocks.length + ' block(s) had a timecode that is not HH:MM:SS,mmm or HH:MM:SS.mmm (first: "' + badBlocks[0] + '").'
      : 'No cues found. A subtitle file needs blocks with a "-->" timecode line and text under it.' };
  }
  cues.sort((x, y) => x.startMs - y.startMs);
  const firstMs = cues[0].startMs;
  const lastMs = cues.reduce((n, c) => Math.max(n, c.endMs), 0);
  return {
    ok: true, format: looksAss ? 'ass' : (isVtt ? 'vtt' : 'srt'), cues, cueCount: cues.length,
    firstMs, lastMs, durationMs: Math.max(0, lastMs - firstMs),
    firstTimecode: msToTimecode(firstMs), lastTimecode: msToTimecode(lastMs),
    skippedBlocks: badBlocks.length, vtt: cuesToVtt(cues),
  };
}
function cuesToVtt(cues) {
  let out = 'WEBVTT\n\n';
  for (const c of cues) out += `${msToTimecode(c.startMs)} --> ${msToTimecode(c.endMs)}\n${c.text}\n\n`;
  return out;
}

/* ---------- the per-episode editor: cues in, cues out ----------
 *
 * The editor is the only writer that changes a track in place. An upload is a
 * new version (insertUploadedTrack); an edit is the same human file with its
 * timing or wording fixed, so it updates the row it came from and keeps
 * whatever publish state that row had. Everything still ends up as WebVTT in
 * caption_tracks.vtt, which is what the player already reads.
 */
function srtTimecode(ms) {
  const t = Math.max(0, Math.round(Number(ms) || 0));
  const h = String(Math.floor(t / 3600000)).padStart(2, '0');
  const m = String(Math.floor((t % 3600000) / 60000)).padStart(2, '0');
  const s = String(Math.floor((t % 60000) / 1000)).padStart(2, '0');
  return `${h}:${m}:${s},${String(t % 1000).padStart(3, '0')}`;
}
function cuesToSrt(cues) {
  let out = '';
  cues.forEach((c, i) => { out += `${i + 1}\n${srtTimecode(c.startMs)} --> ${srtTimecode(c.endMs)}\n${c.text}\n\n`; });
  return out;
}
/** Parse a stored track (or a pasted file) into editor cues: {start, end, text} in milliseconds. */
function cuesOf(raw) {
  const rep = subtitleReport(raw);
  if (!rep.ok) return { ok: false, error: rep.error, cues: [] };
  return { ok: true, cues: rep.cues.map((c) => ({ start: c.startMs, end: c.endMs, text: c.text })) };
}
/**
 * Validate cues coming back from the editor. A cue that cannot be timed is
 * refused with the line number, never silently dropped: the person fixing the
 * file has to know which line the server would not take.
 */
function cleanEditorCues(list) {
  if (!Array.isArray(list)) return { ok: false, error: 'cues must be an array' };
  if (list.length > 2000) return { ok: false, error: 'a track cannot hold more than 2000 cues' };
  const cues = [];
  for (let i = 0; i < list.length; i++) {
    const c = list[i] || {};
    const n = i + 1;
    const start = Math.round(Number(c.start));
    const end = Math.round(Number(c.end));
    const text = String(c.text == null ? '' : c.text).replace(/\r\n?/g, '\n').trim();
    if (!isFinite(start) || start < 0) return { ok: false, error: `cue ${n}: start must be a millisecond value of 0 or more` };
    if (!isFinite(end)) return { ok: false, error: `cue ${n}: end must be a millisecond value` };
    if (end <= start) return { ok: false, error: `cue ${n}: end (${end} ms) must be after start (${start} ms)` };
    if (!text) return { ok: false, error: `cue ${n}: the text is empty` };
    if (text.length > 500) return { ok: false, error: `cue ${n}: the text is longer than 500 characters` };
    if (text.includes('-->')) return { ok: false, error: `cue ${n}: the text cannot contain "-->"` };
    cues.push({ startMs: start, endMs: end, text });
  }
  cues.sort((a, b) => a.startMs - b.startMs);
  if (!cues.length) return { ok: false, error: 'a track needs at least one cue' };
  return { ok: true, cues };
}
async function trackById(trackId) {
  return await get('SELECT * FROM caption_tracks WHERE id=?', trackId);
}
/** Write edited cues back onto the track they belong to. Publish state is untouched. */
async function saveTrackCues(trackId, cues) {
  const vtt = cuesToVtt(cues);
  const firstMs = cues[0].startMs;
  const lastMs = cues.reduce((n, c) => Math.max(n, c.endMs), 0);
  await run('UPDATE caption_tracks SET vtt=?, cueCount=?, firstMs=?, lastMs=?, durationMs=?, bytes=? WHERE id=?',
    vtt, cues.length, firstMs, lastMs, Math.max(0, lastMs - firstMs), Buffer.byteLength(vtt, 'utf8'), trackId);
  return { vtt, cueCount: cues.length, firstMs, lastMs, durationMs: Math.max(0, lastMs - firstMs) };
}
/** Take a track off the air without deleting it. The row and its cues stay for the next edit. */
async function unpublishTrack(trackId) {
  const t = await trackById(trackId);
  if (!t) return null;
  await run('UPDATE caption_tracks SET isLive=0 WHERE id=?', trackId);
  return { ...t, isLive: 0 };
}

/**
 * What the dashboard's <video> can actually play for this episode.
 *
 * The preview is the whole point of the editor - timing is checked by eye - so
 * a source the browser cannot play must say so instead of showing a black
 * rectangle that reads as "this episode has no file". A <video> element plays
 * progressive files only; an HLS ladder needs a player the dashboard does not
 * carry, so an .m3u8 with no progressive sibling is reported as unplayable.
 */
const PROGRESSIVE_RE = /\.(mp4|m4v|webm|ogv)(\?|#|$)/i;
function previewSource(ep) {
  let qualities = null;
  try { qualities = ep && ep.qualityUrls ? JSON.parse(ep.qualityUrls) : null; } catch { qualities = null; }
  // 720p first: sharp enough to judge a subtitle against the picture, small
  // enough that a dashboard preview does not pull a 1080p file per open.
  for (const label of ['720p', '540p', '480p', '360p', '1080p', '240p']) {
    const u = qualities && qualities[label];
    if (typeof u === 'string' && /^https?:\/\//i.test(u) && PROGRESSIVE_RE.test(u)) {
      return { url: u, kind: 'progressive', label, reason: null };
    }
  }
  const v = String((ep && ep.videoUrl) || '');
  if (!v) return { url: null, kind: null, label: null, reason: 'This episode has no video link yet, so there is nothing to check the cues against. The timing can still be fixed by the numbers.' };
  if (/\.m3u8(\?|#|$)/i.test(v)) {
    return { url: null, kind: 'hls', label: null, reason: 'This episode plays as an HLS stream (.m3u8) and has no progressive file beside it. The dashboard cannot play HLS, so the preview is off for this episode: fix the timing by the numbers, or add a 720p MP4 in the episode\'s quality files and reopen.' };
  }
  if (PROGRESSIVE_RE.test(v)) return { url: v, kind: 'progressive', label: null, reason: null };
  return { url: null, kind: 'other', label: null, reason: 'The episode\'s video link is not a file the dashboard can play, so the preview is off for this episode.' };
}

async function readyLanguages(episodeId) {
  if (!settings.getSetting('captions_enabled')) return [];
  return (await all("SELECT DISTINCT lang FROM caption_tracks WHERE episodeId=? AND status='ready' AND isLive=1 ORDER BY lang", episodeId)).map((r) => r.lang);
}
/** Store one uploaded file as a new version; it goes live only when asked or when it is the first track for that language. */
async function insertUploadedTrack(o) {
  const live = await get("SELECT id FROM caption_tracks WHERE episodeId=? AND lang=? AND status='ready' AND isLive=1", o.episodeId, o.lang);
  const makeLive = !!o.makeLive || !live;
  if (makeLive) await run('UPDATE caption_tracks SET isLive=0 WHERE episodeId=? AND lang=?', o.episodeId, o.lang);
  const id = auth.uid();
  await run('INSERT INTO caption_tracks(id,episodeId,lang,source,status,vtt,label,bytes,cueCount,firstMs,lastMs,durationMs,isLive,createdAt) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
    id, o.episodeId, o.lang, 'upload', 'ready', o.vtt, o.label || null, o.bytes || 0, o.cueCount || 0, o.firstMs ?? null, o.lastMs ?? null, o.durationMs ?? null, makeLive ? 1 : 0, now());
  return { id, isLive: makeLive, previousLiveId: live ? live.id : null };
}
async function setLiveTrack(trackId) {
  const t = await get('SELECT * FROM caption_tracks WHERE id=?', trackId);
  if (!t) return null;
  await run('UPDATE caption_tracks SET isLive=0 WHERE episodeId=? AND lang=?', t.episodeId, t.lang);
  await run('UPDATE caption_tracks SET isLive=1, status=? WHERE id=?', t.status === 'ready' ? 'ready' : t.status, trackId);
  return t;
}
/**
 * NOT the delivery query. This name says "live" and the query does not require
 * isLive=1, so it can return an unpublished or never-published track; it is
 * used by the admin upload path to report what was live before, which is why
 * that is tolerable here. The player's track comes from the isLive=1 query in
 * routes.js (GET /episodes/:id/captions/:lang). Anyone reaching for this to
 * serve a viewer will reintroduce the leak that was fixed on 2026-12-18.
 * Rename it when the upload path stops needing it.
 */
async function liveTrack(episodeId, lang) {
  return await get("SELECT * FROM caption_tracks WHERE episodeId=? AND lang=? AND status='ready' ORDER BY isLive DESC, createdAt DESC LIMIT 1", episodeId, lang);
}

module.exports = {
  LANG_RE,
  readyLanguages,
  // subtitle uploads: stats, versioned tracks, explicit live row
  msToTimecode, decodeUtf8Strict, subtitleReport,
  insertUploadedTrack, setLiveTrack, liveTrack,
  // the editor: read a track as cues, save cues back, take a track off the air
  srtTimecode, cuesToSrt, cuesOf, cleanEditorCues, trackById, saveTrackCues, unpublishTrack, previewSource,
};
