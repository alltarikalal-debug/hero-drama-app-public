# 九州擂台 / Nine Provinces Arena — Motion Spec (Phase 2)

Companion to `agent-workspace/arena/GDD.md` (§10 budget) and
`design-sheet.md`. Everything here is Flutter widget animation + the
existing character state clips. **No new video, no shaders.**

## 0. Hard rules

1. **One animated character at a time** (polish-plan rule). The other
   fighter is a still (first frame of the relevant state clip).
2. State clips stay inside the existing ~160 KB/state budget; Arena adds
   no new clips — it reuses the pack's 10 states per fighter.
3. Reduce-motion setting: every animation below collapses to its static
   end frame. Off-screen: paused.
4. Budget on Redmi 10C class: no simultaneous full-screen image animation;
   the stage backdrop never animates. Only the active character, bars,
   and small UI accents move.

## 1. Global timings

| Element | Duration | Curve (Flutter) | Notes |
| --- | --- | --- | --- |
| Screen enter | 240 ms fade + 12 px rise | `easeOutCubic` | Cards stagger 40 ms apart, max 5 |
| Screen exit | 160 ms fade | `easeInCubic` | |
| Button press | 90 ms scale to 0.97, release 140 ms | `easeOut` | |
| Emote chip tap | 160 ms crimson flash + pop 1.12× | `easeOutBack` | The sent emote floats up 48 px and fades over 600 ms |
| Power bar fill | 600 ms per update | `easeOutCubic` | Numbers count with the bar |
| Pot pill change | 300 ms gold pulse | `easeInOut` | On any coin change, anywhere |
| Count-up (results) | 900 ms total | `easeOutCubic` | Breakdown rows land one by one, 120 ms apart |
| Tab switch | 180 ms crossfade | `easeInOut` | No slide — cheap on low-end |

## 2. Screen beats

### Lobby
- Mark settles: `arena_mark.png` scales 1.04 → 1.0 + fades in over 350 ms
  on first entry only.
- The open round's dot （战） breathes: ring opacity 0.55 ↔ 1.0, 1600 ms
  loop. This is the only looping UI animation in the Arena.
- Teahouse lantern strip: lit lanterns are static gold; when the group
  gains an episode while the lobby is open, the next lantern lights with a
  300 ms fade. No flicker loops (battery + taste).

### Mode select
- Doors enter staggered (see §1). A live round shows its remaining time
  on the 擂台赛 door; no other motion.

### Match — the duel beats
1. **Intro (900 ms, once):** banner seam flash (white-gold line at the
   banner's centre seam, opacity 1 → 0 over 300 ms) → your fighter slides
   in from the left 24 px + fades (300 ms) → opponent still fades in
   (200 ms). Then your fighter's `guide`/`talk` clip plays (the one
   animated character).
2. **Power change:** when power lands (returning from watching), bars
   refill per §1 and the changed fighter's clip switches to `greeting`
   for one loop, then back.
3. **Emote received:** the opponent's portrait medallion pops (160 ms)
   with the emote chip floating from their side. Their fighter does not
   animate (rule 1).
4. **Round end:** freeze both fighters → 200 ms hold → route to Results.

### Results — win ceremony (total ≈2.4 s, skippable by tap)
1. 0 ms — winner's `celebrate` clip plays (one loop ≈1.2 s); loser is a
   `sad` still at 40% opacity at the edge.
2. 150 ms — 胜利 word fades/scales in (serif, 300 ms, `easeOutBack`).
3. 500 ms — the round seal stamp drops: `seal_stamp.png` falls 30 px,
   rotates 12°, lands with a 90 ms squash and a dust-ring (a gold ring
   stroke expanding 0 → 120 px, fading, 400 ms). This is the Arena's one
   signature effect; it is a widget animation, not a video.
4. 700–1600 ms — breakdown rows count up (§1); the coin line lands last
   with the pot-pill pulse.
5. Loss variant: your `sad` clip plays once, no stamp; the rematch button
   is the primary action and pulses once at 1200 ms. Never mock the loser:
   copy is 「明日再战」 (tomorrow we fight again).

### Ranks
- Your pinned row: on a rank change since last visit, the row flashes its
  gold border once (400 ms). Likes arriving live pop the thumbs icon
  (160 ms). No list reordering animation — rows update in place at the
  weekly snapshot.

### Rewards
- Seal earned: the tile flips (300 ms, `easeInOut`, rotateY via
  `Transform` perspective) from silhouette to crimson, once, when first
  seen.
- Title unlock (every 5 seals): the title badge scales 0.92 → 1.0 with a
  gold ring sweep (600 ms).
- Surprise box: tap → lid lift is a 240 ms translate of the star icon +
  contents fade in. The box never shakes in a loop (no gambling grammar).

### Hall of fame
- Frame draws itself on first entry: edges fade in from the corners
  outward over 500 ms. Champion portrait fades in at 300 ms. Afterwards
  the screen is static — it is a plaque, not a feed.

## 3. Interconnection moments

- **Peak hour:** the owner's golden cloud clip drifts over the lobby top
  (the app default cloud, reused — no new asset) while the dashboard-set
  window is live; points lines show ×2. It never covers the mark.
- **From watching:** finishing an episode outside the Arena shows the
  standard +power toast inside the player; entering the Arena afterwards,
  the lobby power contexts (round dots, duo card) are already updated —
  no collect step, no extra tap.
- **To the games:** the pot pill is the same component as Snake/Match-3's
  coin line; a coin earned anywhere pulses it everywhere.

## 4. What never animates

Backdrop art, posters, the hall-of-fame frame (after first entry), prices
or coin values in lists (they count only on Results), and anything on the
Classic screens — the Arena's motion language stays inside the Arena.
