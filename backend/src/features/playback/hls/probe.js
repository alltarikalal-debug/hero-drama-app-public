'use strict';
/**
 * ffprobe wrapper. Everything the ladder needs about a source, in one pass,
 * plus a bounded keyframe scan (the only reason a remux can still stutter:
 * segment boundaries follow keyframes, and a source with 6-second GOPs cannot
 * be cut into 2-second segments without re-encoding).
 */
const { execFile } = require('node:child_process');

const FFMPEG_BIN = process.env.FFMPEG_PATH || 'ffmpeg';
const FFPROBE_BIN = process.env.FFPROBE_PATH || 'ffprobe';

function run(bin, args, { timeoutMs = 30000 } = {}) {
  return new Promise((resolve, reject) => {
    execFile(bin, args, { timeout: timeoutMs, maxBuffer: 8 * 1024 * 1024 }, (err, stdout, stderr) => {
      if (err) return reject(Object.assign(new Error(`${bin} failed: ${(stderr || err.message || '').slice(0, 400)}`), { stderr, stdout }));
      resolve({ stdout, stderr });
    });
  });
}

const num = (v) => (v === undefined || v === null || v === 'N/A' ? null : Number(v));

function parseRate(r) {
  if (!r || typeof r !== 'string') return null;
  const [a, b] = r.split('/').map(Number);
  if (!Number.isFinite(a)) return null;
  if (!b || !Number.isFinite(b)) return a || null;
  return b ? a / b : a;
}

async function probe(mediaPath, opts = {}) {
  const { stdout } = await run(FFPROBE_BIN, [
    '-v', 'error', '-print_format', 'json',
    '-show_format', '-show_streams', mediaPath,
  ], { timeoutMs: opts.timeoutMs || 30000 });
  const info = JSON.parse(stdout);
  const v = (info.streams || []).find((s) => s.codec_type === 'video' && s.disposition?.attached_pic !== 1);
  const a = (info.streams || []).find((s) => s.codec_type === 'audio');
  if (!v) throw new Error('source has no video stream');
  const formatBitrate = num(info.format?.bit_rate);
  const videoBitrate = num(v.bit_rate) || (formatBitrate ? Math.round(formatBitrate * 0.9) : null);
  return {
    path: mediaPath,
    durationSeconds: num(info.format?.duration) || num(v.duration) || 0,
    sizeBytes: num(info.format?.size) || 0,
    formatBitrate,
    width: v.width,
    height: v.height,
    fps: parseRate(v.avg_frame_rate) || parseRate(v.r_frame_rate) || 25,
    videoCodec: v.codec_name,
    videoProfile: v.profile || null,
    videoLevel: num(v.level),
    videoBitrateKbps: videoBitrate ? Math.round(videoBitrate / 1000) : null,
    pixFmt: v.pix_fmt || null,
    audioCodec: a ? a.codec_name : null,
    audioBitrateKbps: a && a.bit_rate ? Math.round(Number(a.bit_rate) / 1000) : null,
    audioChannels: a ? a.channels : 0,
    audioSampleRate: a ? num(a.sample_rate) : null,
    hasAudio: !!a,
  };
}

/**
 * Largest gap between keyframes, in seconds. Bounded: `-skip_frame nokey`
 * decodes keyframes only, and the whole call is capped at `timeoutMs`.
 * Returns null when the scan cannot finish in time — callers treat null as
 * "unknown", which is the conservative path (encode instead of remux).
 */
async function keyframeGaps(mediaPath, { timeoutMs = 15000 } = {}) {
  try {
    const { stdout } = await run(FFPROBE_BIN, [
      '-v', 'error', '-select_streams', 'v:0', '-skip_frame', 'nokey',
      '-show_entries', 'frame=pts_time', '-of', 'csv=p=0', mediaPath,
    ], { timeoutMs });
    const times = stdout.split('\n').map((l) => parseFloat(l)).filter((n) => Number.isFinite(n)).sort((x, y) => x - y);
    if (!times.length) return null;
    let maxGap = times[0];
    for (let i = 1; i < times.length; i++) maxGap = Math.max(maxGap, times[i] - times[i - 1]);
    return { keyframes: times.length, maxGapSeconds: Math.round(maxGap * 1000) / 1000, firstKeyframe: times[0] };
  } catch {
    return null;
  }
}

module.exports = { probe, keyframeGaps, FFMPEG_BIN, FFPROBE_BIN, parseRate };
