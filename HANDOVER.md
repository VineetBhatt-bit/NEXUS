# NEXUS AI — Handover

Copyright (c) 2026 Vineet Bhatt.

This is the agent-independent continuity file. Any coding agent (Claude Code, Codex or another) reads this first and updates it before ending a session.

| | |
|---|---|
| Last updated | 2026-11-29, by Claude Code |
| Current phase | Phase 1.1 complete with this commit; Phase 1.2 next |
| Overall completion | ≈ 30 % (see [PROJECT_STATUS.md](PROJECT_STATUS.md)) |

## Current project status

- **All targets compile,** including the SwiftUI desktop app (`NexusDesktop`).
- **The desktop app has never been launched.** It has no `.app` bundle, so it has no Info.plist usage strings, and macOS permission requests for the microphone, speech and screen are expected to fail (DESK-3).
- **Isolated code execution** has never run end to end, because no runner image has been built.
- **Real model inference** has never been exercised through the engine.
- **Licence:** none adopted. **Publishing:** none.

Full findings: [PROJECT_AUDIT.md](PROJECT_AUDIT.md). That file is a snapshot of the Codex baseline and is not updated.

## Last completed task

Phase 1.1: fixed the desktop build.

- Changed the bare regex literal in `SessionViews.swift` to `#/…/#`.
- Split 13 multi-variable property-wrapper declarations into one per line:
  - `Workspace.swift`: 10
  - `SessionViews.swift`: 1
  - `LibraryPanel.swift`: 1
  - `SettingsPanel.swift`: 1
- Made `scripts/swift.sh` executable.

## Latest successful build

2026-11-29, Swift 6.4.2 with the Xcode 27.2 SDK, via `./scripts/swift.sh build`.

- **Result:** all targets compile.
- **Two warnings remain**, both pre-existing:
  - `Sources/NexusDesktop/LibraryPanel.swift:30`: a main-actor static method is called from `Task.detached`. This becomes an error in Swift 6 language mode (DESK-15).
  - `Sources/NexusDesktop/Workspace.swift:179`: a `[weak self]` capture inside a task that already captures `self` strongly.

## Latest verified tests

2026-11-29, full suite in the repository via `./scripts/swift.sh test`:

- 23 XCTest cases: 22 passed, 1 skipped (`testLiveContainerCases`, opt-in), 0 failed.
- The Vision OCR test took 28.1 s on its first run and 0.19 s once macOS had loaded its OCR model.
- No real Ollama, Docker or cloud call has been tested. The 4 engine-level inference tests use a `URLProtocol` fixture.

## Recent commits

| Commit | Summary |
|---|---|
| (this commit) | Fix desktop build: regex literal and multi-variable property wrappers |
| `f7d2138` | Add audit, status, roadmap and agent handover documents |
| `c0a5e81` | Harden .gitignore for signing material and local state |
| `0a26599` | Import Codex baseline unchanged |

## Active architectural decisions

- **SwiftPM-only project, no Xcode project.** A script will assemble the `.app` bundle (Phase 1.2).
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

1. Write an app bundle script and do a launch smoke test (Phase 1.2).
2. Run one real end-to-end answer from `qwen3-coder:30b` (Phase 1.3).
3. Fix the priority privacy and data-loss defects: CAP-1 (high); STO-1/DESK-8, STO-4, DESK-6 (medium) (Phase 1.4).

## Known bugs (most important)

| ID | Summary |
|---|---|
| DESK-3 / CAP-9 | There is no app bundle, so permission usage strings are missing at runtime. |
| CAP-1 | Secret redaction misses environment-variable style keys. |
| STO-1, DESK-8 | Silent re-keying makes history unreadable. |
| STO-4 | Erase is not a cryptographic erase. |
| DESK-6 | Context toggles leak OCR and profile text into Coding and Mock requests. |
| VER-5 | An empty test case passes vacuously. |
| CAP-3 | Steady background noise keeps the speech gate open, so utterances end only at the 40 s cap. |
| INT-4 | Hybrid fallback silently drops images. |

Fixed: DESK-1 and DESK-2 (build), in Phase 1.1.

## Outstanding dependencies and blockers

- **Licence decision** (owner). AGPL-3.0 text sits in `LICENSE` as a proposal only.
- **Apple Developer ID** (owner, paid). Needed for Developer ID signing and notarisation. Ad-hoc signing works without it.
- **Verifier runner image.** Not built. `scripts/verification-build.sh core` needs network access to Debian mirrors.
- **Cloud provider keys** (owner). None configured; only needed for live cloud tests.
- **GitHub remote.** Not configured. Do not add one or push without owner approval.

## Exact next steps (Phase 1.2)

1. **Add `scripts/build-app.sh`.** It should:
   - build `NexusDesktop` in release mode for arm64
   - assemble `dist/NEXUS AI.app/Contents/{MacOS,Resources}`
   - copy the binary and `packaging/Info.plist`
   - sign it ad hoc with `codesign --force --options runtime --entitlements packaging/entitlements.plist --sign -`
2. **Generate `Nexus.icns` from `assets/mark.svg`.** Render the iconset PNG sizes with a tool that is actually available on the machine; check AppKit/`NSImage`, `qlmanage` or `rsvg-convert` first. Then run `iconutil -c icns`. `Info.plist` already names `Nexus.icns`.
3. **Create `script/build_and_run.sh`**, which `.codex/environments/environment.toml` already references. It runs the bundle script and opens the app.
4. **Launch the app** and confirm:
   - the main window renders and each sidebar page opens
   - nothing errors in the unified log (`log show --predicate 'process == "NexusDesktop"' --last 5m`)
   - a permission request shows NEXUS AI's own usage text
5. **Record the result here and commit.** `dist/` is already ignored by git.

## Session log

| Date | Agent | Summary |
|---|---|---|
| 2026-11-29 | OpenAI Codex | Built the initial tree in parallel sub-sessions (about 10 minutes). Stopped before compiling the app or packaging. |
| 2026-11-29 | Claude Code | Audit. Baseline commit `0a26599`, `.gitignore` commit `c0a5e81`, Phase 0 documents `f7d2138`. Phase 1.1 build fix: all targets compile, 22 pass and 1 skipped. |
