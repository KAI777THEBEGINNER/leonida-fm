#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${1:-1.1.0}"
SKIP_BUILD="${2:-}"
BUILD_DIR="$ROOT_DIR/build"
APP_PATH="$BUILD_DIR/Leonida FM.app"
DMG_NAME="Leonida-FM-${VERSION}.dmg"
DMG_PATH="$BUILD_DIR/$DMG_NAME"
STAGE_DIR="${STAGE_DIR:-/tmp/leonida-fm-dmg-stage}"

if [ "$SKIP_BUILD" != "--skip-build" ]; then
  bash "$ROOT_DIR/scripts/build_app.sh"
fi

if [ ! -d "$APP_PATH" ]; then
  echo "ERROR: Missing app bundle at $APP_PATH" >&2
  exit 1
fi

echo "Verifying code signature..."
codesign --verify --deep --strict "$APP_PATH"

echo "Staging DMG contents..."
rm -rf "$STAGE_DIR" "$DMG_PATH"
mkdir -p "$STAGE_DIR"
ditto "$APP_PATH" "$STAGE_DIR/Leonida FM.app"
ln -s /Applications "$STAGE_DIR/Applications"

echo "Creating compressed DMG at $DMG_PATH..."
hdiutil create \
  -volname "Leonida FM" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  -imagekey zlib-level=9 \
  "$DMG_PATH"

rm -rf "$STAGE_DIR"

echo "DMG ready: $DMG_PATH"
ls -lh "$DMG_PATH"
shasum -a 256 "$DMG_PATH"
