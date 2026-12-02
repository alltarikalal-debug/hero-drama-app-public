# Visual set, 2026-12-03

Real-device stills from the current `app-1.1` build, captured on the Android
emulator run [46995831989](https://github.com/alltarikalal-debug/hero-drama-app-public/actions/runs/46995831989)
with `qa_weather=storm` and the arena key on. 320x640 device screenshots, PNG,
3.1 MB total, so nothing is downscaled.

## Screens, in the order the run reached them

| # | file | screen |
|---|---|---|
| 1 | 01_launch_splash.png | launch: splash, before the app opens |
| 2 | 02_companion_chooser.png | launch: "Choose your companion" |
| 3 | 03_home_storm_arena_card.png | Home / Discover: storm clouds, companion card, the ARENA card |
| 4 | 04_home_greeting_toast.png | Home again: companion greeting toast, ARENA card |
| 5 | 05_my_list_empty.png | My List: empty state, poster bubble, companion line |
| 6 | 06_rewards.png | Rewards: coin header, daily stick, quests |
| 7 | 07_home_ad_reopened.png | Home: the image ad back on screen after the last tab tap |

## Walkthrough, as it actually ran

Taps, in order: close the image ad at (268,120), then Discover (27,610),
Shorts (80,610), My List (187,610), Rewards (133,610), Discover (27,610).

The ad's close tap worked: the chooser and Home shots after it carry no ad. It
re-fired when the run returned to Home at the end, which is the placement
working as configured, not a stuck overlay.

## Bubbles, from the log rather than from a claim

`bubble_spawn.txt` holds every line. Summary:

- 1 x `skip_blocked active=0` (the roll landed while the weather was blocked)
- 3 x `ok_yielded` - the first at `active=0`, the next at `active=1`
- 6 x `skip_max_at_once active=3`

So bubbles now spawn and reach the three-at-once ceiling. Before the lane fix
every roll was `skip_no_free_lane` and nothing ever appeared.

## What this run does not cover

- Player, series detail, the Shorts feed, profile, settings, the Arena lobby and
  an Arena match were not reached: the tap list stayed on the bottom tabs.
- Storm is on screen as cloud banks; no still caught the lightning loop mid-flash.
- On My List the bubble sits over the empty-state text ("Nothing watched yet").
  That is a keep-out gap worth a look, separate from the spawn fix.
- Nothing threw and nothing hung in this run; the one empty screen is My List,
  which is empty because no drama has been watched yet.
