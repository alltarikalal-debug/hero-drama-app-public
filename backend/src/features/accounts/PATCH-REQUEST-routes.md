# Change request for a shared file — `backend/src/routes.js` (WS4 → WS0)

**One file, one gate, two lines of effect.** Nothing else in `routes.js` changes.

## What I need

The four account endpoints that must work **before a session exists** are unreachable
today, and not because of my code:

`src/routes.js` runs its auth gate before the feature registry is dispatched:

```js
// line 1065-1069, wip/integration @ b8301699 (after the dashboard shell merge)
const PUBLIC = req.method === 'GET' && [...].includes(p) || ... ;
let user = PUBLIC ? await optionalAuth(req) : await requireAuth(req, res);
if (!PUBLIC && !user) return;            // <- answers 401 and returns
...
if (await extensions.dispatch('app', { ... })) return;   // line 3021, never reached
```

`requireAuth` writes `401 UNAUTHORIZED` and returns, so `extensions.dispatch('app', …)`
is never called for an unauthenticated request. Every `POST /auth/*` outside the two
handled above therefore 401s before a feature can see it.

My six routes:

| route | needs a token? | works today? |
|---|---|---|
| `POST /auth/register` | no (optional — a guest's token upgrades that guest) | only **with** a bearer token |
| `POST /auth/email/verify` | no (bearer or `email` in the body) | only **with** a bearer token |
| `POST /auth/email/verify/resend` | no (same) | only **with** a bearer token |
| `POST /auth/login` | no | **no** |
| `POST /auth/password/forgot` | no | **no** |
| `POST /auth/password/reset` | no | **no** |

## The change

`backend/src/features/accounts/routes-public-auth.patch` — `git apply` it from the
repository root. It is cut against `wip/integration` @ `b8301699` (routes.js, 3910 lines, hunk at
line 1062); on any other base the two anchors are the `const PUBLIC =` line and the
`let user = PUBLIC ?` line. WS3 has already extended the PUBLIC list once, so the
patch is re-cut against each new base rather than assumed to apply. It adds an exact-path allowlist and uses it for the gate:

```js
const PUBLIC_POST = ['/auth/register', '/auth/login', '/auth/password/forgot',
                     '/auth/password/reset', '/auth/email/verify', '/auth/email/verify/resend'];
const PUBLIC_FINAL = PUBLIC || (req.method === 'POST' && PUBLIC_POST.includes(p));
let user = PUBLIC_FINAL ? await optionalAuth(req) : await requireAuth(req, res);
if (!PUBLIC_FINAL && !user) return;
```

## Why this shape and not a prefix

- **Exact paths, not `p.startsWith('/auth/')`.** `/auth/relink`, `/auth/logout`,
  `/auth/me` (PATCH), `/auth/referral` and `DELETE /auth/account` all use `user.id`
  and must keep requiring a real session. A prefix would hand them `user = null` and
  turn those handlers into a crash instead of a 401.
- **`optionalAuth`, not "no auth".** With a token the account is still resolved, which
  is what makes the guest upgrade work: a guest calling `/auth/register` with its own
  access token gets upgraded in place instead of getting a second account.
- **No change to what a request receives.** The gate only decides whether a request
  reaches the registry; every response shape in the file is untouched.

## Effect on the contract gate

None. The gate (`test/stream-app-contract.mjs`) never calls these six paths, and the
change does not alter any path it does call. I ran it both ways on `b8301699`: 16/16
with the patch applied and 16/16 without it.

## If WS0 prefers a different fix

The alternative is to dispatch the registry before the auth gate, which changes the
ordering guarantee every stream relies on ("a feature can never shadow an existing
route") — I would not do that. The allowlist above is the smallest change that keeps
that guarantee.
