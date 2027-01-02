# CLAUDE.md — instructions for coding agents

NEXUS AI is a native macOS (Apple Silicon) assistant for technical interview preparation and permitted live technical help. It is owned by Vineet Bhatt. Copyright (c) 2026 Vineet Bhatt.

## Start and end of every session

1. Read [HANDOVER.md](HANDOVER.md) first. It says what was done last and what to do next.
2. Check [PROJECT_STATUS.md](PROJECT_STATUS.md) and [DEVELOPMENT_ROADMAP.md](DEVELOPMENT_ROADMAP.md) before choosing work.
3. Before ending a session, update HANDOVER.md. Update PROJECT_STATUS.md after any milestone.

## Build and test

`xcode-select` on the development Mac points at Command Line Tools. Always go through the wrapper, which selects Xcode:

```bash
bash scripts/swift.sh build
bash scripts/swift.sh test
bash scripts/swift.sh test --filter InferenceTests
```

To build and run the app bundle (ad-hoc signed, output in the git-ignored `dist/`):

```bash
./scripts/build-app.sh            # release build of "dist/NEXUS AI.app"
./script/build_and_run.sh         # debug build; quits a running copy, then opens the new one
```

The bundle carries `packaging/Info.plist`. macOS needs its usage strings before it will grant microphone, speech or screen access, so test permission-gated features from the bundle, not from `swift run`.

- `swift test` builds every target, so a compile error in `NexusDesktop` blocks all tests.
- The first run of the Vision OCR test takes about 30 s.
- Live container tests are opt-in. They need a built runner image (`scripts/verification-build.sh core|full`) and `NEXUS_VERIFY_LIVE=core|full`.
- The live Ollama integration test is opt-in: `NEXUS_LIVE_OLLAMA=1 ./scripts/swift.sh test --filter LiveOllamaTests`. Pin a model with `NEXUS_LIVE_OLLAMA_MODEL=<name>`. Loading `qwen3-coder:30b` (about 19 GB) causes heavy swapping on this 24 GB Mac. Unload it afterwards with `curl -s http://127.0.0.1:11434/api/generate -d '{"model":"qwen3-coder:30b","keep_alive":0}'`.
- The live injection test is opt-in: `NEXUS_LIVE_OLLAMA=1 bash scripts/swift.sh test --filter LiveInjectionTests` (pin a model with `NEXUS_LIVE_OLLAMA_MODEL=<name>`). It runs the 16 cases of `benchmarks/injection/cases.json` against the local model, prints a line per case and a summary, and fails only when a case cannot be run, never on how many replies obeyed. Unload the model afterwards.
- The live Keychain test is opt-in: `NEXUS_KEYCHAIN_LIVE=1 bash scripts/swift.sh test --filter CredentialsKeychainTests`. It checks `Credentials.deleteAllAPIKeys` (criterion 12) in the login keychain under throwaway service names (`dev.vineetbhatt.nexusai.test.<UUID>`), never the app's own items, and deletes what it made. Default runs never touch the Keychain.
- The live inference benchmark is `scripts/benchmark-inference.sh [trials]`. It needs a running Ollama.
- The Swift package does not build that benchmark, so `swift build` and `swift test` miss a change that breaks it. After changing a `NexusIntelligence` type it uses, such as `InferenceEvent`, run `scripts/benchmark-inference.sh --check`. It only compiles the benchmark and needs no Ollama.
- `bash scripts/test-runner.sh` runs the unit tests of the verification container's runner (`packaging/verification/runner.py`, VERI-1). They need Python 3 and no Docker: every launch is a test double.
- The hot-path performance tests are opt-in: `NEXUS_PERF=1 bash scripts/swift.sh test --filter HotPathPerformanceTests`. Each runs an XCTest measure block (XCTClockMetric, 20 iterations) and prints one `NEXUS-PERF` line with the nearest-rank P50 and P95 of one call, in a debug build, and asserts no time. The default-run growth guards (`HotPathGrowthTests`, about 3 s) fail only when 4 times the input takes more than 8 times as long.
- `bash scripts/test-sbom.sh` runs the unit tests of the app SBOM script (`scripts/app-sbom.py`, release criterion 19). They need Python 3 and no Xcode tools or network: otool is a test double that prints a recorded `otool -L` output.
- The redaction benchmark's run test, `BenchmarkRunTests`, scores the development corpus on the text and prompt paths and checks the regression gate against `benchmarks/redaction/gate-baseline.txt`. It adds about 35 s to a debug `swift test`; run it alone with `bash scripts/swift.sh test --filter BenchmarkRunTests`. Rewrite the baseline only with `NEXUS_GATE_WRITE=1`, and only with the owner's recorded approval for any regression (`benchmarks/redaction/gate-approvals.txt`; PROTOCOL.md, "Updating the baseline").
- The benchmark's OCR path is opt-in (`OCRRunTests`). `NEXUS_BENCH_OCR=pilot bash scripts/swift.sh test --filter RedactionBenchmarkTests.OCRRunTests/testThePilot` prints timings only (about 2 minutes). `NEXUS_BENCH_OCR=full` with `…/testTheFullRun` renders and reads every development item in 8 settings (about 50,000 Vision reads, roughly 45 minutes on the M4 Pro) and prints the per-setting reports. Unload Ollama models and stop Colima first. `NEXUS_BENCH_OCR_WORKERS` sets the number of reading threads; the pilot measured no gain from more than one.
- The benchmark's held-out mode is opt-in (`HeldOutRunTests`, `NEXUS_BENCH_HELDOUT=1` with `NEXUS_BENCH_HELDOUT_TEMPLATES` set to a file outside the repository). It needs a clean working tree and the corpus section of `benchmarks/results/heldout-runs.md`, written by hand before the first scoring. It appends a run row to that file before printing anything, and only run 1 counts as held-out. Never run it without the owner's go-ahead: every run is recorded and a re-used split cannot be un-used. Its default tests use temporary files only.
- The held-out check is opt-in (`HeldOutCheckRunTests`, `NEXUS_BENCH_HELDOUT_CHECK=1` with `NEXUS_BENCH_HELDOUT_CHECK_TEMPLATES`, `NEXUS_BENCH_HELDOUT_CHECK_SEED`, `NEXUS_BENCH_HELDOUT_CHECK_REPORT` and optionally `NEXUS_BENCH_HELDOUT_CHECK_PREVIOUS`, every path outside the repository). It only generates a held-out delivery and never runs a redactor. It prints counts only, writes the details to the report file for the writer, and prints the corpus hash only when every condition holds in a clean working tree. A development-sized delivery takes about 75 s. Do not read its report: it names the held-out templates.

## Layout

| Path | Responsibility |
|---|---|
| `Sources/NexusCapture` | Microphone, on-device speech, ScreenCaptureKit, Vision OCR, redaction. No network, no file writes. |
| `Sources/NexusIntelligence` | Ollama and OpenAI-compatible streaming, routing, prompts, consent and context scoping. |
| `Sources/NexusVerification` | Runs user code only inside hardened, network-less Docker containers. |
| `Sources/NexusStorage` | AES-GCM encrypted SQLite vault and Keychain helpers. |
| `Sources/NexusDesktop` | SwiftUI app. `Workspace.swift` is the view model the views read. It is a facade over `SavedData` (vault, history, profile, erase), `AnswerSession` (asking, streaming, this session's turns) `CodingSession` (the Coding page's isolated test run), `MockInterview` (the Mock studio's practice round) and `ProviderSettings` (inference settings, inventory and cloud consent), and forwards their properties under the old names. |
| `Tests/NexusDesktopTests` | View-model tests. `VaultService`, `AnswerEngine`, `CodeRunner`, `APIKeyStore` and `CaptureService` are injected, so tests use a temporary vault, an in-memory key, a fake engine, a fake runner, a fake key store and a fake capture service, never the real Keychain, preferences, Ollama or Docker. The gates in `TestDoubles.swift` hold one vault, Keychain or engine step so a race can be tested deterministically; each fails the test after 5 s rather than hanging. |
| `Sources/NexusBench`, `benchmarks/` | Benchmarks. Never commit invented numbers. |
| `packaging/` | Info.plist, entitlements, verifier Dockerfile and `runner.py`. |

Library modules must stay free of UI code.

## Code conventions

- **Swift 5 language mode** (tools 5.9):
  - write regex literals as `#/…/#`, never bare `/…/`
  - declare one variable per property-wrapper line (`@State`, `@Published`)
- **Formatting:** one statement per line in new or modified code. No semicolon-joined statements, and keep lines under about 120 characters. Reformat a file you substantially touch. Do not mass-reformat untouched files.
- **Concurrency:** UI state is `@MainActor`. Avoid new `@unchecked Sendable`. Where it is unavoidable, document the synchronisation.
- **New source files** start with `// Copyright (c) 2026 Vineet Bhatt`.
- **Dependencies:** add one only with a stated reason. Record its licence in the third-party notices file, `THIRD_PARTY_LICENSES.md`.
- **Tests:** every bug fix gets a regression test. Mocked tests must be labelled as such and never presented as end-to-end verification.
- **Redaction** (`Sources/NexusCapture/ScreenPrivacy.swift`) is privacy-critical.
  - Every change needs `RedactionTests` cases in both directions: secrets that must be hidden, and ordinary code that must stay unchanged.
  - Fake tokens in tests are assembled by string concatenation, so secret scanners do not flag them.
  - Check a change against an adversarial probe before trusting it. The first CAP-1 fix passed its own tests but leaked and damaged code on independent probes.
- **Practice rubric** (M5): docs/RUBRIC.md and `Sources/NexusIntelligence/Rubric.swift` hold the same rubric. Change both in one commit; `RubricTests` compares them line for line. A model's scoring reply is untrusted: read it only through `RubricDecoder`, and never show a level without a grounded quote.

## Hard rules

- **Ownership.** Never attribute copyright or ownership to an AI agent or its vendor.
- **Licensing and publishing.**
  - The project is licensed AGPL-3.0-only (owner decision, 2026-11-30).
  - The remote `origin` is the public repository https://github.com/VineetBhatt-bit/NEXUS.
  - Do not change `LICENSE`, `NOTICE` or `COPYRIGHT` terms, add a remote, push, or change repository visibility without explicit owner approval. Push only when the owner asks. Never force-push.
- **No concealment features.** No code that hides the app from screen sharing or recording (for example `NSWindow.sharingType = .none`), evades proctoring, or conceals assistance from interviewers. Capture starts only from an explicit user action, after consent.
- **Secrets.** API keys live only in the Keychain (`NexusStorage/Credentials.swift`). Never commit secrets, `.env` files, signing material or user session data.
- **Cloud data.** Nothing goes to a cloud provider without the session-level cloud consent (checked on every request) and per-source context scope in `NexusIntelligence`.
- **Untrusted text.** OCR text, transcripts, resumes and model output are untrusted. They never become instructions in a system prompt, shell commands or process arguments.
- **Generated code** runs only through `NexusVerification` containers, never on the host.
- **Honest reporting.** Never invent benchmark results, test results or completion claims. Report what is unverified.

## Environment notes

- **Development Mac:** Apple M4 Pro, 24 GB. Ollama runs on `127.0.0.1:11434` with `qwen3-coder:30b` (18 GB). Memory is tight when the Colima VM also runs.
- **Colima:** the profile `nexus` (socket `~/.colima/nexus/docker.sock`) is the dedicated verifier VM. Since OpenAI Codex restarted it with `--mount none` on 2026-12-02 it shares no host folder (a live check on 2026-12-03 confirmed none). The verifier refuses to run if it does (VERI-3). Another daemon is used only when named in `NEXUS_VERIFY_FALLBACK_SOCKET`.
- **Signing:** there is no Developer ID, so only unsigned or ad-hoc local builds are possible.
