# 九州擂台 / Nine Provinces Arena — Mockups (Phase 2)

Seven screens, each at **1080×1920** and **320×640**, plus one state sheet
per screen (1080×1920) annotating **empty / in progress / won / lost /
capped / offline**. The mockup PNGs live in the Drive folder linked from
`manifest.json` (they are documentation, not runtime assets); the art set
ships in this repo under `game-art/arena/` as base64.

Conventions: every screen carries the header pot pill (`remaining/120`),
the four Arena tabs （大厅 / 对战 / 排行 / 奖励）, and bilingual copy. Player
names in lists （青岚， 夜阑， 白泽， 流萤， 玄戈， 素心） are seeded demo players,
matching the offline demo-data design (GDD §10); fighter display names are
the Q1 proposals. Every number obeys the real rules — power ≤205/day,
15 points = 1 coin, ≤120 coins/day, 3 rounds/day, group goal 500/week.

## 1. Lobby — `lobby_*`
Primary state: **in progress** (round 2 of 3 open).
Stage backdrop under the gold mark; your player card (big variant);
today's three round dots (won / open / locked at 20:00); featured match
spectate card （烈焰 vs 寒霜， power 164:158); duo-quest card (1/2 done);
teahouse lantern strip (7 of 12 lanterns lit toward 312/500 episodes);
fortune stick + featured episode door （《月华剑影》第 12 集）.
States sheet: empty (no round today — doors stay live), won/lost dots,
capped (pot pill 0/120, earning dimmed), offline (demo badge).

## 2. Mode select — `mode_select_*`
Three doors: 擂台赛 Challenge Rounds (seal art), 天梯 Season Ladder (gold
medal), 茶馆 Watch Groups (teapot emblem). The top strip states the
owner's rule in-product: 经典世界仍是主世界 — the Arena is optional, Classic
stays the main world. States sheet adapts won/lost to the challenge door
(round stamp / rematch offer).

## 3. Match — `match_*`
Primary state: **in progress**, round 2, 12:40 left.
Versus banner band (flipped so gold/lightning backs the Thunder side,
crimson/flame the Blaze side), portraits + centre seal, live power bars
(128 vs 96 of the 205 ceiling), both fighters on the stage — your
`guide` state is the one animated character, the opponent holds an
`idle` still (GDD §10) — preset emote strip （加油 / 好看 / 佩服 + cheer
icon), and the crimson door out: 去看剧蓄力 Watch to power up.
States sheet: empty (waiting for a challenger), won/lost (celebrate/sad
beats per the motion spec), capped (seals only), offline (seeded
snapshot opponent).

## 4. Results — `results_*`
Primary state: **won**. Winner ceremony per the motion spec: `celebrate`
frame on the stage, stamp dropped at 12°, 胜利 display word, power
breakdown (watch minutes 68 → +68; episodes finished 3 → +30; streak
bonus 6 days → +30; total 128), then the money line in points first:
得分 45 分 → +3 金币 · 今日还剩 102/120. Actions: 明日再战 Rematch (primary),
送礼物·加油 Gift · Cheer (ghost). A social proof line closes the screen
(opponent followed you back — mutual follow = friends, GDD §5).
States sheet: lost variant leads with rematch + cheer, capped shows
`+0 · 0 left today of 120` with seals still granted.

## 5. Ranks — `ranks_*`
Tabs 本周 Weekly / 总榜 Overall / 角色 Character. Your row pinned on top
(rank 7, gold border, 128 likes), then the weekly top 6 with medals and
like counts. Bottom strip previews the Character tab: school standings
（雷霆门 412 · 月华门 388 · 烈焰门 356 · 寒霜门 301 · 青竹门 274) — placement per
Q4's GDD choice. States sheet: empty = season not started (last season's
top 3 shown), dropped = dip shown, streaks never zeroed.

## 6. Rewards — `rewards_*`
The shared pot first: 今日已得 18 金币 · 还剩 102/120, the rule line
(15 分 = 1 金币 · 与贪吃蛇、消消乐共享同一金币池 / one pot shared with Snake
& Match-3), and the day bar at 18/120. Seal gallery 6/12 earned (crimson)
vs silhouettes; current title on the badge plaque （初露锋芒） with the
every-5-seals rule; inbox rows for the surprise box and friend gifts
(lanterns ×2). States sheet: first-seal empty state, box opened, capped
pot bar full.

## 7. Hall of fame — `hall_of_fame_*`
The 9-slice gold frame assembled at screen size around this week's
names: champion centre （夜阑 · 月华， 14 wins, Jade tier, champion medal),
ranks 2–5 below, and the honesty footer — 每周重置 · 仅展示名字与荣誉
(weekly reset, names and honours only). Your best week line sits under
the frame. States sheet: first-week empty frame, placed / not placed.

## Small-size notes (320×640)
The small renders are produced from a 640-wide layout pass, not by
shrinking the 1080 files: type floors at 11 px, the duo/teahouse pair
keeps its two columns (both are short cards), rank rows drop the school
line before they drop medals, and the seal grid stays at 4 columns
(≈73 dp tiles at 320 width, above the 40 dp touch floor).

**Local copies (added by Instinct, 2026-12-02 23:15).** The seven screens and
their state sheets now live in this folder as PNGs, pulled from the Drive
folder the manifest links: `<screen>_1080x1920.png`, `<screen>_320x640.png`
and `<screen>_states.png` for lobby, mode_select, match, results, ranks,
rewards and hall_of_fame. They are committed so the build can be checked
against them without Drive access. The Drive copies stay the source of truth
if the two ever disagree.
