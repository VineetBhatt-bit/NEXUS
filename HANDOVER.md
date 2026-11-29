# NEXUS AI — Handover

Copyright (c) 2026 Vineet Bhatt.

This is the agent-independent continuity file. Any coding agent (Claude Code, Codex or another) reads this first and updates it before ending a session.

| | |
|---|---|
| Last updated | 2026-11-29, by Claude Code |
| Current phase | Phase 2 in progress: storage and answering split out of `Workspace`; next: the remaining splits |
| Overall completion | ≈ 36 % (see [PROJECT_STATUS.md](PROJECT_STATUS.md)) |

## Current project status

- **All targets compile.**
- **`scripts/build-app.sh` builds an ad-hoc-signed `dist/NEXUS AI.app`.** It launches and shows its main window.
- **Real local inference works through the engine.** An opt-in integration test streams an answer from `qwen3-coder:30b` via `InferenceEngine` (Phase 1.3).
- **The storage and answering flows are unit-tested** through injected fakes (Phase 2). These tests are mocked, not end-to-end.
- **Not yet exercised in the running app:** individual pages, and the permission-gated features (microphone, speech, screen).
- **Isolated code execution** has never run end to end, because no runner image has been built.
- **Cloud providers** have never been called; the cloud path is mock-tested only.
- **Licence:** none adopted. **Publishing:** none.

Full findings: [PROJECT_AUDIT.md](PROJECT_AUDIT.md). That file is a snapshot of the Codex baseline and is not updated.

## Last completed task

Phase 2, part 1: split `Workspace` (`Sources/NexusDesktop/Workspace.swift`, previously about 480 lines) without changing the views.

**What changed:**
- **`SavedData.swift` (new).** The vault, history, profile, consent and retention settings, and erase.
  - Files and the Keychain are reached only through an injected `VaultService` (`DefaultVaultService` in the app).
  - Store operations go through a `SessionStore` protocol, which `Vault` conforms to.
  - `erase(keyWasMissing:)` returns `.erased` or `.keptBecauseKeyFound`.
- **`AnswerSession.swift` (new).** Asking, streaming, cancelling, this session's turns per page, and saving finished answers. Inference goes through an injected `AnswerEngine`, which `InferenceEngine` conforms to.
- **`Workspace.swift`.** Now a facade. It creates both models, forwards their properties under the old names, relays their `objectWillChange`, and routes their status messages to `message`. Capture, coding, mock and provider state stay here for now. Reformatted to one statement per line.
- **DESK-4 fixed.** `busy` is cleared by the task that owns the run, so an early return in the save path can no longer leave the app busy.
- **Erase racing other vault work** (found by review, fixed).
  - Every erase changes a generation value. `reload`, `saveProfile`, `saveAnswer` and `delete` show nothing from the old store afterwards: no history, no profile, no confirmation and no error.
  - Before this, an erase during a save could put the deleted history back on the History page until the next reload. That case was a regression from the split.
  - The reload, profile-save and delete cases existed before the split.
  - Erase also waits for every open under way, including one that starts while it checks the Keychain. Before this, such an open could create a new key and an empty vault after the erase, or bring back the key-missing warning (pre-existing).
- **Settings no longer written at launch.** `SavedData.init` sets its stored values directly, so the `didSet` observers do not write them back to UserDefaults.
- **`Tests/NexusDesktopTests` (new target, 38 tests, all mocked).**
  - `TestDoubles.swift`:
    - an in-memory key
    - a vault service on a temporary file, with injectable failures and gates on `open()` and on the Keychain check
    - `StoreGate`, which holds a store operation before it runs or after it finishes
    - `FakeEngine`, and `HeldEngine`, which holds each answer until released
    - a shared `WorkspaceTestCase` base class
  - Every gate gives up after 5 s and fails the test in tearDown, so no test can hang the run. Test settings live in the test's temporary folder, not in `~/Library/Preferences`.
  - **`WorkspaceFlowTests` (26 tests):**
    - the shared first open
    - erase racing an open, a Keychain check, a save, a reload (history and profile), a profile save and a delete
    - the stale-key erase guard in all three cases: the key is back, its state cannot be checked, or it is back but the vault will not open
    - erase of unreadable history; an incomplete erase remembered across launches, and then retried
    - init writing nothing to UserDefaults; retention expiry; the loaded profile reaching Live requests
    - "Answer shown but not saved" not counted as a failure, DESK-4, and an answer cancelled while the vault opens not being saved
    - a deleted answer: removed from the vault, history and session; the cache cleared; not sent again, with a positive control (DESK-6)
    - Live-only context and the profile switch off
    - inference errors
  - **`WorkspaceFacadeTests` (12 tests):**
    - change notifications from both models arriving once, synchronously and before each change (the SwiftUI contract), including a streamed token
    - the authorization message, and the end-session and cancel messages
    - ending a session withdrawing cloud consent, cloud context and the Live switches, and forgetting earlier turns
    - a cancelled run that finishes late not ending the new run
    - all erase outcomes
    - mock reviews keeping the question and reply from when they were asked, and none for a failed answer
    - the models being released

**Verification:**
- **Full suite:** 92 tests, 90 passed, 2 skipped (opt-in live tests), 0 failed. The desktop tests passed 3 of 3 repeated runs.
- **Mutation check** on a scratch copy. 25 mutations each removed one fix, wiring point or reset; 23 were caught by exactly the matching tests.
  - One survivor was a check that could not change any outcome. It was removed.
  - The other exposed a weak test. The test now uses an empty vault and catches it.
  - Removing the shared first open now fails its test instead of hanging the run.
- **App relaunch after the final changes:**
  - `script/build_and_run.sh` built and launched `dist/NEXUS AI.app`, and the process stayed up.
  - The main window was reported on screen at 1800×1130, probably a restored size. A first check limited to on-screen windows, run 24 s after launch, found none; listing all windows found it.
  - The only connection was to Ollama on loopback, and there were no crash reports.
  - Pages were not clicked through.
- **Independent review, first round:** confirmed no behaviour change in any public flow, no retain cycle and correct change notifications. It found the erase-during-save regression (medium), a test that could hang, init writing defaults, and missing facade tests. All are fixed above.
- **Independent review, second round:** two reviewers (behaviour, test quality), each finding checked by a separate verifier. No production bug in the new code. 12 confirmed test gaps (for example, the relay test passed without the answer relay, and the deleted-answer test had no positive control) and 2 pre-existing erase races. All are fixed above.

**Caveats:**
- These are unit tests with fakes, not end-to-end checks of the running app.
- `SettingsPanel` still writes `localModel` to `UserDefaults.standard` directly, because the views were left unchanged.
- **Leftover test preference files.** Earlier runs in this session (mine and the reviewers') left about 4,950 empty `nexus-tests-*.plist` files in `~/Library/Preferences`. New runs no longer add any. Deleting them is the owner's call:

  ```bash
  find ~/Library/Preferences -maxdepth 1 -name 'nexus-tests-*.plist' -delete
  ```

## Earlier in this session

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

- **Default run:** 92 XCTest cases, 90 passed, 2 skipped (`testLiveContainerCases` and `testStreamsARealLocalAnswer`, both opt-in), 0 failed.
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
| (this commit) | Split Workspace into storage and answering models with injected dependencies (Phase 2, DESK-4) |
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

1. Phase 2, continued: split the coding and verification, mock interview and provider settings state out of `Workspace`.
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

- **Licence decision** (owner). AGPL-3.0 text sits in `LICENSE` as a proposal only.
- **Apple Developer ID** (owner, paid). Needed for Developer ID signing and notarisation. Ad-hoc signing works without it.
- **Verifier runner image.** Not built. `scripts/verification-build.sh core` needs network access to Debian mirrors.
- **Cloud provider keys** (owner). None configured; only needed for live cloud tests.
- **GitHub remote.** Not configured. Do not add one or push without owner approval.

## Exact next steps (Phase 2, continued)

1. **Coding and verification model.** Move `language`, `draftCode`, `caseRows`, `report`, `checking`, `checkTask`, `verify` and `cancelCheck` out of `Workspace` into a model with the verifier injected, and test cancel and the result states with a fake runner.
2. **Mock interview model.** Move `mockTopic`, `mockIndex`, `candidate`, `mockReviews` and `mockQuestion`, and the recording of reviews (today an `onAnswer` closure in `Workspace.ask`) into a model, and test that a review is recorded only for a completed mock answer.
3. **Provider settings model.** Move `config`, `models`, `modelStatus`, `loadingModels`, `saveProvider` and `refreshModels` into a model with injected `UserDefaults`. Route `SettingsPanel`'s direct `UserDefaults.standard` write for `localModel` through it.
4. **Then the rest of Phase 2:** keep view-local state across navigation (DESK-5, DESK-21), the permissions onboarding view (CAP-13), and a confirmation before "End session" (DESK-10).
5. **Keep the UI's behaviour unchanged.** Run the full suite, rebuild with `script/build_and_run.sh`, and smoke-launch.

## Session log

| Date | Agent | Summary |
|---|---|---|
| 2026-11-29 | OpenAI Codex | Built the initial tree in parallel sub-sessions (about 10 minutes). Stopped before compiling the app or packaging. |
| 2026-11-29 | Claude Code | Audit. Commits `0a26599` (baseline), `c0a5e81` (.gitignore), `f7d2138` (Phase 0 documents), `4bd7e5c` (build fix), `6da4fe6` (app bundle), `c20ba1d` (live Ollama test, 3/3 passes), `6d031c5` (CAP-1 redaction rewrite, adversarially probed), `382bc02` (STO-1/DESK-8 lost-key refusal), `5ac7856` (STO-4 erase), `3f419a4` (DESK-6, Phase 1.4 complete), `ffc8f0b` (CAP-2/17/18: redaction no longer damages code; two adversarial rounds, about 3,800 probe lines), and the Phase 2 `Workspace` split (storage and answering models, 38 mocked tests, DESK-4 and erase races fixed, two review rounds, 25 mutations). |
