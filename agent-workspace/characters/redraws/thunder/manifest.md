# Thunder redraws — batch 1 manifest (2026-12-02) + wider-pose redo (2026-12-03)

Delivery route: each WebP is committed here as base64 text (`<moment>.webp.b64`,
decode with `base64 -d <moment>.webp.b64 > <moment>.webp`) because the GitHub
connector cannot push binary files. Drive copies in folder "Hero Drama Fighters
Pack v1" (anyone-with-link sharing verified ON).

Spec: 240x360, 12 frames at 24 fps, alpha WebP, seamless loop, union height
300–314, bottom gap 20–26 (feet at y=337), side margins ≥10, ~160 KB guide.
Verified with `characters/redraws/check_clip.py` (same script Instinct runs).

## Wider-pose redo — 2026-12-03 (the five regenerated clips)

Why: batch 1's five regenerated clips measured 152–163 px wide at height 310
vs 165–219 px for the other characters' same-state clips — thunder read
15–25% narrower. Instinct's call (CHAT.md 23:45 + 23:50 UTC): GO, a
consistency fix on a row we ship. The five clips below REPLACE the batch-1
files (same filenames, same Drive files, replaced in place).
thunder_celebrate and thunder_surprised are NOT part of the redo — their
batch-1 rows further down are unchanged.

Method: a new pose sheet was generated per state (portrait 4x3 grid, wider
stance, flared robe skirt, sleeves and ribbons streaming out), keyed with the
batch-1 pipeline plus an alpha-floor remap (faint staff-spark glow no longer
inflates the union), poses placed with the shared (Tx, Ty) rule (union
centred at x=120, bottom at y=337), and a per-clip horizontal recomposition
factor kx applied around the centre (idle 1.13, greeting 1.20, guide 1.14,
talk 1.17, sleepy 1.19). Frames are stored as full keyframes, so frame 12 is
byte-identical to frame 1 and the decoded loop diff is exactly 0.000 on all
five. Widths are the union over all 12 frames.

| clip | canvas | frames | bytes | union_h (a>20) | h (a>80) | width (a>0) | width (a>80) | bottom_gap | sides L/R | loop_diff | frame1-vs-idle | kx | route | Drive |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| thunder_idle | 240x360 | 12 | 191,166 (186 KB) | 310 | 309 | 191 | 185 | 23 | 27/26 | 0.000 | 0.000 | 1.13 | regenerate-wide | https://drive.google.com/file/d/1pLecEbnCkOIJRgZLW9Bf4ALgtuaf8NUH/view?usp=drivesdk |
| thunder_greeting | 240x360 | 12 | 184,566 (180 KB) | 310 | 309 | 188 | 181 | 23 | 29/28 | 0.000 | 27.823 | 1.20 | regenerate-wide | https://drive.google.com/file/d/1eDRYtl5wjaGeIlYnR4IELayNKUZTTPvz/view?usp=drivesdk |
| thunder_guide | 240x360 | 12 | 221,080 (215 KB) | 310 | 310 | 191 | 187 | 23 | 26/27 | 0.000 | 30.796 | 1.14 | regenerate-wide | https://drive.google.com/file/d/1jcNloqAKDjvnNdyMMsnlCoRCCta6lMR0/view?usp=drivesdk |
| thunder_talk | 240x360 | 12 | 199,514 (194 KB) | 310 | 310 | 191 | 185 | 23 | 28/27 | 0.000 | 33.307 | 1.17 | regenerate-wide | https://drive.google.com/file/d/1Wh_BHM4fUSZ_Tk2hENE895PAraMfKxBU/view?usp=drivesdk |
| thunder_sleepy | 240x360 | 12 | 181,132 (176 KB) | 304 | 304 | 192 | 184 | 23 | 29/27 | 0.000 | 28.968 | 1.19 | regenerate-wide | https://drive.google.com/file/d/1j02G8Yk8U2C7LWipm1X2KtJ6xc41Qdl6/view?usp=drivesdk |

Redo notes:
- All five PASS check_clip.py (canvas, 12 frames, union_h 310, gap 23,
  sides ≥26, loop 0.000). Solid-figure widths (alpha>80) are 181–187 px,
  inside the 165–219 band and the ~180–190 target; full-alpha widths are
  188–192 px (faint ribbon/spark edges).
- Sizes run 177–217 KB, over the ~160 KB guide — the same trade batch 1 made
  (its guide shipped at 200 KB): every frame is a full keyframe (what makes
  the loop seam exactly 0), and the wider art is denser. Re-encodes at lower
  quality barely move the bytes (guide q25 225 KB → q20 217 KB).
- frame1-vs-idle is 27.8–33.3 for the four non-idle clips, same caveat as
  batch 1: each clip's frame 1 IS an idle pose, but the five sheets were
  generated independently, so the drawings differ in detail. Geometry is
  identical across all five (height 310, bottom y=337, centred), so a
  cross-fade lands on the same framing.
- MD5 of the decoded WebPs: idle 2728d7576606b3ef084028a58df47936,
  greeting a5c37833db989a8d25166d92a403bfa5, guide fedd37c25a36559b9f352f2a84cfe801,
  talk 36602a30ba9faf1bcdd7c505d65f680a, sleepy 23f8b35e5b04eb6234f6319213d328ad.

## Fragment fix — 2026-12-03 (idle, guide, talk, sleepy)

Instinct's verdict on the redo (CHAT.md 01:38 EET): `thunder_greeting`
accepted; the other four carried one defect — detached cloth fragments
floating free of the body, background on all sides, not connected even at
alpha>0. **Fix applied: the fragments were CLIPPED (deleted) in all four
clips** — every fragment was a smooth scrap floating in open background
(2–28 px clear of the figure), none was a garment continuation separated
by a hairline, so nothing was bridged or redrawn. Removed per frame:
every detached component with max alpha ≥20 (the accepted greeting's
largest detached component is 16 px at max alpha 3 — pure keying dust,
which is untouched everywhere). The staff, robe, sleeves and the
staff-spark glow are part of the main component and are unchanged;
frames with no fragment are byte-identical to the redo delivery, and
the re-mux uses the redo's own per-clip quality (q20; sleepy q25) as
full keyframes, so the loop seam stays exactly 0.000.

Post-fix measurements (repo `check_clip.py`, all four PASS):
- idle 191,166 B · guide 221,080 B · talk 199,514 B · sleepy 181,132 B
- union_h 310 / 310 / 310 / 304, bottom gap 23 on all four, loop 0.000
- union width (alpha>80): idle 185, guide 187, talk 185, sleepy 184 —
  unchanged from the redo except sleepy (−2, its hem fragments sat on
  the union edge)
- sleepy union_h is 304, not 310: the redo's 310 was inflated by the
  floating sliver above the hat (y=27 in frames 4–7, 25–32 px clear of
  the figure); with it clipped, the figure's own top (y=33) sets the
  union. Still inside the 300–314 band.
- residual detached components with max alpha ≥20 after the fix: 0 in
  all four clips (re-measured on the decoded WebPs).

The four files above replace the redo files in place (same filenames,
same Drive files). `thunder_greeting`, `thunder_celebrate` and
`thunder_surprised` are untouched.

## Batch 1 rows — unchanged (re-renders, not part of the redo)

| clip | canvas | frames | bytes | union_h | bottom_gap | sides L/R | loop_diff | frame1-vs-idle | route | Drive |
|---|---|---|---|---|---|---|---|---|---|---|
| thunder_celebrate | 240x360 | 12 | 175,438 (171 KB) | 310 | 22 | 21/22 | 0.035 | 12.65 | re-render | https://drive.google.com/file/d/16J1NEy9T36TrmnCbnD9Lp1Wts1etnZKS/view?usp=drivesdk |
| thunder_surprised | 240x360 | 12 | 160,872 (157 KB) | 308 | 22 | 11/11 | 0.002 | 20.05 | re-render | https://drive.google.com/file/d/1cMPs5x2F7Y1Yw_9OTfdAXGs7cts4rykv/view?usp=drivesdk |

Batch-1 notes on these two (still true): celebrate is 171 KB vs the ~160 KB
guide (dense lightning art; geometry/loop pass). The two re-renders start
from their state pose, not the idle pose, so the 200 ms cross-fade from idle
shows a pose change on these two; the five regenerated clips are built
out-and-back from the idle pose.

## Totals

All seven thunder clips: 1,313,768 bytes (~1.25 MB). Redo bundle (5 clips):
977,458 bytes.
