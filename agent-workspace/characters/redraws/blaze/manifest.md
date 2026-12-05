# Blaze redraws — batch 3 manifest (2026-12-02; M-04 redelivery 2026-12-03)

Batch 3 of the clip-consistency redraw (requests/clip-consistency-2026-12-02.md).
All clips: 240x360, 12 frames, 24 fps, alpha WebP, seamless loop (frame 12 ==
frame 1). Verified with agent-workspace/characters/redraws/check_clip.py
(union height 300–314, bottom gap 20–26, side margins ≥10, loop diff <0.5).
Files live as `.webp.b64` in this folder (base64 text — the GitHub connector
cannot push binary files) and as WebP on Google Drive in "Hero Drama Fighters
Pack v1" (folder 1VDzUcuGCbx7Swq3NTk3mcpbT5ssZw-X6), every file verified
shared: true (anyone with link, reader).

| clip | canvas | frames | bytes | union_h | gap | sides | loop_diff | frame1-vs-idle | route | Drive link |
|---|---|---|---|---|---|---|---|---|---|---|
| blaze_guide | 240x360 | 12 | 159,902 (156 KB) | 308 | 23 | 44/45 | 0.000 | 19.399 | regenerate + slit fix | https://drive.google.com/file/d/1dEW0gQSDLvXUXhne6ssCWNnx7AzUD40S/view?usp=drivesdk |

Notes:
- blaze_guide is the only blaze clip in the 21-clip list. Regenerated from a
  portrait pose sheet (1280x1920, 4x3), chroma-keyed to true alpha, sequenced
  out-and-back from the idle pose with the custom keyframe muxer.
- At q25 the encode came out 161 KB, so it got the q20 treatment (visually
  identical). The M-04 redelivery below measures 159,902 bytes at q20.
- frame1-vs-idle (19.399) is measured against the ORIGINAL pack's blaze_idle
  frame 1 rendered at the same framing (target 308, bottom 337) — no redrawn
  blaze_idle exists yet. Per-frame anchoring keeps every frame at cx 119–120,
  bottom 336. True figure height confirmed h=308 at both alpha>20 and alpha>80.
- **M-04 redelivery (2026-12-03):** Instinct's verification REJECTED the
  first build — a flat grey horizontal bar across the figure at hip/hand
  height in frames 1, 8–12. Root cause (measured): the bar was a TRANSPARENT
  SLIT — the compose step's seam-kill zeroed the sheet's panel-divider rows
  where they crossed the figure, leaving fully-transparent rows inside the
  figure (frame 1 rows 169–175; frame 9 rows 173–186). Fix: vertical
  inpainting in scratch_batch3/compose_b3.py — every fully-transparent
  interior row/column of each cropped pose is filled by premultiplied
  interpolation from the neighbouring figure rows — then re-composed from
  the SAME sheet (no regeneration; the other frames were already good) and
  re-muxed at q20. Verification on the delivered file: check_clip.py PASS
  (union_h 308, gap 23, sides 44/45, loop 0.000, 156 KB) plus a
  transparent-row scan — ZERO fully-transparent rows or columns inside the
  figure bbox (alpha>80) in all 12 frames (rejected build had 5–14 slit
  rows in frames 1, 8–12). WebP md5 a447a9d7ed3ba775ea10a26952178e94.
