#!/usr/bin/env bash
# Build the Flutter web app the admin dashboard's live preview dock serves.
#
# The dock loads /admin/preview/index.html and nothing in the tree produced it,
# so the dock has been showing an empty phone. This is the step that produces
# it, and it writes backend/public/admin/preview so the server serves it from
# the path the dock already asks for.
#
# Usage:
#   short-drama-mobile/scripts/build-admin-preview.sh
#   PREVIEW_API_BASE=https://your-server short-drama-mobile/scripts/build-admin-preview.sh
#
# PREVIEW_API_BASE is the API the preview talks to. Left unset, the build uses
# the same origin it is served from, so a series added in the dashboard shows in
# the phone - that is the whole point of the dock.
#
# BUILD_INFO.json is written next to index.html. The dock refuses to claim a
# preview is live without it, and shows the sha and build time so a stale
# preview reads as stale instead of as a bug.
set -euo pipefail

APP_DIR="$(cd "$(dirname "$0")/.." && pwd)"
REPO_DIR="$(cd "$APP_DIR/.." && pwd)"
OUT_DIR="$REPO_DIR/backend/public/admin/preview"
WEB_DIR="$APP_DIR/build/web"

cd "$APP_DIR"

VERSION="$(awk '/^version:/ {print $2; exit}' pubspec.yaml)"
SHA="$(git -C "$REPO_DIR" rev-parse --short HEAD 2>/dev/null || echo unknown)"
MODE="${PREVIEW_MODE:-release}"
API_BASE="${PREVIEW_API_BASE:-}"

echo "→ flutter pub get"
flutter pub get

# The preview exists to show what the dashboard does to the app, so the media it
# shows has to come from the server the dashboard is editing, not from the
# offline bundle. Without this the build carries assets/episodes (34 MB),
# assets/characters (27 MB) and assets/mock (6.7 MB) - the one thing a preview
# does not need - and the dock's phone plays the shipped library instead of the
# series that was just added.
MEDIA_BASE="${PREVIEW_API_BASE:-}"
echo "→ flutter build web ($MODE, base href /admin/preview/)"
# --no-wasm-dry-run: the wasm dry run is a lint that produces no artifact, and it
# doubles the build time on a single-core machine. Without it a release build
# here does not finish inside two minutes.
#
# PREVIEW_AUTH=true is what opens the guest path. auth_service.dart keeps the
# offline guest session behind `isMockMode || kPreviewAuth`, and this build sets
# a real API_BASE_URL, so isMockMode is false: without the define the dock's
# phone stops at onboarding and never reaches the library. It is a
# compile-time flag, so it has to be here rather than in the dashboard.
flutter build web "--$MODE" \
  --no-wasm-dry-run \
  --base-href /admin/preview/ \
  --dart-define=API_BASE_URL="$API_BASE" \
  --dart-define=MEDIA_CDN_BASE_URL="$MEDIA_BASE" \
  --dart-define=USE_REMOTE_API_URL=false \
  --dart-define=PREVIEW_AUTH=true

# The bundled media stays in the mobile build. For the preview it is dead weight
# that also hides a broken server path behind a local copy, so it is dropped
# after the build and the composition is printed rather than a single total.
for heavy in episodes characters mock; do
  if [ -d "$WEB_DIR/assets/assets/$heavy" ]; then
    rm -rf "$WEB_DIR/assets/assets/$heavy"
    echo "   dropped assets/$heavy from the preview build"
  fi
done

echo "→ BUILD_INFO.json"
cat > "$WEB_DIR/BUILD_INFO.json" <<JSON
{
  "commit": "$SHA",
  "builtAt": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "appVersion": "$VERSION",
  "mode": "$MODE",
  "apiBase": "${API_BASE:-same-origin}",
  "baseHref": "/admin/preview/"
}
JSON

echo "→ publishing to backend/public/admin/preview"
rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"
cp -R "$WEB_DIR"/. "$OUT_DIR"/

echo ""
echo "✅ Done."
echo "   preview: $OUT_DIR"
echo "   size:    $(du -sh "$OUT_DIR" | cut -f1) ($(find "$OUT_DIR" -type f | wc -l | tr -d ' ') files)"
echo "   what it is made of:"
du -sh "$OUT_DIR"/* 2>/dev/null | sort -h | sed 's/^/     /'
echo "   Open the dashboard and the dock will show this build's sha and time."
