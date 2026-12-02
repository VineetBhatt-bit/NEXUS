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
# The bundle is assembled and signed in a temporary folder, then replaces the
# previous one, which is restored if the move fails. Its Resources hold the
# licence, copyright, notices and privacy statement, and SOURCE.txt, which
# names the public repository and the commit the app was built from.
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
bundle="$work/NEXUS AI.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
cp "$bin_dir/NexusDesktop" "$bundle/Contents/MacOS/NexusDesktop"
cp packaging/Info.plist "$bundle/Contents/Info.plist"
cp "$work/Nexus.icns" "$bundle/Contents/Resources/Nexus.icns"
cp LICENSE COPYRIGHT NOTICE THIRD_PARTY_LICENSES.md PRIVACY.md "$bundle/Contents/Resources/"
commit="$(git rev-parse HEAD 2>/dev/null || echo unknown)"
if [[ -n "$(git status --porcelain --untracked-files=no 2>/dev/null)" ]]; then
    commit="$commit, with uncommitted changes"
fi
cat > "$bundle/Contents/Resources/SOURCE.txt" <<SOURCE
NEXUS AI is free software under the GNU Affero General Public License,
version 3 only (see LICENSE). Its source code is published at
https://github.com/VineetBhatt-bit/NEXUS

This copy was built from commit $commit.
SOURCE
plutil -lint "$bundle/Contents/Info.plist"

echo "==> Signing ad hoc with the hardened runtime"
codesign --force --options runtime --timestamp=none \
    --entitlements packaging/entitlements.plist \
    --sign - "$bundle"
codesign --verify --strict --verbose=2 "$bundle"

mkdir -p dist
if [[ -e "$app" ]]; then
    mv "$app" "$work/previous.app"
fi
if ! mv "$bundle" "$app"; then
    if [[ -e "$work/previous.app" ]]; then
        mv "$work/previous.app" "$app"
    fi
    exit 1
fi
echo "Built $app"
