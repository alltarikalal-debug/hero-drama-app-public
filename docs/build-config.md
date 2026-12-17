# Build configuration decisions

## USE_REMOTE_API_URL is deliberately off in 1.1.11

`apk.yml` bakes the server address at build time (`--dart-define=API_BASE_URL=`),
and `RemoteConfigService.apiBaseUrl` reads Remote Config only when the build
opts in with `--dart-define=USE_REMOTE_API_URL=true`
(`remote_config_service.dart:135-158`).

The opt-in is **not** set for 1.1.11, on purpose. Precedence with the define on
is: Remote Config's `api_base_url` when non-empty, otherwise the build-time
`API_BASE_URL`. With an empty Remote Config value the app behaves exactly as it
does today, so the define would be harmless *today* - but this Firebase project
is inherited from a template and its comment in the code records that it once
held a published `api_base_url` that answered 405. With the define on, such a
value becomes the primary host for every request, with a per-request failure
and fallback before the mock: slow, and it hides a broken server behind an app
that still looks fine. There is no server yet, so the define buys nothing.

Make this change in the build that ships alongside the server, and only after
Remote Config's `api_base_url` is empty or correct:

    flutter build apk --release --dart-define=USE_REMOTE_API_URL=true

## Ads

Ad unit ids resolve dashboard value first, then `--dart-define`, then Google's
test id (`lib/core/ads_config.dart`). `AppConfigService.interstitialEnabled`
defaults **true** (`app_config_service.dart:95-96`), so a dashboard that omits
the key leaves the player interstitial on; a dashboard that sets it false turns
it off whatever AdsConfig says.

iOS `Runner/Info.plist` still carries Google's test App ID
(`ca-app-pub-3940256099942544~1458002511`). Fine for an Android-first 1.1.11;
it must be replaced before any iOS build is submitted.

## Workflows: what each one is for, and who starts it

`docs/PROJECT_MAP.md` section 9 carries the generated table of triggers. This is the part a
table cannot say: why the job exists and who is expected to start it.

- `flutter-verify.yml` — the fast gate: structure, wiring, analyze, the two test shards and the
  200% text survey. Starts itself on a pull request and on a push to a working branch. This is
  the one that has to stay green, and the only one whose red mark means "do not merge".
- `integration-verify.yml` — the integration suite on a real Android runtime, which no widget
  test proves. Manual, and nightly. One emulator, all three files, and it asserts the boot
  line in the log, so a suite that passes without booting fails here.
- `device-screens.yml` — frames of the real app on a real runtime for the owner. Manual and
  nightly. Deliberately not a product gate: on `b46d04c` a screenshot run died mid-drive and
  reddened the job that says whether the product is sound.
- `aab.yml` — the signed Google Play bundle, built with the upload key decoded from repository
  secrets. Manual and nightly. The only workflow that produces a store bundle.
- `apk.yml` — test APKs with the server address baked in at build time. Manual, with inputs.
- `acceptance.yml` — drives a release APK with adb against a scenario file and asserts on what
  uiautomator reports. Manual, because it takes a scenario and optionally a build id.
- `emulator.yml` — a recording build that runs a scripted tap list and captures video,
  screenshots and logcat. Manual, because its whole purpose is the taps someone wants to send.
- `hls-ladder-proof.yml` — proves the HLS ladder on a device: builds two QA APKs, makes a real
  three-rung ffmpeg ladder on the runner, serves it from a fixture API over `adb reverse`, and
  runs four cells that must each fail when the player picks the wrong stream or the wrong rung
  (fast must reach 720p, weak must stay at 360p, rollback must never touch a ladder, a dub must
  never touch one). Dispatch-only, and it has to be dispatched on `mirror/merged`: the private
  repository's Actions are billing-blocked.
- `golden-regen.yml` — renders every golden frame at both text scales, prints one line per
  frame and fails when the number rendered is not the number the harness should produce; with
  `regen=true` it rewrites the goldens instead of comparing them. Dispatched by the code lane
  when a frame changes, and on a push to `scratch/golden-*`.
- `size-report.yml` — measures the release artefacts and prints the breakdown. Manual, and it
  uploads nothing, so it cannot deliver a build.
- `admin-preview.yml` — builds the app as Flutter web into `backend/public/admin/preview`
  with `BUILD_INFO.json`, so the dashboard's dock can show what an edit does to the app instead
  of saying the preview is not built. Manual only: a web build is minutes and nothing in the
  pipeline waits on it. The build itself is `scripts/build-admin-preview.sh`, which the code
  lane owns; the job's preflight fails with a sentence when that script is not in the branch.
- `deploy-api.yml` — deploys the server. Private only, and excluded from the mirror.
- `analyze-only.yml` — `flutter analyze` and nothing else, on a `scratch/**` branch. It exists
  because the app is written without a local Flutter SDK, so a parse error or a matcher that
  does not exist can only be caught by the compiler. Starts itself on a push to `scratch/**`;
  a human can also dispatch it. It is never a gate and no gate reads a scratch ref.

The split is the point: the fast gate can be on every change because it is cheap, and the slow
gate stays trustworthy because it runs on purpose rather than on every push.

## Before you push

Two rules, both learned by costing a gate cycle and a mirror publish.

**analyze runs on the exact tree, before the push.** Not from memory, not "the
same as last time": `flutter analyze` in short-drama-mobile, on the tree you are
about to push, and the commit message says what it printed. If analyze has not
run on that tree, the push waits. A compile error makes every other job on the
ref meaningless, so the gate cannot tell you anything else until it is green,
and finding it there costs a full run plus a mirror publish.

**Read the l10n diff before reverting it.** A local `flutter test` rewrites
lib/l10n/app_localizations*.dart. Those files belong in the commit when the ARB
changed, so reverting them wholesale to keep a diff tidy can take out a real
regeneration and leave the generated order disagreeing with the ARB - which
l10n_argument_order_test then fails on, in both languages. Revert only a
regeneration that changes nothing but formatting, and look at the diff first.

## The QA emulator harness

The harness and the traps in it are written down in `docs/qa-harness.md`: how a QA
build is assembled, the AppBootstrap gap that left every QA run without Firebase,
and what a gate must name before a cell can report green.
