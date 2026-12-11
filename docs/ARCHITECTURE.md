# Architecture — canonical stack decisions

Established 2026-12-04 on branch `muse/structure`. Structure of record: `docs/PROJECT_MAP.md`.

## Decisions in force

1. **One app.** `short-drama-mobile/` is the only Flutter app. Any other app copy, in any
   folder or branch, is void — do not inspect, fix or build from it.
2. **One canonical backend: `backend/`** (Node + SQLite, deployed by `render.yaml` to Render).
   All new endpoints, economy changes and fixes land in `backend/` only.
3. **`server/` (Cloudflare Workers) is archived.** It is not in this tree. The second
   implementation of the same `/api/v1` surface lives on branch
   `archive/server-cloudflare`, tag `archive-server-1.1.10`, with `ARCHIVE.md` at its root
   saying what it is and where it was cut from. It is not built, not deployed and receives
   no new features. `backend/` is the only implementation in this tree.
4. **The seed of record** is `backend/data/library.json`. Runtime databases are never
   committed (root + backend `.gitignore`).
5. **Character art ships only as the bundled pack**: `short-drama-mobile/assets/characters/pack/`.
   Base64 (`.b64`) is a transport encoding for the connector, never a stored format inside
   the app package; staging lives in `agent-workspace/` (see PROJECT_MAP §5).

## OPEN - owner decision required before launch

Recorded, not resolved. It is not live for this build.

The app in this build ships with no `API_BASE_URL`, so `isMockMode` is true: it never
contacts either backend. Nothing below changes what a viewer sees today; it decides what
happens the first day the app is pointed at a real server.

The canonical-backend choice has one unresolved consequence (finding R5-C2):

- `backend/` as deployed by `render.yaml` keeps its SQLite DB at `/tmp/app.db` on Render's
  free plan - **every restart wipes users, coins, unlocks and progress.** The disk only
  attaches on a paid plan.
- The archived `server/` variant has persistent storage (Durable Objects) and does not have
  that defect, but it is not in this tree: branch `archive/server-cloudflare`, tag
  `archive-server-1.1.10`.

The owner must pick exactly one before launch:

- **(a)** Keep `backend/` canonical **and** give it persistent storage (paid Render disk or
  an external database), fixing `render.yaml`'s `DB_PATH` in the same change; or
- **(b)** Flip canonical back to `server/` from the archive branch, retire `backend/` to
  legacy, and point the deploy story at Cloudflare instead; or
- **(c)** Ship the trial on ephemeral storage and accept that a restart wipes it, which is a
  decision about the first week of real users, not a technical one.

Until the owner decides: code lands in `backend/` only, and the `/tmp` DB defect stays a
launch blocker.
