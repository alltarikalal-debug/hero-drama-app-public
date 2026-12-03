# Viper redraws — batch 3 manifest (2026-12-02; completed 23:18 EET)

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
| viper_idle | 240x360 | 12 | 146,230 (142 KB) | 308 | 23 | 51/51 | 0.000 | 0.000 | regenerate | https://drive.google.com/file/d/1gV6HJbgIkpRTRZGZo3GuAMpEhJvLUDEw/view?usp=drivesdk |
| viper_guide | 240x360 | 12 | 128,288 (125 KB) | 307 | 22 | 16/16 | 0.000 | 24.69 | width redo (5% narrower) + keyframe mux q25 | https://drive.google.com/file/d/18ZyaMH5GgiZuKIGpdWcBxT2HDU5PpZlc/view?usp=drivesdk |

Total: 274,518 bytes. Both under the ~160 KB guide.

Notes:
- viper_guide was 241 KB — size-fixed to 142 KB by decoding to PNG frames
  and re-muxing with the custom keyframe muxer at q25 (frame 12 forced to a
  copy of frame 1, loop 0.000); side-by-side frame check shows no visible
  quality loss (mean abs diff ~3.1).
- viper_guide WIDTH REDO (2026-12-03 00:30 EET, Instinct 23:16 UTC verdict):
  221 px was 2 px over the 165–219 band (earlier 'accepted' ruling replaced).
  Poses re-composed 5% narrower by horizontal resample around the figure
  centre (x=119); same 12 frames/motion/loop. Re-muxed with the keyframe
  muxer at q25 (frame 12 == frame 1, loop 0.000). Max width now 211 px at
  alpha>0 / 205 at alpha>80, height 308/310 unchanged, sides 16/16.
  Drive file replaced in place (same link, new content 128,288 B).
- viper_idle regenerated from a portrait pose sheet with per-frame anchoring
  (bbox centre-x to 120, bottom to 337); every frame sits at cx 119–120,
  bottom 336. True figure height confirmed h=308 at both alpha>20 and alpha>80.
- Thin green keying fringe on silhouette edges matches the shipped
  thunder_idle (house standard); no stronger despill applied, it would shift
  viper's green armor.
