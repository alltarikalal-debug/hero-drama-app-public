# Frost redraws — batch 3 manifest (2026-12-02; M-04 redelivery 2026-12-03)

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
| frost_idle | 240x360 | 12 | 134,032 (130 KB) | 308 | 23 | 53/53 | 0.000 | 0.000 | regenerate | https://drive.google.com/file/d/1FFkX_cjatZQLqTs0eus6R-Cw8Nk-G67u/view?usp=drivesdk |
| frost_sad | 240x360 | 12 | 158,548 (154 KB) | 310 | 22 | 35/36 | 0.218 | 19.681 | re-render | https://drive.google.com/file/d/1NZ0KoNSNQP3RA7KKbMiFNSGJ2nWc5_vO/view?usp=drivesdk |
| frost_surprised | 240x360 | 12 | 156,308 (152 KB) | 308 | 23 | 38/37 | 0.000 | 14.706 | regenerate (new sheet) | https://drive.google.com/file/d/1dnSf1xheQARWkOmbXb2mDJysBQ63IsIf/view?usp=drivesdk |

Total: 448,888 bytes. All 3 under the ~160 KB guide.

Notes:
- frost_idle regeneration caught a false-pass: the first build read union 308
  on panel seam pixels while the true figure was 292. Fixed with a seam-kill
  (>90%-opaque rows/cols) + bbox at alpha>80; the delivered file measures
  h=308 at both alpha>20 and alpha>80. Per-frame anchoring (bbox centre-x to
  120, bottom to 337) keeps every frame at cx 119–120, bottom 336.
- **M-04 redelivery of frost_surprised (2026-12-03):** Instinct's
  verification REJECTED the earlier re-render — the figure height dropped
  from 304 to 172–179 px in frames 7–11 (a visible shrink-and-snap on the
  loop seam). Root cause: the defect is in the ORIGINAL pack sequence —
  source frames 7–11 are genuinely wide crouch poses (387–477 px tall vs
  682 for frame 1), so no per-frame scaling of that sequence can fix it.
  Fix: FULL regeneration from a NEW 4x3 pose sheet (generated 2026-12-03,
  prompted for consistent standing scale across all 12 poses and NO panel
  dividers; the sheet came back divider-free, all poses standing). Composed
  with per-pose height normalisation (each pose scaled to exactly 308,
  width cap 220) + the usual centre-x/bottom anchoring, muxed at q20.
  Verification on the delivered file: check_clip.py PASS (union_h 308,
  gap 23, sides 38/37, loop 0.000, 152 KB) plus a per-frame height trace
  at alpha>80: **308 in all 12 frames** (rejected build's trace: 304, 267,
  253, 269, 280, 248, 176, 211, 177, 172, 176, 304). WebP md5
  ae97ac92dca275bdba491e2fc1ff10b5.
- The green aura under the character in the rejected re-render was part of
  the original pack's source frames; the new sheet has no aura, so the
  redelivered clip does not carry one.
