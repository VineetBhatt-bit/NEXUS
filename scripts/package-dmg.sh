#!/bin/bash
# Copyright (c) 2026 Vineet Bhatt
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/build-app.sh release
app="dist/NEXUS AI.app"
version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")"
archs="$(lipo -archs "$app/Contents/MacOS/NexusDesktop")"
variant=development
if [[ -n "${NEXUS_DEVELOPER_ID:-}" ]]; then
    codesign --force --timestamp --options runtime --entitlements packaging/entitlements.plist --sign "$NEXUS_DEVELOPER_ID" "$app"
    variant=developer-id
fi
codesign --verify --strict "$app"
stage="$(mktemp -d "${TMPDIR:-/tmp}/nexus-dmg.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/volume"
/usr/bin/ditto "$app" "$stage/volume/NEXUS AI.app"
ln -s /Applications "$stage/volume/Applications"
cp docs/INSTALLATION.md "$stage/volume/Installation.txt"
file="NEXUS-AI-$version-${archs// /-}-$variant.dmg"
hdiutil create -quiet -format UDZO -fs HFS+ -volname 'NEXUS AI' -srcfolder "$stage/volume" "$stage/$file"
if [[ "$variant" == developer-id ]]; then
    codesign --timestamp --sign "$NEXUS_DEVELOPER_ID" "$stage/$file"
    if [[ -n "${NEXUS_NOTARY_PROFILE:-}" ]]; then
        xcrun notarytool submit "$stage/$file" --keychain-profile "$NEXUS_NOTARY_PROFILE" --wait
        xcrun stapler staple "$stage/$file"
        xcrun stapler validate "$stage/$file"
        spctl --assess --type open --context context:primary-signature "$stage/$file"
    fi
fi
hdiutil verify -quiet "$stage/$file"
mv "$stage/$file" "dist/$file"
(cd dist && shasum -a 256 "$file" > "$file.sha256")
echo "Built dist/$file"
