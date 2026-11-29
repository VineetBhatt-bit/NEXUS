# NEXUS AI — Handover

Copyright (c) 2026 Vineet Bhatt.

This is the agent-independent continuity file. Any coding agent (Claude Code, Codex or another) reads this first and updates it before ending a session.

| | |
|---|---|
| Last updated | 2026-11-29, by Claude Code |
| Current phase | Phase 0 complete with this commit; Phase 1 next |
| Overall completion | ≈ 30 % (see [PROJECT_STATUS.md](PROJECT_STATUS.md)) |

## Current project status

- **Four library modules** exist and compile: capture, intelligence, verification and storage.
- **The SwiftUI desktop app** (`NexusDesktop`) is written but **does not compile**, so it has never run.
- **Isolated code execution** has never run end to end, because no runner image has been built.
- **Real model inference** has never been exercised through the engine.
- **Licence:** none adopted. **Publishing:** none.

Full findings: [PROJECT_AUDIT.md](PROJECT_AUDIT.md).

## Last completed task

Phase 0: the codebase was audited and the continuity documents were written. That produced PROJECT_AUDIT.md, PROJECT_STATUS.md, DEVELOPMENT_ROADMAP.md, CLAUDE.md and this file.

## Latest successful build

2026-11-29, Swift 6.4.2 with the Xcode 27.2 SDK, via `bash scripts/swift.sh build`.

- **Succeeds:** NexusStorage, NexusCapture, NexusIntelligence, NexusVerification, NexusBench.
- **Fails:** NexusDesktop (DESK-1, DESK-2).
- **Fix verified on a scratch copy:** the 14 code edits in steps 1–2 of "Exact next steps" (1 regex, 13 declarations) make the full package compile, with 2 warnings.

## Latest verified tests

2026-11-29, on a scratch copy with the desktop target removed from the manifest:

- 23 XCTest cases: 22 passed, 1 skipped (`testLiveContainerCases`, opt-in), 0 failed.
- All inference tests use mocked transport. No real Ollama, Docker or cloud call has been tested.

## Recent commits

| Commit | Summary |
|---|---|
| (this commit) | Add audit, status, roadmap, CLAUDE.md and handover documents |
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

1. Fix the desktop build and make `scripts/swift.sh` executable (Phase 1.1).
2. Write an app bundle script and do a launch smoke test (Phase 1.2).
3. Run one real end-to-end answer from `qwen3-coder:30b` (Phase 1.3).
4. Fix the priority privacy and data-loss defects: CAP-1 (high); STO-1/DESK-8, STO-4, DESK-6 (medium) (Phase 1.4).

## Known bugs (most important)

| ID | Summary |
|---|---|
| DESK-1, DESK-2 | The desktop target does not compile. |
| DESK-3 / CAP-9 | There is no app bundle, so permission usage strings are missing at runtime. |
| CAP-1 | Secret redaction misses environment-variable style keys. |
| STO-1, DESK-8 | Silent re-keying makes history unreadable. |
| STO-4 | Erase is not a cryptographic erase. |
| DESK-6 | Context toggles leak OCR and profile text into Coding and Mock requests. |
| VER-5 | An empty test case passes vacuously. |
| CAP-3 | Steady background noise keeps the speech gate open, so utterances end only at the 40 s cap. |
| INT-4 | Hybrid fallback silently drops images. |

## Outstanding dependencies and blockers

- **Licence decision** (owner). AGPL-3.0 text sits in `LICENSE` as a proposal only.
- **Apple Developer ID** (owner, paid). Needed for signing and notarisation.
- **Verifier runner image.** Not built. `scripts/verification-build.sh core` needs network access to Debian mirrors.
- **Cloud provider keys** (owner). None configured; only needed for live cloud tests.
- **GitHub remote.** Not configured. Do not add one or push without owner approval.

## Exact next steps (Phase 1.1)

1. In `Sources/NexusDesktop/SessionViews.swift:54`, change the bare regex `/\b(func|…|package)\b/` to `#/\b(func|…|package)\b/#`.
2. Split each multi-variable property-wrapper declaration into one declaration per line:
   - `Workspace.swift`: lines 35, 38, 39, 40, 41, 42, 43, 51, 52, 53
   - `SessionViews.swift:63`
   - `LibraryPanel.swift:10`
   - `SettingsPanel.swift:8`
3. Make the wrapper executable: `chmod +x scripts/swift.sh`.
4. Run `bash scripts/swift.sh build`, then `bash scripts/swift.sh test`. Expect 22 passed and 1 skipped.
5. Commit, then update this file and PROJECT_STATUS.md.

## Session log

| Date | Agent | Summary |
|---|---|---|
| 2026-11-29 | OpenAI Codex | Built the initial tree in parallel sub-sessions (about 10 minutes). Stopped before compiling the app or packaging. |
| 2026-11-29 | Claude Code | Audit. Baseline commit `0a26599`, `.gitignore` commit `c0a5e81`, Phase 0 documents. |
