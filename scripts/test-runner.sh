#!/bin/bash
# Copyright (c) 2026 Vineet Bhatt
# Unit tests of the verification container's runner, packaging/verification/runner.py (VERI-1).
# Every compiler and program launch uses a test double, so nothing runs outside a container.
set -euo pipefail
cd "$(dirname "$0")/.."
exec python3 -IB -W error::ResourceWarning -m unittest discover -s packaging/verification/tests -v "$@"
