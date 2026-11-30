#!/bin/sh
# Copyright (c) 2026 Vineet Bhatt
set -eu
case "${1:-full}" in
    core) stage=core; tag=nexus-verifier:core-1 ;;
    full) stage=full; tag=nexus-verifier:1 ;;
    *) echo 'Usage: scripts/verification-build.sh [core|full]' >&2; exit 2 ;;
esac
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
for candidate in "$HOME/.colima/nexus/docker.sock" "$HOME/.docker/run/docker.sock" "$HOME/.colima/default/docker.sock" "$HOME/.orbstack/run/docker.sock" /var/run/docker.sock; do
    if [ -S "$candidate" ]; then
        umask 077
        pin_dir="$HOME/Library/Application Support/NEXUS AI Verifier"
        mkdir -p "$pin_dir"
        build_id=$(mktemp "$pin_dir/.image-XXXXXXXX")
        trap 'rm -f "$build_id"' EXIT HUP INT TERM
        docker --host "unix://$candidate" build --iidfile "$build_id" --target "$stage" --tag "$tag" "$root/packaging/verification"
        # Publish the build's immutable identity only after its build succeeds.
        mv -f "$build_id" "$pin_dir/$stage.id"
        exit 0
    fi
done
echo 'Start a local Docker VM, then run this command again.' >&2
exit 1
