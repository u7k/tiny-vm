#!/usr/bin/env bash
# Modified by tinyvm on 2026-12-07.
set -euo pipefail

CONFIG="${1:-release}"
SIGN_AND_NOTARIZE="${2:-dev}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="${OMNIWM_APP_NAME:-tinyvm}"
BUNDLE_ID="${OMNIWM_BUNDLE_ID:-com.uygurk.tinyvm}"
CANARY_TAG="${OMNIWM_CANARY_TAG:-}"
if [[ -n "$CANARY_TAG" && ! "$CANARY_TAG" =~ ^canary-[0-9]{8}-[0-9]{4}-[0-9]+-[0-9]+$ ]]; then
  echo "package-app: invalid Canary release tag" >&2
  exit 1
fi
case "$APP_NAME" in
  .|..|*/*)
    echo "package-app: the app name must be a single directory name" >&2
    exit 1
    ;;
esac
APP_DIR="$ROOT_DIR/dist/$APP_NAME.app"
if [[ "${3:-}" == "xcode" ]]; then
  : "${TARGET_TEMP_DIR:?}" "${TARGET_BUILD_DIR:?}"
  APP_DIR="$TARGET_TEMP_DIR/Packaged/$APP_NAME.app"
fi
GHOSTTY_LIBRARY_DIR="$("$ROOT_DIR/Scripts/ghostty-preflight.sh" print-library-dir)"
SWIFT_SCRATCH="$ROOT_DIR/.build"
SWIFT_BUILD_ARGS=(-c "$CONFIG" --arch arm64)

# Signing identity and notarization profile
SIGNING_IDENTITY="${OMNIWM_SIGNING_IDENTITY:-tinyvm Dev}"
NOTARIZE_PROFILE="${OMNIWM_NOTARIZE_PROFILE:-tinyvm-Notarize}"
ENTITLEMENTS="$ROOT_DIR/OmniWM.entitlements"

if [[ "${3:-}" == "xcode" ]]; then
  SWIFT_SCRATCH="$PROJECT_TEMP_DIR/SwiftPM"
  SWIFT_BUILD_ARGS+=(--scratch-path "$PROJECT_TEMP_DIR/SwiftPM")
else
  echo "Running release checks..."
  make -C "$ROOT_DIR" release-check
fi

"$ROOT_DIR/Scripts/ghostty-preflight.sh" verify

echo "Building OmniWM arm64 binary ($CONFIG)..."
LIBRARY_PATH="$GHOSTTY_LIBRARY_DIR${LIBRARY_PATH:+:$LIBRARY_PATH}" swift build "${SWIFT_BUILD_ARGS[@]}"
BUILD_DIR="$(LIBRARY_PATH="$GHOSTTY_LIBRARY_DIR${LIBRARY_PATH:+:$LIBRARY_PATH}" swift build "${SWIFT_BUILD_ARGS[@]}" --show-bin-path)"
EXECUTABLE="$BUILD_DIR/tinyvm"
CLI_EXECUTABLE="$BUILD_DIR/omniwmctl"

echo "Verifying arm64 binaries..."
lipo -info "$EXECUTABLE"
lipo -info "$CLI_EXECUTABLE"

echo "Packaging $APP_DIR"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp "$EXECUTABLE" "$APP_DIR/Contents/MacOS/tinyvm"
cp "$CLI_EXECUTABLE" "$APP_DIR/Contents/MacOS/omniwmctl"
cp "$ROOT_DIR/Info.plist" "$APP_DIR/Contents/Info.plist"
if command -v plutil >/dev/null 2>&1; then
  plutil -replace OMNIWMGitHash -string "$(git -C "$ROOT_DIR" rev-parse --short HEAD 2>/dev/null || echo SNAPSHOT)" "$APP_DIR/Contents/Info.plist"
  if [[ -n "$CANARY_TAG" ]]; then
    plutil -replace OMNIWMCanaryTag -string "$CANARY_TAG" "$APP_DIR/Contents/Info.plist"
  fi
  if [ "$APP_NAME" != "tinyvm" ] || [ "$BUNDLE_ID" != "com.uygurk.tinyvm" ]; then
    plutil -replace CFBundleIdentifier -string "$BUNDLE_ID" "$APP_DIR/Contents/Info.plist"
    plutil -replace CFBundleName -string "$APP_NAME" "$APP_DIR/Contents/Info.plist"
    plutil -replace CFBundleDisplayName -string "$APP_NAME" "$APP_DIR/Contents/Info.plist"
  fi
fi
xcrun actool "$ROOT_DIR/Resources/tinyvm.icon" \
  --compile "$APP_DIR/Contents/Resources" --platform macosx --target-device mac \
  --minimum-deployment-target 27.0 --app-icon tinyvm \
  --output-partial-info-plist "$BUILD_DIR/tinyvm-icon-info.plist"
mkdir -p "$APP_DIR/Contents/Resources/Licenses"
cp "$ROOT_DIR/Sources/OmniWMLuau/LICENSE.txt" "$APP_DIR/Contents/Resources/Licenses/Luau-LICENSE.txt"
cp "$ROOT_DIR/Sources/OmniWMLuau/lua_LICENSE.txt" "$APP_DIR/Contents/Resources/Licenses/Lua-LICENSE.txt"
cp "$ROOT_DIR/Resources/Licenses/"*.txt "$APP_DIR/Contents/Resources/Licenses/"
# SwiftPM can retain removed top-level artwork in incremental builds. Keep nested widget assets.
/usr/bin/rsync -a --include='en.lproj/' --exclude='*.lproj/' \
  --exclude='/Contents/Resources/*.jpg' --exclude='/Contents/Resources/*.png' --exclude='/Contents/Resources/*.pdf' \
  "$BUILD_DIR/tinyvm_OmniWM.bundle/" "$APP_DIR/Contents/Resources/tinyvm_OmniWM.bundle/"
mkdir -p "$APP_DIR/Contents/Frameworks"
SPARKLE="$APP_DIR/Contents/Frameworks/Sparkle.framework"
/usr/bin/rsync -a --exclude='Headers' --exclude='PrivateHeaders' --exclude='Modules' \
  --include='Base.lproj/' --include='en.lproj/' --exclude='*.lproj/' \
  "$BUILD_DIR/Sparkle.framework/" "$SPARKLE/"
cp "$SWIFT_SCRATCH/artifacts/sparkle/Sparkle/LICENSE" "$APP_DIR/Contents/Resources/Licenses/Sparkle.txt"
cp "$BUILD_DIR/libOmniWMNowPlaying.dylib" "$APP_DIR/Contents/Frameworks/libOmniWMNowPlaying.dylib"
python3 "$ROOT_DIR/Scripts/localization.py" package \
  --bundle "$APP_DIR/Contents/Resources/tinyvm_OmniWM.bundle" --app "$APP_DIR"

if command -v plutil >/dev/null 2>&1; then
  plutil -lint "$APP_DIR/Contents/Info.plist" >/dev/null
fi

sign_sparkle() {
  local version="$SPARKLE/Versions/Current"
  for component in "$version"/XPCServices/*.xpc "$version/Autoupdate" "$version/Updater.app" "$SPARKLE"; do
    codesign --force --options runtime --sign "$@" "$component"
  done
}

if [ "$SIGN_AND_NOTARIZE" = "true" ]; then
  sign_sparkle "$SIGNING_IDENTITY" --timestamp
  echo "Signing $APP_DIR with hardened runtime..."
  codesign --force --options runtime --sign "$SIGNING_IDENTITY" --timestamp "$APP_DIR/Contents/Frameworks/libOmniWMNowPlaying.dylib"
  codesign --force --options runtime --sign "$SIGNING_IDENTITY" --timestamp "$APP_DIR/Contents/MacOS/omniwmctl"
  codesign --force --options runtime --entitlements "$ENTITLEMENTS" --sign "$SIGNING_IDENTITY" --timestamp "$APP_DIR/Contents/MacOS/tinyvm"
  codesign --force --options runtime --entitlements "$ENTITLEMENTS" --sign "$SIGNING_IDENTITY" --timestamp "$APP_DIR"

  echo "Verifying signature..."
  codesign --verify --verbose "$APP_DIR"

  echo "Creating ZIP for notarization..."
  ZIP_PATH="$ROOT_DIR/dist/OmniWM.zip"
  rm -f "$ZIP_PATH"
  ditto -c -k --keepParent "$APP_DIR" "$ZIP_PATH"

  echo "Submitting for notarization (this may take a few minutes)..."
  xcrun notarytool submit "$ZIP_PATH" --keychain-profile "$NOTARIZE_PROFILE" --wait --timeout "${OMNIWM_NOTARIZE_TIMEOUT:-30m}"

  echo "Stapling notarization ticket..."
  xcrun stapler staple "$APP_DIR"

  echo "Verifying notarization..."
  spctl --assess --verbose=2 "$APP_DIR"

  echo "Checking distribution readiness..."
  syspolicy_check distribution "$APP_DIR"

  rm -f "$ZIP_PATH"
  echo "Done! $APP_DIR is signed and notarized."
elif [ "$SIGN_AND_NOTARIZE" = "dev" ]; then
  LOCAL_IDENTITY="$(git -C "$ROOT_DIR" config --local --get tinyvm.signingIdentity || true)"
  if [[ -z "${OMNIWM_SIGNING_IDENTITY:-}" && -n "$LOCAL_IDENTITY" ]]; then
    IDENTITY="$LOCAL_IDENTITY"
  elif security find-identity -v -p codesigning | grep -qF "$SIGNING_IDENTITY"; then
    IDENTITY="$SIGNING_IDENTITY"
  else
    IDENTITY="-"
    echo "No '$SIGNING_IDENTITY' certificate found; using ad-hoc signing. macOS may request permissions again after rebuilding." >&2
  fi
  sign_sparkle "$IDENTITY"
  echo "Signing $APP_DIR for development (identity: $IDENTITY)..."
  codesign --force --sign "$IDENTITY" "$APP_DIR/Contents/Frameworks/libOmniWMNowPlaying.dylib"
  codesign --force --sign "$IDENTITY" "$APP_DIR/Contents/MacOS/omniwmctl"
  codesign --force --entitlements "$ENTITLEMENTS" --sign "$IDENTITY" "$APP_DIR/Contents/MacOS/tinyvm"
  codesign --force --entitlements "$ENTITLEMENTS" --sign "$IDENTITY" "$APP_DIR"
  codesign --verify --verbose "$APP_DIR"
  echo "Done. Launch with 'open $APP_DIR' so LaunchServices assigns the app identity."
else
  echo "Done. Open $APP_DIR to grant Accessibility permissions."
  echo "Note: App is not signed. Run with 'release true' to sign and notarize."
fi

if [[ "${3:-}" == "xcode" ]]; then
  /usr/bin/rsync -a --delete "$APP_DIR/" "$TARGET_BUILD_DIR/$APP_NAME.app/"
fi
