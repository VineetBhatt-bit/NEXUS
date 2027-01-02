# Clean-checkout build and suite, 2027-01-02

## What was checked and why

Criterion 6 of DEVELOPMENT_ROADMAP.md asks that the release commit builds and passes its tests from a clean clone. This record checks that for commit 68e9063.

The numbers below were recomputed from the log files, not copied from the runner's report.

## The commit and how it was cloned

- Clone: `git clone https://github.com/VineetBhatt-bit/NEXUS.git repo`.
- The commit checked out: 68e9063f9f780bfaabb544ef9aa579d76a183e77.
- It was the tip of origin/main at the time.
- `git rev-parse HEAD` in the clone gives that hash.
- `git status --porcelain` in the clone is empty (checked again after the runs).
- The clone had no earlier `.build` folder; the build planned and ran 234 tasks. Shared caches outside the clone, such as the compiler's module cache, were not cleared.
- Nothing was edited or committed in the main working copy.

## Environment

- macOS 27.4 (build 26D5036l), arm64, Apple M4 Pro.
- `DEVELOPER_DIR` was unset in the shell. `xcode-select` points at the Command Line Tools.
- `scripts/swift.sh` selects Xcode, so the build used Xcode 27.3 (build 27C47).
- Compiler: Apple Swift 6.4.4 (swiftlang-6.4.4.3.6), target arm64-apple-macosx27.4.0.
- Start: 2027-01-02 19:04 IST. Load averages 2.18, 2.35, 3.01. Swap used 382.06 MB of 2048 MB.
- The machine stayed up during the runs.

## Results per step

| Step | Command | Exit | Time (s) | Result |
|---|---|---|---|---|
| 3a | `bash scripts/swift.sh build` | 0 | 9.48 | 0 warnings, 0 errors |
| 3b | `bash scripts/swift.sh test` | 0 | 142.08 | 1,819 executed, 35 skipped, 0 failures |
| 3c | `bash scripts/test-runner.sh` | 0 | 0.09 | Ran 9 tests, OK |
| 3d | `bash scripts/test-sbom.sh` | 0 | 0.86 | Ran 22 tests, OK |
| 3e | `bash scripts/benchmark-inference.sh --check` | 0 | 3.31 | "The inference benchmark compiles." |

Warnings and errors were counted as lines containing `: warning:` and `: error:`. Both counts are 0 in build.log and in test.log.

### Test counts per bundle (from the "Test Suite 'All tests'" lines)

| Bundle | Executed | Skipped | Failures |
|---|---|---|---|
| RedactionBenchmarkTests | 392 | 5 | 0 |
| NexusVerificationTests | 42 | 5 | 0 |
| NexusStorageTests | 60 | 2 | 0 |
| NexusIntelligenceTests | 479 | 13 | 0 |
| NexusDesktopTests | 660 | 10 | 0 |
| NexusCaptureTests | 186 | 0 | 0 |
| Total | 1,819 | 35 | 0 |

- The redaction regression gate printed "The gate passes." Its counts line reads: failing 0, approved regressions 0, errors 0.
- Swift Testing reported "Test run with 0 tests in 0 suites passed". There are no Swift Testing tests.
- The suite printed 73 NEXUS-GROWTH lines. The highest best-time ratio was 4.21, against a limit of 8.0. No timing test failed, so nothing was rerun.
- One XCTExpectFailure (contrast audit) is an expected failure and is not counted as a failure.

## What this does not show

- 68e9063 is not a tagged release commit. This shows only that this commit builds and passes in a clean clone.
- The 35 skipped tests were not run. They are opt-in or skipped by default.
- These opt-in live tests were not run: Ollama, containers (Docker/Colima), Keychain, injection, OCR and held-out.
- The performance tests (`NEXUS_PERF`) were not run.
- There were no timing-test reruns. The suite ran once.
- The build used the Xcode that `scripts/swift.sh` selects, not the global `xcode-select` setting. Xcode 27.3, Swift 6.4.4 and macOS 27.4 are the only toolchain combination tested.
- One machine only. The end-of-run load and swap figures in the runner's report (19:08) are not in the saved files and were not checked.
