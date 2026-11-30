#!/bin/sh
# Copyright (c) 2026 Vineet Bhatt
set -eu
cd "$(dirname "$0")/.."
work="$(mktemp -d "${TMPDIR:-/tmp}/nexus-inference.XXXXXX")"
trap 'rm -rf "$work"' EXIT
if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app/Contents/Developer ]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
xcrun swiftc -O -parse-as-library -swift-version 5 -module-cache-path "$work/modules" \
  Sources/NexusIntelligence/*.swift benchmarks/inference.swift -o "$work/nexus-inference-bench"
"$work/nexus-inference-bench" "${1:-20}"
