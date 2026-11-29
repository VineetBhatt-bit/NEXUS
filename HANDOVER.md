# NEXUS AI — Handover

Copyright (c) 2026 Vineet Bhatt.

This is the agent-independent continuity file. Any coding agent (Claude Code, Codex or another) reads this first and updates it before ending a session.

| | |
|---|---|
| Last updated | 2026-11-30, by Claude Code |
| Current phase | Phase 2 in progress: the `Workspace` split is complete; next: navigation state, permissions onboarding and the End-session confirmation |
| Overall completion | ≈ 36 % (see [PROJECT_STATUS.md](PROJECT_STATUS.md)) |

## Current project status

- **All targets compile.**
- **`scripts/build-app.sh` builds an ad-hoc-signed `dist/NEXUS AI.app`.** It launches and shows its main window.
- **Real local inference works through the engine.** An opt-in integration test streams an answer from `qwen3-coder:30b` via `InferenceEngine` (Phase 1.3).
- **The storage and answering flows are unit-tested** through injected fakes (Phase 2). These tests are mocked, not end-to-end.
- **Not yet exercised in the running app:** individual pages, and the permission-gated features (microphone, speech, screen).
- **Isolated code execution** has never run end to end, because no runner image has been built.
- **Cloud providers** have never been called; the cloud path is mock-tested only.
- **Licence:** AGPL-3.0-only, adopted by the owner on 2026-11-30. **Repository:** public, https://github.com/VineetBhatt-bit/NEXUS (remote `origin`).

Full findings: [PROJECT_AUDIT.md](PROJECT_AUDIT.md). That file is a snapshot of the Codex baseline and is not updated.

## Last completed task

Phase 2, part 4: inference settings moved out of `Workspace` into `Sources/NexusDesktop/ProviderSettings.swift`. This completes the `Workspace` split.

**What changed:**
- **`ProviderSettings`** holds `config` (`InferenceConfiguration`), `models`, `modelStatus` and `loadingModels`. It provides `refreshModels()`, `saveProvider(key:changeKey:)` with the unchanged HTTPS endpoint checks, and `endSession()`, which withdraws cloud consent and context and returns to local inference.
  - The API key goes through an injected `APIKeyStore`; `KeychainAPIKeyStore` wraps `Credentials.saveAPIKey`.
  - Settings live in the injected `UserDefaults`.
- **The preferred local model** is now remembered by the model as soon as it changes. Before, the Models page's picker wrote `UserDefaults.standard` itself. That `.onChange` is removed, which is one of only two view edits. Loading the settings writes nothing back.
- **The About card's licence sentence** now says the build is licensed AGPL-3.0-only. It still said the licence was only "proposed" and distribution awaited approval. That is the other view edit.
- **`Workspace`** forwards `config`, `models`, `modelStatus`, `loadingModels`, `refreshModels` and `saveProvider`, relays the model's change notifications, and calls `provider.endSession()` from `end()`. It no longer keeps a `UserDefaults` of its own.
- **Tests:** `ProviderSettingsTests` (11 tests, mocked). `FakeEngine` supplies the inventory and `FakeKeyStore` stands in for the Keychain. They cover:
  - settings loaded with consent off, and nothing written back at launch
  - only the chosen local model remembered at once; the endpoint and model only by Save provider; the route, consent and context scope never
  - ten kinds of rejected endpoint, including a key pasted as the URL's user name, none of which store a key
  - trimming
  - the key changed only when asked, and an empty key removing it
  - a Keychain failure saving nothing
  - the inventory status strings, including a failed refresh clearing old models
  - one refresh at a time, and startup reading the inventory
  - ending the session keeping the provider but withdrawing consent
  - change notifications arriving before each change

  The test doubles use `@testable import NexusIntelligence` for `LocalModel`'s internal initialiser.

**Verification:**
- **Full suite:** 117 tests, 115 passed, 2 skipped (opt-in live tests), 0 failed. The desktop tests passed 3 of 3 repeated runs.
- **Mutation check:** 17 mutations of the settings model and its wiring, all caught:
  - each endpoint check removed
  - no trimming
  - the key changed unasked
  - settings saved despite a Keychain failure
  - consent or the cloud route kept after the session
  - the local model not remembered, or rewritten on every change
  - a second refresh allowed
  - old models kept after a failure
  - a missing relay
  - two added after the review: a user-name endpoint accepted, and the cloud route written to preferences
- **Independent review:** no behaviour change.
  - Consent is withdrawn at the end of the session and never stored.
  - The key is saved only for an accepted endpoint and only when asked.
  - Local-model persistence matches the removed `.onChange`, and the bindings and status strings are unchanged.
  - Its tests passed 100 of 100 runs and a ThreadSanitizer run.
  - It found three gaps, all closed: no user-name-only endpoint case, no relaunch check for the route and context scope, and an over-long About-card line.
- **App relaunch** with `script/build_and_run.sh`, before and after the review fixes:
  - The process stayed up, with only an Ollama loopback connection and no crash reports.
  - The app's preferences held no provider keys afterwards.
  - The 1800×1130 window was again reported off the current screen.
  - Pages were not clicked through.

## Publishing (2026-11-30)

- **Licence.** The owner adopted **AGPL-3.0-only**. `LICENSE` keeps the AGPL-3.0 text. `NOTICE` and `COPYRIGHT` now state it, and no longer call this a private copy or point to files that do not exist.
- **Repository.** The owner asked for the history to be pushed to the public repository https://github.com/VineetBhatt-bit/NEXUS.
  - First push: `main` at `a40e1f7`, with the licence and publishing fixes in `57abc0d`.
  - That repository already had one commit holding an MIT `LICENSE`. It was merged into `main` without a force-push, and the conflict was resolved to AGPL as the owner chose.
  - Commits keep the owner's configured gmail identity, which the owner accepted would become public.
- **Pre-publication audit** of every commit, by an independent agent with each finding verified:
  - Nothing was found in the history that must not be public: no secrets, no signing material, no `.env`, no databases, nothing over 1 MB, and no personal data besides the owner's name and commit email.
  - Fixed in a forward commit, with no history rewrite needed:
    - the private-copy `NOTICE`
    - Codex-era doc claims the code does not meet (seccomp profile, the one-second speech gate, the capture indicator, a missing release report)
    - realistic-looking Dehradun phone, fax and account numbers in the redaction tests
    - a fake Slack webhook URL that was not split by concatenation
    - missing `.gitignore` patterns
    - stale "not pushed" notes
- **README.md** added, stating the real status and the project's principles.

## Earlier in this session

- **Phase 2, part 3** (`73aade1`).
  - The Mock studio's practice round moved into `MockInterview`. The question table moved verbatim, and the review still captures the question and reply at ask time.
  - Covered by 6 mocked tests and 12 mutations.
- **Phase 2, part 2** (`3932c32`).
  - The Coding page's isolated test run moved into `CodingSession`, with `CodeRunner` injected.
  - Covered by 8 mocked tests and 10 mutations. The review found no behaviour change, and cancellation still reaches the container run.
  - The test target uses `@testable import NexusVerification` for `VerificationReport`'s internal initialiser.
- **Phase 2, part 1** (`b3c0ddf`).
  - Storage (`SavedData`, with `VaultService` and `SessionStore` injected) and answering (`AnswerSession`, with `AnswerEngine` injected) were split out of `Workspace`, which became a facade.
  - DESK-4 was fixed.
  - Erase races were fixed: erase now waits for opens, and every other path checks for an erase that happened meanwhile. Erase during a save was a regression from the split; the others were pre-existing.
  - Covered by 38 mocked tests, two review rounds and 25 mutations.
  - Its caveat, `SettingsPanel` writing `localModel` to `UserDefaults.standard` directly, was resolved in part 4.
  - About 4,950 empty `nexus-tests-*.plist` files left in `~/Library/Preferences` by earlier test runs can be deleted at the owner's discretion: `find ~/Library/Preferences -maxdepth 1 -name 'nexus-tests-*.plist' -delete`.
- **CAP-2, CAP-17 and CAP-18, screen-text over-redaction** (`ffc8f0b`, `Sources/NexusCapture/ScreenPrivacy.swift`).
  - The rule that hid any 10–19 digit run is replaced by specific shapes: cards (network prefix, length, Luhn), several phone formats, Aadhaar (Verhoeff), IBAN (mod-97), and labelled bank account and UAN numbers.
  - Email needs a real domain; Bearer values must look generated; `Input:`, `Output:` and `Example` lines keep test data.
  - After two adversarial rounds, ordinary lines altered fell from 158/252, 294/448 and 3000/3000 (Codex) to 0, 12 and 55. Leak lines caught: 134 of 207. The 55 are rows of four 4-digit numbers that form valid cards, about 3%.
  - Probe corpora (`scratchpad/probe/`) are not committed, because they contain realistic fake secrets. Remaining gaps are in `docs/CAPTURE.md`.
- **DESK-6, context scoped per page** (`3f419a4`). `RequestBuilder` attaches screen text, image and profile only to Live requests. History is per page. Deleting an answer removes it from later prompts. This completed Phase 1.4.
- **STO-4, erase** (`5ac7856`). The key is destroyed first, then the files are deleted, never folders. The vault is excluded from Time Machine. Older backups still hold the database and the key (STO-2).
- **STO-1 and DESK-8, lost vault key and unreadable records** (`382bc02`).
  - A new key is created only when the store definitely has no records; otherwise `vaultKeyMissing`.
  - Unreadable records are skipped and counted.
  - The app warns, offers Check again, and loads history and profile independently.
- **CAP-1, screen-text redaction** (`6d031c5`). Moved into `Sources/NexusCapture/ScreenPrivacy.swift`, with token formats, in-place value redaction and an assignment classifier. Covered by `RedactionTests`.

  On 459 adversarial probe lines:

  | Probe set | Codex's original | Final code |
  |---|---|---|
  | Leak lines redacted | 43 / 207 | 133 / 207 |
  | Ordinary lines altered | 158 / 252 | 68 / 252 |

  All 68 remaining alterations come from CAP-2, CAP-17 and CAP-18.
- **Phase 1.3, live inference** (`c20ba1d`). `LiveOllamaTests` streams a real answer from `qwen3-coder:30b`. It is opt-in with `NEXUS_LIVE_OLLAMA=1` and passed 3 of 3 runs.

  These are single observations, not benchmarks:

  | Run | First text | Total |
  |---|---|---|
  | Cold | 21.99 s | 25.81 s |
  | Warm, under memory pressure | 5.39 s | 7.09 s |
  | Identical prompt repeated (likely prompt-cache reuse) | 0.12 s | 2.03 s |

  Ollama loaded the model with a 4,096-token context, confirming INT-2. The cold load pushed swap from 2.7 GB to 11.6 GB.

## Latest successful build

2026-11-29, Swift 6.4.2 with the Xcode 27.2 SDK.

- `./scripts/swift.sh build` compiles all targets, with 1 pre-existing warning: `LibraryPanel.swift:30` (DESK-15). The Phase 2 split removed the `Workspace` weak/strong `self` warning.
- `script/build_and_run.sh` (debug bundle) built and launched the app after the Phase 2 split.
- `./scripts/build-app.sh release` (last run in Phase 1.2) produces `dist/NEXUS AI.app`: arm64, ad-hoc signed with the hardened runtime, 4 usage strings embedded. It passes `codesign --verify --strict`.

## Latest verified tests

2026-11-29, full suite via `./scripts/swift.sh test`:

- **Default run:** 117 XCTest cases, 115 passed, 2 skipped (`testLiveContainerCases` and `testStreamsARealLocalAnswer`, both opt-in), 0 failed.
- **Live Ollama test** with `NEXUS_LIVE_OLLAMA=1`: 3 of 3 runs passed (Phase 1.3).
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
| (this commit) | Move inference settings into ProviderSettings with an injected key store (Phase 2) |
| `73aade1` | Move the Mock studio's practice round into MockInterview (Phase 2) |
| `a40e1f7` | Merge GitHub's initial commit; keep the AGPL-3.0 LICENSE (first push) |
| `57abc0d` | Adopt AGPL-3.0-only and prepare the repository for publishing |
| `3932c32` | Move the Coding page's test run into CodingSession with an injected runner (Phase 2) |
| `b3c0ddf` | Split Workspace into storage and answering models with injected dependencies (Phase 2, DESK-4) |
| `ffc8f0b` | Stop screen-text redaction from damaging code and problem data (CAP-2, CAP-17, CAP-18) |
| `3f419a4` | Scope attached context and history to their page (DESK-6, INT-18, DESK-20) |
| `5ac7856` | Erase destroys the vault key and deletes its files (STO-4) |
| `382bc02` | Refuse to replace a lost vault key; skip unreadable records (STO-1, DESK-8) |
| `6d031c5` | Rewrite screen-text redaction with a regression corpus (CAP-1) |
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

1. Phase 2, continued: navigation state (DESK-5, DESK-21), permissions onboarding (CAP-13) and the End-session confirmation (DESK-10).
2. The owner clicks through every page and triggers the microphone and screen permission prompts once by hand, and the results are recorded.
3. Phase 5 work on INT-2: set `num_ctx` deliberately, now that a 4,096-token default has been observed.

## Known bugs (most important)

| ID | Summary |
|---|---|
| STO-2 | The vault key is in the file-based login keychain, which Time Machine backs up. Older backups therefore still hold both the database and its key. Needs the data-protection keychain and a signed build. |
| INT-2 | No context-window management. Ollama runs with a 4,096-token context (observed). |
| VER-5 | An empty test case passes vacuously. |
| DESK-22 (new) | Saving a profile replaces an existing unreadable profile without asking. The old row is recoverable only with its old key. |
| CAP-3 | Steady background noise keeps the speech gate open, so utterances end only at the 40 s cap. |
| INT-4 | Hybrid fallback silently drops images. |

Fixed:
- DESK-1 and DESK-2 (build) in Phase 1.1.
- DESK-3/CAP-9 (no bundle) in Phase 1.2, although a live permission prompt has not been observed yet.
- CAP-1 (redaction) in Phase 1.4. The known remaining redaction leaks are listed in DEVELOPMENT_ROADMAP.md, Phase 4.
- STO-1 and DESK-8 (lost key, unreadable records) in Phase 1.4.
- STO-4 (erase) in Phase 1.4, for this Mac. See STO-2 for backups.
- DESK-6, INT-18 and DESK-20 (context and history scoped to their page) in Phase 1.4.
- CAP-2, CAP-17 and CAP-18 (over-redaction of numbers, `@` and Bearer prose) after Phase 1.4. Known gaps are in docs/CAPTURE.md.
- DESK-4 (`busy` stuck after an early return in the save path) in Phase 2, with a regression test.

## Outstanding dependencies and blockers

- **Apple Developer ID** (owner, paid). Needed for Developer ID signing and notarisation. Ad-hoc signing works without it.
- **Verifier runner image.** Not built. `scripts/verification-build.sh core` needs network access to Debian mirrors.
- **Cloud provider keys** (owner). None configured; only needed for live cloud tests.
- **GitHub remote.** `origin` is https://github.com/VineetBhatt-bit/NEXUS (public). Push only when the owner asks. Never force-push.

## Exact next steps (Phase 2, rest)

1. **DESK-10: confirm before "End session".** Ending a session clears answers, code, mock reviews and cloud consent at once. Add a confirmation dialog, and a test that `end()` runs only after confirming. This is a small, user-visible change, so check it by hand in the app.
2. **DESK-5 and DESK-21: keep view-local state that must survive navigation** in the models (see PROJECT_AUDIT.md for which `@State` values are lost). The split models are where it belongs now.
3. **CAP-13: a permissions onboarding view** showing Microphone, Speech Recognition and Screen Recording state, with links to System Settings. It needs a real permission check, so verify it from the app bundle, not from `swift run`.
4. **Keep the rest of the UI unchanged.** Run the full suite, rebuild with `script/build_and_run.sh`, and smoke-launch. Push only if the owner asks.

## Session log

| Date | Agent | Summary |
|---|---|---|
| 2026-11-29 | OpenAI Codex | Built the initial tree in parallel sub-sessions (about 10 minutes). Stopped before compiling the app or packaging. |
| 2026-11-29 | Claude Code | Audit. Commits `0a26599` (baseline), `c0a5e81` (.gitignore), `f7d2138` (Phase 0 documents), `4bd7e5c` (build fix), `6da4fe6` (app bundle), `c20ba1d` (live Ollama test, 3/3 passes), `6d031c5` (CAP-1 redaction rewrite, adversarially probed), `382bc02` (STO-1/DESK-8 lost-key refusal), `5ac7856` (STO-4 erase), `3f419a4` (DESK-6, Phase 1.4 complete), `ffc8f0b` (CAP-2/17/18: redaction no longer damages code; two adversarial rounds, about 3,800 probe lines), and the Phase 2 `Workspace` split (storage and answering models, 38 mocked tests, DESK-4 and erase races fixed, two review rounds, 25 mutations). |
| 2026-11-30 | Claude Code | `b3c0ddf` (Phase 2 part 1: storage and answering models; DESK-4 and erase races fixed), the Phase 2 part 2 coding model (`CodingSession`, 8 mocked tests, 10 mutations). |
| 2026-11-30 | Claude Code | AGPL-3.0-only adopted by the owner; pre-publication audit and fixes; README; GitHub's initial commit merged; first push to the public repository `VineetBhatt-bit/NEXUS`. |
| 2026-11-30 | Claude Code | Phase 2 part 3: mock interview model (`MockInterview`, 6 mocked tests, 10 mutations). Not pushed. |
| 2026-11-30 | Claude Code | Phase 2 part 4: provider settings model (`ProviderSettings`, 11 mocked tests, 17 mutations); the `Workspace` split is complete. Not pushed. |
