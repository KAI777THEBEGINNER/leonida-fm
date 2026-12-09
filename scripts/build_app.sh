#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DERIVED_DATA="${DERIVED_DATA:-/tmp/gtaviradio-xcode-derived}"
PKG_CACHE="${PKG_CACHE:-/tmp/gtaviradio-pkg-cache}"
BUILD_DIR="$ROOT_DIR/build"
SPM_PKGS="${SPM_PKGS:-/tmp/gtaviradio-spm-pkgs}"

export HOME="${HOME_OVERRIDE:-/tmp/swift-home}"
export TMPDIR="${TMPDIR_OVERRIDE:-/tmp/swift-tmp}"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/tmp/clang-cache}"
export SWIFTPM_MODULECACHE_OVERRIDE="$CLANG_MODULE_CACHE_PATH"
mkdir -p "$HOME" "$TMPDIR" "$CLANG_MODULE_CACHE_PATH" "$DERIVED_DATA" "$PKG_CACHE" "$BUILD_DIR" "$SPM_PKGS"

echo "Generating Xcode project with xcodegen..."
xcodegen generate --spec "$ROOT_DIR/project.yml" --project "$ROOT_DIR"

echo "Building Leonida FM (Release)..."
xcodebuild \
  -project "$ROOT_DIR/GTAVIRadio.xcodeproj" \
  -scheme GTAVIRadio \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED_DATA" \
  -clonedSourcePackagesDirPath "$SPM_PKGS" \
  -packageCachePath "$PKG_CACHE" \
  -IDEPackageSupportDisableManifestSandbox=YES \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=YES \
  CLANG_MODULE_CACHE_PATH="$CLANG_MODULE_CACHE_PATH" \
  SWIFT_MODULE_CACHE_PATH="$CLANG_MODULE_CACHE_PATH" \
  OTHER_SWIFT_FLAGS="-disable-sandbox" \
  build

BUILT_APP="$DERIVED_DATA/Build/Products/Release/Leonida FM.app"
if [ ! -d "$BUILT_APP" ]; then
  echo "ERROR: Expected built app at $BUILT_APP" >&2
  exit 1
fi

rm -rf "$BUILD_DIR/GTAVIRadio.app" "$BUILD_DIR/VC Radio.app" "$BUILD_DIR/Leonida FM.app"
ditto "$BUILT_APP" "$BUILD_DIR/Leonida FM.app"

echo "Built app: $BUILD_DIR/Leonida FM.app"
du -sh "$BUILD_DIR/Leonida FM.app"
