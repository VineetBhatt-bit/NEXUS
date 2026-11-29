# NEXUS AI — Project status

Copyright (c) 2026 Vineet Bhatt.

| | |
|---|---|
| Last updated | 2026-11-29 |
| Based on | Phase 1.1 build-fix commit, plus the audit in [PROJECT_AUDIT.md](PROJECT_AUDIT.md) |
| Overall weighted completion | **≈ 30 %** (judgement, ±5 points) |
| Build | All targets compile, including the desktop app (2 warnings). **The app has not been bundled or launched yet.** |
| Tests | Full suite: 23 XCTest cases, 22 pass, 1 skipped (opt-in live Docker test), 0 failed |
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
| M1 | Architecture and foundation | 8 | Partially implemented | 55 % | 4.4 | Clean module split. Whole package compiles and the full test suite runs. Git history exists since `0a26599`. No CI, no provider protocol, `Workspace` is a god object. |
| M2 | Native macOS application and UI | 12 | Implemented but untested | 20 % | 2.4 | About 820 lines of SwiftUI covering 12 pages. Compiles since Phase 1.1, but never bundled or launched. No bundle, menu bar extra, detected-question panel or per-answer latency display. |
| M3 | Audio capture and transcription | 12 | Implemented but untested | 35 % | 4.2 | Mic, speech detection, on-device Apple Speech, system audio all written. Only the speech gate and question heuristic are tested (synthetic values), plus the controller's idle state. No pause/resume. CAP-3 and CAP-8 open. |
| M4 | Screen intelligence and OCR | 10 | Partially implemented | 40 % | 4.0 | Vision OCR and masked freeze tested on generated frames. ScreenCaptureKit stream never run. CAP-1, CAP-2 and CAP-5 open. |
| M5 | AI reasoning and provider integration | 15 | Partially implemented | 30 % | 4.5 | Ollama plus one OpenAI-compatible endpoint, mock-tested. No native Anthropic, Gemini or Groq. Routing by keywords and file size. No backoff or token management. |
| M6 | Coding intelligence | 10 | Partially implemented | 30 % | 3.0 | Coding prompts. Docker verifier with host side tested and container side never run. 2 practice exercises. Keyword-only highlighting. VER-5 open. |
| M7 | Interview preparation and context | 7 | Partially implemented | 20 % | 1.4 | 12 interview modes sharing 10 instruction prompts, 3 fixed questions per track, profile import, encrypted history. No scoring, STAR builder, reports or token budgeting. |
| M8 | Local AI and offline functionality | 6 | Partially implemented | 30 % | 1.8 | Ollama inventory and streaming (mock-tested). On-device speech and OCR. Warm-up unused. No MLX or whisper.cpp. Fixed Ollama host. |
| M9 | Security and privacy | 7 | Partially implemented | 40 % | 2.8 | Consent gating, encryption, parameterised SQL, container hardening. Redaction, key-handling and erase gaps (CAP-1, STO-1, STO-2, STO-4). No SECURITY, PRIVACY or THREAT_MODEL docs. |
| M10 | Testing and performance | 7 | Partially implemented | 20 % | 1.4 | 23 unit tests. No UI or integration tests, no CI, no recorded benchmark results. |
| M11 | Documentation, packaging and release | 6 | Partially implemented | 10 % | 0.6 | Module docs and audit/status docs. No README, icon, `.app`/`.dmg` script, CI or adopted licence. |
| | **Total** | **100** | | | **30.5** | |

## Feature status against the specification

Legend: ✅ complete · 🟡 partially implemented · 🧪 implemented but untested · ⛔ blocked · ⬜ not started

**Blocked** means the code exists but cannot be exercised yet. The desktop target compiles since Phase 1.1, but there is no app bundle, so the app has not been launched and permission-gated features (microphone, speech, screen) cannot work (DESK-3).

### Real-time audio intelligence

| Feature | Status |
|---|---|
| Continuous mic capture with controls | 🧪 start/stop only |
| Streaming transcription with partial results | 🧪 |
| Automatic speech detection | 🟡 noise-floor defect CAP-3 |
| Question detection | 🟡 detected but unused (CAP-8) |
| Noise suppression | 🧪 via Apple voice processing |
| Start / pause / resume / stop | 🟡 pause and resume missing |
| Recording indicator | ⛔ |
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
| Explicit permissions and consent | ⛔ |

### AI reasoning engine

| Feature | Status |
|---|---|
| Provider abstraction | 🟡 no protocol |
| Local / cloud / hybrid modes | 🟡 |
| Fast / deep / coding routing | 🟡 keyword and file size |
| Fallback | 🟡 INT-4 |
| Cancellation, timeouts | 🧪 |
| Retries with backoff | 🟡 local only |
| Streaming | 🟡 mock-tested |
| Prompt-injection separation | 🟡 transcript not isolated (INT-3) |

### Coding intelligence

| Feature | Status |
|---|---|
| Analysis, complexity, edge cases, dry run, tests | 🧪 prompt instructions only |
| Syntax highlighting | ⛔ keyword colouring |
| Copy to clipboard | ⬜ selectable text only |
| Isolated execution | 🧪 runner image never built |

### Interview preparation

| Feature | Status |
|---|---|
| Mock technical and behavioural interviews | ⛔ |
| STAR practice | 🟡 single instruction line |
| Answer evaluation | ⬜ |
| Resume context | ⛔ |
| Session reports | ⬜ |

### Context and memory

| Feature | Status |
|---|---|
| Session context | 🟡 last 4 turns reach the prompt (the app passes 6), all pages mixed |
| Encrypted history and retention | 🟡 |
| Complete deletion | 🟡 STO-4 |
| Token management | ⬜ |

### User interface

| Feature | Status |
|---|---|
| Transcript, answer and code panels | ⛔ |
| Screen context panel | ⛔ |
| Model selector | ⛔ |
| Settings | ⛔ |
| Detected question | ⬜ |
| Latency display | ⛔ session first-token p50/p95/p99 only; no per-answer latency |
| Menu bar | ⬜ |
| Configurable shortcuts | ⬜ |

### Local AI

| Feature | Status |
|---|---|
| Ollama | 🟡 |
| On-device speech | 🧪 |
| MLX | ⬜ |
| Model health check | 🟡 inventory only |
| Quantised and memory-aware selection | ⬜ |

## Open blockers

1. ~~The desktop target does not compile (DESK-1, DESK-2).~~ Resolved in Phase 1.1: 14 edits (1 regex, 13 split declarations).
2. **There is no `.app` bundle step** (DESK-3/CAP-9). Without it, macOS permission requests are expected to fail.
3. **The Docker verifier image has never been built,** so isolated execution is unproven.
4. **No licence decision has been made by the owner.** This blocks any public release.
5. **No Apple Developer ID signing identity has been found** (reported by Codex, not re-checked). Developer ID signing and notarisation are blocked; only ad-hoc-signed local builds are possible.

## Update log

| Date | Commit | Change |
|---|---|---|
| 2026-11-29 | `c0a5e81` | Initial status from the Claude Code takeover audit. |
| 2026-11-29 | Phase 1.1 commit | Desktop target compiles; full suite 22 pass, 1 skipped. M1 50 → 55 %; M2 status Blocked → Implemented but untested. Total 30.1 → 30.5. |
