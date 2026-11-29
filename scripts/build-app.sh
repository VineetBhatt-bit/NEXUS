#!/bin/bash
# Copyright (c) 2026 Vineet Bhatt
#
# Assembles an ad-hoc-signed "NEXUS AI.app" in dist/ from the SwiftPM build.
# The bundle carries packaging/Info.plist (bundle ID and the microphone,
# speech and screen usage descriptions macOS requires) and is signed with
# the hardened runtime and packaging/entitlements.plist.
#
# Ad-hoc signing is for local use only. It is not Developer ID signing and
# the result is not notarised.
#
# Usage: scripts/build-app.sh [release|debug]   (default: release)
set -euo pipefail
cd "$(dirname "$0")/.."

configuration="${1:-release}"
case "$configuration" in
    release | debug) ;;
    *)
        echo "Usage: scripts/build-app.sh [release|debug]" >&2
        exit 2
        ;;
esac

app="dist/NEXUS AI.app"
work="$(mktemp -d "${TMPDIR:-/tmp}/nexus-app.XXXXXX")"
trap 'rm -rf "$work"' EXIT

echo "==> Building NexusDesktop ($configuration, arm64)"
./scripts/swift.sh build --configuration "$configuration" --arch arm64 --product NexusDesktop
bin_dir="$(./scripts/swift.sh build --configuration "$configuration" --arch arm64 --show-bin-path)"

echo "==> Rendering the app icon from assets/mark.svg"
./scripts/swift.sh scripts/make-icon.swift assets/mark.svg "$work/Nexus.iconset"
iconutil --convert icns --output "$work/Nexus.icns" "$work/Nexus.iconset"

echo "==> Assembling $app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_dir/NexusDesktop" "$app/Contents/MacOS/NexusDesktop"
cp packaging/Info.plist "$app/Contents/Info.plist"
cp "$work/Nexus.icns" "$app/Contents/Resources/Nexus.icns"
plutil -lint "$app/Contents/Info.plist"

echo "==> Signing ad hoc with the hardened runtime"
codesign --force --options runtime --timestamp=none \
    --entitlements packaging/entitlements.plist \
    --sign - "$app"
codesign --verify --strict --verbose=2 "$app"

echo "Built $app"
