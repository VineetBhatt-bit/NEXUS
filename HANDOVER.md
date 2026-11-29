# NEXUS AI — Handover

Copyright (c) 2026 Vineet Bhatt.

This is the agent-independent continuity file. Any coding agent (Claude Code, Codex or another) reads this first and updates it before ending a session.

| | |
|---|---|
| Last updated | 2026-11-29, by Claude Code |
| Current phase | Phase 1.4 complete (CAP-1, STO-1/DESK-8, STO-4, DESK-6); next: over-redaction (CAP-2/17/18) or the Workspace split (Phase 2) |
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

Phase 1.4, fourth item: DESK-6, context scoped to its page. INT-18 and DESK-20 are fixed with it. **Phase 1.4 is now complete.**

**Before:**
- The Live page's switches ("Attach this OCR text", "Attach reviewed image", "Include confirmed profile") were global. Coding and Mock requests silently carried screen text, an image and the user's profile, possibly to a cloud model.
- Conversation history mixed turns from every page.

**What changed:**
- **New `Sources/NexusIntelligence/RequestBuilder.swift`:** `RequestOrigin`, `LiveAttachments`, `ConversationTurn`, and `RequestBuilder.request(...)`. This is a pure function and now the only place an `InterviewRequest` is built.
  - Attachments go only to Live requests.
  - History is filtered to the same page; up to 6 turns are passed and the prompt keeps 4.
  - Whitespace-only screen text is dropped (DESK-20).
- **`Workspace.ask()`** uses the builder. `Page.requestOrigin` maps the three question-sending pages. Completed turns are kept in `conversation`, tagged with their page and the saved entry's id. Deleting a saved answer also removes its turn, and ending a session clears them all.

**Verification:**
- **Tests:** `RequestBuilderTests`, 6 pure tests. They check both the built request and the actual prompt JSON.
- **Independent review** traced every request path. It found no remaining leak between pages. It checked the cloud per-source filter and the response cache with extra tests: a Live answer is not served for a Coding question. It found one regression I had introduced, a deleted answer still being sent as an earlier turn, which is now fixed.
- **Not unit-tested:** that `Workspace` wiring (the deletion path), which is checked by code reading and compilation only.

## Earlier in this session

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

- **Default run:** 51 XCTest cases, 49 passed, 2 skipped (`testLiveContainerCases` and `testStreamsARealLocalAnswer`, both opt-in), 0 failed.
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
| (this commit) | Scope attached context and history to their page (DESK-6, INT-18, DESK-20) |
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

1. Fix over-redaction of ordinary code in screen text: CAP-2 (digit runs erase `MOD = 1000000007`, sample inputs, timestamps), CAP-17 (the email rule matches `q @ k` and `git@host:`), and CAP-18 (the Bearer rule matches prose). These damage exactly the coding problems the app is for.
2. Phase 2: split `Workspace` into focused models with injected dependencies. This lets the untested storage and context flows from Phase 1.4 get unit tests.
3. The owner clicks through every page and triggers the microphone and screen permission prompts once by hand, and the results are recorded.
4. Phase 5 work on INT-2: set `num_ctx` deliberately, now that a 4,096-token default has been observed.

## Known bugs (most important)

| ID | Summary |
|---|---|
| CAP-2 | The digit-run redaction rule erases ordinary numbers in coding problems: `MOD = 1000000007`, sample inputs, timestamps, floats. |
| CAP-17 (new) | The email redaction rule spans line breaks and matches Python `@` matrix multiplication, decorators and `git@host:` remotes. |
| CAP-18 (new) | The Bearer redaction rule matches prose ("Bearer tokens are…") and spans line breaks. |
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

## Outstanding dependencies and blockers

- **Licence decision** (owner). AGPL-3.0 text sits in `LICENSE` as a proposal only.
- **Apple Developer ID** (owner, paid). Needed for Developer ID signing and notarisation. Ad-hoc signing works without it.
- **Verifier runner image.** Not built. `scripts/verification-build.sh core` needs network access to Debian mirrors.
- **Cloud provider keys** (owner). None configured; only needed for live cloud tests.
- **GitHub remote.** Not configured. Do not add one or push without owner approval.

## Exact next steps (over-redaction: CAP-2, CAP-17, CAP-18)

1. **Rebuild the probe tool.** The adversarial probe corpus from Phase 1.4 (CAP-1) lives in the session scratchpad, which is not committed. Rebuild a probe from `Sources/NexusCapture/ScreenPrivacy.swift` with a small driver that prints the redacted form of each input line. First add the damaging examples to `RedactionTests` as "must stay unchanged" lines:
   - `MOD = 1000000007`
   - `1 <= n <= 1000000000`
   - `10 20 30 40 50`
   - `x = 3.14159265358979`
   - `2024-11-29 14:03:22,123 ERROR ...`
   - `attn = q @ k.transpose(-2, -1)`
   - `@app.route("/users")` on the line after `return x`
   - `git clone git@github.com:org/repo.git`
   - `Bearer tokens are sent in the Authorization header.`
2. **CAP-2.** Redact only phone-shaped or card-shaped digit runs (Luhn check for 13–19 digits, or a `+` or phone or card label nearby). The match must start and end on a digit, and must not touch a decimal point.
3. **CAP-17.** The email rule may allow `[ \t]?` around `@`, but not `\s*`, which crosses lines. It must require a word boundary after the top-level domain, not followed by `(` or `_`. Do not match `name@host:` remotes.
4. **CAP-18.** Use `[ \t]+` after `Bearer`, and require the credential to look generated: at least 16 characters with a digit, or base64/JWT-like.
5. **Keep every existing `RedactionTests` case passing,** then run an independent adversarial probe again before committing.

## Session log

| Date | Agent | Summary |
|---|---|---|
| 2026-11-29 | OpenAI Codex | Built the initial tree in parallel sub-sessions (about 10 minutes). Stopped before compiling the app or packaging. |
| 2026-11-29 | Claude Code | Audit. Commits `0a26599` (baseline), `c0a5e81` (.gitignore), `f7d2138` (Phase 0 documents), `4bd7e5c` (build fix), `6da4fe6` (app bundle), `c20ba1d` (live Ollama test, 3/3 passes), `6d031c5` (CAP-1 redaction rewrite, adversarially probed), `382bc02` (STO-1/DESK-8 lost-key refusal), `5ac7856` (STO-4 erase), and DESK-6 (context scoped per page). Phase 1.4 complete. |
