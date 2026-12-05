# agent-workspace/ — staging & archive (NOT product code)

Nothing in this folder is imported, built or shipped. It is the agents' workbench and
archive. The product lives in `short-drama-mobile/` (app) and `backend/` (canonical API).
Full structure of record: `docs/PROJECT_MAP.md` §5.

- `MASTER_MAP.md` — the art/content delivery ledger of record for pack status.
- `arena/` — arena game-design document (GDD).
- `characters/redraws/` — superseded redraw variants as `.b64` transport encodings.
  The canonical clips are the bundled pack (`short-drama-mobile/assets/characters/pack/`);
  files here are earlier versions kept for reference. `check_clip.py` is the QA script.
- `game-art/` — game-art staging as `.b64` transport encodings (`arena/`, `match3/`,
  `snake/`, and `incoming/` for delivered-but-unshipped pieces). Decoded, shipped art
  lives in `short-drama-mobile/assets/arena/` + `assets/games/`.

**Transport rule:** `.b64` files are *in transit*, never *at rest*. A staging encoding is
deleted in the same change that lands its decoded twin at the canonical asset path.
No `.b64` may ever be committed under `short-drama-mobile/`.
