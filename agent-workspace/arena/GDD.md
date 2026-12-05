# 九州擂台 / Nine Provinces Arena — Game Design Document

**Status:** Phase 1 design, posted for Instinct's review (2026-12-02). No mockups
were made before this document; Phase 2 (mockups, design sheet, art) follows it.
**Owner's framing (2026-12-02 22:30):** the Arena is the place that brings
together **all the characters and all the users**. It is a big story. It must be
done very well, deeply interconnected, and very fun. This document is written to
that bar.

Sources this design is built on (all read, none invented):
`requests/arena-plan-2026-12-02.md` (build-6 social design + the owner's rules +
both approved idea sets), `requests/arena-design-2026-12-02.md`,
`requests/games-art-2026-12-02.md`, `CONTENT-SPEC.md`,
`plans/ui-polish-plan.md`, `characters/README.md` + `manifest.csv` (the cast),
`ideas.md`.

---

## 1. The pitch

**九州擂台 is where your companion stops being a decoration and becomes your
fighter, and where watching dramas becomes a sport the whole audience plays
together.**

Every user already has a companion character who greets them, celebrates with
them and sits sad over an empty shelf. The Arena gives that relationship stakes:
the episodes you watch today become your fighter's power tonight; your fighter
faces the fighters of other watchers; your watch group （茶馆） fills its lantern
wall together; your seals and titles follow you onto your profile for everyone
to see. Nothing in the Arena is a separate mini-game bolted onto the app — every
input is something the user already does (watch, play Snake, play Match-3,
return tomorrow), and every reward flows back into the app (coins for episodes,
cosmetics for the companion, titles on the profile).

### Design pillars

1. **Watching is training.** The only way to get stronger is to watch. No
   grinding a separate game, no pay-to-win, no farmable loop.
2. **Your character, your flag.** One main character per user. Their school,
   their seals, their states — the character is the user's public identity
   everywhere in the Arena. No user photos, no free text, ever.
3. **Everyone is here.** Friends, groups, factions, the ladder, the hall of
   fame — every screen shows other real people (or, until the server exists,
   the seeded cast of 60) doing the same thing at the same time.
4. **Small numbers, real stakes.** The whole economy runs on two numbers the
   owner set: **1 coin per 15 points, 120 coins per day**, one pot shared with
   Snake and Match-3. Scarcity is what makes a win feel like a win.
5. **Classic is untouched.** The Arena is optional, off until the owner turns
   it on, and never blocks the main path. It is a door off the main hall, not
   a toll gate on it.

### The fun, named

- **Mastery** — learning which character fits your watching habits, timing
  your rounds, spending your daily power where it counts.
- **Rivalry** — named opponents, rematches, a ladder with faces on it, a
  friend whose streak you are chasing.
- **Collection** — seals, titles every 5 seals, medal tiers, hall-of-fame
  frames, character states and bust variants as season rewards.
- **Spectacle** — the match screen is a little ceremony: two characters bow
  (greeting), clash (guide/talk beats), and one celebrates while the other
  bows their head (sad). The cast's existing clips *are* the match animation.
- **Belonging** — your 茶馆's lantern wall filling up episode by episode, your
  school's weekly standing, a friend's cheer landing on your card.

---

## 2. The cast — five fighters, five schools

The Arena's cast is the companion cast, unchanged: **thunder, viper, frost,
blaze, luna** — 10 states each, already in the app. In the Arena each fighter
is also a **school （门派）**: picking a main character enrols you in their
school, and school standings are the faction layer (see §6).

| Fighter (slug) | Proposed display name* | Temperament | Arena role | Affinity (watch bonus genre) |
| --- | --- | --- | --- | --- |
| thunder | 惊雷 Jīngléi, the Thunder Monk | steady, honourable | **Anchor** — streak bonus counts double-weight in his power | 武侠 / action |
| viper | 竹影 Zhúyǐng, the Bamboo Shadow | fast, precise | **Duelist** — duo-quest and co-watch bonuses count double-weight | 都市 / modern |
| frost | 寒霜 Hánshuāng, the Frost Assassin | cold, patient | **Strategist** — episodes *finished* count double-weight | 悬疑 / suspense |
| blaze | 烈焰 Lièyàn, the Fire Brawler | loud, all-in | **Berserker** — peak-hour minutes count double-weight | 热血 / fantasy |
| luna | 月华 Yuèhuá, the Moon Princess | graceful, social | **Diplomat** — group （茶馆） pooled points count double-weight | 古装 / costume romance |

\* The pack ships slugs only; these display names are **proposals** — see open
question Q1. Affinity weights are design defaults, dashboard-tunable, and all
bonuses stay inside the same daily caps — an affinity makes your *kind* of
watching count more, it never raises the ceiling. Affinity genres map to the
catalogue's genre tags (`CONTENT-SPEC.md` §2 `genreId`/`tags`), which is what
makes character-picked recommendations (approved idea 4) and the weekly
character quest (approved idea 5) possible.

### How your companion enters the Arena

- **First run:** the 5-question taste quiz (approved set 2, decision 6:24)
  matches the user to a character and a world. In the Arena the same quiz
  result is the suggested main character — changeable once for free, then once
  per season. The quiz *is* the Arena's front door for new users.
- **The player card** is the unit of identity: character portrait, display
  name (from the app profile, not free text inside the Arena), school emblem,
  ladder tier medal, current title, streak flame, seal count. Every social
  surface — friends list, group roster, ladder row, hall of fame — is a
  player card at a different size.
- **Character progression (bond):** your fighter gains **bond** from rounds
  played, quests done together and days returned. Bond levels unlock *Arena
  cosmetics for that character only*: the bust variant set for banners
  (`ideas.md`), an Arena-only celebrate variant, a school-coloured stage
  backdrop tint. Bond never buys power — power is watching, only watching.
- **States are the social vocabulary.** The 10 states are how characters
  speak in the Arena: greeting = entering a match, celebrate = won, sad =
  lost / empty shelf, guide = "watch this" recommendation, talk = the preset
  emote strip's animated half. No state needs new art for v1.

---

## 3. Power — the one resource

Power is what you bring to a match. It is earned **only** by watching, it is
computed from data the app already tracks, and it resets daily so a quiet
Tuesday never buries a new user.

**Daily power (design defaults — dashboard-tunable, all capped):**

| Source | Rate | Daily cap |
| --- | --- | --- |
| Watch minutes | 1 power / minute | 120 |
| Episodes finished | 10 power / episode | 5 episodes (50) |
| Streak bonus | +5 / day of current streak | +35 (streaks dip, never zero — approved idea 1) |
| Affinity bonus | your school's source counts ×2 weight | inside the caps above |

Ceiling ≈ **205 power/day**. A light watcher (20 min + 1 episode) holds ~35 —
enough to enter, never enough to sweep. **Peak hour** (approved idea 2): a
dashboard-set golden hour doubles *points* (not power, not coins) with the
golden cloud overhead; the coin cap still binds.

Power is spent by entering rounds (see §4). Unspent power expires at the
daily reset (dashboard-set hour, the same reset as the coin pot) — "use
tonight's watching tonight" is the daily heartbeat of the whole design.

---

## 4. Modes

### 4.1 Challenge rounds — 擂台赛 (the core mode)

From the plan, unchanged in shape: **weekly rounds, 3 rounds per day.**

1. A round opens (three fixed windows a day, dashboard-set). The match screen
   shows your fighter vs an opponent's fighter — a player card with a face,
   a school, a tier.
2. During the round you watch to power up. Your power bar fills live from
   §3; the opponent's bar fills from *their* snapshot (asynchronous — §6).
3. Round closes. Higher power wins. **Win:** a round stamp （胜印）, points,
   and your fighter celebrates on the results screen while the opponent's
   bows. **Loss:** a smaller participation point grant, your fighter's sad
   state, and a **rematch** button that queues the same opponent tomorrow —
   rivalry is a feature, not an accident.
4. Points convert at the owner's rate — **15 points = 1 coin** — into the
   shared daily pot (§7).

Design defaults (tunable): entering is free; a win grants 45 points
(3 coins), a loss 15 points (1 coin). Three wins ≈ 9 of the day's 120 coins —
the Arena is a strong earner but can never drain the pot alone.

### 4.2 Character ladder — 天梯 (the season mode)

- Season ladder with tiers **铜 Bronze · 银 Silver · 金 Gold · 玉 Jade**
  (plan-approved). The five rank medals map to the four tiers plus a
  **season champion medal** for the #1 player at season close (Q2).
- Ladder standing comes from round wins across the season, weighted by
  opponent tier — beating a Gold is worth more than beating a Bronze.
- **Weekly themed seasons** (approved set 2, idea 3): each week has a theme
  (a genre, a character, a festival), its own seal and its own title. The
  season's seal is the one in the gallery that week; the theme sets the
  featured episode of the day and the weekly character quest.
- The ladder is where mastery lives: tiers are visible on every player card,
  so a stranger's medal tells you their story before the match starts.

### 4.3 Watch groups — 茶馆 (the belonging mode)

From the plan: join or create a group from **fixed emblems and preset
Chinese names only**, **max 30 members**.

- **Pooled watch points** feed a **group goal bar — 500 episodes this week**
  (plan's number). Every episode any member finishes also **lights a lantern**
  on the group's lantern wall (approved idea: group lantern). The wall is
  the group's home screen and its spectacle: 30 people can see tonight's
  episodes hanging as lit lanterns.
- Milestones on the goal bar unlock **group coins** (paid into the same
  shared pot rules per member) and a **banner frame** the group wears on the
  weekly group board.
- **Weekly group board:** groups ranked by pooled episodes; the top group's
  frame and emblem show in the Arena lobby for a week.
- Groups are the retention engine: a user may go quiet on their own ladder,
  but the lantern wall makes their absence *visible and missed* — gently
  (comeback bonus, §5, no fake urgency, no messages — there is no chat).

### 4.4 Duo quest & co-watch (the friend mode)

- **Daily duo quest** (plan): you and one friend each watch 1 episode today;
  both earn coins (inside the pot). Shown as a two-portrait card on the
  lobby — the smallest possible social contract, renewed daily.
- **Co-watch bonus** (approved idea 9): friends watching the *same series*
  on the same day earn a small joint bonus; the match screen's guide state
  points at what your friends are watching (character-picked
  recommendations, approved idea 4).
- **Friend gifts** (approved idea 8): send a **star** or a **lantern** to a
  friend — an image, a number, no text. Gifts land on the friend's player
  card and in their rewards inbox.
- **Cheer** (plan): one preset emote （加油） per friend per day.

### 4.5 Lobby hooks (not modes — doors)

- **Fortune stick** (approved set 2, idea 9): one draw a day, tied to a
  series — the stick names tonight's watch. Lives on the lobby.
- **Featured episode of the day** (approved idea 10): dashboard-picked,
  shown on the lobby with the dashboard's character presenting it (guide
  state).
- **Surprise box** (approved idea 3): finishing a series anywhere in the
  app can drop a surprise box; it opens in Rewards — coins or a cosmetic,
  inside the caps.

---

## 5. All users together — the social layer

**No free text anywhere. No chat. No report/block flow needed, because there
is nothing to report.** Social interaction is exactly four verbs, all from
the plan:

- **Like （点赞）** a player card — a count, nothing else.
- **Follow （关注）** a player — **friends （好友） = mutual follow.**
- **Cheer / emote** — the preset strip only: 加油 · 好看 · 佩服 (plan's set),
  plus the character-state reactions. One cheer per friend per day.
- **Gift** — star or lantern, from the friend card or the results screen.

### Matchmaking shape (honest about the parked backend)

The backend is a parked spec (`arena-plan` §5: follows, challenge_rounds,
round_entries, groups, group_members, group_goals, emotes) and the client
runs on **offline demo data** (`assets/mock/arena_social.json`, 60 seeded
players) until a server exists. The design therefore is **asynchronous by
construction**:

- Opponents are **snapshots**: a real player's card + the power curve they
  recorded in that round window (seeded cast until the server lands).
  You are never waiting for a live opponent; a round is always fillable.
- Matchmaking bands by ladder tier ±1 and by yesterday's power band, so a
  35-power light watcher meets other light watchers, not the 205 ceiling.
- **Spectating** is watching a featured match *resolve*: the lobby's
  featured-match card plays the two fighters' state sequence (greeting →
  guide → celebrate/sad) over the final power bars. Spectacle with zero
  video cost, using clips already in the app.
- When the server lands, nothing in this design changes shape — snapshots
  become live rows in `round_entries`, the seeded cast retires.

### Rankings

Three tabs, as the app already has (plan): **weekly · overall · character**.
The character tab carries the **school standings** — the five schools'
weekly pooled power, so the faction layer is a standings table, not a war
map. Hall of fame (§8) sits one tap deeper.

### Comeback

After a quiet week, a **comeback bonus** (plan): the returning player's
first round of the day grants double points (inside the pot), framed by
their character's greeting state — a welcome, never a guilt trip. Streaks
dip instead of zeroing (approved idea 1) for the same reason.

---

## 6. Interconnection — the map the owner asked for

The Arena is not a silo. Every arrow below already exists in the app or in
an approved plan:

```
        ┌──────────────────── WATCHING (the app's core) ───────────────────┐
        │ episodes finished · watch minutes · streak · series completed     │
        └──────┬──────────────┬──────────────┬──────────────┬────────────────┘
               ▼              ▼              ▼              ▼
           POWER (§3)    GROUP LANTERNS   DUO QUEST    SURPRISE BOX
               │         + goal bar        │              │
               ▼              │            ▼              ▼
        CHALLENGE ROUNDS      │      both earn coins   REWARDS inbox
               │              ▼            │              │
               ▼         group coins       │         coins / cosmetics
        points ───────────────┴────────────┴──────────────┘
               ▼
   ═══ SHARED COIN POT: 15 points = 1 coin, 120/day ═══
        ▲                    ▲                     ▲
   Snake points        Match-3 points        Arena points
               │
               ▼
   COINS SPEND: episode unlocks (coinCost, CONTENT-SPEC §3) — the sink
               │
   SEALS ──► TITLES (every 5 seals) ──► Profile showcase, player-card flair
   WINS ──► LADDER TIERS ──► medals on every card, hall of fame (weekly)
   BOND ──► companion cosmetics (bust set, Arena celebrate variant, tints)
```

**Surfaces (never hijacking Classic):**

- **World picker:** Classic stays the one large card on top (owner's rule).
  The Arena, when the owner enables it, is one card in the companion-world
  row — same weight as the other worlds, no bigger.
- **Home (Discover):** no Arena banner by default. The featured episode of
  the day and the fortune stick live *inside* the lobby; Home gets at most
  the existing character banner behaviour (greeting/celebrate) it already
  has from the polish plan.
- **Rewards:** the Arena's coins/seals/titles live in the Rewards screen's
  Arena section — the rewards screen mockup (§Phase 2) shows the shared pot
  line ("Y left today of 120") counting Snake, Match-3 and Arena together.
- **Profile:** tier medal, current title, seal count and hall-of-fame
  frames are profile furniture — the Arena's collection is *shown off*
  where the user already curates their identity.
- **Player overlay (adjacent, not Arena screens):** preset-only danmaku
  (approved set 2, decision 6:24 — ON by default, max 1–2 lines, user
  on/off setting) and the watcher character reacting at dashboard-set
  seconds outside the video frame. The Arena's emote strip and the
  danmaku phrase set are **one shared preset vocabulary** — learn it once,
  use it everywhere.

---

## 7. Economy guardrails

- One pot: Snake + Match-3 + Arena points → coins at **1 coin / 15
  points**, **120 coins/day total**, reset at the dashboard-set hour
  (`hero.snake.pointsPerCoin`, `hero.snake.dailyCapCoins` — the existing
  settings own the Arena too; no new knobs without a dashboard home).
- Every point source is daily-capped (§3, §4). There is no uncapped faucet.
- The only coin sink in v1 is the one that already exists: episode
  unlocks. Cosmetics are *earned* (seals, bond, hall of fame), never
  bought — the app is 100% free and the Arena adds no currency, no shop,
  no ads.
- Results always show the pot honestly: **"+X coins · Y left today of
  120"** — the same line on the Snake, Match-3 and Arena results screens.

---

## 8. Collection — seals, titles, hall of fame

- **Seals （印章）:** earned from round wins, weekly quests, group
  milestones, season themes. The **seal gallery** (Rewards) is the
  collection book — spoiler-free recap by seals and emotions (approved
  set 2, idea 4) doubles as the user's watching diary.
- **Titles:** a new title every **5 seals** (plan). Titles show on the
  player card and profile. Title text is preset Chinese + English, set by
  the season theme — never user-typed.
- **Hall of fame** (approved idea 7): weekly, **names only, cosmetic
  rewards** — the week's top players by tier, framed in the hall-of-fame
  frame (Phase 2 art), resetting weekly. The frame is the reward; there
  is no prize pool.
- **Moment gallery** (approved set 2, idea 10): images only — the user's
  own match results cards and seal moments, saveable as the **share card
  image** (approved set 2, idea 5: WeChat-friendly, no login) — the
  Arena's only outbound door, and it carries no text the user wrote.

---

## 9. Screen inventory (Phase 2 mockups, in the plan's order)

1. **Lobby** — 九州擂台 mark, your fighter + player card, today's round
   status (3 rounds), duo-quest card, fortune stick, featured episode,
   featured match (spectate), group lantern strip, friends' cheers.
2. **Mode select** — three doors: 擂台赛 challenge rounds, 天梯 ladder,
   茶馆 watch groups. Classic is *not* here — this is inside the Arena.
3. **Match** — versus banner, two fighters (one animated at a time), live
   power bars, round timer, preset-emote strip, "watch to power up" door
   straight into the featured episode.
4. **Results** — winner ceremony (celebrate/sad), power breakdown (watch
   minutes · episodes finished · streak bonus), stamps, "+X coins · Y
   left today of 120", rematch + gift + cheer actions.
5. **Ranks** — weekly / overall / character tabs; school standings on the
   character tab; your row pinned.
6. **Rewards** — shared pot line, seal gallery, titles, surprise-box
   inbox, friend gifts inbox.
7. **Hall of fame** — weekly framed names, season champion, your best
   week.

Every screen ships at **1080×1920 and 320×640**, annotated with its states:
**empty** (no round today / no group / no seals yet), **in progress**,
**won**, **lost**, **capped** (daily coins used up — the pot line reads 0
left and earning surfaces dim, spending/watching never blocked),
**offline** (demo data, seeded cast, everything still tappable).

---

## 10. Low-end & offline budget (Redmi 10C class)

- **One animated character at a time** (polish plan rule) — the match
  screen animates the fighter whose beat it is; the other holds a still.
- State clips stay inside the existing ~160 KB budget; the Arena adds
  **no new video**. Spectating is state sequences, not recordings.
- Stage art: one 1080×1920 background, WebP/JPEG, target ≤ 500 KB; all
  other Arena art is small sprites (medals, emblems, frames) — total
  Arena art budget ≤ 2 MB.
- Reduce-motion: static first frames everywhere. Off-screen: paused.
- **Offline is a first-class state**, not an error: demo data
  (`arena_social.json`, 60 seeded players) drives every screen; the
  offline annotation is a badge, not a blocker.
- Everything buildable with Flutter widgets + images; no shaders.

---

## 11. What the backend owes this design (parked spec, unchanged)

Tables and endpoints exactly as specced in `arena-plan` §5 (follows,
challenge_rounds, round_entries, groups, group_members, group_goals,
emotes; `/arena/*` routes). This GDD adds no new endpoint; it asks the
server, when it exists, for three computations from data it already
tracks: daily power (§3), round snapshots (§5), and pooled group
episodes (§4.3). Until then: demo data, honestly labelled in the UI
design (offline state).

---

## 12. Open questions — decisions this GDD cannot make alone

For Instinct's review and the owner's call, in order of how much they
block Phase 2/3:

- **Q1 — Fighter display names.** The pack ships slugs (thunder, viper,
  frost, blaze, luna). §2 proposes 惊雷 / 竹影 / 寒霜 / 烈焰 / 月华.
  Approve, amend, or supply official names? (Mockups need *a* name on
  player cards; Phase 2 uses the proposals, marked as such.)
- **Q2 — The fifth medal.** Ladder tiers are four （铜/银/金/玉）; the art
  brief asks for five rank medals. Proposal: the fifth is the **season
  champion medal**. Alternative: add a fifth tier （帝） above 玉.
- **Q3 — Opponents in v1.** Confirm v1 is seeded/async snapshots only
  (parked backend) and no surface may imply live PvP.
- **Q4 — School standings placement.** Character tab of Ranks (this
  GDD's choice) or a lobby strip? Both are cheap; pick one for v1.
- **Q5 — Power numbers.** §3/§4 rates and caps are design defaults.
  Confirm they live as dashboard settings next to the existing coin
  settings, and that watch-minute/episode data is available to compute
  them client-side in demo mode.
- **Q6 — Season shape.** Weekly themes inside a season ladder: how long
  is a season (proposal: 4 weeks = 4 themed weeks), and which weekday
  resets?
- **Q7 — Groups.** One group per user, or several? Creation free with
  preset names only (proposal: free, one membership in v1)?
- **Q8 — Danmaku vocabulary.** The Arena emote strip and the player's
  preset danmaku share one phrase set (this GDD's choice) — confirm the
  set's final wording （加油 / 好看 / 佩服 + state reactions).
- **Q9 — Coin sinks.** V1 keeps episode unlocks as the only sink and
  cosmetics earn-only. Confirm no Arena shop is wanted later, so the
  design never reserves space for one.
- **Q10 — Peak hour.** Dashboard-set window (proposal) vs fixed
  20:00–21:00 Cairo/Beijing prime — who sets it, and does the golden
  cloud show outside the Arena (polish plan already layers weather on
  browse screens)?
- **Q11 — Taste quiz placement.** Arena first-run only, or also the
  app onboarding (approved set 2 has it as first-run taste quiz →
  character/world)? One quiz, two doors — confirm.
- **Q12 — Player-card name.** Cards show the app profile name. Confirm
  no Arena-specific rename (which would be free text by another door).

---

*Phase 2 (mockups at both sizes with state annotations, design sheet,
motion spec, Arena art) is produced against this document. Anything in
Phase 2 that Instinct's review of this GDD contradicts gets redone
against the review, not defended.*
