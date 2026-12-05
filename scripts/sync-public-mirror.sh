#!/usr/bin/env bash
# Publish the clean app tree to the public mirror repo.
#
# The mirror (alltarikalal-debug/hero-drama-app-public) is what CI builds run in:
# GitHub Actions is free on public repos. It carries the current tree only, no
# history, and never any signing material or private config.
#
# Usage:
#   scripts/sync-public-mirror.sh            # build the tree, scan it, push it
#   DRY_RUN=1 scripts/sync-public-mirror.sh  # build and scan, do not push
#
# Auth: set GIT_ASKPASS to a helper that prints the GitHub token (as for any
# other push to this repo). The token is never read or written by this script.
#
# Run this only when a CI run is needed (an emulator QA run or the final build),
# not on every commit.
#
# Every push is ONE ORPHAN COMMIT. The work tree is copied into a fresh git
# repo, committed once, and force-pushed, so the mirror branch has a single
# commit with no parent. Consequences, because this has already cost time:
#   - no mirror sha is ever an ancestor of a later mirror sha. A mirror branch
#     that "lost" its history did not get rebased; it was rebuilt.
#   - a mirror sha is not comparable to a private sha. Tie the two together by
#     tree hash, which the script prints, never by ancestry or by sha prefix.
#   - any branch that a CI workflow runs on must be republished this way after
#     every private commit, and the previous mirror sha is then unreachable.
set -euo pipefail

SRC_REF="${SRC_REF:-origin/app-1.1}"
MIRROR_URL="${MIRROR_URL:-https://github.com/alltarikalal-debug/hero-drama-app-public.git}"
WORK="$(mktemp -d /tmp/mirror.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

cd "$(git rev-parse --show-toplevel)"
git fetch -q origin "${SRC_REF#origin/}"
SRC_SHA="$(git rev-parse --short "$SRC_REF")"
git archive "$SRC_REF" | tar -x -C "$WORK"

# ---- exclusion list -------------------------------------------------------
# Everything removed here must stay out of the public mirror. Add to this list,
# never around it.
EXCLUDE=(
  "scripts/sync-public-mirror.sh"                    # holds the scan patterns, not for CI
  "agent-workspace"                                  # Muse's workspace, not needed for CI
  "backend/data/app.db"                              # local SQLite data
  "backend/data/app.db-wal"
  "backend/data/app.db-shm"
  "short-drama-mobile/android/key.properties"        # signing passwords
  "short-drama-mobile/android/app/hero-release.jks"  # release keystore
  "short-drama-mobile/art_transport"                 # art held out of the pack decode, not for the build; b64 text trips the scan
)
for path in "${EXCLUDE[@]}"; do
  rm -rf "${WORK:?}/$path"
done
# Belt and braces: no signing material or database files anywhere, whatever the
# tree grows into.
find "$WORK" -type f \( -name '*.jks' -o -name '*.keystore' -o -name 'key.properties' \
  -o -name '.env' -o -name '*.pem' -o -name '*.p12' -o -name '*.db' -o -name '*.db-wal' \
  -o -name '*.db-shm' \) -print -delete

# Art delivered as base64 text next to the pack paths is the real art: each
# .b64 is decoded over the placeholder .webp it replaces and then removed, so
# the pack tree holds only real .webp files. Decoding wins on purpose - the
# .b64 is the newer encode and is smaller than the file it replaces.
while IFS= read -r -d '' b64; do
  webp="${b64%.b64}"   # foo.webp.b64 -> foo.webp
  if ! base64 -d "$b64" > "$webp" 2>/dev/null; then
    echo "sync-public-mirror: cannot decode $b64" >&2
    exit 1
  fi
  if [ "$(head -c 4 "$webp")" != "RIFF" ]; then
    echo "sync-public-mirror: $b64 did not decode to WebP" >&2
    exit 1
  fi
  rm -f "$b64"
done < <(find "$WORK/short-drama-mobile/assets/characters/pack" -type f -name '*.b64' -print0)

# Real Firebase config out, placeholder in. The google-services Gradle plugin
# needs the file to exist; the placeholder has fake ids and the real package
# name, which is enough for a QA build.
cat > "$WORK/short-drama-mobile/android/app/google-services.json" <<'JSON'
{
  "project_info": {
    "project_number": "000000000000",
    "project_id": "hero-drama-qa",
    "storage_bucket": "hero-drama-qa.appspot.com"
  },
  "client": [
    {
      "client_info": {
        "mobilesdk_app_id": "1:000000000000:android:0000000000000000000000",
        "android_client_info": { "package_name": "com.shortdrama.watch" }
      },
      "oauth_client": [],
      "api_key": [ { "current_key": "AIzaSyPLACEHOLDER00000000000000000000000" } ],
      "services": { "appinvite_service": { "other_platform_oauth_client": [] } }
    }
  ],
  "configuration_version": "1"
}
JSON

# ---- secret scan ----------------------------------------------------------
# Aborts the push if anything that looks like a live credential is in the tree.
# Prints file names only, never the matching text.
PATTERNS='AIza[0-9A-Za-z_-]{30,}|ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-[A-Za-z0-9]{20,}|xox[baprs]-|AKIA[0-9A-Z]{16}|BEGIN [A-Z ]*PRIVATE KEY|storePassword[[:space:]]*=[[:space:]]*[^ ]|keyPassword[[:space:]]*=[[:space:]]*[^ ]'
hits="$(grep -rIl -E "$PATTERNS" "$WORK" 2>/dev/null || true)"
# The placeholder key and the documented example file are expected to match.
# The two build workflows name the signing secrets and write key.properties from
# them at build time; they carry no values.
hits="$(printf '%s\n' "$hits" | grep -v -e 'android/app/google-services.json$' -e 'key.properties.example$' -e '/\.github/workflows/aab.yml$' -e '/\.github/workflows/apk.yml$' || true)"
if [ -n "${hits// /}" ]; then
  echo "SECRET SCAN FAILED - not pushing. Files:"
  printf '%s\n' "$hits"
  exit 1
fi
echo "secret scan: clean"

if [ "${DRY_RUN:-0}" = "1" ]; then
  echo "dry run: tree at $WORK (kept until exit), not pushing"
  exit 0
fi

# ---- publish --------------------------------------------------------------
cd "$WORK"
git init -q -b main .
git -c user.name="Hero Dev" -c user.email="dev@hero.local" add -A
git -c user.name="Hero Dev" -c user.email="dev@hero.local" add -f short-drama-mobile/android/app/google-services.json
git -c user.name="Hero Dev" -c user.email="dev@hero.local" commit -q -m "Hero Drama app source (clean mirror, no history)

Mirror of alltarikalal-debug/hero-drama-app ${SRC_REF} at ${SRC_SHA}. Tree only, no history. No signing material, no private config, no local data."
GIT_TERMINAL_PROMPT=0 git push -f "$MIRROR_URL" main
echo "pushed ${SRC_REF} to $MIRROR_URL"
