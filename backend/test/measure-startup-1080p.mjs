#!/usr/bin/env node
/**
 * The case the owner actually described: a real 1080p master, where one MP4
 * means "download a megabyte before the first frame on a weak connection".
 *
 * Generates a synthetic 1080x1920 master (30 s, ~5 Mbps, 2 s GOP) with ffmpeg,
 * runs the real transcode pipeline over it, and prints what a player needs
 * before the first frame on each rung versus the MP4.
 *
 *   node test/measure-startup-1080p.mjs
 */
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { transcodeEpisode } = require('../src/features/playback/hls/transcode.js');
const { probe } = require('../src/features/playback/hls/probe.js');

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'hls-1080-'));
const src = path.join(tmp, 'master-1080p.mp4');
console.log('generating a 1080x1920 30 s master at ~5 Mbps ...');
execFileSync('ffmpeg', [
  '-hide_banner', '-nostdin', '-y',
  '-f', 'lavfi', '-i', 'testsrc2=size=1080x1920:rate=30:duration=30',
  '-f', 'lavfi', '-i', 'sine=frequency=440:duration=30',
  '-c:v', 'libx264', '-preset', 'veryfast', '-b:v', '5000k', '-maxrate', '5000k', '-bufsize', '10000k',
  '-g', '60', '-keyint_min', '60', '-sc_threshold', '0', '-pix_fmt', 'yuv420p',
  '-c:a', 'aac', '-b:a', '128k', '-ac', '2',
  '-movflags', '+faststart', src,
], { stdio: 'inherit' });

const info = await probe(src);
const outDir = path.join(tmp, 'hls');
console.log('transcoding ...');
const result = await transcodeEpisode({ sourcePath: src, outDir, log: () => {} });

const mp4Bytes = fs.statSync(src).size;
const buf = fs.readFileSync(src, { start: 0, end: 4096 });
const moovBytes = buf.readUInt32BE(32) + 32;
const perSecond = (info.videoBitrateKbps + info.audioBitrateKbps) * 1000 / 8;
const mp4FirstFrame = moovBytes + perSecond * 2;

const rows = [];
for (const rung of result.rungs) {
  const first = rung.firstSegmentBytes || 0;
  rows.push({
    label: rung.label,
    mode: rung.mode,
    kbps: rung.videoKbps,
    firstSegmentSeconds: rung.firstSegmentDuration,
    bytes: 1024 + rung.playlistBytes + first,
  });
}
const masterBytes = fs.statSync(path.join(outDir, 'master.m3u8')).size;
rows.forEach((r) => { r.bytes += masterBytes; });

console.log('');
console.log(`source: ${info.width}x${info.height}, ${(mp4Bytes / 1048576).toFixed(2)} MB, ${Math.round(info.videoBitrateKbps)} kbps video, GOP ${result.plan.keyframeScan ? result.plan.keyframeScan.maxGapSeconds + 's' : 'n/a'}`);
console.log(`top rung: ${result.plan.topMode} (${result.plan.topModeReason})`);
console.log('');
console.log('bytes before the first frame (MP4: moov + 2 s; HLS: master + playlist + init + first segment)');
console.log(`  MP4 single file        ${(mp4FirstFrame / 1024).toFixed(0)} KB`);
for (const r of rows) {
  console.log(`  HLS ${r.label.padEnd(6)} ${r.mode.padEnd(6)} ${(r.bytes / 1024).toFixed(0).padStart(5)} KB  (first segment ${r.firstSegmentSeconds}s @ ${r.kbps} kbps)`);
}
console.log('');
console.log('time to the first frame:');
for (const mbps of [8, 4, 2, 1]) {
  const bw = (mbps * 1e6) / 8;
  const lowest = rows[rows.length - 1];
  console.log(`  ${String(mbps).padStart(2)} Mbps  MP4 ${(mp4FirstFrame / bw).toFixed(2)} s   top rung ${(rows[0].bytes / bw).toFixed(2)} s   lowest rung (${lowest.label}) ${(lowest.bytes / bw).toFixed(2)} s`);
}
console.log('');
console.log(`transcode wall time: ${(result.elapsedMs / 1000).toFixed(1)} s for 30 s of 1080p on ${os.cpus().length} core(s)`);
console.log(`output: ${(result.totalBytes / 1048576).toFixed(2)} MB across ${result.rungs.length} rungs`);
fs.rmSync(tmp, { recursive: true, force: true });
