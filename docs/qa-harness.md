# The QA harness, and the traps in it

Every emulator run in this project is a QA build: a release APK with
`--dart-define=QA_CAPTURE=true` plus switches from `lib/qa/qa_boot.dart`, driven
by `scripts/emu_run.sh` through `.github/workflows/emulator.yml`.

## A QA boot skipped AppBootstrap, and that hid Firebase from every run

Found 2026-12-17, in run 50130790020.

`AppBootstrap.ensureInitialized()` is called from the splash screen and nowhere
else. A QA boot (`QA_START_SCREEN` / `QA_START_ROUTE`) deliberately skips the
splash, so it also skipped Firebase, `AuthService.initialize()` and the API
context. The logcat line that gives it away:

    ❌ Error initializing UserProvider: [core/no-app] No Firebase App '[DEFAULT]' has been created

Until this was found, every QA run was testing an app with no Firebase at all.
Anything that needs a session - playback above all - could only ever answer 401,
and the player opened with an empty URL (`qa_player: open kind=mp4 host= path=`).
The shipping app always mounts the splash, so nothing about it was wrong; that is
why no amount of staring at the app explained it.

`QaStartScreen` now starts the bootstrap for every QA entry and the screens that
resolve data await it. `QA_GUEST_SESSION=true` additionally takes an anonymous
session on a fresh install, which the shipping app deliberately never does.

**Check this first** when a QA cell fails on an authenticated call: grep the
artifact's `logcat.txt` for `core/no-app`.

## A gate must name the screen it reached

A cell that takes a snapshot declares `expect_label`, `expect_log`, or a
`q:gate:<label>` in its taps, and the run fails when it does not appear. Two
sweeps before this rule reported green frames of the wrong screen.

The failure mode to watch for now is the opposite one: a correct screen behind a
gate string that does not match. A cell gated on a Korean title went red while
the feed underneath was rendering that catalogue correctly, because the first
screen showed different titles. Read the frame before believing the gate.

## Where the evidence lands

Each cell uploads `shot_*.png`, `logcat.txt`, `logcat_live.txt`, `app-death.txt`,
`run_log.txt` and `screens.txt` as the artifact `emulator-run`. A cell is only
green when the process did not die, every snapshot asked for was taken, and the
gate was satisfied - the workflow checks all three.
