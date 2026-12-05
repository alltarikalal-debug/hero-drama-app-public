'use strict';
/**
 * Captions for the Cloudflare Workers build.
 *
 * What is the same as the Node build: WebVTT rendering and parsing, the track
 * table, the ready-language lookup, and the demo generator used by the seed.
 * What is different: the ASR/MT worker pipeline (audio download -> whisper ->
 * translate) needs a long-running process, child_process and a temp filesystem,
 * none of which exist in a Worker. Rather than pretend, generation jobs are
 * recorded and immediately marked failed with an explicit reason, and the real
 * path on this deployment is uploading finished WebVTT/SRT through the admin
 * endpoint POST /api/v1/admin/episodes/:id/captions (routes.js), which is
 * exactly what the owner's own subtitle files need.
 */
const { all, get, run } = require('./db');
const auth = require('./auth');
const settings = require('./settings');

// Language-code shape for caption targets: 2-3 letter code, optional region.
const LANG_RE = /^[a-z]{2,3}(-[a-zA-Z]{2,4})?$/;

function sanitizeTargets(targets) {
  const list = Array.isArray(targets) ? targets : settings.getSetting('caption_target_languages');
  const seen = new Set(); const out = [];
  for (const t of list) {
    if (typeof t !== 'string') continue;
    const lang = t.trim();
    if (lang !== 'orig' && !LANG_RE.test(lang)) continue;
    if (seen.has(lang)) continue;
    seen.add(lang); out.push(lang);
    if (out.length >= 10) break;
  }
  return out.length ? out : ['ar', 'en'];
}

const now = () => new Date().toISOString();

// ---------------------------------------------------------------- WebVTT ----
function fmtTime(sec) {
  const ms = Math.max(0, Math.round(sec * 1000));
  const h = String(Math.floor(ms / 3600000)).padStart(2, '0');
  const m = String(Math.floor((ms % 3600000) / 60000)).padStart(2, '0');
  const s = String(Math.floor((ms % 60000) / 1000)).padStart(2, '0');
  const milli = String(ms % 1000).padStart(3, '0');
  return `${h}:${m}:${s}.${milli}`;
}

function cleanSegments(segments) {
  return (segments || [])
    .map((s) => ({
      start: Math.max(0, Number(s.start) || 0),
      end: Number(s.end) || 0,
      text: String(s.text || '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/\s*\n\s*/g, ' ').trim(),
    }))
    .filter((s) => s.text)
    .sort((a, b) => a.start - b.start)
    .map((s) => ({ ...s, end: Math.max(s.end, s.start + 0.5) }));
}

function renderVtt(segments) {
  let out = 'WEBVTT\n\n';
  for (const seg of cleanSegments(segments)) out += `${fmtTime(seg.start)} --> ${fmtTime(seg.end)}\n${seg.text}\n\n`;
  return out;
}

/** SRT or VTT text in, normalised WebVTT out (null when there are no cues). */
function subtitleToVtt(raw) {
  let t = String(raw || '').replace(/^\uFEFF/, '').replace(/\r\n?/g, '\n');
  const cues = [];
  const toSec = (x) => {
    const m = /^(?:(\d+):)?(\d{1,2}):(\d{2})[.,](\d{1,3})$/.exec(x.trim());
    if (!m) return null;
    return (Number(m[1] || 0) * 3600) + Number(m[2]) * 60 + Number(m[3]) + Number(m[4].padEnd(3, '0')) / 1000;
  };
  for (const block of t.split(/\n{2,}/)) {
    const lines = block.split('\n').filter((l) => l.trim() !== '');
    const i = lines.findIndex((l) => l.includes('-->'));
    if (i < 0) continue;
    const [a, b] = lines[i].split('-->');
    const start = toSec(a); const end = toSec((b || '').trim().split(/\s+/)[0] || '');
    if (start === null || end === null) continue;
    const text = lines.slice(i + 1).join('\n').replace(/<(?!\/?(?:b|i|u)>)[^>]*>/g, '').replace(/\{\\[^}]*\}/g, '').trim();
    if (text) cues.push({ start, end: Math.max(end, start + 0.3), text });
  }
  if (!cues.length) return null;
  cues.sort((x, y) => x.start - y.start);
  let out = 'WEBVTT\n\n';
  for (const c of cues) out += `${fmtTime(c.start)} --> ${fmtTime(c.end)}\n${c.text}\n\n`;
  return out;
}

// ------------------------------------------------------------- Demo ASR -----
// Kept only so the seed can create deterministic tracks for the two demo
// episodes. The text is generated from the episode title, not from audio.
function demoAsrSegments(episode) {
  const title = episode.title || 'Episode';
  const desc = (episode.description || '').trim();
  let lines = desc.split(/(?<=[.!?])\s+/).map((s) => s.trim()).filter(Boolean);
  const templates = [
    `${title} — the story continues.`,
    'You have no idea what is coming next.',
    'Wait. Did you hear that?',
    'I never wanted it to end like this.',
    'Everything changes from this moment on.',
    'Tell me the truth. All of it.',
    'She turned around and froze.',
    'This was never part of the plan.',
    'Some secrets are better left buried.',
    'He had been waiting for this day.',
    'The door opened, and nobody spoke.',
    'To be continued...',
  ];
  let ti = 0;
  while (lines.length < 8) lines.push(templates[ti++ % templates.length]);
  lines = lines.slice(0, 14);
  return lines.map((text, i) => {
    const dur = 3 + (i % 2);
    return { start: i * 3.5, end: i * 3.5 + dur, text };
  });
}

// --------------------------------------------------------------- Tracks -----
function upsertTrack(episodeId, lang, source, status, vtt) {
  const existing = get('SELECT * FROM caption_tracks WHERE episodeId=? AND lang=?', episodeId, lang);
  if (existing) {
    run('UPDATE caption_tracks SET source=?, status=?, vtt=COALESCE(?,vtt) WHERE id=?', source, status, vtt || null, existing.id);
    return existing.id;
  }
  const id = auth.uid();
  run('INSERT INTO caption_tracks(id,episodeId,lang,source,status,vtt,createdAt) VALUES(?,?,?,?,?,?,?)', id, episodeId, lang, source, status, vtt || null, now());
  return id;
}

function readyLanguages(episodeId) {
  if (!settings.getSetting('captions_enabled')) return [];
  return all("SELECT lang FROM caption_tracks WHERE episodeId=? AND status='ready' ORDER BY lang", episodeId).map((r) => r.lang);
}

function generateDemoTracksSync(episodeId, targets) {
  const episode = get('SELECT * FROM episodes WHERE id=?', episodeId);
  if (!episode) return;
  const langs = sanitizeTargets(targets);
  const segments = demoAsrSegments(episode);
  upsertTrack(episodeId, 'orig', 'asr', 'ready', renderVtt(segments));
  for (const lang of langs) {
    if (lang === 'orig') continue;
    const translated = segments.map((s) => ({ ...s, text: `[${lang}] ${s.text}` }));
    upsertTrack(episodeId, lang, 'mt', 'ready', renderVtt(translated));
  }
}

// --------------------------------------------------------------- Jobs -------
const WORKER_LIMITATION = 'caption generation runs on the Node worker (ASR + translation); on this Workers deployment upload a finished WebVTT/SRT file instead';

function enqueueCaptionJob(episodeId, targets) {
  const langs = sanitizeTargets(targets);
  const existing = get("SELECT * FROM caption_jobs WHERE episodeId=? AND status IN ('queued','processing') ORDER BY createdAt ASC LIMIT 1", episodeId);
  if (existing) return existing.id;
  const jobId = auth.uid();
  const provider = settings.getSetting('asr_provider');
  if (provider === 'demo') {
    // Parity with the Node build's demo mode: the generator writes placeholder
    // cues derived from the episode title, not from the audio. It exists so the
    // pipeline can be exercised without an ASR provider; real subtitles come
    // from the upload endpoint or a real provider on the Node worker.
    run("INSERT INTO caption_jobs(id,episodeId,status,step,targets,createdAt) VALUES(?,?,'processing','demo',?,?)",
      jobId, episodeId, JSON.stringify(langs), now());
    try {
      generateDemoTracksSync(episodeId, langs);
      run("UPDATE caption_jobs SET status='done', step='demo', finishedAt=? WHERE id=?", now(), jobId);
    } catch (e) {
      run("UPDATE caption_jobs SET status='failed', error=?, finishedAt=? WHERE id=?", String(e && e.message).slice(0, 200), now(), jobId);
    }
    return jobId;
  }
  run("INSERT INTO caption_jobs(id,episodeId,status,step,targets,createdAt,finishedAt) VALUES(?,?,'failed',?,?,?,?)",
    jobId, episodeId, 'unavailable', JSON.stringify(langs), now(), now());
  run('UPDATE caption_jobs SET error=? WHERE id=?', WORKER_LIMITATION, jobId);
  return jobId;
}

function processJob() {
  return Promise.resolve();
}

function kickWorker() { /* no background worker on Workers */ }

function recoverOnStartup() {
  run("UPDATE caption_jobs SET status='failed', step='unavailable', error=?, finishedAt=? WHERE status IN ('processing','queued')", WORKER_LIMITATION, now());
  run("UPDATE caption_tracks SET status='failed' WHERE status IN ('processing','queued')");
}

function assertPublicHttpUrl(url) {
  const u = new URL(url);
  if (u.protocol !== 'http:' && u.protocol !== 'https:') throw new Error('Video URL for ASR must be http(s)');
  return u.toString();
}

module.exports = {
  subtitleToVtt,
  renderVtt, cleanSegments, demoAsrSegments, generateDemoTracksSync,
  enqueueCaptionJob, processJob, kickWorker, recoverOnStartup, readyLanguages, upsertTrack,
  sanitizeTargets, LANG_RE, assertPublicHttpUrl,
};
