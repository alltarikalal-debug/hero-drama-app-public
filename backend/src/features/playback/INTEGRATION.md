# Wiring HLS into the backend (playback workstream)

Everything lives in `backend/src/features/playback/`. Nothing outside this
folder was edited on the branch: the only change `routes.js` needs is in
`patch/playback-hls-routes.patch` (four hunks, all additive). That file is
owned by the foundation/route owners, so it is shipped as a patch, per the
"do not edit a file another stream owns" rule.

## Apply the patch

```
cd <repo root>
git apply backend/src/features/playback/patch/playback-hls-routes.patch
```

What the four hunks do:

1. `require` + construct the module once, next to `captions` (`createPlaybackHls({ get, all, run })`).
   Construction is inert: no storage connection, no timers, no work.
2. In `GET /episodes/:id/playback`, after `const out = {...}`: `const hls = playbackHls.payloadFor(e, user); if (hls) out.hls = hls;`
   Every existing key keeps its exact value and position.
3. A public route for `/playback/hls/*`, registered before the auth gate
   (a player fetching a segment carries no bearer token; the per-viewer
   signature on the URL is the credential, same idea as the CDN check on the
   MP4 path). It only matches paths under `/playback/hls/`.
4. In `adminHandle`, delegate `/playback/hls*` to `playbackHls.adminHandle`.

## Database

`backend/migrations/0021_playback_hls.sql` (MySQL) creates `transcode_jobs` and
`episode_hls`. Renumber if 0021 is taken on the line of record. The SQLite dev
database creates both tables at boot from `jobs.js` (`ensureSchema`), so no
migration step is needed locally. `DB_DIALECT=mysql` switches the single
dialect-specific statement (the publish upsert).

## Run the worker

```
node scripts/hls-worker.mjs        # same as: npm run hls:worker
```

The `scripts/` entry is the supervisor's target; `patch/playback-hls-package.patch`
adds only the `hls:worker` npm script (one line, no reformatting). Its own
process, one job at a time by default. It is the only thing that runs ffmpeg.
Restart-safe: a job whose worker died is reclaimed when its lease
(`HLS_LEASE_MINUTES`) expires, and `recoverStale()` requeues leftovers at boot.
SIGTERM finishes the current job and exits; the lease makes a hard kill safe.

**No storage configured means no worker.** If the R2 variables are absent the
entry refuses to start (exit 2, listing the missing names) instead of writing
HLS to the app server's disk and calling it published. `HLS_ALLOW_LOCAL_STORAGE=1`
opts into local disk for development only.

## What the playback path does when R2 credentials are absent

Honest failure, never a false success:

- `POST /admin/playback/hls/episodes/:id/transcode` answers **503
  STORAGE_NOT_CONFIGURED** naming the missing variables. Nothing is queued.
- `GET /admin/playback/hls/health` reports `storage.configured: false` and the
  missing names.
- Any job a worker does claim fails with that reason; nothing is published.
- `GET /episodes/:id/playback` keeps returning the original MP4 with no `hls`
  key. The client plays the file it plays today, and no unencoded file is ever
  presented as a transcode.

## Env

See the HLS block in `backend/.env.example`. The ones that matter:

| var | default | meaning |
|---|---|---|
| `PLAYBACK_SIGNING_SECRET` | — | **required**: no secret, no HLS (the endpoint stays on MP4) |
| `PLAYBACK_HLS_URL_TTL_SECONDS` | 1800 | lifetime of a signed manifest/segment URL |
| `HLS_SEGMENT_SECONDS` | 2 | target segment length |
| `HLS_TOP_CRF` | 18 | quality when the top rung must be re-encoded |
| `HLS_MAX_FIRST_SEGMENT_BYTES` | 2000000 | above this, a remux starts too slowly |
| `HLS_MAX_REMUX_SEGMENT_SECONDS` | 4 | above this keyframe gap, the top rung is re-encoded for short segments |
| `HLS_SERVE_MODE` | redirect | 302 for segments when storage can sign; `proxy` is explicit local/test only and refused in production |
| `R2_ENDPOINT` / `R2_BUCKET` / `R2_ACCESS_KEY_ID` / `R2_SECRET_ACCESS_KEY` | — | unset = local disk (`HLS_STORAGE_DIR`) |

## What to align with the other streams

- **Media library (WS2)**: this module reads and writes objects through
  `storage.js`, which speaks the same SigV4-only, no-SDK rules. Env names are
  the `R2_*` set; if the media library lands different names, pass its client
  in instead (`createPlaybackHls({ storage })`) rather than duplicating config.
  Output keys follow the library's own rule — the original's directory and base
  name — plus content and plan hashes:
  `media/episodes/<series>/ep01.<srchash8>-<planhash8>.hls/{master.m3u8,<rung>/...}`.
  If the library exposes a canonical `keyFor()`/`mediaUrl()`, use it here for
  the source key; `sourceKeyFor()` is the stand-in.
- **Foundation (WS0)**: needs the migration applied and the worker run as a
  second process (a separate Render/Worker service or a supervisor). The web
  service must not run the worker on the same process as request handling for
  long files.
- **App lane (WS8)**: the payload is additive — `data.hls.manifestUrl` (signed,
  absolute when `PUBLIC_BASE_URL` is set), `data.hls.expiresAt`, and
  `data.hls.ladder` for the quality menu. The master playlist lists the top
  rung first; players should start there and drop only when bandwidth forces
  it, then climb back. Nothing else about the playback response changed.
- **Contract gate (WS8)**: `data.hls` must be optional in the gate. A response
  without it is valid and is what a shipped client gets when no transcode
  exists.
