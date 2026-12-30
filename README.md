# NEXUS AI

A native macOS assistant for technical interview preparation and permitted live technical help, built with Swift and SwiftUI for Apple Silicon. It runs local models through Ollama, transcribes speech and reads a selected screen region on the device, and checks code only inside network-less containers.

Copyright (c) 2026 Vineet Bhatt. Licensed under the GNU Affero General Public License, version 3 only. See [LICENSE](LICENSE) and [NOTICE](NOTICE).

## Status

Early development. **Not releasable yet.** The latest release-candidate check, of commit `34a1b4d` on 2026-12-27, found none of the 22 release criteria fully met and 8 partly met ([record](docs/releases/release-candidate-check-2026-12-27.md)). In a clean clone of that commit the app built with 0 warnings and the full suite passed: 859 tests, 17 opt-in tests skipped, 0 failures. The app's view-model tests use mocks, so a passing suite is not end-to-end verification. The app was launched once from a locally built disk image, watching only the process. Its inference engine streamed a real answer from a local model in the opt-in live test, which last passed on 2026-12-30, on `48308bd` ([record](benchmarks/results/2026-12-30-live-runs.md)). Most pages and the permission-gated features (microphone, speech and screen capture) have not been checked in the running app. Isolated code execution has run end to end only in the opt-in live container tests, which passed one fixture in each of the nine languages on 2026-12-03 ([record](benchmarks/results/2026-12-03-live-runs.md)), not yet from the app's Coding page. See [PROJECT_STATUS.md](PROJECT_STATUS.md) for what is verified, [DEVELOPMENT_ROADMAP.md](DEVELOPMENT_ROADMAP.md) for what comes next, and [HANDOVER.md](HANDOVER.md) for the latest session notes.

## Principles

<!-- Draft pending the owner's approval (release criterion 9): the "experimental, tested with mocks only" label, added 2026-12-30. -->
- **Local first.** Cloud providers are optional and experimental, tested with mocks only: no real provider has been called. They are used only with consent given for the session and checked when each request starts, and they receive only the sources the user allows.
- **Explicit capture.** Microphone and screen capture start only from an explicit user action, after the session's consent switch is on. Recognised screen text is masked before use, though masking misses some secrets; transcripts, typed questions and the profile pass only a lighter filter (see [PRIVACY.md](PRIVACY.md)).
- **No concealment.** The app contains no feature that hides it from screen sharing or recording, evades proctoring, or conceals assistance from an interviewer. Its floating answer panel (Session > Show Answer Panel) is an ordinary window that keeps macOS's default capture setting, so a share or recording that includes it shows it; an opt-in test checks the setting, and a real share has not been checked yet. A test fails if the source names one of four known APIs that can hide a window from capture. Obtain the participants' permission before using it in a live interview.
- **Isolated execution.** Generated or submitted code runs only inside hardened, network-less containers, never on the host.

## Build and test

Requirements: macOS on Apple Silicon, Xcode (the wrapper script selects it), and Ollama for local answers.

```bash
bash scripts/swift.sh build
bash scripts/swift.sh test
./scripts/build-app.sh          # ad-hoc-signed release build in dist/
./script/build_and_run.sh       # debug build, then launch
```

Test permission-gated features from the app bundle, not from `swift run`, because macOS needs the bundle's usage strings before it grants microphone, speech or screen access. Live Ollama and Docker tests are opt-in; see [CLAUDE.md](CLAUDE.md) for the environment variables.
