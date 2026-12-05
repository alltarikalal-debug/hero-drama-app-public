# Luna redraws — batch 2 manifest (2026-12-02; completed 22:50 EET)

Batch 2 of the clip-consistency redraw (requests/clip-consistency-2026-12-02.md).
All clips: 240x360, 12 frames, 24 fps, alpha WebP, seamless loop (frame 12 ==
frame 1). Verified with agent-workspace/characters/redraws/check_clip.py
(union height 300–314, bottom gap 20–26, side margins ≥10, loop diff <0.5).
Files live as `.webp.b64` in this folder (base64 text — the GitHub connector
cannot push binary files) and as WebP on Google Drive in "Hero Drama Fighters
Pack v1" (folder 1VDzUcuGCbx7Swq3NTk3mcpbT5ssZw-X6), every file verified
shared: true (anyone with link, reader).

| clip | canvas | frames | bytes | union_h | gap | sides | loop_diff | frame1-vs-idle | route | Drive link |
|---|---|---|---|---|---|---|---|---|---|---|
| luna_idle | 240x360 | 12 | 161,380 (157 KB) | 308 | 22 | 27/26 | 0.084 | 0.000 | regenerate | https://drive.google.com/file/d/1kt0NZAH2wc_jYMgOtjZujhXessR4aL9D/view?usp=drivesdk |
| luna_greeting | 240x360 | 12 | 158,042 (154 KB) | 309 | 22 | 28/27 | 0.038 | 8.979 | regenerate | https://drive.google.com/file/d/1caVOKeaqCDSyTuRPx_94CBLgaaGWBzAC/view?usp=drivesdk |
| luna_guide | 240x360 | 12 | 160,248 (156 KB) | 308 | 23 | 38/38 | 0.065 | 13.303 | regenerate | https://drive.google.com/file/d/1htweaMnRA7rwSCcO1UPkzDn4eWFSZm3X/view?usp=drivesdk |
| luna_talk | 240x360 | 12 | 157,084 (153 KB) | 307 | 23 | 30/31 | 0.346 | 14.286 | regenerate | https://drive.google.com/file/d/1Peg9DllVITt4MBaW1aNMb1IGFvJ_o_Qc/view?usp=drivesdk |
| luna_angry | 240x360 | 12 | 161,686 (157 KB) | 308 | 23 | 38/39 | 0.204 | 11.142 | regenerate | https://drive.google.com/file/d/1A_jCVocEqIijW6n-groT9PpGe8TBpu6J/view?usp=drivesdk |
| luna_joyful | 240x360 | 12 | 162,194 (158 KB) | 305 | 22 | 10/10 | 0.000 | 30.417 | re-render | https://drive.google.com/file/d/1TtAD2EoihCKH2CXXbiY6xh3MzZaOFmpa/view?usp=drivesdk |
| luna_surprised | 240x360 | 12 | 162,882 (159 KB) | 308 | 23 | 32/31 | 0.274 | 11.123 | regenerate | https://drive.google.com/file/d/1Ea7Yg9T-SFjskuvjhx2trLN9C72Pvy_m/view?usp=drivesdk |
| luna_sleepy | 240x360 | 12 | 154,384 (150 KB) | 308 | 22 | 42/42 | 0.000 | 14.198 | regenerate | https://drive.google.com/file/d/1PB00lDnuQIVia1y-M_0_rdkiTcLDnYcp/view?usp=drivesdk |

Total bundle: 1,277,900 bytes (~1.22 MB for 8 clips). All 8 clips are UNDER
the ~160 KB guide.

Notes:
- luna_sleepy was last only because its frame 3 (yawn) failed the edge check
  twice — the sash ribbons kept sweeping to the image border. Third attempt
  (ribbons hanging straight down) passed.
- frame1-vs-idle on the seven regenerated clips is 9–14 (tighter than
  thunder's 19–30 — luna's sheets were more consistent). luna_joyful is a
  re-render, so like thunder celebrate/surprised it starts from its state
  pose, not the idle pose (30.42).
- luna_joyful is the widest clip in the batch (220 px union width); the
  regenerated clips run 156–187 px wide at height 307–309.
