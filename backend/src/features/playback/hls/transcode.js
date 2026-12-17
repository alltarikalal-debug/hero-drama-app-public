'use strict';
/**
 * The transcode itself: source -> one HLS rendition per ladder rung -> master
 * playlist, all inside a scratch directory. Nothing here talks to storage or
 * the database; the job runner owns that. Keeping it that way means the
 * ffmpeg half can be run and measured on its own (which is how it is tested).
 */
const fs = require('node:fs');
const path = require('node:path');
const { runFfmpeg } = require('./ffmpeg');
const { planLadder } = require('./ladder');
const { probe, keyframeGaps } = require('./probe');

const round = (n) => Math.round(n * 100) / 100;

function segmentArgs({ rung, sourcePath, outDir, segmentSeconds, hasAudio }) {
  const playlist = path.join(outDir, 'index.m3u8');
  const common = [
    '-i', sourcePath,
    '-map', '0:v:0',
    ...(hasAudio ? ['-map', '0:a:0'] : []),
    '-sn', '-dn',
  ];
  if (rung.mode === 'copy') {
    return [
      ...common,
      '-c:v', 'copy',
      ...(hasAudio ? ['-c:a', 'copy'] : []),
      '-f', 'hls',
      '-hls_time', String(segmentSeconds),
      '-hls_playlist_type', 'vod',
      '-hls_segment_type', 'fmp4',
      '-hls_fmp4_init_filename', 'init.mp4',
      '-hls_segment_filename', path.join(outDir, 'seg_%05d.m4s'),
      '-hls_flags', 'independent_segments',
      playlist,
    ];
  }
  const fps = Math.max(1, Math.round(rung.fps || 25));
  const gop = Math.max(1, Math.round(segmentSeconds * fps));
  const rateArgs = rung.crf
    ? ['-crf', String(rung.crf), ...(rung.maxrateKbps ? ['-maxrate', `${rung.maxrateKbps}k`, '-bufsize', `${rung.bufsizeKbps}k`] : [])]
    : ['-b:v', `${rung.videoKbps}k`, '-maxrate', `${rung.maxrateKbps}k`, '-bufsize', `${rung.bufsizeKbps}k`];
  return [
    ...common,
    '-vf', `scale=${rung.width}:${rung.height}:flags=lanczos`,
    '-c:v', 'libx264', '-preset', process.env.HLS_X264_PRESET || 'medium',
    '-profile:v', 'high', '-pix_fmt', 'yuv420p',
    ...rateArgs,
    '-g', String(gop), '-keyint_min', String(gop), '-sc_threshold', '0',
    '-force_key_frames', `expr:gte(t,n_forced*${segmentSeconds})`,
    ...(hasAudio ? ['-c:a', 'aac', '-b:a', `${rung.audioKbps || 64}k`, '-ac', '2', '-ar', '48000'] : []),
    '-f', 'hls',
    '-hls_time', String(segmentSeconds),
    '-hls_playlist_type', 'vod',
    '-hls_segment_type', 'fmp4',
    '-hls_fmp4_init_filename', 'init.mp4',
    '-hls_segment_filename', path.join(outDir, 'seg_%05d.m4s'),
    '-hls_flags', 'independent_segments',
    playlist,
  ];
}

function readPlaylistInfo(playlistPath) {
  const text = fs.readFileSync(playlistPath, 'utf8');
  const lines = text.split('\n').map((l) => l.trim());
  const durations = lines.filter((l) => l.startsWith('#EXTINF:')).map((l) => parseFloat(l.slice('#EXTINF:'.length)));
  const segments = lines.filter((l) => l && !l.startsWith('#'));
  return {
    text,
    segments: segments.length,
    firstSegment: segments[0] || null,
    firstSegmentDuration: durations.length ? round(durations[0]) : null,
    maxSegmentDuration: durations.length ? round(Math.max(...durations)) : null,
    totalDuration: round(durations.reduce((a, b) => a + b, 0)),
  };
}

// The audio tag has to describe the audio that is actually in the rung, not the
// audio we would have liked. The top rung is a stream copy, so it carries the
// source codec: an MP3 source stays MP3 and must be declared mp4a.6B, which is
// MPEG-1 audio in MP4. Every lower rung is encoded with -c:a aac, so those are
// mp4a.40.2. Declaring AAC over a copied MP3 stream is a manifest that lies
// about its codec, which is the same class of error as a route that returns a
// signed URL to anyone.
function audioTag(plan, rung) {
  if (!plan.source.audioKbps) return '';
  const codec = rung.mode === 'copy' ? (plan.source.audioCodec || 'aac') : 'aac';
  return codec === 'mp3' ? ',mp4a.6B' : ',mp4a.40.2';
}

function buildMaster(plan) {
  const lines = ['#EXTM3U', '#EXT-X-VERSION:7', '#EXT-X-INDEPENDENT-SEGMENTS'];
  for (const r of plan.rungs) {
    lines.push(
      `#EXT-X-STREAM-INF:BANDWIDTH=${r.bandwidth},AVERAGE-BANDWIDTH=${r.averageBandwidth},` +
      `RESOLUTION=${r.width}x${r.height},CODECS="${r.codecs}${audioTag(plan, r)}",` +
      `NAME="${r.label}${r.mode === 'copy' ? ' (source)' : ''}"`
    );
    lines.push(`${r.name}/index.m3u8`);
  }
  return lines.join('\n') + '\n';
}

function walk(dir, base = dir, acc = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full, base, acc);
    else acc.push({ rel: path.relative(base, full).split(path.sep).join('/'), path: full, bytes: fs.statSync(full).size });
  }
  return acc;
}

/**
 * @returns {Promise<object>} everything the job needs to publish, plus the
 * numbers we report: per-rung bytes, first-segment size/duration (what a
 * player must fetch before the first frame), total bytes, wall time.
 */
async function transcodeEpisode({ sourcePath, outDir, onProgress = null, plan = null, timeoutPerRungMs = 0, log = () => {} }) {
  const startedAt = Date.now();
  fs.mkdirSync(outDir, { recursive: true });
  const sourceInfo = await probe(sourcePath);
  const gaps = plan ? null : await keyframeGaps(sourcePath);
  const ladder = plan || planLadder(sourceInfo, { keyframeGaps: gaps });
  for (const r of ladder.rungs) r.fps = sourceInfo.fps;

  const rungStats = [];
  const weight = ladder.rungs.reduce((a, r) => a + r.videoKbps, 0) || 1;
  let doneWeight = 0;

  for (const rung of ladder.rungs) {
    const rungDir = path.join(outDir, rung.name);
    fs.mkdirSync(rungDir, { recursive: true });
    log(`[hls] rung ${rung.label} (${rung.mode}) -> ${rungDir}`);
    const args = segmentArgs({ rung, sourcePath, outDir: rungDir, segmentSeconds: ladder.segmentSeconds, hasAudio: sourceInfo.hasAudio });
    const t0 = Date.now();
    await runFfmpeg(args, {
      durationSeconds: sourceInfo.durationSeconds,
      timeoutMs: timeoutPerRungMs,
      label: `hls ${rung.label}`,
      onProgress: (fraction) => {
        if (!onProgress) return;
        const overall = (doneWeight + fraction * rung.videoKbps) / weight;
        onProgress(Math.min(0.99, overall), { rung: rung.label, rungFraction: fraction });
      },
    });
    doneWeight += rung.videoKbps;

    const playlistPath = path.join(rungDir, 'index.m3u8');
    if (!fs.existsSync(playlistPath)) throw new Error(`rung ${rung.label} produced no playlist`);
    const info = readPlaylistInfo(playlistPath);
    if (!info.segments) throw new Error(`rung ${rung.label} produced an empty playlist`);
    const files = walk(rungDir);
    const firstSeg = files.find((f) => f.rel === info.firstSegment);
    rungStats.push({
      name: rung.name,
      label: rung.label,
      mode: rung.mode,
      width: rung.width,
      height: rung.height,
      videoKbps: rung.videoKbps,
      bandwidth: rung.bandwidth,
      codecs: rung.codecs,
      segments: info.segments,
      segmentSeconds: ladder.segmentSeconds,
      firstSegmentDuration: info.firstSegmentDuration,
      maxSegmentDuration: info.maxSegmentDuration,
      firstSegmentBytes: firstSeg ? firstSeg.bytes : null,
      playlistBytes: fs.statSync(playlistPath).size,
      bytes: files.reduce((a, f) => a + f.bytes, 0),
      elapsedMs: Date.now() - t0,
    });
    if (onProgress) onProgress(Math.min(0.99, doneWeight / weight), { rung: rung.label, rungFraction: 1 });
  }

  const master = buildMaster(ladder);
  fs.writeFileSync(path.join(outDir, 'master.m3u8'), master);
  const files = walk(outDir);

  // Playlists must not point outside their own rendition directory.
  for (const f of files.filter((x) => x.rel.endsWith('.m3u8'))) {
    const text = fs.readFileSync(f.path, 'utf8');
    for (const line of text.split('\n')) {
      const t = line.trim();
      if (!t || t.startsWith('#')) continue;
      if (t.startsWith('/') || t.includes('..')) throw new Error(`playlist ${f.rel} contains an absolute or escaping URI: ${t}`);
    }
  }

  return {
    source: { width: sourceInfo.width, height: sourceInfo.height, durationSeconds: sourceInfo.durationSeconds, videoKbps: sourceInfo.videoBitrateKbps, sizeBytes: sourceInfo.sizeBytes },
    plan: ladder,
    rungs: rungStats,
    masterRel: 'master.m3u8',
    files,
    totalBytes: files.reduce((a, f) => a + f.bytes, 0),
    elapsedMs: Date.now() - startedAt,
    startedAt,
  };
}

module.exports = { transcodeEpisode, segmentArgs, buildMaster, readPlaylistInfo, walk };
