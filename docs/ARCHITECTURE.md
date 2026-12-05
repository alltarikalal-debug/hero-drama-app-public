# Architecture — canonical stack decisions

Established 2026-12-04 on branch `muse/structure`. Structure of record: `docs/PROJECT_MAP.md`.

## Decisions in force

1. **One app.** `short-drama-mobile/` is the only Flutter app. Any other app copy, in any
   folder or branch, is void — do not inspect, fix or build from it.
2. **One canonical backend: `backend/`** (Node + SQLite, deployed by `render.yaml` to Render).
   All new endpoints, economy changes and fixes land in `backend/` only.
3. **`server/` (Cloudflare Workers) is LEGACY / reference.** It is not deleted — it is the
   second implementation of the same `/api/v1` surface and stays readable — but it receives
   no new features and must not be deployed. See `server/LEGACY.md`.
4. **The seed of record** is `backend/data/library.json`. Runtime databases are never
   committed (root + backend `.gitignore`).
5. **Character art ships only as the bundled pack**: `short-drama-mobile/assets/characters/pack/`.
   Base64 (`.b64`) is a transport encoding for the connector, never a stored format inside
   the app package; staging lives in `agent-workspace/` (see PROJECT_MAP §5).

## OPEN — owner decision required before launch

The canonical-backend choice has one unresolved consequence (finding R5-C2):

- `backend/` as deployed by `render.yaml` keeps its SQLite DB at `/tmp/app.db` on Render's
  free plan — **every restart wipes users, coins, unlocks and progress.**
- The legacy `server/` variant has persistent storage (Durable Objects) but is the
  non-canonical tree.

The owner must pick exactly one before launch:

- **(a)** Keep `backend/` canonical **and** give it persistent storage (paid Render disk or
  an external database), fixing `render.yaml`'s `DB_PATH` in the same change; or
- **(b)** Flip canonical to `server/` (Cloudflare), retire `backend/` to legacy, and point
  the deploy story at Cloudflare instead.

Until the owner decides: code lands in `backend/` only; neither variant gains a feature the
other lacks; the `/tmp` DB defect is tracked as a launch blocker in the fix wave (batch F3),
not silently worked around.
