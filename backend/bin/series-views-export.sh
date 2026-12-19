#!/bin/bash
# Write the JSON that /stats/series-views.json serves and the most-watched page
# reads.
#
# The page fetches /stats/series-views.json and ranks what it gets back:
#   items[].seriesClicks      how many times that series page was opened
#   items[].seriesPageViews   how many times that series page was viewed
# Both numbers come from site_events, the table the site's own tracking writes
# (kind='series_click' carries seriesSlug; kind='view' carries the page path,
# whose /series/<slug>/ segment names the series).
#
# It is a cron job and not a route because the page asks for a static file: a
# reader never waits on the database, and the file is written to a temporary
# name and renamed, so a reader never sees half a file either.
#
# The file lives at /opt/herodrama/exports/series-views.json, outside the
# docroot. nginx serves it at /stats/series-views.json by an alias, which is why
# the URL is not a path you can find under the web root and why writing into the
# docroot would produce a file nothing serves.
#
# Install (hourly, at seventeen past - this is the line on the box):
#   17 * * * * /opt/herodrama/bin/series-views-export.sh >/dev/null 2>&1
#
# Usage: bin/series-views-export.sh [OUT]
#   OUT, else $SERIES_VIEWS_OUT, else /opt/herodrama/exports/series-views.json
#
# Unlike bin/run-smoke.sh this script is meant to read the live database, so it
# does load /etc/herodrama/herodrama.env. It only reads from the database and
# only writes the one JSON file.
set -euo pipefail

LIVE_ENV="${LIVE_ENV:-/etc/herodrama/herodrama.env}"
OUT="${1:-${SERIES_VIEWS_OUT:-/opt/herodrama/exports/series-views.json}}"

if [ -r "$LIVE_ENV" ]; then
  set -a
  # shellcheck disable=SC1090
  . "$LIVE_ENV"
  set +a
fi
: "${DB_NAME:?DB_NAME is not set: neither $LIVE_ENV nor the environment names a database}"

MYSQL_ARGS=(-h"${DB_HOST:-127.0.0.1}" -P"${DB_PORT:-3306}" -u"${DB_USER:-root}")
if [ -n "${DB_PASSWORD:-}" ]; then
  MYSQL_ARGS+=("-p${DB_PASSWORD}")
fi
q() { mysql "${MYSQL_ARGS[@]}" -N -B "$DB_NAME" -e "$1"; }

WORK=$(mktemp -d)
cleanup() { rm -rf "$WORK" "$OUT.tmp"; }
trap cleanup EXIT

q "SELECT seriesSlug, SUM(n) FROM site_events WHERE kind='series_click' AND seriesSlug IS NOT NULL AND seriesSlug<>'' GROUP BY seriesSlug" > "$WORK/clicks.tsv"
q "SELECT page, SUM(n) FROM site_events WHERE kind='view' GROUP BY page" > "$WORK/pages.tsv"

mkdir -p "$(dirname "$OUT")"
CLICKS_TSV="$WORK/clicks.tsv" PAGES_TSV="$WORK/pages.tsv" node --input-type=module - > "$OUT.tmp" <<'NODE'
import fs from 'node:fs';

const rows = (p) => fs.readFileSync(p, 'utf8').split('\n').filter((l) => l.length)
  .map((l) => { const i = l.indexOf('\t'); return [l.slice(0, i), l.slice(i + 1)]; });
const count = (v) => { const n = Number(v); return Number.isFinite(n) ? n : 0; };

const clicks = new Map();
for (const [slug, n] of rows(process.env.CLICKS_TSV)) clicks.set(slug, (clicks.get(slug) || 0) + count(n));

const views = new Map();
for (const [page, n] of rows(process.env.PAGES_TSV)) {
  const m = /\/series\/([^\/?#]+)/.exec(page || '');
  if (!m) continue;
  let slug = m[1];
  try { slug = decodeURIComponent(slug); } catch { /* keep the raw segment */ }
  views.set(slug, (views.get(slug) || 0) + count(n));
}

const slugs = new Set([...clicks.keys(), ...views.keys()]);
const items = [...slugs]
  .map((slug) => ({ slug, seriesClicks: clicks.get(slug) || 0, seriesPageViews: views.get(slug) || 0 }))
  .sort((a, b) => (b.seriesClicks - a.seriesClicks) || (b.seriesPageViews - a.seriesPageViews)
    || (a.slug < b.slug ? -1 : a.slug > b.slug ? 1 : 0));

process.stdout.write(JSON.stringify({ generatedAt: new Date().toISOString(), items }) + '\n');
NODE

chmod 644 "$OUT.tmp"
mv "$OUT.tmp" "$OUT"
echo "series-views: $(wc -c < "$OUT") bytes, $(grep -o '"slug"' "$OUT" | wc -l) series -> $OUT"
