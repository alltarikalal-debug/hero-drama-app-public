# Hero Drama — Project Map

**Repository:** `alltarikalal-debug/hero-drama-app`
**Canonical structure as of:** 2026-12-04 · established on branch `muse/structure` (from `app-1.1.9m4` @ `8a3addf2`)
**Rule zero:** this document is the single authority on where things live. If a file is not in its
place below, it is in the wrong place — move it or delete it, do not work around it.

**This map is enforced, not remembered.** `scripts/check-structure.mjs` parses this file and
asserts it against the tree (root entries, `lib/` layout, the feature list of record, and the
debt this file declares), and the `structure` job in `.github/workflows/flutter-verify.yml`
runs it on every push together with `scripts/check-wiring.mjs`. It skips the paths listed in
`scripts/mirror-excludes.txt`, the same file `scripts/sync-public-mirror.sh` reads to build the
public mirror, so a path the mirror is right to not have does not fail the gate forever. If you
add a folder or a feature, this file changes in the same commit or the gate fails. That is the point: a map
maintained by hand rots, a map the build reads cannot.

---

## 1. Repository root

```
hero-drama-app/
├── README.md                  Product readme (what the app is, how to run it)
├── docs/                      ALL project documentation (see §6)
│   ├── PROJECT_MAP.md         This map (repo copy)
│   ├── ARCHITECTURE.md        Canonical-stack decisions + the open owner decision
│   ├── HERO_SETTINGS.md       Economy/gameplay settings of record
│   └── store/                 Store-listing + signing material
├── render.yaml                Deploy config for the CANONICAL backend (Render); the
│                              build context is the repo root because the image
│                              serves the app's posters
├── .dockerignore              Keeps that root context down to backend/ + the posters
├── CHANGELOG.md               Release history (kept at the root: the store and the
│                              release notes both point at it)
├── RELEASES.md                Release checklist and what shipped
├── scenarios/                 Acceptance scenarios (driven by .github/workflows/acceptance.yml)
├── logo_1024.png              Brand master logo (source of truth for icons;
│                              byte-identical copies ship as assets/images/app_icon.png
│                              and the iOS 1024 icon — do not edit the copies by hand)
├── .gitignore                 Root ignores (runtime DBs, OS noise)
├── short-drama-mobile/        THE Flutter app (the only app — see §2)
├── backend/                   THE canonical API (Node + SQLite, Render) — see §4
├── agent-workspace/           Agent staging/archive — NOT product code, see §5
├── review/                    Visual-review evidence (dated folders)
└── scripts/                   Repo-level tooling only (emu_run.sh, size_report.py,
                               sync-public-mirror.sh) — app scripts live in the app (§2)
```

The earlier Cloudflare Workers API (`server/`) is not in this tree. It lives on branch
`archive/server-cloudflare`, tag `archive-server-1.1.10`; see §4 and `docs/ARCHITECTURE.md`.

Nothing else belongs at the root. No loose media, no transport files, no second app copy.

## 2. The app — `short-drama-mobile/`

```
short-drama-mobile/
├── pubspec.yaml               Package `drama_now`, version of record for the build branch
├── analysis_options.yaml
├── l10n.yaml                  Localisation config (ARB files in lib/l10n/)
├── untranslated_messages.json Generated — do not hand-edit
├── lib/                       Dart code (§3)
├── assets/                    Bundled assets (§2.1) — every folder here is declared
│                              in pubspec.yaml and therefore SHIPS in the app
├── android/  ios/             Platform shells (branding/config fixes live in the fix wave)
├── test/                      Test suite + fixtures (test/fixtures/test_font.ttf.b64 is a
│                              LIVE fixture read by flutter_test_config.dart — never delete)
├── tool/                      Developer tools that are NOT part of the suite and cannot
│                              fail a run: decode_sidecars.py, weather_overlay_record_test.dart
│                              (frame dump, gated on WX_RECORD, run by hand with
│                              `flutter test tool/weather_overlay_record_test.dart`)
├── scripts/                   App-level scripts (release-android.sh, gen_episode_durations.py)
└── docs/                      App-only docs (BUILD_PLAN.md)
```

### 2.1 Assets — grouped by kind, one canonical home each

| Folder | Holds | Convention |
|---|---|---|
| `assets/characters/pack/<char>/` | **THE character clips** (blaze, frost, luna, thunder, viper) | `<moment>.webp`, 240×360. This is the only delivery path for character art — art is finished when it is here, nowhere else |
| `assets/characters/bust/` | Character bust portraits | |
| `assets/characters/thief/` | Coin-thief stills | |
| `assets/characters/<cn-name>/` | The five CN character sets (fengyu, huoling, jinlei, shenyue, xuelian) + `cast.json` | |
| `assets/weather/pack/` (+ `pack/muse/`) | Weather overlays (clouds, storm) | Looping overlays only |
| `assets/arena/` | Arena chrome: medals, emblems, icons, stages | Decoded art only |
| `assets/games/` (+ `games/match3/`) | Game art that actually ships (board_bg, reward_chest, cards) | If it is not here, the game does not display it |
| `assets/episodes/` | The 10 trial MP4s (owner-settled trial format) | |
| `assets/posters/` | Series posters | |
| `assets/mock/` | Mock API data (series.json, sample.mp4, demo captions) | Mock layer only — never present mock data as catalogue |
| `assets/images/` (+ onboarding/, paywall/, paywall/avatar/, brand/) | UI imagery; `app_icon.png` = icon source | |
| `assets/audio/music/`, `assets/audio/sfx/` | Audio | `assets/audio/LICENSES.md` sits at the audio root |
| `assets/fonts/`, `assets/config/`, `assets/splash/`, `assets/sponsors/`, `assets/accessories/`, `assets/art/`, `assets/avatars/` | As named | |

**Asset rules (hard):**
1. **No `.b64` files anywhere under `assets/` or anywhere in the app package** (two
   documented exceptions below). Base64 is a transport encoding for the GitHub connector,
   never a shipped format. (Removed 2026-12-04: 34 transport encodings — 28 decode-verified
   byte-identical duplicates, 14 in the pack folders and 14 in `art_transport/`, plus the 6
   relocated game-art originals from `art_transport/` — see the F0 report. RETAINED
   deliberately: `pack/thunder/portrait.webp.b64` and `pack/viper/portrait.webp.b64`, whose
   decode DIFFERS from the shipped `.webp` (superseded variants, not duplicates), until their
   content is dispositioned. Besides those two, the one legal `.b64` in the app tree is the
   test fixture above, which is test data, not an asset.)
2. **No staging folders inside the app package.** `art_transport/` was removed 2026-12-04;
   in-flight art lives in `agent-workspace/` until it lands decoded at its canonical path.
3. Every new asset folder must be declared in `pubspec.yaml` in the same change, or it does
   not bundle (pubspec declares `assets/` + each subfolder explicitly).

## 3. Dart code — `short-drama-mobile/lib/`

Current layering (kept, with one mirror rule imposed):

```
lib/
├── main.dart                  Entry point
├── bootstrap.dart             App bootstrap (backend/mock wiring)
├── qa/                        QA drivers and test flags (dev tooling, not product screens)
├── core/                      App-wide singletons & config: hero_config.dart (settings of
│                              record), app_knobs, app_navigator, tab_router, net_error,
│                              media_url, coin_bubble_config, zt
├── routes/                    app_routes.dart — the ONLY route table
├── theme/                     app_theme.dart, typography.dart, world_theme.dart
│                              (all colours/typography originate here)
├── l10n/                      ARB files + generated localisations
├── models/                    Pure data models, mirrored by feature:
│   ├── drama/                 series/episode models
│   └── user/                  user/account models
├── providers/                 ChangeNotifier/state providers, mirrored by feature
│                              (today: providers/drama/ and providers/app/ — see Phase-2 moves, §7)
├── services/                  Business logic + I/O, mirrored by feature (§3.1)
├── presentation/              Screens & feature UI — 24 feature folders (§3.2)
└── widgets/                   ONLY widgets shared by 2+ features (§7 moves the rest out)
```

**The mirror rule:** a feature has the same name in every layer it touches —
`presentation/<feature>`, `services/<feature>`, `providers/<feature>`, `models/<feature>`.
Feature names of record: account, app_lock, app_settings, arena, auth, character, drama,
games, legal, main_tabs, maintenance, match3, missions, notifications, onboarding,
purchase_history, scrapbook, snake, splash_screen, thief, trial, watchparty,
weather.

### 3.1 services/ — feature subfolders of record
`api/` (api_client, mock_api, endpoints), `arena/`, `auth/`, `drama/`, `firebase/`,
`hero/`, `marketing/`, `missions/`, `thief/` exist today. Flat files still at the services
root (audio_service, character_service, weather_service, …) move under their feature folder
inside their feature folder (done for character, media and system; see §7) — new services are born inside a feature folder, never at the root.

### 3.2 presentation/ — one folder per feature
Each feature folder holds its screens; feature-only widgets live in that folder's
`widgets/` subfolder (pattern already used by drama/, onboarding/, app_settings/).
`lib/qa/` holds QA/debug screens — dev tooling, gated by `core/test_flags.dart`
(moved out of presentation/; §7 item 1 is done).

### 3.3 Known debt (deliberate, not forgotten)

- `presentation/drama/episode_player_screen.dart` is 4,054 lines and imports 26 services
  directly. Splitting it is scheduled work, not an oversight: nothing new goes into that
  file, and it moves as one unit when it moves.
- Five `presentation/` files still import `services/api/` directly instead of going through a
  provider or a service: `arena/arena_match_screen.dart`, `drama/profile_content.dart`,
  `drama/widgets/series_feedback.dart`, `maintenance/maintenance_screen.dart`,
  `purchase_history/purchase_history_screen.dart`. The gate reports them (`R6
  layer-direction`); the first two wait on one wallet provider that replaces their direct
  reads of `MockApi.balanceFeed`.
- `services/api/mock_api.dart` is named "mock" but it is the offline data layer the app ships
  on. Renaming it is a scheduled rename across ~40 files, not a one-line edit.

- `assets/posters/p0866.jpg` and `p0867.jpg` are byte-identical, and both are used. The
  gate's R9 warning reads like a stray copy and it is not one: `backend/data/library.json`
  entries 866 and 867 are two different series (a season pair), and both covers default to
  `/posters/pNNNN.jpg`, so one series is wearing the other's poster. Deleting either file
  blanks a real cover and R13 would catch it. This is catalogue art to replace, not a file to
  remove; both files stay until the art exists.

## 4. Backend — ONE canonical stack

| | `backend/` — CANONICAL | ARCHIVED (branch `archive/server-cloudflare`) |
|---|---|---|
| Stack | Node + SQLite (`src/server.js`, `src/routes.js`, `src/db.js`) | Cloudflare Workers + Durable-Object SQLite (`src/worker.mjs`) |
| Deploy | `render.yaml` (Render, Docker) | Nothing deploys it. Kept on the archive branch with its own dispatch-only workflow |
| Data | `data/library.json` is the seed source of record. **Runtime DBs are never committed** (root + backend .gitignore; the committed `app.db`/`-wal`/`-shm`, 40 MB, were removed 2026-12-04) | `data/library.json` is a byte-twin of the canonical seed — kept for reference |
| Rules | All new endpoints, fixes and economy changes land HERE only | No new features. Not built, not deployed, not in this tree |

The two variants implement the same `/api/v1` surface (server/ adds one admin import route).
Running both splits users/coins across two stores of record — that is the defect this
structure removes.

> **OWNER DECISION (open):** the persistence choice between `backend/` on a free plan and the
> archived Workers variant is recorded in `docs/ARCHITECTURE.md` under "OPEN - owner decision
> required before launch", with its options and its consequences. It is not repeated here, and
> it is not resolved.

## 5. agent-workspace/ — staging & archive (NOT product)

Nothing here is imported, built or shipped. It is the agents' workbench:

```
agent-workspace/
├── MASTER_MAP.md              The art/content delivery ledger (of record for pack status)
├── arena/GDD.md               Arena game-design document
├── characters/redraws/        Superseded redraw variants (transport .b64 encodings).
│                              The canonical clips are the pack (§2.1) — these are earlier
│                              versions kept for reference; check_clip.py is the QA script
├── game-art/                  Game-art staging (arena/, match3/, snake/) as .b64 transport
│   └── incoming/              files, incl. pieces not yet shipped. Decoded, shipped art
│                              lives in assets/arena + assets/games — staging copies are
│                              deleted in the same change that ships a piece
├── content/                   (on main) the 325-series catalogue shards — data, read by
│                              no code yet (finding R12); server-phase material
├── briefs/  plans/  references/   Task briefs, plans, quality references
└── review staging             (review/ at repo root holds the dated visual evidence)
```

**Transport rule:** art moves through the GitHub connector as `.b64` because pushes are
text-only. A `.b64` file is *in transit*, never *at rest*: it is deleted in the same change
that lands its decoded twin at the canonical path. No `.b64` may be committed under
`short-drama-mobile/` at all.

## 6. Docs — one home

All project documentation lives in `/docs/` (repo) or `short-drama-mobile/docs/` (app-only).
`docs/HERO_SETTINGS.md` is the economy/settings of record; `docs/ARCHITECTURE.md` holds the
stack decisions; `docs/admin-api-paging.md` is the list-paging contract the admin dashboard
draws against (the `{ items, total, limit, offset, hasMore }` envelope and each list's cap);
this map holds the structure. The audit lives at `docs/AUDIT.md`. Issue #1 is the collaboration record; it is not
documentation and does not move. (Older copies of this paragraph also named `CHAT.md`, which
is not in this repository.) `docs/ws7-app-parity.md` is the app/backend route-parity evidence
file: which of the routes the app calls the server actually serves, and what each one is
allowed to pay. `docs/subtitles.md` is what the per-episode subtitle editor does, and the
short list of things it deliberately does not do.

The table below is the index of record: every document, its own title, and the files that
name it. It is generated by `node scripts/check-structure.mjs --write`, and R16 fails when a
document under `docs/` is named by nothing, so a new document cannot arrive unindexed and a
document nobody reads cannot hide. The generated block is excluded from the reference search
that the rule uses, so the table cannot vouch for itself.

<!-- BEGIN GENERATED:docs -->
| Document | Holds | Named in |
| --- | --- | --- |
| `docs/ARCHITECTURE.md` | Architecture — canonical stack decisions | `scripts/check-wiring.mjs` |
| `docs/AUDIT.md` | DramaNow Flutter App — Static Audit | `README.md` |
| `docs/BURNED-IN.md` | Burned-in dialogue in the picture | `short-drama-mobile/lib/models/drama/series_model.dart`, `short-drama-mobile/lib/presentation/drama/episode_player_screen.dart` |
| `docs/HERO_SETTINGS.md` | HERO 1.1 settings and keys | `backend/src/routes.js` |
| `docs/LAUNCH_CHECKLIST.md` | Launch checklist: from nothing to a working app on a live server | `README.md` |
| `docs/PRIVACY_POLICY.md` |  | `short-drama-mobile/lib/presentation/legal/legal_texts.dart`, `short-drama-mobile/test/legal_docs_drift_test.dart` |
| `docs/SERVER_CONTRACT.md` | Server contract: what the app needs from a server | **none** |
| `docs/TERMS_OF_SERVICE.md` |  | `short-drama-mobile/lib/presentation/legal/legal_texts.dart`, `short-drama-mobile/test/legal_docs_drift_test.dart` |
| `docs/admin-api-paging.md` | Admin list paging: the contract the dashboard draws against | **none** |
| `docs/arena-social-spec.md` | Arena social design (build 6) | **none** |
| `docs/branch-hazards.md` | Branch hazards | **none** |
| `docs/brand-assets.md` | Login brand marks | `docs/copy-standard.md`, `short-drama-mobile/lib/presentation/auth/login_screen.dart` |
| `docs/build-config.md` | Build configuration decisions | `docs/LAUNCH_CHECKLIST.md` |
| `docs/copy-standard.md` | Copy standard — one app, two languages | `CHANGELOG.md` |
| `docs/design-register.md` | Design register: hero-drama-app | `docs/AUDIT.md` |
| `docs/google-signin-setup.md` | Google sign-in setup (owner steps) | `docs/LAUNCH_CHECKLIST.md` |
| `docs/hardcoded-audit.md` | What the dashboard controls, and what is still in code (build 6 pre-final) | `docs/copy-standard.md` |
| `docs/legal-placeholders.md` | Legal placeholders | `docs/LAUNCH_CHECKLIST.md`, `short-drama-mobile/lib/presentation/legal/legal_config.dart` |
| `docs/playback-hls.md` | Playback: HLS transcoding and instant start | **none** |
| `docs/qa-harness.md` | The QA harness, and the traps in it | `docs/build-config.md` |
| `docs/store-forms.md` | Store submission forms (not shown in the app) | `docs/LAUNCH_CHECKLIST.md`, `docs/legal-placeholders.md` |
| `docs/subtitles.md` | Subtitles in Hero Drama | **none** |
| `docs/ws7-app-parity.md` | WS7 — the thirteen app routes, measured against the line of record | **none** |
<!-- END GENERATED:docs -->

Where to look first:

- `docs/ARCHITECTURE.md` — the stack decisions, and the reasoning that chose them.
- `docs/HERO_SETTINGS.md` — the economy and settings of record.
- `docs/SERVER_CONTRACT.md` — what the app may ask the server for, endpoint by endpoint.
- `docs/build-config.md` — build-time defines, and what each workflow is for and who starts it.
- `docs/branch-hazards.md` — the files that conflict on every merge, and what to keep on each side.
- `docs/arena-social-spec.md` — the arena social feature as specified, not as built.
- `docs/google-signin-setup.md` — the console steps for Google sign-in.
- `docs/AUDIT.md` — the audit of the tree as it stood when it was written.
- `docs/copy-standard.md` — the writing rules the app's copy follows.
- `docs/hardcoded-audit.md` — what was found still hardcoded, and where it moved.
- `docs/legal-placeholders.md` — the text that must be replaced before submitting.
- `docs/store/age-rating.md` — the store age-rating questionnaire answers.
- `docs/store/listing-en.md`, `docs/store/listing-zh.md` — the store listing copy in each language.
- `docs/store/signing.md` — the upload key and how to fill the secrets.
- `docs/store/assets/README.md` — the store asset list, sizes and what each shot shows.

## 7. Phase-2 moves (specified here, executed with a Flutter toolchain)

The connector channel cannot run `flutter analyze`, and five fix branches rebase onto this
structure — so the Dart file moves below are **specified exactly** and must be executed as
one dedicated change on a machine with the Flutter SDK, verified by `flutter analyze` +
the import-resolution check, NOT pushed blind through the API. In order:

1. **QA out of the product tree:** `lib/presentation/qa/*` (6 files) + `lib/core/qa_autopilot.dart`
   + `lib/core/test_flags.dart` → `lib/qa/`. Only importer of record: `lib/routes/app_routes.dart`
   (verified by grep over the presentation mirror). Update its imports; drop one `../` level
   inside the moved files.
2. **Providers in one place:** `lib/services/locale_provider.dart`, `theme_provider.dart`,
   `user_provider.dart` → `lib/providers/` (mirror names: providers/app/). Rewrite importers
   (grep `services/locale_provider` etc. across lib/).
3. **Feature widgets home:** from `lib/widgets/` → `presentation/character/widgets/`:
   character_companion, character_peek, character_video, pack_character.
   → new `presentation/weather/widgets/`: weather_layer, weather_overlay, pack_weather_layer,
   pack_clouds, atmosphere_layer. Everything left in `lib/widgets/` must be used by ≥2 features.
4. **Services mirror completion:** flat `lib/services/*.dart` → feature subfolders:
   arena-adjacent and thief already exist; create `services/character/` (character_service,
   character_expression, character_lines, pack_characters, pack_bust), `services/media/`
   (audio_service, weather_service, poster_palette_service), `services/system/` (app_lock_service,
   force_update_service, wakelock_service, device_id_service, …) —
   full per-file table in the F0 report appendix.
5. **Docs tidy:** `short-drama-mobile/AUDIT.md` → `short-drama-mobile/docs/AUDIT.md`.

Until Phase 2 lands, the mirror rule (§3) governs all NEW files: born in the target place.

## 8. What the structure change (branch `muse/structure`, 2026-12-04) did

> **Correction (repair pass, 2026-12-04):** this section originally overstated the branch.
> The deletions below were claimed alongside the first two commits (`21cbd1ed`, `45cdd18d`)
> but had not actually landed — the F0 deletion driver's success check was fooled by the
> connector's wrapped result format. An independent audit (T3) caught the gap, and a repair
> pass landed the deletions for real (per-file `delete_file` commits, 2026-12-04), then
> re-verified every claim below by directory listing at branch head. The original text said
> "31 sidecars, 17 in the pack folders" — the pack folders in fact held 16 sidecars, and
> the verified final state is:

- Deleted 34 `.b64` transport encodings from the app package:
  - 14 sidecars inside the bundled pack folders — every one decode-verified BYTE-IDENTICAL
    to its shipped `.webp` twin (evidence: F0 report §1.3, `f0_verify.json`).
  - All 20 files of `art_transport/` — 14 pack encodings, likewise byte-identical to the
    shipped clips, plus the 6 game-art originals below.
  - RETAINED deliberately: `pack/thunder/portrait.webp.b64` and
    `pack/viper/portrait.webp.b64` — their decode DIFFERS from the shipped portraits
    (superseded variants), so they are not duplicates; they stay until their content is
    dispositioned. They and the test fixture are the only `.b64` files left in the app
    package (verified by listing all five pack folders at branch head).
- Removed the dead staging folder `short-drama-mobile/art_transport/` entirely (verified:
  the path no longer exists on the branch). Its 6 sole-copy game-art encodings (match-3
  tiles ×3, snake lanterns ×3 — delivered art not yet shipped) were moved byte-exact to
  `agent-workspace/game-art/incoming/` BEFORE the originals were deleted (verified there
  by listing + blob SHAs).
- Deleted the committed live database `backend/data/app.db` + `app.db-wal` + `app.db-shm`
  (40.3 MB; verified: `backend/data/` now holds only the seed `library.json`) and added
  root + backend `.gitignore` rules so runtime DBs can never return.
- Labelled the backends: `backend/` canonical, `server/` legacy (`server/LEGACY.md`),
  decision recorded in `docs/ARCHITECTURE.md`; labelled `agent-workspace/` (its README).
- Wrote this map (`docs/PROJECT_MAP.md` in-repo; copy in the review workspace).
- No Dart file was moved or edited; no asset path changed; pubspec untouched — the app
  builds exactly as before, minus 34 bundled junk files and 40 MB of committed database.

## 9. Automation — `.github/workflows`

Two gates, split by cost. The **fast gate** runs on a pull request and on a push to `main`,
`wip/**`, `structure/**`, `release/**`, `muse/**` and `app-*`: the structure check, the wiring
check, `flutter analyze`, the test shards and the 200% text survey. It is seconds to a few
minutes, so it can be on every change. The **slow gate** is the emulator work (the integration
suite, the device screens) and the signed AAB: it runs on dispatch and on a nightly schedule,
because an emulator that costs twenty minutes on every push is an emulator people learn to
ignore.

None of it runs on the private repository: every job there dies before its first step with a
billing annotation, so a red mark on a private branch means nothing. The workflows run on the
public mirror, which is where a branch has to be pushed to be verified.

The table is generated by `node scripts/check-structure.mjs --write`. R15 fails when a
workflow is named by no document outside this table, and when the table itself is stale.

<!-- BEGIN GENERATED:workflows -->
| Workflow | File | Runs on | Named in |
| --- | --- | --- | --- |
| Signed AAB (Google Play) | `.github/workflows/aab.yml` | manual; schedule (0 4 * * *) | `docs/build-config.md`, `docs/LAUNCH_CHECKLIST.md` |
| Acceptance | `.github/workflows/acceptance.yml` | manual | `docs/build-config.md`, `RELEASES.md` |
| Admin preview (Flutter web) | `.github/workflows/admin-preview.yml` | manual; push (mirror/merged, wip/integration) | `docs/build-config.md` |
| Analyze only | `.github/workflows/analyze-only.yml` | manual; push (scratch/**) | `docs/build-config.md` |
| Build APK | `.github/workflows/apk.yml` | manual | `docs/AUDIT.md`, `docs/build-config.md` |
| Device screens | `.github/workflows/device-screens.yml` | manual; schedule (30 3 * * *) | `docs/build-config.md`, `.github/workflows/flutter-verify.yml` |
| Emulator run | `.github/workflows/emulator.yml` | manual | `docs/build-config.md`, `docs/qa-harness.md` |
| Flutter verify | `.github/workflows/flutter-verify.yml` | manual; push (main, muse/**, cap/**, release/**, wip/**, structure/**, app-*, backend/**); pull_request | `docs/AUDIT.md`, `docs/build-config.md` |
| Golden sweep and regeneration | `.github/workflows/golden-regen.yml` | manual; push (scratch/golden-**) | `docs/build-config.md` |
| HLS ladder proof | `.github/workflows/hls-ladder-proof.yml` | manual | `docs/build-config.md` |
| Integration verify | `.github/workflows/integration-verify.yml` | manual; schedule (0 3 * * *) | `docs/build-config.md`, `.github/workflows/flutter-verify.yml` |
| Size report | `.github/workflows/size-report.yml` | manual | `docs/build-config.md` |
<!-- END GENERATED:workflows -->

The HLS ladder proof (`.github/workflows/hls-ladder-proof.yml`) is dispatch-only: it builds two QA APKs, makes a real three-rung ffmpeg ladder on the runner, serves it from a fixture API, and drives four emulator cells (fast, weak, rollback, dub) that must each fail if the player picks the wrong stream or the wrong rung. Dispatch it on `mirror/merged`, because the private repository's Actions are billing-blocked.

## Playback

HLS transcode pipeline and signed playback: [playback-hls.md](playback-hls.md).
