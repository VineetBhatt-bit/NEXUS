# NEXUS AI — Handover

Copyright (c) 2026 Vineet Bhatt.

This is the agent-independent continuity file. Any coding agent (Claude Code, Codex or another) reads this first and updates it before ending a session.

| | |
|---|---|
| Last updated | 2026-11-29, by Claude Code |
| Current phase | Phase 1.4 complete; screen-text over-redaction fixed (CAP-2, CAP-17, CAP-18); next: Workspace split (Phase 2) |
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

Screen-text over-redaction: CAP-2 (numbers), CAP-17 (email) and CAP-18 (Bearer), in `Sources/NexusCapture/ScreenPrivacy.swift`.

**What changed:**
- **Numbers.** The old rule hid any 10–19 digit run. It is replaced by specific shapes:
  - payment cards, checked against network prefixes and lengths plus Luhn
  - phones: `+` or `00` international, national `0…`, North American with valid area and exchange codes, Indian mobile, and labelled phones including field names and Chinese and German labels
  - Aadhaar (Verhoeff), IBAN (mod-97), and labelled bank account and UAN numbers
  - WhatsApp links and numeric UPI IDs
- **Email.** It now requires a real domain ending in one case. That rules out `q @ k.T`, `x@self.weight`, Ruby `@user.save` and Vue `@click.prevent`. It never crosses lines, skips ssh, `scheme://` and `[user@host]` forms and `git@…`, and hides the password in `email:password` lines.
- **Bearer.** Only values that look generated (16+ characters, or 12+ hex characters) are hidden. CamelCase type names and placeholders are not. A `"Bearer " + token` concatenation counts as code, and `{token}` slots are references, except in configuration values.
- **Example lines.** Lines starting with `Input:`, `Output:` or `Example` keep phone numbers and emails.

**Verification:**
- `RedactionTests` has 9 tests.
- **First adversarial round.** Two reviewers probed the first narrowing with 3,778 lines. It removed most damage, but it introduced leaks:
  - cards next to a CVV
  - numbers at the end of a sentence
  - `phoneNumber` field names
  - national formats
  - Aadhaar, IBAN and account numbers
  - email followed by `:`

  It also left some damage: dates after "contact", and `"Bearer " + token`. All of these are fixed.
- **Final result on all reviewer corpora:**

  | Corpus | Codex | Final |
  |---|---|---|
  | Ordinary lines altered | 158 / 252, 294 / 448, 3000 / 3000 | 0, 12, 55 |
  | Leak lines changed | 43 / 207, 244 / 294 | 134, 229 |

  The 12 remaining are mostly intended redactions: fixture emails, a Basic credential, real phones. The 55 are rows of four 4-digit numbers that happen to form valid cards, about 3%.
- **Probe corpora** (`scratchpad/probe/`) are not committed. They contain realistic fake secrets that could trip secret scanning.
- **Remaining known gaps** are listed in `docs/CAPTURE.md`.

## Earlier in this session

- **DESK-6, context scoped per page** (`3f419a4`). `RequestBuilder` attaches screen text, image and profile only to Live requests. History is per page. Deleting an answer removes it from later prompts. This completed Phase 1.4.
- **STO-4, erase** (`5ac7856`). The key is destroyed first, then the files are deleted, never folders. The vault is excluded from Time Machine. Older backups still hold the database and the key (STO-2).
- **STO-1 and DESK-8, lost vault key and unreadable records** (`382bc02`).
  - A new key is created only when the store definitely has no records; otherwise `vaultKeyMissing`.
  - Unreadable records are skipped and counted.
  - The app warns, offers Check again, and loads history and profile independently.
## Earlier in this session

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

- `./scripts/swift.sh build` compiles all targets, with 2 pre-existing warnings:
  - `LibraryPanel.swift:30` (DESK-15)
  - `Workspace.swift:326` (the weak/strong `self` capture in the generation task)
- `./scripts/build-app.sh release` produces `dist/NEXUS AI.app`: arm64, ad-hoc signed with the hardened runtime, 4 usage strings embedded. It passes `codesign --verify --strict`.

## Latest verified tests

2026-11-29, full suite via `./scripts/swift.sh test`:

- **Default run:** 54 XCTest cases, 52 passed, 2 skipped (`testLiveContainerCases` and `testStreamsARealLocalAnswer`, both opt-in), 0 failed.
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
| (this commit) | Stop screen-text redaction from damaging code and problem data (CAP-2, CAP-17, CAP-18) |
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

1. Phase 2: split `Workspace` into focused models with injected dependencies. This lets the untested storage and context flows from Phase 1.4 get unit tests.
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

## Outstanding dependencies and blockers

- **Licence decision** (owner). AGPL-3.0 text sits in `LICENSE` as a proposal only.
- **Apple Developer ID** (owner, paid). Needed for Developer ID signing and notarisation. Ad-hoc signing works without it.
- **Verifier runner image.** Not built. `scripts/verification-build.sh core` needs network access to Debian mirrors.
- **Cloud provider keys** (owner). None configured; only needed for live cloud tests.
- **GitHub remote.** Not configured. Do not add one or push without owner approval.

## Exact next steps (Phase 2: split `Workspace`)

1. **Split the view model.** `Sources/NexusDesktop/Workspace.swift` (about 450 lines, about 40 published properties) becomes focused models: session/answer, capture bindings, coding/verification, mock interview, provider settings, and storage (vault, history, profile, erase).
2. **Inject dependencies through small protocols,** so each model can be unit-tested without the app, the real Keychain or Ollama:
   - the inference engine
   - `VaultKeySource` and the vault URL
   - the capture controller
3. **Write unit tests for the flows from Phase 1.4** that are verified only by reading so far:
   - the shared first open, and the open-during-erase generation check (STO-1/STO-4)
   - the stale-key erase guard
   - "Answer shown but not saved" not counting as a failure
   - deleting an answer removing its turn from `conversation` (DESK-6)
   - DESK-4: the `busy` flag stuck after an early return in the save path
4. **Keep the UI's behaviour unchanged.** Rebuild with `./scripts/build-app.sh` and smoke-launch.

## Session log

| Date | Agent | Summary |
|---|---|---|
| 2026-11-29 | OpenAI Codex | Built the initial tree in parallel sub-sessions (about 10 minutes). Stopped before compiling the app or packaging. |
| 2026-11-29 | Claude Code | Audit. Commits `0a26599` (baseline), `c0a5e81` (.gitignore), `f7d2138` (Phase 0 documents), `4bd7e5c` (build fix), `6da4fe6` (app bundle), `c20ba1d` (live Ollama test, 3/3 passes), `6d031c5` (CAP-1 redaction rewrite, adversarially probed), `382bc02` (STO-1/DESK-8 lost-key refusal), `5ac7856` (STO-4 erase), `3f419a4` (DESK-6, Phase 1.4 complete), and CAP-2/17/18 (redaction no longer damages code; two adversarial rounds, about 3,800 probe lines). |
