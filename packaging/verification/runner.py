# Copyright (c) 2026 Vineet Bhatt
"""Image entry point. The trusted host calls this inside a restricted Linux container."""
import json
import os
from pathlib import Path
import signal
import sqlite3
import subprocess
import sys

JAVA_LIMITS = ["-Xmx128m", "-Xss512k", "-XX:+UseSerialGC", "-XX:ActiveProcessorCount=1"]
# Program names, compiler switches and source paths are fixed; code only enters source files.
COMMANDS = {
    "c": ("main.c", ["gcc", "-std=c17", "-Wall", "-Wextra", "-O1", "main.c", "-lm", "-o", "program"], ["./program"]),
    "cpp": ("main.cpp", ["g++", "-std=c++20", "-Wall", "-Wextra", "-O1", "main.cpp", "-o", "program"], ["./program"]),
    "python": ("main.py", ["python3", "-I", "-m", "py_compile", "main.py"], ["python3", "-I", "main.py"]),
    "java": ("Main.java", ["javac", *["-J" + arg for arg in JAVA_LIMITS], "-proc:none", "Main.java"], ["java", *JAVA_LIMITS, "-cp", ".", "Main"]),
    "javascript": ("main.js", ["node", "--check", "main.js"], ["node", "--max-old-space-size=96", "main.js"]),
    "typescript": ("main.ts", ["tsc", "--strict", "--target", "ES2020", "--module", "commonjs", "--typeRoots", "/usr/share/nodejs/@types", "--types", "node", "--skipLibCheck", "main.ts"], ["node", "--max-old-space-size=96", "main.js"]),
    "rust": ("main.rs", ["rustc", "--edition=2021", "main.rs", "-o", "program"], ["./program"]),
    "go": ("main.go", ["go", "build", "-p=1", "-o", "program", "main.go"], ["./program"]),
}


def run_checked(command, input_bytes, error_code, compiler=False):
    if compiler:
        # Keep the first diagnostics and drain the rest so an ordinary compilation
        # failure retains its exit status even when a compiler reports many errors.
        retained = bytearray()
        with subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT) as process:
            while chunk := process.stdout.read(8192):
                retained.extend(chunk[:max(0, 4096 - len(retained))])
            status = process.wait()
        sys.stderr.buffer.write(retained)
        sys.stderr.buffer.flush()
    else:
        status = subprocess.run(command, input=input_bytes, check=False).returncode
    if status in (-signal.SIGKILL, -signal.SIGXCPU, -signal.SIGXFSZ):
        return 32
    return 0 if status == 0 else error_code


def run_sql(source, fixture):
    # Fixture statements initialize a new, in-memory SQLite database per case.
    with sqlite3.connect(":memory:") as db:
        db.executescript(fixture)
        for row in db.execute(source):
            print("|".join("" if item is None else str(item) for item in row))
    return 0


def main():
    data = json.load(sys.stdin)
    language, source, stdin = data["language"], data["source"], data["input"]
    if language == "sql":
        return run_sql(source, stdin)
    filename, compile_cmd, run_cmd = COMMANDS[language]
    Path(filename).write_text(source, encoding="utf-8")
    result = run_checked(compile_cmd, b"", 30, compiler=True)
    if result:
        return result
    return run_checked(run_cmd, stdin.encode("utf-8"), 31)


if __name__ == "__main__":
    if os.getuid() == 0 or os.getcwd() != "/work":
        sys.exit("Run this entry point from the non-root verification container.")
    try:
        sys.exit(main())
    except sqlite3.Error as error:
        print(str(error), file=sys.stderr)
        sys.exit(31)
    except (ValueError, OSError, KeyError) as error:
        print(str(error), file=sys.stderr)
        sys.exit(33)
