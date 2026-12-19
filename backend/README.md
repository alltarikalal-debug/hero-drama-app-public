# HERO DRAMA Backend

Zero-dependency Node.js (≥22, built on Node 24) API for the HERO DRAMA Flutter app.
Only built-ins: `node:http`, `node:crypto`, `node:sqlite`. No npm install needed.

## Storage choice
**`node:sqlite` (`DatabaseSync`)** — verified loading in this VM on Node v24.22.1
(`node -e "require('node:sqlite')"` succeeds). DB file: `DB_PATH` (default `data/app.db`, WAL mode).
A JSON-file store was therefore not needed.

## Media: how a provider move works

`POST /api/v1/admin/media/:id/move` re-points a row; it never moves bytes. The
object has to be in the target store first (`rclone copyto` between the bucket and
`MEDIA_LOCAL_DIR`); the call then verifies it with a HEAD (size, and the bucket's
MD5 ETag against the local file hashed as a stream) and checks every derivative
the row advertises, and only then changes `provider` and `storagePathHash`. Nothing
is read into this process, written by it, or deleted from the source, so **a moved
asset exists twice**: the old copy stays where it was and the row no longer
references it. That is deliberate ("nothing is ever deleted"); it is not a leak,
and it must not be given a cleanup job.

The local provider's root is `MEDIA_LOCAL_DIR` when it is set. Without it,
production uses `/var/lib/herodrama/media`, deliberately outside the release
directory: a deploy installs a new release directory and flips the symlink, so a
local move that wrote under the release would lose its files on the next flip.
Development keeps the checkout's `backend/data/media`.

The fallback route `GET /api/v1/media/file/<key>` still reads whole **images** into
the process; video is refused there and served by the signed playback path. Images
are kilobytes and that route is what keeps a poster working when no CDN is
configured, so the rule's video concern does not apply to it.

## Deploy
The image is built from the **repo root**, not from `backend/`: it serves the
app's posters, so `short-drama-mobile/assets/posters` has to be in the build
context (`render.yaml` `dockerContext: .`, `.dockerignore` keeps the context
small). The Dockerfile copies `backend/` and those posters and sets
`POSTER_DIR=/app/posters`; in a plain checkout the server falls back to
`../short-drama-mobile/assets/posters` (see `src/paths.js`).

The gate checks what can be checked without Docker: every `COPY` source exists
in the context and is not excluded by a `.dockerignore` rule (`R14`), and every
poster URL the catalogue can emit resolves to a file (`R13`).

**The image build itself has never been run in this environment.** The first
deploy after a change to the Dockerfile, `render.yaml` or `.dockerignore` is
that build's first test.

## Run
```bash
cd backend
# LOCAL DEVELOPMENT ONLY. FIREBASE_AUTH_DEV=1 means ANY non-empty string is a
# valid login and, with no REVENUECAT_WEBHOOK_SECRET, an unsigned purchase webhook
# applies. Never put this line in a deploy: the server refuses to start with it
# when NODE_ENV=production (server.js:19), and production also needs a JWT_SECRET of
# at least 32 characters and an ADMIN_TOKEN of at least 16.
export PORT=8080 JWT_SECRET=change-me ADMIN_TOKEN=change-me FIREBASE_AUTH_DEV=1
npm start          # node src/server.js
curl http://localhost:8080/health
```
## Environment variables

Every variable the server reads is in `.env.example`, with its default and what breaks
without it. Nothing reads a `.env` file: export the values, or `set -a; source .env; set +a`.

Six have no default, and none of them was documented until now. Each one is a feature that
is silently off until it is set:

| variable | what is off without it |
| --- | --- |
| `REVENUECAT_WEBHOOK_SECRET` | `POST /webhooks/revenuecat` answers 503 `WEBHOOK_NOT_CONFIGURED` outside dev auth mode, so no purchase is ever recorded and no VIP is ever granted. |
| `ONESIGNAL_APP_ID` | `/config` ships an empty `push.oneSignalAppId`; the app has no push identity. |
| `ONESIGNAL_API_KEY` | every broadcast fails; push is silently unavailable. |
| `ONESIGNAL_API_URL` | only matters behind a proxy or on a self-host; default `https://api.onesignal.com/notifications`. |
| `PUBLIC_BASE_URL` | posters, thumbnails and push images are answered as relative paths, which a device outside the server's host cannot fetch. |
| `RENDER_EXTERNAL_URL` | the same thing on Render, which sets it automatically; any other host has to set one of the two. |

Two more names are built at runtime: `OAUTH_<PROVIDER>_APP_ID` and `OAUTH_<PROVIDER>_SECRET`.
A provider with no pair cannot complete `POST /auth/oauth/exchange`.

`render.yaml` sets `NODE_ENV`, generates `JWT_SECRET` and `ADMIN_TOKEN`, and sets
`FIREBASE_PROJECT_ID` and `DB_PATH`. It does not set any of the six above, so a fresh Render
deploy runs with purchases and push off until they are added in the dashboard.

`PREVIEW_AUTH_ENABLED` is separate: it turns on `POST /auth/preview`, which issues an
ordinary session for one fixed demo user so the dashboard can be used before sign-in exists.
Unset, the route answers 404 like any unknown path. Never enable it on a server real users
can reach.

The economy variables (`WELCOME_COIN_BONUS`, `EPISODE_UNLOCK_COIN_COST`, `AD_DAILY_CAP`,
`AD_REWARD_AMOUNT`) only seed the **settings store** on first boot; after that the
admin-editable store values win.

## Tests

```
cd backend && node test/run-tests.mjs
```

Boots the real server on a random port against a temp database (never touches
`data/app.db`), runs the whole suite, writes the full log to `test/LAST_RUN.txt`,
and exits non-zero if any case fails. The count is the runner's own: it prints
`SUMMARY: total=... passed=... known-gaps=...` as its last line, so it is never
quoted here. `test/LAST_RUN.txt` is generated and gitignored, not committed. Plain node, no dependencies, no `npm install`.

The suite runs with `USE_DEMO_DATA=1`, so the seed uses the built-in demo
catalogue (8 series, 10 episodes each). Without it the seed takes
`data/library.json`, which is metadata only and deliberately carries no episode
rows (F8 / R12 H1), so every route behind the playability filter returns an empty
list and the catalogue cases fail against a correct server. That flag is what a
fresh checkout needs to see the API with content in it; it is not a switch for
production data.

### A seed is written for two databases, not one
A migration can create a row the seed also writes. `0071_home_section_zh.sql`
creates the computed For You shelf, so a production database - which seeds no
demo content at all - still has a row to read its title from, and `src/seed.js`
writes that same id on a demo database. A plain `INSERT` is correct on an empty
database and wrong on one where anything got there first: on 2026-12-19 it ended
a fresh boot at `FATAL: database boot failed: Duplicate entry 'sec-foryou' for
key 'home_sections.PRIMARY'`, and every suite that needs a server went down
behind it. Write shelf, settings and reference inserts as `INSERT IGNORE` or
`ON DUPLICATE KEY UPDATE`, and name in a comment the row you are protecting and
why it may already be there.

### Known gaps

There are none. Every case asserts the behaviour the server has now, so the summary reads
`passed=62 failed=0 known-gaps=0`.

The mechanism stays for a case that genuinely cannot be made deterministic: it prints
`KNOWN-GAP <n> -- <reason>` on every run and does not count as a failure, and a case that
starts passing prints PASS and says the gap has closed. It is empty because a suite with
permanent exceptions is where the next real failure hides.

Five cases used to sit here because watch credit is 1x server wall-clock (F6R) and a fast
test cannot wait for wall-clock time. They advance the server's dwell clock instead:
`src/clock.js` is read by the watch-credit allowance and by the rewarded-ad minimum dwell,
and `POST /api/v1/admin/clock/advance` moves it behind the admin token, refusing outright
when `NODE_ENV=production`. Day keys, sessions and daily caps keep using real time.

| Case | Why it fails today |
| --- | --- |
| 24 | The settings-priced unlock path charges the episode's own bundle price, not the flat `episode_unlock_coin_cost`; the case predates the per-episode `coinCost` precedence. |
| 33 | Chest credit needs 30 credited watch seconds. F6R credits wall-clock elapsed since the day's first anchor, which a fast test cannot accumulate. |
| 34 | Watch-time claim needs 10 credited minutes, same wall-clock rule. |
| 35 | Mission progress needs credited watch seconds, same wall-clock rule. |
| 43 | A rewarded-ad claim now needs a single-use session token and a minimum ad age (F6); the case posts a bare claim. |
| 45 | Watch-minute assertions assume instant credit; F6R credits wall-clock elapsed. |
| 57 | Watch-time payout assertions assume instant credit; F6R credits wall-clock elapsed. |

## Auth modes (`POST /auth/firebase`)
Three modes, selected by env (see `auth.firebaseAuthMode`):
- **Real Firebase verification (production)** — set `FIREBASE_PROJECT_ID=<your-project-id>`. ID tokens are
  verified properly in `src/firebase.js`: RS256 signature against Google's public JWKS
  (`https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com`, fetched with
  `node:https` and cached per Cache-Control), `iss=https://securetoken.firebaseio.com/<project>`,
  `aud=<project>`, `exp`/`iat` checked. No Admin SDK, no npm deps. `FIREBASE_JWKS_URL` can override the JWKS
  endpoint (used by tests with a local stub keypair). The only remaining human step is creating the Firebase
  project and putting its id in the env — the code path is complete.
- **Dev mode** — only with `AUTH_DEV_MODE=1` (or the legacy `FIREBASE_AUTH_DEV=1`): accepts **any** non-empty
  `idToken`; if it looks like a JWT its `sub`/`email`/`name` claims are used, otherwise a stable user is
  derived from a hash of the token. ⚠️ Never ship dev mode.
- **Default (neither set)** — the endpoint rejects with `501 AUTH_NOT_CONFIGURED`, like production.

## Rate limiting
In-memory sliding-window limiter (`src/ratelimit.js`), keyed by client IP:
`POST /api/v1/auth/*` — `RATE_LIMIT_AUTH_MAX` (default 60) per `RATE_LIMIT_AUTH_WINDOW_MS` (default 1h;
tighten toward ~30 in production); all other `/api/v1/*` — `RATE_LIMIT_API_MAX` (default 600) per
`RATE_LIMIT_API_WINDOW_MS` (default 10 min). Blocked requests return `429 {error:{code:'RATE_LIMITED'}}`
with a `Retry-After` header. State is per-process (resets on restart, not shared across replicas) — mirror
the same limits on your reverse proxy / Firebase App Check for multi-instance deployments.

## Signed playback URLs
When `PLAYBACK_SIGNING_SECRET` is set, `GET /episodes/:id/playback` additionally returns
`playbackToken {exp, sig}` and a ready-made `signedVideoUrl` (the media URL plus `?exp=&sig=`).
`sig` is base64url HMAC-SHA256 over `${episodeId}.${userId}.${exp}`; `exp` is a Unix timestamp
(`PLAYBACK_URL_TTL_SECONDS`, default 3600). **Enforcement belongs at the edge:** put the media files behind
a CDN or reverse proxy that requires `exp`/`sig` on every media request and validates them — either by
calling `GET /api/v1/playback/verify?episodeId=&userId=&exp=&sig=` (200 = valid, 403 = invalid/expired)
or by recomputing the same HMAC at the edge with the shared secret. Without the secret set, playback
responses are unchanged and the verify endpoint returns 404.

## Pointing the Flutter app at this server
Set Firebase Remote Config **`api_base_url`** to this server's origin (e.g. `http://10.0.2.2:8080` for an Android
emulator, `http://localhost:8080` for iOS sim / web). The app calls `{api_base_url}/api/v1/...`.
For local debug you can also set `_debugApiBaseUrl` in `remote_config_service.dart`.

## Conventions
Base path `/api/v1`, `Authorization: Bearer <accessToken>`. Envelope: success `{"data":{...}}`,
error `{"error":{"code":"...","message":"..."}}` with matching HTTP status. Access JWT (HS256) 1h, refresh 30d with rotation.
Headers `X-Platform`, `X-Locale`, `X-App-Version`, `X-Device-Id` update the user row + `user_devices` upsert.
Episode list responses **never** include `videoUrl`; playback is entitlement-checked per request.

## Endpoints (app)
| Method | Path | Notes |
|---|---|---|
| POST | /auth/firebase | `{idToken, deviceId?}` → `{tokens{accessToken,refreshToken}, user}`; new users get welcome bonus + welcome notification |
| POST | /auth/refresh | `{refreshToken}` → same shape, rotation (old token revoked) |
| POST | /auth/relink | `{guestUserId}` merges guest coins/history/favorites/unlocks into current user |
| GET | /auth/me | `{user}` |
| DELETE | /auth/account | deletes user |
| GET | /categories | `{genres[]}` |
| GET | /genres/:id/series?limit | `{series[]}` |
| GET | /discover?filter=popular\|latest\|ranking&limit | `{series[]}` |
| GET | /for-you?limit · /search?q&limit | `{series[]}` |
| GET | /home?locale | `{sections[]}` each `{id,slug,title,subtitle,sectionType,sortOrder,series[]}` |
| GET | /series/:id | `{series, cast[], related[], isFavorite, isFollowing, isLiked, resumeEpisodeNumber}` |
| GET | /series/:id/episodes | `{episodes[]}` (no videoUrl) |
| GET | /episodes/:id/playback?lang | `{videoUrl}`; gated by the `premium_playback_mode` setting (see Settings): default `premium_content` = free→any auth, VIP-only→VIP, coin→unlocked, else 403; `lang` returns dub track when present |
| POST | /episodes/:id/unlock | deducts coinCost; insufficient → 402 `INSUFFICIENT_COINS` |
| POST | /series/:id/like `{like}` · /favorite `{add}` · /follow `{follow}` | `{success, likeCount?}` |
| GET | /me/library/my-list · /history?limit · /continue?limit | `{series[]}` / `{history[]}` |
| POST | /me/watch-history | `{seriesId, episodeId, episodeNumber, positionSeconds, durationSeconds, completed}` |
| GET | /me/coins | `{balance}` |
| GET | /rewards | `{coinBalance, claimedToday, currentDay, days[7], tasks[]}`; check-in amounts from the settings store (seeded from `kDailyCheckinRewards` [20,50,35,30,35,20,50]); only active reward tasks are listed |
| POST | /rewards/checkin | idempotent per day → `{success, coins}` (amount from settings `checkin_amounts`) |
| POST | /rewards/ad | grants settings `ad_reward_amount`, capped at settings `ad_daily_cap`/day; no grant when settings `ads_enabled` is off |
| POST | /rewards/tasks/:slug/complete | once per user; milestone tasks require progress ≥ target |
| POST | /content/view `{type, id}` | increments viewCount |
| GET | /notifications | `{items[], unread}` |
| POST | /notifications/read | `{ids:[...]}` or empty body = mark all |

Reward task slugs (match app): `connect_email`, `rate_app`, `invite_friend`, `enable_notifications`,
`series_watch_3`, `series_watch_10`, `series_watch_25`, `series_collect_5` (targets are the seeded task slugs; the client reads the server's list rather than a constant of its own).

## Phase 2 endpoints
| Method | Path | Notes |
|---|---|---|
| GET | /config | **Public, no auth, exempt from maintenance blocking.** `{maintenanceMode, premiumPlaybackMode, features{...21 booleans}, player{skipIntroWindowSeconds, skipIntroToSeconds, autoNextCountdownSeconds}, visual{defaultThemePreset, confettiEnabled, hapticsEnabled, accentColorOverride}, economy{episodeUnlockCoinCost, wheelFreeSpinsPerDay}}` — all mapped live from the settings store (player `player_*` flags, economy/visual/caption toggles) |
| GET | /discover?filter=ranking | Each series gains `rankDelta` vs the daily snapshot in `meta` key `rank_snapshot` (`prevIndex - currentIndex`, positive = moved up; first ever = all 0; a previous day's snapshot is used once, then today's order is saved) |
| GET | /episodes/:id/playback | Now also returns `qualities` (`1080p/720p/480p/360p`, all pointing at the resolved video/dub URL — real transcodes plug in there) and `captionLanguages` (ready caption langs incl. `orig`; `[]` when none or captions disabled) |
| GET | /rewards | Extended (all Phase 1 fields kept): `wheel{enabled, spinsLeft, freeSpinsPerDay, segments, extraSpinCost}`, `chests[{id, threshold, coins, claimed, unlocked}]`, `watchTime{enabled, minutesToday, coinsPerBlock, blockMinutes, claimableCoins, claimedCoinsToday, dailyCapCoins}`, `missions[{slug, title, description, coins, progress, target, completed, claimed}]` (active missions, `[]` when `missions_enabled` off), `currentStreak`, `xp`, `level`, `nextLevelXp`, `activeEvent{name, multiplier, endsAt}\|null`, `referralCode` |
| POST | /rewards/wheel/spin | 403 `FEATURE_DISABLED` when wheel off. Free spin while `freeUsed < wheel_free_spins_per_day`; else deducts `wheel_extra_spin_cost` (`coin_transactions` type `wheel_spin_cost`) or 402 `INSUFFICIENT_COINS`. Weighted random over `wheel_segments`/`wheel_weights` (uniform if lengths differ), winnings × event multiplier. +2 XP. → `{success, segmentIndex, coins, balance, spinsLeft}` |
| POST | /rewards/chests/:id/claim | `id` = `chest_<threshold>` from `chest_milestones`. 403 `CHEST_LOCKED` until distinct episodes watched today ≥ threshold; once/day (409 `ALREADY_CLAIMED`). Pays the **fixed** milestone coins — **no event multiplier on chests**. +5 XP |
| POST | /rewards/watch-time/claim | Pays `claimableCoins` (see economy below) with the event multiplier applied to the newly claimed amount; when nothing is claimable it mirrors `/rewards/ad` cap semantics: 200 `{success:false, coins:0}` |
| POST | /rewards/missions/:slug/claim | 404 unknown/inactive, 403 `MISSION_INCOMPLETE`, 409 `ALREADY_CLAIMED`. Pays mission coins (no multiplier), +10 XP |
| POST | /content/share `{seriesId}` | Increments today's `shares` daily-event counter (mission progress) |
| POST | /series/:id/like | With `like=true` also increments today's `likes` daily-event counter |
| POST | /auth/referral `{code}` | 403 when referrals off, 409 `ALREADY_REFERRED`, 400 `INVALID_CODE` (unknown or own code). Grants referrer `referral_bonus_referrer` and referee `referral_bonus_referee` (type `referral`) → `{success, coins}` (referee bonus) |
| GET | /auth/me | User object gains `referralCode`, `xp`, `level` |
| GET | /episodes/:id/captions | `{languages:[{lang, source, status}]}` — **ready tracks only**, never contains `videoUrl` |
| GET | /episodes/:id/captions/:lang | Raw WebVTT body, `Content-Type: text/vtt; charset=utf-8` (NOT the JSON envelope); 404 envelope when no ready track |
| GET/POST/PATCH/DELETE | /admin/missions[/:slug] | `{slug, title, description, metric, target, coins, sortOrder, active}`; `metric` enum: `watch_episodes\|watch_minutes\|likes\|shares\|checkin` |
| GET/POST/PATCH/DELETE | /admin/events[/:id] | `{name, multiplier, startsAt, endsAt, active}` — multiplier windows (see Events) |
| GET | /admin/captions | `{episodes:[{episodeId, seriesId, episodeNumber, title, tracks:[{id, lang, source, status}]}], jobs:[]}` (`jobs` is always empty: there is no generation job) |
| DELETE | /admin/captions/:trackId | Deletes one caption track |

## Phase 2 economy design
- **Watch accrual** — `POST /me/watch-history` (history upsert unchanged) also accrues
  `delta = clamp(newPosition - oldPosition, 0, durationSeconds || newPosition)` seconds into
  `watch_time_daily` for today, records distinct episodes/day in `watch_events`, and awards
  **+5 XP** the first time an episode is completed today.
- **XP & levels** — sources: check-in +10, reward-task complete +5, mission claim +10,
  chest claim +5, wheel spin +2, episode completed +5. Level thresholds:
  `xpForLevel(L) = 100*(L-1)^2` (L2 at 100 XP, L3 at 400…); `nextLevelXp = 100*level^2`.
- **Streaks** — consecutive days with `checkins` rows ending today (or yesterday if today
  is not claimed yet). Check-in payout is now
  `round((base_from_checkin_amounts + (level-1)*5 + min(streakBeforeToday,7)*2) * activeEventMultiplier)`,
  still idempotent per day with the same `{success, coins}` shape.
- **Events** — an event is active when `active=1 AND startsAt <= now <= endsAt` (highest
  multiplier wins when several overlap). The multiplier applies to **check-in, wheel
  winnings and watch-time claim payouts only** — chests and missions pay fixed coins.
  `GET /rewards` exposes `activeEvent` or `null`.
- **Watch-time claims** — `claimable = min(floor(minutesToday/blockMinutes)*coinsPerBlock - alreadyPaidToday, dailyCap - alreadyPaidToday)`, floored at 0; claiming marks those blocks claimed.
- **Chests** — unlocked by distinct episodes watched today (`watch_events`) reaching each
  `chest_milestones` threshold; one claim per chest per day.
- **Missions** — seeded (only when the table is empty): `watch_3_episodes` (20c),
  `watch_15_minutes` (25c), `like_3_series` (15c), `share_1_series` (15c),
  `daily_checkin` (10c). Progress is computed live per day from `watch_events`,
  `watch_time_daily`, `user_daily_events` (likes/shares) and `checkins`.
- **Referrals** — every user has a stable `referralCode` (`HD` + 6 chars from a hash of
  the user id); one referral per account, no self-referrals.
- **Anti-abuse** — every payout is idempotent or capped: check-in/mission/chest claims are
  once-per-day primary keys, wheel free spins are counted per day with paid spins charged
  up-front, watch-time is capped daily and blocks can only be claimed once, referral is
  one-shot per account, and unlocks/tasks keep their Phase 1 guards. Every coin movement
  is a `coin_transactions` row with a reason `type`: Phase 1 types (`welcome_bonus`,
  `checkin`, `ad_reward`, `reward_task`, `episode_unlock`, `admin_adjust`, `relink_merge`)
  plus Phase 2 types **`wheel`** (winnings), **`wheel_spin_cost`** (paid spin, negative),
  **`chest`**, **`watch_time`**, **`mission`**, **`referral`**.

## Captions: uploaded subtitle files only
The owner's ruling is ready-made subtitle files, never machine translation. A track
exists because someone uploaded it; nothing on the server invents cue text.

Upload path (all of `src/captions.js`, which now holds nothing else): `POST
/admin/episodes/:id/subtitles {lang, filename, dataBase64}` parses the file strictly
(UTF-8 only, SRT/ASS/VTT), reports the cue count, first/last timecode and duration,
compares the count against the existing English track, and stores it as a **new
version**. Exactly one row per `(episodeId, lang)` is `isLive`; the first upload for a
language goes live, later ones do not until `POST /admin/subtitles/:id/live`. A file
whose cues do not parse is rejected rather than half-stored. The player reads `GET
/episodes/:id/captions` (ready live tracks only) and `GET /episodes/:id/captions/:lang`
(raw WebVTT).

What was removed, and why it cannot come back: the ASR + machine-translation pipeline
(`asrSegments`, `translateSegments`, `demoAsrSegments`, `processJob`,
`enqueueCaptionJob`, `recoverOnStartup`, `generateDemoTracksSync`), the
`POST /admin/episodes/:id/captions/generate` route, the auto-enqueue on episode
create/video change, the `asr_provider` / `mt_provider` / `captions_auto_generate`
settings, and the seed that generated tracks for the first two episodes. The demo ASR
used to invent plausible-but-fake cue text from the episode description; that is the
one thing the app must never show. A one-time migration deletes any track with
`source IN ('asr','mt')` and every `caption_jobs` row, so no fake caption survives an
upgrade. `caption_target_languages` remains only as the language list the dashboard
track grid displays.

### Public endpoints (no user auth)

These are handled above the auth gate in `src/routes.js`, so they answer without a user
token by design. Everything else under `/api/v1/` needs one:

| endpoint | why it is public |
| --- | --- |
| `GET /config` | the app has to learn that maintenance is on, so it cannot sit behind the gate |
| `POST /webhooks/revenuecat` | server-to-server from RevenueCat; the shared secret is the credential |
| `GET /playback/verify` | a CDN or reverse proxy checks the signature; the HMAC is the credential |
| `POST /auth/firebase`, `POST /auth/refresh`, `POST /auth/oauth/exchange` | they are how a session is obtained |
| `POST /auth/preview` | exists only when `PREVIEW_AUTH_ENABLED` is set; 404 otherwise |

**`POST /auth/preview` is the preview handshake.** The dashboard's docked preview loads a web
build of the app in a frame, and that build has to obtain a session the same way the phone
does. This endpoint mints one for a single demo account (`user-preview-demo`) and returns
`{tokens, user, preview: true}`. It is off unless `PREVIEW_AUTH_ENABLED` is `1`, `true` or
`yes`; with the flag unset the route answers 404, so a production server has no such door.
It has no caller in this tree because the web build it serves has not been built yet. Absence
of a caller here means a client that has not shipped, not a dead route.

### Arena (the server half)

`GET /arena/opponents`, `POST /arena/matches/settle`, `POST /arena/social/settle`,
`GET /arena/houses` and `POST /arena/houses/join` are the server's half of the arena. The
shipped app runs its arena locally (it derives opponents and paces on the device and awards
through the shared games pot), so these answer to no client yet. They are the surface a
server-driven arena grows from, not dead code: a settle must match a match the server itself
issued, points convert through the same 15-points-per-coin daily-capped pot as Snake and
Match-3, and the ladder factor is recorded once per round. `test/run-tests.mjs` case 62
exercises all five so they cannot rot.

## Admin API — full control panel (`/api/v1/admin/*`, header `X-Admin-Token: <ADMIN_TOKEN>`)
Demo/dev token: `dev-admin-token-change-me` (env `ADMIN_TOKEN`). The dashboard at **`/admin`**
(`public/admin/index.html`, vanilla JS, no build step/CDN) covers every endpoint below:
Overview · Genres · Series · Episodes (+ Cast) · Home Sections · Rewards & Economy ·
Users · Notifications · App Settings · Transactions.

- **Stats** — `GET /admin/stats`: `users, series, episodes, views, coinsGranted` plus
  `newUsersToday`, `coinsInCirculation` (sum of all balances), `vipUsers`,
  `topSeries` (top 5 by `viewCount`: id/title/viewCount), `recentTransactions` (latest 10).
- **Catalog CRUD** — `GET/POST/PATCH/DELETE /admin/genres|series|episodes` (episodes include server-side
  `videoUrl` + `dubs[]`) · CRUD `/admin/home-sections` (`seriesIds` = ordered items).
- **Cast** — `GET/POST/PATCH/DELETE /admin/series/:id/cast[/:castId]` over `persons` + `cast_members`:
  `{name, characterName, photoUrl, sortOrder}` (POST creates/reuses a person; PATCH also updates the person).
- **Users** — `GET /admin/users?q=` (search by email/name) · `GET /admin/users/:id/summary`
  (favorites/following/liked counts, history entries, unlocks, coin balance, recent transactions) ·
  `POST /admin/users/:id/coins {amount}` (logged in `coin_transactions`) ·
  `POST /admin/users/:id/vip {isVip}` · `DELETE /admin/users/:id` (deletes the user and all their data).
- **Notifications** — `POST /admin/push/send {title, body, deepLink?, imageUrl?, sendAt?}` (every send is
  recorded in `push_log`, and `sendAt` in the future schedules it instead) · `GET /admin/notifications`
  (the sent-broadcast log, newest first, read from `push_log`). The old `/admin/notifications/broadcast`
  path is gone: it duplicated this one and had no caller.
- **Reward tasks** — CRUD `GET/POST/PATCH/DELETE /admin/reward-tasks[/:slug]`:
  `{slug, title, description, coins, actionType, target, sortOrder, active}`. Inactive tasks are
  hidden from `GET /rewards` and cannot be completed.
- **Transactions** — `GET /admin/transactions?limit&offset&type&userId` → `{items[], total, limit, offset}`,
  each item joined with the user's email/name (`type, amount, balanceAfter, createdAt`).

## Settings store (`settings` table, `src/settings.js`)
Server-side key/value store seeded on boot from the app defaults
(`short-drama-mobile/lib/services/firebase/remote_config_service.dart` and
`short-drama-mobile/lib/models/drama/reward_models.dart` for the app
side, `DEFAULTS` in `src/settings.js` for the server side),
with env vars as pre-store fallback. `GET/PATCH /api/v1/admin/settings` (PATCH is partial and
validated; unknown keys → 400). **The runtime reads the store live on every request** — edits
take effect immediately, no restart:

| Key | Default | Runtime effect |
|---|---|---|
| `maintenance_mode` (bool) | `false` | ON → every non-admin `/api/v1/*` call returns **503** `{"error":{"code":"MAINTENANCE",…}}`; the admin API and `/admin` dashboard keep working |
| `premium_playback_mode` | `premium_content` | See playback enforcement below |
| `ads_enabled` (bool) | `true` | OFF → `POST /rewards/ad` grants nothing (`reason: ADS_DISABLED`) |
| `welcome_coin_bonus` | 30 | Coins granted on new-user creation |
| `episode_unlock_coin_cost` | 30 | Default unlock cost when an episode's own `coinCost` is 0 |
| `ad_reward_amount` | 20 | Coins per rewarded-ad claim (server value is authoritative) |
| `ad_daily_cap` | 5 | Max rewarded-ad claims per user per day |
| `checkin_amounts` (int[7]) | `[20,50,35,30,35,20,50]` | Daily check-in rewards shown by `GET /rewards` and granted by `POST /rewards/checkin` |
| `wheel_enabled` (bool) / `wheel_segments` (int[]) / `wheel_weights` (int[]) | `true` / `[5,10,15,20,30,50,100,0]` / `[20,18,15,14,12,10,6,5]` | Reward wheel on/off, segment payouts and their weights |
| `wheel_free_spins_per_day` / `wheel_extra_spin_cost` (int) | `3` / `20` | Free spins per day; coin cost of each extra spin |
| `chests_enabled` (bool) / `chest_milestones` | `true` / `[{3,15},{7,30},{12,50},{20,100}]` | Watch chests: `{threshold: distinct episodes today, coins}` |
| `watch_time_enabled` (bool) / `watch_time_coins_per_block` / `watch_time_block_minutes` / `watch_time_daily_cap_coins` | `true` / `10` / `10` / `100` | Watch-time rewards: coins per full block of minutes watched, daily cap |
| `missions_enabled` / `referrals_enabled` (bool) | `true` / `true` | Daily missions / referral program on/off |
| `referral_bonus_referrer` / `referral_bonus_referee` (int) | `50` / `50` | Referral payouts to the referrer / the new user |
| `player_*` (bool ×14) | all `true` | Player feature flags surfaced in `GET /config` `features`: `player_swipe_next_episode`, `player_double_tap_seek`, `player_long_press_2x`, `player_edge_brightness_volume`, `player_speed_menu`, `player_quality_selector`, `player_auto_next`, `player_binge_mode`, `player_pip`, `player_scrub_chapters`, `player_skip_intro`, `player_lock_controls`, `player_sleep_timer`, `player_share_moment` |
| `skip_intro_window_seconds` / `skip_intro_to_seconds` / `auto_next_countdown_seconds` (int) | `90` / `75` / `5` | Player numbers in `GET /config` `player` |
| `default_theme_preset` (int 1..7) | `6` | Default visual theme preset in `GET /config` `visual` |
| `confetti_enabled` / `haptics_enabled` (bool) | `true` / `true` | Celebration confetti / haptic feedback toggles |
| `accent_color_override` (string) | `''` | `''` or `#RRGGBB` (validated) accent color override |
| `captions_enabled` (bool) | `true` | Captions on/off (off hides every language from playback) |
| `caption_target_languages` (string[]) | `['ar','en']` | Languages the dashboard track grid displays (nothing is generated) |

**`GET /config`** (public, maintenance-exempt) is the app's runtime view of these settings:
`features` maps the `player_*` flags (renamed without the prefix) plus `captions`, `wheel`,
`chests`, `missions`, `referrals`, `watch_time` and `ads`; `player`, `visual` and `economy`
carry the numbers/visual/economy values listed above.

**`premium_playback_mode` enforcement** in `GET /episodes/:id/playback`:
- `disabled` — premium gating off: VIP-only flags do not block playback (coin-unlock rules for
  non-free episodes still apply).
- `premium_content` (default) — only premium content is gated, as before: episodes/series flagged
  VIP-only require an active VIP subscription; other episodes follow free/coin-unlock rules.
- `all_playback` — **all** playback requires an active VIP subscription, even free episodes
  (403 `VIP_REQUIRED` for non-VIP users).

## Files
`src/server.js` (entry + static /admin), `src/db.js` (sqlite schema incl. `settings` + `broadcasts`, Phase 2
economy/caption tables + `users.xp/referralCode/referredBy` migrations), `src/captions.js` (ASR→MT→WebVTT
caption pipeline + in-process job worker),
`src/settings.js` (settings store: defaults, validation, live reads), `src/auth.js` (JWT + dev Firebase decode),
`src/routes.js` (app + admin routes, serializers), `src/seed.js` (7 genres, 8 series × 10 episodes, cast, 7 home
sections covering all section types, reward tasks, Phase 2 missions, demo caption tracks for the first
2 episodes of the first series, dubs on the dubbed series). Catalog seed runs on first boot only.
Sample videos: public Google sample MP4s (`storage.googleapis.com/gtv-videos-bucket/sample/...`);
covers: `picsum.photos/seed/<slug>/600/800`.

## Security audit (2026-11-22, independent adversarial review)

`test/security-probes.mjs` boots the server on a test port with a fresh temp DB
(dev auth on) and executes 54 real attacks, recording BLOCKED or CONFIRMED.
Latest run: **54 probes — 49 BLOCKED, 0 CONFIRMED, 2 ACCEPTED-RISK, 3 INFO**
(full log: `test/SECURITY_RUN.txt`, generated and gitignored; the main suite is
`test/run-tests.mjs` and prints its own totals).

**Confirmed + fixed (all probes now BLOCKED):**
- **E6 — referral Sybil farming (Medium).** 12 fresh guest accounts applying one
  referrer's code paid 12×50 coins. Fix: `referral_daily_reward_cap` setting
  (default 10/day, UTC day), enforced in `POST /auth/referral` with 429
  `REFERRAL_DAILY_CAP` (`src/routes.js`, `src/settings.js`).
- **AD3 — settings type confusion + prototype keys (Medium).** `PATCH /admin/settings`
  accepted `welcome_coin_bonus: 1e20` (overflows SQLite INTEGER/coin math) and a
  `constructor` key (a row was created via the prototype chain). Fix: `Object.hasOwn`
  instead of `in` in `src/settings.js` (`updateSettings`, `getSettings`); all admin
  ints capped at ≤1e9; `caption_target_languages` capped at 10 with a language-code
  pattern.
- **AD6 — admin coin-grant NaN (Medium).** `parseInt('abc')` → `NaN` corrupted the
  balance to NULL. Fix: `adminInt` validation in `src/routes.js` (finite integer,
  |amount| ≤ 1e9); admin `/users/:id/vip` returns 404 for a missing user.
- **AD8 — event multiplier overflow (Medium).** Multiplier 1e308 made check-in payouts
  `Infinity`. Fix: multiplier capped at ≤100 on event POST/PATCH.
- **AD7 — negative coins in missions/reward-tasks (Low).** Fix: numeric validation
  (target 1..100000, coins 0..1000000, sortOrder −100000..100000).
- **C1/C2 — SSRF via episode videoUrl (High, historical).** The caption worker used to
  fetch the episode video URL, including loopback/private addresses. The worker is
  gone with the ASR pipeline (see Captions), so the server no longer fetches a
  videoUrl for captions at all; `security-probes.mjs` now proves the generate endpoint
  is 404 and no job or track is created. The old `assertPublicHttpUrl` guard was
  deleted with the fetch it protected.
- **C6 — caption target-language flooding (Low, historical).** 60 targets used to
  create 60 tracks + MT calls; there is no target list to flood any more. What remains
  is the upload path, which is bounded per file and per episode.
- **IN1/IN5 — 500s on malformed input (Low).** JSON `null` body → 500; malformed
  percent-encoding path → 500. Fix: `readBody` normalizes non-object JSON to `{}`;
  `URIError` → 400 `BAD_PATH` (`src/server.js`).
- **IN3 — oversized-body 413 never reached the client (Low).** `req.destroy()` closed
  the socket before the 413 was written. Fix: stop accumulating past the 5MB cap
  without destroying the socket.
- **Admin token timing (Low).** `X-Admin-Token` compared with `===`. Fix:
  constant-time `crypto.timingSafeEqual` with a length guard (`adminTokenMatches`).

**Attack classes verified fully blocked (no fix needed):** JWT forgery (alg=none,
wrong secret, tampered payload, expired, deleted-user tokens, type confusion),
refresh-token reuse + family revocation, dev-auth games, cross-user
library/history/notifications/coins (IDOR), locked/VIP playback + captions gating,
unlock replay, all double-claim races (check-in, wheel, chest, mission,
watch-time — exactly one payout each), ad-reward amount tampering, relink of a
non-guest victim / loops / ghost merges, six admin-token variants, admin routes
outside the `/admin` prefix, SQL injection in text fields, stored XSS in the
dashboard (all data flows through `esc()`; verified by source audit + render),
path traversal on `/admin` static files, prototype pollution (`__proto__`), huge
bodies, malformed JSON, unicode/NUL bytes, `WHISPER_CMD` shell injection (execFile,
no shell — marker file never created), `file://` videoUrls, VTT cue injection.

**Accepted risks (documented, not "fixed"):**
- **E9 — watch-time forgery on unknown-duration episodes.** Client-asserted
  positions are honor-system; a forged post accrued 16,666 min, but the claim
  paid only the daily cap (100). Mitigation: server-side duration checks when the
  catalog has real durations; the cap bounds the damage.
- **RL1 — no rate limiting.** 100 guest accounts created in ~200ms. Mass account
  creation is the Sybil enabler (now capped per-referrer per-day for referrals).
  A server-side limiter was deliberately NOT added (it would break the test suite
  and shared-IP app traffic). Production mitigation: Firebase App Check +
  reverse-proxy rate limiting.
- **Dev-auth mode, honor-system ad rewards, unsigned playback URLs** — documented
  in the project audit; production mode refuses default secrets (verified: exit 1
  + FATAL) and `/auth/firebase` returns 501 without Firebase verification.

**INFO (not vulnerabilities):** `%` LIKE wildcard returns the whole public catalog;
non-JSON content-type bodies are parsed tolerantly; the 500-path now returns a
clean 400 with a generic message (no stack/SQL leakage).
