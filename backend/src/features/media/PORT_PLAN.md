# Port plan: two seams

**Status: done on `ws0-on-integration` (27fe4dfb).** Seam A landed as
`service.useDb(db)` plus the mount in `routes.js`. Seam B is the shell shape
(B1): `js/175-media.js` is `HD.register({id:'media', load})` and
`screens/175-media.html` is discovered by the manifest, so nothing in
`index.html` is needed and no patch asks for it. The interim single-file fallback
was removed once the shell landed. The plan is kept because it is also the
checklist for the next base move.


The foundation is being rebuilt on `wip/integration` with the same contract this
stream was written against — `register({app, admin, helpers, db})` plus
`auth.verify` — and MySQL as the database. So the port is two seams, not a
rewrite. This file is the exact work, in order, with the snippets to apply once
the base is verified.

**Not changing, ever, in this port:**

- the table `media_assets` and its columns (the migration is MySQL DDL and stays
  as written in `backend/migrations/0050_media.sql`);
- the URL `/api/v1/media/file/<key>` (mediaUrl emits it whenever no CDN base is
  set, and the app will cache those URLs);
- the key semantics: `storagePath` is the full path, `fileName` is the original
  name, and neither is ever rewritten.

---

## Seam A — the routes mount

### A1. Use the `db` the registry hands in

`service.js` currently does `const db = require('../../db')` at module load. On
the new base the registry passes its own data module into `register()`, and there
may be more than one. Replace the top-level binding with an injectable one:

```js
// service.js
let db = require('../../db');           // default, so nothing breaks if unset
function useDb(mod) { if (mod && typeof mod.all === 'function') db = mod; }
module.exports = { ..., useDb };
```

```js
// routes.js
register({ app, admin, helpers, db }) {
  if (db) service.useDb(db);
  ...
}
```

This is the whole data-layer port: `service.js` already `await`s every call, so a
synchronous module and an async one both work, and `tx()` is never used by this
stream (the only multi-statement sequence is an insert followed by an audit row,
which is deliberately not a transaction: a missing audit row must not fail the
upload).

### A2. Take the actor from `auth.verify`, not from a header

`routes.js` has a placeholder that reads `x-staff-id` and falls back to the
literal `'admin-token'`; the audit table records it. On the new base the
registry verifies the staff session and can put the identity on the context.
Replace the placeholder with:

```js
function actorOf(ctx) {
  const who = ctx.auth && (ctx.auth.staffId || ctx.auth.userId);
  return who || 'admin-token';   // the bootstrap token path still works
}
```

Every admin route already funnels through `actorOf(ctx)`, so the audit rows pick
this up with no other change. If the new registry exposes verification as
`auth.verify(req)` rather than as context, the line becomes
`const who = (ctx.helpers.auth && ctx.helpers.auth.verify(ctx.req) || {}).staffId;`
— one line, one place.

### A3. The public prefix route

`registerApp()` needs `GET`/`HEAD` on `/media/file/<key…>` where the key contains
slashes. It currently pushes a prefix route onto the router's route array
(`app.routes.push({..., rx: /^\/media\/file\/(.+)$/, ...})`) because the WS0
`Router` only compiles `:name` as one segment.

On the new base, in order of preference:

1. if the router documents a wildcard (`/media/file/*`, `:key...`, or a prefix
   registration), use it and delete the push;
2. otherwise keep the push as written — it is the same object shape the router
   itself stores, and features are dispatched last, so it cannot shadow a legacy
   route;
3. never solve it by mounting one route per path depth.

The handler reads the key from `ctx.path`, not from `params`, so it does not
depend on which option is used:

```js
let key = decodeURIComponent(ctx.path.slice('/media/file/'.length));
```

### A4. Migration placement

`0050_media.sql` moves to wherever the new runner reads from, keeping its number
and its MySQL DDL. If the new runner wants a different prefix, rename the file —
the two `CREATE TABLE IF NOT EXISTS` statements do not change. After the first
boot on the new base, check:

```sql
SHOW CREATE TABLE media_assets;   -- storagePathHash + UNIQUE(provider, storagePathHash) present
SELECT * FROM schema_migrations;  -- 0050_media.sql recorded once
```

### A5. Settings

Apply `patches/0001-shared-files.patch` in the merge window (it also carries the
approved `sharp` dependency). If it is not applied, nothing breaks:
`features/media/settings.js` keeps its own cache over the same `settings` table
and switches to the shared cache automatically the moment the keys appear there.
The test exercises the fallback path today and the shared path when the patch is
applied (verified in both directions).

### Acceptance for seam A

1. `node backend/test/stream-media.mjs` — sections A–E must stay green (they do
   not touch the base), and **section F must now run instead of skipping**: it
   boots the real server, applies the migration, uploads through the real admin
   chain, checks 401 without the token, serves the image and refuses traversal.
2. `node backend/test/contract.mjs` — the app contract must stay green; the media
   stream adds routes and changes no existing payload.
3. `node backend/test/run-tests.mjs` — the 57 existing cases.

---

## Seam B — the screen fragment

The screen is `screens/175-media.html` (one `<section id="sec-media">` block) and
`js/175-media.js` (behaviour + `HD.register({id:'media', load})`). Which shape it
takes depends on the shell that lands.

### B1. If the new shell keeps `HD.register` + a screens manifest

Nothing to change but one line: drop the self-registered nav button at the top of
`js/175-media.js` if the shell builds the nav from a manifest, and add
`media` to that manifest instead.

### B2. If the new dashboard is still one `index.html`

Three insertions, no rewrite:

1. the `<section id="sec-media" class="hidden">…</section>` block, placed with the
   other sections before the closing of the main container;
2. `<button data-section="media">Media Library</button>` in the nav;
3. the contents of `js/175-media.js` as a `<script>` after the core script.

### B3. The helpers the JS depends on

`js/175-media.js` uses only the shell's own primitives. If any is renamed, these
are the only places to touch:

| Helper | Used for | Occurrences |
|---|---|---|
| `$` | element lookup | 46 |
| `esc` | every string put into HTML | 47 |
| `get` / `post` / `del` | the media API | 12 |
| `toast` | success and failure messages | 18 |
| `HD.register` | registering the screen | 1 |
| `api()` base path | `/api/v1/admin` prefix | inside `get`/`post`/`del` |

No other dependency, no framework, no build step.

### Acceptance for seam B

Render the real screen in a browser and check the four things a screenshot
catches that a test does not: the storage panel with its health output, the
library table with the physical location column, the detail panel with the
derivatives table, and the action buttons on one line at 1400 px wide. This was
done once already against a harness serving the real admin files; redo it after
the port with the new shell's CSS.

---

## What to re-verify after the rebase (in this order)

1. `sigv4.js` unchanged → the AWS vectors in the test must still pass (they are
   independent of the base).
2. `storage.js` against the stand-in → unchanged, must pass.
3. Section F on the new base with MySQL → this is the real integration signal.
4. The screen in the new shell → screenshot.
5. `contract.mjs` → the app payloads are untouched.

## If the base disagrees with this plan

The one thing that must not be improvised is the URL shape and the key
semantics. If the new registry cannot host `/api/v1/media/file/<key…>`, stop and
report it: mediaUrl and the app's cache both depend on it, and changing it later
means every stored `coverImageUrl` in the catalog points at a dead path.
