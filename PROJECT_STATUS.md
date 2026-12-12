# NEXUS AI — Project status

Copyright (c) 2026 Vineet Bhatt.

| | |
|---|---|
| Last updated | 2026-12-10 |
| Based on | `d96bee2` (Codex's reviewed work, DESK-23, INFE-1, the governance documents, the DATA-6/DATA-7 fixes, DESK-24 and DESK-R1 steps 1–7; the review of OpenAI Codex's unreviewed work, VERI-1, CRIT-1, VERI-3 and the 2026-12-03 live runs; CRIT-2, DATA-8, DATA-9, TEST-1 and DESK-22; the floating answer panel, its automated checks and DESK-26; the studio redesign and its polish pass), and the audit in [PROJECT_AUDIT.md](PROJECT_AUDIT.md) |
| Overall weighted completion | **≈ 39 %** (judgement, ±5 points) |
| Build | `ec3ddfc` compiled with 0 warnings from scratch in a clean worktree (2026-12-10); `ae5fe67` built incrementally with no warnings. All targets compiled with 0 warnings in a fresh clone of `f40c13a` (2026-12-04). `5d93d96` builds and its tests pass; its incremental build reported no warnings in the files it rebuilt, and a clean build was not run. `scripts/build-app.sh` produces an ad-hoc-signed `NEXUS AI.app` that launches and shows its main window; the bundle in `dist/` was rebuilt on 2026-12-09 from `b2076e7`: it has the answer panel and the DESK-26 fix, and passes `codesign --verify --strict`. Its `SOURCE.txt` notes uncommitted changes, which are OpenAI Codex's uncommitted files and not part of the app. Pages and permission prompts have not been exercised yet. |
| Tests | Full suite on 2026-12-10, after the polish pass: 354 XCTest cases (one of them OpenAI Codex's uncommitted test), 342 pass, 12 skipped (the opt-in live Ollama, studio render, two studio screenshot tests, three live Docker tests, the live share check and the answer panel's four on-screen tests), 0 failed. The panel's four on-screen tests last passed when enabled on `e868d15`; they were not run after the polish. Seven panel tests read its accessibility tree in process, two of them the frames of its layout at small sizes; VoiceOver on screen is not checked. The verifier runner also has 9 Python tests (`scripts/test-runner.sh`); they were not rerun for the panel. On 2026-12-03 every opt-in live test passed once: live Ollama and the inference benchmark on `4bb8a5e`, and all nine verifier languages, the generated edge cases, the latency benchmark and the share check on the VERI-3 code just before it was committed, unchanged, as `4900336` ([record](benchmarks/results/2026-12-03-live-runs.md)). |
| Release readiness | Not releasable. Measured against the release criteria the owner approved on 2026-12-12 (DEVELOPMENT_ROADMAP.md, Phase 12): two met for the development image (17 and 19, each with an exception), two partly met (4 and 6), the rest not met. |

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
| M2 | Native macOS application and UI | 12 | Implemented but untested | 25 % | 3.0 | About 4,050 lines in NexusDesktop (views and view models) covering 12 pages, after the Liquid Glass redesign (`58e4a0f`). Since Phase 1.2 the app bundle launches, its 1180×790 main window appears on screen, and it reads the Ollama inventory at startup. Individual pages not yet exercised. No menu bar extra. The detected question is suggested on the spoken-question review card (DESK-R1, `59f1c03`), which opens when the user asks to review; on screen, check 1 of 7 passes (2026-12-08), checks 2–7 paused. A per-answer latency badge and copy buttons exist (`58e4a0f`) but have not been seen on screen. A floating answer panel shows the newest transcript lines and the Live answer above other apps, sends nothing, and stays visible in shares and recordings (`ad98717`–`5103782`, with tests and the DESK-26 fix in `be35f06`–`5d93d96`); mocked tests, offscreen accessibility-tree tests, source checks and four opt-in on-screen tests only; none of the owner's on-screen checks done yet. |
| M3 | Audio capture and transcription | 12 | Implemented but untested | 35 % | 4.2 | Mic, speech detection, on-device Apple Speech, system audio all written. Only the speech gate and question heuristic are tested (synthetic values), plus the controller's idle state and permission handling (fake authorization) and its published transcript lines (recognizer updates fed straight in; DESK-R1). No pause/resume. The gate learns steady noise and needs a 35 ms onset (CAP-3, CAP-7 partly; `070944a`). With ~100 ms packets it may learn a steady voice as noise (CAPT-1, unmeasured). CAP-8 open. |
| M4 | Screen intelligence and OCR | 10 | Partially implemented | 45 % | 4.5 | Vision OCR and masked freeze tested on generated frames. Redaction no longer damages code or problem data (CAP-2, CAP-17, CAP-18 fixed; measured on about 3,800 probe lines). ScreenCaptureKit stream never run. Change detection hashes only the analysed region (CAP-5, `070944a`). |
| M5 | AI reasoning and provider integration | 15 | Partially implemented | 33 % | 4.95 | Ollama plus one OpenAI-compatible endpoint. The local streaming path is verified against the real `qwen3-coder:30b` (Phase 1.3); the cloud path is mock-tested only. No native Anthropic, Gemini or Groq. Routing by keywords and file size. Every cloud request, plain or hybrid fallback, refuses attachments without cloud permission instead of dropping them (INT-4, DATA-6; `ec4788b`, `99627c5`). Local token budgeting is credited under M8. No backoff. |
| M6 | Coding intelligence | 10 | Partially implemented | 40 % | 4.0 | Coding prompts. Docker verifier with host side tested. The runner images were built on 2026-11-30. The live container test passed for all nine languages, with the generated edge cases, on the current code on 2026-12-03 ([record](benchmarks/results/2026-12-03-live-runs.md)); the runner itself has unit tests (VERI-1). The seccomp profile is checked, the image pinned by digest and empty expectations rejected (VER-1, VER-10, VER-5; `ed61bf5`), all host-side. 2 practice exercises. Keyword-only highlighting. |
| M7 | Interview preparation and context | 7 | Partially implemented | 22 % | 1.54 | 12 interview modes sharing 10 instruction prompts, 3 fixed questions per track, profile import, encrypted history, history scoped per page (INT-18). No scoring, STAR builder or reports. Token budgeting exists for local requests only (credited under M8). |
| M8 | Local AI and offline functionality | 6 | Partially implemented | 50 % | 3.0 | Ollama inventory and streaming verified live with `qwen3-coder:30b`. The engine now sets the context window (16,384 tokens by default, chosen on the Models page) and asks Ollama to refuse an over-long prompt instead of truncating it (INFE-1, `325aefa`). Ollama's refusal and truncation were measured live on 0.34.2; the engine path is tested with recorded fixtures (mocked), and the live Ollama test and a 20-trial benchmark passed on committed code on 2026-12-03. On-device speech and OCR. Warm-up unused. No MLX or whisper.cpp. Fixed Ollama host. |
| M9 | Security and privacy | 7 | Partially implemented | 72 % | 5.04 | Consent gating, encryption, parameterised SQL, container hardening. Screen-text redaction rewritten (CAP-1). Lost key no longer replaced (STO-1, DESK-8). Erase destroys the key and deletes the files, and the vault is excluded from Time Machine (STO-4). Screen text, images and the profile attach only to Live requests (DESK-6). Redaction now also covers Aadhaar, IBAN, bank account and UAN numbers and national phone formats. The verifier requires the daemon's default seccomp profile (VER-1). SECURITY.md, PRIVACY.md and docs/THREAT_MODEL.md exist (`c6ed738`); the threat model lists each asset's known gaps. Cloud requests refuse unshared attachments and leave out earlier turns derived from unshared sources (DATA-6, DATA-7; `99627c5`, mocked tests). The prompt filter masks run-together tokens, tokens after non-Latin text and wrapped Bearer headers, and no longer takes quadratic time (`ed8cc83`, `2e998c1`, unit tests). The verifier uses only the dedicated `nexus` VM unless a developer names one other socket, and runs nothing there unless the VM is known to share no host folder (VERI-3, `4900336`, verified live). Withdrawing cloud permission stops an answer that could still reach the cloud (CRIT-1, `e63193b`, mocked tests), also when a cloud host is named "Ollama" (CRIT-2, `76da13b`). Answers record only the sources their route sent (DATA-9, `1163eb6`), and saving over an unreadable profile asks first (DESK-22, `a9521a0`), both with mocked tests. Open: the key is in the backed-up login keychain (STO-2, needs signing); the local Ollama port is unauthenticated. |
| M10 | Testing and performance | 7 | Partially implemented | 35 % | 2.45 | 286 default-run tests, including 147 desktop tests, mostly view-model tests with injected fakes (mocked, not end-to-end; mutation-checked), plus 9 Python runner tests, opt-in live Ollama, Docker, share-check and studio render tests, and a live verifier latency benchmark. Single live runs are recorded in `benchmarks/results/2026-12-03-live-runs.md` (verifier p50 1016 ms with the share check, n=25; local first text p50 142 ms, n=20). No UI tests and no CI. |
| M11 | Documentation, packaging and release | 6 | Partially implemented | 33 % | 1.98 | Module docs and audit/status docs. README and the adopted AGPL-3.0-only licence (`57abc0d`). CONTRIBUTING, GOVERNANCE, SECURITY, PRIVACY, INSTALLATION, the threat model and third-party licences (`c6ed738`). Ad-hoc-signed `.app` build script with generated icon. The DMG script built and verified (`hdiutil verify`, `codesign --verify`) a development DMG in a clean clone at `f73bda0` on 2026-12-03, and a read-only mount of it showed LICENSE and SOURCE.txt matching and the app inside verifying; the app and DMG carry the licence and a SOURCE.txt naming the repository and commit. The app SBOM script ran once during the review and wrote wrong versions for weak-linked libraries. No notarisation, CI or release. |
| | **Total** | **100** | | | **39.46** | |

## Feature status against the specification

Legend: ✅ complete · 🟡 partially implemented · 🧪 implemented but untested · ⛔ blocked · ⬜ not started

**Blocked** means the code exists but cannot be exercised yet. Nothing is currently blocked. Since Phase 1.2 the app bundle launches, so the UI features that were blocked are now implemented but untested. Permission-gated features (microphone, speech, screen) have not been tried in the running app.

### Real-time audio intelligence

| Feature | Status |
|---|---|
| Continuous mic capture with controls | 🧪 start/stop only |
| Streaming transcription with partial results | 🧪 |
| Automatic speech detection | 🟡 learns steady noise (`070944a`); non-steady noise still holds the gate open (CAP-3); may learn a steady voice as noise (CAPT-1, unmeasured) |
| Question detection | 🟡 suggests the question in the spoken-question review card (DESK-R1; on-screen check 1 of 7 passes, checks 2–7 paused); a Hindi question without "?" or a question word is missed (CAP-8) |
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
| Change detection | 🟡 hashes only the analysed region (CAP-5); no adaptive OCR rate |
| Configurable capture frequency | ⬜ hard-coded cap of 2 fps |
| Explicit permissions and consent | 🧪 |

### AI reasoning engine

| Feature | Status |
|---|---|
| Provider abstraction | 🟡 no protocol |
| Local / cloud / hybrid modes | 🟡 |
| Fast / deep / coding routing | 🟡 keyword and file size |
| Fallback | 🟡 every cloud request refuses unshared attachments (INT-4, DATA-6); its route label counts the earlier turns it left out (DATA-8, mocked tests) |
| Cancellation, timeouts | 🧪 |
| Retries with backoff | 🟡 local only |
| Streaming | 🟡 local Ollama path verified live; cloud path mock-tested |
| Prompt-injection separation | 🟡 the transcript is now sent as untrusted evidence (INT-3: the engine in `ec4788b`, the Live page in `56ee389`, reviewed before it is sent since `59f1c03`); the system prompt's rule against embedded instructions is weaker (INFE-6) |

### Coding intelligence

| Feature | Status |
|---|---|
| Analysis, complexity, edge cases, dry run, tests | 🧪 prompt instructions only |
| Syntax highlighting | 🧪 keyword colouring |
| Copy to clipboard | 🧪 copy buttons for answers and code (`58e4a0f`) |
| Isolated execution | 🟡 all nine languages pass live on the current code (2026-12-03). Code runs in the dedicated `nexus` VM, which must share no host folder, or, only when that VM is absent, in one other daemon a developer names in `NEXUS_VERIFY_FALLBACK_SOCKET`, whose shares are reported but not gated (VERI-3). Compiling once and running many cases (VER-8) is open: every case recompiles in a new container |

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
| Token management | 🟡 local requests only: tokens estimated per character class, and Ollama refuses over-long prompts (INFE-1) |

### User interface

| Feature | Status |
|---|---|
| Transcript, answer and code panels | 🧪 |
| Screen context panel | 🧪 |
| Model selector | 🧪 |
| Settings | 🧪 |
| Detected question | 🟡 the spoken-question review card (DESK-R1, `59f1c03`); on-screen check 1 of 7 passes (2026-12-08), checks 2–7 paused |
| Latency display | 🧪 session first-token p50/p95/p99, and a per-answer first-token and total badge (`58e4a0f`) |
| Menu bar | ⬜ |
| Configurable shortcuts | ⬜ |

### Local AI

| Feature | Status |
|---|---|
| Ollama | 🟡 inventory and streaming verified live; fixed host; context window set and over-long prompts refused, not truncated (INFE-1) |
| On-device speech | 🧪 |
| MLX | ⬜ |
| Model health check | 🟡 inventory only |
| Quantised and memory-aware selection | ⬜ |

## Open blockers

1. ~~The desktop target does not compile (DESK-1, DESK-2).~~ Resolved in Phase 1.1: 14 edits (1 regex, 13 split declarations).
2. ~~There is no `.app` bundle step (DESK-3/CAP-9).~~ Resolved in Phase 1.2: `scripts/build-app.sh` embeds the Info.plist usage strings and entitlements. A real permission prompt has not been observed yet.
3. ~~Isolated execution is not yet proven in the project's own records.~~ Resolved 2026-12-03: the opt-in live container tests passed for all nine languages on the current code, in the `nexus` VM after the VERI-3 share check ([record](benchmarks/results/2026-12-03-live-runs.md)).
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
| 2026-11-30 | Phase 2 mock commit | The Mock studio's practice round moved into `MockInterview`; views unchanged. 6 mocked tests, 12 mutations, independent review. No score change. |
| 2026-11-30 | Phase 2 provider commit | Inference settings moved into `ProviderSettings` with an injected key store; the `Workspace` split is complete. 11 mocked tests, 17 mutations, independent review. No score change: M1 already credits the split pattern. |
| 2026-11-30 | DESK-10 commit | "End session" (toolbar and ⌘⇧.) asks before discarding the session's work; erase still ends it at once under its own confirmation. 4 mocked tests, 7 mutations, independent review. Found DESK-23: closing the main window does not end the session. The owner tried the dialog on screen and it works (cancel, Escape, confirm). No score change. |
| 2026-11-30 | `56ee389`, `90f4dac` (DESK-23) | Closing the studio window ends the session; closing Settings does not. Codex wrote the close observer; Claude Code moved it into `StudioWindow`, made it let clicks through, and added 3 tests (4 for DESK-23 in all, mocked) that catch 7 of 7 mutations. Full suite with Codex's uncommitted work: 134 passed, 3 skipped, 0 failed. Closing the real window has not been checked on screen. No score change. |
| 2026-11-30 | `325aefa` (INFE-1) | Codex's local budget (one token per byte) rejected 2 KB questions. Measured live against `qwen3-coder:30b`: 1.4–5.1 bytes per token, and Ollama silently truncates over-long prompts unless `truncate: false`. Added `TokenEstimate` (at or above the real count on every natural-text sample), `truncate`/`shift` off, 16K/4K defaults with Models pickers, hybrid fallback on overflow, 900 s local timeout. 15 mocked tests, 25 mutations, independent review (13 confirmed findings addressed). Suite 149 passed, 3 skipped. Also reviewed all of Codex's uncommitted work (46 findings kept; see HANDOVER.md). Score change in the next row. |
| 2026-11-30 | `ed61bf5`–`c6ed738` | Codex's reviewed work, DESK-23 and INFE-1 committed in 7 commits. Each code commit was built and tested in a scratch clone (final suite: 149 passed, 3 skipped, 0 failed). Governance, privacy, security and packaging documents added; the threat model corrected (PACK-2, PACK-3). Both runner images were found built, though no live container run is recorded. M8 40 → 45 % (context window set; refusal and truncation measured live, engine path mocked). M9 62 → 65 % (seccomp profile checked; security, privacy and threat-model documents). M11 20 → 30 % (README and licence, adopted earlier but not credited until now; governance and installation documents; a DMG script with no recorded run, and an app SBOM script with known faults). Total 36.03 → 37.14. |
| 2026-11-30 | `99627c5` (DATA-6, DATA-7) | Codex's uncommitted 14:06 changes reviewed (4 reviewers with adversarial verifiers, a scratch build, a probe). Its transcript refusal broke "Answer spoken question" for long transcripts and failed 1 test, so it was removed; removing the INFE-1 hybrid message failed another. Kept: every cloud request refuses unshared attachments, and cloud requests leave out earlier turns from unshared sources. 6 mocked tests, 11 mutations. Suite 160 tests, 155 passed, 5 skipped, 0 failed. M9 65 → 67 % (two privacy fixes, mock-tested only). Total 37.14 → 37.28. |
| 2026-11-30 | `40d85a1` (DESK-24) | Closing the studio window or quitting asks first when the session has work; with none, both behave as before. 27 mocked tests, 29 mutations (28 caught, 1 equivalent), independent review. Suite 187 tests, 182 passed, 5 skipped, 0 failed. Not checked on screen, so no score change: M2's pages are still unexercised. |
| 2026-12-01 | `ed8cc83`–`87252b0` (DESK-R1 step 1) | A long transcript keeps its newest question (INFE-3, DATA-1), and the prompt's redaction filter closes four gaps found by the reviews. 21 unit tests, three independent review rounds, mutation check. Suite 208 tests, 203 passed, 5 skipped, 0 failed. M9 67 → 68 % (redaction gaps closed, unit-tested only). Total 37.28 → 37.35. The review step itself (the rest of DESK-R1) is still open. |
| 2026-12-01 | `7a79f50`–`e2a5f47` (DESK-R1 steps 2–4) | The prompt can carry a reviewed spoken question as untrusted evidence; the transcript shrinks last and a shortened one is named; capture publishes its lines; a pure review model. Unit and mocked tests only, and the app does not use them yet, so no score change. Suite 240 tests, 235 passed, 5 skipped, 0 failed. |
| 2026-12-02 | `a8e851d` (DESK-R1 step 5) | The studio can review a spoken question and send it with the reviewed image; history keeps the reviewed question. Mocked tests only, and the Live page does not offer it yet, so no score change. Suite 253 tests, 248 passed, 5 skipped, 0 failed. |
| 2026-12-02 | `e0a90e3`–`1214911` (DESK-R1 step 6) | The Live page reviews a spoken question in a card before sending it, and the one-click path is gone; Settings and PRIVACY.md say that history keeps the reviewed question. 3 new mocked tests and 1 unit test, an offscreen render, 19 of 19 mutants caught, an independent review (18 confirmed findings). Not checked on screen, so no score change. Suite 257 tests, 252 passed, 5 skipped, 0 failed. |
| 2026-12-02 | `c39b16e`–`af9e8ff` (DESK-R1 step 7) | Final checks of steps 1–6: 110 of 111 saved mutants caught (M2 survives; a 10,800-prompt fuzz found no change in what is sent, only in the token count 4 refusals show), an independent review with 12 upheld findings, six fixes (an answer credited to an edited review, the withheld-turn window, the card's filter text, model choice, a speaker label masked after a keyword, lines left open after stopping capture) and 14 new tests; 33 of 38 mutants caught on the fixed code (23 from the review, 15 aimed at the fixes); the 5 survivors are in pre-DESK-R1 code: the engine's answer cache, how a cached replay is recorded, and the Hybrid " · history withheld" label (TEST-1). Unit and mocked tests only, and the card is not checked on screen, so no score change. Suite 271 tests, 266 passed, 5 skipped, 0 failed. |
| 2026-12-03 | `c5c582e`–`bd23483` | OpenAI Codex's two unreviewed batches reviewed (two multi-agent reviews with adversarial verifiers, 162 agents; builds and suites reproduced) and preserved on local branches. Taken with fixes, each verified on its own and pushed: runner tests (VERI-1, 10 of 10 mutants), packaging scripts with the licence and a source pointer, CRIT-1 cancellation (owner's rule, 10 of 10), VERI-3 with a share check before running (owner's choice, 14 of 14, live-verified). Live runs reproduced on the current code. M6 30 → 40 %, M8 45 → 50 %, M9 68 → 72 %, M10 30 → 35 %, M11 30 → 33 %. Total 37.35 → 39.46. |
| 2026-12-03 | `76da13b`–`a9521a0` | Five open items closed, each with tests, a mutation check and the full suite, and pushed: the engine reports whether a route is local, so a cloud host named "Ollama" is still stopped on withdrawal (CRIT-2, 4 of 4 mutants); answers record only the sources their route sent (DATA-9, 8 of 8); every cloud route label counts the earlier turns it left out (DATA-8, 4 of 4); tests for the answer cache and cached replays (TEST-1: the five old survivors, the untested r34 and a lowered bound, 7 of 7); saving over an unreadable profile asks first (DESK-22, 5 of 5). Mocked tests only, and the longer label and the new alert are not checked on screen, so no score change. Suite 309 tests, 303 passed, 6 skipped, 0 failed. |
| 2026-12-04 | `8f60a22`–`f40c13a` | Cleanup, each step verified, built, tested and pushed on its own: five pieces of dead code removed; the live inference benchmark, broken since CRIT-2 because the Swift package does not build it, compiles again, and `scripts/benchmark-inference.sh --check` now type-checks it without Ollama; the README no longer says isolated execution never ran. No milestone changes. Locally, only build output of the review clones was deleted (9.69 GB), and 21 unprotected commits were pinned with local refs. |
| 2026-12-06 | `904156a`, `614aee6` (DESK-24 on screen) | The owner ran DESK-24 on-screen checks 1–5 and 7 on the bundle built from `236420a`, compared with the macOS log: all pass. Check 4's cases B–H and parts of checks 2, 5 and 7 are owner-reported only. Findings: a low-contrast confirm button, about 30–40 % CPU while full screen on another Space, and audio input restarts during capture, none investigated yet. Check 6 (logout) is left. No score change: the checks cover closing and quitting, not M2's pages. |
| 2026-12-08 | `ad98717`–`5103782` (answer panel) | At the owner's request, a floating answer panel (Session > Show Answer Panel): it shows the capture indicator, the newest four transcript lines and the Live answer above other apps and on every Space, sends nothing, and keeps the default capture setting, so it appears in shares and recordings; a version hidden from capture was declined (no-concealment rule). A source check fails if the code names one of four known APIs that can hide a window from capture. 23 tests (21 for the panel, 2 for the source check), 9 of 9 and 14 of 15 mutants caught (one equivalent), two independent reviews with seven upheld findings fixed and one low one open (DESK-25). DESK-R1 on-screen check 1 passes. No score change: the panel is not checked on screen. Suite 333 tests, 325 passed, 8 skipped, 0 failed, with Codex's uncommitted test. |
| 2026-12-09 | `be35f06`–`5d93d96` (answer panel checks) | At the owner's request, automated what can be checked of the answer panel without a person. Opt-in window tests: on first use it opens at its default size, centred horizontally, at the floating level and not as the key window, and a frame set in code comes back after closing and with a second controller. Offscreen tests read and press its accessibility tree in process: the text and buttons of PANEL.1 step 2, "Open studio" and the review button. They found DESK-26 (an unfinished line never told assistive apps it was still being heard), fixed in `5d93d96`; read in process, assistive apps probably can no longer select within a line. Tests cannot see activation (in the test runner, `NSApp.activate` left the app inactive). 15 of 17 mutants caught; of the other two, one is equivalent and one activates the app, which the tests cannot see. Independent reviews with rechecks. Part 4 of the checklist gained a coverage note and PANEL.7. No score change: still not checked on screen. Suite 341 tests, 331 passed, 10 skipped, 0 failed, with Codex's uncommitted test. |
| 2026-12-10 | `65f7cab`–`e868d15` (redesign) | At the owner's request, the studio and the answer panel restyled in the visible design language of smog-ai.com (light surfaces, hairline borders, small capitals, solid main buttons, one accent), with adaptive colours, Increase Contrast support and text colours dark enough in Light. `docs/DESIGN.md` records it; opt-in screenshot tests capture every page in Light and Dark. An independent review and a recheck upheld 28 findings, all fixed. The owner decided NEXUS AI stays free to use. No score change: not yet seen on screen by a person. Suite 346 tests, 334 passed, 12 skipped, 0 failed, with Codex's uncommitted test. |
| 2026-12-10 | `b481cbd`–`d96bee2` (polish pass) | Step 2 of the owner's plan: four agents polished every page, and model-routed reviews (Opus design and accessibility, Sonnet regressions, Haiku conventions, a Sonnet skeptic per finding) checked the result in four rounds. The fixes give the app one warning box, one field style with a focus ring, one Generating indicator and one card spacing, and keep the answer panel's answer and question in view down to 300 x 375 points. New offscreen layout tests found one bug, fixed before commit; 13 mutants caught. No screenshots, at the owner's request. No score change: not seen on screen. Suite 354 tests, 342 passed, 12 skipped, 0 failed, with Codex's uncommitted test. |
| 2026-12-10 | `24374f3` (download page) | Step 3 of the owner's plan: a static download page in `site/`, published with the owner's approval on GitHub Pages from a `gh-pages` branch at https://vineetbhatt-bit.github.io/NEXUS/. It states the project's real state: early development, not releasable, no signed build, no published build yet. Every claim was checked against the repository by model-routed reviewers. It loads nothing from other sites. No score change: it is documentation, not app function. |
