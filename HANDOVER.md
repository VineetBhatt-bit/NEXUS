# NEXUS AI — Handover

Copyright (c) 2026 Vineet Bhatt.

This is the agent-independent continuity file. Any coding agent (Claude Code, Codex or another) reads this first and updates it before ending a session.

| | |
|---|---|
| Last updated | 2026-11-29, by Claude Code |
| Current phase | Phase 1.2 complete with this commit; Phase 1.3 next |
| Overall completion | ≈ 32 % (see [PROJECT_STATUS.md](PROJECT_STATUS.md)) |

## Current project status

- **All targets compile.**
- **`scripts/build-app.sh` builds an ad-hoc-signed `dist/NEXUS AI.app`.** It launches and shows its main window.
- **Individual pages and permission-gated features** (microphone, speech, screen) have not been exercised in the running app.
- **Isolated code execution** has never run end to end, because no runner image has been built.
- **Real model inference** has never been exercised through the engine. The app only reads the Ollama model list at startup.
- **Licence:** none adopted. **Publishing:** none.

Full findings: [PROJECT_AUDIT.md](PROJECT_AUDIT.md). That file is a snapshot of the Codex baseline and is not updated.

## Last completed task

Phase 1.2: built the app bundle and ran a launch smoke test. Three files were added:

| File | What it does |
|---|---|
| `scripts/build-app.sh [release\|debug]` | Builds `NexusDesktop` for arm64, assembles `dist/NEXUS AI.app` with `packaging/Info.plist` and a generated `Nexus.icns`, and signs it ad hoc with the hardened runtime and `packaging/entitlements.plist`. |
| `scripts/make-icon.swift` | Renders `assets/mark.svg` into an `.iconset` using AppKit's built-in SVG support, with no third-party tools. `iconutil` then makes the `.icns`. |
| `script/build_and_run.sh [debug\|release]` | The command behind the Codex "Run" action. It builds the bundle, quits a running copy (waiting up to 5 s for it to exit), and opens the new build. |

## Latest successful build

2026-11-29, Swift 6.4.2 with the Xcode 27.2 SDK.

- `./scripts/swift.sh build` compiles all targets, with 2 pre-existing warnings:
  - `LibraryPanel.swift:30` (DESK-15)
  - `Workspace.swift:179`
- `./scripts/build-app.sh release` finishes in about 13 s.
- **What the bundle check found:**

  | Check | Result |
  |---|---|
  | Architecture | arm64 only |
  | Bundle ID | `dev.vineetbhatt.nexusai` |
  | Usage strings | All four present (microphone, speech, screen, system audio) |
  | Signature | Ad hoc, flags `adhoc,runtime` |
  | Entitlements | `com.apple.security.device.audio-input` |
  | Icon | 121 KB `.icns` |
  | `codesign --verify --strict` | Passes |
  | Gatekeeper (`spctl --assess`) | Rejects it, as expected for ad hoc. A locally built copy still opens because it carries no quarantine flag. |

## Launch smoke test (2026-11-29)

**Verified:**
- `open "dist/NEXUS AI.app"` starts `NexusDesktop` (about 130 MB resident).
- The window server lists an on-screen 1180×790 window, the size the code requests.
- The app holds a loopback connection to Ollama at `127.0.0.1:11434` (its startup inventory read) and no other TCP connections.
- No crash reports were produced.

**Not verified:**
- **Visual content:** the window contents and the 12 sidebar pages. This shell has no Screen Recording or Accessibility permission, and none was requested.
- **The unified log:** `log show` returns nothing from this shell, even for WindowServer.
- **A real permission prompt.**

**Observation:** in the first `script/build_and_run.sh` run, the newly opened copy exited within about 4 s and left no crash report. It did not reproduce in three further runs, including the same release-to-debug sequence. The cause is unknown. One possibility: the window was closed by hand, and the app quits when its last window closes (`NexusApp.swift`).

## Latest verified tests

2026-11-29, full suite in the repository via `./scripts/swift.sh test`:

- 23 XCTest cases: 22 passed, 1 skipped (`testLiveContainerCases`, opt-in), 0 failed.
- No real Ollama, Docker or cloud call has been tested. The 4 engine-level inference tests use a `URLProtocol` fixture.

## Recent commits

| Commit | Summary |
|---|---|
| (this commit) | Add app bundle, icon and build-and-run scripts |
| `4bd7e5c` | Fix desktop build: regex literal and multi-variable property wrappers |
| `f7d2138` | Add audit, status, roadmap and agent handover documents |
| `c0a5e81` | Harden .gitignore for signing material and local state |
| `0a26599` | Import Codex baseline unchanged |

## Active architectural decisions

- **SwiftPM-only project, no Xcode project.** `scripts/build-app.sh` assembles the `.app` bundle. The icon is generated from the SVG at build time, so no binary icon is committed.
- **Module boundaries:**
  - capture: no network, no writes
  - intelligence: the only module with network access
  - verification: Docker only
  - storage: SQLite and Keychain
  - desktop: composes the others
- **Local first.** Ollama on loopback for inference, and Apple on-device Speech and Vision for transcription and OCR. Cloud use needs explicit session-level consent (checked on every request) and per-source context scope.
- **Isolated execution.** Untrusted code runs only in hardened, network-less containers. The dedicated Colima `nexus` VM is preferred, but the runtime currently falls back to any local Docker socket it finds.
- **Storage.** Record payloads are encrypted with AES-GCM; the key is held in the Keychain.
- **Code style.** Existing code is not mass-reformatted. Code that is touched gets one statement per line.

## Remaining tasks

See [DEVELOPMENT_ROADMAP.md](DEVELOPMENT_ROADMAP.md). The next items in order:

1. Run one real end-to-end answer from `qwen3-coder:30b` (Phase 1.3).
2. Fix the priority privacy and data-loss defects: CAP-1 (high); STO-1/DESK-8, STO-4, DESK-6 (medium) (Phase 1.4).
3. Click through every page, and trigger the microphone and screen permission prompts once by hand, recording the results.

## Known bugs (most important)

| ID | Summary |
|---|---|
| CAP-1 | Secret redaction misses environment-variable style keys. |
| STO-1, DESK-8 | Silent re-keying makes history unreadable. |
| STO-4 | Erase is not a cryptographic erase. |
| DESK-6 | Context toggles leak OCR and profile text into Coding and Mock requests. |
| VER-5 | An empty test case passes vacuously. |
| CAP-3 | Steady background noise keeps the speech gate open, so utterances end only at the 40 s cap. |
| INT-4 | Hybrid fallback silently drops images. |

Fixed: DESK-1 and DESK-2 (build) in Phase 1.1; DESK-3/CAP-9 (no bundle) in Phase 1.2, although a live permission prompt has not been observed yet.

## Outstanding dependencies and blockers

- **Licence decision** (owner). AGPL-3.0 text sits in `LICENSE` as a proposal only.
- **Apple Developer ID** (owner, paid). Needed for Developer ID signing and notarisation. Ad-hoc signing works without it.
- **Verifier runner image.** Not built. `scripts/verification-build.sh core` needs network access to Debian mirrors.
- **Cloud provider keys** (owner). None configured; only needed for live cloud tests.
- **GitHub remote.** Not configured. Do not add one or push without owner approval.

## Exact next steps (Phase 1.3)

1. **Add an opt-in live test** to `Tests/NexusIntelligenceTests`, skipped unless `NEXUS_LIVE_OLLAMA=1`. It should:
   - call `InferenceEngine.localModels()` against the real Ollama
   - send one short technical question through `InferenceEngine.answer` in local mode
   - assert that text fragments stream and the generation completes
   - record time to first token and total time
2. **Watch memory.** `qwen3-coder:30b` takes 18 GB of a 24 GB machine, and the Colima `nexus` VM holds 3 GiB. Ask the owner before stopping the VM if memory pressure appears.
3. **Run it:** `NEXUS_LIVE_OLLAMA=1 ./scripts/swift.sh test --filter InferenceTests`. Record the model, prompt, timings and outcome here. They are single-run observations, not benchmarks.
4. **Commit,** then update PROJECT_STATUS.md.

## Session log

| Date | Agent | Summary |
|---|---|---|
| 2026-11-29 | OpenAI Codex | Built the initial tree in parallel sub-sessions (about 10 minutes). Stopped before compiling the app or packaging. |
| 2026-11-29 | Claude Code | Audit. Baseline commit `0a26599`, `.gitignore` commit `c0a5e81`, Phase 0 documents `f7d2138`, Phase 1.1 build fix `4bd7e5c`, Phase 1.2 app bundle and launch smoke test. |
