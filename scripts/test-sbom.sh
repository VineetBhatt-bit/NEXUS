#!/bin/bash
# Copyright (c) 2026 Vineet Bhatt
# Unit tests of the app SBOM script, scripts/app-sbom.py (release criterion 19).
# otool is a test double that prints a recorded output, so they need no Xcode tools and no network.
set -euo pipefail
cd "$(dirname "$0")/.."
exec python3 -IB -W error::ResourceWarning -m unittest discover -s scripts/tests -v "$@"
