# NEXUS AI — Project audit

Copyright (c) 2026 Vineet Bhatt.

| | |
|---|---|
| Audit date | 2026-11-29 |
| Audited tree | commit `0a26599` (Codex baseline, imported unchanged) |
| Auditor | Claude Code (taking over from OpenAI Codex) |
| Scope | Entire repository, build, tests, local toolchain and runtimes |

This document records what the code actually does on the date above. It is a snapshot, so it is not updated as work continues. Current status lives in [PROJECT_STATUS.md](PROJECT_STATUS.md) and [HANDOVER.md](HANDOVER.md).

## 1. Method

1. Inspected the repository, git state, configuration, and every Markdown file.
2. Built the package with Swift 6.4.2 and the Xcode 27.2 SDK through `scripts/swift.sh`.
3. Ran the test suite on a scratch copy outside the repository. The desktop target was removed from that copy's manifest because it does not compile. The working tree was not modified.
4. Applied the build fix (section 4) on a second scratch copy to measure how much was hidden behind the first errors.
5. Ran five independent read-only module audits: capture, intelligence, verification, storage and desktop. Every defect an auditor rated medium or higher was then re-checked by a separate skeptical reviewer that tried to refute it. Refuted findings are excluded below. Defects first rated low were not re-checked; they are listed separately in section 7.3.
6. Fact-checked these documents against the code with four further independent reviewers, and corrected the errors they found.
7. Read the local Codex session logs (file names and assistant summaries only) to recover what Codex attempted.

A file existing in the repository is not treated as a working feature. Each status below rests on code, a test, or a run.

## 2. Verified environment

| Item | Value |
|---|---|
| Machine | Apple M4 Pro (12 CPU cores), 24 GB memory, arm64 |
| OS | macOS 27.3 (26C5047e) |
| Swift | 6.4.2, `swift-tools-version: 5.9` in the manifest, so Swift 5 language mode |
| Xcode | 27.2 at `/Applications/Xcode.app`. `xcode-select` points at Command Line Tools, so `scripts/swift.sh` sets `DEVELOPER_DIR` |
| Ollama | 0.34.2 on `127.0.0.1:11434`. Models: `qwen3-coder:30b` (18 GB, capabilities `completion`, `tools`) and `kimi-k3.1-pro:cloud` (remote) |
| Docker | Docker CLI 29.10.1 and Colima. Codex created a Colima profile `nexus` (2 CPU, 3 GiB, docker runtime), which was running. **No verifier image is built.** |
| Signing | No Developer ID identity found by Codex (docs/STATUS.md). Not re-checked. |

## 3. Repository and history

### Git state at audit

- Branch `main` had **no commits**. Every file was untracked, there were no other branches, and **no remote** was configured. The intended GitHub repository has not been verified to exist.
- The tree was committed unchanged as `0a26599`, followed by a `.gitignore` hardening commit `c0a5e81`.

### Codex history (from local session logs)

On 2026-11-29 between 18:12 and 18:23, one coordinating Codex session and three parallel sub-sessions (capture, inference, verification) produced the whole tree. The other session files are Codex's own command-approval reviews. Those reviews show Codex also:

- installed `gh`, Docker and Colima, and started the dedicated `nexus` Colima VM
- ran a benchmark with synthetic arithmetic prompts against local Ollama (no results were saved to the repository)
- ran the capture, inference and verification unit tests on separate scratch packages

The coordinator's last message says it would "check which modules compile, finish the missing pieces, then test the packaged app". That work was not done.

### Structure

```
Package.swift                SwiftPM manifest (macOS 14+)
Sources/
  CSQLite/                   System SQLite module map
  NexusCapture/              Mic, speech, ScreenCaptureKit, Vision OCR, redaction (~900 lines)
  NexusIntelligence/         Ollama + OpenAI-compatible streaming, routing, prompts (~540 lines)
  NexusVerification/         Docker-isolated code runner client (~370 lines)
  NexusStorage/              Encrypted SQLite vault, Keychain helpers (~200 lines)
  NexusDesktop/              SwiftUI app, 12 pages (~820 lines)
  NexusBench/                Synthetic OCR + vault benchmark executable
Tests/                       4 XCTest targets (~500 lines)
benchmarks/inference.swift   Live Ollama latency benchmark (standalone)
packaging/                   Info.plist, entitlements, verifier Dockerfile + runner.py
scripts/                     swift.sh, benchmark-inference.sh, verification-build.sh, verification-sbom.py
docs/                        CAPTURE.md, INFERENCE.md, VERIFICATION.md, STATUS.md
assets/mark.svg              Logo mark (no .icns)
LICENSE, NOTICE, COPYRIGHT   Licensing records (see section 10)
.codex/environments/         Codex "Run" action (points at a missing script)
```

Empty directories at audit: `script/` and `.github/workflows/`.

## 4. Build status

| Target | Result |
|---|---|
| NexusStorage, NexusCapture, NexusIntelligence, NexusVerification, NexusBench | Compile |
| **NexusDesktop** | **Fails to compile. The app has never been built or launched from this source.** |

Errors (21 diagnostics, 2 root causes):

1. `Sources/NexusDesktop/SessionViews.swift:54`: a bare `/regex/` literal. These are not enabled in Swift 5 language mode.
2. Property wrappers applied to multi-variable declarations, for example `@State private var a = x, b = y`. Affected lines:
   - `Workspace.swift:35, 38–43, 51–53`
   - `SessionViews.swift:63`
   - `LibraryPanel.swift:10`
   - `SettingsPanel.swift:8`

On a scratch copy, using `#/…/#` for the regex and splitting the 13 declarations (14 edits in total) makes **the whole package compile**. That build has two warnings and no further hidden errors. Line numbers below are in the audited tree:

- `LibraryPanel.swift:29`: main-actor static method called from a detached task. This becomes an error in Swift 6 language mode.
- `Workspace.swift:164`: `weak self` capture differs from the outer strong capture.

## 5. Test status

Run on 2026-11-29 on the scratch copy without the desktop target: **23 XCTest cases, 22 passed, 1 skipped, 0 failed.** No swift-testing tests exist.

| Suite | Tests | Notes |
|---|---|---|
| CaptureTests | 5 pass | Real Vision OCR on a generated 960×300 frame (28.1 s on first run). Redaction, structure heuristics and the speech gate run on synthetic values. |
| InferenceTests | 9 pass | 4 drive the engine through a `URLProtocol` fixture. 5 are pure unit tests of prompt building, routing and stream decoding. **No test talks to a real Ollama or cloud provider.** |
| VaultTests | 1 pass | Real SQLite + AES-GCM. The Keychain code is untested. |
| VerificationTests | 7 pass, 1 skip | Host-side process control is tested with real processes. `testLiveContainerCases` is skipped (opt-in via `NEXUS_VERIFY_LIVE`, needs a built image). |

Not present: UI tests, launch tests, integration tests, permission-failure tests, long-session/memory tests, performance regression tests, CI.

## 6. Module findings

Status words follow the owner's categories: complete, partially implemented, implemented but untested, blocked, not started.

### 6.1 NexusCapture (audio, speech, screen)

The design is careful: serial queues and locks around screen state, session/revision guards on every main-actor hop, and bounded memory (8-packet audio queue, 64 utterances, 16,000-character transcript). Most runtime paths have never executed, because their only caller is the desktop app.

| Feature | Status | Evidence |
|---|---|---|
| AVAudioEngine mic tap with voice processing | Implemented but untested | `CaptureController.swift:9–57` |
| Energy-based voice activity detection (pre-roll, ~1 s end, 40 s cap) | Partially implemented | `SpeechStream.swift:32–57`, tested on synthetic levels only. Defect CAP-3. |
| On-device `SFSpeechRecognizer` streaming with partial results | Implemented but untested | `SpeechStream.swift:210–229` (`requiresOnDeviceRecognition`) |
| Automatic English/Hindi recognizer selection | Implemented but untested | `SpeechStream.swift:15–22, 248–272` |
| System-audio transcription via ScreenCaptureKit | Implemented but untested | `CaptureController.swift:229–238, 281–284` |
| Question detection | Partially implemented | `CaptureController.swift:350–353`. The result (`questionCount`) is never used by the app. |
| Pause / resume | Not started | Only start and stop exist |
| ScreenCaptureKit system picker and stream (≤2 fps, ≤2560 px) | Implemented but untested | `CaptureController.swift:225–316` |
| Vision OCR of a selected region | Complete at component level | `ScreenAnalysis.swift:146–178`, `CaptureTests.swift:71–83`. Not tried on real captured frames. |
| Change detection | Partially implemented | Whole-frame SHA-256 (`ScreenAnalysis.swift:150`). Defect CAP-5. |
| Freeze region to masked JPEG | Partially implemented | Analyzer tested. The controller path is untested. |
| Redaction of secrets in OCR text and frozen images | Partially implemented | `ScreenAnalysis.swift:12–43`. Defects CAP-1, CAP-2. |
| Free-form region selection | Not started | The UI offers 4 preset regions |

### 6.2 NexusIntelligence (models, routing, prompts)

There are two wire formats: Ollama `/api/chat` (NDJSON, fixed loopback URL) and a single user-configured OpenAI-compatible Chat Completions endpoint (SSE). There is no provider protocol.

| Feature | Status | Evidence |
|---|---|---|
| Ollama inventory with remote/cloud filtering | Partially implemented | `Interview.swift:116–130`. Excludes `kimi-k3.1-pro:cloud` correctly. Only mock-tested. |
| Local streaming chat | Partially implemented | Mock-tested only |
| OpenAI-compatible cloud streaming | Partially implemented | `Wire.swift`. Mock-tested. No real provider was ever used. |
| Native Anthropic, Gemini and Groq providers | Not started | Groq or others are possible only through the OpenAI-compatible path, untested |
| Local / cloud / hybrid modes | Partially implemented | Hybrid = local first, then cloud before the first token. Defect INT-4. |
| Per-request cloud consent, per-source context scoping | Partially implemented | Tested with mocks (`InferenceTests`) |
| Endpoint guard (HTTPS only, no credentials/query in URL, redirects blocked) | Partially implemented | `InferenceEngine.swift:93–108` |
| Routing | Partially implemented | Keyword classifier plus model file size (`Interview.swift:137–160`). No memory, latency, cost or privacy inputs. |
| Cancellation and timeouts | Implemented but untested | `InferenceEngine.swift:26, 193–212` |
| Retry / backoff | Partially implemented | One 200 ms local retry. No cloud retry or `Retry-After` handling. |
| Context and token management | Partially implemented | Byte clipping only. `num_ctx` is never set. Defect INT-2. |
| In-memory answer cache | Partially implemented | Local mode effectively never hits, because history is in every cache key after the first turn. Cloud mode hits only when the history scope is off (INT-1). |
| Untrusted-evidence isolation in prompts | Partially implemented | Screen, resume and history go in a JSON evidence block. Transcript text does not (INT-3). |
| Interview modes (12 modes, 10 instruction sets) | Implemented but untested | `Interview.swift:14–45` |
| Answer scoring, STAR builder, session reports | Not started | Only an in-session mock "Practice report" list (`SessionViews.swift:148–156`) and an "optional STAR outline" prompt line (`Interview.swift:25`) exist |
| Model warm-up | Partially implemented | API exists. Nothing in the app calls it. |
| Live inference benchmark | Implemented but untested | `benchmarks/inference.swift`. No recorded results. |

### 6.3 NexusVerification (isolated code execution)

Each test case runs in a fresh container with no network, a read-only root filesystem, all capabilities dropped, no-new-privileges, UID 65534, and memory, PID and CPU limits. Source and input go in as JSON over stdin. Expected output stays on the host. Host-side argument construction, process transport and result mapping are tested, with stubs where Docker would be needed. Docker discovery, image selection and container cleanup are untested. **Nothing that touches Docker has ever run end to end:** the runner image has never been built, so `runner.py` and all nine language paths are untested.

| Feature | Status | Evidence |
|---|---|---|
| Bounded process transport (output cap, deadline, cancel) | Complete | Real-process tests in `VerificationTests` |
| Injection-safe docker invocation | Partially implemented | Fixed binary paths, scrubbed env, UUID container names. Possible socket discovery weakness VER-9 (unverified). |
| Container hardening flags | Implemented but untested | `DockerRuntime.swift:44–53`. Argument construction is tested; never executed. |
| 9-language runner (C, C++, Python, Java, JS, TS, Rust, Go, SQLite) | Implemented but untested | `packaging/verification/runner.py` |
| Practice exercises with exhaustive oracles (GCD, max subarray) | Complete | `PracticeExercise.swift`, tested |
| Result classification | Partially implemented | VER-3, VER-4, VER-5 |

### 6.4 NexusStorage (vault and Keychain)

| Feature | Status | Evidence |
|---|---|---|
| AES-256-GCM sealed records, row id as associated data | Partially implemented | `Vault.swift:63–65`, real test |
| Parameterised SQL | Complete | All statements bind parameters |
| Keychain vault key and per-endpoint API keys | Implemented but untested | `Credentials.swift`. No test. Defects STO-1, STO-2. |
| Opt-in history, retention expiry, per-entry delete, erase all | Partially implemented | STO-4: erase is not a cryptographic erase |
| Schema versioning, export, backup exclusion | Not started | |

### 6.5 NexusDesktop (SwiftUI app)

A single `@MainActor` view model (`Workspace`, about 35 published properties) wires all libraries into a 12-page sidebar app:

- dashboard, live session, coding, mock, knowledge, history
- analytics, models, privacy, API, performance, about

**Every UI feature is blocked by the build failure.** Comparing every UI call against the library declarations found no API mismatches, and the scratch-copy build confirmed this. Spec features missing from the UI:

- detected-question panel
- menu bar extra
- per-answer latency
- live connection health
- permissions onboarding
- model warm-up control
- cache toggle
- UI tests

No `.app` bundle can be produced (DESK-3).

## 7. Defect register

Severity: **critical** = blocks the build, or causes data loss or a security breach on a common path; **high** = a feature is broken on a realistic path; **medium** = edge-case bug or notable gap; **low** = minor. Severities are after the second review.

### 7.1 Critical, high and medium (confirmed by second reviewer unless stated)

| ID | Sev. | Location | Finding |
|---|---|---|---|
| DESK-1 | critical | `SessionViews.swift:54` | Bare regex literal; desktop target does not compile. |
| DESK-2 | critical | `Workspace.swift:35` and 12 other lines | Property wrappers on multi-variable declarations; desktop target does not compile. |
| DESK-3 / CAP-9 | high | `Package.swift:18` | `packaging/Info.plist` and `entitlements.plist` are used by nothing: no bundle script, no `-sectcreate`, no codesign. An unbundled binary lacks microphone, speech and screen usage descriptions. macOS is expected to refuse or terminate on permission requests (expected, not observed). The bundle ID is also missing, so the picker's self-exclusion is skipped. |
| CAP-1 | high | `ScreenAnalysis.swift:16` | Credential redaction requires `\b` before the keyword, so the line rule misses `OPENAI_API_KEY=…`, `DB_PASSWORD=…` and `AWS_SECRET_ACCESS_KEY=…`. The last two values pass through. An OpenAI value is caught only if it is an `sk-` token (line 18). `sk_live_`, `glpat-` and `hf_` tokens are also missed. Such text can reach a cloud prompt if OCR context is shared. Reproduced with the ICU regex engine. |
| CAP-2 | medium | `ScreenAnalysis.swift:21` | The long-number rule erases space-separated judge inputs, large constants and timestamps, damaging coding-problem statements. |
| CAP-3 | medium | `SpeechStream.swift:42` | The noise floor adapts only on non-voice packets. Steady background noise keeps the gate open, so utterances end only at the 40 s cap. |
| CAP-4 | medium | `CaptureController.swift:21` | Voice processing is enabled without configuring other-audio ducking. By default this lowers other apps' audio, including a video-call app. |
| CAP-5 | medium | `ScreenAnalysis.swift:150` | Change detection hashes the whole frame, not the region. Any change triggers a full accurate OCR pass on the capture queue. Real-frame cost is not measured. |
| CAP-8 | medium | `CaptureController.swift:347` | Question detection drives nothing. "Use transcript as question" copies the entire labelled transcript (up to 16,000 characters). |
| INT-2 | medium | `InferenceEngine.swift:158` | No token or context-window management. `num_ctx` is never set, the model's `context_length` is ignored, and clipping is by bytes. |
| INT-4 | medium | `InferenceEngine.swift:115` (image dropped at :102) | Hybrid fallback treats "no vision model" as an availability failure. It falls back to cloud and silently drops the image or other out-of-scope context. |
| VER-5 | medium | `Verification.swift:64` | Empty expected output is accepted and the UI ships a blank case. A program that prints nothing is reported "Passed 1 of 1". |
| STO-1 | medium | `Credentials.swift:43` | A missing Keychain key is silently replaced with a new one. Existing history then fails to decrypt on every launch. |
| STO-4 | medium | `Vault.swift:118` | "Delete saved data" only runs `DELETE`. The key persists, so copies of the database in backups or snapshots stay decryptable, yet the UI reports deletion. |
| STO-13 | medium | `LICENSE:1` | The root LICENSE is unqualified AGPL-3.0 text, while NOTICE says no licence is adopted. Tools and readers would treat the repository as AGPL-licensed. |
| DESK-6 | medium | `Workspace.swift:144` | OCR, profile and history context toggles are global. They silently apply to Coding and Mock requests too. |
| DESK-8 | medium | `Vault.swift:82` | One undecryptable row aborts history loading and skips loading the profile. Related to STO-1. |
| DESK-9 | medium (uncertain) | `SessionViews.swift:187` | `ForEach` over bindings with rows removed in place. A known SwiftUI stale-index crash pattern. Unconfirmed. |
| DESK-10 | medium | `NexusApp.swift:75` | "End session" (button and ⌘⇧.) discards draft code, test cases, mock reviews and the transcript with no confirmation. |

### 7.2 Low, confirmed by second reviewer

| ID | Location | Finding |
|---|---|---|
| CAP-6 | `SpeechStream.swift:227` | Recognition callbacks hop to the actor through unordered tasks. A stale partial can rarely win. |
| CAP-7 | `SpeechStream.swift:51` | The gate opens on a single loud packet, so typing starts spurious recognitions and status warnings. |
| INT-1 | `Interview.swift:215` | The answer cache and definition matching never hit after the first turn, because history is always included. |
| INT-3 | `Interview.swift:209` | Transcript text enters the prompt as the trusted question, not as untrusted evidence. |
| INT-5 | `InferenceEngine.swift:158` | `num_predict` is fixed at 3072, and a length stop is reported as a failure. |
| INT-7 | `InferenceEngine.swift:190` | Provider error bodies are discarded. The user sees only "HTTP 400" and similar. |
| INT-8 | `InferenceEngine.swift:106` | No cloud retry, backoff or `Retry-After` handling. |
| INT-9 | `Interview.swift:159` | Routing picks the largest or smallest model by file size only. |
| VER-1 | `DockerRuntime.swift:41` | The seccomp check accepts any seccomp profile string, including unconfined. |
| VER-2 | `docs/VERIFICATION.md:7` | The `nexus` Colima VM mounts `$HOME` writable by default, and the docs give no mount guidance. |
| VER-3 | `Verification.swift:99` | Slow Docker probes are reported as "runner exceeded its time or output limit". |
| VER-4 | `runner.py:26` | Large compiler output overflows the cap and is reported as a limit, not a compile failure. |
| VER-8 | `Verification.swift:73` | Every case recompiles in a new container. Multi-case compiled languages are slow. |
| STO-2 | `Credentials.swift:37` | `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` has no effect without `kSecUseDataProtectionKeychain`. |
| STO-5 | `Vault.swift:80` | No schema versioning, and one bad row fails the whole query. |
| DESK-4 | `Workspace.swift:176` | An early return can leave `busy` stuck true in a narrow race. |
| DESK-5 | `SessionViews.swift:63` | Region, locale and system-audio picker state is lost on page change while capture keeps the old region. |
| DESK-7 | `SessionViews.swift:39` | Streaming re-parses and re-highlights the whole answer on every update. |

Uncertain after review: INT-6 (strict SSE completion rules) and STO-3 (keychain prompts after each unsigned rebuild). VER-6 (TypeScript type definitions possibly missing from the runner image) was refuted by the second reviewer and is omitted.

### 7.3 Low, reported but not independently verified

Each of the following appears once in the audit output with a file reference. Treat them as leads.

| Module | IDs and topics |
|---|---|
| Capture | CAP-10 picker pending state; CAP-11 stream size fixed at start; CAP-12 held pixel buffers; CAP-13 raw screen-permission error text; CAP-14 silent audio drops; CAP-15 transcript trim edge case; CAP-16 no restart on audio route change |
| Intelligence | INT-10 fixed timeouts; INT-11 redaction alters local code; INT-12 narrow secret patterns; INT-13 no query-string endpoints; INT-14 fixed Ollama host; INT-15 old-Ollama capability fallback; INT-16 benchmark −1 values and bare `swiftc`; INT-17 CR-only SSE; INT-18 history mixes pages; INT-19 inventory refetch per request |
| Verification | VER-7 cancel/create race orphaning a container; VER-9 socket discovery without liveness check; VER-10 image trusted by tag; VER-11 SQL errors reported as runtime errors; VER-12 "copy generated code" drops the first line of untagged fences |
| Storage | STO-6 plaintext `day` column; STO-7 endpoint trim mismatch for API keys; STO-8 no full reset; STO-9 retention enforced only on reload; STO-10 500-row cap; STO-11 weak vault test; STO-12 directory permissions not enforced; STO-14 missing referenced docs; STO-16 missing Codex run script; STO-17 concurrent vault open |
| Desktop | DESK-11 to DESK-21: unsaved endpoint key lookup, unobserved OCR timing, picker no-op, activation policy timing, Swift 6 isolation warning, highlight type resolution, save error counted as inference failure, clickable model links, consent check only in live mode, OCR flag not reset, problem text lost on navigation |

STO-15 (`.gitignore` gaps) was fixed in commit `c0a5e81`.

## 8. Documentation claims the code does not support

| Document | Claim | Reality |
|---|---|---|
| docs/STATUS.md | "See the release report for tested outcomes" | No release report exists. |
| docs/STATUS.md | An architecture decision and planned milestone 4 describe a bundled, packaged and launched app, without stating their status | None of it exists yet: no bundling step, the app has never compiled, and there is no installer. |
| docs/CAPTURE.md | Credential lines are redacted | CAP-1 |
| docs/CAPTURE.md | Utterance ends after about one second of quiet | Not with steady background noise (CAP-3). |
| docs/CAPTURE.md | Question detection uses final punctuation and question openings | It checks for `?` anywhere, and the result is unused (CAP-8). |
| docs/CAPTURE.md | Transcript labels use language identification; the app shows active sources | Labels are the source name only. The indicator is a single on/off. |
| docs/CAPTURE.md, docs/VERIFICATION.md | Interactive validation on the release build; installer carries the verifier client | No release build or installer can exist yet. |
| docs/INFERENCE.md | The warm-up operation loads a model; the cache can be disabled | Neither is reachable from the app. |
| docs/INFERENCE.md | Only availability failures trigger hybrid fallback | A capability mismatch also does (INT-4). |
| docs/VERIFICATION.md | Default seccomp profile required | Any seccomp entry passes (VER-1). |
| NOTICE, COPYRIGHT | NOTICE refers to `docs/BRANDING.md` and `THIRD_PARTY_LICENSES.md`; COPYRIGHT refers to `THIRD_PARTY_LICENSES.md` | Neither file exists. |

## 9. Missing compared with the owner's specification

- **AI providers:** native Anthropic, Gemini and Groq clients; a provider protocol; multiple configured providers; cost, memory, latency or privacy-aware routing; token accounting.
- **Local AI:** MLX or whisper.cpp integration; configurable Ollama host; model management.
- **Audio:** pause/resume; latest-question extraction; speaker differentiation beyond source labels.
- **Interview:** answer scoring rubric; STAR builder; job-description context; generated question bank (the app has 3 fixed questions per track); exportable session report.
- **UI:** detected-question panel; menu bar extra; per-answer latency display (a session-level first-token percentile card exists); connection health; permissions onboarding; configurable shortcuts.
- **Testing:** an integration test against real Ollama; a run of the existing opt-in Docker test (`testLiveContainerCases`, never run); UI tests; benchmark results.
- **Release:** README and other repository docs; `.app`/`.dmg` packaging; app icon (`.icns`); CI workflows; SECURITY, PRIVACY and THREAT_MODEL docs; `.env.example`; third-party notices.

## 10. Security, privacy, licensing and policy

**What is already sound:**
- capture starts only on user action, behind a consent toggle
- cloud requests require explicit per-session consent, checked on every request, with per-source context scoping
- the endpoint guard rejects plaintext HTTP, credentials in URLs and redirects
- SQL is parameterised
- record payloads are encrypted
- generated code never runs on the host
- untrusted screen, resume and history text is placed in a JSON evidence block

**What needs work:**
- redaction gaps (CAP-1, INT-12)
- key handling and erase semantics (STO-1, STO-2, STO-4)
- global context toggles (DESK-6)
- the transcript prompt channel (INT-3)
- VM mount hardening (VER-2)
- the seccomp check (VER-1)

**Licensing.** `LICENSE` holds the AGPL-3.0 text as a proposal. NOTICE says no licence has been adopted. COPYRIGHT reserves rights to Vineet Bhatt. The owner has not chosen a licence. Nothing should be published until that decision is made (STO-13).

**Owner policy check.** No code hides the app from screen sharing, evades proctoring, or conceals assistance. A search for `sharingType`, content protection, window levels and related terms found only two exclusion settings. `excludesCurrentProcessAudio = true` (`CaptureController.swift:282`) keeps the app's own sound out of its system-audio transcription. `excludedBundleIDs` (`CaptureController.swift:243`) removes the app from its own capture picker. Neither hides the app from other software.

## 11. Maintainability

- **Very dense style.** 32 lines in the desktop module alone exceed 160 characters, and statements are frequently joined with semicolons. This slows review and makes diffs noisy.
- **God object.** `Workspace` mixes live, coding, mock, provider, storage and metrics state, with no dependency injection, so it is hard to test.
- **No provider protocol.** Adding a vendor means editing switches in several places.
- **Unchecked thread safety.** Five capture types use `@unchecked Sendable` and rely on manual queue discipline.
- **Duplicated constants.** Socket paths, image tags and the runner exit-code protocol are repeated across Swift, shell and Python.

## 12. Limits of this audit

- No GUI was launched, no microphone or screen was captured, no Docker container ran, and no real model inference ran.
- Runtime consequences stated as "expected" (for example TCC behaviour without usage strings) are inferred from Apple documentation and SDK headers, not observed.
- Low-severity findings marked unverified were not re-checked.
- The completion estimate in PROJECT_STATUS.md is a documented judgement, not a measurement.
