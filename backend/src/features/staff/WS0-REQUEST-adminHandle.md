# What WS1 needs from WS0 on this base

Base: `ws0-on-integration` @ `27fe4dfb` (`routes.js` is 3898 lines there).

## 1. One line in `adminHandle` (patch: `adminhandle-auth.patch`)

**File:** `backend/src/routes.js` (shared, WS0 owns it)
**Change:** replace the shared-token check at the top of `adminHandle` with a
call into the staff gate. Apply from the repository root with
`git apply -p1 < backend/src/features/staff/adminhandle-auth.patch`.

```js
// line 3072, before
if (!adminTokenMatches(req.headers['x-admin-token'])) return err(res, 401, 'UNAUTHORIZED', 'Invalid X-Admin-Token');

// after
if (!(await require('./features/staff/session').authorizeAdminRequest(req, url))) return err(res, 401, 'UNAUTHORIZED', 'Invalid X-Admin-Token');
```

`adminHandle` is already `async` on this base, so the `await` needs nothing else.

### Why it has to be that line

`adminHandle` is the only door into `/api/v1/admin/*`, and its first statement
rejects anything without the shared token. WS1's routes are dispatched at the
*end* of that function (line 3895), so without this line a staff session
reaches nothing — not even the sign-in routes — and no existing admin screen
can run on a session either. This is the interception point the WS1 brief told
me to ask you for rather than edit.

### What it does and does not change

`authorizeAdminRequest(req, url)` returns `true` for:

1. `POST /auth/login` and `POST /auth/verify-2fa` (they authenticate
   themselves; nothing else is public),
2. a valid staff session token, presented in `X-Admin-Token` (the header the
   dashboard already sends) or `Authorization: Bearer`,
3. the old shared token, while the transition switch allows it.

- **The shared token keeps working**, so every existing admin screen, every
  existing test and the app contract gate behave exactly as before. The switch
  is `admin_legacy_token` in the settings store, or `ADMIN_TOKEN_ENABLED=0/1`
  in the environment; with neither set it is accepted whenever `ADMIN_TOKEN`
  is configured, which is today's behaviour. Retiring it is a deployment
  decision (drop `ADMIN_TOKEN`), not a code change.
- `req.staff` is stamped on the request for handlers that care who is asking.
- Nothing else changes: same dispatch order, same envelopes, same responses.
  `adminTokenMatches` becomes unused and can be deleted later; the patch leaves
  it so the diff stays one line.

### Why not also a per-route audit hook

WS1 logs its own actions, and the shared-token path logs the request itself
inside `authorizeAdminRequest`, so legacy mutations are covered. A precise
per-route audit of legacy handlers would need a hook inside every handler,
which is your decision, not a line.

## 2. Not a patch: the screen host is missing on this base

`server.js` already serves `/admin/_screens.json` (line 139), and WS1 ships
`screens/300-staff.html` + `js/300-staff.js` in the agreed shape (a fragment
plus a script that ends in `HD.register`). But `public/admin/index.html` on
this base is still the single 2364-line dashboard with no `boot.js`, no
`#screens` host and no `HD` registry, so nothing loads a screen file yet and
`_screens.json` currently lists files the shell never asks for.

That means the WS1 sign-in and Staff screen cannot be seen on this base until
the shell half of the split lands. The two files are ready and were verified
end to end against the shell from `bf1259a` (sign-in, enrolment, recovery
codes, staff screen, and an existing screen answering a staff session); they
need only the host. I am not patching `index.html`, because the shell is about
to be replaced and a patch against the old file would be wasted work.

## 3. Verification on this branch

`test/stream-staff.mjs` runs the real server. When the one-line patch is
present it exercises the session path end to end, including a legacy admin
route (`GET /admin/stats`) on a staff session. When it is absent it runs those
cases against a patched copy of the tree in a temp directory and says so in its
output, so the branch is honest about what is merged and what is waiting.
