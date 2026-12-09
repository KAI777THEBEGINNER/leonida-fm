#!/usr/bin/env bash
set -euo pipefail

# Leonida FM — iOS build / install / library-sync helper.
#
#   scripts/build_ios.sh                     # build for the iOS Simulator (unsigned)
#   scripts/build_ios.sh --simulator         # same as above
#   scripts/build_ios.sh --device            # signed generic iOS device build -> build/Leonida FM iOS.app
#   scripts/build_ios.sh --install <UDID>    # device build + install + launch
#   scripts/build_ios.sh --sync-library <UDID>  # push "GTA VI 电台" into the app's Documents container
#
# No Apple Team ID is hardcoded: `--device` takes it from IOS_DEVELOPMENT_TEAM, otherwise it is
# resolved at runtime from the locally installed Apple Development identity.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCHEME="LeonidaFMiOS"
PROJECT="$ROOT_DIR/GTAVIRadio.xcodeproj"
BUILD_DIR="$ROOT_DIR/build"
DERIVED_DATA="${IOS_DERIVED_DATA:-/tmp/gtaviradio-ios-derived}"
DERIVED_DATA_DEVICE="${IOS_DERIVED_DATA_DEVICE:-/tmp/gtaviradio-ios-device-derived}"
PKG_CACHE="${PKG_CACHE:-/tmp/gtaviradio-pkg-cache}"
SPM_CLONES="${SPM_CLONES:-/tmp/gtaviradio-spm-pkgs}"

# Sandboxed SwiftPM/Clang scratch dirs. These are path overrides only, never identity state.
export TMPDIR="${TMPDIR_OVERRIDE:-/tmp/swift-tmp}"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/tmp/clang-cache}"
export SWIFTPM_MODULECACHE_OVERRIDE="$CLANG_MODULE_CACHE_PATH"
mkdir -p "$TMPDIR" "$CLANG_MODULE_CACHE_PATH" "$DERIVED_DATA" "$DERIVED_DATA_DEVICE" "$PKG_CACHE" "$BUILD_DIR"

# NOTE: $HOME is deliberately left alone here. Real-device builds (`--device`, `--install`,
# and `--sync-library`, which builds first) need the user's real HOME for Xcode accounts,
# provisioning profiles and CoreDevice pairings. Only `--simulator` redirects HOME below.

BUNDLE_ID="${IOS_BUNDLE_ID:-local.leonidafm.ios}"

usage() {
  sed -n '/^# Leonida FM/,/^# resolved at runtime/p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

resolve_team_id() {
  if [ -n "${IOS_DEVELOPMENT_TEAM:-}" ]; then
    printf '%s\n' "$IOS_DEVELOPMENT_TEAM"
    return 0
  fi

  local names name subject team
  names="$(security find-identity -v -p codesigning 2>/dev/null \
    | sed -n 's/^ *[0-9]*) [0-9A-Fa-f]* "\(.*\)"$/\1/p')"
  [ -n "$names" ] || return 1

  while IFS= read -r name; do
    [ -n "$name" ] || continue
    subject="$(security find-certificate -c "$name" -p 2>/dev/null \
      | openssl x509 -noout -subject 2>/dev/null)"

    # Apple Development certificates carry the team id in OU; fall back to the
    # parenthesised suffix of the common name ("Apple Development: Name (TEAMID)").
    team="$(printf '%s\n' "$subject" | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p' | head -1)"
    if [ -z "$team" ]; then
      team="$(printf '%s\n' "$subject" | sed -n 's/.*(\([A-Z0-9]\{10\}\))[^)]*$/\1/p' | head -1)"
    fi

    if [ -n "$team" ]; then
      printf '%s\n' "$team"
      return 0
    fi
  done <<< "$names"

  return 1
}

generate_project() {
  echo "Generating Xcode project with xcodegen..."
  xcodegen generate --spec "$ROOT_DIR/project.yml" --project "$ROOT_DIR"
}

build_simulator() {
  # Simulator builds never touch signing state, so a throwaway HOME keeps SwiftPM/clang
  # sandboxes happy without polluting the user's Library folder.
  export HOME="${HOME_OVERRIDE:-/tmp/swift-home}"
  mkdir -p "$HOME"
  generate_project
  echo "Building Leonida FM for iOS Simulator (unsigned)..."
  xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration Debug \
    -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath "$DERIVED_DATA" \
    -clonedSourcePackagesDirPath "$SPM_CLONES" \
    -packageCachePath "$PKG_CACHE" \
    -IDEPackageSupportDisableManifestSandbox=YES \
    CODE_SIGNING_ALLOWED=NO \
    CLANG_MODULE_CACHE_PATH="$CLANG_MODULE_CACHE_PATH" \
    SWIFT_MODULE_CACHE_PATH="$CLANG_MODULE_CACHE_PATH" \
    OTHER_SWIFT_FLAGS="-disable-sandbox" \
    build

  local built_app="$DERIVED_DATA/Build/Products/Debug-iphonesimulator/Leonida FM.app"
  if [ ! -d "$built_app" ]; then
    echo "ERROR: Expected simulator app at $built_app" >&2
    exit 1
  fi
  echo "Simulator app: $built_app"
}

build_device() {
  local team_id
  if ! team_id="$(resolve_team_id)"; then
    echo "ERROR: No Apple Development signing identity found." >&2
    echo "Install a development certificate in Xcode, or export IOS_DEVELOPMENT_TEAM=<TEAM_ID>." >&2
    exit 1
  fi
  echo "Using development team: $team_id"

  generate_project
  echo "Building Leonida FM for iOS device (Release, signed)..."
  xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "$DERIVED_DATA_DEVICE" \
    -clonedSourcePackagesDirPath "$SPM_CLONES" \
    -packageCachePath "$PKG_CACHE" \
    -IDEPackageSupportDisableManifestSandbox=YES \
    DEVELOPMENT_TEAM="$team_id" \
    PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
    -allowProvisioningUpdates \
    CLANG_MODULE_CACHE_PATH="$CLANG_MODULE_CACHE_PATH" \
    SWIFT_MODULE_CACHE_PATH="$CLANG_MODULE_CACHE_PATH" \
    OTHER_SWIFT_FLAGS="-disable-sandbox" \
    build

  local built_app="$DERIVED_DATA_DEVICE/Build/Products/Release-iphoneos/Leonida FM.app"
  if [ ! -d "$built_app" ]; then
    echo "ERROR: Expected device app at $built_app" >&2
    exit 1
  fi

  rm -rf "$BUILD_DIR/Leonida FM iOS.app"
  ditto "$built_app" "$BUILD_DIR/Leonida FM iOS.app"
  echo "Built app: $BUILD_DIR/Leonida FM iOS.app"
  du -sh "$BUILD_DIR/Leonida FM iOS.app"
}

require_udid() {
  if [ -z "${1:-}" ]; then
    echo "ERROR: This mode needs a device UDID (find it with 'xcrun devicectl list devices')." >&2
    exit 1
  fi
}

install_on_device() {
  local udid="$1"
  require_udid "$udid"
  build_device
  echo "Installing on $udid..."
  xcrun devicectl device install app --device "$udid" "$BUILD_DIR/Leonida FM iOS.app"
  echo "Launching $BUNDLE_ID..."
  xcrun devicectl device process launch --device "$udid" "$BUNDLE_ID"
}

sync_library() {
  local udid="$1"
  require_udid "$udid"
  local source_library="$ROOT_DIR/GTA VI 电台"
  if [ ! -d "$source_library" ]; then
    echo "ERROR: Local library folder not found: $source_library" >&2
    exit 1
  fi

  echo "Copying 'GTA VI 电台' into the app Documents container on $udid..."
  echo "(this is several GB of audio; expect several minutes)"
  xcrun devicectl device copy to \
    --device "$udid" \
    --domain-type appDataContainer \
    --domain-identifier "$BUNDLE_ID" \
    --source "$source_library" \
    --destination "Documents/GTA VI 电台"
  echo "Library copied. The app auto-discovers the folder on next launch or Reload Library."
}

MODE="--simulator"
UDID=""
while [ $# -gt 0 ]; do
  case "$1" in
    --simulator)
      MODE="--simulator"
      ;;
    --device)
      MODE="--device"
      ;;
    --install)
      MODE="--install"
      UDID="${2:-}"
      shift || true
      ;;
    --sync-library)
      MODE="--sync-library"
      UDID="${2:-}"
      shift || true
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "ERROR: Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
  shift || true
done

case "$MODE" in
  --simulator) build_simulator ;;
  --device) build_device ;;
  --install) install_on_device "$UDID" ;;
  --sync-library) sync_library "$UDID" ;;
esac
