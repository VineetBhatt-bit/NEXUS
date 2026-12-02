# Copyright (c) 2026 Vineet Bhatt
"""Unit tests of the verification container's runner (VERI-1).

Every compiler and program launch, file write and process check uses a test double, so nothing runs
outside a container. Run them with `bash scripts/test-runner.sh`.
"""
import importlib.util
import io
import json
from pathlib import Path
import runpy
import signal
import sqlite3
import subprocess
import unittest
from contextlib import ExitStack, redirect_stdout
from unittest.mock import MagicMock, call, patch


RUNNER = Path(__file__).resolve().parents[1] / "runner.py"
spec = importlib.util.spec_from_file_location("nexus_runner", RUNNER)
runner = importlib.util.module_from_spec(spec)
spec.loader.exec_module(runner)

JAVA_LIMITS = ["-Xmx128m", "-Xss512k", "-XX:+UseSerialGC", "-XX:ActiveProcessorCount=1"]
# The exact commands the image runs, written out here so a change to any flag fails a test.
EXPECTED_COMMANDS = {
    "c": ("main.c", ["gcc", "-std=c17", "-Wall", "-Wextra", "-O1", "main.c", "-lm", "-o", "program"],
          ["./program"]),
    "cpp": ("main.cpp", ["g++", "-std=c++20", "-Wall", "-Wextra", "-O1", "main.cpp", "-o", "program"],
            ["./program"]),
    "python": ("main.py", ["python3", "-I", "-m", "py_compile", "main.py"], ["python3", "-I", "main.py"]),
    "java": ("Main.java", ["javac", *["-J" + arg for arg in JAVA_LIMITS], "-proc:none", "Main.java"],
             ["java", *JAVA_LIMITS, "-cp", ".", "Main"]),
    "javascript": ("main.js", ["node", "--check", "main.js"], ["node", "--max-old-space-size=96", "main.js"]),
    "typescript": ("main.ts", ["tsc", "--strict", "--target", "ES2020", "--module", "commonjs", "--typeRoots",
                               "/usr/share/nodejs/@types", "--types", "node", "--skipLibCheck", "main.ts"],
                   ["node", "--max-old-space-size=96", "main.js"]),
    "rust": ("main.rs", ["rustc", "--edition=2021", "main.rs", "-o", "program"], ["./program"]),
    "go": ("main.go", ["go", "build", "-p=1", "-o", "program", "main.go"], ["./program"]),
}


def forbid(name):
    """A stand-in that fails the test if the entry point reaches a host write or launch."""
    def refuse(*args, **kwargs):
        raise AssertionError(name + " must not run in this test")
    return refuse


class RunnerTests(unittest.TestCase):
    def setUp(self):
        # Each production invocation exits after one case. Close its real in-memory
        # connections explicitly in this longer-lived test process.
        connect = sqlite3.connect

        def open_database(*args, **kwargs):
            database = connect(*args, **kwargs)
            self.addCleanup(database.close)
            return database

        replacement = patch.object(sqlite3, "connect", side_effect=open_database)
        replacement.start()
        self.addCleanup(replacement.stop)

    def entrypoint_guards(self, stack):
        """Patch every host effect the entry point could reach, so a guard failure cannot write or launch."""
        stack.enter_context(patch.object(Path, "write_text", side_effect=forbid("Path.write_text")))
        stack.enter_context(patch.object(subprocess, "Popen", side_effect=forbid("subprocess.Popen")))
        stack.enter_context(patch.object(subprocess, "run", side_effect=forbid("subprocess.run")))

    def test_the_command_table_is_exactly_the_reviewed_one(self):
        self.assertEqual(runner.COMMANDS, EXPECTED_COMMANDS)

    def test_dispatch_compiles_first_then_sends_utf8_input_to_the_program(self):
        for language, (filename, compiler, program) in EXPECTED_COMMANDS.items():
            with self.subTest(language=language):
                payload = dict(language=language, source="fixture source", input="नमस्ते\n")
                with patch("sys.stdin", io.StringIO(json.dumps(payload))), \
                     patch.object(Path, "write_text", autospec=True) as write, \
                     patch.object(runner, "run_checked", autospec=True, side_effect=[0, 31]) as invoke:
                    self.assertEqual(runner.main(), 31)
                write.assert_called_once_with(Path(filename), "fixture source", encoding="utf-8")
                self.assertEqual(invoke.call_args_list, [
                    call(compiler, b"", 30, compiler=True),
                    call(program, payload["input"].encode(), 31),
                ])

    def test_compile_failure_skips_execution(self):
        payload = dict(language="python", source="example", input="test data")
        with patch("sys.stdin", io.StringIO(json.dumps(payload))), patch.object(Path, "write_text"), \
             patch.object(runner, "run_checked", autospec=True, return_value=30) as invoke:
            self.assertEqual(runner.main(), 30)
            self.assertEqual(invoke.call_count, 1)

    def test_compiler_diagnostics_are_drained_but_only_the_prefix_is_retained(self):
        child = MagicMock()
        child.stdout = io.BytesIO(b"A" * 4096 + b"B" * 16_384)
        child.wait.return_value = 2
        with patch.object(subprocess, "Popen") as popen, patch("sys.stderr") as error:
            error.buffer = io.BytesIO()
            popen.return_value.__enter__.return_value = child
            self.assertEqual(runner.run_checked(["fixture-compiler"], b"", 30, compiler=True), 30)
            self.assertEqual(error.buffer.getvalue(), b"A" * 4096)
            self.assertEqual(child.stdout.tell(), 20_480)
            popen.assert_called_once_with(["fixture-compiler"], stdin=subprocess.DEVNULL,
                                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)

    def test_program_exit_status_and_resource_signals(self):
        cases = [(0, 0), (7, 31), (-signal.SIGTERM, 31),
                 (-signal.SIGKILL, 32), (-signal.SIGXCPU, 32), (-signal.SIGXFSZ, 32)]
        for status, expected in cases:
            with self.subTest(status=status), patch.object(subprocess, "run") as run:
                run.return_value.returncode = status
                self.assertEqual(runner.run_checked(["fixture-program"], b"case", 31), expected)
                run.assert_called_once_with(["fixture-program"], input=b"case", check=False)

    def test_sql_formats_nulls_rows_and_columns_and_uses_a_new_database_per_case(self):
        fixture = "CREATE TABLE t(id, value); INSERT INTO t VALUES (2, NULL), (1, 'é');"
        output = io.StringIO()
        with redirect_stdout(output):
            self.assertEqual(runner.run_sql("SELECT id, value FROM t ORDER BY id", fixture), 0)
        self.assertEqual(output.getvalue(), "1|é\n2|\n")
        with self.assertRaises(sqlite3.OperationalError):
            runner.run_sql("SELECT * FROM t", "")

    def test_entrypoint_refuses_root_and_wrong_workdir_before_reading_input(self):
        for uid, directory in [(0, "/work"), (501, "/other")]:
            with self.subTest(uid=uid, directory=directory), ExitStack() as stack:
                self.entrypoint_guards(stack)
                stack.enter_context(patch("os.getuid", return_value=uid))
                stack.enter_context(patch("os.getcwd", return_value=directory))
                read = stack.enter_context(patch("json.load"))
                with self.assertRaises(SystemExit) as exit_status:
                    runpy.run_path(str(RUNNER), run_name="__main__")
                self.assertIn("non-root verification container", str(exit_status.exception.code))
                read.assert_not_called()

    def test_entrypoint_distinguishes_invalid_invocations_and_sql_errors(self):
        for data, expected in [("{", 33), ("{}", 33),
                               (json.dumps(dict(language="unknown", source="", input="")), 33),
                               (json.dumps(dict(language="sql", source="SELECT FROM", input="")), 31)]:
            with self.subTest(data=data), ExitStack() as stack:
                self.entrypoint_guards(stack)
                stack.enter_context(patch("os.getuid", return_value=65534))
                stack.enter_context(patch("os.getcwd", return_value="/work"))
                stack.enter_context(patch("sys.stdin", io.StringIO(data)))
                errors = stack.enter_context(patch("sys.stderr", new_callable=io.StringIO))
                with self.assertRaises(SystemExit) as exit_status:
                    runpy.run_path(str(RUNNER), run_name="__main__")
                self.assertEqual(exit_status.exception.code, expected)
                self.assertTrue(errors.getvalue().strip())

    def test_entrypoint_reports_a_failed_source_write_as_an_invalid_invocation(self):
        payload = json.dumps(dict(language="python", source="print(1)", input=""))
        with ExitStack() as stack:
            self.entrypoint_guards(stack)
            stack.enter_context(patch.object(Path, "write_text", side_effect=OSError("read-only file system")))
            stack.enter_context(patch("os.getuid", return_value=65534))
            stack.enter_context(patch("os.getcwd", return_value="/work"))
            stack.enter_context(patch("sys.stdin", io.StringIO(payload)))
            errors = stack.enter_context(patch("sys.stderr", new_callable=io.StringIO))
            with self.assertRaises(SystemExit) as exit_status:
                runpy.run_path(str(RUNNER), run_name="__main__")
            self.assertEqual(exit_status.exception.code, 33)
            self.assertIn("read-only file system", errors.getvalue())


if __name__ == "__main__":
    unittest.main()
