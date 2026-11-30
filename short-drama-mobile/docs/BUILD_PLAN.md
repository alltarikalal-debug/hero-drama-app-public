# Hero Drama build plan (prep)
Data files: assets/characters/cast.json, assets/config/{levels,accessories,arena}.json.
1. CastRepository reads cast.json at startup (replaces const list). New art drops in assets/characters/<id>/.
2. HeroLogoSafeZone widget + kLogoSafePadding = 2.5% screen width; audit all screens.
3. LevelService: XP from levels.json weights; breakdown on companion screen; PurchaseHook stub.
4. AccessoryService + store (coins), overlays via anchors; shown on character, banner, splash, Arena avatar.
5. Arena: abstract ArenaRepository, LocalArenaRepository (seeded), v3 UI.
6. Daily Audience, Living Companion, second splash, hardcoded audit.
Last: backend, real payment, Google/Apple/AdMob/push accounts.

## Approved additions (user, 2:50). Build after the core order.
F) Watch reactions: surprise at a cliffhanger, joy at episode end. Never over the player. Shown only in the end-of-episode panel, next-episode sheet and Home banner. Cliffhanger flag per episode is data-driven and dashboard-editable.
G) Share card: rank card with character, level, bond score, rank and country, rendered to an image and shared to WhatsApp, TikTok and the system share sheet. Obeys the logo safe zone. No episode content.
H) Arabic subtitles/dubbing support: subtitle track model (lang, url, label), Arabic default, language switch in player settings, styling (size, color, background). Catalog needs per-episode .vtt/.srt files and a tracks list per episode in the API. Dubbing = alternate audio track per episode (needs the files).
I) Mood recommendation: character suggests the next series by mood (data-driven mood to genre map in config). Shown on Home banner and end-of-episode panel only.
J) Fast and light playback: low-end profile (Redmi 10C), adaptive quality, preload next episode on wifi only, smaller image cache, webp assets, no heavy animation on low RAM. Measure with a low-end test mode.

## All ideas approved (user, 2:51). Order after core (A-E) and F-J.
Offline-capable, built in the app phase:
K) Battle Journal: after each episode the character writes a one-line ink-scroll entry from genre templates (config). One collectible scroll per series, shareable.
L) Constellation Map: one constellation per world, each completed series lights a star, a full map unlocks a permanent aura. One background per world plus code-drawn stars.
M) Trial of the Week: weekly goal, banner path, a code-drawn accessory for that week only.
N) Memory Scrapbook: daily page with the episode watched, a tagged favorite line, a sticker. Exports as a share card.
O) Arena Duels: weekly idle duels from existing states (angry vs angry, winner celebrates, loser cries, blink/talk taunts). Local seeded now.
Backend phase (server needed, built last with payment):
P) Watch-party rooms: room code, friends' characters side by side on pre-roll and end screens, shared bond meter. App UI built with a stubbed repository.
Rules held for all: free only, modest characters, logo safe zone, nothing over the player, same splash/logo/catalog in every world.

## Second idea batch approved (user, 2:54) and mode scope
Q) Country War: weekly competition between countries from Arena flags. Views add points to the user's country. Local seeded now, server later.
R) Daily Fortune Stick (qiuqian): one ink stick per day suggests a series. Extends the Daily Audience.
S) Predict the next episode: guess before opening, correct guess gives points. Cliffhanger as a game.
T) Living world: dawn, night, rain and season from device time and season. Character sleeps and wakes. Worlds only.
U) Sworn sibling: pick a friend's character, shared quests, grow together. Backend phase.

Mode scope (decision by main, user delegated it):
- BOTH Classic and worlds: Country War, Fortune Stick, Predict, mood recs (I), subtitles (H), light playback (J). No character needed, so they use neutral UI in Classic.
- Worlds only (character-bound): duels, journal, constellation, scrapbook, watch reactions, time-of-day character, sworn sibling, Trial of the Week accessory.
Classic stays the unchanged app plus the shared features above, nothing hidden.

## Delegated extras (user gave broad creative delegation, 2:55). Retention by delight and progress, no fake urgency.
V) Streak with mercy: a gentle daily streak where one missed day is forgiven (a "rest day" token earned by watching). No countdown pressure, no guilt copy. Both modes.
W) Resume where you left off: Home "Continue" row with the exact episode and the character or neutral line. Both modes.
X) Series passport: a stamp per finished series, collected by genre and country of origin. Both modes (neutral stamps), character remarks in worlds.
Y) Cozy mode: dims Home, softens animation, optional sleep timer that pauses after the episode ends and the character says goodnight (worlds). Both modes get the timer.
Z) Honest progress screen: one place showing level, bond, stars, stamps and streak, with exactly how each number is earned. No hidden formulas. Both modes.
AA) Kind limits: optional "watch time" reminder the user sets, shown as a calm banner outside the player. Both modes.
All free, offline-capable, built after the core order and F-O. Q-U as above.

## Audio (user, 2:57): music, sounds and effects in every world AND Classic
AB) AudioService (just_audio is already a dependency):
 - One looping music track per world plus a Classic theme track. Crossfade on world change.
 - Fades out when the player screen opens, fades back in on exit. Pauses on app background, resumes on foreground. Never plays during video.
 - SFX hooks: tap, tab switch, level-up, accessory equip, ceremony, daily check-in, Arena rank change.
 - Settings: music volume, SFX volume, mute toggles, saved locally. Default music low.
 - Low-end: decode on demand, one music player and a small SFX pool, compressed audio (ogg/m4a), no preloading of other worlds.
 - assets/audio/LICENSES.md lists every file with source URL, license and date checked. Only CC0 or equivalent. Unverified items are not shipped.
AB+) Dashboard-controlled music: AudioService.setRemoteTracks(map worldId -> URL, incl. classic). Remote URL overrides the bundled track, bundled is the fallback if the URL fails. Backend phase: per-world upload/select control in the dashboard and a config field per world, served with the app config.
