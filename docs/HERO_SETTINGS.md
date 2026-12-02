# HERO 1.1 settings and keys

All of these live in one server setting, `hero_json`, edited in the admin dashboard under **Hero settings**.
The app reads it from `GET /config` (`hero` block) and uses the defaults below when the API is down or a value is missing.
Offline mode serves the same shape from `assets/mock/config.json`.

| Group | Key | Default |
|---|---|---|
| social | facebook, instagram | Tarik's Facebook page, instagram.com/heroapp2026 |
| login | wechat/qq/weibo/douyin/google `Enabled`, `<p>AppId` | all enabled, ids empty |
| unlock | freeEpisodes | 3 |
| unlock | sequential | true (episode n needs n-1) |
| unlock | ladder | 33:30, 66:45, 90:60, 100:45 (up to % of series : coins) |
| ads | fromEpisode, placement (mid / break), interstitialUnit, rewardedUnit, rewardedCoins, rewardedDailyAds (these two override the older Economy-tab values) | 3, mid, test units, 20, 5 |
| subscription | noAds, unlockAll, hdQuality, bonusCoinsMultiplier | all true |
| search | defaultSort, enabledSorts, suggestionsEnabled, maxSuggestions | relevance; all four sorts; on; 6 |
| network | offlineTitle, offlineBody, slowTitle, slowBody, serverTitle, serverBody, retryLabel, slowSeconds | "No internet connection" / "Slow connection" / "We could not load this" with matching sentences, Retry, 8 |
| paywall | offerEndsAt (ISO-8601 real deadline), socialProof (shown text) | both empty: no countdown and no social-proof badge on the paywall |
| snake | enabled, pointsPerCoin, dailyCapCoins, resetHour | true, 15, 120, 0 — one shared pot for every game: Snake, Match-3 and Arena. 1 coin per `pointsPerCoin` points, at most `dailyCapCoins` coins a day across all of them, resetting at `resetHour` device-local. The section keeps the name `snake` for backward compatibility; the app reads it through `HeroConfig.gamePointsPerCoin` / `gameDailyCapCoins` / `gameResetHour`, and the server reads the same block in `/games/*/score`. Any new coin source in the Arena must go through the same counter, not its own. |
| share | baseUrl, text | https://www.herodramaapp.com |
| push | appId, newEpisode, streakReminder, coinsReady | empty, true, true, true |
| worlds | classicOnTop | true |

Legal page company details are in **Legal & Store** (defaults are the Guangzhou company details).

## Keys still needed from the owner
- WeChat, QQ, Weibo, Douyin: app id (dashboard) and secret (server env `OAUTH_<WECHAT|QQ|WEIBO|DOUYIN>_SECRET`, optional `OAUTH_<P>_APP_ID`, optional `PUBLIC_API_BASE`). Redirect URI to register: `<API>/api/v1/auth/oauth/<provider>/callback`. Written to spec, not tested against the real providers.
- Google sign-in / Firebase: SHA-1 of the signing key in the Firebase console, `google-services.json`.
- AdMob: app id (`android/app/src/main/res/values/strings.xml`, `admob_app_id`), interstitial unit and rewarded unit (dashboard).
- OneSignal: app id (dashboard `push.appId` or app config) and the FCM key in the OneSignal dashboard. Pushes are sent from OneSignal; devices are tagged `push_new_episode`, `push_streak`, `push_coins_ready`.
- Firebase Analytics / Crashlytics: `google-services.json`. Events: episode_start, episode_complete, unlock_attempt, unlock_success, ad_shown, ad_completed, subscription_screen_seen, purchase.

## Character videos
Drop `assets/characters/<id>/<pose>.mp4` (or .webm/.mov) next to the images. The app plays it looped and muted; without a video it uses the PNG as before. Video does not carry transparency on the phone player, so it plays on its own background.

## Offline mode and queue
One switch: an empty `API_BASE_URL` means offline mode (everything answered on the device from `assets/mock` and `lib/services/api/mock_api.dart`). With a server set, any request that cannot reach it is answered the same way. Game scores, shares and watch progress done while unreachable are also queued (`lib/services/api/offline_queue.dart`, kept on the device, max 200) and sent again in order when the server next answers. Coin spending, unlocks, purchases and sign-in are never queued.
Arena standings go through `GET /arena/standing`; the server does not have this route yet, so the offline layer answers it (60 seeded players, server response shape). The Arena plan itself is not implemented.
