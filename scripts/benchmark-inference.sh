#!/bin/sh
# Copyright (c) 2026 Vineet Bhatt
#
# Usage: benchmark-inference.sh [trials]   run the live benchmark (needs a running Ollama)
#        benchmark-inference.sh --check    only compile it, to catch a benchmark that no longer builds
set -eu
cd "$(dirname "$0")/.."
work="$(mktemp -d "${TMPDIR:-/tmp}/nexus-inference.XXXXXX")"
trap 'rm -rf "$work"' EXIT
if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app/Contents/Developer ]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
if [ "${1:-}" = "--check" ]; then
  # The benchmark is compiled with the engine's sources, outside the Swift package, so neither
  # `swift build` nor `swift test` sees it.
  xcrun swiftc -typecheck -parse-as-library -swift-version 5 -module-cache-path "$work/modules" \
    Sources/NexusIntelligence/*.swift benchmarks/inference.swift
  echo "The inference benchmark compiles."
  exit 0
fi
xcrun swiftc -O -parse-as-library -swift-version 5 -module-cache-path "$work/modules" \
  Sources/NexusIntelligence/*.swift benchmarks/inference.swift -o "$work/nexus-inference-bench"
"$work/nexus-inference-bench" "${1:-20}"
