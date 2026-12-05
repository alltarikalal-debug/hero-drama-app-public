# Arena social design (build 6)

Safety rule: no free text from users anywhere. Only fixed emblems, preset Chinese emotes (e.g. 加油, 好看, 佩服), numbers and character art. No chat, so no report/block flow.

1. Like and follow
   - Like (点赞) a player card, follow (关注) a player. Friends (好友) = mutual follow. Counts only, no messages.
   - Friends tab in Arena: list with their character, rank, streak. Preset emote "cheer" can be sent once per day per friend (no text).
2. Challenge rounds (擂台赛)
   - Weekly rounds, 3 rounds per day. Power of a user's character = watch minutes + episodes finished + streak bonus, capped per day so it cannot be farmed.
   - Pick your character, watch X episodes to "power up" (+power), round ends, higher total power wins coins and a stamp.
   - Opponent is shown as a character vs character card, Chinese lines only.
3. Watch groups (茶馆 / clans)
   - Join or create from fixed emblem and Chinese name presets, max 30 members.
   - Pooled watch points feed a group goal bar (e.g. 500 episodes this week). Milestones unlock group coins and a banner frame. Weekly group board.
4. Extra ideas
   - Daily duo quest with a friend (both watch 1 episode, both get coins).
   - Season ladder with tiers (铜, 银, 金, 玉).
   - Group lantern: each episode watched lights a lantern for the group.
   - Comeback bonus after a quiet week (gentle, no fake urgency).
5. Backend (spec, parked server)
   - tables: follows, challenge_rounds, round_entries, groups, group_members, group_goals, emotes.
   - endpoints: POST/DELETE /arena/follow/:id, POST /arena/like/:id, GET /arena/friends, GET /arena/rounds, POST /arena/rounds/:id/join, GET/POST /arena/groups, POST /arena/groups/:id/join, GET /arena/groups/:id.
   - Client runs on offline demo data from assets/mock/arena_social.json until a server exists.

## Approved engagement ideas (all 10, user 6:05)
1 streak dips instead of zeroing; 2 peak hour x2 points with golden cloud; 3 surprise box after finishing a series; 4 character-picked recommendations; 5 weekly character quest (3 series of a new genre); 6 seal gallery, title every 5 seals; 7 hall of fame (names only, cosmetic rewards); 8 friend gifts (star, lantern, no text); 9 co-watch bonus for friends; 10 featured episode of the day from the dashboard.
Rules: daily caps on every point source, Chinese-only copy, no free text, offline demo data. Design taste: red and gold, ink, auspicious motifs, correct Simplified Chinese, festival touches.

## Second approved set (user 6:22, all 10)
1 preset-only danmaku (emoji + canned Chinese phrases) over video at timed moments; 2 watcher character reacting at dashboard-set seconds outside the video frame; 3 weekly themed seasons with seal and title; 4 spoiler-free recap by seals and emotions; 5 share card image (WeChat friendly, no login); 6 long-press character recommendation; 7 night reading mode (large calm subtitles, sleep reminder); 8 first-run taste quiz -> matching character/world; 9 daily fortune stick tied to a series; 10 moment gallery (images only).
Note: danmaku is an overlay on playing video. This is a newer explicit user request than the earlier "only sponsor + H watermark over the player" rule; it needs an on/off setting, default off until main confirms.

Decision (user via main, 6:24): danmaku ON by default, max 1-2 lines at once, user on/off setting. Standing player overlay rule is now: sponsor 3 s watermark, Hero H watermark and sparse danmaku only. Quiz = 5 character questions. Fortune stick = daily, tied to a series. Moment gallery = images only.
