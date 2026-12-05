# 九州擂台 / Nine Provinces Arena — Design Sheet (Phase 2)

Companion to `agent-workspace/arena/GDD.md`. All sizes are design px on the
1080×1920 canvas; divide by 2.625 for dp at a 411 dp-wide phone, or read the
sp/dp column directly. Copy is Chinese + English only. Numbers shown anywhere
in the Arena obey the real rules: **15 points = 1 coin, 120 coins/day shared
pot, 3 challenge rounds/day, power ceiling ≈205/day, group goal 500
episodes/week**.

## 1. Palette

| Token | Hex | Role |
| --- | --- | --- |
| `arenaInk` | `#0B0205` | Screen background, top of gradient |
| `arenaInk2` | `#2A060B` | Screen background, bottom of gradient |
| `arenaPanel` | `#1E0A0F` | Card surface |
| `arenaPanelHi` | `#341210`–`#2C0F14` | Highlighted card (your pinned row, pot card border glow) |
| `arenaGold` | `#F5C451` | Primary accent: titles, values, active states, power bar (you) |
| `arenaGoldDeep` | `#D4902A` | Borders, secondary accent, medal/frame metal |
| `arenaLine` | `#785428` | Card hairline borders on dark |
| `arenaCrimson` | `#C1121F` | Primary action fill, opponent bar, seal red |
| `arenaCrimsonDeep` | `#7A0A14` | Crimson shading, versus flame side |
| `arenaText` | `#F6EEE2` | Primary text (≈13.9:1 on `arenaInk`) |
| `arenaTextDim` | `#C4AC94` | Secondary text (≈7.6:1 on `arenaInk`) |
| `arenaTextFaint` | `#8C7660` | Tertiary text, inactive tabs (≈4.6:1 on `arenaInk` — large/label text only) |
| `arenaWinGreen` | — | **Not used.** Wins are gold, losses are dimmed crimson. No green, no blue anywhere in the Arena. |

Rules: gold is the reward colour, crimson is the action/conflict colour,
near-black is the room both live in. Nothing blue, nothing photoreal, no
gradients except the background ink gradient and metal shading on medals.

## 2. Type

Display face: **Noto Serif CJK Bold** (headings, the mark, medal/seal
characters, big numbers). UI face: **Noto Sans CJK** (Regular/Bold) for
everything else. English display lines are letterspaced uppercase Sans.

| Style | Size (design px / sp) | Use |
| --- | --- | --- |
| Display XL | 96 / 37 | 胜利 Victory word, ceremony moments |
| Display L | 72 / 27 | Mode-select door titles |
| H1 | 54 / 21 | Screen titles (serif) |
| H2 | 44 / 17 | Section heads, champion label |
| Title | 38–42 / 15 | Card titles, player names (Sans Bold) |
| Body | 32 / 12 | Card body copy |
| Label | 28 / 11 | Secondary labels, breakdown rows |
| Caption | 22–26 / 9–10 | English subtitles, tab EN labels, footnotes |
| Tab | 34 / 13 | Bottom tab ZH labels |

Minimum rendered size at 320×640: 11 px for captions — the small mockups are
rendered from a 640-wide layout and downscaled, and stay legible at that
floor.

## 3. Spacing & shape

- Grid: 8 design px base. Screen padding 48. Card gap 24–44. Card inner
  padding 28–36.
- Radii: cards 24–32, pills full (h/2), avatars circular, seal tiles 20.
- Borders: 2 design px `arenaLine`; emphasis borders 3 px `arenaGoldDeep`
  or `arenaGold` (your pinned row, pot card).
- Bottom tab bar: 120 design px high, ink bar, hairline top border, active
  tab gold + crimson dot above the label.
- Pot pill (header, every screen): coin icon + `remaining/120`, e.g.
  `102/120`. It always shows **remaining**, never earned, so the cap is
  readable at a glance.

## 4. Components & states

- **Primary button** — crimson fill, gold 3 px border, white ZH (Sans Bold
  38) over small EN caption. States: pressed = `arenaCrimsonDeep` fill;
  disabled = panel fill, faint text, line border (never hidden).
- **Ghost button** — transparent, `arenaGoldDeep` border, gold ZH. Used for
  Enter/secondary actions.
- **Player card** — avatar (circular portrait crop), name `player · fighter`,
  EN name + school line, medal + title line, streak at right
  (`连胜 N 天`). Big variant (lobby) 210 high; standard 168.
- **Power bar** — 30 high, rounded, dark track `#180A0C`; you = gold,
  opponent = crimson. Label left (28), value right (Sans Bold 32). Fill is
  `power/205` of track width, minimum visible stub 30.
- **Round dots** (lobby) — 88 circles: won = gold ring + 胜， open = crimson
  ring + 战 (pulses per motion spec), upcoming = faint ring + 锁 + start time.
- **Emote chips** — the preset set only: 加油 / 好看 / 佩服， pill outline
  gold-deep; tapped = crimson fill flash. No text input exists anywhere.
- **Seal tiles** (Rewards) — crimson tile + white serif character when
  earned; dark tile + dim character silhouette when not. 4 columns at
  both widths (tile ≈73 dp at 320 width, above the 40 dp touch floor).
- **Medals** — bronze (cloud), silver (crescent), gold (star), jade (plum),
  champion (flame). Motifs are pictorial only; tier is read from metal +
  motif together, never from colour alone.
- **Capped state** (global) — earning surfaces dim to 60%, the pot pill
  reads `0/120`, copy line `今日还剩 0 / 120`; watching, spending and
  playing are never blocked (GDD §9).
- **Offline state** (global) — a `演示数据 Demo data` badge under the
  header; every control stays tappable on seeded data.

## 5. Art usage

- `duel_stage.webp` (1080×1920) is the lobby/match/results backdrop, always
  darkened (×0.5–0.66) behind UI. It is the only full-screen Arena image.
- `versus_banner.webp` (1080×540) is a texture band, cropped to the card,
  never shown with its own frame. In the Match layout it is flipped so the
  gold/lightning side sits behind the Thunder-side player.
- Hall-of-fame frame is a true 9-slice set (corners 96×96, edges 24 thick,
  centre transparent) — `hof_frame_preview.png` is a preview only, not a
  runtime asset.
- **Text in art:** exactly two pieces carry characters, both fixed artwork
  rather than UI copy — `arena_mark.png` (the 九州擂台 logo lockup + 擂 seal)
  and `seal_stamp.png` (the 擂 seal). Every other asset is text-free, so all
  live copy stays in widgets and can be reworded without touching art.
- Runtime budget (GDD §10): the full delivered art set is 2,200,018 bytes
  (2.20 MB, 36 files including the preview). A device ships one density:
  the 1× runtime set is 1,565,861 bytes (1.57 MB) and the @2x runtime set
  is 1,899,667 bytes (1.90 MB) — both inside the ≤2 MB budget. Mockups
  are documentation, not runtime assets.

## 6. Fighter display names (Q1 proposals, used in the mockups)

惊雷 Thunder · 竹影 Viper · 寒霜 Frost · 烈焰 Blaze · 月华 Luna; schools
雷霆门 / 青竹门 / 寒霜门 / 烈焰门 / 月华门. If Instinct/owner amend the names,
only widget strings change — no art carries them.
