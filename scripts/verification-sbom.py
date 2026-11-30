#!/usr/bin/env python3
# Copyright (c) 2026 Vineet Bhatt
"""Emit a CycloneDX component inventory for a locally built verifier image."""
import argparse
import json
import re
from pathlib import Path
import subprocess
import sys
from urllib.parse import quote

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("tier", choices=("core", "full"))
args = parser.parse_args()
image = "nexus-verifier:core-1" if args.tier == "core" else "nexus-verifier:1"
sockets = [Path.home() / item for item in (".colima/nexus/docker.sock", ".docker/run/docker.sock",
                                           ".colima/default/docker.sock", ".orbstack/run/docker.sock")]
sockets.append(Path("/var/run/docker.sock"))
socket = next((path for path in sockets if path.is_socket()), None)
if socket is None:
    sys.exit("Start the local Docker VM.")
client = ["docker", "--host", "unix://" + str(socket)]
pin_file = Path.home() / "Library" / "Application Support" / "NEXUS AI Verifier" / (args.tier + ".id")
image_id = pin_file.read_text().strip()
if re.fullmatch(r"sha256:[0-9a-f]{64}", image_id) is None:
    sys.exit("Invalid image digest. Rebuild the verifier.")
inventory = subprocess.check_output(client + [
    "run", "--rm", "--pull=never", "--network=none", "--read-only", "--cap-drop=ALL",
    "--security-opt=no-new-privileges=true", "--user=65534:65534", "--memory=128m",
    "--memory-swap=128m", "--cpus=1", "--pids-limit=16", "--log-driver=none",
    "--entrypoint=/usr/bin/dpkg-query", image_id, "-W", "-f", "${Package}\\t${Version}\\t${Architecture}\\n"
], text=True, timeout=15)
components = []
for row in inventory.splitlines():
    name, version, arch = row.split("\t")
    purl = "pkg:deb/debian/" + quote(name, safe="") + "@" + quote(version, safe="") + "?arch=" + quote(arch, safe="")
    components.append({"type": "library", "name": name, "version": version, "purl": purl, "bom-ref": purl})
document = {"bomFormat": "CycloneDX", "specVersion": "1.5", "version": 1,
            "metadata": {"component": {"type": "container", "name": image,
                                       "version": image_id, "bom-ref": image_id}},
            "components": components}
print(json.dumps(document, indent=2))
