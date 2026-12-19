#!/bin/bash
# Canonical runner for backend/test/mysql-smoke.mjs.
#
# That suite drops every table in the database it is pointed at. This runner
# only ever points it at a throwaway database, and it refuses to run when it
# is handed the production name.
#
# It deliberately does NOT source /etc/herodrama/herodrama.env. That file
# carries the production DB_NAME, and sourcing it into a smoke run is exactly
# how the production catalogue was reset on 2026-12-19 at 12:37.
#
# Usage:  bin/run-smoke.sh            (database: hero_drama_test_smoke)
#         DB_NAME=hero_drama_test_2 bin/run-smoke.sh
set -euo pipefail

LIVE_ENV=/etc/herodrama/herodrama.env
BACKEND=/opt/herodrama/current/backend
PW_FILE=/root/.herodrama-smoke.pw

DB_NAME="${DB_NAME:-hero_drama_test_smoke}"
DB_HOST="${DB_HOST:-127.0.0.1}"
DB_PORT="${DB_PORT:-3306}"
DB_USER="${DB_USER:-root}"

# Refusal 1: only a throwaway database may be named.
case "$DB_NAME" in
  *test*|*smoke*|*scratch*|*ci*) ;;
  *) echo "REFUSED: DB_NAME=\"$DB_NAME\" is not a test database. This runner only resets a throwaway database." >&2; exit 2 ;;
esac
case "$DB_NAME" in
  herodrama_app|herodrama|mysql|information_schema|performance_schema|sys)
    echo "REFUSED: DB_NAME=\"$DB_NAME\" is a protected database." >&2; exit 2 ;;
esac

# Refusal 2: refuse when the live env has leaked into this shell.
if [ -r "$LIVE_ENV" ]; then
  live_name=$(grep -E '^[[:space:]]*DB_NAME[[:space:]]*=' "$LIVE_ENV" | head -1 | cut -d= -f2- | tr -d '"' | tr -d '[:space:]')
  if [ -n "$live_name" ] && [ "$live_name" = "$DB_NAME" ]; then
    echo "REFUSED: DB_NAME=\"$DB_NAME\" is the production database named in $LIVE_ENV." >&2
    echo "          The live env must never be sourced into a smoke run. Unset it and re-run." >&2
    exit 2
  fi
fi

if [ -z "${DB_PASSWORD:-}" ]; then
  if [ -r "$PW_FILE" ]; then
    DB_PASSWORD=$(cat "$PW_FILE")
  else
    echo "REFUSED: no DB_PASSWORD in the environment and $PW_FILE is not readable." >&2
    exit 2
  fi
fi

export DB_HOST DB_PORT DB_USER DB_PASSWORD DB_NAME

# Refusal 3: say which database is about to be reset, before it is touched.
echo "smoke run: database \"$DB_NAME\" on $DB_HOST:$DB_PORT as $DB_USER"
echo "the suite will drop every table in \"$DB_NAME\" and rebuild it from migrations"

mysql -h"$DB_HOST" -P"$DB_PORT" -u"$DB_USER" -p"$DB_PASSWORD" \
  -e "CREATE DATABASE IF NOT EXISTS \`$DB_NAME\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci" 2>/dev/null

cd "$BACKEND"
exec node test/mysql-smoke.mjs
