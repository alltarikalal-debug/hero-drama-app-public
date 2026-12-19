# WS7 — the thirteen app routes, measured against the line of record

Written 2026-12-17 on branch `ws7-app-parity`, rebased onto the foundation branch
`ws0-on-integration` at `27fe4dfb` (the wip/integration backend on MySQL, app
`1.1.22+48`, `backend/src/routes.js` 3898 lines).

## Why this document exists

The workstream brief says the Flutter app calls thirteen routes the backend does
not have. That is true of the deployed Worker (`server/`) and true of `main`'s
`backend/`, and it is what the app baseline measured with real HTTP calls.

It is **not** true of `wip/integration`, which is now the line of record. Ten of
the thirteen are implemented there, with server-side caps and idempotency. The
three that were not implemented are routes the client does not call.

So the merge does not need thirteen new routes. It needs the line of record's
implementations to survive the merge, the three gaps closed, and a gate that
fails if any of it stops answering.

## How each claim below was checked

* Source read at `27fe4dfb`; the line numbers are from that commit. The app side
  is `short-drama-mobile/lib` at the same commit.
* `backend/test/stream-app-contract-ws7.mjs` was run against a real server on
  real MySQL 8.0.40, with its own throwaway database: **15 passed, 0 failed,
  0 skipped**.
* The base's own gates on the same machine: `stream-app-contract.mjs` **16 of
  16**, `run-tests.mjs` **69 of 69**. Neither has a case for any of these
  routes, which is why the gap went unnoticed.

## The thirteen, route by route

Legend: **present** = implemented in `wip/integration`'s `backend/src/routes.js`;
**added** = implemented by this branch; **called** = the Flutter client issues
this request in `1.1.22`.

| # | Route | State | Client calls it | Payout condition on the server |
|---|---|---|---|---|
| 1 | `GET /catalogue/facets` | present, 1881; countries fixed here | yes (`drama_service.dart` 268) | pays nothing |
| 2 | `GET /arena/standing` | present, 2072 | yes (`arena_repository.dart` 198) | pays nothing |
| 3 | `GET /games/snake/status` | present, 1791 | yes | pays nothing |
| 4 | `GET /games/match3/status` | present, 1791 | yes | pays nothing |
| 5 | `POST /games/snake/score` | present, 1795 | yes | plausibility ceiling + shared daily cap, paid through the ledger |
| 6 | `POST /games/match3/score` | present, 1795 | yes | same |
| 7 | `POST /rewards/bubble` | present, 1852 | yes | one payout per `sourceId`, ≤5 coins, ≤40 a day |
| 8 | `POST /rewards/lantern` | present, 1824 | yes | 1 coin a tap, 5 a day, unique slot row |
| 9 | `POST /rewards/ad/session` | present, 2899 | yes | HMAC token; `/rewards/ad` refuses without it |
| 10 | `GET /missions` | **added** | no | pays nothing |
| 11 | `POST /missions/claim` | **added** (legacy claim at 2884) | no | forwards to the claim that already works |
| 12 | `POST /accessories/purchase` | present, 1866 | yes | a sink: bounded cost, no overdraft |
| 13 | `GET /comments/:id` | **added** | no | pays nothing |

`X-Server-Time-Ms` is already sent on every response by `send()` in
`backend/src/http.js` (line 16 on this base), with `Access-Control-Expose-Headers`.
The app-side gate's H2 failure is a property of the deployed Worker, not of the
line of record.

## What this branch adds

**`GET /comments/:id`** (`src/features/comments/routes.js`) — one comment, in
exactly the row shape `GET /series/:id/comments` returns, 404 for an unknown id,
401 without a token.

**`GET /missions` and `POST /missions/claim`** (`src/features/missions/routes.js`)
— deliberately thin. The list is the `missions` array the `/rewards` payload
already computes, projected; the claim re-enters the legacy handler for
`POST /rewards/missions/:slug/claim` with the path rewritten and returns its
status and body verbatim. There is exactly one place mission coins are paid and
one place mission progress is computed, so the new routes cannot drift from the
old ones. A second implementation would have been a second set of payout rules.

**`GET /catalogue/facets` countries.** The route answered
`SELECT DISTINCT language FROM series` as `countries`, so the first-run picker
showed `zh` and `ar` under a country heading. `series.country` already exists
(ISO 3166 alpha-2, set by the admin and read by `series_model.dart`), so the fix
is to read that column, and to offer only genres at least one series uses. A
series with no country is not offered: null means unknown, and an unknown
country is not a filter value.

That change lives in `routes.js`, a file the foundation owns outright, so this
stream does not claim it. The one block is in this branch's diff so it can be
reviewed, and the foundation applies it (or an equivalent) itself; nothing else
in the stream depends on the file.

**`scripts/backfill_series_country.mjs`** — dry run by default. It copies the
catalogue's own `platform` label (`Chinese Drama`, written into `series.tags` by
the importer) into `series.country`, and leaves everything else null. On the
seeded library that is 800 of 1000 series; the other 200 carry the platform
`Kids / Family`, which names no country and stays null. Nothing is inferred from
a title, a language or a genre.

## Rules the line of record already enforces (do not re-invent)

* **Bubble.** `sourceId` is the idempotency key, checked against
  `coin_transactions`; a replay answers `{success:true, coins:0, duplicate:true}`.
  Points are clamped to 5 per bubble and 40 paid bubbles per UTC day.
* **Lantern.** One coin a tap, counted from the ledger rows actually paid, with a
  unique `(userId, claimDate, slot)` row so a sixth tap is impossible rather than
  unlikely.
* **Games.** One 120-coin pot a day shared by Snake, Match-3 and Arena, counted
  from `coin_transactions`, plus the app's own plausibility ceiling so an offline
  run is never rejected online.
* **Rewarded ad.** The claim needs a single-use HMAC token minted by
  `/rewards/ad/session`, for that exact claim slot, older than
  `ad_min_watch_seconds`, and the server fails closed (503) when no secret is set.
  The client's `amount` is ignored: the payout is the server's own setting.
* **Accessories.** A coin sink with a bounded cost and no negative balance. The
  price comes from the client because the catalogue lives in the app
  (`assets/config/accessories.json`) — a trust weakness worth naming, but not a
  payout risk.

## The one place the brief is still not met

**Arena mixes simulated players into the real board.** `GET /arena/standing`
ranks real users by settled ladder rounds, then adds the server's own cast
opponents, each flagged `simulated: true`, and answers `simulatedOpponents:
true`. The flag is on every row. The decision taken is to keep the opponents and
have the app label them (app lane), because an empty leaderboard on day one is
worse than a labelled bot, and an unlabelled one is a lie. The server's half is
already done; the gate asserts the flag exists on every row so it cannot be
dropped by accident.

## The gate

`backend/test/stream-app-contract-ws7.mjs`, plain node, no dependencies:

    node test/stream-app-contract-ws7.mjs

It boots the real server on a random port against its own throwaway MySQL
database, builds its own fixture through the admin API, and checks all thirteen routes
plus the time header — shapes, status codes, and the payout rules themselves
(a plausible score pays and an impossible one does not, a replayed bubble pays
nothing, the lantern stops at its cap, a bare ad claim is refused, a mission
claim before its target is refused and a second one is `ALREADY_CLAIMED`).

The three added routes live in `src/features/` and are reached through the
feature registry (`src/extensions.js`), the same way the app reaches them.

Today on `ws0-on-integration`: **15 passed, 0 failed, 0 skipped**, alongside
**16 of 16** and **69 of 69** for the base's own gates.
