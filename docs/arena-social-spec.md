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
