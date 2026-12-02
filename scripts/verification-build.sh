#!/bin/sh
# Copyright (c) 2026 Vineet Bhatt
set -eu
case "${1:-full}" in
    core) stage=core; tag=nexus-verifier:core-1 ;;
    full) stage=full; tag=nexus-verifier:1 ;;
    *) echo 'Usage: scripts/verification-build.sh [core|full]' >&2; exit 2 ;;
esac
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
# Build in the dedicated Colima nexus VM, or, only when it is absent, in the one other supported
# daemon named in NEXUS_VERIFY_FALLBACK_SOCKET (VERI-3). No other daemon is tried.
socket="$HOME/.colima/nexus/docker.sock"
if [ ! -S "$socket" ]; then
    fallback="${NEXUS_VERIFY_FALLBACK_SOCKET:-}"
    case "$fallback" in
        "$HOME/.docker/run/docker.sock" | "$HOME/.colima/default/docker.sock" | \
            "$HOME/.orbstack/run/docker.sock" | /var/run/docker.sock) ;;
        '')
            echo 'Start the Colima nexus profile (docs/VERIFICATION.md), then run this command again.' >&2
            exit 1
            ;;
        *)
            echo 'NEXUS_VERIFY_FALLBACK_SOCKET must be the exact path of the default Colima, Docker Desktop,' >&2
            echo 'OrbStack or system Docker socket.' >&2
            exit 1
            ;;
    esac
    if [ ! -S "$fallback" ]; then
        echo "No Docker socket at $fallback." >&2
        exit 1
    fi
    socket=$fallback
fi
umask 077
pin_dir="$HOME/Library/Application Support/NEXUS AI Verifier"
mkdir -p "$pin_dir"
build_id=$(mktemp "$pin_dir/.image-XXXXXXXX")
trap 'rm -f "$build_id"' EXIT HUP INT TERM
docker --host "unix://$socket" build --iidfile "$build_id" --target "$stage" --tag "$tag" \
    "$root/packaging/verification"
# Publish the build's immutable identity only after its build succeeds.
mv -f "$build_id" "$pin_dir/$stage.id"
