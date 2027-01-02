# NEXUS AI — Development roadmap

Copyright (c) 2026 Vineet Bhatt.

Last revised: 2026-12-30.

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
  - Draft release criteria in Phase 12, each with how it is checked. *Done 2026-12-12: 22 criteria, approved by the owner.*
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

- **Protocol first.** Commit it before any scoring: metrics, categories, span labels and the reporting format. *Done 2026-12-12: benchmarks/redaction/PROTOCOL.md, version 1. Its Appendix A of categories followed on 2026-12-12 (71 covered, 56 known gaps, 23 ordinary; on 2026-12-13 the owner cut the known gaps to 43, keeping Hindi as the one non-English label-gap language), checked by running one example per category, and so did the template format, benchmarks/redaction/TEMPLATE_FORMAT.md, tested by an implementer's and a held-out writer's reads.*
- **Corpus.** *Development split: corpus version 1 recorded on 2026-12-16 (1,008 templates, 5,769 items and the 300-line project-source fixture; seed and hash in PROTOCOL.md, "Corpus version 1, 2026-12-16"). The held-out split is not written yet.*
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
- **Consent in the model.** Consent before capture was enforced in the view before `f59b127` (docs/THREAT_MODEL.md). A capture protocol is injected into `Workspace`, as `VaultService` and `AnswerEngine` are. It refuses to start without consent, and stops capture when consent is withdrawn, on any page. Mocked tests are labelled as such and mutation-checked. *Partly done 2026-12-19 (`f59b127`): `CaptureService` injected into `Workspace`; CaptureConsentTests (10 mocked tests and 2 source checks), 11 of 13 guard mutants killed (one rejected by the compiler, one equivalent); passed again in the release-candidate suite of `34a1b4d` (2026-12-27). Left: the on-screen re-check (owner).*
- **Smaller defects:** *Partly done 2026-12-19 (`25da6b1`): all four fixed in code, with 20 new tests (unit, mocked and offscreen) and 8 mutants caught. Left: the on-screen checks (owner), and the owner's decision on the close dialog's styling, which is provisional.*
  - DESK-25;
  - the close dialog's confirm button;
  - the empty accessibility value;
  - the Dashboard and sidebar naming the inventory's first model, while the model used depends on the preferred setting and on routing (`Interview.swift`): name the model actually used.
- **STO-8:** a new full-reset action, proposed name "Delete everything". After asking, it removes the vault key and files, as today's "Delete saved data" does, and also the API keys and the provider settings. *Partly done 2026-12-20 (`c00c202`): built with 11 mocked tests, 12 of 13 mutants caught; the survivor is the real Keychain deletion, which no test touches. Left: the owner's approval of the name, the words and the button styling, and an on-screen check, which docs/ON_SCREEN_CHECKS.md does not have yet.*
- **Audio input restarts:** reproduce from the macOS log during a fixed capture with no clicks, before fixing anything.
- **If PANEL.5 shows the app reading its own windows** through its own capture: keep its own windows out of its own analysis input only. Other apps' captures and shares stay unchanged, and ConcealmentPolicyTests stays green.
- **Owner:** approve the self-capture approach and the wording of "Delete everything", decide the destructive button's styling and, after measuring it, the secondary text contrast, and re-run the changed checks.

### M4. A measured baseline on this Mac: practice feedback, smaller models, latency and memory (effort L)

- **Protocol first**, as in M2. *Partly done 2026-12-20 (`ffb8b98`): benchmarks/feedback/PROTOCOL.md, draft version 0 with 15 decisions listed for the owner, pending the owner's approval. No harness exists, and nothing has been run or measured.*
- **Test answers.** Committed answers for the 18 Mock questions, strong, partial and weak, each weak one with a named planted flaw labelled before any model sees it. The owner writes or approves them. *Partly done 2026-12-20 (`ffb8b98`): benchmarks/feedback/answers/ holds a strong, a partial and a weak answer for each of the 18 questions, each weak one with one planted flaw labelled in its own field. Claude Code wrote them; the owner has not approved them, and they are not frozen as answer-set version 1.*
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

- **The rubric.** docs/RUBRIC.md, written or approved by the owner: criteria per track family, each with a few levels described in words. *Partly done 2026-12-27 (`c47ddfa`): docs/RUBRIC.md is draft version 0, written by Claude Code and pending the owner's approval; `Rubric.swift` holds the same rubric, and `RubricTests` compares the two line for line. Not done: the owner's approval and targets, the live evaluation on M4's answers, and the MOCK on-screen checks.*
- **Scoring.** *Done in code 2026-12-27 (`c47ddfa`), with mocked tests only (fixed model text, URLProtocol; 71 of 71 mutants caught). No model has scored an answer.*
  - Pure NexusIntelligence types for each criterion: a level, an evidence quote and one improvement.
  - A strict decoder, and a check that each quote really appears in the answer. A criterion without grounded evidence shows "Not scored", never a guessed level.
  - The scoring request carries the track's instructions and the rubric, leaves out earlier turns, and puts the answer in the user message as data.
- **The Mock page** shows one row per criterion, its level in words, the evidence, and an "estimate" label. Cloud requests keep the existing consent and scope checks. *Partly done 2026-12-27 (`c47ddfa`): the "Rubric estimate" card and its rows exist, and scoring goes through the existing engine and its consent and scope checks. Not seen on screen; its accessibility tree was read in process only.*
- **Owner:** set the acceptance targets from the M4 baseline before the live evaluation, and decide whether numbers are shown.
- **Done when:**
  - Mocked tests cover malformed output, levels out of range and quotes that are not in the answer. *Met 2026-12-27 (`c47ddfa`, RubricDecoderTests).*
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
- **The release candidate.** Build it in a clean checkout, check it against every M1 criterion, and claim-check its notes and the site. It is published only when the owner asks. *Partly done 2026-12-27 (`6e880c0`): `34a1b4d` was built in a clean clone (0 warnings; 859 tests, 17 skipped, 0 failures; a development DMG that passes `hdiutil verify`), launched from the mounted image, and checked against all 22 criteria and the pre-release floor (docs/releases/release-candidate-check-2026-12-27.md): 0 met, 8 partly met, 14 not met, and the floor not met. Not done: the claim check of the notes and the site. Nothing was published, tagged or signed.*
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
4. Release notes: drafted for the development pre-release `v1.0.0-dev.1` (docs/releases/), not yet published. No release yet.
5. Push with the owner's go-ahead: first push done 2026-11-30. Never force-push.

### Release criteria (approved by the owner on 2026-12-12)

A build may be called a release, rather than a development build, only when every criterion below is met, or when the owner has recorded in HANDOVER.md a deferral with its reason. PROJECT_STATUS.md's "Release readiness" stays "Not releasable" until then.

The owner approved these criteria on 2026-12-12 ("Approve them"). Each criterion says how it is checked and where it stood that day. The draft was reviewed before approval: an Opus completeness critic and a Sonnet fact-checker upheld 18 findings, all applied, which added several criteria. Changing a criterion needs the owner's approval again.

**Development pre-releases.** A development pre-release, such as `v1.0.0-dev.1`, is outside criteria 1 to 22, but it must meet this floor before it is published:
- It is labelled a development build in its release title, its notes and the app's About page.
- It is built in a clean checkout of a tagged commit, with `SOURCE.txt` naming that commit (criterion 17, apart from the download check).
- It comes from a commit whose full suite passes with 0 failures, ConcealmentPolicyTests included.
- Its app has been launched from the disk image at least once, and the findings of milestone M1 so far are in its notes' Known issues. Until then, the notes say that the app in the image was not launched.
- Its notes list what it has not passed, naming each failing or blank criterion.
- Its published SHA-256 is checked with `shasum -a 256 -c` on a copy downloaded from the release, straight after publishing.
- The owner explicitly approves publishing it (criterion 22).

**Works on screen**

1. **Every on-screen check has a result.**
   - Each check in docs/ON_SCREEN_CHECKS.md is ticked pass, or fail with an owner-accepted deferral, on a bundle whose `SOURCE.txt` names the release commit or a commit with no change since to the files the bundle is built from.
   - A result on a bundle whose `SOURCE.txt` says "with uncommitted changes" does not count.
   - *Checked by:*
     - `grep -c '☐ pass ☐ fail' docs/ON_SCREEN_CHECKS.md` prints 0;
     - for each named commit, `git log --oneline <that commit>..<release commit> -- Sources packaging Package.swift scripts/build-app.sh scripts/make-icon.swift scripts/swift.sh assets LICENSE COPYRIGHT NOTICE THIRD_PARTY_LICENSES.md PRIVACY.md` prints nothing.
     - These are the files `scripts/build-app.sh` builds the bundle from. Add any new input to the list.
   - *Now:* not met.
     - 51 of the 58 checks are blank (`grep -c` prints 51 on 2027-01-02): 19 from before 2026-12-12, the 10 added that day (milestone M1), the 12 of Parts 9 to 12 added on 2026-12-30 (`dabb8e7`: STO-8.1–3, RUBRIC.1–3, A11Y.1–4, CONTRAST.1–2), the 3 of Part 13 added on 2026-12-31 (`31f1a55`: FROZEN.1–3), the 4 of Part 14 added on 2027-01-01 (`f92d989`: FOCUS.1–2, HIST.1, SAVE.1) and the 3 of Part 15 added the same day (`87f378e`: CAP-13.1, DESK-12.1, DESK-9.1).
     - The 7 ticked passes (DESK-24.1–5 and 7, and DESK-R1.1, 2026-12-04 to 2026-12-08) do not count either. App code has changed since, including the redesign, so they must be repeated on the release bundle.
     - No check names DESK-25, the model names on the Dashboard and sidebar, the experimental-cloud notice or About's version yet; an agent writes them.
     - Left: the owner runs every check on the release bundle, or records a deferral for each; an agent then re-runs the two commands.
2. **Every known defect has a decision.**
   - First, collect every open defect into the HANDOVER.md "Known bugs" table, so that one table is the source of truth. That means:
     - its present rows;
     - the open items of PROJECT_AUDIT.md section 7 that are not recorded as fixed, such as STO-5;
     - STO-8;
     - the smaller defects named in milestone M3;
     - every failure or finding recorded in docs/ON_SCREEN_CHECKS.md and PROJECT_STATUS.md.
   - Each row has a severity (high, medium or low) and a decision:
     - fixed, with a regression test that fails on the parent commit;
     - deferred, with a reason;
     - not fixed, with a reason;
     - or, for an unconfirmed report, investigated and then closed or fixed.
   - No open defect may let capture start without consent, lose saved data or make it unreadable, or send data to a cloud provider without session consent or outside the per-source scope the user allowed.
   - *Checked by:* reading the table against those sources and the fix commits.
   - *Now:* partly met. Since 2026-12-27 the HANDOVER.md table holds every defect from these sources (108 rows on 2027-01-02: 38 open, 25 partly fixed, 12 unconfirmed, 33 fixed; 104 rows on 2026-12-31; 98 rows on 2026-12-27), each with a severity and a proposed decision. The owner has not confirmed the decisions, and no regression test has been checked against its parent commit by an audit; the session-log rows record, from the builders' runs, which new tests failed on the code without their fixes.
     - Since 2026-12-31: four rows were added (VAULT-ID and RED-EXP-PATTERNS, medium, both fixed in `cf988e7` and `b41a3be`; LIVE-HISTORY-AFTER-WITHDRAWAL, low, fixed in `f174355`; RED-MIRROR, low, open), and twenty rows are fixed (HANDOVER.md, "Current project status", lists them). The re-audit of 2027-01-02 brought five rows up to date that `f92d989` had fixed or settled without changing them (MOCK-FOCUS, SAVE-REFRESH-STATUS, CARD-LABEL, VER-11 and FENCE-CR).
     - Two fixed rows bore on this criterion's conditions: LIVE-HISTORY-AFTER-WITHDRAWAL (captured turns sent as history after consent was withdrawn; mocked tests) and VAULT-ID (a tampered record id kept a deleted record readable, or dropped a record uncounted; real tests). DESK-19 (open) sends typed Live questions without the consent switch, with no captured data attached; the owner decides. OLLAMA-PORT stays open, with a design record awaiting 11 owner decisions (`c056dea`).
3. **It has run beyond the development Mac.**
   - The declared minimum macOS (`LSMinimumSystemVersion`, now 14.0), and at least one Mac other than the development Mac, each have a recorded pass of milestone M6's stranger's path, in a fresh standard account:
     - the image downloaded, so that macOS quarantines it, and its checksum verified;
     - that macOS version's Gatekeeper steps followed and written down exactly;
     - every page opened, and each permission prompt recorded word for word;
     - the "Ollama unavailable" message seen with no Ollama running;
     - and, with a model that fits that Mac's memory, a typed answer and a Mock review.
   - A launch in which only a window appears does not count. If macOS 14 is never run, the minimum is raised to the lowest version that passed.
   - *Checked by:* the run records in benchmarks/results/, compared with packaging/Info.plist.
   - *Now:* not met (release-candidate check of `34a1b4d`, 2026-12-27). Only the development Mac, now on macOS 27.4, where the candidate was built and launched from a locally built image that macOS never quarantined, so Gatekeeper was not exercised. benchmarks/results/ holds no stranger's path, no macOS 14 run and no second Mac (milestone M6).
4. **The stated requirements match what was tested.**
   - The release notes, README.md and site/ state the Mac memory and the model (with its digest) on which a typed answer and a Mock review were seen to work, and say plainly that smaller Macs and models are untested unless milestone M4 covers them.
   - Any CPU or swap figure the owner judges high is in the notes' Known issues, including the unexplained 30–40 % CPU seen once in full screen on another Space.
   - *Checked by:* comparing the three documents with the run records (M4's, once it has run).
   - *Now:* partly met. The development notes and the site name qwen3-coder:30b and heavy swapping on a 24 GB Mac. They state no memory requirement, and nothing is measured.
5. **The privacy controls are accessible.**
   - With the keyboard alone, and with VoiceOver, a person can reach and use every control that starts, stops or scopes capture, or that sends or erases data, and VoiceOver speaks each one's name and state. That means:
     - the capture consent checkbox, Start mic and Stop mic, Choose window or display, and the capture status;
     - cloud consent and each cloud-sharing switch;
     - "Delete saved data" and its confirmation.
   - Text and control contrast in those views is measured, not estimated, in Light, Dark and Increase Contrast, and recorded in benchmarks/results/. Any pair below WCAG 2.1 AA is fixed or listed in the notes.
   - *Checked by:* on-screen checks of those controls, and the recorded measurements.
   - *Now:* not met. Nothing has been checked on screen or measured.
     - Since 2026-12-30 (`dabb8e7`) docs/ON_SCREEN_CHECKS.md has the checks this criterion asks for: Part 11 (A11Y.1–4: the capture controls and capture status, the cloud consent and sharing switches, and the two delete buttons, declined only, with the keyboard and VoiceOver), STO-8.3 (confirming "Delete everything" that way, in a temporary account) and Part 12 (CONTRAST.1–2: a Digital Color Meter procedure for Light, Dark and Increase Contrast, with results going to `benchmarks/results/<date>-contrast.md`). Earlier checks cover the review card, the answer panel and the Mock studio, and since `f92d989` (2027-01-01) FOCUS.1–2 cover the text boxes' focus rings with the mouse and the keyboard. All are blank.
     - No contrast is measured. The secondary text's 3.9:1 in Light is still an estimate (POLISH-1 in HANDOVER.md).
     - Part 12 was written against `e275f92`, so its pairs leave out the experimental-cloud notice that `1192c49` put beside the cloud consent switch.
     - Left: an agent adds the notice to Part 12's pairs; the owner runs Parts 11 and 12 and STO-8.3, and decides the secondary text colour; an agent fixes, or lists in the notes, every pair below AA.

**Build and tests**

6. **A clean build and suite.**
   - The release commit, in a clean checkout, builds with 0 warnings, and its full suite has 0 failures.
   - The opt-in live tests (Ollama and containers) pass once on that commit, or on one with no change to the code they test.
   - `bash scripts/test-runner.sh` and `scripts/benchmark-inference.sh --check` pass.
   - *Checked by:* the logs, recorded in HANDOVER.md and PROJECT_STATUS.md.
   - *Now:* partly met. On `48308bd` (2026-12-30, benchmarks/results/2026-12-30-live-runs.md) every opt-in live test passed once: the live Ollama test with `qwen3-coder:30b`, and the verifier's core and full tiers, mount inventory and latency benchmark; `bash scripts/test-runner.sh`, `bash scripts/test-sbom.sh` and `scripts/benchmark-inference.sh --check` passed on the same code. The working-tree suite ran 874 tests, 19 skipped, 0 failures, 0 warnings, but the clean-checkout build and suite were last run on `34a1b4d` (859 tests). No release commit exists, so all of it must be repeated on the release commit or on one with no change to the code these tests cover.
     - Since then (to 2027-01-02): the working-tree suite on the tree committed as `998eb26` ran 1,819 tests, 35 skipped, 0 failures, 0 warnings in the log, and `scripts/benchmark-inference.sh --check` passed (PROJECT_STATUS.md, Tests). `scripts/test-runner.sh` and `scripts/test-sbom.sh` were not rerun; no Python file changed.
     - LiveOllamaTests and LiveModelHealthTests last passed on `52ee0b2`, the code of `31f1a55` (benchmarks/results/2027-01-01-live-runs.md). `b6b81a4` and `998eb26` then changed `Interview.swift` and `InferenceEngine.swift`, so they must run again. The new opt-in LiveInjectionTests ran 27 times on the local model (one aborted), the layout's runs on the code of `998eb26`; it reports counts and never fails on a model's reply.
     - The verifier's live tiers last passed on `fbbcc46` (2026-12-31). `f92d989` changed `Verification.swift` (VER-11, the SQL summary line only), so they must run again too.
     - On 2027-01-02 (benchmarks/results/2027-01-02-live-runs.md), on a clean clone of `70fa459`, whose code is that of `998eb26`: LiveOllamaTests and LiveModelHealthTests passed (3 tests), the connection check passed with the VM stopped and running, and the verifier's full tier, mount inventory and latency benchmark passed. The core tier failed once, in `testTrustedCLITransportHandlesEOFAndLimits`, which uses no container (VER-FLAKE), and passed on its one rerun.
     - A worktree at `5178fef` built from scratch with 0 warnings on 2027-01-01 (DESK-15), without its tests; it was not a clean checkout of a release commit.
     - On 2027-01-02 a clone of the public repository at `68e9063` built with 0 warnings, and its full suite ran 1,819 tests, 35 skipped, 0 failures, 0 warnings; `bash scripts/test-runner.sh`, `bash scripts/test-sbom.sh` and `scripts/benchmark-inference.sh --check` passed (benchmarks/results/2027-01-02-clean-checkout.md). It is not a tagged release commit, and the live tests were not run on it.
7. **Redaction is measured.**
   - Milestone M2's benchmark runs on the release commit and its regression gate passes.
   - The held-out results and the known gaps are published as measured, in benchmarks/results/ and docs/CAPTURE.md.
   - *Checked by:* the benchmark's output for that commit.
   - *Now:* partly met (release-candidate check, 2026-12-27). The benchmark and its default-run gate are committed (`5d54708`), and the gate passed in the full suite of a clean clone of the candidate `34a1b4d`, which is not yet a tagged release commit. No held-out result exists.
     - Since then the screen rules changed twice: `e956dcf` and `ad828cf` (2026-12-31) added rules for four gap categories, measured on the development split only, and `b41a3be` (2027-01-02) made them faster with the output unchanged on 2,926,846 generated strings and the gate's reports identical. The gate passed in the working-tree suite of `998eb26`.

**Privacy and safety**

8. **Consent is enforced in the model, and nothing is hidden.**
   - Capture refuses to start without consent and stops when consent is withdrawn, in the model and not only in the view, with tests (milestone M3).
   - ConcealmentPolicyTests passes, and the owner has reviewed the app for anything that hides it from capture, sharing or proctoring:
     - For the first release, which has no earlier tag, the review covers the whole app at the release commit. Later releases cover the changes since the previous release's tag.
     - The review includes a search for the names the test misses (docs/THREAT_MODEL.md, Gaps), such as SkyLight's `SLSSetWindowSharingState` and names built at run time.
   - *Checked by:* the tests; the owner's review, recorded in HANDOVER.md; and two mutation checks on M3's capture protocol, each reverted afterwards: removing its consent guard makes a test fail, and, separately, removing its stop on withdrawal makes a test fail.
   - *Now:* partly met (release-candidate check of `34a1b4d`, 2026-12-27).
     - Since M3 (`f59b127`, 2026-12-19), `Workspace` enforces consent through an injected `CaptureService`, and docs/THREAT_MODEL.md says so. CaptureConsentTests has 10 mocked tests and 2 source checks; the source checks and ConcealmentPolicyTests (2 of 2) passed in the candidate's suite.
     - HANDOVER.md records 11 of 13 guard mutants killed, one rejected by the compiler and one equivalent. Whether the two mutations named above were among them is unconfirmed.
     - Since `f174355` (2027-01-02) withdrawing consent also withholds every turn made from captured content from the history of later requests, local or cloud, for the rest of the session (LIVE-HISTORY-AFTER-WITHDRAWAL; 14 mocked tests and 1 pure check). DESK-19 is open: typed Live questions skip the consent switch, with no captured data attached, and the owner decides whether the switch should gate every Live-page request.
     - Not done: the owner's review for anything that hides the app, and the on-screen consent check.
9. **Cloud is verified or labelled.**
   - Either one live call to a real OpenAI-compatible provider is recorded, with session consent and the per-source scope working as documented, or cloud is labelled "experimental, tested with mocks only" in the app, the release notes and the website.
   - *Checked by:* the live record, or the three labels.
   - *Now:* partly met. No live call is recorded (CLOUD-LIVE), so this rests on the labels, which are drafts.
     - The app (`1192c49`, 2026-12-30): the Cloud provider card, and the cloud consent controls on the Hybrid and Cloud routes, say "Experimental: tested with mocks only, never with a real provider." The wording is provisional. ReleaseLabelTests checks it in an offscreen accessibility tree (mocked). Nobody has looked at it on screen, and no on-screen check names it.
     - The website: site/index.html calls cloud providers "experimental, tested with mocks only" (`5fa6d15`), marked by an HTML comment as a draft pending the owner's approval. It is not published: `gh-pages` is unchanged. README.md and PRIVACY.md carry the same marked draft.
     - The release notes: not labelled. docs/releases/v1.0.0-dev.1.md says only "tested with mocks only", and no notes exist for a later candidate.
     - Left: the owner approves the wording or supplies a test key for one recorded live call, and approves republishing the site; an agent puts the label in the release's notes; the owner looks at the app's label on screen.
10. **The privacy documents match the release.**
    - PRIVACY.md and docs/THREAT_MODEL.md describe the release's behaviour.
    - Every "Gaps" entry in docs/THREAT_MODEL.md is either in the release notes' Known issues, or has a recorded reason why it does not affect users. An item that criterion 8, 9 or 12 resolves may leave the notes once that criterion is met.
    - *Checked by:* a claim check of the two documents against the code, and a match of each Gaps entry to a Known-issues line or a recorded reason.
    - *Now:* partly met. The claim check is done; the Gaps match is not.
      - On 2026-12-30 (`5fa6d15`) docs/THREAT_MODEL.md (90 claims) and PRIVACY.md (41 claims) were checked sentence by sentence against the code at `e275f92` and the project's records. The one exception is the screen-text rules in `ScreenPrivacy.swift`, which agents do not read; claims about them were checked against their call sites, the tests, docs/CAPTURE.md and the benchmark results. Vague or out-of-date claims were rewritten, and "Delete everything" moved under Controls. PANEL.5, unfrozen OCR text, consent read when a request starts, vault metadata, CLOUD-LIVE and OCR-LEAK are now explicit gaps, and the lighter filter's coverage is stated exactly. Both documents are dated 2026-12-30 and state the exception. A Sonnet review spot-checked about 25 claims and found no defect. The claim log is in the git-ignored `.claude/worktrees/criteria/claims-log.md`, so it exists only on the development Mac.
      - Not done: the match of each Gaps entry to a Known-issues line or a recorded reason. No notes exist for a new candidate, and the `46d2a97` notes list only the vault key (STO-2), the Ollama connection and the masking gaps.
      - The check covers the code at `e275f92`. Code changed since, starting with `1192c49` and `35f8466`, and any change before the release commit must be checked again.
      - Since 2026-12-31: PRIVACY.md's Storage paragraph and the threat model's STO-6 line name the saved job description's record (`0519458`, which fixed DOCS-PRIVSEC), and the threat model's consent line covers turns withheld after a withdrawal (`f174355`). The threat model does not yet describe other controls added after its check: the INFE-6 evidence rule and prompt layout (`b6b81a4`, `998eb26`; docs/INFERENCE.md describes them), VAULT-ID's record-id checks (`cf988e7`) and STO-12's file modes (`87f378e`). Its claims were not found false; it is incomplete.
      - docs/design/OLLAMA-PORT.md (`c056dea`, a proposal) asks the owner to correct the threat model's OLLAMA-PORT gap to say "any user's process", to name the `OLLAMA_HOST=0.0.0.0` takeover and Hybrid without Ollama, and to decide whether "code running as the user is trusted" should be narrowed (its decisions 9 and 10). docs/design/VAULT-INTEGRITY.md lists the threat-model and PRIVACY.md lines to change if its format 2 is built.
      - Left: an agent writes the candidate's notes with the Gaps match and re-checks both documents on the release commit; the owner confirms each recorded reason.
11. **Security reports have a working channel.**
    - SECURITY.md matches the release:
      - it does not call the release a development build;
      - it says which versions get fixes;
      - it states plainly whether any response time is promised.
    - The private channel it names is one the owner has confirmed works, such as GitHub private vulnerability reporting turned on in the repository's settings.
    - *Checked by:* the owner's confirmation of the setting, recorded in HANDOVER.md, and a claim check of SECURITY.md.
    - *Now:* partly met (2027-01-02; a judgement by the rule used for criterion 10, awaiting the owner's approval in HANDOVER.md step 21; the cautious reading is not met). The claim check is done; the owner's confirmation of the channel is not.
      - On 2027-01-01 (`0519458`) SECURITY.md was checked sentence by sentence against the code at `7cdd6e3`, the withdrawal draft included: 35 claims, 25 true, 9 vague and rewritten, 1 unverifiable (whether GitHub private vulnerability reporting is enabled), none false. GitHub's settings and pages were not checked online. HANDOVER.md's Process 54 row records it.
      - SECURITY.md now says that no build has been tagged or published, so no version is supported and every build is a development build, and that no support period or response time is promised. It names **Security → Report a vulnerability** as the channel and says plainly that whether it is enabled has not been confirmed.
      - Left: the owner confirms or enables private vulnerability reporting, recorded in HANDOVER.md ("Owner-only next steps", step 21); for the release, an agent rewrites the development-build and supported-version sentences and claim-checks SECURITY.md again on the release commit.
12. **A full reset removes everything.**
    - Erasing removes everything the app stored, including the API keys and provider settings (STO-8, milestone M3), or the gap is stated in the notes.
    - *Checked by:* a test, and an on-screen check.
    - *Now:* partly met. The tests are done; the on-screen check is written but not run.
      - "Delete everything" (`c00c202`, STO-8) asks first, then resets the provider and inference settings, deletes every stored API key and erases the vault. DeleteEverythingTests has 11 mocked tests, which caught 12 of 13 mutants; the survivor was the real Keychain deletion.
      - Since 2026-12-30 (`35f8466`) that deletion has a real test. CredentialsKeychainTests (2 tests, opt-in with `NEXUS_KEYCHAIN_LIVE=1`) runs `Credentials.deleteAllAPIKeys(service:)`, the code the app's `deleteAllAPIKeys()` calls, against the login keychain under throwaway service names. It passed once, with no prompt, and caught 3 live mutants. Default runs skip it, and it has not been rerun since.
      - docs/ON_SCREEN_CHECKS.md Part 9 (STO-8.1–3, `dabb8e7`) is the on-screen check, to be run in a temporary account. All three checks are blank.
      - The name, the question's wording and the button styling are provisional.
      - Left: the owner approves the name, wording and styling, then runs STO-8.1–3 in a temporary account.
13. **Removing the app completely is documented.**
    - docs/INSTALLATION.md and the release notes tell the user to erase saved data first, then remove the app. They list what removing the app alone leaves behind, and how to remove each item:
      - the vault folder `~/Library/Application Support/dev.vineetbhatt.nexusai`;
      - the Keychain items under the service `dev.vineetbhatt.nexusai`;
      - the app's preferences;
      - the macOS microphone, speech and screen permissions;
      - and, if the verifier was used, `~/Library/Application Support/NEXUS AI Verifier`, the `nexus-verifier` images and the Colima `nexus` profile.
    - *Checked by:* following the steps in a temporary account, then confirming that none of the items remains.
    - *Now:* partly met. The steps are written but have not been followed, and the release notes don't have them yet.
      - docs/INSTALLATION.md, "Removing NEXUS AI completely" (`dabb8e7`, 2026-12-30), tells the user to erase first and then remove the app. It lists what removing the app alone leaves and how to remove each item: the vault folder and its journal files; the Keychain service `dev.vineetbhatt.nexusai` and its accounts; the preferences domain and its nine keys; the privacy permissions, with `tccutil`; the verifier folder, the images and the Colima `nexus` profile. It also says what stays with Ollama and in backups.
      - It was written from the code at `e275f92`, and a Sonnet review checked every path, key, service and label against the code. No command in it was run, and it has not been followed in a temporary account.
      - Left: the owner follows the steps in a temporary account and confirms that nothing remains, recorded in HANDOVER.md (ON_SCREEN_CHECKS.md Part 9 suggests the same account as STO-8.1–3); an agent puts the steps, or a pointer to them, in the release's notes.
14. **Upgrading keeps the user's data.**
    - The release opens data written by the previous build: the published `v1.0.0-dev.1`, or else the newest development bundle that was really installed.
    - In a temporary account, saved history, a saved profile and an API key created with that build stay readable after installing the release. Every Keychain or permission dialog the upgrade shows is recorded word for word in the notes.
    - **If the vault format changes**, the release records a format version (STO-5) and migrates. On the signed path, the key migration (STO-2) is tested the same way and never overwrites an existing key.
    - *Checked by:* a test that opens a vault fixture written by the previous build's code (labelled as a fixture test, not an end-to-end check), and an on-screen record of the upgrade.
    - *Now:* partly met. The fixture test exists; the on-screen record does not.
      - Nothing has been published, so the previous build is "the newest development bundle that was really installed".
      - Since 2026-12-30 (`35f8466`), VaultUpgradeTests (4 tests) opens Tests/NexusStorageTests/Fixtures/vault-46d2a97.sqlite. The fixture is a real database, written with a test-only key by the vault code of `46d2a97`. That is the commit of the `v1.0.0-dev.1` image, which was never published; since `dd1305f` (2026-12-30) the fixture's README and the test names call it the development build. The tests read every record unchanged, save and expire records after the upgrade, and refuse without replacing the key when the key is missing. 5 format mutants are caught only by these tests.
      - The test file's comment says the tests cover the database and its records, not the Keychain item, and since `dd1305f` it calls them a fixture test, not an end-to-end upgrade, as the criterion asks.
      - `Sources/NexusStorage/Vault.swift`, which holds the record types, did not change between `5ac7856` (2026-11-29) and `8418e17` (2026-12-30), so the fixture's format is also that of any bundle built in that time, such as the `236420a` bundle of the DESK-24 checks. It has changed in eight commits since `5ac7856`, among them the format version (`8418e17`), the job-description record (`ee70b60`), file modes (STO-12, `87f378e`) and record-id checks (VAULT-ID, `cf988e7`). VaultUpgradeTests still passed in the working-tree suite of `998eb26`, so the `46d2a97` fixture still opens with every record unchanged.
      - The key comes from memory, so the Keychain side of an upgrade is untested. No upgrade has been tried on screen. Since `8418e17` the vault has a format version (STO-5): new vaults are format 1, and a format-0 vault such as the fixture is upgraded in place. STO-3 (a Keychain prompt after a rebuild) and STO-6 are open.
      - docs/design/VAULT-INTEGRITY.md (`52575ad`, a proposal) recommends a format 2 with a table check, migrated from format 1, and proposes shipping it before the first public release (its decision 12). If it is built, the release changes the stored format, so this criterion's migration clause and a format-1 fixture test apply. Nothing is built.
      - Left: the owner confirms which bundle was last really installed, then installs it and the release in a temporary account and records that history, the profile and an API key stay readable, with every Keychain or permission dialog word for word; the owner decides the vault design record; an agent adds a migration test from the last installed format before any further change to the stored format.

**Distribution**

15. **The signing path is decided and works.**
    - **Signed:** a Developer ID–signed and notarised DMG whose `spctl` assessment passes, and which opens on a second Mac without an override.
    - **Not signed:** the owner records the decision to ship ad hoc, and a second person verifies the override steps on each macOS version the notes name.
    - *Checked by:* `spctl` and the second Mac's record.
    - *Now:* not decided. There is no Apple Developer ID (milestone M6).
16. **The build says what it is.**
    - In the release image, `CFBundleShortVersionString` equals the release tag without its "v", and `CFBundleVersion` is higher than that of every earlier published image.
    - The About page shows that version, and no longer says "Development version" or "Development build" (`Sources/NexusDesktop/SettingsPanel.swift`). A pre-release keeps both labels.
    - *Checked by:* `plutil -p` on the mounted image's Info.plist, an on-screen look at About, and a regression test for the label change.
    - *Now:* partly met. About reads the version from the bundle, but no release version has been chosen.
      - Since `1192c49` (2026-12-30), About shows `CFBundleShortVersionString` and `CFBundleVersion` from the app's own Info.plist (`BuildIdentity`). Any other Info.plist, as under `swift test` or `swift run`, shows "Unknown (not running from the app bundle)". So About shows what the image's Info.plist says. It keeps the "Development version" and "Development build" labels, as a pre-release must.
      - ReleaseLabelTests covers both (mocked, offscreen accessibility tree). Its 9 tests serve criteria 9 and 16, and they caught 7 of 7 mutants.
      - Every build still reports 1.0.0 (1). No release version or tag has been chosen, the labels are not dropped for a release, and nobody has looked at About on screen.
      - Left: the owner chooses the release version and tag; an agent sets packaging/Info.plist to match, drops the two labels for a release with a regression test, and checks the image with `plutil -p`; the owner looks at About on the release image.
17. **The image is the tagged commit, and its checksum holds after a download.**
    - The DMG is built in a clean checkout of the tagged commit: `SOURCE.txt` names it with no "uncommitted changes" note, and `hdiutil verify` passes.
    - The published SHA-256 matches a copy downloaded from the release.
    - *Checked by:* the build log, the mounted image, and `shasum -c` on the downloaded copy.
    - *Now:* partly met for the candidate `34a1b4d` (release-candidate check, 2026-12-27). A clean clone built `NEXUS-AI-1.0.0-arm64-development.dmg` (SHA-256 `497b0332…`); its `SOURCE.txt` names `34a1b4d` with no "uncommitted changes" note, and `hdiutil verify` passes. No tag exists and nothing is published, so the download check has not run; `shasum -c` on a local copy does not count. The `v1.0.0-dev.1` image (`46d2a97`, SHA-256 `2b240e3b…`) is no longer the candidate.
18. **Every public claim cites a record.**
    - The release notes, README.md and the website (site/) make no claim without a record.
    - A claim-check review, like those done for the website and the development notes, finds none unsupported.
    - *Checked by:* that review, recorded in HANDOVER.md.
    - *Now:* partly met. README.md and the site were rechecked on 2026-12-30; the release notes were not.
      - On 2026-12-30 (`5fa6d15`), README.md (14 claims) and site/index.html (43 claims) were claim-checked against the code at `e275f92` and the project's records. Partly supported and out-of-date claims were rewritten; for example, the site's 39 % and its records of 10 December are now 41 % and 27 December. The cloud label was added as a marked draft. HANDOVER.md's Process 14 row records the review, and its log is in the git-ignored `.claude/worktrees/criteria/claims-log.md`.
      - Still open:
        - The site's changes are a draft pending the owner's approval and are not published: `gh-pages` is unchanged.
        - README.md says the engine's live test "last passed on 2026-12-03 code". That has been out of date since the test passed again on `48308bd` on 2026-12-30.
        - The release notes were not touched. docs/releases/v1.0.0-dev.1.md still names `46d2a97` and a 353-test suite, and no notes exist for a later candidate. Earlier reviews: the website (160 checks, 2026-12-10) and those notes (77 checks, `d2210f8`).
      - Left: an agent brings README.md and the site up to date with the 2026-12-30 runs, writes the candidate's notes, and claim-checks all three on the release commit, recorded in HANDOVER.md; the owner approves the site draft and its publishing.
19. **The licence obligations are met, and control claims match what exists.**
    - LICENSE, NOTICE and THIRD_PARTY_LICENSES.md are current, and the app bundle carries them. The complete corresponding source is the release's tag (AGPL-3.0-only).
    - If an SBOM is published, or docs/THREAT_MODEL.md lists the SBOM scripts as a control, then:
      - it is generated from the release image's binary;
      - its app version is read from the image, not hard-coded;
      - each library's version is the "current version" that `otool -L` prints, with no trailing ", weak";
      - otherwise, no SBOM is published and the threat model stops listing it as a control.
    - *Checked by:* the mounted image, the tag resolving to the image's commit, and `scripts/app-sbom.py` compared with `otool -L`.
    - *Now:* partly met.
      - The licence files: the release-candidate check found LICENSE, NOTICE, COPYRIGHT, THIRD_PARTY_LICENSES.md, PRIVACY.md and SOURCE.txt in the `34a1b4d` bundle; whether each is current was not re-checked. No tag exists, so the corresponding source is not yet the release's tag (criterion 17).
      - The SBOM: since `5bda22c` (2026-12-30), `scripts/app-sbom.py` reads the version and build from the app's Info.plist, refusing a missing, malformed or foreign one. It keeps only each library's current version, without ", weak" or other annotations.
        - `bash scripts/test-sbom.sh` runs 22 tests with a fake otool and the candidate's recorded `otool -L` output (mocked). They passed on the working tree of 2026-12-30 (benchmarks/results/2026-12-30-live-runs.md).
        - Run once on the `34a1b4d` binary, the script's library list matched `otool -L`. HANDOVER.md's Process 12 row records this; no output was committed.
        - No build runs the script, and no SBOM exists for any image. docs/THREAT_MODEL.md still lists the SBOM scripts as a control and now states the fix. `scripts/verification-sbom.py` was checked for the same two defects and has neither; it was not run.
      - Left: the owner decides whether a release ships an SBOM. If it does, an agent generates the SBOM from the release image's binary and compares it with `otool -L`. If it does not, the threat model stops listing the scripts as a control. The tag is the owner's (criterion 17).
20. **A withdrawal plan exists before anything is published.**
    - A short section of SECURITY.md says how a published build is withdrawn. The owner decides, as GOVERNANCE.md says. The steps are:
      - mark the GitHub release as withdrawn, and remove or replace its assets;
      - change the website's download card, on `main` and on `gh-pages`;
      - publish a notice, as a security advisory or an issue, that names the affected builds, the harm and what users should do;
      - record the withdrawal in HANDOVER.md.
    - *Checked by:* reading the section, and a dry run of the website step on a branch that is not published.
    - *Now:* partly met. A draft exists; it is not approved and has not been dry-run.
      - SECURITY.md has a section "Withdrawing a release" (`dabb8e7`, 2026-12-30), marked as a draft pending the owner's approval. It names the owner as the one who decides (GOVERNANCE.md) and says when a build is withdrawn. Its steps cover the criterion's four:
        - edit the release (a "Withdrawn:" title, the notice, pre-release status) and delete its assets;
        - revert or change the download card on `main`, then publish `gh-pages` again by a fast-forward subtree push;
        - publish an advisory or an issue that names the builds, the harm and what users should do;
        - record each step in HANDOVER.md.
      - It keeps the tag, because the AGPL source is owed to people who already have the build. It never replaces an asset under the same tag: a fixed build gets a new tag. HANDOVER.md records this as a departure from the criterion's "remove or replace its assets" that needs the owner's decision. Changing a criterion needs the owner's approval.
      - None of its commands has been run, and the website step has not been dry-run.
      - Left: the owner approves the section and decides on the departure; an agent then dry-runs the website step on an unpublished local branch, pushing nothing, and records it.
21. **The branding review is done.** The owner's review of the name and the mark is recorded, with counsel as docs/BRANDING.md asks.
    - *Checked by:* the record.
    - *Now:* not done.
22. **The owner approves.**
    - The owner explicitly approves publishing, signs in to the GitHub CLI themself, and the release is a GitHub release at the tagged commit.
    - *Checked by:* the owner's words, quoted in HANDOVER.md.
    - *Now:*
      - The owner approved publishing `v1.0.0-dev.1` as a pre-release, between 2026-12-10 and 2026-12-12. HANDOVER.md does not record the exact day.
      - The GitHub CLI sign-in failed, and on 2026-12-12 the owner deferred publishing. Nothing is tagged or published.
