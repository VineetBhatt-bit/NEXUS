#!/usr/bin/env python3
# Copyright (c) 2026 Vineet Bhatt
"""Generate a CycloneDX inventory from the actual Mach-O and its dynamic load commands.

Usage: python3 -I scripts/app-sbom.py "dist/NEXUS AI.app/Contents/MacOS/NexusDesktop"

The binary must be the executable of an app bundle: the application's version and build are read from
the bundle's Contents/Info.plist (CFBundleShortVersionString, and CFBundleVersion as the property
"nexus:build"), which must name the binary as its CFBundleExecutable. Each library's version is the
"current version" that `otool -L` prints, without the annotations otool appends for the kind of load
command, such as ", weak". Any dependency line that does not have that form stops the script, so a
change in otool's format cannot write a wrong inventory. Tested by `bash scripts/test-sbom.sh`.
"""
import hashlib
import json
from pathlib import Path
import plistlib
import re
import subprocess
import sys
from xml.parsers.expat import ExpatError

# One dependency line of `otool -L`: a tab, the install name, both versions, then the annotations otool
# adds for the load command (", weak", ", reexport", ", upward" or ", lazy"), which are not part of either.
LIBRARY_LINE = re.compile(
    r"\t(?P<path>.+) \(compatibility version (?P<compatibility>\d+(?:\.\d+)*), "
    r"current version (?P<current>\d+(?:\.\d+)*)(?P<annotations>(?:, [a-z][a-z-]*)*)\)"
)
USAGE = 'Usage: python3 -I scripts/app-sbom.py "dist/NEXUS AI.app/Contents/MacOS/NexusDesktop"'


def parse_libraries(otool_output):
    """Return {install name: current version} for the libraries `otool -L` lists, in its order."""
    libraries = {}
    for line in otool_output.splitlines():
        # Lines without a tab name the binary, with "(architecture …)" for each slice of a universal one.
        if not line.startswith("\t"):
            continue
        match = LIBRARY_LINE.fullmatch(line)
        if match is None:
            raise ValueError("unexpected otool -L line: " + repr(line))
        path = match["path"]
        version = match["current"]
        if libraries.setdefault(path, version) != version:
            raise ValueError("the architectures link different versions of " + path)
    if not libraries:
        raise ValueError("otool -L listed no libraries")
    return libraries


def read_bundle_info(binary):
    """Return (version, build) from the Info.plist of the app bundle whose executable is `binary`."""
    plist_path = binary.parent.parent / "Info.plist"
    if binary.parent.name != "MacOS" or not plist_path.is_file():
        raise ValueError(str(binary) + " is not in an app bundle's Contents/MacOS beside an Info.plist")
    with plist_path.open("rb") as handle:
        info = plistlib.load(handle)
    if not isinstance(info, dict):
        raise ValueError(str(plist_path) + " is not a dictionary")
    if info.get("CFBundleExecutable") != binary.name:
        raise ValueError(str(plist_path) + " does not name " + binary.name + " as its CFBundleExecutable")
    version = info.get("CFBundleShortVersionString")
    build = info.get("CFBundleVersion")
    for key, value in (("CFBundleShortVersionString", version), ("CFBundleVersion", build)):
        if not isinstance(value, str) or not value.strip():
            raise ValueError(str(plist_path) + " has no " + key)
    return version, build


def build_document(binary_bytes, version, build, libraries):
    """Return the CycloneDX 1.5 document for the application and the libraries it loads."""
    app = {"type": "application", "name": "NEXUS AI", "version": version, "bom-ref": "nexus-ai",
           "hashes": [{"alg": "SHA-256", "content": hashlib.sha256(binary_bytes).hexdigest()}],
           "licenses": [{"license": {"id": "AGPL-3.0-only"}}],
           "properties": [{"name": "nexus:build", "value": build}]}
    components = [{"type": "library", "name": path, "version": current, "bom-ref": path}
                  for path, current in libraries.items()]
    return {"bomFormat": "CycloneDX", "specVersion": "1.5", "version": 1,
            "metadata": {"component": app}, "components": components,
            "dependencies": [{"ref": "nexus-ai", "dependsOn": sorted(libraries)}]}


def run_otool(binary):
    return subprocess.check_output(["otool", "-L", str(binary)], text=True)


def main(arguments):
    if len(arguments) != 1:
        sys.exit(USAGE)
    binary = Path(arguments[0]).absolute()
    try:
        version, build = read_bundle_info(binary)
        libraries = parse_libraries(run_otool(binary))
        document = build_document(binary.read_bytes(), version, build, libraries)
    except (OSError, ValueError, ExpatError, subprocess.CalledProcessError) as error:
        sys.exit("app-sbom: " + str(error))
    print(json.dumps(document, indent=2))


if __name__ == "__main__":
    main(sys.argv[1:])
