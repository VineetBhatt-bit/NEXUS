# Copyright (c) 2026 Vineet Bhatt
"""Unit tests of the app SBOM script, scripts/app-sbom.py (release criterion 19).

otool is a test double in every test: a function that returns recorded output, or, in the command-line
tests, a shell script placed first on PATH that prints it. The recording, fixtures/otool-L-34a1b4d.txt,
is what `otool -L` printed for the release candidate's binary built from 34a1b4d, with the binary's own
path shortened. The bundles are temporary folders with a stand-in binary. Run the tests with
`bash scripts/test-sbom.sh`; they need no Xcode tools and no network.
"""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile
import unittest


SCRIPTS = Path(__file__).resolve().parents[1]
FIXTURES = Path(__file__).resolve().parent / "fixtures"
APP_SBOM = SCRIPTS / "app-sbom.py"
PACKAGED_INFO_PLIST = SCRIPTS.parent / "packaging" / "Info.plist"
spec = importlib.util.spec_from_file_location("nexus_app_sbom", APP_SBOM)
app_sbom = importlib.util.module_from_spec(spec)
spec.loader.exec_module(app_sbom)

RC_OTOOL = (FIXTURES / "otool-L-34a1b4d.txt").read_text()
# The 14 libraries the release candidate links weakly, with the current versions otool printed for them,
# copied by hand from the recording.
RC_WEAK = {
    "/usr/lib/swift/libswiftAVFoundation.dylib": "2485.8.1",
    "/usr/lib/swift/libswiftAccelerate.dylib": "82.0.0",
    "/usr/lib/swift/libswiftCompression.dylib": "18.0.0",
    "/usr/lib/swift/libswiftCoreImage.dylib": "3.0.0",
    "/usr/lib/swift/libswiftCoreMIDI.dylib": "6.0.0",
    "/usr/lib/swift/libswiftIOKit.dylib": "1.0.0",
    "/usr/lib/swift/libswiftMetal.dylib": "384.7.0",
    "/usr/lib/swift/libswiftNaturalLanguage.dylib": "4.3.0",
    "/usr/lib/swift/libswiftOSLog.dylib": "10.0.0",
    "/usr/lib/swift/libswiftObjectiveC.dylib": "973.2.0",
    "/usr/lib/swift/libswiftQuartzCore.dylib": "5.0.0",
    "/usr/lib/swift/libswiftSpatial.dylib": "1.0.0",
    "/usr/lib/swift/libswiftXPC.dylib": "167.0.2",
    "/usr/lib/swift/libswiftsimd.dylib": "25.0.0",
}
FAKE_OTOOL = """#!/bin/sh
# Test double of otool: prints the recorded output of `otool -L` for the one expected binary.
echo "$*" >> "$FAKE_OTOOL_LOG"
if [ "$#" -ne 2 ] || [ "$1" != "-L" ] || [ "$2" != "$FAKE_OTOOL_EXPECTED" ]; then
    echo "fake otool: unexpected arguments: $*" >&2
    exit 64
fi
if [ -n "${FAKE_OTOOL_FAIL:-}" ]; then
    echo "fake otool: failing as the test asked" >&2
    exit 1
fi
exec cat "$FAKE_OTOOL_OUTPUT"
"""


def otool_listing(text):
    """An independent reading of `otool -L`: (install name, current version) for each tab line."""
    listing = []
    for line in text.splitlines():
        if not line.startswith("\t"):
            continue
        name = line[1:line.index(" (compatibility version ")]
        current = line.split("current version ")[1].split(",")[0].split(")")[0]
        listing.append((name, current))
    return listing


def make_bundle(test, plist=FIXTURES / "Info.plist", executable="NexusDesktop"):
    """Create NEXUS AI.app in a temporary folder and return the path of its stand-in binary."""
    root = Path(tempfile.mkdtemp()).resolve()
    test.addCleanup(shutil.rmtree, root)
    macos = root / "NEXUS AI.app" / "Contents" / "MacOS"
    macos.mkdir(parents=True)
    if plist is not None:
        shutil.copyfile(plist, macos.parent / "Info.plist")
    binary = macos / executable
    binary.write_bytes(b"\xcf\xfa\xed\xfe stand-in for the Mach-O")
    return binary


def write_plist(binary, info):
    with (binary.parent.parent / "Info.plist").open("wb") as handle:
        plistlib.dump(info, handle)


class ParseLibrariesTests(unittest.TestCase):
    def test_every_library_of_the_release_candidate_is_listed_once_in_otool_order(self):
        libraries = app_sbom.parse_libraries(RC_OTOOL)

        self.assertEqual(list(libraries.items()), otool_listing(RC_OTOOL))
        self.assertEqual(len(libraries), 47)

    def test_weak_libraries_have_their_current_version_without_the_annotation(self):
        libraries = app_sbom.parse_libraries(RC_OTOOL)

        self.assertEqual(RC_OTOOL.count(", weak)\n"), len(RC_WEAK))
        for name, version in RC_WEAK.items():
            self.assertEqual(libraries[name], version, name)
        for name, version in libraries.items():
            self.assertNotIn("weak", version, name)
            self.assertNotIn(",", version, name)
            self.assertNotIn("(", name)
            self.assertNotIn("weak", name)

    def test_strongly_linked_libraries_keep_their_current_version(self):
        libraries = app_sbom.parse_libraries(RC_OTOOL)

        self.assertEqual(libraries["/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation"],
                         "5027.2.9")
        self.assertEqual(libraries["/usr/lib/swift/libswiftCore.dylib"], "0.0.0")
        self.assertEqual(libraries["/usr/lib/swift/libswiftCoreMedia.dylib"], "3395.8.1")

    def test_every_load_command_annotation_is_removed(self):
        output = "".join([
            "bin:\n",
            "\t/usr/lib/libweak.dylib (compatibility version 1.0.0, current version 1.2.3, weak)\n",
            "\t/usr/lib/libreexport.dylib (compatibility version 1.0.0, current version 2.0.0, reexport)\n",
            "\t/usr/lib/libupward.dylib (compatibility version 1.0.0, current version 3.0.0, upward)\n",
            "\t/usr/lib/liblazy.dylib (compatibility version 1.0.0, current version 4.0.0, lazy)\n",
            "\t/usr/lib/libtwo.dylib (compatibility version 1.0.0, current version 5.0.0, weak, upward)\n",
        ])

        self.assertEqual(app_sbom.parse_libraries(output), {
            "/usr/lib/libweak.dylib": "1.2.3",
            "/usr/lib/libreexport.dylib": "2.0.0",
            "/usr/lib/libupward.dylib": "3.0.0",
            "/usr/lib/liblazy.dylib": "4.0.0",
            "/usr/lib/libtwo.dylib": "5.0.0",
        })

    def test_install_names_with_spaces_and_parentheses_are_kept_whole(self):
        name = "/Library/Frameworks/My Kit (beta).framework/Versions/A/My Kit"
        output = "bin:\n\t" + name + " (compatibility version 1.0.0, current version 2.0.0, weak)\n"

        self.assertEqual(app_sbom.parse_libraries(output), {name: "2.0.0"})

    def test_a_universal_binary_lists_each_library_once(self):
        line = "\t/usr/lib/libSystem.B.dylib (compatibility version 1.0.0, current version 1359.40.3)\n"
        output = "bin (architecture x86_64):\n" + line + "bin (architecture arm64):\n" + line

        self.assertEqual(app_sbom.parse_libraries(output), {"/usr/lib/libSystem.B.dylib": "1359.40.3"})

    def test_architectures_that_link_different_versions_are_refused(self):
        output = "".join([
            "bin (architecture x86_64):\n",
            "\t/usr/lib/libSystem.B.dylib (compatibility version 1.0.0, current version 1300.0.0)\n",
            "bin (architecture arm64):\n",
            "\t/usr/lib/libSystem.B.dylib (compatibility version 1.0.0, current version 1359.40.3)\n",
        ])

        with self.assertRaisesRegex(ValueError, "different versions"):
            app_sbom.parse_libraries(output)

    def test_an_unexpected_line_is_refused_rather_than_guessed(self):
        lines = [
            "\tBad offset (24) for name of LC_LOAD_DYLIB command 3",
            "\t/usr/lib/libA.dylib (compatibility version 1.0.0)",
            "\t/usr/lib/libA.dylib (compatibility version 1.0.0, current version 2.0.0, Weak)",
            "\t/usr/lib/libA.dylib (compatibility version 1.0.0, current version 2.0.0) trailing",
            "\t/usr/lib/libA.dylib (compatibility version 1.0.0, current version 2.0.0 weak)",
        ]
        for line in lines:
            with self.subTest(line=line):
                with self.assertRaisesRegex(ValueError, "unexpected otool -L line"):
                    app_sbom.parse_libraries("bin:\n" + line + "\n")

    def test_output_without_libraries_is_refused(self):
        with self.assertRaisesRegex(ValueError, "no libraries"):
            app_sbom.parse_libraries("bin: is not an object file\n")


class ReadBundleInfoTests(unittest.TestCase):
    def test_the_version_and_build_come_from_the_info_plist(self):
        binary = make_bundle(self)

        self.assertEqual(app_sbom.read_bundle_info(binary), ("2.3.4", "567"))

    def test_the_packaged_info_plist_is_accepted(self):
        binary = make_bundle(self, plist=PACKAGED_INFO_PLIST)
        with PACKAGED_INFO_PLIST.open("rb") as handle:
            info = plistlib.load(handle)

        self.assertEqual(app_sbom.read_bundle_info(binary),
                         (info["CFBundleShortVersionString"], info["CFBundleVersion"]))

    def test_an_info_plist_that_names_another_executable_is_refused(self):
        binary = make_bundle(self, executable="Other")

        with self.assertRaisesRegex(ValueError, "CFBundleExecutable"):
            app_sbom.read_bundle_info(binary)

    def test_a_missing_or_empty_version_or_build_is_refused(self):
        for key in ("CFBundleShortVersionString", "CFBundleVersion"):
            for value in (None, "", "  ", 7):
                with self.subTest(key=key, value=value):
                    info = {"CFBundleExecutable": "NexusDesktop", "CFBundleShortVersionString": "2.3.4",
                            "CFBundleVersion": "567"}
                    if value is None:
                        del info[key]
                    else:
                        info[key] = value
                    binary = make_bundle(self)
                    write_plist(binary, info)

                    with self.assertRaisesRegex(ValueError, "has no " + key):
                        app_sbom.read_bundle_info(binary)

    def test_a_binary_outside_an_app_bundle_is_refused(self):
        binary = make_bundle(self, plist=None)
        loose = binary.parents[3] / "NexusDesktop"
        shutil.copyfile(binary, loose)
        # Beside a bundle's Info.plist that names it, but not in Contents/MacOS.
        bundled = make_bundle(self)
        misplaced = bundled.parent.parent / "Resources" / "NexusDesktop"
        misplaced.parent.mkdir()
        shutil.copyfile(bundled, misplaced)
        for candidate in (binary, loose, misplaced):
            with self.subTest(binary=candidate):
                with self.assertRaisesRegex(ValueError, "not in an app bundle"):
                    app_sbom.read_bundle_info(candidate)

    def test_an_info_plist_that_is_not_a_dictionary_is_refused(self):
        binary = make_bundle(self)
        write_plist(binary, ["NexusDesktop"])

        with self.assertRaisesRegex(ValueError, "not a dictionary"):
            app_sbom.read_bundle_info(binary)


class BuildDocumentTests(unittest.TestCase):
    def test_the_document_keeps_its_format(self):
        libraries = {"/usr/lib/libB.dylib": "2.0.0", "/usr/lib/libA.dylib": "1.0.0"}

        document = app_sbom.build_document(b"binary", "2.3.4", "567", libraries)

        self.assertEqual(document, {
            "bomFormat": "CycloneDX",
            "specVersion": "1.5",
            "version": 1,
            "metadata": {"component": {
                "type": "application",
                "name": "NEXUS AI",
                "version": "2.3.4",
                "bom-ref": "nexus-ai",
                "hashes": [{"alg": "SHA-256", "content": hashlib.sha256(b"binary").hexdigest()}],
                "licenses": [{"license": {"id": "AGPL-3.0-only"}}],
                "properties": [{"name": "nexus:build", "value": "567"}],
            }},
            "components": [
                {"type": "library", "name": "/usr/lib/libB.dylib", "version": "2.0.0",
                 "bom-ref": "/usr/lib/libB.dylib"},
                {"type": "library", "name": "/usr/lib/libA.dylib", "version": "1.0.0",
                 "bom-ref": "/usr/lib/libA.dylib"},
            ],
            "dependencies": [{"ref": "nexus-ai", "dependsOn": ["/usr/lib/libA.dylib", "/usr/lib/libB.dylib"]}],
        })


class CommandLineTests(unittest.TestCase):
    """Runs the script as a separate process with the otool test double first on PATH."""

    def run_script(self, binary, *arguments, fail=False, cwd=None):
        tools = Path(tempfile.mkdtemp()).resolve()
        self.addCleanup(shutil.rmtree, tools)
        otool = tools / "otool"
        otool.write_text(FAKE_OTOOL)
        otool.chmod(0o755)
        self.otool_log = tools / "calls.log"
        environment = {
            "PATH": str(tools) + ":/usr/bin:/bin",
            "FAKE_OTOOL_LOG": str(self.otool_log),
            "FAKE_OTOOL_EXPECTED": str(binary),
            "FAKE_OTOOL_OUTPUT": str(FIXTURES / "otool-L-34a1b4d.txt"),
        }
        if fail:
            environment["FAKE_OTOOL_FAIL"] = "1"
        return subprocess.run([sys.executable, "-I", str(APP_SBOM), *arguments], env=environment, cwd=cwd,
                              capture_output=True, text=True, timeout=30)

    def otool_calls(self):
        if not self.otool_log.exists():
            return []
        return self.otool_log.read_text().splitlines()

    def test_the_inventory_matches_otool_for_the_release_candidate_recording(self):
        binary = make_bundle(self)

        result = self.run_script(binary, str(binary))

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.otool_calls(), ["-L " + str(binary)])
        document = json.loads(result.stdout)
        app = document["metadata"]["component"]
        self.assertEqual(app["version"], "2.3.4")
        self.assertEqual(app["properties"], [{"name": "nexus:build", "value": "567"}])
        self.assertEqual(app["hashes"][0]["content"], hashlib.sha256(binary.read_bytes()).hexdigest())
        listing = otool_listing(RC_OTOOL)
        self.assertEqual([(item["name"], item["version"]) for item in document["components"]], listing)
        self.assertEqual(document["dependencies"][0]["dependsOn"], sorted(name for name, _ in listing))
        self.assertNotIn("weak", result.stdout)

    def test_a_relative_path_is_given_to_otool_as_an_absolute_one(self):
        binary = make_bundle(self)
        root = binary.parents[3]

        result = self.run_script(binary, str(binary.relative_to(root)), cwd=root)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.otool_calls(), ["-L " + str(binary)])

    def test_an_otool_failure_writes_no_inventory(self):
        binary = make_bundle(self)

        result = self.run_script(binary, str(binary), fail=True)

        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, "")
        self.assertIn("app-sbom:", result.stderr)

    def test_a_missing_info_plist_stops_before_otool_runs(self):
        binary = make_bundle(self, plist=None)

        result = self.run_script(binary, str(binary))

        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, "")
        self.assertIn("not in an app bundle", result.stderr)
        self.assertEqual(self.otool_calls(), [])

    def test_a_malformed_info_plist_writes_no_inventory(self):
        binary = make_bundle(self)
        (binary.parent.parent / "Info.plist").write_text("<?xml version=\"1.0\"?><plist><dict><key>")

        result = self.run_script(binary, str(binary))

        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, "")
        self.assertIn("app-sbom:", result.stderr)
        self.assertNotIn("Traceback", result.stderr)

    def test_a_wrong_number_of_arguments_prints_the_usage(self):
        binary = make_bundle(self)
        for arguments in ((), (str(binary), str(binary))):
            with self.subTest(arguments=arguments):
                result = self.run_script(binary, *arguments)

                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(result.stdout, "")
                self.assertIn("Usage:", result.stderr)


if __name__ == "__main__":
    unittest.main()
