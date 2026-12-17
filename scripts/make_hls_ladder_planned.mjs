#!/usr/bin/env node
/**
 * make_hls_ladder_planned.mjs — build the QA ladder from the PRODUCTION planner.
 *
 *   node scripts/make_hls_ladder_planned.mjs <ladder-out-dir> <media-out-dir>
 *
 * The hand-written three-rung command this replaces sized the rungs for the
 * runner's link, which meant the fixture ladder was not the ladder the product
 * ships and a green cell said nothing about the product. This one probes the
 * fixture source, asks backend/src/features/playback/hls/ladder.js for the plan
 * (planLadder), and encodes exactly the rungs it returns: same heights, same
 * bitrates, same maxrate/bufsize, same CRF on the top rung, same stream copy
 * when the planner says copy.
 *
 * The manifest is written here rather than by ffmpeg because the BANDWIDTH and
 * AVERAGE-BANDWIDTH values must describe what was actually encoded, and the
 * CODECS string must be the one the planner declared. Everything else about the
 * output - 4 s segments, VOD playlist, independent segments - matches what the
 * production transcoder produces.
 *
 * The media files (source.mp4, dub_en.mp4, poster.png) are made by
 * make_hls_ladder.sh before this runs; this script only reads source.mp4.
 */
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';

const require = createRequire(import.meta.url);
const BACKEND = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..', 'backend');
const { probe, keyframeGaps, FFMPEG_BIN } = require(path.join(BACKEND, 'src/features/playback/hls/probe.js'));
const { planLadder, SEGMENT_SECONDS } = require(path.join(BACKEND, 'src/features/playback/hls/ladder.js'));

const ladderDir = process.argv[2];
const mediaDir = process.argv[3];
if (!ladderDir || !mediaDir) {
  console.error('usage: make_hls_ladder_planned.mjs <ladder-out-dir> <media-out-dir>');
  process.exit(2);
}

const source = path.join(mediaDir, 'source.mp4');
if (!fs.existsSync(source)) {
  console.error(`missing ${source}: make_hls_ladder.sh builds the source before calling this`);
  process.exit(2);
}

const probed = await probe(source);
const gaps = await keyframeGaps(source);
const plan = planLadder(probed, { keyframeGaps: gaps });

console.log('[plan] source:', JSON.stringify({
  width: probed.width, height: probed.height, videoKbps: probed.videoBitrateKbps,
  audioKbps: probed.audioBitrateKbps, fps: probed.fps, maxGapSeconds: gaps && gaps.maxGapSeconds,
}));
console.log('[plan] topMode:', plan.topMode);
for (const r of plan.rungs) {
  console.log(`[plan] rung ${r.name}: ${r.width}x${r.height} ${r.mode} video=${r.videoKbps}k audio=${r.audioKbps}k` +
    `${r.crf ? ` crf=${r.crf}` : ''}${r.maxrateKbps ? ` maxrate=${r.maxrateKbps}k bufsize=${r.bufsizeKbps}k` : ''} codecs=${r.codecs}`);
}

const run = (args) => execFileSync(FFMPEG_BIN, ['-v', 'error', '-y', ...args], { stdio: ['ignore', 'inherit', 'inherit'] });

function encodeRung(rung, dir) {
  fs.rmSync(dir, { recursive: true, force: true });
  fs.mkdirSync(dir, { recursive: true });
  const args = ['-i', source];
  if (rung.mode === 'copy') {
    args.push('-c', 'copy');
  } else {
    args.push('-vf', `scale=w=${rung.width}:h=${rung.height}`);
    args.push('-c:v', 'libx264', '-preset', 'veryfast', '-pix_fmt', 'yuv420p', '-profile:v', 'high');
    if (rung.crf) args.push('-crf', String(rung.crf));
    if (rung.videoKbps) args.push('-b:v', `${rung.videoKbps}k`);
    if (rung.maxrateKbps) args.push('-maxrate', `${rung.maxrateKbps}k`, '-bufsize', `${rung.bufsizeKbps}k`);
    args.push('-c:a', 'aac', '-b:a', `${rung.audioKbps || 64}k`, '-ac', '2');
  }
  args.push('-g', '50', '-keyint_min', '50', '-sc_threshold', '0');
  args.push('-f', 'hls', '-hls_time', String(SEGMENT_SECONDS), '-hls_playlist_type', 'vod',
    '-hls_flags', 'independent_segments',
    '-hls_segment_filename', path.join(dir, 'seg%d.ts'), path.join(dir, 'index.m3u8'));
  run(args);
  const segments = fs.readdirSync(dir).filter((f) => f.endsWith('.ts')).sort();
  const sizes = segments.map((f) => fs.statSync(path.join(dir, f)).size);
  const total = sizes.reduce((a, b) => a + b, 0);
  const duration = rung.mode === 'copy' || true ? probed.durationSeconds : probed.durationSeconds;
  const avg = Math.round((total * 8) / duration);
  const peak = Math.round((Math.max(...sizes) * 8) / SEGMENT_SECONDS);
  return { segments: segments.length, bytes: total, averageBps: avg, peakBps: Math.max(peak, avg) };
}

const lines = ['#EXTM3U', '#EXT-X-VERSION:6'];
for (const [i, rung] of plan.rungs.entries()) {
  const dir = path.join(ladderDir, `v${i}`);
  const stats = encodeRung(rung, dir);
  console.log(`[encode] v${i} ${rung.name}: ${stats.segments} segments, ${stats.bytes} bytes, ` +
    `avg ${(stats.averageBps / 1e6).toFixed(2)} Mbps, peak ${(stats.peakBps / 1e6).toFixed(2)} Mbps`);
  lines.push(
    `#EXT-X-STREAM-INF:BANDWIDTH=${stats.peakBps},AVERAGE-BANDWIDTH=${stats.averageBps},` +
    `RESOLUTION=${rung.width}x${rung.height},CODECS="${rung.codecs}${rung.audioKbps ? ',mp4a.40.2' : ''}"`
  );
  lines.push(`v${i}/index.m3u8`);
  lines.push('');
}
fs.mkdirSync(ladderDir, { recursive: true });
fs.writeFileSync(path.join(ladderDir, 'master.m3u8'), lines.join('\n'));

// The plan the fixture ladder was built from, kept next to it: the run can then
// say "this is the ladder production would have built" instead of asserting it.
fs.writeFileSync(path.join(ladderDir, 'plan.json'), JSON.stringify({
  source: { width: probed.width, height: probed.height, videoKbps: probed.videoBitrateKbps, audioKbps: probed.audioBitrateKbps, fps: probed.fps },
  keyframeGaps: gaps,
  topMode: plan.topMode,
  rungs: plan.rungs.map((r) => ({
    name: r.name, label: r.label, width: r.width, height: r.height, mode: r.mode,
    videoKbps: r.videoKbps, audioKbps: r.audioKbps, crf: r.crf,
    maxrateKbps: r.maxrateKbps, bufsizeKbps: r.bufsizeKbps, codecs: r.codecs,
  })),
}, null, 2));

console.log('[plan] master.m3u8:');
console.log(fs.readFileSync(path.join(ladderDir, 'master.m3u8'), 'utf8').trim());
