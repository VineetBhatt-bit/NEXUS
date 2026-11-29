# NEXUS AI — Handover

Copyright (c) 2026 Vineet Bhatt.

This is the agent-independent continuity file. Any coding agent (Claude Code, Codex or another) reads this first and updates it before ending a session.

| | |
|---|---|
| Last updated | 2026-11-29, by Claude Code |
| Current phase | Phase 1.4 in progress: CAP-1, STO-1/DESK-8 and STO-4 fixed; DESK-6 next |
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

Phase 1.4, third item: STO-4, "Delete saved data" is now a real erase on this Mac.

**Before:** erase only ran `DELETE`, so the key survived, and copies of the database elsewhere stayed readable with it.

**What changed in `NexusStorage`:**
- **`Vault.erase(at:keys:)`.** It destroys the key first (`VaultKeySource.deleteKey()`, backed by `Credentials.deleteEncryptionKey()`), then deletes the database and its journal files.
  - If the key cannot be destroyed, nothing is deleted.
  - If the files cannot be deleted afterwards, it throws `StorageError.eraseIncomplete`; what remains can no longer be decrypted on this Mac.
- **`removeStore`.** It now deletes only regular files and symlinks, with `lstat` and `unlink`. It refuses folders: in review, a symlink to a folder made the old version recursively delete that folder.
- **`prepareDirectory(at:)`.** It excludes the vault folder from Time Machine, on a best-effort basis.
- **`clear()`.** Documented as "not an erase".

**What changed in the app** (`Workspace`, `SettingsPanel`):
- **Erase never needs to read the store**, so it works for corrupt, locked or unreadable stores.
- **The stale-warning guard was restored with explicit error handling.** It deletes nothing if the key is back, or if its state cannot be checked.
- **An erase invalidates any open in progress** (`storageGeneration` plus an `erasing` flag), so no connection to the deleted files is reinstalled.
- **An incomplete erase** clears the screen and records a persisted `eraseIncomplete` flag, so the app never tells the user to restore a key it destroyed on purpose.
- **The texts now disclose the backup exclusion** and are honest about older backups.
- **Cancelled runs** can no longer overwrite the message.

**Known limit, written into the app's texts and the code comments:** the key lives in the file-based login keychain, which Time Machine also backs up. Backups and snapshots made before the erase still contain both the database and the key. Anyone with such a backup and the login password of that time could read them. Fixing this needs the data-protection keychain (STO-2), which needs a signed build.

**Verification:**
- **Tests:** `VaultTests` has 16 tests. They show:
  - a pre-erase copy of the database becomes unreadable with the app's key
  - a failed key deletion keeps everything
  - a read-only folder still destroys the key and reports `eraseIncomplete`
  - files are excluded from backup
  - a symlink to a folder deletes nothing
- **Independent review.** Two reviewers ran extra tests. Their findings are fixed:
  - the false backup claim
  - recursive deletion of a folder through a symlink
  - the weakened stale-key guard
  - an open-during-erase race (20 of 20 runs)
  - an unwritable folder blocking the erase
  - misleading text after an incomplete erase
  - undisclosed backup exclusion
- **Not unit-tested:** the `Workspace` race and guard logic, which is checked by code reading and compilation only (Phase 2 dependency injection).

## Earlier in this session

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
  - `Workspace.swift:301` (the weak/strong `self` capture in the generation task)
- `./scripts/build-app.sh release` produces `dist/NEXUS AI.app`: arm64, ad-hoc signed with the hardened runtime, 4 usage strings embedded. It passes `codesign --verify --strict`.

## Latest verified tests

2026-11-29, full suite via `./scripts/swift.sh test`:

- **Default run:** 45 XCTest cases, 43 passed, 2 skipped (`testLiveContainerCases` and `testStreamsARealLocalAnswer`, both opt-in), 0 failed.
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
| (this commit) | Erase destroys the vault key and deletes its files (STO-4) |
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

1. Phase 1.4: fix the remaining priority privacy and data-loss defects, each with regression tests: DESK-6 (medium). CAP-1, STO-1/DESK-8 and STO-4 are done.
2. Click through every page, and trigger the microphone and screen permission prompts once by hand, recording the results.
3. Phase 5 work on INT-2: set `num_ctx` deliberately, now that a 4,096-token default has been observed.

## Known bugs (most important)

| ID | Summary |
|---|---|
| CAP-2 | The digit-run redaction rule erases ordinary numbers in coding problems: `MOD = 1000000007`, sample inputs, timestamps, floats. |
| CAP-17 (new) | The email redaction rule spans line breaks and matches Python `@` matrix multiplication, decorators and `git@host:` remotes. |
| CAP-18 (new) | The Bearer redaction rule matches prose ("Bearer tokens are…") and spans line breaks. |
| STO-2 | The vault key is in the file-based login keychain, which Time Machine backs up. Older backups therefore still hold both the database and its key. Needs the data-protection keychain and a signed build. |
| DESK-6 | Context toggles leak OCR and profile text into Coding and Mock requests. |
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

## Outstanding dependencies and blockers

- **Licence decision** (owner). AGPL-3.0 text sits in `LICENSE` as a proposal only.
- **Apple Developer ID** (owner, paid). Needed for Developer ID signing and notarisation. Ad-hoc signing works without it.
- **Verifier runner image.** Not built. `scripts/verification-build.sh core` needs network access to Debian mirrors.
- **Cloud provider keys** (owner). None configured; only needed for live cloud tests.
- **GitHub remote.** Not configured. Do not add one or push without owner approval.

## Exact next steps (Phase 1.4, one defect per commit)

1. ~~CAP-1: secret redaction.~~ Done (see "Last completed task").
2. ~~STO-1 and DESK-8: silent re-keying.~~ Done (see "Last completed task").
3. ~~STO-4: erase.~~ Done (see "Last completed task").
4. **DESK-6: context toggles** (`Workspace.swift`, `ask()`: `useOCR`, `useProfile`, `current.suffix(6)`).
   - Scope the OCR, profile and history context toggles to the page that shows them, so Coding and Mock requests do not silently include Live context.
   - Extract the request-building logic into a pure function, so it can be unit-tested without the app.
5. **After each fix:** run `./scripts/swift.sh test`, update this file and PROJECT_STATUS.md, and commit.

## Session log

| Date | Agent | Summary |
|---|---|---|
| 2026-11-29 | OpenAI Codex | Built the initial tree in parallel sub-sessions (about 10 minutes). Stopped before compiling the app or packaging. |
| 2026-11-29 | Claude Code | Audit. Commits `0a26599` (baseline), `c0a5e81` (.gitignore), `f7d2138` (Phase 0 documents), `4bd7e5c` (build fix), `6da4fe6` (app bundle), `c20ba1d` (live Ollama test, 3/3 passes), `6d031c5` (CAP-1 redaction rewrite, adversarially probed), `382bc02` (STO-1/DESK-8 lost-key refusal), and STO-4 (erase destroys the key, reviewed with extra tests). |
