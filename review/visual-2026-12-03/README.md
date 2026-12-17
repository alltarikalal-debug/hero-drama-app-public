# Visual review set, 2026-12-03

Eleven screens of the Hero Drama app, captured on an Android emulator from the
release build of version **1.1.1 (11)**. The stills are here to be looked at,
not to prove that a feature is finished. Everything below was seen on the
emulator; nothing here was checked on a physical Redmi 10C.

## What was built

| item | value |
| --- | --- |
| app version | 1.1.1 (11) |
| source commit | `56bcabc` (version bump), on top of `d9275f5`, `ec855e6`, `c8865fe`, `7181863` |
| commits after it | `b9dead6`, `dbb8f41b`, `5645331` (signing and CI only, no app code) |
| QA-only commits | `29fb68e`, `e335111` (debug bubble gating on QA boot paths, not shipped behaviour) |
| build type | release, arm64-v8a, signed with the fixed review keystore |
| signing cert SHA-256 | `BC:B9:92:34:75:7F:F5:4C:E3:8B:B5:6C:D1:4C:BD:64:D6:C4:A3:69:78:2A:F9:A1:51:A8:DD:32:85:60:10:A8` |
| APK size | 135,415,779 bytes |

The captures were taken from emulator runs on the mirror repository
(`alltarikalal-debug/hero-drama-app-public`). Each still lists the run id and
the mirror commit that run built, so a still can be traced back to a workflow
log and a logcat.

## Bubble QA pin: OFF

The app has a debug switch, `QA_BUBBLE_PIN`, that forces a bubble to spawn at a
fixed place so it can be photographed. It was **off** for every capture here.
So no bubble was staged: where a still shows no bubble, the app really spawned
none during that run, and the run's `logcat.txt` carries a `BUBBLE_SPAWN` line
saying why (`skip_blocked`, `skip_route`, `skip_ad`, or `ok spot=…`).

This matters for reading the set. Bubbles are supposed to appear while the
viewer is browsing, so a still with no bubble on a browsing screen is either a
quiet minute or a blocked spawn. The log column below says which.

## The stills

| file | screen | run id | mirror commit | bubble in still | `BUBBLE_SPAWN` in that run |
| --- | --- | --- | --- | --- | --- |
| `01_arena_lobby.png` | Arena lobby, three rounds today, mode cards, today's two opponents | 47045803950 | `deb6bdc` | no | `skip_route` ×11 |
| `02_arena_standings.png` | Arena standings | 47018389312 | `a0ad7ae` | no | `skip_blocked` ×10 |
| `03_series_detail.png` | Series detail, episode list | 47021376559 | `0bd43e9` | no | `skip_blocked` ×10 |
| `04_player_gestures.png` | Player, gesture sheet over a playing episode | 47023640528 | `5fae006` | no | `skip_blocked` ×13 |
| `05_interest_picker.png` | Interest picker, first launch (not the taste quiz) | 47025495696 | `5fae006` | no | `skip_blocked` ×10 |
| `06_settings.png` | Settings | 47029308675 | `5fae006` | no | `skip_blocked` ×10 |
| `07_home_ad_up.png` | Home with an image ad up | 47033654111 | `5fae006` | no | `skip_ad` ×5, `skip_blocked` ×8 |
| `08_shorts_trial_mode.png` | Shorts, trial mode | 47037648054 | `5fae006` | no | `skip_blocked` ×13 |
| `09_home_no_ad.png` | Home, no ad | 47039862749 | `5fae006` | no | `skip_ad` ×2, `skip_blocked` ×16 |
| `10_profile_guest.png` | Profile, guest state | 47041654579 | `5fae006` | no | `skip_blocked` ×13 |
| `11_home_bubbles.png` | Home with three feed bubbles over the cards | 47047918198 | `3dc834e` | yes, three | `ok spot=…` ×8 |

`skip_ad` is deliberate: a bubble does not spawn on top of a full-screen ad.
`skip_blocked` and `skip_route` are the gate reasons. Both come from a QA-only
boot path, and both are addressed in the QA-only commits above; they are not
shipped bugs, and the app on a real phone does not take either path.

## Defects found in this pass

1. **Image ad fired too often.** A five-second image ad could come back on a
   second Home visit inside the same session. Fixed in `ec855e6`: one ad per
   session, ten minutes apart, never twice on a Home visit. The two numbers now
   come from the dashboard (`d9275f5`), with the same values as the built-in
   defaults and an out-of-range value falling back to the default.
2. **Series detail: the trial line sits on the poster art.** The "trial" line
   under the title overlaps the bottom of the poster. Visible in
   `03_series_detail.png`. Not fixed; next pass.
3. **Rotating banner creative.** The Home banner rotates through creatives that
   were not reviewed for this pass. Next pass.
4. **Bubbles were never reaching a browsing screen on a QA boot** (capture
   harness only). The splash hold was never released, so the weather gate
   blocked every spawn (`29fb68e`), and a QA boot sitting on the QA screen was
   not treated as a browsing route (`e335111`). Both are debug-path fixes and
   change nothing on a real install. Confirmed on run 47047918198: eight
   `BUBBLE_SPAWN ok` lines and three bubbles in the frame.

## Reading the stills

- All interface text in the stills is English. The Chinese strings exist in the
  same screens; the capture device was left on English.
- There is no weather still in this set. Run 47047918198 was asked for the
  simulated rain state (`qa_weather=rain`) and the rain layer never showed in
  the frame, so `11_home_bubbles.png` is filed for the bubbles, not for
  weather. A weather still needs a run where the layer actually shows.
- `05_interest_picker.png` is the interest picker that a first launch opens, not
  the taste quiz ("What do you like?"). The quiz itself still needs a still.
- In `11_home_bubbles.png` the three bubbles spawn, but all three land on top
  of something (two over cards, one over Play now). The spawn gate now works;
  the placement does not, and it is on the defect list.
- The Arena screens are the simulated arena: the badge in the lobby still says
  so.

## How a still was made

`.github/workflows/emulator.yml` boots an API 34 x86_64 emulator, installs the
release APK from a named build run, and runs a tap script (`scripts/emu_run.sh`
supports `q:snap`, `q:ad`, `q:settle`, `tapt:<label>`). `tapt:` finds a widget
by its accessibility label in a uiautomator dump; blind coordinate taps are
unreliable on this app and were not used. Each run uploads its screenshots,
logcat and a `run_log.txt` that records every label it found and where.
