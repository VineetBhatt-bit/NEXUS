#!/bin/sh
# Copyright (c) 2026 Vineet Bhatt
set -eu
cd "$(dirname "$0")/.."
work="$(mktemp -d "${TMPDIR:-/tmp}/nexus-inference.XXXXXX")"
trap 'rm -rf "$work"' EXIT
swiftc -O -parse-as-library -swift-version 5 -module-cache-path "$work/modules" \
  Sources/NexusIntelligence/*.swift benchmarks/inference.swift -o "$work/nexus-inference-bench"
"$work/nexus-inference-bench" "${1:-20}"
