#!/usr/bin/env bash
# Local end-to-end verification: boots the Worker with wrangler dev on a fresh
# database, runs the app's own 57-case suite against it, seeds the catalogue and
# prints real endpoint responses.
set -euo pipefail
cd "$(dirname "$0")"
PORT="${PORT:-8787}"
ADMIN_TOKEN=test-admin-token-123
rm -rf .wrangler/state
npx wrangler dev --port "$PORT" --ip 127.0.0.1 \
  --var "ADMIN_TOKEN:$ADMIN_TOKEN" --var JWT_SECRET:test-jwt-secret-123 --var FIREBASE_AUTH_DEV:1 \
  > /tmp/hero-worker.log 2>&1 &
WPID=$!
trap 'kill $WPID 2>/dev/null || true' EXIT
for i in $(seq 1 60); do curl -sf -m 2 "http://127.0.0.1:$PORT/health" >/dev/null && break; sleep 1; done
echo "== suite"
TEST_BASE_URL="http://127.0.0.1:$PORT" node test/run-tests.mjs
echo "== seed"
node scripts/seed-catalogue.mjs --url "http://127.0.0.1:$PORT" --token "$ADMIN_TOKEN" --episodes 3 --episodes-series 3
echo "== smoke"
node scripts/smoke.mjs --url "http://127.0.0.1:$PORT"
