# NEXUS AI — Handover

Copyright (c) 2026 Vineet Bhatt.

This is the agent-independent continuity file. Any coding agent (Claude Code, Codex or another) reads this first and updates it before ending a session.

| | |
|---|---|
| Last updated | 2026-11-29, by Claude Code |
| Current phase | Phase 1.4 in progress: CAP-1 fixed with this commit; STO-1/DESK-8 next |
| Overall completion | ≈ 33 % (see [PROJECT_STATUS.md](PROJECT_STATUS.md)) |

## Current project status

- **All targets compile.**
- **`scripts/build-app.sh` builds an ad-hoc-signed `dist/NEXUS AI.app`.** It launches and shows its main window.
- **Real local inference works through the engine.** An opt-in integration test streams an answer from `qwen3-coder:30b` via `InferenceEngine` (Phase 1.3).
- **Not yet exercised in the running app:** individual pages, and the permission-gated features (microphone, speech, screen).
- **Isolated code execution** has never run end to end, because no runner image has been built.
- **Cloud providers** have never been called; the cloud path is mock-tested only.
- **Licence:** none adopted. **Publishing:** none.

Full findings: [PROJECT_AUDIT.md](PROJECT_AUDIT.md). That file is a snapshot of the Codex baseline and is not updated.

## Last completed task

Phase 1.4, first item: CAP-1, screen-text redaction.

- **Code move.** Redaction moved from `ScreenAnalysis.swift` into `Sources/NexusCapture/ScreenPrivacy.swift`. Codex's single line rule, which redacted any `password`/`api_key` line regardless of its value, was replaced with three parts:
  - **Token formats:** GitHub, OpenAI, Stripe, Groq, Hugging Face, GitLab, Google, AWS, Slack, npm, PyPI, SendGrid, Vault, JWT, Telegram, and Slack and Discord webhooks.
  - **In-place value redaction:** URL user-info passwords, `curl -u`, credential flags, query-string keys, `IDENTIFIED BY`, `ENV NAME value`, and `setenv("NAME", "value")` pairs.
  - **An assignment classifier.** It has strong and weak credential names (camelCase, acronyms, suffixes such as `_PROD`, glued forms such as `PGPASSWORD`) and value kinds (code reference, placeholder, generated literal, plain word). It also tells a separator inside a string (`input("Password: ")`) from a real assignment.
- **Tests:** `Tests/NexusCaptureTests/RedactionTests.swift`, 6 tests covering 36 credential lines, 14 provider token formats, 15 partial redactions and 53 ordinary lines that must stay unchanged.
- **Verification:**
  - Two independent reviewers attacked the first version with real probes (207 leak lines, 252 code lines). It leaked typed declarations and connection strings, and it damaged lexer and tokenizer code. Both problems are fixed.
  - Final result on those probe lines:

    | Probe set | Codex's original | Final code |
    |---|---|---|
    | Leak lines redacted | 43 / 207 | 133 / 207 |
    | Ordinary lines altered | 158 / 252 | 68 / 252 |

    All 68 remaining alterations come from the separate CAP-2, CAP-17 and CAP-18 rules.
  - Probe inputs and binaries are in the session scratchpad. They are not committed.

## Previous task: Phase 1.3

First real end-to-end inference.

- **New test:** `Tests/NexusIntelligenceTests/LiveOllamaTests.swift`, skipped unless `NEXUS_LIVE_OLLAMA=1`.
- **What it exercises:** the production `InferenceEngine()` through its public API only, with no mocks. It reads the real Ollama inventory, asks one short technical question in local mode with the cache off, and asserts that the answer routes to Ollama, streams in several fragments, is non-empty, and mentions logarithmic time.

### Observations (2026-11-29)

These are single runs, not benchmarks. Question: "In two sentences: what is the time complexity of binary search on a sorted array, and why?" Model: `qwen3-coder:30b` (30.5B mixture-of-experts, Q4_K_M, 18.6 GB on disk). Ollama 0.34.2 on an M4 Pro with 24 GB.

| Run | Condition | First text | Total | Fragments | Result |
|---|---|---|---|---|---|
| 1 | Cold: model loaded on demand | 21.99 s | 25.81 s | 129 | Pass; answer "O(log n)" with explanation |
| 2 | Warm, right after the cold load, under memory pressure | 5.39 s | 7.09 s | 73 | Pass |
| 3 | Warm, identical prompt repeated | 0.12 s | 2.03 s | 99 | Pass. Ollama likely reused its prompt cache, so this is **not** representative of a new question. |

**Other findings:**
- **Context size.** Ollama loaded the model with a **4,096-token context**, using 18.9 GB, of which 17.9 GB was on the GPU. The engine never sets `num_ctx`, so longer prompts would be cut silently. This confirms INT-2.
- **Memory.** Free memory fell from 67% to 14% during the cold load, and swap grew from 2.7 GB to 11.6 GB. After the test, the model was unloaded with `keep_alive: 0`, and free memory returned to 80%.
- **Instruction following.** The model added bold headings despite the "two sentences" instruction. This is a minor point.

## Latest successful build

2026-11-29, Swift 6.4.2 with the Xcode 27.2 SDK.

- `./scripts/swift.sh build` compiles all targets, with 2 pre-existing warnings:
  - `LibraryPanel.swift:30` (DESK-15)
  - `Workspace.swift:179`
- `./scripts/build-app.sh release` produces `dist/NEXUS AI.app`: arm64, ad-hoc signed with the hardened runtime, 4 usage strings embedded. It passes `codesign --verify --strict`.

## Latest verified tests

2026-11-29, full suite via `./scripts/swift.sh test`:

- **Default run:** 30 XCTest cases, 28 passed, 2 skipped (`testLiveContainerCases` and `testStreamsARealLocalAnswer`, both opt-in), 0 failed.
- **Live Ollama test** with `NEXUS_LIVE_OLLAMA=1`: 3 of 3 runs passed (see the table above).
- **Never tested:** Docker execution and cloud providers.

## Launch smoke test (Phase 1.2, 2026-11-29)

**Verified:**
- The app starts, and an on-screen 1180×790 window appears.
- Its only TCP connection is to the Ollama inventory on loopback.
- No crash reports.

**Not verified:**
- Window contents and pages.
- A live permission prompt.
- The unified log, which this shell cannot read.

**Observation:** in the first scripted relaunch, the new copy exited within about 4 s. This did not reproduce in three further runs. The cause is unknown; see the Phase 1.2 commit message.

## Recent commits

| Commit | Summary |
|---|---|
| (this commit) | Rewrite screen-text redaction with a regression corpus (CAP-1) |
| `c20ba1d` | Add opt-in live Ollama integration test |
| `6da4fe6` | Add app bundle, icon and build-and-run scripts |
| `4bd7e5c` | Fix desktop build: regex literal and multi-variable property wrappers |
| `f7d2138` | Add audit, status, roadmap and agent handover documents |
| `c0a5e81` | Harden .gitignore for signing material and local state |
| `0a26599` | Import Codex baseline unchanged |

## Active architectural decisions

- **SwiftPM-only project, no Xcode project.** `scripts/build-app.sh` assembles the `.app` bundle. The icon is generated from the SVG at build time.
- **Module boundaries:**
  - capture: no network, no writes
  - intelligence: the only module with network access
  - verification: Docker only
  - storage: SQLite and Keychain
  - desktop: composes the others
- **Local first.** Ollama on loopback for inference, and Apple on-device Speech and Vision for transcription and OCR. Cloud use needs explicit session-level consent (checked on every request) and per-source context scope.
- **Isolated execution.** Untrusted code runs only in hardened, network-less containers. The dedicated Colima `nexus` VM is preferred, but the runtime currently falls back to any local Docker socket it finds.
- **Storage.** Record payloads are encrypted with AES-GCM; the key is held in the Keychain.
- **Testing.** Live tests (Ollama, Docker) are opt-in through environment variables and kept in separate test cases from mocked tests.
- **Code style.** Existing code is not mass-reformatted. Code that is touched gets one statement per line.

## Remaining tasks

See [DEVELOPMENT_ROADMAP.md](DEVELOPMENT_ROADMAP.md). The next items in order:

1. Phase 1.4: fix the remaining priority privacy and data-loss defects, each with regression tests: STO-1/DESK-8, STO-4 and DESK-6 (all medium). CAP-1 is done.
2. Click through every page, and trigger the microphone and screen permission prompts once by hand, recording the results.
3. Phase 5 work on INT-2: set `num_ctx` deliberately, now that a 4,096-token default has been observed.

## Known bugs (most important)

| ID | Summary |
|---|---|
| CAP-2 | The digit-run redaction rule erases ordinary numbers in coding problems: `MOD = 1000000007`, sample inputs, timestamps, floats. |
| CAP-17 (new) | The email redaction rule spans line breaks and matches Python `@` matrix multiplication, decorators and `git@host:` remotes. |
| CAP-18 (new) | The Bearer redaction rule matches prose ("Bearer tokens are…") and spans line breaks. |
| STO-1, DESK-8 | Silent re-keying makes history unreadable. |
| STO-4 | Erase is not a cryptographic erase. |
| DESK-6 | Context toggles leak OCR and profile text into Coding and Mock requests. |
| INT-2 | No context-window management. Ollama runs with a 4,096-token context (observed). |
| VER-5 | An empty test case passes vacuously. |
| CAP-3 | Steady background noise keeps the speech gate open, so utterances end only at the 40 s cap. |
| INT-4 | Hybrid fallback silently drops images. |

Fixed:
- DESK-1 and DESK-2 (build) in Phase 1.1.
- DESK-3/CAP-9 (no bundle) in Phase 1.2, although a live permission prompt has not been observed yet.
- CAP-1 (redaction) in Phase 1.4. The known remaining redaction leaks are listed in DEVELOPMENT_ROADMAP.md, Phase 4.

## Outstanding dependencies and blockers

- **Licence decision** (owner). AGPL-3.0 text sits in `LICENSE` as a proposal only.
- **Apple Developer ID** (owner, paid). Needed for Developer ID signing and notarisation. Ad-hoc signing works without it.
- **Verifier runner image.** Not built. `scripts/verification-build.sh core` needs network access to Debian mirrors.
- **Cloud provider keys** (owner). None configured; only needed for live cloud tests.
- **GitHub remote.** Not configured. Do not add one or push without owner approval.

## Exact next steps (Phase 1.4, one defect per commit)

1. ~~CAP-1: secret redaction.~~ Done (see "Last completed task").
2. **STO-1 and DESK-8: silent re-keying** (`Sources/NexusStorage/Credentials.swift:43`, `Vault.swift:80–96`).
   - When the Keychain key is missing but `sessions.sqlite` has rows, raise a distinct error instead of silently creating a new key.
   - Make one undecryptable row not block loading the others or the profile.
   - Test with a temporary vault directory.
   - The Keychain path has no tests yet. Inject the key source so tests do not touch the real login keychain.
3. **STO-4: erase.** Erase should destroy the vault key and delete `sessions.sqlite` together with its `-journal`, `-wal` and `-shm` files. Exclude the vault directory from backups. Add tests.
4. **DESK-6: context toggles.** Scope the OCR, profile and history context toggles to the page that shows them, so Coding and Mock requests do not silently include Live context. Extract the request-building logic so it can be unit-tested.
5. **After each fix:** run `./scripts/swift.sh test`, update this file and PROJECT_STATUS.md, and commit.

## Session log

| Date | Agent | Summary |
|---|---|---|
| 2026-11-29 | OpenAI Codex | Built the initial tree in parallel sub-sessions (about 10 minutes). Stopped before compiling the app or packaging. |
| 2026-11-29 | Claude Code | Audit. Commits `0a26599` (baseline), `c0a5e81` (.gitignore), `f7d2138` (Phase 0 documents), `4bd7e5c` (build fix), `6da4fe6` (app bundle), `c20ba1d` (live Ollama test, 3/3 passes), and Phase 1.4 CAP-1 (redaction rewrite, adversarially probed). |
