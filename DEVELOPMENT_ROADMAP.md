# NEXUS AI — Development roadmap

Copyright (c) 2026 Vineet Bhatt.

Last revised: 2026-11-29.

The roadmap follows the owner's phase plan (phases 0–12), adapted to the code that exists. Defect IDs refer to [PROJECT_AUDIT.md](PROJECT_AUDIT.md). Every phase ends with tests passing, [PROJECT_STATUS.md](PROJECT_STATUS.md) and [HANDOVER.md](HANDOVER.md) updated, and a commit.

Principles:

- Fix what exists before adding features.
- Fix privacy and data-loss defects before convenience features.
- Measure before optimising.
- Keep existing working code unless a defect or measured need justifies a change.

## Decisions that belong to the owner

These are not made by a coding agent. Each phase that depends on one says so.

| Decision | Needed before | Options and trade-offs |
|---|---|---|
| **Licence** | Decided 2026-11-30: **AGPL-3.0-only** (owner). The comparison below is kept for the record. | **MIT**: shortest and most permissive; no patent grant. **Apache-2.0**: permissive, explicit patent grant, standard NOTICE handling; a common choice for applications that welcome contributors. **AGPL-3.0** (current proposal from Codex): strong copyleft; anyone who distributes or network-serves a modified version must publish their source; discourages proprietary forks but also some contributors. |
| **Repository visibility and publishing** | Decided 2026-11-30 (owner) | Public repository https://github.com/VineetBhatt-bit/NEXUS, first pushed 2026-11-30 at the owner's request. Later pushes also happen only when the owner asks. Never force-push. |
| **Apple Developer Program** (paid) | Signed and notarised `.dmg` | Without it, only ad-hoc-signed local builds (not notarised) are possible. Users must then bypass Gatekeeper manually, and some keychain behaviour differs (STO-2, STO-3). |
| **Cloud provider accounts and keys** | Phase 5 live tests | Mocked tests need none. Live verification needs owner-supplied keys entered in the app, stored in the Keychain. |
| **Large model downloads** | Phase 7 | The client never downloads models. Any additional Ollama or MLX model is pulled by the owner. |

## Immediate priorities (Phase 0–1)

| # | Task | Acceptance | State |
|---|---|---|---|
| 0.1 | Import the Codex tree unchanged into git | Commit `0a26599` | Done |
| 0.2 | Harden `.gitignore` | Commit `c0a5e81` | Done |
| 0.3 | Audit and continuity documents | PROJECT_AUDIT, PROJECT_STATUS, DEVELOPMENT_ROADMAP, CLAUDE.md, HANDOVER committed | Done (`f7d2138`) |
| 1.1 | Fix DESK-1 and DESK-2; make `scripts/swift.sh` executable | `bash scripts/swift.sh build` succeeds; full `swift test` passes | Done (22 pass, 1 skipped) |
| 1.2 | App bundle script: assemble `NEXUS AI.app` with Info.plist, entitlements, icon generated from `assets/mark.svg`, ad-hoc signature; create the `script/build_and_run.sh` that the Codex "Run" action references | The app launches, renders its window, and permission prompts show NEXUS AI's usage strings | Done: launches and shows its window; usage strings embedded; a live permission prompt is not yet observed |
| 1.3 | First end-to-end check with local `qwen3-coder:30b` | One real answer streamed through the engine, recorded in HANDOVER.md | Done: `LiveOllamaTests`, 3/3 passes |
| 1.4 | Fix priority privacy and data-loss defects: CAP-1 (high); STO-1 with DESK-8, STO-4, DESK-6 (medium) | New regression tests for each | Done: CAP-1, STO-1/DESK-8, STO-4, DESK-6 |

## Phase 2 — Application foundation

- **Split `Workspace`** into focused models with injected dependencies, so they can be unit-tested.
  - **Done:** storage (`SavedData`, injected `VaultService`), answering (`AnswerSession`, injected `AnswerEngine`) the Coding page's test run (`CodingSession`, injected `CodeRunner`, 8 tests in `CodingSessionTests`) the Mock studio's practice round (`MockInterview`, 6 tests in `MockInterviewTests`) and inference settings (`ProviderSettings`, injected `APIKeyStore`, 11 tests in `ProviderSettingsTests`). The split is complete. `Workspace` is now a facade, and the views are unchanged. `WorkspaceFlowTests` and `WorkspaceFacadeTests` (38 mocked tests) cover the Phase 1.4 flows: the shared first open, erase racing an open, a save, a reload, a profile save or a delete, the stale-key erase guard, an incomplete erase, save-error reporting, a deleted answer leaving later prompts, and the facade's change notifications and messages.
- **Move view-local state that must survive navigation** into models: DESK-5, DESK-21.
- **Add a permissions onboarding view** showing Microphone, Speech Recognition and Screen Recording state, with links to System Settings (CAP-13).
- **Fix the session controls:** done. "End session" asks first (DESK-10), and the `busy` early return (DESK-4) is fixed, each with regression tests. Still open: closing the main window does not end the session (DESK-23).
- **Formatting:** reformat touched files to one statement per line. No mass reformat of untouched files.

## Phase 3 — Audio and transcription

- **Speech detection:** let the noise floor adapt during sustained high-energy periods, and add onset and hangover hysteresis (CAP-3, CAP-7).
- **Audio ducking:** set `voiceProcessingOtherAudioDuckingConfiguration` with ducking level `.min`. The API cannot switch ducking off, so this only minimises it; check the result by ear (CAP-4).
- **Pause and resume** for each source.
- **Question pipeline:** extract the latest question per utterance, show it in a detected-question panel, and offer "Answer this question" instead of copying the whole transcript (CAP-8). Pass transcript text as untrusted evidence (INT-3).
- **Recovery:** restart on audio route change (CAP-16), and surface dropped audio packets (CAP-14).
- **Speech engine:** keep Apple's on-device recognizer as primary. Evaluate whisper.cpp only if a measured accuracy gap justifies the dependency (see Phase 7).
- **Tests:** test the decoder and controller state machine with injected audio buffers.

## Phase 4 — Screen intelligence

- **Redaction.** The credential classifier and token formats were rewritten in Phase 1.4 (CAP-1, `RedactionTests`). Remaining work:
  - **Over-redaction of ordinary code:** fixed (CAP-2, CAP-17, CAP-18). About 3% of rows of four 4-digit numbers still look like valid cards.
  - **Known leaks:**
    - two-line pairs (Kubernetes `- name:` / `value:`, plist `<key>` / `<string>`)
    - OCR misspellings (`PASSW0RD`, `API_ KEY`)
    - non-English labels
    - positional secrets (`mysqli_connect(..., "pw")`, `HTTPBasicAuth("u", "pw")`)
    - connection-string `Password=…;` values without digits in the name position
    - XML elements
    - PGP and non-dash PEM headers
    - plain-word values for weak names (`secret: supersecretvalue`)
    - US numbers without separators or a label; unlabelled Indian 5-5 numbers; PAN, SSN and passport numbers; obfuscated emails; all-lowercase or all-digit Bearer values
  - **A shared redaction corpus.** The adversarial probe corpora were not committed because they contain realistic fake secrets. Consider a scrubbed version as committed fixtures.
  - **Prompt-side redaction** in `NexusIntelligence` (INT-12) still uses its own narrower patterns. Share one implementation.
- **Change detection:** hash only the region, plus an adaptive OCR rate. Measure real-frame OCR latency (CAP-5).
- **Capture configuration:** free-form region selection, configurable capture frequency, and stream resize handling (CAP-11).
- **Tests:** OCR accuracy fixtures on code-font screenshots, and diagram attachment through a vision model when one is installed.

## Phase 5 — AI provider architecture

- **Provider layer:**
  - introduce an `InferenceProvider` protocol (stream, cancel, capabilities, health)
  - port the Ollama and OpenAI-compatible clients onto it
  - add native Anthropic Messages and Google Gemini clients; Groq goes through the OpenAI-compatible client with a preset
- **Configuration:**
  - several configured providers, each with a Keychain key
  - an ordered fallback chain, with fallback limited to real availability failures (INT-4)
  - configurable Ollama host (INT-14)
- **Reliability:** retries with exponential backoff and `Retry-After` handling, and surfaced provider error bodies (INT-7, INT-8).
- **Context management:** read `context_length`, set `num_ctx`, budget tokens per context source, and make the output cap configurable (INT-2, INT-5). Observed in Phase 1.3: Ollama loaded `qwen3-coder:30b` with a 4,096-token context, so longer prompts are cut silently today. Pick `num_ctx` with memory in mind: on this 24 GB Mac, the model alone pushed swap to about 11.6 GB.
- **Routing:** consider memory, latency, cost and privacy alongside the current classifier (INT-9). History is scoped per page since Phase 1.4 (INT-18, DESK-6); consider scoping by interview mode as well.
- **Tests:** contract tests per provider against recorded fixtures, plus opt-in live tests gated by environment variables.

## Phase 6 — Coding intelligence and interview preparation

- **Verifier image:**
  - build it on the `nexus` Colima VM
  - run the live verification tests for all nine languages and record the results
  - pin the image by digest, check the seccomp profile name, and document a VM without the `$HOME` mount (VER-1, VER-2, VER-10)
- **Verifier fixes:**
  - require non-empty expectations (VER-5)
  - distinguish infrastructure timeouts and compiler overflow (VER-3, VER-4)
  - compile once and run many cases (VER-8)
  - fix code-fence extraction (VER-12)
- **Coding workspace features:**
  - import model-proposed test cases
  - detect the language from the code fence
  - proper syntax highlighting
- **Interview engine:**
  - question bank per track, plus generated follow-ups
  - answer scoring rubric (structure, correctness, clarity, STAR completeness)
  - STAR story builder
  - optional job-description context
  - exportable session report
  - no fabrication of experience: the model must only use the user's own profile

## Phase 7 — Local AI and offline

- **Wire up existing pieces:** connect model warm-up to the UI, add a model health indicator, and handle Ollama being absent.
- **Offline tests:** offline-mode behaviour tests with the network disabled.
- **MLX evaluation:** evaluate mlx-swift for a small fast model only if benchmarks show a latency gain over Ollama on this machine. Check dependency licences first.
- **Memory-aware model choice:** use the available memory against the model size.

## Phase 8 — UI/UX and accessibility

- **Main window:**
  - detected-question panel
  - per-answer first-token and total latency
  - connection status
  - compact and expanded layouts
- **macOS integration:**
  - menu bar extra for quick capture and status
  - configurable keyboard shortcuts
- **Accessibility:** audit for VoiceOver labels, contrast in light and dark mode, and keyboard navigation.
- **Rendering performance:** incremental Markdown and highlighting while streaming (DESK-7).

## Phase 9 — Security and privacy

- **Keychain:** use the data-protection keychain with key migration (STO-2; needs signing). Silent re-keying (STO-1) was fixed in Phase 1.4.
- **Erase:** the key is destroyed and the files are deleted, and the vault is excluded from backup (STO-4, done in Phase 1.4). To make older backups unreadable too, move the key to the data-protection keychain (STO-2). Still to do: a full reset including API keys and preferences (STO-8).
- **Storage hardening:** schema versioning (STO-5), and authenticate the `day` column (STO-6). Ask before saving a profile over an unreadable one (DESK-22).
- **Documents:** SECURITY.md, PRIVACY.md, THREAT_MODEL.md, `.env.example`, and a network-behaviour statement.
- **Rendering model output:** disable clickable links in model output, or confirm before opening them (DESK-18).

## Phase 10 — Testing and benchmarks

- **Integration tests:** real Ollama (opt-in), real Docker runner (opt-in), and UI smoke tests.
- **Coverage gaps:** tests for permission-failure paths and for long sessions (memory).
- **BENCHMARKS.md:**
  - include the hardware and model configuration and the method
  - report P50, P95 and P99 where at least 20 samples exist
  - targets: time to first token, partial transcription latency, OCR latency per frame size, idle CPU use
  - measured numbers only

## Phase 11 — Documentation and packaging

- **Repository docs:** README, ARCHITECTURE, CONTRIBUTING, CHANGELOG, INSTALLATION, DEVELOPMENT, THIRD_PARTY_NOTICES. NOTICE and COPYRIGHT currently reference `THIRD_PARTY_LICENSES.md` instead; pick one name and update the references.
- **Reconcile existing docs:** align `docs/STATUS.md`, `docs/CAPTURE.md`, `docs/INFERENCE.md` and `docs/VERIFICATION.md` with reality (audit section 8), and remove references to files that do not exist.
- **Packaging:**
  - release `.app` and `.dmg` scripts with checksums
  - a notarisation workflow that activates only when signing credentials exist
- **GitHub Actions:** build and test on macOS runners, dependency scanning, and a release workflow that produces unsigned artefacts until signing is available.

## Phase 12 — GitHub release (owner approval required)

1. Licence adopted: done 2026-11-30 (AGPL-3.0-only).
2. Remote verified: done (`VineetBhatt-bit/NEXUS`).
3. Visibility chosen: done (public).
4. Release notes written: not yet; there is no release.
5. Push with the owner's go-ahead: first push done 2026-11-30. Never force-push.
