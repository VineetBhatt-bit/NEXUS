# NEXUS AI — Development roadmap

Copyright (c) 2026 Vineet Bhatt.

Last revised: 2026-12-03.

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

## Next milestones (agreed 2026-12-12)

The owner agreed this plan on 2026-12-12 ("Yes, record it"). Three planners proposed milestones, each from one lens: release readiness, measured quality, and value to the person practising. A judge merged them into one sequence. A checker tested 78 claims about the project's state against the repository and found 5 slips, corrected here.

It comes after steps 1 to 4 of the owner's plan of 2026-12-10:
- the redesign and polish pass;
- the download page;
- the development build, which is built but not published (HANDOVER.md, "The development build, built and not yet published").

The phases below stay the long-term map. This is the order of the next stretch of work. Every milestone keeps the hard rules in CLAUDE.md: no concealment, consent before capture, cloud only with consent, untrusted text never as instructions, generated code only in containers, honest reporting, and a regression test for every fix.

### M1. See the built app working, and write down what "releasable" means (effort M, first)

The development build was never launched (HANDOVER.md). 19 on-screen checks are blank: DESK-R1.2–7, INFE-1.1–5, PANEL.1–7 and DESK-24.6. Nobody has seen the app on screen since the redesign. "Not releasable" (PROJECT_STATUS.md) has no written criteria.

- **Agent, before the owner's sittings:**
  - Re-check every string docs/ON_SCREEN_CHECKS.md quotes against the current code. Its parts were checked before `ec3ddfc` and `ae5fe67`; only DESK-R1.2 and PANEL.3 were updated for those two. *Done 2026-12-12 (`e54156e`): none was stale.*
  - Add Part 6, MOCK: one round on each of three tracks, Next question, the Practice report card, End session clearing the round, a keyboard-only pass and a VoiceOver pass. *Done 2026-12-12 (`9ce793c`).*
  - Add check A, a first launch in a new standard macOS account. Record each permission prompt word for word and compare it with packaging/Info.plist, and record any Keychain prompt for the ad-hoc signature (STO-3). *Done 2026-12-12 as Part 7, FIRST.*
  - Add check B, the Coding page's "Run isolated tests" through the `nexus` VM. *Done 2026-12-12 as Part 8, CODE.*
  - Draft release criteria in Phase 12, each with how it is checked.
- **Owner:**
  - Install the app from the checked development image in `.claude/worktrees/release-dmg/dist/` (SHA-256 `2b240e3b…`, built from `46d2a97`), not from the main `dist/`. Confirm its `SOURCE.txt` before each sitting.
  - Run the checks in the checklist's order, never with the 18 GB model and the VM running together.
  - Create the temporary account for check A and delete it afterwards.
  - Approve the release criteria.
- **Agent, after each sitting:**
  - Corroborate each result with the macOS log and record it.
  - Give every failure an ID and a severity in HANDOVER.md, "Known bugs", and add it to the notes' Known issues.
  - Correct only the lines that a recorded check contradicts.
- **Done when:**
  - No check in the checklist is left blank.
  - Each result cites a log excerpt or the owner's screenshot, or is marked owner-reported, as DESK-24.2 was.
  - Every failure has an ID and a severity.
  - The release criteria are approved and committed.

### M2. A reproducible redaction benchmark (effort M, agent-led, alongside M1)

Redaction is privacy-critical (CLAUDE.md). Its recorded figures cannot be rerun: after the CAP-2/17/18 commit, 134 of 207 leak lines were caught, and 0 of 252, 12 of 448 and 55 of 3,000 ordinary lines were damaged (PROJECT_STATUS.md, update log). They came from probe corpora that were never committed, because those contained realistic fake secrets (Phase 4).

- **Protocol first.** Commit it before any scoring: metrics, categories, span labels and the reporting format.
- **Corpus.**
  - A generator builds the corpus, with secrets assembled by string concatenation so that no literal token is committed.
  - It has a development split, and a held-out split written by someone who did not write the rules. Its hash is committed before the first scoring run, and it is never edited after results are seen.
- **What is scored.**
  - The text path (`ScreenPrivacy.redact`), the OCR path (rendered in fonts, themes and scales fixed in the protocol, with the OCR character error rate reported beside each leak rate) and the prompt path (`TranscriptExcerpt.redacted`).
  - Per category: recall, partial exposure, and ordinary lines altered, each with 95 % Wilson intervals.
- **Afterwards.**
  - Every held-out miss is assigned to a known or a new gap in docs/CAPTURE.md.
  - A default-run regression gate covers the development split, with thresholds taken from the first measured baseline. Held-out scoring stays opt-in.
- **Owner:** choose who writes the held-out split (a classmate, a faculty member or a separate agent session), approve committing the generated corpus, and decide which gaps to fix.
- **Done when:**
  - `git log` shows the protocol and held-out hash before the results.
  - The benchmark runs offline and prints the numbers recorded in benchmarks/results/.
  - A secret scanner finds no literal credential in the corpus.
  - The gate fails on a deliberately weakened rule and passes at HEAD.

### M3. Fix what M1 finds, and enforce consent in the model (effort L)

- **Every M1 failure** gets a fix with a regression test that fails on the parent commit, and an on-screen re-check on a bundle whose `SOURCE.txt` names the fix. Otherwise the owner records a deferral.
- **Consent in the model.** Consent before capture is today enforced in the view (docs/THREAT_MODEL.md). A capture protocol is injected into `Workspace`, as `VaultService` and `AnswerEngine` are. It refuses to start without consent, and stops capture when consent is withdrawn, on any page. Mocked tests are labelled as such and mutation-checked.
- **Smaller defects:**
  - DESK-25;
  - the close dialog's confirm button;
  - the empty accessibility value;
  - the Dashboard and sidebar naming the inventory's first model, while the model used depends on the preferred setting and on routing (`Interview.swift`): name the model actually used.
- **STO-8:** a new full-reset action, proposed name "Delete everything". After asking, it removes the vault key and files, as today's "Delete saved data" does, and also the API keys and the provider settings.
- **Audio input restarts:** reproduce from the macOS log during a fixed capture with no clicks, before fixing anything.
- **If PANEL.5 shows the app reading its own windows** through its own capture: keep its own windows out of its own analysis input only. Other apps' captures and shares stay unchanged, and ConcealmentPolicyTests stays green.
- **Owner:** approve the self-capture approach and the wording of "Delete everything", decide the destructive button's styling and, after measuring it, the secondary text contrast, and re-run the changed checks.

### M4. A measured baseline on this Mac: practice feedback, smaller models, latency and memory (effort L)

- **Protocol first**, as in M2.
- **Test answers.** Committed answers for the 18 Mock questions, strong, partial and weak, each weak one with a named planted flaw labelled before any model sees it. The owner writes or approves them.
- **Feedback baseline.** An opt-in live harness, like LiveOllamaTests, records today's feedback for every answer. A person counts how often it names the planted flaw.
- **Models.** qwen3-coder:30b and one or two smaller models the owner pulls, each with its digest, quantisation and licence recorded in docs/INFERENCE.md.
- **Latency and memory.**
  - Sizes: a short question, the 3 KB Orchard problem, and a prompt near the 16,384-token window. Each runs cold and warm, with at least 20 samples before any P50 or P95 is reported (Phase 10).
  - Memory: Ollama's resident size, the change in swap, and the app's RSS, with each model unloaded after its run.
- **Also measured:**
  - the TokenEstimate calibration per model family;
  - the app's CPU use while idle, during capture, and full screen on another Space;
  - the length of the audio packets from each source.
- **A routing note.** With two models installed and no preferred model set, routing can alternate between them and reload each. Measure with a preferred model set, or record the reloads.
- **Done when:** the protocol precedes the results in `git log`, and the results files hold raw data, the model digests, the Ollama version, the hardware, the macOS build and the commit, with every value from an actual run.

### M5. Rubric-scored practice feedback, grounded in the student's own words (effort L)

- **The rubric.** docs/RUBRIC.md, written or approved by the owner: criteria per track family, each with a few levels described in words.
- **Scoring.**
  - Pure NexusIntelligence types for each criterion: a level, an evidence quote and one improvement.
  - A strict decoder, and a check that each quote really appears in the answer. A criterion without grounded evidence shows "Not scored", never a guessed level.
  - The scoring request carries the track's instructions and the rubric, leaves out earlier turns, and puts the answer in the user message as data.
- **The Mock page** shows one row per criterion, its level in words, the evidence, and an "estimate" label. Cloud requests keep the existing consent and scope checks.
- **Owner:** set the acceptance targets from the M4 baseline before the live evaluation, and decide whether numbers are shown.
- **Done when:**
  - Mocked tests cover malformed output, levels out of range and quotes that are not in the answer.
  - A live evaluation on M4's answers reports the share of outputs that parse, how well strong and weak answers are told apart, and planted flaws named against the baseline.
  - The MOCK on-screen checks pass on a rebuilt bundle.

### M6. Beyond one Mac, the signing decision, and a release candidate (effort M)

- **A second system.** A macOS 14 virtual machine on the development Mac and/or a second Apple Silicon Mac, in a fresh standard account.
- **The stranger's path:**
  - download the image, so that macOS quarantines it, and verify its checksum;
  - follow that macOS version's Gatekeeper steps and write them down exactly;
  - open every page, observe the permission prompts, and see the app's "Ollama unavailable" message with no Ollama running;
  - with a small model, get a typed answer and a Mock review.
- **If macOS 14 is never run,** the owner decides whether to raise the declared minimum.
- **The signing decision.**
  - On the signed path, run the DMG script with `NEXUS_DEVELOPER_ID` and `NEXUS_NOTARY_PROFILE`, and move the keys to the data-protection keychain with a migration that never replaces an existing key (STO-2, STO-1).
  - Otherwise, building from source is the trusted path, and the ad-hoc override steps are verified by a second person.
- **The release candidate.** Build it in a clean checkout, check it against every M1 criterion, and claim-check its notes and the site. It is published only when the owner asks.
- **Owner:**
  - a second Mac, or approval of the VM and its download;
  - the Gatekeeper override by hand;
  - the Apple Developer Program decision, with Apple credentials never given to an agent;
  - the branding review with counsel (docs/BRANDING.md);
  - the GitHub CLI sign-in.

### Not now, and why

- **Publishing v1.0.0-dev.1.** The owner deferred it on 2026-12-12. When it resumes, add M1's findings to the notes' Known issues first, because the app in that image was never launched.
- **An identity check of the listener on Ollama's port.** The threat model trusts code that runs as the user, and the gap is already disclosed.
- **Native Anthropic, Gemini or Groq clients.** The existing cloud path has never been called live. M1's release criteria decide whether cloud is labelled experimental.
- **A consented audio test set, and speech accuracy by word and character error rate.** These need consenting speakers, possibly the university's ethics approval, and a lot of the owner's time.
- **A blind, multi-rater study of answer usefulness.** It needs raters and M5's rubric first.
- **Model guidance by memory size, and a first-run checklist.** Thresholds taken from one 24 GB Mac would be guesses. Revisit after M6.
- **Question bank v1 (Phase 6) and session reports with progress over time.** Build them after M5 shows that rubric feedback is reliable. Reports also need vault schema versioning (STO-5).
- **Spoken answers in the Mock studio.** Capture in the app is unverified until M1 and M3.
- **More coding exercises.** Each needs an exhaustive oracle and live container runs.
- **MLX or whisper.cpp.** Only after a measured gap (Phases 3 and 7).
- **A menu bar extra and configurable shortcuts.**
- **CI and GitHub Actions.** The owner left them out on 2026-12-03.
- **Reproducible builds and build provenance.**
- **Unifying screen and prompt redaction (INT-12) before M2 measures them.**
- **Vercel as a second host.**
- **New numbers on the site or in the README before the owner has reviewed the results file they come from.**
- **Anything paid.** NEXUS AI stays free (owner, 2026-12-10).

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
- **Move view-local state that must survive navigation** into models: done (DESK-5, DESK-21; `56ee389`).
- **Add a permissions onboarding view** showing Microphone, Speech Recognition and Screen Recording state, with links to System Settings (CAP-13). Partly done: the Live page has a read-only "macOS capture permissions" panel with System Settings links (`56ee389`).
- **Fix the session controls:** done. "End session" asks first (DESK-10), and the `busy` early return (DESK-4) is fixed, each with regression tests. Closing the studio window now ends the session (DESK-23, `56ee389` and `90f4dac`). Closing the studio window or quitting now asks first when the session has work (DESK-24, `40d85a1`, the owner's decision; not checked on screen yet).
- **Review the transcript before it is sent (DESK-R1):** "Answer spoken question" sent the rolling transcript without review. Let the user review or select it, and keep the reviewed image (DESK-R3). Steps 1–7 are done: newest-first clipping (INFE-3), the untrusted spoken-question field, capture lines, a pure review model, the studio wiring, the review card on the Live page and the final checks with their fixes (`ed8cc83`–`af9e8ff`). The owner's on-screen checks are in HANDOVER.md.
  - The prompt uses `TranscriptExcerpt.prepare` since `2519211`: it cuts at a line start, a word or a scalar boundary, and redacts before and after the cut.
  - Send exactly what the user reviewed. Codex's first attempt instead refused any transcript the clip or the redactor changed; it broke the button for long transcripts and was removed.
- **Formatting:** reformat touched files to one statement per line. No mass reformat of untouched files.

## Phase 3 — Audio and transcription

- **Speech detection:** let the noise floor adapt during sustained high-energy periods, and add onset and hangover hysteresis (CAP-3, CAP-7).
  - Partly done (`070944a`): the gate learns steady noise, needs a 35 ms onset and keeps its noise floor between utterances.
  - Open: non-steady noise (CAP-3). With ~100 ms packets the gate may learn a steady voice as noise (CAPT-1); measure it on real audio.
- **Audio ducking:** set `voiceProcessingOtherAudioDuckingConfiguration` with ducking level `.min`. The API cannot switch ducking off, so this only minimises it; check the result by ear (CAP-4). Set in `070944a`; not yet checked by ear.
- **Pause and resume** for each source.
- **Question pipeline:** the spoken-question review card (DESK-R1, `59f1c03`) suggests the newest question-like line from system audio (usually the interviewer), else the newest system-audio line, else the newest question-like line, else the newest line, and sends only the lines the user ticks, as untrusted evidence (INT-3). Open: recognise a question without "?" or a leading question word, including Hindi (CAP-8), and check the card on screen.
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
- **Change detection:** only the region is hashed now (CAP-5, `070944a`). Still to do: an adaptive OCR rate, and measuring real-frame OCR latency.
- **Capture configuration:** free-form region selection, configurable capture frequency, and stream resize handling (CAP-11).
- **Tests:** OCR accuracy fixtures on code-font screenshots, and diagram attachment through a vision model when one is installed.

## Phase 5 — AI provider architecture

- **Provider layer:**
  - introduce an `InferenceProvider` protocol (stream, cancel, capabilities, health)
  - port the Ollama and OpenAI-compatible clients onto it
  - add native Anthropic Messages and Google Gemini clients; Groq goes through the OpenAI-compatible client with a preset
- **Configuration:**
  - several configured providers, each with a Keychain key
  - an ordered fallback chain, with fallback limited to real availability failures (INT-4). Every cloud request now refuses unshared attachments (`ec4788b` for hybrid, `99627c5` for plain cloud, DATA-6). Earlier turns from unshared sources are left out (DATA-7). Since `f7f7d7a` every cloud route label counts the ones left out (DATA-8), and since `1163eb6` an answer records only the sources its route sent (DATA-9). Since `76da13b` the engine reports whether a route is local, rather than the label being read for that (CRIT-2). All are covered by mocked tests only. Hybrid no longer falls back when Ollama fails to load a model (INFE-5).
  - configurable Ollama host (INT-14)
- **Reliability:** retries with exponential backoff and `Retry-After` handling, and surfaced provider error bodies (INT-7, INT-8).
- **Context management:** done for local requests (INFE-1, `325aefa`). The engine reads `context_length`, sets `num_ctx` and `num_predict` (16,384 and 4,096 by default, both on the Models page), estimates tokens per character class with measured calibration, and sends `truncate: false` and `shift: false` so Ollama refuses instead of truncating.
  - Open: cloud requests have no token budget or output cap, and context sources shrink together rather than having their own budgets.
  - Open: Ollama versions older than 0.34.2 were not checked, and image-token costs are a fixed 1,024-token reserve.
  - Original note (INT-2, INT-5): Observed in Phase 1.3: Ollama loaded `qwen3-coder:30b` with a 4,096-token context, so longer prompts were cut silently before `325aefa`. Pick `num_ctx` with memory in mind: on this 24 GB Mac, the model alone pushed swap to about 11.6 GB.
- **Routing:** consider memory, latency, cost and privacy alongside the current classifier (INT-9). History is scoped per page since Phase 1.4 (INT-18, DESK-6); consider scoping by interview mode as well.
- **Tests:** contract tests per provider against recorded fixtures, plus opt-in live tests gated by environment variables.

## Phase 6 — Coding intelligence and interview preparation

- **Verifier image:**
  - build it on the `nexus` Colima VM: done by Codex on 2026-11-30, both stages
  - run the live verification tests for all nine languages and record the results: done on 2026-12-03 on the current code, generated edge cases included (`bd23483`)
  - pin the image by digest and check the seccomp profile (VER-1, VER-10): done in `ed61bf5`
  - document a VM without the `$HOME` mount, and stop the silent fallback to other Docker daemons (VER-2, VERI-3): done in `4900336`, `4bb8a5e`; the app also refuses to run code in a `nexus` VM that shares a host folder
- **Verifier fixes:**
  - require non-empty expectations (VER-5): done in `ed61bf5`
  - distinguish infrastructure timeouts and compiler overflow (VER-3, VER-4): overflow done, timeouts partly (`ed61bf5`)
  - test `runner.py` (VERI-1): done in `c5c582e`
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
  - per-answer first-token and total latency: a badge exists (`58e4a0f`), not yet seen on screen
  - connection status
  - compact and expanded layouts
- **macOS integration:**
  - menu bar extra for quick capture and status
  - floating answer panel over other apps: done in code (`ad98717`–`5103782`), visible in shares and recordings; window and accessibility tests and the DESK-26 fix in `be35f06`–`5d93d96`; not yet checked on screen (docs/ON_SCREEN_CHECKS.md, Part 4)
  - configurable keyboard shortcuts
- **Accessibility:** audit for VoiceOver labels, contrast in light and dark mode, and keyboard navigation. On macOS 27, read in process, SwiftUI's selectable text dropped a custom accessibility label (DESK-26, found in the answer panel); the panel's tests show how to read the accessibility tree offscreen.
- **Rendering performance:** incremental Markdown and highlighting while streaming (DESK-7).

## Phase 9 — Security and privacy

- **Keychain:** use the data-protection keychain with key migration (STO-2; needs signing). Silent re-keying (STO-1) was fixed in Phase 1.4.
- **Erase:** the key is destroyed and the files are deleted, and the vault is excluded from backup (STO-4, done in Phase 1.4). To make older backups unreadable too, move the key to the data-protection keychain (STO-2). Still to do: a full reset including API keys and preferences (STO-8).
- **Storage hardening:** schema versioning (STO-5), and authenticate the `day` column (STO-6). Saving over a profile that cannot be decrypted asks first since `a9521a0` (DESK-22; mocked tests, the alert not checked on screen).
- **Documents:** SECURITY.md, PRIVACY.md (with the network behaviour) and docs/THREAT_MODEL.md exist (`c6ed738`). Still to do: `.env.example`, and closing the gaps the threat model lists, for example the unauthenticated local Ollama port and unpinned runner packages.
- **Rendering model output:** answers have rendered as plain text since `56ee389`, so links in model output are not clickable (DESK-18; not checked on screen). If Markdown rendering returns, keep links inert or confirm before opening them.

## Phase 10 — Testing and benchmarks

- **Integration tests:** real Ollama (opt-in), real Docker runner (opt-in), and UI smoke tests.
- **Coverage gaps:** tests for permission-failure paths and for long sessions (memory).
- **BENCHMARKS.md:**
  - include the hardware and model configuration and the method
  - report P50, P95 and P99 where at least 20 samples exist
  - targets: time to first token, partial transcription latency, OCR latency per frame size, idle CPU use
  - measured numbers only
  - `testLiveLatencyBenchmark` (`99627c5`, opt-in with `NEXUS_VERIFY_BENCHMARK=1`) times 25 one-case Python verifications. One run on 2026-12-03, each verification including the VERI-3 share check: p50 1016 ms, p95 1079 ms, p99 1105 ms ([record](benchmarks/results/2026-12-03-live-runs.md)). Codex's session on 2026-11-30 reported p50 500 ms, p95 518 ms and p99 531 ms, before the share check existed; that run was not reproduced and is not comparable. At n=25 the p99 is the slowest sample.

## Phase 11 — Documentation and packaging

- **Repository docs:** README (`57abc0d`), CONTRIBUTING, GOVERNANCE, docs/INSTALLATION.md and THIRD_PARTY_LICENSES.md (`c6ed738`) exist. NOTICE and CLAUDE.md point to THIRD_PARTY_LICENSES.md since `7839e14` (DOC-1, with the owner's approval). Still to do: ARCHITECTURE, CHANGELOG and DEVELOPMENT.
- **Reconcile existing docs:** align `docs/STATUS.md`, `docs/CAPTURE.md`, `docs/INFERENCE.md` and `docs/VERIFICATION.md` with reality (audit section 8), and remove references to files that do not exist.
- **Packaging:**
  - release `.app` and `.dmg` scripts with checksums: done (`c6ed738`, fixed in `f73bda0`).
    - The app carries LICENSE, COPYRIGHT, NOTICE, THIRD_PARTY_LICENSES.md, PRIVACY.md and a SOURCE.txt naming the repository and commit.
    - The DMG holds the app, LICENSE, SOURCE.txt and the installation notes, with a SHA-256 file beside it. Its name says whether it is a `development`, `signed-unnotarized` or `notarized` build.
    - A development DMG was built and verified in a clean clone on 2026-12-03. The signed and notarised paths are untested.
  - a notarisation workflow that activates only when signing credentials exist: `scripts/package-dmg.sh` signs with `NEXUS_DEVELOPER_ID` and also notarises when `NEXUS_NOTARY_PROFILE` is set (`c6ed738`). Since `f73bda0` it names the DMG `notarized` only after Apple accepts it, and stops with notarytool's output when notarisation fails or is rejected. Untested, as there is no Developer ID.
- **GitHub Actions:** build and test on macOS runners, dependency scanning, and a release workflow that produces unsigned artefacts until signing is available. Left out for now (owner, 2026-12-03).

## Phase 12 — GitHub release (owner approval required)

1. Licence adopted: done 2026-11-30 (AGPL-3.0-only).
2. Remote verified: done (`VineetBhatt-bit/NEXUS`).
3. Visibility chosen: done (public).
4. Release notes written: not yet; there is no release.
5. Push with the owner's go-ahead: first push done 2026-11-30. Never force-push.
