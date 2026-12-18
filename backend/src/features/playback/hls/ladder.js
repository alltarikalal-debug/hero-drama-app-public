'use strict';
/**
 * Quality ladder decisions for one source.
 *
 * The owner's rule, and it outranks bandwidth: the TOP rung is a near-lossless
 * copy of the source at its own resolution and is the default. Lower rungs
 * exist only so a weak connection can still play, and the player climbs back
 * to the top rung as soon as it can.
 *
 * So the top rung is a REMUX whenever the source is already HLS-friendly —
 * stream copy, no re-encode or quality loss, and fast enough that a long
 * episode does not sit in the queue. A remux can only be cut on keyframes; if
 * the source's keyframes are too far apart for short segments, the top rung is
 * re-encoded at the same resolution (CRF 18 by default) so that it
 * still starts on the first segment instead of after a 6-second one.
 */
const SEGMENT_SECONDS = Number(process.env.HLS_SEGMENT_SECONDS || 2);
// A remux can only cut on the source's keyframes, so its segments can be
// longer than SEGMENT_SECONDS. What actually matters for "starts instantly" is
// how many bytes the player must fetch before the first frame: below ~1.5 MB
// even a 2 Mbps connection has the first segment in about a second. Above
// that the top rung is re-encoded (CRF 18, same resolution) so it can carry
// 2-second keyframes.
const MAX_FIRST_SEGMENT_BYTES = Number(process.env.HLS_MAX_FIRST_SEGMENT_BYTES || 2000000);
// A remux inherits the source's segment lengths and does not re-encode the
// elementary streams. The fragmented MP4 container differs. A 10-second segment
// on the top rung costs nothing on a good connection, which is exactly where
// that rung plays. The byte budget above still catches the pathological case
// (a long GOP at a high bitrate, where the first segment could not be fetched
// quickly). Set this env to force a re-encode above a given gap.
const MAX_REMUX_SEGMENT_SECONDS = Number(process.env.HLS_MAX_REMUX_SEGMENT_SECONDS || 15);

// Conservative H.264 levels by pixels-per-second, so CODECS strings are honest.
function avcLevel({ width, height, fps }) {
  const pps = (width * height * fps) / 1e6;
  if (pps <= 10.2) return 30; // 3.0
  if (pps <= 24.5) return 31;
  if (pps <= 40.5) return 32;
  if (pps <= 61.5) return 40;
  if (pps <= 122.9) return 41;
  return 42;
}
function avcProfileHex(profile) {
  const p = String(profile || '').toLowerCase();
  if (p.includes('constrained baseline') || p.includes('baseline')) return '42';
  if (p.includes('main')) return '4d';
  if (p.includes('high 10')) return '6e';
  if (p.includes('high 4:2:2')) return '7a';
  if (p.includes('high 4:4:4')) return 'f4';
  return '64'; // high
}
function avcCodecString({ profile, level, width, height, fps }) {
  const lvl = level && level > 0 ? level : avcLevel({ width, height, fps });
  return `avc1.${avcProfileHex(profile)}00${lvl.toString(16).padStart(2, '0')}`;
}

// Re-encode caps by height: the ceiling a lower rung may reach, never above
// the rung above it (see clamp below). Real 1080p masters land on 2.0/1.1 Mbps
// for 720p/480p; a low-bitrate source produces lower rungs proportionally.
const ENCODE_CAPS = { 1080: 4500, 720: 2000, 480: 1100, 360: 650, 240: 400 };
const LADDER_HEIGHTS = [1080, 720, 480, 360, 240];

function even(n) { return Math.max(2, Math.round(n / 2) * 2); }

/**
 * @param {object} probe  output of probe()
 * @param {object} opts   { segmentSeconds, keyframeGaps }
 */
function planLadder(probe, opts = {}) {
  const segmentSeconds = opts.segmentSeconds || SEGMENT_SECONDS;
  const maxFirstSegmentBytes = opts.maxFirstSegmentBytes || MAX_FIRST_SEGMENT_BYTES;
  const gaps = opts.keyframeGaps || null;
  const fps = probe.fps || 25;

  const remuxReasons = [];
  let canRemux = true;
  if (probe.videoCodec !== 'h264') { canRemux = false; remuxReasons.push(`video codec is ${probe.videoCodec}, not h264`); }
  if (probe.hasAudio && !['aac', 'mp3'].includes(probe.audioCodec)) { canRemux = false; remuxReasons.push(`audio codec is ${probe.audioCodec}, not HLS-copyable`); }
  if (probe.pixFmt && !/^yuv420p$|^yuvj420p$/.test(probe.pixFmt)) { canRemux = false; remuxReasons.push(`pixel format is ${probe.pixFmt}`); }
  const bytesPerSecond = ((probe.videoBitrateKbps || 0) + (probe.audioBitrateKbps || 0)) * 1000 / 8;
  const firstSegmentBytes = gaps ? Math.round(gaps.maxGapSeconds * bytesPerSecond) : null;
  if (!gaps) { canRemux = false; remuxReasons.push('keyframe scan unavailable, cannot bound the first segment'); }
  else if (gaps.maxGapSeconds > (opts.maxRemuxSegmentSeconds || MAX_REMUX_SEGMENT_SECONDS)) {
    canRemux = false;
    remuxReasons.push(`keyframe gap ${gaps.maxGapSeconds}s would make ${gaps.maxGapSeconds}s segments`);
  }
  else if (firstSegmentBytes > maxFirstSegmentBytes) {
    canRemux = false;
    remuxReasons.push(`first segment would be ${(firstSegmentBytes / 1048576).toFixed(1)} MB (keyframe gap ${gaps.maxGapSeconds}s)`);
  }

  const topMode = canRemux ? 'copy' : 'encode';
  const audioKbps = probe.hasAudio ? Math.min(probe.audioBitrateKbps || 128, 160) : 0;
  const srcKbps = probe.videoBitrateKbps || Math.round((probe.formatBitrate || 2000000) / 1000);

  const shortSide = Math.min(probe.width, probe.height);
  // A re-encoded top rung at CRF 16 lands a little above a compressed source;
  // declare that expectation rather than a made-up cap.
  const topEncodeKbps = Math.max(600, Math.round(srcKbps * 1.35));
  const TOP_CRF = Number(process.env.HLS_TOP_CRF || 18);

  const top = {
    name: 'source',
    label: `${shortSide}p`,
    width: probe.width,
    height: probe.height,
    mode: topMode,
    videoKbps: topMode === 'copy' ? srcKbps : topEncodeKbps,
    audioKbps,
    crf: topMode === 'encode' ? TOP_CRF : null,
    maxrateKbps: topMode === 'encode' ? Math.max(Math.round(srcKbps * 2.5), 3000) : null,
    bufsizeKbps: topMode === 'encode' ? Math.max(Math.round(srcKbps * 5), 6000) : null,
    codecs: avcCodecString({ profile: topMode === 'copy' ? probe.videoProfile : 'high', level: topMode === 'copy' ? probe.videoLevel : null, width: probe.width, height: probe.height, fps }),
    reason: topMode === 'copy' ? 'lossless stream copy into a new fragmented MP4 container' : `re-encoded CRF ${TOP_CRF} at source resolution: ${remuxReasons.join('; ')}`,
  };

  // Lower rungs: the two largest standard heights below the source, measured
  // on the short side (portrait sources are labelled by their short side, the
  // same way the app's quality ladder labels them).
  const ladderHeights = LADDER_HEIGHTS.filter((h) => h <= shortSide - 40).slice(0, 2);
  const rungs = [top];
  let aboveKbps = top.videoKbps + top.audioKbps;
  for (const h of ladderHeights) {
    const byCap = ENCODE_CAPS[h] || 800;
    // A lower rung has to be a real step down: at most 65% of the rung above,
    // never above its own height's cap. Below 120 kbps there is nothing worth
    // shipping, so the ladder simply stops.
    const target = Math.round(Math.min(byCap, aboveKbps * 0.65));
    if (target < 120) break;
    const width = even((probe.width / probe.height) * h);
    const audio = Math.min(64, audioKbps || 64);
    rungs.push({
      name: `${h}p`,
      label: `${h}p`,
      width,
      height: h,
      mode: 'encode',
      videoKbps: target,
      audioKbps: audio,
      crf: null,
      maxrateKbps: Math.round(target * 1.1),
      bufsizeKbps: target * 2,
      codecs: avcCodecString({ profile: 'high', level: null, width, height: h, fps }),
      reason: `weak-network rung at ${Math.round((h / shortSide) * 100)}% of source height`,
    });
    aboveKbps = target + audio;
  }

  for (const r of rungs) {
    const total = r.videoKbps + (r.audioKbps || 0);
    r.bandwidth = Math.round(total * 1000 * 1.08); // peak, includes container overhead
    r.averageBandwidth = Math.round(total * 1000);
  }

  return {
    segmentSeconds,
    keyframeScan: gaps,
    firstSegmentBytes,
    topMode,
    topModeReason: top.reason,
    rungs,
    source: { width: probe.width, height: probe.height, videoKbps: srcKbps, audioKbps, audioCodec: probe.hasAudio ? probe.audioCodec : null, durationSeconds: probe.durationSeconds },
  };
}

/**
 * Fingerprint of the plan itself. The output prefix includes it, so changing
 * the ladder policy (segment length, rung caps, CRF) produces a new prefix
 * instead of re-using objects built under the old policy — objects are
 * immutable and never overwritten, so a policy change that kept the prefix
 * would silently keep serving the old renditions.
 */
function planFingerprint(plan) {
  const crypto = require('node:crypto');
  const shape = {
    segmentSeconds: plan.segmentSeconds,
    rungs: plan.rungs.map((r) => ({ name: r.name, mode: r.mode, width: r.width, height: r.height, videoKbps: r.videoKbps, audioKbps: r.audioKbps, crf: r.crf })),
  };
  return crypto.createHash('sha256').update(JSON.stringify(shape)).digest('hex').slice(0, 8);
}

module.exports = { planLadder, planFingerprint, SEGMENT_SECONDS, avcCodecString, avcLevel, ENCODE_CAPS, LADDER_HEIGHTS };
