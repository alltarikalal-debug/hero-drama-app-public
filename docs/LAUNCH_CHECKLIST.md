# Launch checklist: from nothing to a working app on a live server

This is the one document to follow, in order, if you have never seen this repo. Each stage
says what to do, where it happens, where every value comes from, and how to check that the
stage actually worked before you move on.

Two things are true before you start and they decide the shape of everything else.

1. **The app already works with no server.** With no server address it answers every request
   from the copy bundled in the build (`lib/services/api/mock_api.dart`, `isMockMode` at
   `remote_config_service.dart:182`). That is why nothing breaks while you work through this
   list, and why you can stop at any stage and still have a running app.
2. **The server address is decided at build time, unless you turn on one switch.** Read
   stage 3 before you buy anything, because it is the only place where "no further build"
   needs a decision from you.

Each stage ends with **Verify**, which is a command or a screen you look at. If a stage's
Verify fails, stop there: every later stage assumes it passed. Stages that no lane in this
repo has ever run end to end are marked **NOT YET PROVEN**, with what that means.

---

## Stage 0 - What you need before you start

- A Google account that will own the Firebase project.
- A GitHub account that can see the repository (the mirror is
  `alltarikalal-debug/hero-drama-app-public`; the private repo is where the signing key and
  the real `google-services.json` live).
- A host for the server. `render.yaml` is written for Render, but any host that runs a
  Dockerfile works (`backend/Dockerfile`).
- The signing key for the Play build, if you are shipping to Play. `docs/store/signing.md`.

Nothing in this list asks you to paste a password or a key into a chat. Every secret is
entered in the console that owns it.

---

## Stage 1 - Firebase (sign-in)

Full detail with screenshots-in-words is `docs/google-signin-setup.md`; this is the same
order, with the values named and where they land.

1. **Create the project**: https://console.firebase.google.com -> Add project. Name it what
   you like. Google Analytics can stay off.
2. **Add the Android app**: package name `com.shortdrama.watch` exactly (it is the
   `applicationId` in `short-drama-mobile/android/app/build.gradle`). Download
   `google-services.json`.
   - Where it goes: `short-drama-mobile/android/app/google-services.json` in the **private**
     repo. The public mirror ships a sanitized placeholder on purpose
     (`docs/store/signing.md`, `docs/build-config.md`).
3. **Enable Google sign-in**: Build -> Authentication -> Get started -> Sign-in method ->
   Google -> enable, pick a support email, Save.
4. **Add the SHA-1** of the key that signs the build: Project settings -> Your apps -> the
   Android app -> Add fingerprint. Get the SHA-1 with
   `keytool -list -v -keystore <your-upload-key>.jks -alias <alias>`. If Play App Signing is
   on, add the SHA-1 Play shows under Release -> Setup -> App signing as well.
5. **Download `google-services.json` again** after adding the fingerprint: the file carries
   the OAuth client that matches it. Replacing the file means a new build.
6. **Project id**: Project settings -> General -> Project ID (looks like `short-drama-c8029`).
   Where it goes: the server's `FIREBASE_PROJECT_ID` environment variable (stage 2).

**Verify.** The server checks ID tokens itself (RS256 against Google's JWKS,
`backend/src/firebase.js`). After stage 2 is up, a Google sign-in from a device built with
this `google-services.json` returns a session instead of an error. Before the server exists,
the check is local: the Google button appears on the sign-in screen only when the dashboard
switch Hero settings -> Sign-in options -> Google is on (it is on by default).

**Status.** The server side of this is implemented and tested against a local stub keypair
(`backend/test/run-tests.mjs`, the `FIREBASE_JWKS_URL` override). The console steps above
have **not** been run end to end by any lane in this repo: nobody has taken a real Firebase
project and a real device through sign-in since the code was written. Treat the first real
sign-in as the test of this stage.

---

## Stage 2 - The server

### 2a. Deploy it

On Render: New -> Blueprint -> pick the repository. Render reads `render.yaml` and asks for
the values marked `sync: false`. On any other host: build `backend/Dockerfile` from the
**repo root** (not from `backend/`), because the image also serves the app's posters
(`render.yaml` `dockerContext: .`, `backend/README.md` "Deploy").

Two facts about the blueprint you should know before you click:

- **The free plan does not attach the disk.** `render.yaml` declares a 1 GB disk at
  `/var/data` and points `DB_PATH` there, but Render only attaches disks on paid plans. On
  free, the database lives in the container and is lost on every restart or redeploy. Raise
  the plan to starter if the data has to survive.
- **`JWT_SECRET` and `ADMIN_TOKEN` are generated by the blueprint**, not typed by you. You
  need the `ADMIN_TOKEN` to sign in to the dashboard, so read it from Render's Environment
  tab after the first deploy. Do not set your own short one: the server refuses to start in
  production with a `JWT_SECRET` under 32 characters or an `ADMIN_TOKEN` under 16
  (`backend/src/server.js`).

### 2b. Environment variables

Every variable is documented with its default and what breaks without it in
`backend/.env.example`. These are the ones that matter on day one:

| variable | where the value comes from | what is off without it |
| --- | --- | --- |
| `NODE_ENV` | `render.yaml` sets `production` | With production unset the dev-auth guard is not armed; production also refuses dev auth flags outright |
| `JWT_SECRET` | generated by `render.yaml`, or 32+ random characters | the server refuses to start in production when it is unset or still the dev default (`backend/src/server.js:10-13`). `backend/.env.example` asks for 32+ characters; the code does not enforce the length, so a short secret starts and is simply weaker |
| `ADMIN_TOKEN` | generated by `render.yaml`, read from the Environment tab | the dashboard cannot be opened: every `/api/v1/admin/*` route is 401, and the dev default is refused in production |
| `FIREBASE_PROJECT_ID` | stage 1 step 6 | `POST /auth/firebase` answers 501 `AUTH_NOT_CONFIGURED` and nobody can sign in |
| `DB_PATH` | `render.yaml` sets `/var/data/app.db` | defaults to `./data/app.db`, which is ephemeral on most hosts |
| `PUBLIC_BASE_URL` | your server's public origin, e.g. `https://hero-drama-api.onrender.com` | posters and push images come back as relative paths, which a phone cannot fetch. On Render `RENDER_EXTERNAL_URL` covers this automatically |
| `REVENUECAT_WEBHOOK_SECRET` | RevenueCat dashboard -> Integrations -> Webhooks | purchases are refused with 503 `WEBHOOK_NOT_CONFIGURED`: nobody is ever granted VIP |
| `ONESIGNAL_APP_ID`, `ONESIGNAL_API_KEY` | OneSignal -> Settings -> Keys & IDs. Enter them in the dashboard's Settings tab (OneSignal App ID / REST API key) as well: the dashboard value wins for broadcasts, and `/config` ships only the dashboard value (`backend/src/routes.js:250`, `:781`) | push is silently off: `/config` ships an empty push id and every broadcast fails |
| `PLAYBACK_SIGNING_SECRET` | 32+ random characters you generate | **required in production**: the server refuses to start without it (`backend/src/server.js:40`). It is what signs playback URLs; put the media behind a CDN or proxy that validates `exp`/`sig` (`backend/README.md` "Signed playback URLs") |
| `PREVIEW_AUTH_ENABLED` | leave it unset (`render.yaml` sets `0`) | when set, `POST /auth/preview` exists and hands anyone a session for a demo user. Never on a server real users can reach |

`USE_DEMO_DATA` is a **local** switch (8 demo series with 10 episodes each) used by the test
suite. Do not set it on a real server: it seeds a demo catalogue instead of your own.

### 2c. Verify the server before you touch the app

The API lives under `/api/v1`: `https://YOUR-HOST/config` is a 404 and
`https://YOUR-HOST/api/v1/config` is the route. These three answers were run against a local
server while this document was written:

```
curl -sS https://YOUR-HOST/health
# {"ok":true,"service":"hero-drama-backend","version":"1.0.0"}

curl -sS https://YOUR-HOST/api/v1/config
# 200, {"data":{"maintenanceMode":false,...}} - public, no auth, never blocked by maintenance

curl -sS -H "X-Admin-Token: YOUR_ADMIN_TOKEN" https://YOUR-HOST/api/v1/admin/settings
# 200, {"data":{"settings":{...}}}; without the header it is 401 - a 401 means the token, not the server
```

Then open `https://YOUR-HOST/admin/` in a browser and enter the same `ADMIN_TOKEN` on the
sign-in screen. The Overview tab should load counters; the Hero settings tab should list a
field per key (139 with the current schema); `GET /api/v1/admin/wiring` returns
`{appVersion, stored, effective}` and is the quickest check that the server and the app build
agree.

**NOT YET PROVEN:** the Docker image has never been built in this environment
(`backend/README.md` says so in the Deploy section). The server itself is covered: 65 cases
run against a real server on a temp database (`cd backend && node test/run-tests.mjs`), and
`node scripts/check-wiring.mjs` checks the app, the API and the dashboard against each other.
The first deploy is the first test of the image build.

---

## Stage 3 - Point the app at the server (the one decision)

The app resolves its server address in this order
(`lib/services/firebase/remote_config_service.dart:134`):

1. a debug-only override (`_debugApiBaseUrl`, empty by default, debug builds only),
2. **if the build opted in** with `--dart-define=USE_REMOTE_API_URL=true`: Firebase Remote
   Config `api_base_url`, when it is not empty,
3. the build-time `--dart-define=API_BASE_URL=...`,
4. the web origin (web builds only).

If all of those are empty the app runs on its bundled mock and talks to no server at all.

So there are exactly two ways to reach your server, and you pick one:

**Option A - one build, address baked in (what ships today).** Build with the address:
`.github/workflows/apk.yml` takes an `api_url` input and passes it as
`--dart-define=API_BASE_URL=...` (line 133). Nothing else changes. Any later change of server
address means another build.

**Option B - Remote Config, no rebuild when the address changes.** Publish `api_base_url` in
Firebase Remote Config and build **once** with `--dart-define=USE_REMOTE_API_URL=true`
(`docs/build-config.md`). From then on the address lives in Remote Config and can change
without a build. It is off by default on purpose: this Firebase project is inherited from a
template and once held a published `api_base_url` that answered 405, so with the opt-in on a
stale value becomes the primary host for every request. Before you turn it on, make sure the
Remote Config value is either empty or your server.

**NOT YET PROVEN:** no shipped build has `USE_REMOTE_API_URL=true`; the release workflow passes
only `--dart-define=API_BASE_URL` (`.github/workflows/apk.yml:151`), so every build so far is on
option A. Option B is a code path that exists and is read, not a path anyone has taken to a
store build.

**Verify.** With the app pointed at the server, open it and sign in. On the server side,
`GET /admin/stats` counters move (dashboard Overview), and the server log prints the request.
If the app still shows content with the server stopped, it is on the mock: the address did not
take.

---

## Stage 4 - The dashboard, before the first user

Sign in at `https://YOUR-HOST/admin/`. Work down this list; each row is a tab.

| tab | what to set | why it matters before anyone signs up |
| --- | --- | --- |
| Settings | Maintenance **off**; Premium Playback Mode; Ads Enabled plus the ad session lifetime and minimum watch before a claim; the economy block (welcome bonus, episode unlock price, ad reward and daily cap); the OneSignal pair | maintenance blocks every route except `/config`; the playback mode decides what a free user can watch, and the unlock price is what a coin spends |
| Series | create or import your series | an empty catalogue is an app with nothing on the home screen |
| Episodes | **bulk import the video links** for the selected series: one line per episode, `episodeNumber, videoUrl`, https direct link | the seed catalogue `backend/data/library.json` is metadata only and deliberately carries **no episode rows**, so until links are imported nothing plays |
| Genres, Home, Visual | genre names, home sections, theme | what the app shows first |
| Hero settings | the economy: `coins.sources.arena.coinsPerWatchMinute` (20), the fixed daily coin ceiling line (2,400), the arena round (`episodesPerRound` 3 x `episodeMinutes` 2) | these are the numbers the app reads; the ceiling itself is fixed in the app and cannot be moved from here |
| Legal & Store | support email, DMCA email, company details | the legal pages render `[PLACEHOLDER]` text until these are filled; store review rejects placeholders |
| Notifications | nothing to set here, but check the push switch | push only works once the OneSignal pair is in the server env (stage 2b) |
| Flags | feature switches the app reads at launch | anything you turn off here disappears from the app on its next launch |

**Verify, per tab:** the tab saves without a red message, and the value you set is what the
app sees. For Hero settings the read-only line under the form names what the app receives;
`GET /wiring` (with the admin token) returns `effective`, the stored-over-default view of the
whole config.

**NOT YET PROVEN:** the dashboard has been driven in a real browser (screenshots and field
counts are in this repo's history), but nobody has filled a fresh install from empty to a
playable catalogue end to end.

---

## Stage 5 - End to end, on a device

Do this once, in this order, on a real phone with a release build:

1. Install the build that names your server (stage 3).
2. Sign in with Google. A new user gets the welcome bonus and a welcome notification.
3. Home shows your series. Open one; the episode list loads.
4. Play an episode. If the video does not start, the episode has no `videoUrl` (stage 4) or
   the URL is not a direct https media link.
5. Let an episode run to the end, then check the dashboard: Overview counters and the Users
   tab show the account, Transactions show the coin movement.
6. Spend coins on a locked episode, then confirm the balance dropped by the price you set.
7. Kill the app and reopen it: the session, the coins and the history are still there.

If step 4 fails with a 403, it is the playback mode, not the video: `premium_playback_mode`
in Settings decides who may play.

---

## Stage 6 - Store submission (only if you are shipping to Play)

- `aab.yml` builds the signed bundle from four repository secrets:
  `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
  `ANDROID_KEY_PASSWORD` (`docs/store/signing.md`).
- The store forms are answered from `docs/store-forms.md`.
- The legal pages must be published at `/privacy`, `/terms`, `/delete-account` on
  `www.herodramaapp.com` (`docs/legal-placeholders.md`).
- The Chinese legal texts are translations and have **not** been reviewed by a native
  lawyer. That review is owed before submission (`docs/legal-placeholders.md`).

---

## What is not proven, in one place

Everything above works on the evidence this repo holds. These are the steps where that
evidence is thin, so you know where to look first if something fails:

| step | what is unproven |
| --- | --- |
| Stage 1 console steps | never run end to end against a real Firebase project and a real device |
| Stage 2 image build | the Dockerfile has never been built in this environment; the first deploy is its first test |
| Stage 2 disk | on Render's free plan the disk is not attached, so the database is ephemeral |
| Stage 3 option B | no shipped build has `USE_REMOTE_API_URL=true` |
| Stage 4 | a fresh install has never been filled from empty to a playable catalogue by one person following a list |
| Stage 6 | the upload key has never been used from these secrets; the Chinese legal texts have no native review |

## What else do I need to do?

Nothing. If stages 1 to 5 pass, the app is talking to your server, users can sign in, the
catalogue plays, coins move and the dashboard sees all of it. Stage 6 is only for a store
release, and the two optional features that stay off until you add them - purchases and push
- are off in a way you can see: a purchase returns 503, and `/config` ships an empty push id.
