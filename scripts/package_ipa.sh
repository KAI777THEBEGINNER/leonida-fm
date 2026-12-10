#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${1:-1.2.2}"
SCHEME="LeonidaFMiOS"
PROJECT="$ROOT_DIR/GTAVIRadio.xcodeproj"
BUILD_DIR="$ROOT_DIR/build"
DERIVED_DATA="${IOS_IPA_DERIVED_DATA:-/tmp/gtaviradio-ios-ipa-derived}"
PKG_CACHE="${PKG_CACHE:-/tmp/gtaviradio-pkg-cache}"
SPM_CLONES="${SPM_CLONES:-/tmp/gtaviradio-spm-pkgs}"
STAGE_DIR="${STAGE_DIR:-/tmp/leonida-fm-ipa-stage}"
IPA_NAME="Leonida-FM-${VERSION}-iOS-unsigned.ipa"
IPA_PATH="$BUILD_DIR/$IPA_NAME"

export HOME="${HOME_OVERRIDE:-/tmp/swift-home}"
export TMPDIR="${TMPDIR_OVERRIDE:-/tmp/swift-tmp}"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/tmp/clang-cache}"
export SWIFTPM_MODULECACHE_OVERRIDE="$CLANG_MODULE_CACHE_PATH"
mkdir -p "$HOME" "$TMPDIR" "$CLANG_MODULE_CACHE_PATH" "$DERIVED_DATA" "$PKG_CACHE" "$BUILD_DIR"

echo "Generating Xcode project with xcodegen..."
xcodegen generate --spec "$ROOT_DIR/project.yml" --project "$ROOT_DIR"

echo "Building Leonida FM for iOS device (Release, unsigned)..."
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$DERIVED_DATA" \
  -clonedSourcePackagesDirPath "$SPM_CLONES" \
  -packageCachePath "$PKG_CACHE" \
  -IDEPackageSupportDisableManifestSandbox=YES \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  CLANG_MODULE_CACHE_PATH="$CLANG_MODULE_CACHE_PATH" \
  SWIFT_MODULE_CACHE_PATH="$CLANG_MODULE_CACHE_PATH" \
  OTHER_SWIFT_FLAGS="-disable-sandbox" \
  build

BUILT_APP="$DERIVED_DATA/Build/Products/Release-iphoneos/Leonida FM.app"
if [ ! -d "$BUILT_APP" ]; then
  echo "ERROR: Expected unsigned iOS app at $BUILT_APP" >&2
  exit 1
fi

echo "Staging Payload at $STAGE_DIR..."
rm -rf "$STAGE_DIR" "$IPA_PATH"
mkdir -p "$STAGE_DIR/Payload"
ditto "$BUILT_APP" "$STAGE_DIR/Payload/Leonida FM.app"

if [ -e "$STAGE_DIR/Payload/Leonida FM.app/embedded.mobileprovision" ]; then
  echo "ERROR: embedded.mobileprovision must not exist in unsigned IPA" >&2
  exit 1
fi

echo "Creating unsigned IPA at $IPA_PATH..."
(
  cd "$STAGE_DIR"
  zip -r -9 -q "$IPA_PATH" Payload
)

rm -rf "$STAGE_DIR"

echo "IPA ready: $IPA_PATH"
ls -lh "$IPA_PATH"
shasum -a 256 "$IPA_PATH"
