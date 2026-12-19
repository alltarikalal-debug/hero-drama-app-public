# Server contract: what the app needs from a server

Status: written 2026-12-05, section 1 corrected 2026-12-19, from the app's own models and from live responses of
`backend/` running on a fresh database (1000 seeded series plus one series with
three playable episodes). This is the contract a server has to satisfy for the
app to read its catalogue from it. It is not a deployment plan, it does not
choose a host, and it says nothing about `server/` (Cloudflare Workers), which
is LEGACY and is not the contract.

Sources are cited as `file:line` so a claim can be checked without re-deriving
it. "App reads" means a field a model actually parses, not a field the server
happens to return.

---

## 1. How the app decides to talk to a server

| Fact | Where |
| --- | --- |
| Requests go to `<base>/api/v1` | `lib/services/api/api_client.dart:22-26` |
| An empty base becomes `http://offline.invalid/api/v1`, which never leaves the device | `api_client.dart:22-26` |
| The base comes from the build: `--dart-define=API_BASE_URL` | `lib/services/firebase/remote_config_service.dart:153-154` |
| Firebase Remote Config is read only when the build sets `--dart-define=USE_REMOTE_API_URL=true` | `remote_config_service.dart:141-151` |
| The APK workflow passes `API_BASE_URL` from a workflow input and never sets `USE_REMOTE_API_URL` | `.github/workflows/apk.yml:50` |
| A build must name a server: no `API_BASE_URL` fails the build unless `OFFLINE_BUNDLE=true` is passed out loud | `android/app/build.gradle:126-137`; `aab.yml:77-84` and `:177-184` refuse an empty `api_url` and grep `libapp.so` for the host |
| In an offline bundle (no base, `OFFLINE_BUNDLE=true`), every request is answered from the bundled data | `lib/services/api/mock_api.dart:934` (`MockApi.respond`) |
| A build with neither a base nor the offline flag answers `503 NO_API_BASE_URL` rather than bundled data | `mock_api.dart:2100-2114` |
| With a base, a 404/405/5xx or non-JSON response, a connection error or a timeout is surfaced as an error, never answered from the bundled data (auth paths are never answered from it either) | `mock_api.dart:2118-2194` (`FallbackAdapter`: `looksLikeApi` at :2208, rethrow at :2192-2194) |

Two consequences that matter:

1. **Pointing the app at a server is a rebuild today**, not a settings change:
   one workflow input (`api_url`). To make the later switch a configuration
   change with no rebuild, this build has to be produced with
   `--dart-define=USE_REMOTE_API_URL=true` and `api_base_url` published in
   Firebase Remote Config. Nothing else needs to change in the app.
2. **A wrong or broken server shows an error.** This is the opposite of what
   this section said when it was written: until 2026-12-17 a failed request was
   answered from the bundled library, so a server answering 500, or a parked
   domain answering HTML, looked exactly like a working offline app. The owner
   called that deception, and `5976fc43` closed it. Bundled data now answers
   only where the build says out loud that it is an offline bundle; a build that
   names a server surfaces that server's failure, and
   `short-drama-mobile/test/fallback_405_test.dart:79` is the case that holds it
   there.

## 2. Transport

Sent on every request (`api_client.dart:133-152`):

```
Authorization: Bearer <access token>      (when signed in)
X-Platform: <android|iOS|web|...>
X-Locale: <device language code>
X-App-Version: <package version>
X-Device-Id: <stable device id>
Content-Type: application/json
Accept: application/json
```

Responses (`backend/src/routes.js:44-50`, `api_client.dart:161-177`):

- Success: `{"data": ...}`. The app unwraps `data` and ignores anything else.
- Failure: `{"error": {"code": "...", "message": "..."}}`. The app surfaces the
  message; `code` drives behaviour for `UNAUTHORIZED`, `VIP_REQUIRED`,
  `EPISODE_LOCKED`, `MAINTENANCE` (503).
- Every response must carry `X-Server-Time-Ms` (`routes.js:48`). The app anchors
  its clock to it (`api_client.dart:157-161`), so daily caps, streaks and reward
  days roll on server time rather than the device clock. A server that omits it
  lets a user move their device clock to farm coins.
- On 401 the app calls `POST /auth/refresh` with `{refreshToken}` and expects
  `{"data": {"tokens": {"accessToken", "refreshToken"}, "user": {"id", ...}}}`,
  then retries the original request once (`api_client.dart:196-230`).
- CORS must allow the headers above (`routes.js:48`) for the web build.

Endpoints that work without a token (`routes.js:942`): `/categories`,
`/discover`, `/for-you`, `/search`, `/time`, `/home`, `/shorts`, `/sponsors`,
`/legal`, `/image-ads`, `/genres/:id/series`, `/series/:id`,
`/series/:id/episodes`. Everything else needs a Bearer token.

## 3. The catalogue visibility rule (the one that decides whether the app looks empty)

A series is visible to the app only when at least one of its episodes carries a
hosted `videoUrl`, or a dub row with one (`routes.js:343-344`, `PLAYABLE_SQL`).
Every catalogue surface filters on it: `/home`, `/discover`, `/for-you`,
`/search`, `/genres/:id/series`, `/shorts`, the ranking.

Measured: with the 1000 metadata-only series from `data/library.json` seeded,
`/discover` returned `total: 0` and `/for-you` returned only the one series I
created with playable episodes. The admin dashboard still lists all 1000.

**So for the owner's catalogue: uploading 172 series to a server gives an empty
app.** The catalogue becomes visible only when episodes have hosted video URLs
(or a dub does). This is the first thing to plan for, not the last.

## 4. Endpoints the app calls

61 distinct endpoints. `Auth` = needs a Bearer token. "Response" lists the keys
observed in a live response; "app reads" lists the fields the models parse.

### Config, time, auth

| Method | Path | Auth | Request | Response |
| --- | --- | --- | --- | --- |
| GET | `/config` | no | — | `{maintenanceMode, maintenanceMessage, premiumPlaybackMode, features{}, player{}, visual{}, ads{}, push{}, experience{}, brand{}, promo{}, hero{}, economy{}, freeEpisodes}` |
| GET | `/time` | no | — | `{now, dayKey, utcDayKey}` |
| POST | `/auth/firebase` | no | `{idToken}` | `{tokens:{accessToken,refreshToken}, user{}}` |
| POST | `/auth/refresh` | no | `{refreshToken}` | `{tokens{...}, user{}}` |
| POST | `/auth/relink` | no | `{idToken}` | same as firebase |
| POST | `/auth/oauth/exchange` | no | provider payload | same as firebase |
| GET | `/auth/me` | yes | — | `{user{}}` |
| PATCH | `/auth/me` | yes | profile fields | `{user{}}` |
| DELETE | `/auth/account` | yes | — | `{success}` |
| POST | `/auth/logout` | yes | — | `{success}` |
| POST | `/auth/referral` | yes | `{code}` | `{success, coins}` |

`/config` is read field by field (`lib/services/app_config_service.dart:52-75`):
`features` is a flat map of booleans the app asks by name (`captions`, `shorts`,
`sponsors`, `promo`, `wheel`, `chests`, `missions`, `referrals`, `watch_time`,
`ads`, `paywall_daily_cap`, and the player toggles); `hero` feeds `HeroConfig`
and must carry every key in `backend/src/hero_defaults.js` (the app falls back to
its own defaults for a missing key, so a partial `hero` is a silent feature
change, not an error).

`user` object as returned (`/auth/me`): `id, firebaseUid, email, name,
displayName, image, photoUrl, deviceId, isGuest, isAnonymous, isPro, isVip,
coinBalance, autoplayNext, videoQuality, notificationsEnabled,
subscriptionExpirationDate, platform, appVersion, locale, referralCode, xp,
level, consent, createdAt, updatedAt, linkedAt`. The app's model reads all of
these plus snake_case fallbacks that will never fire against this server.

### Catalogue

| Method | Path | Auth | Request | Response |
| --- | --- | --- | --- | --- |
| GET | `/home` | no | `?locale` | `{sections: [{id, slug, title, subtitle, sectionType, sortOrder, series: [series]}]}` |
| GET | `/discover` | no | `?filter=popular|latest|ranking&limit&offset` | `{total, limit, offset, hasMore, series: [series]}` (`+ rankDelta` per series for `ranking`) |
| GET | `/for-you` | no | `?limit` | `{series: [series]}` |
| GET | `/search` | no | `?q&limit&sort` | `{series: [series], suggestions: [], sort, sorts: [], total, hasMore, candidatesCapped}` |
| GET | `/categories` | no | — | `{genres: [genre]}` |
| GET | `/catalogue/facets` | no | — | `{countries: [], years: [], genres: [{id, name}]}` |
| GET | `/genres/:genreId/series` | no | `?limit` | `{series: [series]}` |
| GET | `/series/:seriesId` | no | — | `{series{}, cast: [], related: [], isFavorite, isFollowing, isLiked, resumeEpisodeNumber, resumeEpisodeId}` |
| GET | `/series/:seriesId/episodes` | no | — | `{episodes: [episode]}` |
| GET | `/shorts` | no | `?limit&cursor` | `{items: [short], nextCursor}` |
| GET | `/sponsors` | no | — | `{sponsors: []}` |
| GET | `/image-ads` | no | — | `{ads: []}` |
| GET | `/legal` | no | — | `{values{}, pages{}}` |

The items of a home section are under the key **`series`**, not `items`
(`lib/services/drama/drama_service.dart:396-407`), and a section that ends up
with no series is dropped by the app (`:406`). Seasons are not a server concept:
the app derives them from `/series/:id/episodes` by `seasonNumber`
(`drama_service.dart:168`).

### Player and captions

| Method | Path | Auth | Request | Response |
| --- | --- | --- | --- | --- |
| GET | `/episodes/:episodeId/playback` | yes | `?lang` (dub) | `{videoUrl, qualities: [{label, url}], captionLanguages: ["ar", ...], blurSegments: [{from,to,x,y,w,h,sigma}]}` (`+ playbackToken, signedVideoUrl` when signing is on) |
| GET | `/episodes/:episodeId/captions` | yes | — | `{languages: [{lang, source, status}]}` |
| GET | `/episodes/:episodeId/captions/:lang` | yes | — | **raw `text/vtt`**, not the JSON envelope |
| POST | `/episodes/:episodeId/unlock` | yes | — | `{success, balance, ...}`; `403 VIP_REQUIRED` / `EPISODE_LOCKED` when not allowed |
| POST | `/content/view` | yes | `{type, id}` | `{success}` |
| POST | `/content/share` | yes | `{seriesId}` | `{success, coins}` |
| POST | `/me/watch-history` | yes | `{seriesId, episodeId, episodeNumber, positionSeconds, durationSeconds, completed}` | `{success}` |

The caption text endpoint is fetched with `ResponseType.plain` and the Bearer
token (`lib/services/drama/playback_service.dart:29-42`), so the entitlement
gate applies to subtitles as well as video. `captionLanguages` comes from the
live caption tracks (`routes.js:1536`, `captions.readyLanguages`), which is why
per-episode subtitle upload is the only way Chinese exists on a server build.

### Library, history, social

| Method | Path | Auth | Request | Response |
| --- | --- | --- | --- | --- |
| GET | `/me/library/my-list` | yes | — | `{series: [series]}` |
| GET | `/me/library/history` | yes | `?limit` | `{history: [{episodeId, episodeNumber, positionSeconds, durationSeconds, completed}]}` |
| GET | `/me/library/continue` | yes | `?limit` | `{history: [...]}` |
| GET | `/me/library/history/series/:seriesId` | yes | — | `{episodes: [...]}` |
| DELETE | `/me/library/history/:seriesId` | yes | — | `{success}` |
| DELETE | `/me/library/history` | yes | — | `{success}` |
| POST | `/series/:id/like` | yes | `{like}` | `{success, likeCount}` |
| POST | `/series/:id/favorite` | yes | `{add}` | `{success}` |
| POST | `/series/:id/follow` | yes | `{follow}` | `{success}` |
| POST | `/series/:id/rate` | yes | `{stars}` | `{ratingAvg, ratingCount}` |
| GET | `/series/:id/my-rating` | yes | — | `{myRating}` |
| GET | `/series/:id/comments` | yes | — | `{items: [{id, ...}]}` |
| POST | `/series/:id/comments` | yes | `{body}` | not read; the app reloads the list |
| DELETE | `/comments/:id` | yes | — | `{success}` |

### Economy and rewards

| Method | Path | Auth | Request | Response |
| --- | --- | --- | --- | --- |
| GET | `/rewards` | yes | — | see below |
| POST | `/rewards/checkin` | yes | — | `{success, coins}` |
| POST | `/rewards/ad/session` | yes | — | `{success, adToken}` |
| POST | `/rewards/ad` | yes | `{adToken}` | `{success, coins, balance}` |
| POST | `/rewards/lantern` | yes | — | `{success, coins}` |
| POST | `/rewards/bubble` | yes | — | `{success, coins}` |
| POST | `/rewards/wheel/spin` | yes | — | `{success, segmentIndex, coins, spinsLeft}` |
| POST | `/rewards/chests/:id/claim` | yes | — | `{success, coins}` |
| POST | `/rewards/watch-time/claim` | yes | — | `{success, coins}` |
| POST | `/rewards/tasks/:slug/complete` | yes | — | `{success, coins}` |
| POST | `/rewards/missions/:slug/claim` | yes | — | `{success, coins}` |
| POST | `/missions/claim` | yes | `{slug, key, coins, period, daily}` | `{success, coins, balance}` |
| GET | `/me/coins` | yes | — | `{balance}` |
| GET | `/me/transactions` | yes | — | `{items: [{id, amount, type, refId, balanceAfter, createdAt}], total}` |
| POST | `/accessories/purchase` | yes | `{itemId, cost}` | the raw map is passed through; `success` decides the outcome |
| GET | `/games/:game/status` | yes | — | `{earnedToday, dailyCap, pointsPerCoin, enabled}` |
| POST | `/games/:game/score` | yes | `{score, durationMs}` | `{success, coins, pointsPerCoin, dailyCap, earnedToday, balance, message}` |
| GET | `/arena/standing` | yes | — | `{top: [{id, name, charId, level, bond, country, weeklyPoints, isMe, simulated}], me{}, myRank, total, tab, source, simulatedOpponents, seasonTier, enabled}` |
| GET | `/user/orders` | yes | — | `{orders: [], total}` |

`GET /rewards` as returned: `coinBalance, claimedToday, currentDay, days:[{dayIndex, coins, claimed, isToday}], tasks:[{slug, title, description, coins, actionType, sortOrder, completed, progress, target, eligible}], graceAvailable, streakAtRisk, daysSinceLastClaim, wheel:{enabled, spinsLeft, freeSpinsPerDay, segments:[], extraSpinCost}, chests:[{id, threshold, coins, claimed, unlocked}], watchTime:{enabled, minutesToday, coinsPerBlock, blockMinutes, claimableCoins, claimedCoinsToday, dailyCapCoins}, missions:[{slug, title, description, coins, progress, target, completed, claimed}], currentStreak, xp, level, nextLevelXp, activeEvent, referralCode, referralApplyBy, hasReferred`.
The app reads every one of those keys (`drama_service.dart:639-730`).

## 5. Object shapes the app parses

**series** (`lib/models/drama/series_model.dart:178+`) reads: `id, slug, title,
synopsis, tagline, coverImageUrl, heroImageUrl, trailerUrl, gradientStart,
gradientEnd, genreId, genre{id,slug,name,description,iconUrl,colorHex,sortOrder},
genreName, releaseYear, totalEpisodes, totalSeasons, language, dubLanguages,
isVipOnly, isExclusive, isNew, isHot, isCompleted, isDubbed, viewCount,
likeCount, ratingAvg, ratingCount, rankScore, isFeatured, sortOrder, tags,
**country**, **trialSet**.

**episode** (`episode_model.dart`) reads: `id, seriesId, seasonId,
seasonNumber, episodeNumber, title, description, videoUrl, thumbnailUrl,
durationSeconds, isFree, coinCost, isVipOnly, isUnlocked, publishedAt,
viewCount, sortOrder`.

**short** (`short_item.dart`) reads: `id, seriesId, seriesTitle, episodeNumber,
title, posterUrl, thumbnailUrl, videoUrl, durationSeconds, likeCount, coinCost,
isFree, isVipOnly, isUnlocked`.

**playback** (`playback_model.dart`) reads: `videoUrl, qualities:[{label,url}],
captionLanguages, blurSegments`.

`isUnlocked` is computed per user on the server and is the only signal the app
uses to decide whether to show a lock; a client-side guess is not a substitute.

## 6. Gaps: fields the app reads that this server does not send

These are contract defects, in the order they will be noticed.

1. **`country`** — read at `series_model.dart:34-35` and rendered as a flag
   chip on poster cards (`lib/presentation/drama/widgets/series_poster_card.dart:96`),
   ranking rows (`ranking_list_tile.dart:77`), the continue-watching card
   (`continue_watching_card.dart:69`) and the series detail header. The server's
   series serializer never emits `country` (checked against live `/series/:id`
   and `/for-you` responses), so on a server catalogue every flag disappears.
   It degrades cleanly: a null country shows no flag, and the app's
   pseudo-random flag preview is switched off (`kDemoRandomFlags = false`,
   `series_model.dart:10`), so nothing is invented. Still a gap: the owner's
   catalogue has real countries and the server has no field for them.
   Related oddity: `/catalogue/facets` returns `countries: ["en"]`, i.e. it
   reports the language field as a country, so the country filter is really a
   language filter.
2. **`trialSet`** — read at `series_model.dart:178`, drives the Trial badge
   (`widgets/series_badge.dart:94`, `series_detail_screen.dart:381,938`). Never
   sent. The ten bundled trial episodes are a mock-only concept, so on a server
   "trial" has to be defined explicitly (for example: episodes 1-3 free) or the
   badge is dead.
3. **`activeEvent`** — the app parses `{multiplier, endsAt}` from it
   (`lib/models/drama/reward_models.dart:260-280`). It is `null` on a fresh
   database, so its shape is unverified. Pin it before an event is ever live.
4. Snake_case aliases in `user_model.dart` and `subscription_model.dart`
   (`coin_balance`, `is_pro`, `created_at`, ...) never fire against this server,
   which sends camelCase. Harmless, but they are not a second source of truth and
   should not be used to paper over a missing field.

Everything else the models read is present in live responses.

## 7. Behaviour the app relies on (do not "improve" these away)

- Empty home sections are dropped by the app, not by the server; a section with
  no series is invisible, so an empty section is a wasted round trip.
- `/episodes/:id/captions/:lang` must stay raw `text/vtt`; wrapping it in the
  JSON envelope breaks the player.
- Caption languages must list only tracks that will actually play, i.e. the live
  track per language (`routes.js:1536,1576-1580`). Listing a language whose text
  is missing shows an empty caption menu entry.
- The playback payload's `videoUrl` is absolute and playable; the app rewrites
  relative media URLs against the configured base
  (`drama_service.dart:468`, `rewriteMediaUrl`).
- `X-Server-Time-Ms` on every response, including errors.
- Version pairing: `backend/src/routes.js` `APP_VERSION` must equal
  `short-drama-mobile/pubspec.yaml`, and `scripts/check-wiring.mjs` enforces it.
  The app sends its version in `X-App-Version`; the server may refuse an old
  build, but it must not assume a new one.

## 7a. The Arena settle is the app's, and no mock may answer it

The app sends no Arena settle request. The only Arena route it calls is
`GET /arena/standing` (`lib/services/arena/arena_repository.dart:198`); a round
settles inside the app, in `lib/presentation/arena/arena_match_screen.dart:330-380`,
through the coin door at the two watch rates. The server's own settle,
`POST /arena/matches/settle` (`backend/src/routes.js:2101`), reproduces those
doors one for one: the same two watch doors, the same multiplier for a win, and
the same ceiling on what a round can yield. `POST /arena/social/settle`
(`routes.js:2190`) pays the social challenge separately and settles the same
round slot without consuming it.

Rule for this repository: a mock Arena settle response is deleted, never left to
answer with a number nobody earned. A mock route for a settle appearing in `lib/`
is a bug in the change that added it, not a convenience.

## 8. What this document does not cover

Hosting, TLS, backups, CDN for video, payment webhooks, push notifications,
admin access control, or migration of the 172-series library. Those are
separate decisions and none of them change the shapes above.
