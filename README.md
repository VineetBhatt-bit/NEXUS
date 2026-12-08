# NEXUS AI

A native macOS assistant for technical interview preparation and permitted live technical help, built with Swift and SwiftUI for Apple Silicon. It runs local models through Ollama, transcribes speech and reads a selected screen region on the device, and checks code only inside network-less containers.

Copyright (c) 2026 Vineet Bhatt. Licensed under the GNU Affero General Public License, version 3 only. See [LICENSE](LICENSE) and [NOTICE](NOTICE).

## Status

Early development. **Not releasable yet.** The app builds, launches and streams answers from a local model, but most pages and the permission-gated features (microphone, speech and screen capture) have not been tested in the running app. Isolated code execution has run end to end only in the opt-in live container tests, which passed one fixture in each of the nine languages on 2026-12-03 ([record](benchmarks/results/2026-12-03-live-runs.md)), not yet from the app's Coding page. See [PROJECT_STATUS.md](PROJECT_STATUS.md) for what is verified, [DEVELOPMENT_ROADMAP.md](DEVELOPMENT_ROADMAP.md) for what comes next, and [HANDOVER.md](HANDOVER.md) for the latest session notes.

## Principles

- **Local first.** Cloud providers are used only with consent given for the session and checked on every request.
- **Explicit capture.** Microphone and screen capture start only from an explicit user action. Recognised screen text is redacted before use.
- **No concealment.** The app contains no feature that hides it from screen sharing or recording, evades proctoring, or conceals assistance from an interviewer. Its floating answer panel (Session > Show Answer Panel) is an ordinary window: it appears in any share or recording that includes it. A test fails if the source names one of four known APIs that can hide a window from capture. Obtain the participants' permission before using it in a live interview.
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
