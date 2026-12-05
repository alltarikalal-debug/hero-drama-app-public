# ⚠ LEGACY — do not deploy, do not add features

This folder (`server/`, the Cloudflare Workers variant of the Hero Drama API) is the
**legacy / reference** implementation, demoted on 2026-12-04 (branch `muse/structure`).

- **Canonical backend:** `backend/` (Node + SQLite, deployed by the repo-root `render.yaml`).
- All new endpoints, economy changes and fixes land in `backend/` **only**.
- This tree is kept readable as the second implementation of the same `/api/v1` surface
  (it additionally carries an admin `POST /import/series` route) — nothing more.
- `deploy.sh` and `.github/workflows/deploy-api.yml` must not be run for production.
- One open owner decision could flip this status (persistent-storage question) — see
  `docs/ARCHITECTURE.md`. Until the owner decides otherwise, this banner stands.
