# WS2 — media library on Cloudflare R2

Owner: WS2. Everything here is inside `backend/src/features/media/`, plus the
migration `backend/migrations/0050_media.sql`, the screen
`backend/public/admin/screens/175-media.html` + `js/175-media.js`, and
`backend/test/stream-media.mjs`. No shared file was edited.

## What is here

| File | What it does |
|---|---|
| `sigv4.js` | AWS Signature V4 on `node:crypto`, header and query-string forms. No SDK. |
| `storage.js` | Provider adapter: `r2` (any S3-compatible endpoint, path-style) and `local`. PUT/GET/HEAD/DELETE/list, presigned PUT and GET, and `healthCheck()`. |
| `cdn.js` | `origin` / `cloudflare` / `bunny` / `cloudfront` / `custom`, with an honest `warning` when the chosen network has no base URL. |
| `mediaUrl.js` | The single URL builder. `mediaUrl(asset, 'thumb')`, `mediaDescriptor(asset)` for app payloads. |
| `blurhash.js` | BlurHash encoder (reference algorithm, no dependency). |
| `imageVariants.js` | Three WebP sizes + blurhash from one decode, via `sharp` when present. |
| `service.js` | Upload / replace / delete / move / import / list, the rules below, and the audit rows. |
| `routes.js` | `/api/v1/admin/media/*` and the public `/api/v1/media/file/*`. |
| `settings.js` | The six `media_*` settings, validated and stored in the `settings` table. |
| `testkit/` | Test-only: an S3 stand-in that verifies signatures, and an in-memory db for the stream test. |

## The rules, and where they are enforced

- **The original filename is kept exactly.** `service.normaliseFileName()` refuses
  only what is not a name (a slash, NUL, control characters, `.`/`..`). Spaces,
  `#`, `&`, `%`, Arabic and emoji pass through untouched.
- **The key is the full path.** `dir` + `fileName`; `fileName` and `storagePath`
  are separate columns so a future rename is metadata, not a re-upload.
- **No silent overwrite.** Uploads send `If-None-Match: *` and the table has
  `UNIQUE (provider, storagePathHash)`; a second upload of the same key is a 409.
  Replacing is `POST /admin/media/:id/replace` and nothing else.
- **Video never passes through the app.** `POST /admin/media/presign` returns a
  presigned PUT, the browser uploads straight to the bucket, and
  `POST /admin/media/complete` records what the bucket actually holds (size and
  type come from a HEAD, not from the browser).
- **Delete is refused while the catalog uses the file.** `service.usageOf()`
  scans series/episodes/episode_dubs/sponsors references; the 409 names them.
- **Unlink never deletes objects.** The original and derivatives stay in storage.
  There is no force override or purge endpoint. Import only registers rows; move
  verifies the copy and keeps the source. The public route requires a registered
  asset or a variant explicitly listed on one.
- **Credentials live in env only.** Read at call time, never stored, never
  returned: the storage endpoint reports which variables are *missing*, never a
  value.

## Environment

```
R2_ACCOUNT_ID           account id (endpoint derived from it)
R2_ENDPOINT             full endpoint URL; overrides the derived one (MinIO, AWS, ...)
R2_BUCKET               bucket name
R2_ACCESS_KEY_ID        access key id
R2_SECRET_ACCESS_KEY    secret access key
R2_SESSION_TOKEN        optional temporary-credential token
R2_REGION               default 'auto'
R2_PUBLIC_URL           public bucket domain used to build media URLs
BUNNY_CDN_BASE_URL      when media_cdn = bunny
CLOUDFRONT_CDN_BASE_URL when media_cdn = cloudfront
MEDIA_LOCAL_DIR         local provider root (default <backend>/data/media)
PUBLIC_BASE_URL         makes relative media URLs absolute
```

`S3_*` names are accepted as fallbacks for the same values.

## Routes

```
GET    /api/v1/admin/media                 list (+stats)
GET    /api/v1/admin/media/storage         provider, CDN, limits, derivative availability
POST   /api/v1/admin/media/storage         switch provider / CDN / limits
GET|POST /api/v1/admin/media/health        real bucket round trip, per-step result
POST   /api/v1/admin/media/upload          image/small file (base64 JSON)
POST   /api/v1/admin/media/presign         presigned PUT for video
POST   /api/v1/admin/media/complete        record a direct upload
POST   /api/v1/admin/media/import          register what is already in the bucket
GET    /api/v1/admin/media/:id             one asset, incl. where it physically lives
POST   /api/v1/admin/media/:id/replace     explicit overwrite
POST   /api/v1/admin/media/:id/regenerate  rebuild derivatives
POST   /api/v1/admin/media/:id/move        copy to the other provider
DELETE /api/v1/admin/media/:id             unlink the row, refused while in use
GET    /api/v1/media/file/<key...>         public read for images and documents; video answers 404
```

## Public or signed, and why

- **`GET /api/v1/media/file/<key>` is public for images and documents.** Posters,
  hero art, episode thumbnails, sponsor logos and CMS images are drawn by the app
  in lists, on a home screen, before a session is guaranteed. A signed URL per
  poster would mean the app cannot render a list without a token, and every CDN
  cache entry would be unique per user — the CDN would stop being a CDN. These are
  public marketing assets; the website serves the same files.
- **Video is not served here, and never signed for an anonymous caller.** Playback
  owns video: `/episodes/:id/playback` checks the entitlement (coins or VIP) and
  signs its own URL. A public route that answered with a signed URL would hand a
  paid episode to anyone who guessed a key, which is exactly what the unlock model
  exists to prevent. So the route refuses video keys with 404, and `mediaUrl()`
  returns null for a video when no CDN or public bucket URL is configured instead
  of a dead link.
- **Every admin media route stays behind the admin gate.** Upload, replace, move,
  delete, import, storage and health are not public in any configuration.

Making the file route public in the app's auth gate is one clause in
`src/routes.js`'s PUBLIC list, filed as `patches/0005-routes-public-media.patch`.
Until that patch is applied the base's gate answers 401 before the route is
reached, and the suite reports that as PENDING by name rather than passing
quietly.

## State at handoff (17 Dec 2026)

Verified by real runs on the new base (`node test/stream-media.mjs`, 30 checks,
0 failures, output in `backend/test/STREAM_MEDIA_RUN.txt`):

- SigV4 matches both AWS published examples byte for byte, and cross-checked
  against the official AWS signer in a scratch directory (header signing and
  presigning match; the only difference is the presign payload-hash policy,
  `UNSIGNED-PAYLOAD`, which is what a browser upload needs).
- blurhash matches the reference library on generated and real images.
- The storage adapter round-trips through an S3 stand-in that verifies every
  signature: signed writes, 412 on a second write of the same key, listing,
  presigned PUT, and a tampered signature refused.
- The HTTP surface end to end: upload with `My Poster #1 (final) & 50% off ❤️.png`,
  three WebP derivatives + blurhash, duplicate refused, delete refused while in
  use, replace, delete, provider switch to local and back, import, video presign.

**Not verified, and not claimed:** no live R2 bucket was contacted — the bucket
credentials are not in hand. The MySQL-backed server path (section F of the test)
did not run here because no MySQL server is reachable in this environment; it
skips loudly and will run where one is.

## The base this sits on

Ported onto `ws0-on-integration` (27fe4dfb). Two adaptations were needed and
both are in the stream's own files:

1. `service.useDb(db)` — the data module the registry mounts the feature with is
   the one used, so there is no second pool.
2. The screen registers with the shell: `js/175-media.js` ends in
   `HD.register({id:'media', load})`, and `screens/175-media.html` is discovered
   by the same manifest every other screen uses. `index.html` is not touched and
   no patch asks for it — that file belongs to the dashboard split stream, which
   replaces it with a shell plus `boot.js`. The nav entry comes from the shell's
   manifest; if that manifest is a list, `media` is one line in it (the shell
   owner's file, not this stream's).

## Foundation dependency (read before rebasing)

This stream is written against the WS0 foundation as merged into `main`
(PR #4): the feature registry (`register({app, admin, helpers, db})`), the async
MySQL `db`, the migrations runner, `src/http.js`, and the admin shell with
`HD.register({id, load})` and `screens/` + `js/` discovery.

The registry contract is `register({app, admin, helpers, db})`, the data layer is
async MySQL, and migrations are numbered files under `backend/migrations/` — all
of which this stream already used, so the port was the two seams in
`PORT_PLAN.md` and nothing else. **MySQL is settled for the new base**, so
`0050_media.sql` stays MySQL DDL; no SQLite variant is written.

Everything in `sigv4.js`, `storage.js`, `cdn.js`, `blurhash.js`,
`imageVariants.js` and `mediaUrl.js` is foundation-independent and ports as is.

## Requests to the foundation owner

`patches/` holds the shared-file changes this stream needs. They are not applied
here.

- `0001-shared-files.patch` — `sharp` in `package.json` (approved by the owner on
  17 Dec 2026: Node has no WebP codec and hand-rolling one is not on the table, so
  this is the one dependency the project takes on purpose), the regenerated
  `package-lock.json` so `npm ci` stays in sync, and the six `media_*` keys in
  `src/settings.js`. Without sharp, uploads still work and each row records why
  there are no derivatives, never silently.
- `0002-src-mediaUrl.js.patch` — creates `backend/src/mediaUrl.js` as the
  documented path, re-exporting from this stream, so consumers outside it import a
  stable path.
- `0003-routes-consumers.md` — the call sites in `routes.js` that should switch to
  `mediaUrl()` instead of `absUrl()` on media fields. Instructions, not a diff,
  because those line numbers move on every merge.
- `0005-routes-public-media.patch` — the one clause that adds the media file route
  to the PUBLIC list in `src/routes.js`. Without it the app cannot fetch a poster
  before signing in; with it, video stays refused inside the route.
