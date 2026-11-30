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
Pending user pick: Arena duels, Battle journal, Constellation map.
