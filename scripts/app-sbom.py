#!/usr/bin/env python3
# Copyright (c) 2026 Vineet Bhatt
"""Generate a CycloneDX inventory from the actual Mach-O and its dynamic load commands."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

binary = Path(sys.argv[1])
lines = subprocess.check_output(["otool", "-L", str(binary)], text=True).splitlines()
libraries = {}
for line in lines:
    if not line.startswith("\t"):
        continue
    path, _, metadata = line.strip().partition(" (compatibility version ")
    current = metadata.split("current version ")[-1].rstrip(")")
    libraries[path] = {"type": "library", "name": path, "version": current, "bom-ref": path}
app = {"type": "application", "name": "NEXUS AI", "version": "1.0.0", "bom-ref": "nexus-ai",
       "hashes": [{"alg": "SHA-256", "content": hashlib.sha256(binary.read_bytes()).hexdigest()}],
       "licenses": [{"license": {"id": "AGPL-3.0-only"}}]}
print(json.dumps({"bomFormat": "CycloneDX", "specVersion": "1.5", "version": 1,
                  "metadata": {"component": app}, "components": list(libraries.values()),
                  "dependencies": [{"ref": "nexus-ai", "dependsOn": sorted(libraries)}]}, indent=2))
