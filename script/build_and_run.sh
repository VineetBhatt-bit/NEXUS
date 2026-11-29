#!/bin/bash
# Copyright (c) 2026 Vineet Bhatt
#
# Builds the app bundle and opens it. This is the command behind the
# "Run" action in .codex/environments/environment.toml.
#
# A running copy of NEXUS AI is quit first so the fresh build opens; any
# unsaved work in that copy is lost.
#
# Usage: script/build_and_run.sh [debug|release]   (default: debug)
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/build-app.sh "${1:-debug}"

if pkill -x NexusDesktop; then
    # Wait up to 5 seconds for the old copy to exit.
    for _ in {1..25}; do
        pgrep -x NexusDesktop > /dev/null || break
        sleep 0.2
    done
fi
open "dist/NEXUS AI.app"
