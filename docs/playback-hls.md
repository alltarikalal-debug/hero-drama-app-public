# Playback: HLS transcoding and instant start

Goal (owner's words): playback should feel like TikTok: it starts instantly,
it does not stutter, and it never stalls between episodes. Today the backend
serves one MP4 per episode; there is no segmenting and no transcoding anywhere,
which is the cause of the stutter.

## The one line the app lane must follow

**Start on the highest rung the measured throughput can carry, upshift to the
top rung as soon as the connection can carry it, drop only when the network
forces it, and never cap the top rung for data saving. On a good connection
that is the top rung from the first frame.**

The fast start comes from starting lower on a slow link, not from HLS by
itself: HLS is what makes starting lower possible without giving up the top
rung later. Compatible sources use a lossless remux for the top rung; sources
that cannot be copied are re-encoded. The first seconds of a weak-connection play are lower resolution by
design, and the player climbs back as soon as the link allows.

## What exists now

Per episode: an ffmpeg transcode to HLS with fMP4 segments and a 2-3 rung
ladder, uploaded to object storage under the media library's path rules, with
the original file untouched. A job queue runs it in the background, reports
progress, retries, and never publishes a partial result. The playback endpoint
adds a signed manifest URL when a transcode exists and falls back to the current
signed MP4 when it does not.

| file | role |
|---|---|
| `hls/ladder.js` | decides which rungs use stream copy and which re-encode |
| `hls/transcode.js` | ffmpeg invocation per rung, master playlist, per-rung stats |
| `hls/jobs.js` | queue, lease, retry/backoff, progress, publish record |
| `hls/worker.js` | the background process; the only caller of ffmpeg |
| `hls/storage.js` + `hls/sigv4.js` | local disk or any S3-compatible bucket, SigV4 on node:crypto |
| `hls/sign.js` | per-viewer, per-object, expiring URLs for manifest and segments |
| `hls/index.js` | the additive playback field, the serve route, admin routes |
| `hls/source.js` | reads the source (never writes it) and names the output prefix |

## The ladder rule (quality first)

The owner's rule outranks bandwidth: the top rung is a near-lossless copy of
the source at its own resolution, and it is the default. Lower rungs exist only
for weak connections.

- **Remux, always when the source allows it.** H.264/AAC sources are copied
  (`-c copy`): no re-encoding, but a new fragmented MP4 container. A 30 s clip remuxes in
  about a second. The source's segment length is accepted: a 10-second segment
  on the top rung costs nothing on a good connection, which is exactly where
  that rung plays. (Decision of 17 Dec 2026, `HLS_MAX_REMUX_SEGMENT_SECONDS=15`.)
- **Re-encode only when a remux would break playback**: HEVC or another codec
  players will not take in fMP4, or a first segment so large it could not start
  quickly (a long GOP at a high bitrate). Then the top rung is CRF 18 at the
  source's own resolution.
- **Lower rungs** are two real steps down, each capped at 65% of the rung above
  and at a per-height ceiling, re-encoded with 2-second keyframes so a weak
  connection has something small to start on.

## Verified with real runs

All of this ran here, on real files, with real ffmpeg.

**Real episode file** (`wolf-king-twins_ep01.mp4`, 720x1280, 75 s, 3.4 MB,
10-second keyframe gaps):

- ladder: 720p **remux of the source** (not a byte-identical file) / 480p 233 kbps /
  360p 183 kbps; 8.4 MB of output across the three rungs
- full transcode 20 s on 1 core; the remux rung alone is under a second
- served by the real backend: master 200 (944 B), variant 200 (3.8 KB), first
  segment 200 (173 KB), `init.mp4` 200 (1.4 KB); `init + first segment` probes
  as h264 720x1280 + aac, duration 3.86 s
- the gate compares ordered encoded video and audio packet hashes in the source
  and the published top rendition. The source file itself is unchanged (SHA-256
  and mtime), while the fragmented MP4 container bytes differ.

**Startup, 1080p master** (`test/measure-startup-1080p.mjs`: synthetic
1080x1920 30 s ~5 Mbps master, 2-second GOP, remuxed top rung):

| bytes before the first frame | 8 Mbps | 4 Mbps | 2 Mbps | 1 Mbps |
|---|---|---|---|---|
| MP4 (moov + 2 s), 1314 KB | 1.35 s | 2.69 s | 5.38 s | 10.77 s |
| HLS top rung (remux), 1434 KB | 1.47 s | 2.94 s | 5.87 s | 11.74 s |
| HLS 480p rung, 236 KB | 0.24 s | 0.48 s | 0.97 s | 1.94 s |

The third row is the point: on a weak connection the player starts on a small
segment instead of waiting ten seconds for a megabyte of MP4, then climbs to the
top rung. The top rung costs the same as the MP4 because it *is* the source's
bytes; the 30 s 1080p transcode took 18 s.

**On the 75 s trial asset**, at 1.5 Mbps HLS needs 174 KB before the first frame
against 146 KB for the MP4 (that source is already small); at 0.5 Mbps the
lowest rung starts in 1.0 s against 2.4 s for the MP4.

**Failure and retry**, driven by the test suite:

- a source that cannot be read fails the job, publishes nothing, and the episode
  keeps answering with no `hls` key (the MP4 path)
- a failed attempt requeues with 30 s / 120 s / 480 s backoff; after
  `maxAttempts` the job ends `failed` and still publishes nothing
- enqueue returns in ~21 ms with a queued job; no request ever runs ffmpeg

**Signed URLs**: every manifest and segment URL carries `u`, `exp`, `sig` over
`hls.<episodeId>.<userId>.<exp>.<objectPath>`. Tampered signature, another
viewer's id, and an expired URL all answer 403. The existing MP4 token
(`/playback/verify`) still validates, unchanged.

**Contract**: the playback response before a transcode has exactly the old keys
(`videoUrl`, `qualities`, `captionLanguages`, `blurSegments`, `playbackToken`,
`signedVideoUrl`); after one, the same keys plus `hls`. Nothing else moved.

**SigV4**: our signing matches the published AWS presigned-URL example vector
byte for byte, and the R2/S3 provider was exercised against a local
S3-compatible stand-in that verifies our signatures. No live R2 credentials
exist for this workstream, so nothing here claims a live bucket test.

Run them:

```
node test/stream-playback-hls.mjs        # 48 checks, ~20 s (real ffmpeg)
node test/measure-startup-1080p.mjs      # startup table, ~35 s
```

## Delivery of segments: redirect now, edge Worker next

`HLS_SERVE_MODE=redirect` is the default. The API serves signed playlists and
redirects segments to short-lived storage URLs. If storage cannot sign, the
segment request fails without reading the object. `HLS_SERVE_MODE=proxy` is an
explicit local-only setting; the API refuses to start with it in production.

Per-viewer signed URLs mean every URL is unique, so a shared CDN cache cannot
serve one viewer's segment to another. That is the planned upgrade, not built
tonight and not claimed as working: a Cloudflare Worker on the media hostname
validates the `u`/`exp`/`sig` token, strips it, and fetches the object, so the
cache key becomes the path and a segment is cached once for all viewers. What it
buys: CDN hit rate on segments (the bulk of the bytes), less origin traffic, and
the same per-viewer authorization. It needs the owner's R2 credentials to test,
which do not exist yet.

## Where it stands

- Branch `ws9/hls-playback`, based on the public mirror's `main`. **Not pushed
  to `wip/integration`**; the foundation owner has not said the base is ready.
  The private repo is not reachable from this sandbox (no push credential), so
  the branch is handed over as a git bundle plus a patch.
- `routes.js` is untouched on the branch; the wiring is
  `src/features/playback/patch/playback-hls-routes.patch`, applied and verified
  in a scratch copy of the real backend.
- Migration `backend/migrations/0021_playback_hls.sql` (MySQL) needs renumbering
  if 0021 is taken.

## When R2 credentials are absent

Honest failure, never a false success. With no bucket configured: the admin
transcode request answers **503 STORAGE_NOT_CONFIGURED** naming the missing
variables, the worker entry refuses to start (exit 2), the health endpoint
reports `configured: false`, and playback keeps serving the original MP4 with no
`hls` key. Nothing is written to the app server's disk unless
`HLS_ALLOW_LOCAL_STORAGE=1` is set for a development run, and no file is ever
presented as a transcode when it was not one.

## Known gaps, stated plainly

1. **Dubbed episodes are not transcoded.** `episode_dubs` rows still play their
   MP4; only an episode's primary video gets HLS. This is a known gap, not a bug.
2. **Preloading the next three episodes is app-side** (the app lane owns it).
   What the backend provides is stable, immutable segment URLs per source
   version, so a prefetch warms real objects.
3. **Worker capacity.** One core here; the worker defaults to one job at a time.
   A 40-minute 1080p episode is minutes of CPU per rung, so the worker needs its
   own box or several workers behind the queue.
