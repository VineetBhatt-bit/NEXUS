# NEXUS AI — Project status

Copyright (c) 2026 Vineet Bhatt.

| | |
|---|---|
| Last updated | 2026-11-29 |
| Based on | DESK-10 commit, plus the audit in [PROJECT_AUDIT.md](PROJECT_AUDIT.md) |
| Overall weighted completion | **≈ 36 %** (judgement, ±5 points) |
| Build | All targets compile (1 warning). `scripts/build-app.sh` produces an ad-hoc-signed `NEXUS AI.app` that launches and shows its main window. Pages and permission prompts have not been exercised yet. |
| Tests | Full suite: 121 XCTest cases, 119 pass, 2 skipped (the opt-in live Docker and live Ollama tests), 0 failed. When enabled, the live Ollama test passed 3 of 3 runs. |
| Release readiness | Not releasable |

Update this file after every development milestone. Keep [HANDOVER.md](HANDOVER.md) in step with it.

## How completion is scored

For each milestone, every specified capability is scored as follows:

| Situation | Credit |
|---|---|
| Implemented and exercised by a real (non-mocked) test or a verified run | Full |
| Implemented but never executed, only mock-tested, or blocked by the desktop build failure | Half |
| Absent | None |

The milestone percentage is the auditor's judgement of the share of that milestone's scope earned this way. Weights are the owner's. A file existing earns nothing by itself.

## Weighted milestones

| # | Milestone | Weight | Status | Estimate | Points | Basis |
|---|---|---|---|---|---|---|
| M1 | Architecture and foundation | 8 | Partially implemented | 60 % | 4.8 | Clean module split. Whole package compiles and the full test suite runs. Git history exists since `0a26599`. `Workspace` split into storage, answering, coding, mock interview and provider settings models with injected dependencies (Phase 2, parts 1 to 4); it is now a thin facade. No CI, no provider protocol. |
| M2 | Native macOS application and UI | 12 | Implemented but untested | 25 % | 3.0 | About 820 lines of SwiftUI covering 12 pages. Since Phase 1.2 the app bundle launches, its 1180×790 main window appears on screen, and it reads the Ollama inventory at startup. Individual pages not yet exercised. No menu bar extra, detected-question panel or per-answer latency display. |
| M3 | Audio capture and transcription | 12 | Implemented but untested | 35 % | 4.2 | Mic, speech detection, on-device Apple Speech, system audio all written. Only the speech gate and question heuristic are tested (synthetic values), plus the controller's idle state. No pause/resume. CAP-3 and CAP-8 open. |
| M4 | Screen intelligence and OCR | 10 | Partially implemented | 45 % | 4.5 | Vision OCR and masked freeze tested on generated frames. Redaction no longer damages code or problem data (CAP-2, CAP-17, CAP-18 fixed; measured on about 3,800 probe lines). ScreenCaptureKit stream never run. CAP-5 open. |
| M5 | AI reasoning and provider integration | 15 | Partially implemented | 33 % | 4.95 | Ollama plus one OpenAI-compatible endpoint. The local streaming path is verified against the real `qwen3-coder:30b` (Phase 1.3); the cloud path is mock-tested only. No native Anthropic, Gemini or Groq. Routing by keywords and file size. No backoff or token management. |
| M6 | Coding intelligence | 10 | Partially implemented | 30 % | 3.0 | Coding prompts. Docker verifier with host side tested and container side never run. 2 practice exercises. Keyword-only highlighting. VER-5 open. |
| M7 | Interview preparation and context | 7 | Partially implemented | 22 % | 1.54 | 12 interview modes sharing 10 instruction prompts, 3 fixed questions per track, profile import, encrypted history, history scoped per page (INT-18). No scoring, STAR builder, reports or token budgeting. |
| M8 | Local AI and offline functionality | 6 | Partially implemented | 40 % | 2.4 | Ollama inventory and streaming verified live with `qwen3-coder:30b`. Ollama loaded it with a 4,096-token context because the engine never sets one (INT-2). On-device speech and OCR. Warm-up unused. No MLX or whisper.cpp. Fixed Ollama host. |
| M9 | Security and privacy | 7 | Partially implemented | 62 % | 4.34 | Consent gating, encryption, parameterised SQL, container hardening. Screen-text redaction rewritten (CAP-1). Lost key no longer replaced (STO-1, DESK-8). Erase destroys the key and deletes the files, and the vault is excluded from Time Machine (STO-4). Screen text, images and the profile attach only to Live requests (DESK-6). Redaction now also covers Aadhaar, IBAN, bank account and UAN numbers and national phone formats. Open: the key is in the backed-up login keychain (STO-2, needs signing); no SECURITY, PRIVACY or THREAT_MODEL docs. |
| M10 | Testing and performance | 7 | Partially implemented | 30 % | 2.1 | 119 default-run tests, including 67 view-model tests with injected fakes (mocked, not end-to-end; mutation-checked), plus opt-in live Ollama and Docker tests. No UI tests, no CI, and no benchmark results (only single-run observations in HANDOVER.md). |
| M11 | Documentation, packaging and release | 6 | Partially implemented | 20 % | 1.2 | Module docs and audit/status docs. Ad-hoc-signed `.app` build script with generated icon. No README, `.dmg`, notarisation, CI or adopted licence. |
| | **Total** | **100** | | | **36.03** | |

## Feature status against the specification

Legend: ✅ complete · 🟡 partially implemented · 🧪 implemented but untested · ⛔ blocked · ⬜ not started

**Blocked** means the code exists but cannot be exercised yet. Nothing is currently blocked. Since Phase 1.2 the app bundle launches, so the UI features that were blocked are now implemented but untested. Permission-gated features (microphone, speech, screen) have not been tried in the running app.

### Real-time audio intelligence

| Feature | Status |
|---|---|
| Continuous mic capture with controls | 🧪 start/stop only |
| Streaming transcription with partial results | 🧪 |
| Automatic speech detection | 🟡 noise-floor defect CAP-3 |
| Question detection | 🟡 detected but unused (CAP-8) |
| Noise suppression | 🧪 via Apple voice processing |
| Start / pause / resume / stop | 🟡 pause and resume missing |
| Recording indicator | 🧪 |
| Permission-error handling | 🧪 |
| Speaker differentiation | 🟡 per-source labels only |

### Real-time screen intelligence

| Feature | Status |
|---|---|
| User-selected screen or window | 🧪 system picker |
| OCR | ✅ component-level |
| Code, error and question recognition | 🟡 keyword heuristics |
| Diagram analysis | 🟡 frozen image to a vision model, untested |
| Change detection | 🟡 whole-frame hash |
| Configurable capture frequency | ⬜ hard-coded cap of 2 fps |
| Explicit permissions and consent | 🧪 |

### AI reasoning engine

| Feature | Status |
|---|---|
| Provider abstraction | 🟡 no protocol |
| Local / cloud / hybrid modes | 🟡 |
| Fast / deep / coding routing | 🟡 keyword and file size |
| Fallback | 🟡 INT-4 |
| Cancellation, timeouts | 🧪 |
| Retries with backoff | 🟡 local only |
| Streaming | 🟡 local Ollama path verified live; cloud path mock-tested |
| Prompt-injection separation | 🟡 transcript not isolated (INT-3) |

### Coding intelligence

| Feature | Status |
|---|---|
| Analysis, complexity, edge cases, dry run, tests | 🧪 prompt instructions only |
| Syntax highlighting | 🧪 keyword colouring |
| Copy to clipboard | ⬜ selectable text only |
| Isolated execution | 🧪 runner image never built |

### Interview preparation

| Feature | Status |
|---|---|
| Mock technical and behavioural interviews | 🧪 |
| STAR practice | 🟡 single instruction line |
| Answer evaluation | ⬜ |
| Resume context | 🧪 |
| Session reports | ⬜ |

### Context and memory

| Feature | Status |
|---|---|
| Session context | 🟡 per page: the last 4 turns from the same page reach the prompt (the app passes 6) |
| Encrypted history and retention | 🟡 |
| Complete deletion | 🟡 erased from this Mac (key destroyed, files deleted); older backups still hold the database and the login keychain (STO-2) |
| Token management | ⬜ |

### User interface

| Feature | Status |
|---|---|
| Transcript, answer and code panels | 🧪 |
| Screen context panel | 🧪 |
| Model selector | 🧪 |
| Settings | 🧪 |
| Detected question | ⬜ |
| Latency display | 🧪 session first-token p50/p95/p99 only; no per-answer latency |
| Menu bar | ⬜ |
| Configurable shortcuts | ⬜ |

### Local AI

| Feature | Status |
|---|---|
| Ollama | 🟡 inventory and streaming verified live; fixed host; context size not set (INT-2) |
| On-device speech | 🧪 |
| MLX | ⬜ |
| Model health check | 🟡 inventory only |
| Quantised and memory-aware selection | ⬜ |

## Open blockers

1. ~~The desktop target does not compile (DESK-1, DESK-2).~~ Resolved in Phase 1.1: 14 edits (1 regex, 13 split declarations).
2. ~~There is no `.app` bundle step (DESK-3/CAP-9).~~ Resolved in Phase 1.2: `scripts/build-app.sh` embeds the Info.plist usage strings and entitlements. A real permission prompt has not been observed yet.
3. **The Docker verifier image has never been built,** so isolated execution is unproven.
4. ~~No licence decision has been made by the owner.~~ Resolved 2026-11-30: the owner adopted AGPL-3.0-only and published the repository at https://github.com/VineetBhatt-bit/NEXUS. The app is still not releasable.
5. **No Apple Developer ID signing identity has been found** (reported by Codex, not re-checked). Developer ID signing and notarisation are blocked; only ad-hoc-signed local builds are possible.

## Update log

| Date | Commit | Change |
|---|---|---|
| 2026-11-29 | `c0a5e81` | Initial status from the Claude Code takeover audit. |
| 2026-11-29 | `4bd7e5c` | Desktop target compiles; full suite 22 pass, 1 skipped. M1 50 → 55 %; M2 status Blocked → Implemented but untested. Total 30.1 → 30.5. |
| 2026-11-29 | `6da4fe6` | Ad-hoc-signed app bundle builds and launches; main window on screen. M2 20 → 25 %; M11 10 → 20 %; blocked UI features now implemented but untested. Total 30.5 → 31.7. |
| 2026-11-29 | `c20ba1d` | Real local answer streamed through `InferenceEngine` from `qwen3-coder:30b` (opt-in live test, 3/3 passes). M5 30 → 33 %; M8 30 → 40 %; M10 20 → 25 %. Total 31.7 → 33.1. |
| 2026-11-29 | `6d031c5` | Screen-text redaction rewritten (`ScreenPrivacy.swift`) with a 6-test regression corpus. On 459 adversarial probe lines it redacts 133 of 207 leak cases (Codex: 43) and alters 68 of 252 ordinary lines (Codex: 158; all 68 come from the separate CAP-2, CAP-17 and CAP-18 rules). M9 40 → 45 %. Total 33.1 → 33.45. |
| 2026-11-29 | `382bc02` | A lost Keychain key is no longer silently replaced; unreadable records are skipped and counted; the app warns, retries and can delete an unreadable vault. VaultTests 1 → 10. M9 45 → 50 %. Total 33.45 → 33.8. |
| 2026-11-29 | `5ac7856` | Erase destroys the key first, then deletes the files (never folders); the vault is excluded from Time Machine; the app texts are honest about older backups. VaultTests 10 → 16. M9 50 → 55 %. Total 33.8 → 34.15. |
| 2026-11-29 | `3f419a4` | Context and history scoped to their page through a tested pure `RequestBuilder`; deleting an answer removes it from later prompts. Phase 1.4 complete. M7 20 → 22 %; M9 55 → 60 %. Total 34.15 → 34.64. |
| 2026-11-29 | CAP-2/17/18 commit | Redaction rules for numbers, email and Bearer narrowed and broadened after two adversarial rounds: ordinary-line damage 158/252 → 0, 294/448 → 12, 3000/3000 → 55; leak lines caught 43/207 → 134. M4 40 → 45 %; M9 60 → 62 %. Total 34.64 → 35.28. |
| 2026-11-29 | Phase 2 split commit | `Workspace` split into a facade over `SavedData` (injected `VaultService`) and `AnswerSession` (injected `AnswerEngine`); views unchanged. 38 mocked view-model tests cover the Phase 1.4 storage and context flows, DESK-4 (fixed), and erase racing an open, a reload, a profile save, an answer save or a delete (fixed; the save case was a regression from the split, the others were pre-existing). Mutation-checked (25 mutations); two independent review rounds. M1 55 → 60 %; M10 25 → 30 %. Total 35.28 → 36.03. |
| 2026-11-30 | Phase 2 coding commit | The Coding page's test run moved into `CodingSession` with an injected `CodeRunner`; views unchanged. 8 mocked tests (cancellation reaching the run, one check at a time, end of session), 10 mutations, independent review. No score change: M1 and M10 already credit the Phase 2 pattern, and the container path is still unproven. |
| 2026-11-30 | Phase 2 mock commit | The Mock studio's practice round moved into `MockInterview`; views unchanged. 6 mocked tests, 10 mutations, independent review. No score change. |
| 2026-11-30 | Phase 2 provider commit | Inference settings moved into `ProviderSettings` with an injected key store; the `Workspace` split is complete. 11 mocked tests, 17 mutations, independent review. No score change: M1 already credits the split pattern. |
| 2026-11-30 | DESK-10 commit | "End session" (toolbar and ⌘⇧.) asks before discarding the session's work; erase still ends it at once under its own confirmation. 4 mocked tests, 7 mutations, independent review. Found DESK-23: closing the main window does not end the session. The owner tried the dialog on screen and it works (cancel, Escape, confirm). No score change. |
