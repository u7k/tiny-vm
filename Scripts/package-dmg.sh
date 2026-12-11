#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

: "${OMNIWM_SIGNING_IDENTITY:?Set OMNIWM_SIGNING_IDENTITY to your Developer ID Application identity}"
profile="${OMNIWM_NOTARIZE_PROFILE:-tinyvm-Notarize}"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
output="dist/v$version"
if [[ -e "$output" ]]; then
    echo "Release directory already exists: $output" >&2
    exit 1
fi

Scripts/package-app.sh release true
tools=.build/artifacts/sparkle/Sparkle/bin
account=com.uygurk.tinyvm
if [[ "$("$tools/generate_keys" --account "$account" -p)" != "$(plutil -extract SUPublicEDKey raw Info.plist)" ]]; then
    echo "The Sparkle signing key does not match Info.plist." >&2
    exit 1
fi

stage=$(mktemp -d dist/.dmg.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/volume" "$stage/assets"
ditto dist/tinyvm.app "$stage/volume/tinyvm.app"
ln -s /Applications "$stage/volume/Applications"
image="$stage/assets/tinyvm-$version.dmg"
hdiutil create -volname tinyvm -srcfolder "$stage/volume" -format UDZO "$image"
codesign --timestamp --sign "$OMNIWM_SIGNING_IDENTITY" "$image"
xcrun notarytool submit "$image" --keychain-profile "$profile" --wait
xcrun stapler staple "$image"
xcrun stapler validate "$image"
"$tools/generate_appcast" --account "$account" --maximum-deltas 0 \
    --download-url-prefix "https://github.com/u7k/tinyvm/releases/download/v$version/" "$stage/assets"
grep -q 'sparkle:edSignature=' "$stage/assets/appcast.xml"
mv "$stage/assets" "$output"
echo "Attach $output/tinyvm-$version.dmg and $output/appcast.xml to the v$version GitHub release."
