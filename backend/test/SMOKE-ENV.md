# Environment the MySQL smoke suite requires

`test/mysql-smoke.mjs` drops every table in the database it is pointed at and
rebuilds it from the migrations. It therefore requires an explicit environment
and refuses to run without one.

## Required

| Variable | Meaning |
| --- | --- |
| `DB_HOST` | server address, e.g. `127.0.0.1` |
| `DB_PORT` | port, e.g. `3306` |
| `DB_USER` | a user allowed to create and drop tables in the target database |
| `DB_PASSWORD` | that user's password |
| `DB_NAME` | a throwaway database, e.g. `hero_drama_test_smoke` |

`DB_NAME` must match `/(^|[_-])(test|smoke|scratch|ci)([_-]|$)/i`. Nothing is
defaulted: an unset `DB_NAME` is a refusal, not a fallback.

## Never

Do not source `/etc/herodrama/herodrama.env` into the process. That file names
the production database. On 2026-12-19 at 12:37 the suite ran with `DB_NAME`
inherited from it and reset `herodrama_app`.

## The three refusals

1. The suite refuses to start unless `DB_NAME` matches the test pattern, is not
   a protected name, and is not the name carried by `/etc/herodrama/herodrama.env`.
2. `bin/run-smoke.sh` refuses to source the live env: it reads the production
   name from that file only to compare against `DB_NAME` and refuse on a match.
   It never loads the file.
3. The suite prints the database name it is about to reset, and re-checks the
   connected database with `SELECT DATABASE()` before it drops anything.

## How to run

    /opt/herodrama/bin/run-smoke.sh
    DB_NAME=hero_drama_test_2 /opt/herodrama/bin/run-smoke.sh

The runner takes the password from `DB_PASSWORD`, or from
`/root/.herodrama-smoke.pw` (mode 0600, root only) when the variable is unset.
