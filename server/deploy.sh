#!/usr/bin/env bash
# One command to put the HERO DRAMA API on Cloudflare, once a token exists.
#
#   CLOUDFLARE_API_TOKEN=xxxx ./deploy.sh
#
# What it does, in order:
#   1. installs wrangler (the only dependency)
#   2. regenerates the bundled schema from migrations/*.sql
#   3. creates the two server secrets on first run and stores them in .secrets.local
#   4. deploys the Worker (the database schema is applied by the Durable Object
#      on first request — nothing to migrate by hand)
#   5. seeds the 1,000-series catalogue through the admin API
#   6. prints the API URL and the admin token
set -euo pipefail
cd "$(dirname "$0")"

: "${CLOUDFLARE_API_TOKEN:?Set CLOUDFLARE_API_TOKEN (Cloudflare dashboard -> My Profile -> API Tokens)}"

echo "== 1/6 installing wrangler"
npm install --no-audit --no-fund --silent

echo "== 2/6 generating bundled schema"
node scripts/gen-schema.mjs

echo "== 3/6 secrets"
if [ ! -f .secrets.local ]; then
  JWT_SECRET=$(node -e "console.log(require('node:crypto').randomBytes(32).toString('hex'))")
  ADMIN_TOKEN=$(node -e "console.log(require('node:crypto').randomBytes(24).toString('hex'))")
  umask 077
  printf 'JWT_SECRET=%s\nADMIN_TOKEN=%s\n' "$JWT_SECRET" "$ADMIN_TOKEN" > .secrets.local
  echo "   created .secrets.local (keep it; it is gitignored)"
fi
# shellcheck disable=SC1091
source .secrets.local

printf '%s' "$JWT_SECRET" | npx wrangler secret put JWT_SECRET >/dev/null
printf '%s' "$ADMIN_TOKEN" | npx wrangler secret put ADMIN_TOKEN >/dev/null
if [ -n "${FIREBASE_PROJECT_ID:-}" ]; then
  printf '%s' "$FIREBASE_PROJECT_ID" | npx wrangler secret put FIREBASE_PROJECT_ID >/dev/null
  echo "   FIREBASE_PROJECT_ID set: real Firebase token verification is ON"
else
  echo "   FIREBASE_PROJECT_ID not set: auth runs in dev mode (any token is accepted)."
  echo "   Set it before real users: FIREBASE_PROJECT_ID=xxx ./deploy.sh"
fi

echo "== 4/6 deploying"
npx wrangler deploy | tee /tmp/hero-deploy.out

URL=$(grep -oE 'https://[a-zA-Z0-9._-]+\.workers\.dev' /tmp/hero-deploy.out | head -1 || true)
if [ -z "$URL" ]; then
  echo "Could not read the deployed URL from wrangler output. Re-run with SEED_URL=https://... ./deploy.sh"
  URL="${SEED_URL:-}"
fi

if [ -n "$URL" ]; then
  echo "   first request boots the Durable Object, which applies migrations/*.sql"
  for i in $(seq 1 30); do curl -sf -m 3 "$URL/health" >/dev/null && break; sleep 1; done
  curl -s -m 5 "$URL/health" || true
  echo
  echo "== 5/6 seeding catalogue into $URL"
  node scripts/seed-catalogue.mjs --url "$URL" --token "$ADMIN_TOKEN" --episodes "${SEED_EPISODES:-3}" --episodes-series "${SEED_EPISODE_SERIES:-10}"
  echo "== 6/6 smoke test"
  node scripts/smoke.mjs --url "$URL" || echo "   smoke test reported a problem (see above)"
else
  echo "== 5/6 skipped seeding (no URL)"
fi

echo
echo "API:          ${URL:-<unknown>}"
echo "Admin token:  $ADMIN_TOKEN   (also in .secrets.local)"
echo "Health check: ${URL}/health"
