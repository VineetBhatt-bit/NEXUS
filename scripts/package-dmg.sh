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
    codesign --force --timestamp --options runtime --entitlements packaging/entitlements.plist \
        --sign "$NEXUS_DEVELOPER_ID" "$app"
    variant=signed-unnotarized
fi
codesign --verify --strict "$app"
stage="$(mktemp -d "${TMPDIR:-/tmp}/nexus-dmg.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/volume"
/usr/bin/ditto "$app" "$stage/volume/NEXUS AI.app"
ln -s /Applications "$stage/volume/Applications"
cp docs/INSTALLATION.md "$stage/volume/Installation.txt"
cp LICENSE "$stage/volume/LICENSE"
cp "$app/Contents/Resources/SOURCE.txt" "$stage/volume/SOURCE.txt"
image="$stage/installer.dmg"
hdiutil create -quiet -format UDZO -fs HFS+ -volname 'NEXUS AI' -srcfolder "$stage/volume" "$image"
if [[ "$variant" == signed-unnotarized ]]; then
    codesign --timestamp --sign "$NEXUS_DEVELOPER_ID" "$image"
    if [[ -n "${NEXUS_NOTARY_PROFILE:-}" ]]; then
        # Keep notarytool's output, with its submission id, when it fails or is not accepted.
        if ! xcrun notarytool submit "$image" --keychain-profile "$NEXUS_NOTARY_PROFILE" \
            --wait --output-format json > "$stage/notary.json"; then
            cat "$stage/notary.json" >&2
            exit 1
        fi
        notary_status="$(plutil -extract status raw "$stage/notary.json")"
        if [[ "$notary_status" != Accepted ]]; then
            echo "Notarization returned $notary_status:" >&2
            cat "$stage/notary.json" >&2
            exit 1
        fi
        xcrun stapler staple "$image"
        xcrun stapler validate "$image"
        spctl --assess --type open --context context:primary-signature "$image"
        variant=notarized
    fi
fi
hdiutil verify -quiet "$image"
file="NEXUS-AI-$version-${archs// /-}-$variant.dmg"
mv "$image" "dist/$file"
(cd dist && shasum -a 256 "$file" > "$file.sha256")
echo "Built dist/$file"
