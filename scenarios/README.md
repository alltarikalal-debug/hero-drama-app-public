# Acceptance harness for HERO Drama 1.1.10

Assertion-driven acceptance testing: the real APK, on a hardware-accelerated
emulator, driven by adb, asserting on the text and bounds that uiautomator
reports at every step. Built for the round-2 defect list, where "fixed" has to
mean "observed on a running build", not "changed in the source".

## Files, and where they go in the repository

| file | repository path |
| --- | --- |
| `scripts/acceptance.sh` | `scripts/acceptance.sh` |
| `scripts/ui.py` | `scripts/ui.py` |
| `.github/workflows/acceptance.yml` | `.github/workflows/acceptance.yml` |
| `scenarios/*.txt` | `scenarios/` at the repository root |

Nothing outside those paths is touched. The workflow is `workflow_dispatch`
only, so it cannot fire on a push.

## Why it runs on GitHub's runners and not locally

A tap-by-tap run needs an emulator that keeps up. This project's dev box has
one CPU and no KVM: the guest never goes idle (load average 33 on a fresh boot),
`adb install` of a 12 KB APK does not finish, `screencap` writes a 0-byte file
and `uiautomator dump` returns a single empty node because Flutter never
publishes semantics without an accessibility service. GitHub's `ubuntu-latest`
runners expose `/dev/kvm`, which the workflow probes and prints before it boots
anything, and fails fast if it is missing rather than producing a slow run that
looks like coverage.

## The APK under test

Built from the same tree, with the same dart-defines as `Build APK`
(`--dart-define=API_BASE_URL=`), with one deliberate difference:
`--target-platform android-x64` so it installs on the emulator. The report
records the commit, the APK sha256 and that difference.

So the harness proves the behaviour of this tree, in the offline/mock
configuration the owner installs. It does not prove anything ABI-specific, and
it is not the arm64 artifact the owner sideloads. If a defect can only appear on
arm64, this job will not catch it.

## What it can and cannot prove

Proved, on the running build, with a screenshot and a dump for every step:
- which screen is shown, in what order, and what text it carries;
- that a control exists and responds to a tap (the next screen is asserted);
- that consent, onboarding and session records are actually written
  (`FlutterSharedPreferences.xml` keys: `privacy_accepted`, `consent_version`,
  `consent_timestamp`, `api_refresh_token`);
- that a permission is no longer requested (`dumpsys package`);
- that a placeholder string no longer appears on screen.

Not proved by this harness, in any configuration:
- anything that needs a real backend: the trial's enforcement, a server-side
  coin balance, entitlement refusals. No staging server exists.
- anything that needs the store: paywall packages loading, real ad serving.
  The emulator image has no Play Store and the acceptance APK carries no
  RevenueCat keys.
- push delivery. A toggle can be asserted absent; a notification arriving
  cannot.
- anything visual in the sense of layout, spacing or polish. Pixels are
  captured for the record, but no assertion reads them. Layout judgement stays
  with the harness renders.

## Running it

Actions -> Acceptance -> Run workflow, with the scenario path. Default
`scenarios/01-first-launch.txt`.

Each run uploads `acceptance-report.txt`, every `ui_*.xml` dump, every
`shot_*.png` and `logcat.txt`. The report has one line per assertion:

```
STEP 4: expect Get Started
  PASS  expect 'Get Started' -> matched 'Get Started' at (40, 512, 240, 560)
```

and stops at the first failure, writing the dump and screenshot from the moment
it failed. A green job means every assertion in the scenario held; a red job
names the assertion, the expected text and what was actually on screen.

## Adding a scenario

One step per line, `#` for comments. `expect` and `tap` take a substring,
case-insensitive, matched against both `text` and `content-desc`; separate
alternatives with `|`. Full syntax is in the header of `scripts/acceptance.sh`.

Keep each scenario tied to one or two defect items and say which items it
covers at the top. A scenario that asserts everything tells you nothing when it
fails.

## What a green acceptance run actually means

Two things have to be true before a green here is worth quoting, and neither is
"the job went green".

**The checks ran.** The runner reads a scenario and performs the directives in
it. A scenario can only be trusted if the report says how many checks it
performed against how many it declared, and the gate compares the two. On
2026-12-05 a 25-line scenario performed two housekeeping steps and printed
"DONE. 2 steps, 0 failed", because the scenario was read from stdin and the
first adb call inherited it and swallowed the rest of the file. The gate looked
for the word FAIL, found none, and passed. adb now runs with </dev/null, the
scenario is read on fd 3, an unrecognised directive is fatal, and the gate fails
on a missing or empty report, on a missing DONE line, and when fewer checks ran
than were declared.

**The artefact is the right one.** The build job records the APK's sha256 and
the accept job refuses to install anything whose sha256 differs, so the binary
that ran is the binary that was built. The APK is signed with the same upload
key apk.yml enforces, checked by certificate fingerprint
(BC:B9:92:34:75:7F:F5:4C:E3:8B:B5:6C:D1:4C:BD:64:D6:C4:A3:69:78:2A:F9:A1:51:A8:DD:32:85:60:10:A8),
so it is the same class of build the owner installs rather than a debug build
that happens to boot. The caveat: acceptance builds x86_64 for the emulator and
the published APK is arm64, so this is the same tree, defines and signing key,
not the same bytes.

So a green run means the pipeline carried the right binary to an
accelerated emulator and the scenario's declared checks ran. It does not mean
the app was walked through end to end; that is what the scenarios are for, and
scenario 1 declares twelve checks.

## Two rules about workflows that cost us a day

A workflow can only be **dispatched** if its file exists on the **default
branch**, because GitHub resolves the workflow from there and then runs it
against the ref you name. Its **branch filter** decides whether a push triggers
it at all. Both bit us on 2026-12-05: acceptance.yml could not be dispatched
because the mirror's main did not carry it, and flutter-verify.yml stayed silent
on the cap branch because its filter listed only main and muse/**.

And the quiet failure mode: a branch that pushes and triggers nothing looks
exactly like a branch whose tests passed. The cap branch looked verified for an
hour because there was no run to contradict it. Check that a run exists before
believing a branch is clean.
