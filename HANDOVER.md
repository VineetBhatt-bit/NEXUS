# NEXUS AI — Handover

Copyright (c) 2026 Vineet Bhatt.

This is the agent-independent continuity file. Any coding agent (Claude Code, Codex or another) reads this first and updates it before ending a session.

| | |
|---|---|
| Last updated | 2026-12-30 ("Current project status", re-audited at `3fddd9c`, whose code is that of `01caf87`; its owner-only next steps; the known-bugs rows CAP-5, CAP-8, S8-5 and INT-14; and the session log, to Process 35; this re-audit, which would be Process 36, has no session-log row yet, and adding one needs a go-ahead). "Current phase" is still that of 2026-12-27. The "Last completed task" section below is still that of 2026-12-10 to 2026-12-12; the session log has everything since. |
| Current phase | Next milestones M1–M6 (DEVELOPMENT_ROADMAP.md): M2's harness and protocol version 2 done, its held-out run waits for the writer; M3 built in code (consent in the model, smaller defects, STO-8), on-screen re-checks pending; M4 protocol and answers drafted, nothing measured; M5 built with mocked tests, not evaluated live; M6 release-candidate check recorded, nothing published. See "Owner-only next steps" below. |
| Overall completion | ≈ 44 % (see [PROJECT_STATUS.md](PROJECT_STATUS.md)) |

## Current project status

State on 2026-12-30, at `3fddd9c`; its code is that of `01caf87`, and the later commits only add contributions-log rows. Overall weighted completion **≈ 44 %**. The table sums to 44.40, up from 43.48 at `8c3aff9` earlier the same day: M3 37 → 38 %, M4 50 → 52 %, M5 36 → 38 %, M6 40 → 41 %, M8 53 → 54 % and M10 45 → 47 % ([PROJECT_STATUS.md](PROJECT_STATUS.md)). After its live run, the model health check's loadable path earns full credit; its "not responding" path (mocked) and its button (never used) stay at half, and its feature status is 🟡, not ✅. The other rises are for logic with real tests, at half credit where the wiring or a setting is only mocked or never ran.

- **All targets compile with 0 warnings** (last shown in a clean clone). A clean clone of `34a1b4d` built from scratch with 0 warnings, and its full suite ran 859 tests, 17 skipped (all opt-in), 0 failures (release-candidate check, 2026-12-27, [record](docs/releases/release-candidate-check-2026-12-27.md)). On 2026-12-30 the working tree of `01caf87` ran 1,338 tests: 29 skipped (all opt-in), 0 failures, 0 warnings, as Process 35 and the commit message record. No saved log of that run was found in `.claude/worktrees/`, and the saved log of the run of 1,320 on the tree of `af1c5a0` (git-ignored `.claude/worktrees/features2/full-port.log`) starts after an incremental build, so neither shows the compile itself. Neither was a clean checkout.
- **`scripts/build-app.sh` builds an ad-hoc-signed `dist/NEXUS AI.app`.** It launches and shows its main window. The development DMG built from `34a1b4d` passes `hdiutil verify`, and its app launched from the mounted image and quit cleanly. Only the process was watched, and the image was never quarantined, so Gatekeeper was not exercised. No bundle built from the code of 2026-12-30 is recorded; the main `dist/` bundle dates from 2026-12-10.
- **Real local inference works through the engine.** The opt-in integration test streams an answer from `qwen3-coder:30b` via `InferenceEngine`. It last passed on `af1c5a0` on 2026-12-30, after `6405a81` moved the local request into `OllamaChatProvider`: one answer, 17.5 s including loading the model, with memory and swap not sampled ([record](benchmarks/results/2026-12-30-live-runs.md), second section). `01caf87` changed no NexusIntelligence source, so the pass covers the engine at HEAD. The live-run record first gave that run as 18:40 to 18:50 IST; its logs are stamped 18:01 to 18:02 IST, and the record was corrected in the same commit as this re-audit. The 20-trial benchmark last ran on 2026-12-03 ([record](benchmarks/results/2026-12-03-live-runs.md)).
- **The view models are tested through injected fakes:** storage and answering (Phase 2), capture consent in the model (`f59b127`), M3's smaller defects (`25da6b1`), "Delete everything" (STO-8, `c00c202`), rubric scoring (M5, `c47ddfa`), the experimental-cloud notice and About's version read from the bundle (ReleaseLabelTests, `1192c49`), and, since 2026-12-30, the STAR helper, session reports, "Check model", the menu bar commands, the pause controls, the capture-rate and cloud-budget settings, and the Ollama port and "Earlier turns" settings. These tests are mocked, not end-to-end.
- **Storage has real tests.** VaultUpgradeTests (`35f8466`) opens a vault fixture written by the vault code of `46d2a97`, the unpublished `v1.0.0-dev.1` image's commit, with every record unchanged. Since `8418e17` the vault has a format version (STO-5): VaultFormatTests (12, real: temporary files and an in-memory key) show a format-0 vault upgraded in place unchanged, and a newer or write-protected vault refused and left unchanged. The opt-in CredentialsKeychainTests deleted API keys in the real login keychain under throwaway service names and passed once, with no prompt.
- **Seven features added on 2026-12-30** (`8418e17`–`7b3b30f`, reviewed, with the review fixes in `418894a`): the vault format version; the STAR helper on the Mock page; session reports saved as Markdown; a provider protocol with cloud retries and a cloud prompt budget; "Check model" and memory-aware local model choice; a menu bar item and configurable shortcuts; and a screen-analysis rate with pause and resume for capture. Their pure logic has real tests. Everything that goes through the view models, the network or capture hardware is mocked. None was used in the running app, no cloud provider was called, and docs/CAPTURE.md's interactive checks 7 and 8 are blank. Both LiveModelHealthTests passed later, on `af1c5a0`: the full check loaded `qwen3-coder:30b` and reported it loadable (30.5B, Q4_K_M) in 9.2 s, so the check has one verified run (one model, the default port); the "Check model" button has never been used. The memory rule says `qwen3-coder:30b` fits this Mac with about 0.77 GB to spare, while CLAUDE.md records heavy swapping when it loads, so the rule is unvalidated.
- **Six more changes on 2026-12-30** (`2ac0671`–`8cd1b8f`, reviewed, with 19 of 34 review findings applied in `01caf87`): hot-path growth guards in the default run and opt-in timings (M10; only debug-build timings were printed, and none is recorded); `SpokenQuestionDetector` for Hindi, Hinglish and imperative questions (CAP-8); `ScreenTextClassifier` for errors, stack traces and languages on screen; `FrameChange` and `OCRPacing`, which read the screen only when it changes and back off for small changes (CAP-5); a nine-language `CodeTokenizer` for syntax highlighting; `RouteClassifier` and an "Earlier turns" setting; and a loopback-only Ollama port setting, which does not fix OLLAMA-PORT. Their logic has real tests; the settings through the view models are mocked. Not yet tested: the `ScreenChannel` wiring of the pacing (it needs a live stream), any Apple Speech transcript through the detector, the routing weights against a labelled set, a non-default port with a real Ollama, and every change on screen. The review found the classifier cubic and the detector quadratic on hostile input; both are linear since `01caf87`, with hostile-input tests.
- **Not yet exercised in the running app:** individual pages, the permission-gated features (microphone, speech, screen), and every feature added on 2026-12-30. No on-screen check has run since 2026-12-08. 41 of the 48 checks in docs/ON_SCREEN_CHECKS.md are blank, including the 12 of Parts 9 to 12 added on 2026-12-30.
- **Drafts waiting for the owner:**
  - the M4 protocol and 18 test answers (`ffb8b98`; nothing run or measured);
  - docs/RUBRIC.md (M5; never run on a model);
  - the wording of "Delete everything" and of the Mock page's rubric card;
  - the cloud label in the app (provisional) and in README.md, PRIVACY.md and site/index.html, where HTML comments mark it as a draft;
  - the site changes of `5fa6d15`, which are not published (`gh-pages` is unchanged);
  - SECURITY.md's "Withdrawing a release" (`dabb8e7`; not dry-run);
  - the provisional wording and values of the 2026-12-30 features, both batches (step 17 below).
- **Written, not yet followed:** docs/INSTALLATION.md, "Removing NEXUS AI completely" (`dabb8e7`). It was written from the code and checked against it, but never run in a temporary account.
- **Release readiness: not releasable.** On 2026-12-30 the roadmap's "Now" lines put the 22 release criteria at 0 met, 15 partly met and 7 not met (1, 3, 5, 11, 15, 21, 22). The release-candidate check of `34a1b4d` had found 0 met, 8 partly met and 14 not met. Criteria 9, 10, 13, 14, 16, 18 and 20 moved to partly met, and each waits on the owner. This was not a new release-candidate check. The later features change no count: the vault format version serves criterion 14's STO-5 clause, but 14 stays partly met without an on-screen upgrade record. The second batch and the second live run change no count either: criterion 6 stays partly met, because no clean checkout or release commit was built. The development pre-release floor is unchanged and not met. Nothing is published, tagged or signed.
- **Known bugs:** 98 rows, recounted at `3fddd9c` after this re-audit: 52 open (12 high), 26 partly fixed, 19 unconfirmed and 1 fixed (S8-5, which can move to the Fixed list). The count at `8c3aff9` (56 open, 23 partly fixed) was made before STO-5 and INT-8 moved to partly fixed in the same commit, `a81389d`. This re-audit updated CAP-5 and CAP-8 (fixed in code by `f16d78b` and `85f0006`, still partly fixed), S8-5 (docs/CAPTURE.md corrected in `85f0006`) and INT-14 (open → partly fixed: the port is a setting since `8cd1b8f`, the host stays 127.0.0.1). OLLAMA-PORT stays open. Every severity and decision is proposed, not yet confirmed by the owner ("Known bugs (most important)" below). DOCS-PRIVSEC is out of date and needs an agent: it still reads "unconfirmed", though PRIVACY.md was claim-checked in `5fa6d15`.
- **Isolated code execution works end to end.** On `48308bd`, on 2026-12-30, the live verifier passed its core and full tiers in the dedicated `nexus` VM: all nine languages, the generated edge cases, the share check ("host shares: none") and the latency benchmark (n = 25, P50 1032 ms) ([record](benchmarks/results/2026-12-30-live-runs.md)). It had first passed on 2026-12-03. The verifier's code is unchanged since `48308bd`. The runner images were built by Codex on 2026-11-30 and have not been rebuilt.
- **Cloud providers** have never been called; the cloud path, with retries and a prompt budget since `6405a81`, is mock-tested only, and the app labels it experimental (`1192c49`, provisional wording).
- **Licence:** AGPL-3.0-only, adopted by the owner on 2026-11-30. **Repository:** public, https://github.com/VineetBhatt-bit/NEXUS (remote `origin`).

### Owner-only next steps

1. **The held-out writer:** create the writer's separate standard account and the exchange folder, and record the isolation probe (benchmarks/redaction/HELDOUT_WRITER.md, step 4; the writer's folder was staged on 2026-12-18); later, give or withhold the go-ahead for the held-out run (release criterion 7).
2. **On-screen checks** (docs/ON_SCREEN_CHECKS.md) on a bundle built from the current commit. First M1's sittings (41 of the 48 checks are blank). Then the M3 re-checks: consent in the model, DESK-25, the close dialog, the review card's VoiceOver value, the model names and "Delete everything". Then the M5 re-checks: the MOCK checks with the rubric card. Since 2026-12-30, A11Y.1 includes the consent re-check (unticking stops the microphone), and Parts 9 and 10 cover "Delete everything" and the rubric card (step 15). No check names DESK-25, the model names, the experimental-cloud notice or About's version yet; an agent writes those first.
3. **The close dialog:** decide whether its confirm button keeps the standard style (provisional since `25da6b1`) or gets the destructive style back, which needs its test changed.
4. **Wording:** approve or change "Delete everything" (STO-8: the name, the question and the button styling) and the Mock page's rubric card (the button, the card title, the "Estimate" label and the status line).
5. **M4:** approve or change benchmarks/feedback/PROTOCOL.md (its 15 decisions) and the 18 answer files, then pick and pull one or two smaller models.
6. **M5:** approve or rewrite docs/RUBRIC.md, decide whether numbers are ever shown, and set the acceptance targets from the M4 baseline before the live evaluation.
7. **Known bugs:** confirm or change the proposed severities and decisions in "Known bugs (most important)", and retire one of the two CRIT-2 items (release criterion 2).
8. **Signing:** decide signed (Developer ID and notarisation, done by the owner only) or ad hoc (release criterion 15).
9. **A second system:** a second Apple Silicon Mac, or approval of a macOS 14 virtual machine and its download, for the stranger's path (release criterion 3).
10. **Branding:** the review of the name and the mark with counsel (docs/BRANDING.md, release criterion 21).
11. **A tag and publishing:** choose the commit and name the tag, approve it in words quoted here, and sign in to the GitHub CLI (release criteria 17 and 22). The tag also sets the release version that packaging/Info.plist and About must show (criterion 16).
12. **The cloud label:** approve or change the wording "Experimental: tested with mocks only, never with a real provider." in the app (`1192c49`, provisional), and the draft label marked by HTML comments in README.md, PRIVACY.md and site/index.html (`5fa6d15`). Then the markers can go, and you can approve republishing the site; `gh-pages` is unchanged. Alternatively, supply a test key for one recorded live cloud call (release criteria 9 and 18).
13. **The withdrawal plan:** approve or change SECURITY.md, "Withdrawing a release" (`dabb8e7`, a draft). Decide on its departure from criterion 20: it keeps the tag, for the AGPL source, and deletes assets but never replaces one under the same tag, where the criterion says "remove or replace its assets". Changing a criterion needs your approval. After that, an agent dry-runs the website step on an unpublished branch.
14. **Removal in a temporary account:** in a temporary standard account, follow docs/INSTALLATION.md, "Removing NEXUS AI completely" (`dabb8e7`, never yet followed), and confirm that none of the items remains. Record the result here (release criterion 13). ON_SCREEN_CHECKS.md Part 9 suggests the same account as STO-8.1–3.
15. **On-screen checks Parts 9 to 12** (added 2026-12-30, all blank): STO-8.1–3 in a temporary account; RUBRIC.1–3 (a pass records what the app shows, not approval of the wording in step 4 or the rubric in step 6); A11Y.1–4 in your own account, declining every deletion; and the CONTRAST.1–2 measurements, recorded in `benchmarks/results/<date>-contrast.md`. These serve release criteria 5 and 12 and milestone M5. Then decide the secondary text colour (POLISH-1).
16. **An SBOM or not:** decide whether a release ships an SBOM (release criterion 19). If it does, an agent generates it from the release image's binary with the fixed `scripts/app-sbom.py` (`5bda22c`) and compares it with `otool -L`. If it does not, the threat model stops listing the SBOM scripts as a control.
17. **The features of 2026-12-30:** approve or change their provisional choices: the vault's unsupported-format message (STO-5), the STAR helper's wording, the cloud retry values (3 attempts, waits of 1 s and 2 s, a Retry-After cap of 10 s) and the cloud prompt budget's default of 8,192 tokens, and the 25 % memory reserve for model choice. From the second batch (`2ac0671`–`01caf87`): the OCR pacing thresholds (a large change at 0.5 % of tiles, a cell change above 10 of 255 levels, a back-off of at most 4 s; provisional per `f16d78b` and unmeasured on a real share), the routing weights and phrase lists (provisional per `RouteClassifier`, English only, never scored on a labelled set), and the "Earlier turns" default of 4 and maximum of 6. Then try the features on a bundle built from `01caf87` or later. docs/CAPTURE.md's interactive checks 7 (pause), 8 (rate) and 9 (OCR pacing) are written; docs/ON_SCREEN_CHECKS.md has no check yet for the menu bar item, the shortcuts, the STAR helper, session reports, "Check model", syntax colouring, the Ollama port setting or "Earlier turns", so an agent writes those first.

Full findings: [PROJECT_AUDIT.md](PROJECT_AUDIT.md). That file is a snapshot of the Codex baseline and is not updated.

## Last completed task: the development build, built and not yet published (2026-12-10 to 2026-12-12)

Step 4 of the owner's plan.
- The owner said "go to step 4", then "Yes, publish" for a GitHub pre-release.
- Publishing is blocked: the GitHub CLI is not signed in on this Mac.
- The owner tried `gh auth login` and could not sign in, then said on 2026-12-12: "proceed other things we will do it later".
- Nothing is tagged or published.

**The image.**
- File: `.claude/worktrees/release-dmg/dist/NEXUS-AI-1.0.0-arm64-development.dmg`, 1,589,390 bytes, with its `.sha256` beside it.
- SHA-256: `2b240e3b93befc4406159fc8dc85315bf4ba3fc191f812df71c4898bc47b88f2`.
- It was built by `scripts/package-dmg.sh` in a clean checkout of `main` at `46d2a97`. `SOURCE.txt` names that commit, with no "uncommitted changes" note.
- **Publish this file, not `dist/` in the main folder.** That one has the same name but is the build of 3 December from older code (`2a38ce6f…`). Builds are not reproducible, so a rebuild would need new notes and a new checksum.

**Checked on 2026-12-10.**
- `shasum -c` and `hdiutil verify` pass.
- Mounted read-only, the image held the app, an Applications link, `Installation.txt`, `LICENSE` and `SOURCE.txt`. Every bundled document matched the commit byte for byte.
- The app is arm64 only, version 1.0.0, minimum macOS 14.0.
- The signature is ad hoc with the hardened runtime and no team id. The only entitlement is the microphone.
- `spctl` rejects it, as expected for a build that is not notarised. The app was not launched.
- The clean checkout's full suite: 353 tests, 341 passed, 12 skipped, 0 failed, 0 warnings. That is one test fewer than the working folder, which holds Codex's uncommitted test.

**The notes.**
- `docs/releases/v1.0.0-dev.1.md` is the release body, a copy of `.claude/worktrees/release-dmg/release/notes.md`.
- Two Sonnet reviewers made 77 checks, and a skeptic retried each finding: 7 upheld and fixed, 3 refuted.
- The links point at the tag `v1.0.0-dev.1`, so they 404 until the tag exists.
- Version: 1.0.0 is the project's target release (docs/STATUS.md), and the tag's `-dev.1` marks a development build before it.

**To publish, once `gh auth status` shows the owner signed in.**
```bash
gh release create v1.0.0-dev.1 \
  ".claude/worktrees/release-dmg/dist/NEXUS-AI-1.0.0-arm64-development.dmg" \
  ".claude/worktrees/release-dmg/dist/NEXUS-AI-1.0.0-arm64-development.dmg.sha256" \
  --target 46d2a974c351a027467b1d90d51dee6d975abcb6 --prerelease \
  --title "NEXUS AI 1.0.0 development build 1" --notes-file docs/releases/v1.0.0-dev.1.md
git fetch --tags origin && git rev-parse 'v1.0.0-dev.1^{commit}'   # must print 46d2a974…
```
Then:
1. Download the two assets with `gh release download v1.0.0-dev.1` into an empty folder, and run `shasum -a 256 -c` there.
2. Change the website's "Development builds" card (`site/index.html`) to link the release, and update `gh-pages` (see "The download page").
3. Record it here.

Keep `.claude/worktrees/release-dmg` until then.

## The download page (2026-12-10)

Step 3 of the owner's plan. The owner approved publishing on GitHub Pages from a `gh-pages` branch ("yes, gh-pages branch") after being told that docs/BRANDING.md asks for a review with counsel before the mark is distributed. That review has not been done.

**What it is.** One static page in `site/` (`24374f3`): `index.html`, `styles.css` (the app's colour tokens, Light, Dark and Increase Contrast), `mark.svg` and `.nojekyll`. It loads nothing from other sites and has no scripts, cookies, web fonts or analytics. It says plainly:
- early development, about 39 % complete (±5), not releasable;
- run on one Mac only (M4 Pro, 24 GB, macOS 27.3);
- no signed or notarised build, and no development build published yet;
- what each feature's checks are;
- privacy and fair use, including "never hidden" and getting participants' permission;
- how to build from source;
- Apple's macOS 27 steps for opening a build that is not notarised, with Apple's warning;
- the AGPL, and no affiliation with Apple, Ollama, Qwen or any interview platform.

**How it was checked.**
- Three Sonnet readers gathered about 130 cited facts and lists of claims the repository does not support.
- A web-fetch agent read Apple's Gatekeeper guide (macOS 27) and GitHub's Pages docs. Branch publishing works only from `/` or `/docs`, hence the `gh-pages` branch.
- Two Sonnet claim checkers, an Opus accessibility reviewer and a Sonnet fair-use reviewer made 160 checks, and a Sonnet skeptic retried each finding. 11 were upheld and fixed, 3 refuted, and all 7 nits addressed.
- A script checked ids, links, headings and outside loads. The page inspector found no sideways overflow at 320 pixels. No screenshots were taken.

**Where it is.**
- `gh-pages` is `git subtree split --prefix site` of `main`. Its first commit is `ad68a93`, and its tree equals `main:site`.
- GitHub turned Pages on by itself when the branch was pushed.
- The live files were byte-identical to `site/` on 2026-12-10, served over HTTPS with no cookie headers.

**To update it.** Change `site/` on `main`, commit and push. Then run `git push origin "$(git subtree split --prefix site main)":refs/heads/gh-pages`. The split is deterministic, so this push is a fast-forward. Keep the page's claims in step with PROJECT_STATUS.md, README.md and PRIVACY.md. When a development build is published (step 4), change the "Development builds" card.

**Open.**
- The owner mentioned Vercel. Nothing is set up there.
- Vercel could serve the same folder: import the repository with Root Directory `site`, no build command. That needs the owner's own Vercel sign-in and their approval of Vercel's GitHub app.
- A second host would give a second public URL for the same page.

## The polish pass and its review fixes (2026-12-10)

Step 2 of the plan the owner agreed after the redesign ("Yes, step 2", then "Yes, continue"): four agents polished the pages in parallel, then model-routed reviews checked the result, as the owner asked ("Divide Work to best suitable model for each task"). Opus reviewed design and accessibility, Sonnet regressions and documents, Haiku the coding conventions, and a Sonnet skeptic tried to refute each finding. At the owner's request, no screenshots were taken ("Stop Capturing Screen shots").

**Commits.**
- `b481cbd` The Library and Settings pages as grouped settings rows.
- `ba4d468` The session pages: Live, Coding, Mock and the spoken-question review.
- `f55fc25` The Dashboard and the window shell.
- `43d4a09` The answer panel's layout.
- `ec3ddfc` The review's findings on the studio pages:
  - one warning box, one field style with a focus ring, and one "Generating" indicator;
  - 20-point card spacing on every page;
  - metric tiles whose names wrap and whose values line up;
  - the history's empty states, including history that cannot be read;
  - readable review-card text, and the character count in words.
- `ae5fe67` The answer panel at small sizes:
  - least size 300 x 375 points;
  - compact below 420 points, keeping the question line in view;
  - the answer keeps 64 points, or 44 when compact;
  - " · still being heard" in words;
  - long lines cut in the middle.
- `d96bee2` The design note and the checklist. PANEL.3 gained microphone steps 10 and 11.

**Checks.**
- Four review rounds:
  - The first upheld 5 findings and raised 7 design points.
  - A Sonnet and an Opus recheck raised 2 document mismatches, 3 nits and 12 design points.
  - A 9-agent workflow upheld 5 more and refuted 1.
  - A final 5-agent check upheld 2 and refuted 1.
  - All upheld findings are fixed, except those deferred below.
- New offscreen tests read the panel's accessibility frames at its least size and around 420 points. They found one real bug: at 340 points a stopped answer's note lay under the buttons.
- A saved-frame test showed that AppKit already grows a frame saved smaller than the least size.
- 13 mutants of the layout rules were caught. The one survivor removed code that grew small saved frames; AppKit already does that, so the code was removed.
- Full suite: 354 tests, 342 passed, 12 skipped, 0 failed, in the working folder with OpenAI Codex's uncommitted test.
- `ec3ddfc` alone, in a clean worktree with a fresh build: 0 warnings; 347 tests, 335 passed, 12 skipped, 0 failed.
- Not checked: anything on screen. These need a person (PANEL.3 steps 5, 10 and 11, and the Performance page):
  - how SwiftUI cuts multi-line text in the middle;
  - the tooltip on the non-activating panel;
  - the tiles in their narrow grid layout;
  - the focus ring's contrast.

**Deferred, for the owner.**
- The app uses macOS's standard secondary text colour. In Light it is about 3.9:1 on white, below WCAG's 4.5:1 for small text. That figure is an estimate from system colour values, not a measurement. Changing it app-wide is a design decision.
- The panel says "still being heard" and the review card "still being transcribed". Making them match changes DESK-R1's quoted text.
- From the first review: "Session overview" or "Dashboard" as the Dashboard's title, and "Stop" or "Cancel" beside its Generating indicator.
- The compact layout switches by height (below 420 points), not by content. So making the panel taller across 420 points can shrink the answer, as all four lines come back.

## The studio and answer panel redesign (2026-12-09 to 2026-12-10)

At the owner's request ("transform the UI similarly like Smog app"), the studio and the answer panel were restyled in the visible design language of smog-ai.com: light surfaces, hairline borders, small capitals for labels, solid dark buttons for the main action and one accent colour. Only the look was borrowed: no Smog name, logo, fonts or copy, and nothing that hides the app from capture. The owner decided on 2026-12-10 that NEXUS AI stays free to use, with no paid tiers.

**Commits.**
- `65f7cab` The studio. `DesignSystem.swift` replaces `GlassComponents.swift` (the glow, waveform field, glass orb and neon pills are gone): adaptive colour tokens, stronger fills and borders with Increase Contrast, card, well and pill surfaces, primary, secondary and chip button styles that stay readable when disabled, status pills and rows, and the app mark in the colours and shape of `assets/mark.svg`. A new window shell (sidebar header, page title with a one-line summary, toolbar capture status kept out of the button capsule on macOS 26+), a new Dashboard, and every page on the shared components. Capture is red wherever it is shown. Unit tests for the Live state's words and the capture button's label tone.
- `3e457bf` The answer panel restyled to match; its text, buttons and behaviour are unchanged.
- `4cd93d0` `StudioScreenshotTests` (opt-in, `NEXUS_RENDER_STUDIO=1` and `NEXUS_RENDER_DIRECTORY`): captures every page and the panel in Light and Dark with ScreenCaptureKit, only its own windows. It needs Screen Recording permission for the test runner.
- `e868d15` `docs/DESIGN.md` (the design's tokens, components and rules) and the checklist updated for the new look.

**Checks.**
- An independent review (three reviewers, one adversarial verifier per finding) upheld 18 findings and a recheck 10 more, mostly contrast: disabled main buttons faded to about 1.3:1, accent, red and orange text below 4.5:1 in Light, mixed capture colours, a toolbar status that looked like a button, capture buttons that did not look disabled. All are fixed. The visible ones were checked in on-screen screenshots; the contrast values were calculated, not measured.
- The panel's accessibility tests caught one regression during the work: a text-case modifier made assistive apps read the headings as "TRANSCRIPT" and "ANSWER". Fixed before any commit.
- Full suite on `e868d15`: 346 tests, 334 passed, 12 skipped, 0 failed, in the working folder with OpenAI Codex's uncommitted test.
- Not checked: the redesign in the running app on screen, by a person. A one-off full-screen capture made while finding out why window capture failed showed the owner's own screen; it was deleted at once and not used.

**What it changed for the checklist.** No quoted text changed. The checklist now says the "Question" tag is green, the panel shows three animated dots while generating, the sidebar status is a box, and the panel's headings are drawn in capitals but read as written.

## Automated checks of the answer panel (2026-12-09)

The owner answered "All as expected" to PANEL.1 three times on 2026-12-08, but the macOS log and a window watcher found no sign that the panel was ever opened: twice no NEXUS AI process ran, and the third time no panel window or saved frame appeared. So no result was recorded and PANEL.1 stays open. The owner then asked to "Automate what's possible" and approved three steps: window tests, content and button tests, and this record. Steps 1 and 2 are done and pushed; this record is step 3.

**Commits.**
- `be35f06` Window tests. `AnswerPanelController` takes the name it saves the panel's frame under; the app keeps "NEXUS AI Answer Panel", and a regular test reads it from `AppLifecycle`. Two opt-in tests (`NEXUS_RENDER_STUDIO=1`) open the panel through `show(for:)`, as Session > Show Answer Panel does:
  - on first use it opens at its default size, centred across the screen, at the window server's floating layer, and does not become the key window;
  - a frame set in code comes back after closing, and with a second controller in the same process standing in for a relaunch.
  - They save the frame in the test runner's defaults (`com.apple.dt.xctest.tool`) under a name holding the runner's process ID, remove it afterwards, and first remove frames of runs that have exited.
- `eae7c8f` Content and button tests. Four regular tests read the panel's SwiftUI accessibility tree offscreen, in process: the text and buttons of PANEL.1 step 2 in order; pressing "Open studio" calls the panel's studio action (a stand-in in the test), opens no review and leaves the page unchanged; the greyed-out review button does nothing; the review button opens a review on the Live page, sends nothing, and then reads "Show review".
- `5d93d96` DESK-26 fixed: an unfinished transcript line's "still being heard" never reached the accessibility tree (below). Regression test included.
- This record: Part 4 of the checklist (a coverage note and PANEL.7), this file, PROJECT_STATUS.md and the roadmap.

**Found while automating.**
- The tests cannot see activation. In the test runner, which keeps its default activation policy, `NSApp.activate` left the app inactive and the frontmost app unchanged. So a `show` that activates the app passes too. Whether NEXUS AI becomes active stays PANEL.1.
- Stage Manager was on during step 1's first test runs (its preference has read off since 00:14 on 2026-12-09). It moved a frame set near the left edge out of its strip (x 40 to 221), so the frame-restore test places its frame centred across the screen, away from a strip at either side.
- `setFrameAutosaveName` restores a saved frame by itself, so replacing the explicit restore with centring changed nothing (an equivalent mutant).
- Offscreen, SwiftUI builds the accessibility tree only after the app's `AXEnhancedUserInterface` attribute is set, the attribute VoiceOver sets. It is not public API. The tests set it for the test process and clear it after each test.
- DESK-26: with text selection on, SwiftUI put each transcript line in its private `AppKitTextInteractionView`, which exposed only the line's text, so the panel's label ", still being heard" never reached the tree. Of eight layouts tried, only `.textSelection(.enabled)` followed by `.accessibilityRepresentation` on each line exposed the state and kept the text-selection view. The cost, read in process: the old element offered assistive apps text selection within a line, and the new one does not, so VoiceOver users probably cannot select within a line. That is not checked with VoiceOver (PANEL.7 step 7). Mouse selection should still work, because the text-selection view stays; that is not checked on screen either. The light and dark renders are byte for byte the same before and after. The alternative, if the owner prefers it: show "still being heard" as visible text, which would also stop grey being the only visual cue.

**Checks.**
- Mutants: step 1, 9 tried. 7 were caught, among them the app passing another frame name. Of the other two, one is the equivalent one above, and one made `show()` activate the app, which the tests cannot see. Step 2, 8 of 8 caught: six against `eae7c8f`'s tests (among them "Open studio" wired to the review action and the disabled state removed) and two against the fix (the fix reverted, and selection removed from the lines). `eae7c8f`'s message describes all eight as breaks of the buttons, headings and review path; it is pushed and not amended.
- Reviews: steps 1 and 2 each had an independent review (three reviewers, then one adversarial verifier per finding) and rechecks. Step 1: 10 upheld findings, then 2 more, all fixed. Step 2: 4 upheld, then 1 more, all fixed. They were a mix of test gaps (for example a check that could not fail, and saved frames left behind) and wording that claimed more than the tests show. This record had its own review.
- An early version of the step 1 focus check compared the frontmost app before and after. Its one catch was noise, not the activation it was meant to see, and with activation added on purpose it still passed. It was removed.
- Two mutant runs that saved under the app's name left "NSWindow Frame NEXUS AI Answer Panel" in the test runner's defaults (`com.apple.dt.xctest.tool`, not the app's `dev.vineetbhatt.nexusai`). It was deleted by hand. After a run, `defaults read com.apple.dt.xctest.tool | grep "NEXUS AI Answer Panel"` should print nothing. Once the panel has been used in the app, its own key in `dev.vineetbhatt.nexusai` is expected and must be kept.

**Tests.**
- `AnswerPanelTests` has 29 tests: 23 mocked or offscreen (5 of them read the accessibility tree), 2 source checks and 4 opt-in on-screen tests. With `NEXUS_RENDER_STUDIO=1`, all 29 and `ConcealmentPolicyTests`' 2 passed on `5d93d96` (2026-12-09, 02:16).
- Full suite, in the working folder with OpenAI Codex's uncommitted test: on `be35f06`, 336 tests, 326 passed, 10 skipped, 0 failed; on `5d93d96`, 341 tests, 331 passed, 10 skipped, 0 failed.
- The accessibility tests read the tree in process; no assistive app or accessibility server is involved, and VoiceOver on screen is not checked.

**Still needs a person.** PANEL.1–7 in [docs/ON_SCREEN_CHECKS.md](docs/ON_SCREEN_CHECKS.md). Part 4 now says which of their expectations tests cover. Never tested: whether NEXUS AI becomes active, whether the studio really comes forward, real clicks and drags, other desktops, full-screen apps, the contrast of "Capture off" in Dark, real screenshots, recordings and shares, NEXUS AI's own screen text, a real relaunch, VoiceOver, and selecting a line with the mouse (PANEL.7, new).

**Codex's uncommitted work.** OpenAI Codex's 2026-12-07 session-log row and its test in `Tests/NexusDesktopTests/SessionExitTests.swift` are still uncommitted and untouched.

## The floating answer panel (2026-12-08)

At the owner's request (2026-12-08), NEXUS AI has a floating answer panel: a small window that follows the Live session while the user works in another app. The owner first pointed at a product whose overlay is hidden from screen sharing and recording. That part was declined under CLAUDE.md's no-concealment rule. The owner chose the visible panel and approved a five-step plan: a guard test, the window, its content, the documents, and the owner's on-screen checks. Steps 1–4 are done and pushed. Step 5 is Part 4 of [docs/ON_SCREEN_CHECKS.md](docs/ON_SCREEN_CHECKS.md).

**Commits.**
- `ad98717` `ConcealmentPolicyTests`: a source check that fails if any Swift, Objective-C or C file under `Sources` names `sharingType`, `NSWindowSharingNone`, `kCGWindowSharingNone` or `CGSSetWindowSharingState`, in any letter case and in comments too. So source comments must not use those words either. It fails if it finds too few files to scan, and it tests its own matcher.
- `bb1922e` The panel window (`Sources/NexusDesktop/AnswerPanel.swift`).
  - Session > Show Answer Panel (Option-Command-P) opens it, and nothing else does. macOS never reopens it at launch, so it cannot exist before the studio has connected the quit question (DESK-24).
  - It is an `NSPanel` that does not activate the app. That is set at creation, because AppKit does not apply it reliably later. It floats, joins every Space, may sit beside full-screen apps, stays when the app is inactive, and keeps its frame under the name "NEXUS AI Answer Panel".
  - Closing it neither asks nor ends the session. Closing the studio ends the session and closes the panel (DESK-23).
  - It keeps AppKit's default capture setting. 9 of 9 mutants were caught. Adding a hidden capture setting fails four tests, including the window-server check.
- `5103782` The content.
  - The capture indicator.
  - The newest four transcript lines that have text, oldest first. An unfinished line is grey. Its label "still being heard" for VoiceOver did not reach the accessibility tree until `5d93d96` (DESK-26).
  - The Live page's answer only, never a Coding or Mock answer, with its route label while it runs or has text.
  - "Copy answer", or "Copy partial answer" with an orange note when the answer stopped partway.
  - "Review spoken question…", which opens a review in the studio's card and sends nothing. It reads "Show review" when a review is open, and shows that review with its edits.
  - "Open studio".
  - The panel binds no keyboard shortcut, so Command-Return stays with the studio. A source check enforces this.
  - **The commit message miscounts the mutants.** It says 15 were caught and one survivor was equivalent. In fact 14 of 15 were caught. The 15th removed `reviewing ||` from `canReview` and changed nothing, so that redundant condition was removed. The message is pushed and is not amended, because that would need a force-push.

**Reviews.** Steps 2 and 3 each had an independent review: three reviewers, then one adversarial verifier per finding.
- Step 2, upheld and fixed before the commit:
  - The panel activated the app, and a regular app's activating window is likely not drawn over another app's full-screen Space.
  - A content-view assertion could never fail.
- Step 2, upheld but not fixed: DESK-25 (low), below.
- Step 3, upheld and fixed:
  - The review button silently replaced an open review and its edits (regression test `testShowReviewKeepsAnOpenReviewAndItsEdits`).
  - A stale "Selecting model" label stayed after a run that failed before choosing a model (`testALiveAnswerThatFailsBeforeChoosingAModelShowsNoRoute`).
  - A partial answer looked finished (`testACancelledLiveAnswerIsMarkedUnfinished`).
  - A spacer halved the answer's height. The layout was fixed and checked only by looking at the opt-in render. **No regression test covers it**, because no test measures the panel's layout.
  - The opt-in light and dark render cannot draw the glass behind "Capture off", so it cannot judge that contrast. The test's comment now says so.
- **The commit messages count these differently.** `bb1922e`'s says the review upheld three findings, all fixed; it leaves out DESK-25, which was upheld and not fixed. `5103782`'s says four; it leaves out the fifth, the render test's comment. Neither message is amended, because that would need a force-push.

**Tests.**
- `AnswerPanelTests` has 21 tests: 17 mocked, 2 source checks that read the source files, and 2 opt-in on-screen tests (`NEXUS_RENDER_STUDIO=1`). The opt-in tests show the panel, check that the window server reports it as capturable, and render it in light and dark. `ConcealmentPolicyTests` has 2: the source check and a test of its matcher.
- On 2026-12-08 at 18:52, all 23 passed on the code of `5103782`, with the opt-in tests enabled.
- The full suite after step 3: 333 tests, 325 passed, 8 skipped, 0 failed. It ran in the working folder, which also holds OpenAI Codex's one uncommitted test.
- Apart from the two opt-in tests, these are mocked tests or source checks, not end-to-end verification.

**Not checked on screen.** Part 4 of the checklist (PANEL.1–6) covers each of these:
- whether the first click on the panel works while another app is active;
- whether the panel is drawn over another app's full-screen Space;
- whether "Open studio" brings back a minimised studio;
- the contrast of "Capture off" in Dark, because an offscreen render cannot draw the glass behind it;
- that the panel appears in a real screenshot, recording and share;
- whether NEXUS AI's own whole-display capture reads the panel's text. If it does, attaching screen text would send the earlier answer back to the model as screen evidence;
- closing and quitting with the panel open. PANEL.6 rechecks some paths of DESK-24 checks 2, 4 and 7 with the panel open: closing the studio, Command-Q, a Dock Quit while inactive, and relaunch. It does not repeat those checks in full.

**Known limits.**
- A meeting app sharing another display, or a single other window or application, leaves the panel out, like every window it was not asked to share. That is the meeting app's choice, not concealment. README, PRIVACY.md, docs/THREAT_MODEL.md and docs/CAPTURE.md say so.
- DESK-25 (low, not fixed, not checked on screen): the Session menu acts on the studio even when the studio is out of sight.
  - Suppose NEXUS AI is active while the studio is minimised or on another Space. Session > End Session… then opens "End this session?" on the studio, where the user cannot see it. A second try does nothing until that question is answered.
  - Session > Open Live Session changes the studio's page without showing it.
  - Because the panel is on every Space, Command-Tab or a Dock click may land on the panel instead of switching to the studio's Space.
  - The review found this while the panel still activated the app. Clicking the panel no longer does, so it is less likely now, but NEXUS AI can still become active another way.

**Documents (step 4).**
- README, PRIVACY.md, docs/THREAT_MODEL.md and docs/CAPTURE.md describe the panel and its capture limit.
- docs/ON_SCREEN_CHECKS.md has a new Part 4 (PANEL.1–6). Logout is now Part 5.
- The checklist also records DESK-R1 check 1, which the owner ran on 2026-12-08: pass. Checks 2–7 are paused at the owner's request.

**Codex's uncommitted work.** OpenAI Codex's 2026-12-07 row in the session log and its added test in `Tests/NexusDesktopTests/SessionExitTests.swift` are still uncommitted, and were not touched. The full suite above ran with its test.

## Cleanup (2026-12-04)

Cleanup at the owner's request ("remove unnecessary things", 2026-12-04), under the owner's conditions: verify before deleting anything, keep every log, report, screenshot, record and piece of history, and report the result. Commits `8f60a22`–`f40c13a`, each pushed to GitHub on its own.

**Code and documents.** A read-only audit (38 agents) proposed the candidates. Each was confirmed again before removal, then built, run against the full suite and pushed on its own:
- `8f60a22` `nexus-bench` no longer depends on `NexusIntelligence`, which it never imported.
- `4f24254` `ScreenAnalysis.swift` no longer imports CoreMedia, which it never used.
- `b85958a` The unused `NexusTheme.rose` colour is gone.
- `16b2873` `CodeVerifier.init(allowedFallbackSocket:)`, which nothing called, is gone. `NEXUS_VERIFY_FALLBACK_SOCKET` is now the only way to name a fallback daemon.
- `34bf835` `CaptureController` calls `SpokenQuestion.resembles` directly, and its one-line forwarder is gone. A mutant that stops the question count fails 2 tests.
- `5a84e0c` **Bug fixed.** `benchmarks/inference.swift` had not compiled since CRIT-2 (`76da13b`), when `.route` began to carry an `InferenceRoute`. The benchmark is built outside the Swift package, so the suite never saw the break. `scripts/benchmark-inference.sh --check` now type-checks it without Ollama: it exits 1 on the old line and 0 on the fix. CLAUDE.md and docs/INFERENCE.md say when to run it. The benchmark itself was not run, because that loads the 18 GB model. The recorded runs of 2026-12-03 (03:06) predate CRIT-2 (22:54).
- `f40c13a` The README no longer says that isolated execution never ran end to end.

Kept after checking: docs/STATUS.md (PROJECT_AUDIT.md:36 cites it), the duplicated test helpers and fixtures (both copies are used), `Workspace.promptTurnLimit` (used), and the disputed lines docs/INFERENCE.md:71 and docs/CAPTURE.md:50.

**Local scratch (the git-ignored `.claude/worktrees/`).**
- I scanned the 49 clones in `codex-review/` and `desk-r1-step7/`: their refs, reflogs and unreachable commits, and every changed, untracked or ignored file, hashed against the main repository. 27 clones held nothing the main repository lacks. The other 22 hold unique probe tests and probe commits.
- An independent read-only check (3 agents) agreed that nothing unique would be lost. It also found that kept files depend on the 27 clones:
  - the fact-check dates the CRIT-1 and VERI-3 suite logs from the reflogs of `crit1`, `veri3` and `verify-b`;
  - a review names `preserve` as a backup copy of Codex's files;
  - `chain.sh` and `run-review-mutants.sh` run inside `split`, `mut` and `mut2`;
  - reviews cite the `dist/` files by path.
- So only build output was deleted. 30 `.build` folders were removed entirely, and the standard SwiftPM entries of 2 more (320 entries in all) were cleared. The two folders shrank from 9.86 GB to 0.17 GB: **9.69 GB recovered**.
- Every clone keeps its sources, `.git` and `dist/`, and `git fsck` passes in all 49. Before deleting the clones themselves, check the citations above.
- Eight probe files sat inside `.build` folders. They stay at their paths, with unchanged checksums:
  - `codex-review/probes/capacc-typecheck-r2/.build/` holds `Acceptance.swift`, `cc.patch`, `tc1.log` to `tc4.log` and `test-capture.log`.
  - `codex-review/probes/veri3-mount-probe/.build/` holds `probe/probe`.
- Nothing else under `.claude/worktrees/` was touched: the logs, review JSON, snapshot, screenshots, notes and `doc-fixes/` are as they were.

**Main repository history.**
- 21 commits were reachable from no branch: 13 only through reflogs (unreachable reflog entries expire after 30 days by default), and 8 not even there. So `git gc` could have pruned them.
- They include drafts whose trees match no branch: `768448e` "8 handover (Claude)" and `d45d244` (2026-11-30), and document drafts of DESK-R1 steps 1 and 7.
- Local refs `refs/archive/unreachable-2026-12-04/*` now pin their 5 tips. They are not pushed, and `git update-ref -d` removes one. `git fsck --full` passes.
- Still dangling: the empty blob, and a tree from an aborted merge whose `LICENSE` holds conflict markers between the AGPL text and an MIT text. It is not development work, and it was left alone.

**Not on GitHub.**
- `codex/unreviewed-2026-12-01` (`629c605`) and `codex/unreviewed-2026-12-03` (`9abbb8f`) are local only, as decided.
- Other copies of them: `codex-review/preserve` holds `9abbb8f`, and all 22 probe clones hold `629c605`.
- Publishing them would put unreviewed Codex work in the public repository. Asked on 2026-12-04, the owner chose to keep them local.
- `e63193b` and `4900336` are on GitHub's `main`.

**Verification.**
- A fresh clone of GitHub `main` at `f40c13a` built from source (220 steps) with 0 warnings and ran 309 tests: 303 passed, 6 skipped, 0 failed. The benchmark check passed.
- The suite gave the same result in the folder after the cleanup.

## DESK-24 on-screen checks 1–5 and 7 (2026-12-04 to 2026-12-06)

The owner ran Part 1 of [docs/ON_SCREEN_CHECKS.md](docs/ON_SCREEN_CHECKS.md) on the bundle built from `236420a`. Claude Code compared each result with the macOS log (`/usr/bin/log show`, AppKit's "Asking app delegate whether applicationShouldTerminate:" and its answer). A gap of 0–10 ms between the two lines means no dialog appeared, and a longer gap means the dialog waited for the owner. The results are in the checklist (`904156a`, `614aee6`).

- **Check 1 (close with a typed question): pass.** The log confirms the quit after "End session and close".
- **Check 2 (close with Settings open, also DESK-23): pass, owner-reported.** The log confirms only that the app kept running after the studio closed.
- **Check 3 (no work, no question): pass.** Every quit was answered in 0–3 ms, so no dialog appeared.
- **Check 4 (every way to quit asks): pass on mixed evidence.** Case A (Command-Q, then Cancel) and the final "End session and quit" are confirmed by the log. Two more Cancels were logged (2026-12-05 18:22:41 and 18:28:01) without a case label. Cases B–H are owner-reported only and **not corroborated by the log** (owner decision, 2026-12-06). Several attempts quit at once because the question box was empty, which is correct.
- **Check 5 (a transcript counts as work): pass.** Owner-reported for the dialog; the log shows the microphone and on-device speech running and the quit. This is the only evidence for the transcript's part in work, since no unit test covers it.
- **Check 7 (the window behaves normally): pass.** The log shows two cancelled quit dialogs, a quit with no work and no dialog, and the state restored at relaunch. The window was tiled to fill the screen and reopened at the same place and size (owner-reported; macOS listed it as off-screen, so no tool could read the frame).
- **Still to do:** check 6 (logout with work), last, after Parts 2 to 4 (logout is Part 5 since 2026-12-08).

**Findings, not yet fixed or investigated:**
- **Low contrast.** In the close dialog, "End session and close" is red text on a red button (owner's screenshot). The button sets `hasDestructiveAction` (`SessionExit.swift`), and macOS draws it. Not yet investigated.
- **CPU while full screen elsewhere.** NexusDesktop used about 30–40 % CPU while its window was full screen on another Space (2026-12-04 14:07–14:28), against about 3 % in a normal window. Seen once in Activity Monitor and btop; not measured or investigated.
- **Ollama memory.** An answer generated by mistake during check 2 loaded `qwen3-coder:30b` (about 18 GiB wired, 4.7 GiB swap); unloading it with `keep_alive` 0 brought wired memory from 19.4 to 2.9 GiB. The app never preloads the model; each request keeps it for 5 minutes.
- **Audio input restarts.** During check 5 the voice-processing audio unit was torn down and reopened several times in a minute (18:09:35–18:10:39). Possibly the owner's own Stop and Start clicks; not confirmed.
- **Spoken questions are not answered automatically.** The owner expected an answer after speaking. That is the DESK-R1 design (review first, then "Answer spoken question"), but it suggests the Live page does not make the next step obvious. Part 2 covers the card.
- **Possible VoiceOver issue** (already flagged for DESK-R1 check 6): `SpokenQuestionCard.swift` sets an empty accessibility value on final lines.

**Method notes.** `log stream`'s first line ("Filtering the log data using …") contains the filter text, so a watcher matching "Termination complete" must skip it. The studio is a single `Window` scene, so window numbers do not show whether it closed. CGWindowList names the app's windows "NEXUS AI", not "NexusDesktop"; the saved frame is in the `NSWindow Frame studio` key of the `dev.vineetbhatt.nexusai` defaults.

## CRIT-2, DATA-9, DATA-8, TEST-1 and DESK-22 (2026-12-03)

Five open items closed at the owner's request ("fix everything", 2026-12-03). Commits `76da13b`–`a9521a0` and the documents, pushed to GitHub.

- `76da13b` **CRIT-2** (found in the 2026-12-03 status review): the session took any route whose label started with "Ollama · " for the local model. A cloud endpoint whose host is "Ollama" gets that label (Foundation keeps the host's case), so after its first token, withdrawing cloud consent no longer stopped it. The engine now reports each route as an `InferenceRoute` with its label and `isLocal`, set from the wire protocol (Ollama, over the loopback-only session). `InferenceEngine.localRoutePrefix` is now internal and only builds labels. 2 mocked tests, 4 of 4 mutants; reading the label again fails the new session test.
- `1163eb6` **DATA-9:** `Prompt.build` reports the sources of what it sends: the attachments it carries and the sources of the earlier turns it keeps, after the cloud filter and the local window. The engine passes them in the route, also on a cached replay, and the session tags the turn with the latest route's sources. Until a route reports them, the turn keeps `derivedSources`, the old, wider tag. 5 mocked tests (one checks 115 local budgets), 8 of 8 mutants.
- `f7f7d7a` **DATA-8:** `Prompt.build` counts how many of the newest four earlier turns (`Prompt.turnLimit`) a cloud prompt left out, and every cloud route label, plain or fallback, ends with " · 1 earlier turn withheld" or " · N earlier turns withheld". This replaces the Hybrid-only " · history withheld". 1 mocked test, 4 of 4 mutants. The longer label is not checked on screen.
- `006597a` **TEST-1:** tests only. The five mutants that survived step 7 (r35–r39) and the untested r34 are caught (r34 adapted to the current `markAnswered` line, r38 to the DATA-8 label), as is a cache bound lowered to 7. 5 mocked tests.
- `a9521a0` **DESK-22:** saving reads the stored profile first. If it cannot be decrypted, nothing is written, the status line says so, and the profile editor asks "Replace the unreadable profile?". Only Replace saves (`replacingUnreadable`); Cancel keeps it. An erase closes a pending question. 4 mocked tests, 5 of 5 mutants. The alert is not checked on screen.

**Design notes:**
- `InferenceEvent.route` carries an `InferenceRoute` (label, `isLocal`, `sources`) instead of a string. In the tests, `FakeEngine` can report other sources, no route or another label, and `HeldEngine` takes `local:`.
- A turn's sources stay conservative: each turn sent already carries what it came from, so only turns the route did not send drop out of the tag.

**Not fixed, and why:** STO-2 needs a signed build for the data-protection keychain. CAPT-1 and CAP-3 need measurements on real audio. DESK-R1 needs the owner's on-screen checks.

**Verification:** each code commit was built and tested in the folder, on the tree committed unchanged: 294, 299, 300, 305 and 309 tests, each with 6 skipped and 0 failed. In a clean clone of `54f91fd` (the code of `a9521a0`), `bash scripts/swift.sh build --build-tests` succeeded with 0 warnings, and the full suite ran 309 tests: 303 passed, 6 skipped, 0 failed. Every mutant was run against the tests of its area (the five old TEST-1 survivors against the full suite) and the code restored before committing.

## Review of OpenAI Codex's unreviewed work (2026-12-03)

Review of OpenAI Codex's unreviewed work, and the parts taken (2026-12-03). Commits `c5c582e`–`bd23483` and the documents, pushed to GitHub.

**What was reviewed:**
- `codex/unreviewed-2026-12-01` (`629c605`): 22 files Codex wrote on 2026-11-30 and 2026-12-01.
- Codex's newest batch. It worked in the folder again from 18:25 on 2026-12-02 to 01:13 on 2026-12-03, earlier than its log's limit date, and left the work uncommitted. It is preserved unchanged as `9abbb8f` on the local branch `codex/unreviewed-2026-12-03`, made in a clone so the folder was untouched. Neither branch is pushed.
- Two read-only multi-agent reviews (162 agents with adversarial verifiers, completeness critics and builders; the first was resumed from its cache after the session ended). The builders reproduced the earlier count at `629c605` (195 tests: 190 passed, 5 skipped, Claude Code's own count from 2026-12-01) and Codex's 273 passed with 6 skipped on the newest batch.

**Owner decisions (2026-12-03):** leave the CI workflow out for now; reproduce the live runs on the current code instead of committing Codex's record; VERI-3 checks host shares before running; CRIT-1 cancels only what could still reach the cloud.

**Taken, with fixes, each built and tested on its own in a clone and pushed:**
- `c5c582e` VERI-1: Codex's seven runner tests, plus a literal command table, entry-point tests that cannot write or launch, the write-failure exit and `scripts/test-runner.sh`. 10 of 10 mutants caught.
- `f73bda0` Packaging: `build-app.sh` replaces the app only when the new one is signed; the app carries LICENSE, COPYRIGHT, NOTICE, THIRD_PARTY_LICENSES.md, PRIVACY.md and a new SOURCE.txt (repository and commit); DMGs are named by what was done, and a failed notarisation keeps notarytool's output. A development DMG was built, mounted and verified in a clean clone; the notarisation path is untested (no Developer ID).
- `e63193b` CRIT-1, by the owner's rule: an answer that could still reach the cloud stops when consent, the endpoint, the route or sharing narrows, judged against what it started with; a completed answer is never stopped; the status line says why. The API key is now read through the injected key store, so tests never reach the Keychain. 6 mocked tests, 10 of 10 mutants.
- `4900336`, `4bb8a5e` VERI-3: only the `nexus` VM, or one socket a developer names in `NEXUS_VERIFY_FALLBACK_SOCKET`; the build script follows the same rule. Before any case runs in the VM, its live mount table and configured mounts must both show no host share. The report shows the home folder as `~`. Codex's parser fixed (Docker nsfs rows, one-pass escapes, JSON null). 15 new tests, one of them the opt-in live check (the commit message's "11" undercounts); 14 of 14 mutants; the live check found no share.
- `bd23483` The live runs: the verifier on the VERI-3 code just before its commit, the local inference runs on `4bb8a5e` ([record](benchmarks/results/2026-12-03-live-runs.md)).

**Not taken:**
- Codex's spoken-question sheet: superseded by DESK-R1. Its answers were saved under a placeholder question, and a failed send lost the user's edits.
- `CaptureController.acceptsSelection` and the capture acceptance harness: nothing would use the hook until the harness can be built and run from the repository. Kept on the branch as a proposal.
- The GitHub Actions workflow and `.gitleaksignore`: left out by the owner. As written, the gitleaks step would fail on main until the fake test token in `ed8cc83` is allow-listed, and it installs unpinned scanners.
- The universal (x86_64) build option, which always failed, and the DMG's SBOM, which listed wrong library versions.
- Codex's 2026-12-01 live-run record: replaced by the reproduced runs. It stays unchanged on both preserved branches, and untracked in the folder.

**Found on the way:**
- Codex restarted the `nexus` VM with `--mount none` on 2026-12-02, outside the repository (its 2026-11-29 log also shows a `--mount none` start). The VM now shares nothing, so CLAUDE.md's VER-2 note ("mounts `$HOME`") was corrected.
- `NOTICE` said "A third-party notices file has not been written yet", but THIRD_PARTY_LICENSES.md exists and now ships beside it. With the owner's approval, `7839e14` points NOTICE to that file (DOC-1); its licence terms are unchanged.
- Codex's 2026-12-03 handover row overstated its work: VERI-3 was not complete (the build script still fell back silently, the share report did not gate the run, and the documents were unchanged); the record was restored unchanged, with no newer runs; and "zero supported shares" follows its own `--mount none` restart. A review note now follows the row.

**Verification:** on the VERI-3 code (byte-identical to `4900336` and `bd23483`) in a clean clone of `e63193b`, 292 tests, 286 passed, 6 skipped, 0 failed, 0 warnings; plus 9 Python runner tests. Live runs as in the record.

## DESK-R1 step 7: final checks

DESK-R1 step 7 (2026-12-02): final checks of steps 1–6 as a whole, and fixes for what they found. Commits `c39b16e`–`af9e8ff`, pushed to GitHub. **The review card has not been checked on screen**; that is all that is left of DESK-R1.

**Final mutation check of steps 1–6** (on `be8c190`). The mutant definitions and per-mutant results were in the session's `/tmp` scratch, which a restart cleared after the run; the summary is kept in the git-ignored `.claude/worktrees/desk-r1-step7/NOTES.md`, with the runner and the later re-port of N15.
- 111 mutants: the 105 saved from steps 1–6 that still apply, plus 6 ported to code that later steps rewrote. 110 are caught.
- M2 (the prompt skips preparing the transcript up front) survives. It is equivalent for what is sent, not in every output: since the transcript shrinks last (`7a79f50`), a differential fuzz of 10,800 prompts (400 transcripts × 27 local budgets) found no prompt it changes, but it changes the token count that 4 local refusals show the user. The test that used to catch it no longer shortened the transcript; `86f7316` makes it do so.
- Step 1's mutation script had been lost when a reboot cleared `/tmp` on 2026-12-01; it was rebuilt from the session transcript for this run, and was lost again in the later restart.

**Independent review of steps 1–6** (six reviewers, then adversarial verifiers for every finding, a completeness critic and a second round; 31 agents). It was stopped once by the 5-hour usage limit and resumed from its saved results. 12 findings were upheld and 6 refuted. Fixed:
- `c39b16e` An answer that arrived after the review was edited (corrected question, unticked line, another question line) marked the edited review answered. An answer now counts only if the review still holds exactly the question and excerpt that were sent.
- `c19ec7f` The withheld-turn warning counted turns among the last six, though the prompt sends at most four.
- `3d822fa` The card claimed the filter hides "password-style values" but not that secrets said aloud pass. It now names what the filter matches, says the question line is always sent as transcribed and how to leave it out, and says "up to N" earlier turns outside Cloud mode, which a small window shortens first.
- `835af89` Model choice classified `question + " " + spokenQuestion`, so a typed question ending in "debug" picked the 30B coder. A spoken question is now classified alone, and a typed one as before DESK-R1.
- `4574dff` A keyword at the end of a transcript line ("secret:") took the first word of the next line's speaker label as its value ("[redacted] audio:") and left the value visible. The label is now left alone. An adversarial probe of 20,000 generated inputs found no planted secret more visible than before; a first version that matched labels loosely exposed glued values ("Microphone:hunter22") and was rejected.
- `12d60af` Stopping capture left a cut-off line "still being transcribed" for good.
- Documents: stale test counts and feature rows in PROJECT_STATUS.md and the roadmap, a test count that called a unit test mocked (corrected in the step-6 section, its session-log row and PROJECT_STATUS.md), and the render-width claim (corrected in the step-6 section).

**The review's own mutants:** the reviewers proposed 39 mutants for behaviour they thought untested, making 24 distinct changes to the code. 31 were run, some identical; 30 runs survived the suite on `be8c190`, which is 23 distinct mutations. Step 7's tests catch the ones about DESK-R1 that still apply: `78cd565` adds the earlier-turn count on each route and window, warnings that name only attached sources and every switch a turn needs, the Hybrid wording, a selection of exactly 8,000 bytes, an explicit blank anchor, and a retried local request keeping "transcript shortened"; `835af89`'s test catches the deep-route mutants, and `4574dff`'s the keyword Bearer-wrap one. One has no test: a cached replay no longer marking the review answered, whose target line `c39b16e` rewrote. On the fixed code, 38 mutants were run (23 from the review that still apply, 19 of them distinct, and 15 aimed at the fixes): 33 are caught, including all 15 for the fixes. The 5 survivors test three parts of the engine's in-memory answer cache (in-flight invalidation, the credential in the cache key, the 8-entry bound), whether `AnswerSession` records a cached replay, and the Hybrid " · history withheld" label. That code predates DESK-R1 and was not changed by it; they are recorded as TEST-1.

**Other changes:** `86f7316` makes the first-cut mask test shorten the transcript and corrects the code comment about preparing it. `af9e8ff` renders the Live page in a 740-point window and the card at 476 points, the width it gets there.

**Verification:**
- 14 new tests: 4 mocked workspace tests in `SpokenQuestionWorkspaceTests` (a fake or held engine, a temporary vault, speech fed straight to the capture controller), 9 unit tests (4 of the review model, 3 of redaction and the transcript speaker labels, 1 of model choice, 1 of the capture controller) and 1 engine test against a scripted URL protocol in `LocalContextTests`. Each of the five behaviour fixes has a test that fails on the old code.
- Full suite: 271 tests, 266 passed, 5 skipped, 0 failed, 0 warnings. Each of the nine code commits was built with 0 warnings and its full suite run on its own in a clone.
- The opt-in render test passed (`NEXUS_RENDER_STUDIO=1`; log kept as `.claude/worktrees/desk-r1-step7/render-test.log`), and its screenshots show the Live page at 740 points and the whole card at 476 points. Rows with long lines are cramped there: the line text wraps every three or four words.

**Owner checks on screen** (from the bundle: `./script/build_and_run.sh`):
1. On Live, after authorization and consent, start capture with system audio and play a question. "Review spoken question…" opens the card between Capture controls and Question, with the question suggested and its lines ticked.
2. Ticking lines and "Use as question" change the excerpt. The question line cannot be unticked, and the note above the list says how to leave it out.
3. ⌘↩ answers the spoken question, not the typed one, while the card is unanswered. After the answer, the button reads "Answer again" and ⌘↩ answers the typed question again. Editing the question while an answer is still being generated keeps "Answer spoken question".
4. More speech shows "Review newer speech (N)"; "Discard" removes the card; withdrawing consent removes it. After "Stop mic" or "Stop sharing", a review opened afterwards shows none of that source's lines as "still being transcribed" (a card frozen before the stop keeps its tags).
5. In Cloud mode with sharing switches off, the warnings appear and the request is refused with the same switch names.
6. At the narrowest window, the card fits, long lines are readable, and the action buttons are readable (they look faint in the offscreen render). VoiceOver reads each checkbox with its line.
7. Closing the window or quitting with an open review asks first (DESK-24).

## DESK-R1 step 6: the review card

DESK-R1 step 6 (2026-12-02): the Live page reviews a spoken question before sending it. Commits `e0a90e3`, `59f1c03` and `1214911`, pushed to GitHub. The owner chose the card's design on 2026-12-02 ("Yes, recommended"): an inline card, not a sheet; the ticked-line rule of step 4; the card stays open after an answer, with "Answer again"; ⌘↩ answers the review while it is open and unanswered; and a window that must shorten the transcript leaves the other references at their floor. **The card has not been checked on screen.**

**Behaviour:**
- "Review spoken question…" (needs consent) freezes the transcript's lines and opens a card between Capture controls and Question. The one-click path is gone: `Workspace.ask` no longer takes a transcript.
- The card shows the suggested question, editable, and what it will be sent as. It also shows the frozen lines with ticks (the question line is always sent), "Use as question", and tags for lines still being transcribed or left out to fit.
- It shows the exact excerpt that will be sent, with its size, and says what the filter hides and what it does not (names, spoken numbers; reworded in step 7).
- "Also sent" lists the reviewed image, the OCR text (read at send time, only when there is any), the profile and the number of earlier turns. Earlier turns are counted with the engine's DATA-7 rule (`InterviewTurn.isShareable`, `e0a90e3`), so in Cloud mode only the turns the cloud may receive are counted.
- Warnings name cloud consent that is off and every sharing switch the request needs, worded for Hybrid as a possible fallback. They also name earlier turns the cloud will leave out, and why.
- "Answer spoken question", then "Answer again" once an answer has arrived. A refused or failed request leaves the review unanswered, and any edit makes it unanswered again. While an unanswered review is open, ⌘↩ answers it instead of the typed question.
- "Review newer speech (N)" refreezes after more speech, replacing the edits. "Discard" removes the card, and withdrawing consent removes it too.
- The privacy settings and PRIVACY.md say that saved history keeps the reviewed question, with masked text still masked, and not the transcript (`1214911`).

**Verification:**
- 3 new mocked tests in `SpokenQuestionWorkspaceTests` (a fake engine, a temporary vault, speech fed straight to the capture controller): shortcut routing, and the warnings in both directions, including turns withheld because an earlier turn carried the profile. 1 new unit test in `SpokenQuestionReviewTests`: the answered state. `TurnSourcesTests` now goes through the review.
- The opt-in render test drew the whole card 740 points wide. That is the window's minimum, not the card's: in the narrowest window the card is 476 points wide, which step 7 renders. The screenshot showed every part; the action buttons look faint offscreen, so check them on screen.
- Full suite: 257 tests, 252 passed, 5 skipped, 0 failed, 0 warnings. Each of the three code commits was built with 0 warnings and its full suite run on its own in a clone.
- Mutation check on the final code: 19 mutants, all caught. Four were re-run after the last test change.
- An independent review with adversarial verifiers confirmed 18 findings, several reported more than once. All are fixed except the on-screen checks:
  - the card claimed an answer for requests that were refused before anything left the Mac
  - the earlier-turn count and warnings ignored DATA-7 withholding
  - OCR was listed when there was none
  - the VoiceOver labels did not name their lines
  - the render test could not fail
  - the Hybrid wording

The owner's on-screen checks for the card are in "DESK-R1 step 7: final checks".

## DESK-R1 step 5: the studio wiring

DESK-R1 step 5 (2026-12-02): the studio can review and send a spoken question. Commit `a8e851d`, pushed to GitHub. Step 6 added the review card and removed the one-click "Answer spoken question" button.

**Behaviour:**
- `Workspace.reviewSpokenQuestion(anchor:)` needs consent and freezes `capture.lines` into a `SpokenQuestionReview`. It sends nothing; with nothing heard, it says so.
- `answerSpokenQuestion()` needs consent, in any interview mode, and a question. It sends the app's own text as the question, the reviewed question (redacted) as `spokenQuestion` and the reviewed excerpt as the transcript, with the Live page's switches as for a typed question, including the frozen image when "Attach reviewed image" is on (DESK-R3). The review stays after sending, so a refused or failed request can be sent again (the owner confirmed this on 2026-12-02).
- Withdrawing consent, End session and erase clear the review. A pending review counts as session work, so closing or quitting asks first (DESK-24).
- History, the vault when saving is on, and later turns record a spoken answer under the reviewed, redacted question. The Settings text and PRIVACY.md say so since step 6.

**Verification:** 13 mocked tests (`SpokenQuestionWorkspaceTests`: a fake engine, a temporary vault, speech fed straight to the capture controller). Full suite: 253 tests, 248 passed, 5 skipped, 0 failed, 0 warnings. Mutation check on the final code: 14 of 15 caught; the survivor was a redundant clear in `end()`, which was removed. An independent review confirmed 4 findings, all test gaps, and they are fixed; its run was stopped once by a usage limit and resumed from its saved results.

## DESK-R1 steps 2–4

DESK-R1 steps 2–4 (2026-12-01): the prompt can carry a reviewed spoken question, the capture code exposes its lines, and a pure model holds the review. Commits `7a79f50`, `b440592`, `dc3539f` and `e2a5f47`, pushed to GitHub. Nothing in the app uses them yet: "Answer spoken question" still sends the rolling transcript without review until steps 5 and 6.

**Step 2, the prompt (`7a79f50`, `b440592`):**
- `InterviewRequest.spokenQuestion` is the question the user reviewed. It is untrusted: it goes in its own JSON field, redacted and never clipped, with a 48 KB limit. The `question` field keeps the app's own text (INT-3), and no speech enters the system instruction. Only a request that carries a spoken question gets instruction wording about it; every other request keeps the earlier instruction byte for byte.
- It counts as a transcript source, so the cloud needs transcript sharing for it on every route (DATA-6), and turns derived from it are withheld (DATA-7). A whitespace-only one counts as none. It also informs the local model choice.
- In a small local window the transcript now shrinks last, after the screen text, profile and earlier turns reach their floor; the route label then says " · transcript shortened". The trade-off, to confirm with the owner: a window that must shorten the transcript anyway leaves the other references at their floor.
- Clipping never makes a reference longer, so for ordinary text nothing answered before is refused.

**Step 3, capture (`dc3539f`):** `CaptureController.lines` publishes the utterances as `TranscriptLine`s (at most 64), published once per update; the transcript is built from them exactly as before. The question heuristic moved unchanged to `SpokenQuestion.resembles`. Known limit (CAP-8): a Hindi question without "?" or a leading question word is not recognised.

**Step 4, the review model (`e2a5f47`):** `SpokenQuestionReview` is a pure value: a frozen copy of the lines, the suggested question (the newest question-like line from system audio, shown redacted), the ticked lines (that line, up to two before and one after, same source), and the exact excerpt the prompt will send, fitted within 8,000 bytes. The suggestion rules are the proposed defaults and still need the owner's confirmation. The question is redacted on its own, so a mask that depends on a neighbouring line applies to the excerpt only.

**Verification:**
- Full suite: 240 tests, 235 passed, 5 skipped (opt-in), 0 failed, 0 warnings. Each of the four commits was built and its full suite run on its own in a clone.
- Mutation checks on the final code: 15 of 15 for step 2, 10 of 10 for step 3 and 16 of 16 for step 4.
- Independent reviews with adversarial verifiers: step 2 confirmed 15 findings and steps 3–4 confirmed 11, all low or nit, none a privacy defect; all are fixed or recorded here. The step-2 review was stopped once when the Claude Code session ended and was resumed from its saved results.

## DESK-R1 step 1: newest-first transcript clipping

DESK-R1 step 1 (2026-12-01): a long transcript keeps its newest question, and the prompt's redaction filter closes gaps found on the way. Commits `ed8cc83`, `2e998c1`, `9546b18`, `2519211` and `87252b0`, pushed to GitHub. The "Answer spoken question" button still sends the rolling transcript without review; steps 2–7 below remain.

**Behaviour:**
- **Clipping (INFE-3, DATA-1).** `TranscriptExcerpt.prepare` keeps the newest speech within 8,000 bytes, after an "[… earlier speech omitted …]" line that counts toward the limit.
  - It cuts at a line start when one is near the cut point. Otherwise it cuts inside the line, at a word or a Unicode scalar boundary, so a long question followed by a short reply is kept. The search for a space never reaches the next line.
  - The prompt uses it at every size, so a small local window shortens the transcript from the oldest end, and each cut is redacted again.
  - Past the other references' floor, the transcript alone shrinks once more, to 125 bytes. For ordinary speech, nothing answered before is refused now; text dense in control characters can still need more room.
- **Redaction (`Prompt.redact`, used for the question, transcript, OCR text, profile and earlier turns, local and cloud):**
  - It repeats until nothing changes, and run-together AWS key IDs are one match. One pass used to leave all but the first unmasked.
  - Tokens and keywords glued to Hindi or Chinese text are masked. Nothing changes after an ASCII letter, digit or underscore.
  - Bearer takes any horizontal space (no-break, ideographic, thin) and crosses one line break only into a token of 20 or more characters, so a wrapped header is masked and the next transcript line's speaker label survives. **Given up on purpose:** a value after a blank line, or a wrapped value shorter than 20 characters, is no longer masked.
  - Keywords run before tokens, and a keyword's value may start with a Bearer scheme, so "Bearer password=…" and "secret: Bearer …" are both masked.
  - Email addresses are matched in linear time. A long run without "@", such as a base64 blob in OCR text, took quadratic time before.
- **Unchanged:** INFE-4 (the transcript still gets only this lighter filter, not the screen redaction). An unterminated private-key header still masks everything after it, including later speech; a test pins this.

**Verification:**
- 21 new unit tests (`TranscriptExcerptTests`, `PromptRedactionTests`), nothing external.
- Full suite on the final tree: 208 tests, 203 passed, 5 skipped (opt-in), 0 failed, 0 warnings. Each of the four code commits was built and its full suite run on its own in a clone; `87252b0` adds one test.
- Mutation check on the final code (`87252b0`): 33 mutants, all caught. A pre-push fact-check showed that an earlier claim, that M2 (skipping the up-front preparation) changed no output, was wrong: it leaked a token's tail. `87252b0` adds the test that catches it. A 34th mutant targeted a redundant condition, which was removed.
- Three independent review rounds with adversarial verifiers confirmed 12, 16 and 4 findings (the first round's record was lost when `/tmp` was cleared). All are fixed or documented here. The last round found that running keywords first leaked "secret: Bearer <token>", and that the 125-byte floor could still drop the question; both are fixed and tested.

**How the work was split:** Codex's unreviewed batch was committed unchanged as `629c605` on the local branch `codex/unreviewed-2026-12-01`, so `main` could move on. The `/tmp` scratch area was cleared by a reboot during this work; the step was rebuilt in the repository.

## DESK-24: close and quit ask first (`40d85a1`)

DESK-24: closing the studio window or quitting now asks first when the session has work. It is committed in `40d85a1` and on GitHub, but **not checked on screen**. The owner confirmed the decision in Claude Code on 2026-11-30 ("Yes, build it"), after a reply first recorded in Codex's session.

**Behaviour:**
- **Work** is whatever "End session" would discard:
  - the typed question
  - an answer on screen or still arriving
  - this session's answers, even ones saved to history
  - the transcript
  - the problem, code and test cases, or a running or finished check
  - practice replies and reviews

  Cloud consent, switches, blank test cases and capture that has heard nothing are not work. With no work, close and quit behave exactly as before.
- **One check:** `Workspace.mayEndSession(_:)` asks through an injected `confirmExit` (the real alert in the app, `ExitAnswers` in tests). It never ends the session itself; the window really closing does (DESK-23).
- **Quitting:** `AppLifecycle.applicationShouldTerminate` answers at once with `.terminateNow` or `.terminateCancel`. This covers ⌘Q, the Dock, logout and restart, and closing the last window. The studio is connected in `NexusApp` with `.onAppear { delegate.studio = studio }`.
- **Closing:** `StudioCloseGuard` stands in front of SwiftUI's window delegate. It asks first, then lets SwiftUI decide, and forwards every other delegate message. It holds that delegate strongly while installed, so a freed delegate cannot crash the app. Nothing is swizzled and no private API is used.
- **The question** is an app-wide alert that never shows session content:
  - closing: "Close the studio and end this session?", with "End session and close" and "Cancel"
  - quitting: "Quit NEXUS AI and end this session?", with "End session and quit" and "Cancel"
  - Escape cancels and Return does nothing, as in the "End session" dialog
- **No double prompts:** confirming a close that quits the app asks once, and a second exit while the question shows is refused.

**Known gaps, by design or forced by AppKit:**
- If a Dock Quit, logout or script quit arrives while the quit question is showing, macOS quits without asking the app again.
- `NSWindow.close()` from code does not ask; it still ends the session.
- With work open, a logout or restart waits for an answer. Unanswered, macOS cancels it.
- The close guard relies on how SwiftUI sets up its window, which is not public API. This was observed only on macOS 27.3. If it changes, the guard fails open: no question, and the session ends as before.
- The transcript's part in "work" has no unit test, because the capture code keeps the transcript private.

**Verification:**
- **Design:** three independent designs, a judge and an SDK feasibility check, with probes on macOS 27.3.
- **New tests:** 27, mocked (`SessionExitTests`, `AppTerminationTests`, `StudioCloseGuardTests`).
- **Mutation check:** 29 mutations. 28 are caught. The 29th, removing Escape from "Cancel", changes nothing, because AppKit gives that button Escape itself.
- **Independent review:** three lenses with adversarial verifiers confirmed 9 findings and refuted 6. All 9 are fixed or recorded here. Two of them were tests that did not test their claim.
- **Full suite:** 187 tests, 182 passed, 5 skipped (opt-in), 0 failed, 0 warnings, in the scratch clone and in the real folder.

**Owner checks on screen** (build with `./scripts/build-app.sh` or `./script/build_and_run.sh`):
1. Type a question and click the red close button: the question appears. Cancel and Escape keep everything, and Return does nothing. Confirming closes the window and quits with no second question.
2. The same with Settings open: confirming closes the studio and the app stays. Reopened, the question is gone.
3. With no work, closing and quitting show no question.
4. ⌘Q, the app menu's Quit and Dock Quit ask, with the app active, inactive and hidden, the studio minimised or full screen, and Settings in front.
5. Speak until the transcript shows, then close: it asks.
6. Log out with work: Cancel stops the logout.
7. SwiftUI still works: sidebar, toolbar, resizing, full screen, minimise and restore, and the window frame restored on relaunch.

## Review and split of Codex's 14:06 changes (`99627c5`)

Codex's 14:06 changes were reviewed, split and committed as `99627c5` (DATA-6, DATA-7). Nothing is pushed.

**What Codex left.** At 14:06 on 2026-11-30, after the earlier commits, Codex changed four files without committing them.
- Its main session asked the owner two questions. A reply recorded in that session at 14:06 answers both: "ready for a short local capture test" and, for closing or quitting with unsaved work, "Ask before discarding work".
- The session then stopped on a usage limit (Codex said to try again at 7:01 PM). Its sub-sessions stopped mid-task.

**Review.** The diff was applied to a scratch clone of `ae903ea`, built and tested. Four independent reviewers, each with an adversarial verifier, confirmed 24 findings (many overlapping) and refuted 4. A probe sent the same transcripts through `Prompt.messages` with and without the change:

| Transcript | Before | With Codex's change |
|---|---|---|
| 9 KB of English, 16K window | Answered (clipped to 8 KB) | Refused |
| Short, contains "bearer token" | Answered (phrase redacted) | Refused |
| Short, contains an email address | Answered (address redacted) | Refused |
| 5 KB, 4K window | Answered (shrunk to fit) | Refused (context exceeded) |
| Short and clean | Answered | Answered |

The three transcript refusals pointed to a review screen that does not exist; the fourth was a context-window refusal, because the transcript no longer shrank to fit. Codex's version also failed 2 existing tests (one from the transcript refusal, one from the removed INFE-1 message), saved the raw transcript (everyone's speech) as the History question, and removed the INFE-1 hybrid message.

**Kept from Codex:**
- every cloud request, plain or fallback, refuses unshared screen text, images, the profile or a transcript (DATA-6)
- answers record their sources, and cloud requests leave out turns from unshared sources (DATA-7)
- two opt-in live verifier tests. Codex's session log reports one run of the latency benchmark at 14:06 (n=25, p50 500 ms, p95 518 ms, p99 531 ms, where p99 is the slowest sample); it has not been reproduced. The generated-case test has never run.
- `TranscriptExcerpt`, newest-first clipping at a scalar boundary, unused until DESK-R1

**Changed by Claude Code:**
- the transcript refusal is removed, and the transcript is redacted and clipped as before
- History keeps the question asked
- hybrid errors say again why local inference was not used (INFE-1)
- errors name each source by its switch on the Inference permissions card (`ContextSource.sharingLabel`, which the card now uses too)
- long lines are wrapped

**Verification:**
- **New tests:** 6, mocked (`CloudSharingTests`, `TurnSourcesTests`).
- **Mutation check:** 11 mutations, all caught, including Codex's raw-transcript History line.
- **Probe:** with the split, all five transcripts above are answered as before.
- **Full suite** in the real folder: 160 tests, 155 passed, 5 skipped (opt-in), 0 failed, 0 warnings.
- The edits were made and tested in the scratch clone first. They were copied in only after confirming that Codex's files still matched the reviewed snapshot.

## Committing the reviewed work (2026-11-30)

The reviewed work is committed, and the threat model is corrected (PACK-2, PACK-3).

**Commits.** Codex's uncommitted work, DESK-23 and INFE-1 shared files, so the split was first replayed in a scratch clone. There each code commit was built and the full suite run. The six code commits were then made from the same trees. `c6ed738` differs from its replay draft as listed below.

| Commit | Content | Build | Tests |
|---|---|---|---|
| `ed61bf5` | Verifier: seccomp profile checked, image pinned, vacuous tests rejected (Codex) | 0 warnings | 121 passed, 2 skipped |
| `070944a` | Capture: speech gate, region-only change detection, permission reads (Codex) | 0 warnings | 126 passed, 2 skipped |
| `ec4788b` | Inference: transcript as scoped evidence; hybrid fallback stops dropping attachments (Codex) | 0 warnings | 129 passed, 2 skipped |
| `56ee389` | Desktop state: DESK-5, DESK-21, permissions panel, DESK-23 close observer (Codex) | 0 warnings | 131 passed, 3 skipped |
| `90f4dac` | DESK-23 hardening (Claude Code) | 0 warnings | 134 passed, 3 skipped |
| `325aefa` | INFE-1, local context window (Claude Code) | 0 warnings | 149 passed, 3 skipped |
| `c6ed738` | Governance, privacy, security and packaging documents (Codex), with the corrected threat model | Not built: documents and scripts | Scripts syntax-checked only |

No run had a failure. Skipped tests are the opt-in live tests. Each commit message lists its open review findings. A final commit records this handover with the status and roadmap.

**`c6ed738` in detail:**
- `docs/ASSIGNMENT-DRAFT.md`, a draft copyright assignment marked for legal review, is left out at the owner's choice. It stays uncommitted in the folder.
- `scripts/package-dmg.sh` is now executable, because docs/INSTALLATION.md runs it directly.
- `scripts/app-sbom.py` gained the copyright line the other scripts carry.

**PACK-2 and PACK-3.** `docs/THREAT_MODEL.md` now claims only what the code does. It has one section per asset, each listing its controls and its known gaps.
- **Removed:**
  - build provenance, reproducible packaging and scanner workflows, none of which exists
  - the claim that code always runs in the dedicated VM; the app falls back to other daemons
  - a "reviewed" transcript; it is not reviewed
- **Checked:** two independent checks covered 53 claims and found none false. One overstated vault claim was corrected. Four claims that depend on runtime facts were reworded as observations.
- **Added** 8 gaps the old page left out:
  - the local Ollama port is not authenticated
  - OCR text is not frozen
  - sources other than OCR text get only the light redaction
  - earlier turns shared with the cloud can repeat unshared content
  - API keys sit in the backed-up keychain, and erasing saved data keeps them
  - vault integrity covers single records only
  - the runner image's packages are not pinned
  - no daemon's mounts are checked

## INFE-1: local context window (`325aefa`)

Local answers no longer reject ordinary questions, and Ollama can no longer silently cut the system instructions. The owner chose a 16K window, 4K-token answers, and a Models-page control.

**Root cause.** Codex's budget counted one token per byte. Measured with `qwen3-coder:30b`, English is about 5 bytes per token, so a 2,000-byte question was rejected in the 4,096-token window. The error pointed to a setting that did not exist.

**Measured on 2026-11-30** (`qwen3-coder:30b` Q4_K_M, Ollama 0.34.2, prompt token counts from Ollama):
- Bytes per token range from 1.4 (number lists; every digit is a token) to 5.1 (English, Chinese). No single ratio works.
- Without `"truncate": false`, Ollama silently cut an over-long prompt to about half the window and kept only 4 tokens of the start, so the system instructions were lost. A 2,028-token prompt became 514 tokens in a 1,024-token window. The reply was still HTTP 200.
- With it, Ollama returned HTTP 400 `exceed_context_size_error` with the exact counts.
- Without `"shift": false`, an answer reaching the window's end continued after Ollama discarded the start of the context.
- 0.34.2 has no endpoint for counting tokens.
- A 16K window cost 816 MiB of 8-bit KV cache and moved 5 of 49 layers to the CPU. Generation was about 51 tokens/s, against about 55.6 at 8K. These are two runs each: observations, not a benchmark.

**What changed:**
- **`TokenEstimate`** (new, NexusIntelligence): a per-character-class estimate.
  - It was at or above the real count on every natural-text sample measured, 28 samples across 16 kinds of text.
  - It is about half the byte count for English and snake_case code.
  - Random lowercase words are under-counted (about 65%). That fails safely, because of the two flags below.
  - A camelCase rule was added after review.
- **Local requests** send `truncate: false` and `shift: false`, so Ollama refuses or stops; it never truncates.
  - Ollama's refusal becomes `contextRefused` with its exact counts.
  - An answer that hits the limit becomes `answerLimitReached`, which names the Models settings.
- **Defaults** are a 16,384-token window and 4,096-token answers. Local requests may take up to 900 s in total (cloud requests stay at 150 s). The 45 s idle timeout is unchanged.
- **Hybrid** sends a request that does not fit locally to the cloud. The same consent and per-source scope checks apply, and the message says why.
- **Models page:** "Context window" (4K–32K) and "Answer length" (1K–8K) pickers. They are remembered, and an unoffered stored value is ignored. The page explains the memory cost and the half-window cap.
- **`warmUp`** sizes the window as local requests do, so a caller that passes the configured window avoids reloading the same model. Nothing in the app calls it yet.
- **docs/INFERENCE.md** has a "Local context budgets" section with the measurements.

**Verification:**
- **Full suite:** 152 tests, 149 passed, 3 skipped (opt-in), 0 failed, 0 warnings.
- **New tests** (all mocked): 13 in `LocalContextTests`, with fixtures recorded from Ollama, plus 2 in `ProviderSettingsTests`. `testModelWindowAndPromptBudgets` was updated.
- **Mutation check:** 25 mutations, all caught. Warm-up's window was missed at first; a test was added. The 25 cover:
  - dropping either Ollama flag
  - loosening each estimator rule, including camelCase
  - ignoring or misparsing Ollama's refusal
  - removing the reserve, the budget or the no-room guard
  - the old defaults, or counting bytes again
  - losing the hybrid fallback or its message
  - the 150 s timeout
  - the length-limit message
  - unremembered or unvalidated settings
- **Port check:** the Swift estimator matches the Python prototype on all 28 measured samples.
- **Independent review:** three lenses, each with an adversarial verifier. It confirmed 13 findings, 2 of them medium, and all were addressed:
  - the 150 s cap would cut off 8K answers
  - the docs were stale
  - the refusal's "room" figure was misleading
  - a model with a small window plus an image could show a negative room
  - the hybrid fallback message was wrong
  - the camelCase over-count and the comment's accuracy
  - a test assertion that checked nothing
- **App:** rebuilt and launched with `script/build_and_run.sh`, and it stayed running. The new pickers have not been seen on screen.

**Owner check:** on the Models page, the two pickers appear, and choosing 8K survives a relaunch. Then a ~3 KB problem on the Coding page is answered locally.

## Review of Codex's work (2026-11-30)

Codex changed 24 tracked files and added 18 new ones without committing them (02:54 and 09:20–09:22). Claude Code reviewed them with six area reviewers, an adversarial verifier per area and a completeness critic. 49 findings: 3 refuted, 46 kept. Claude Code reproduced or checked the top items itself. The reviewed work is now committed (see "Committing the reviewed work (2026-11-30)").

**Achieved by Codex's work:**
- DESK-5 and DESK-21
- INT-4 in the hybrid fallback (refuses instead of dropping attachments)
- the transcript as a cloud-gated context source
- VER-1 (seccomp profile checked), VER-5 (empty expected output rejected), the image pinned by digest
- capture still user-started, on-device and network-free
- no concealment features
- CAP-13 is only partial: a read-only permissions panel.

**Findings**, by verified severity:
- **INFE-1** (high): fixed in `325aefa`.
- **PACK-2 and PACK-3** (high and medium): fixed in `c6ed738`. `docs/THREAT_MODEL.md` had claimed build provenance, reproducible packaging and scanner workflows that do not exist, and a "dedicated" VM, although the app falls back to any Docker daemon.
- **DESK-R1** (medium): "Answer spoken question" sends the whole rolling transcript without review, but the cloud toggle calls it a "reviewed transcript".
  - INFE-3 and DATA-1: clipping keeps the oldest two-thirds, so the newest question can be cut.
  - DESK-R3: a reviewed image is dropped.
  - History stores a placeholder question.
- **CAPT-1** (medium, unmeasured): the new speech gate can learn a steady voice as noise when audio packets are about 100 ms long.
- **Low:**
  - INFE-5: hybrid no longer falls back on an Ollama load failure.
  - INFE-6: the rule against embedded instructions in the system prompt is weaker.
  - Tests that do not test their claim:
    - INFE-7: the hybrid test passes even when the image is dropped.
    - DESK-R6: `StudioRenderTests` cannot detect a blank page.
    - VERI-1: `runner.py` is untested.
    - CRIT-2: tests that use fakes are not labelled as mocked.
  - Lines over 120 characters in Codex's files.
  - `package-dmg.sh` ships no licence text. With a Developer ID but no notary profile, it names the DMG "developer-id" without notarising it or saying so. It has been executable since `c6ed738`. No run of it is recorded, and `dist/` holds no DMG.
  - Small inaccuracies in the SBOM, NOTICE, PRIVACY and SECURITY files.
- **Pre-existing, for the record:**
  - CRIT-1: withdrawing consent during a slow local attempt does not stop the hybrid fallback, because the configuration is copied when the request starts.
  - DATA-6: the plain cloud route silently omitted unshared screen text, images, the profile and history. Since `99627c5` it refuses unshared attachments. Unshared history is still left out without a label (DATA-8, labelled since `f7f7d7a`).
  - VERI-3: silent fallback to other Docker daemons, and the `nexus` VM mounts `$HOME`.
  - INFE-4: the transcript gets only the light prompt redaction.
  - DATA-7: earlier turns shared with the cloud could repeat content from sources that are not shared. Fixed in `99627c5`.
- **The threat-model check (2026-11-30) found more gaps**, now listed in docs/THREAT_MODEL.md. All are pre-existing:
  - The local Ollama port is not authenticated.
  - Cloud API keys are in the backed-up login keychain.
  - Erasing saved data keeps the keys and settings (STO-8).
  - Vault integrity covers single records, not the table.
  - The runner image's packages are not pinned.
- Answers now render as plain text (`Text(verbatim:)`), which is safer for model output but loses Markdown.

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

- **DESK-23, closing the studio window ends the session** (`56ee389`, hardened in `90f4dac`).
  - Codex wrote `StudioCloseObserver` (`NSWindow.willCloseNotification`, without replacing SwiftUI's window delegate). Claude Code moved it into `StudioWindow`'s body and made it let clicks through.
  - Covered by 4 mocked tests (Codex's one, plus 3 added in `90f4dac`) and 7 mutations; Codex's own tests caught 2 of the first 5.
  - The Privacy page now says "Closing the studio window or quitting also ends the session, after asking when it has work."
  - Not seen on screen. Owner check: type a question, open Settings (⌘,), close the studio window, reopen it from the Window menu. The question should be gone.
  - Closing and quitting now ask first when there is work (DESK-24, see "DESK-24: close and quit ask first").
- **DESK-10, "End session" asks first** (`0d7d7c7`; owner's on-screen check recorded in `03a1771`).
  - The toolbar button and the Session menu's "End Session…" (⌘⇧.) call `requestEnd()`. An alert lists what is cleared, checked line by line against `end()`.
  - `end()` withdraws a pending question, so a stale dialog cannot outlive an erase.
  - Covered by 4 mocked tests and 7 mutations. The owner tried Cancel, Escape and confirm on screen, and all three work.
- **Phase 2, part 4** (`21f18f4`).
  - Inference settings moved into `ProviderSettings`, with `APIKeyStore` injected. The `Workspace` split is complete.
  - The Models picker no longer writes `UserDefaults.standard` itself, and the About card states the AGPL-3.0-only licence.
  - Covered by 11 mocked tests and 17 mutations. The review confirmed that consent is never stored and that the key is saved only for an accepted endpoint.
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

2026-12-10, after the polish pass: `ec3ddfc` alone, in a clean worktree with a fresh build, compiled with 0 warnings. `bash scripts/swift.sh test` in the working folder built `ae5fe67` incrementally with no warnings. The app bundle was not rebuilt; `dist/` still holds the one built from `b2076e7`, before the redesign.

2026-12-10: `bash scripts/swift.sh build` and `test` build `e868d15` in the working folder, which also holds OpenAI Codex's uncommitted test. The build was incremental and printed no warnings. The app bundle was not rebuilt for the redesign.

2026-12-09 at 03:37: `./scripts/build-app.sh` built `dist/NEXUS AI.app` from `b2076e7`, with the DESK-26 fix. Its `SOURCE.txt` adds "with uncommitted changes": OpenAI Codex's uncommitted session-log row and test, neither of which is part of the app. It is signed ad hoc and passes `codesign --verify --strict`. The release build was incremental and printed no warnings. The app was not opened.

2026-12-09: `bash scripts/swift.sh test` builds the code of `5d93d96` in the working folder, which also holds OpenAI Codex's uncommitted test. The build was incremental, so it reports warnings only for the files it rebuilt; it reported none. The app bundle was not rebuilt.

2026-12-08 at 19:29: `./scripts/build-app.sh` built `dist/NEXUS AI.app` from `76060e8` with uncommitted changes (its `SOURCE.txt` says so; OpenAI Codex's uncommitted work was in the folder). It has the answer panel but not the DESK-26 fix. It was replaced on 2026-12-09 at 03:37 (above).

2026-12-08: `bash scripts/swift.sh test` builds the code of `5103782` in the working folder, which also holds OpenAI Codex's uncommitted test. It was not a clean clone, and warnings were not counted. The app bundle was not rebuilt.

2026-12-04: in a fresh clone of GitHub `main` at `f40c13a`, `bash scripts/swift.sh build` compiles every module from source (220 steps) with 0 warnings, and `scripts/benchmark-inference.sh --check` passes. The app bundle was not rebuilt.

2026-12-03: `bash scripts/swift.sh build --build-tests` succeeds with 0 warnings in a clean clone of `54f91fd`, whose code is that of `a9521a0`. The app bundle was not rebuilt for these fixes.

2026-12-03: `bash scripts/swift.sh build --build-tests` succeeds with 0 warnings on each code commit from `e63193b` to `4900336` in a clean clone; `scripts/package-dmg.sh` built, signed ad hoc and verified the app and a development DMG at `f73bda0`.

2026-12-02: `bash scripts/swift.sh build --build-tests` succeeds with 0 warnings on each of `c39b16e`–`af9e8ff` in a clone. The app bundle was not rebuilt for this step.

2026-12-02: `bash scripts/swift.sh build --build-tests` succeeds with 0 warnings on each of `e0a90e3`, `59f1c03` and `1214911` in a clone. The app bundle was not rebuilt for this step.

2026-12-01: `bash scripts/swift.sh build --build-tests` succeeds with 0 warnings on `87252b0`, on `2519211`, and on each of `ed8cc83`, `2e998c1` and `9546b18` in a clone. The app bundle was not rebuilt for this step.

2026-11-30 at 20:12, on the tree later committed unchanged as `40d85a1`: `bash scripts/swift.sh build` and `./scripts/build-app.sh` succeed with 0 warnings, and `dist/NEXUS AI.app` passes `codesign --verify --strict`.

Earlier, Swift 6.4.2 with the Xcode 27.2 SDK: `99627c5` builds with 0 warnings in the real folder. In a scratch clone, each commit from `ed61bf5` to `325aefa` also built with 0 warnings. `c6ed738` adds only documents and scripts, and was not built.

Earlier the same day:

- `./scripts/swift.sh build --disable-sandbox` (and release build for `NexusDesktop`) compiles all targets with 0 warnings (the `LibraryPanel.swift:30` warning was resolved by marking `readProfile` `nonisolated`).
- `dist/NEXUS AI.app` was reassembled from the release `NexusDesktop` binary and ad-hoc signed with `codesign --verify --strict`.
- **UI changes (`NexusDesktop`):** added `GlassComponents.swift` (`NexusTheme`, `LiquidGlassFigure`, `AmbientGlow`, `SignalField`, `Card`, `AIThinkingDots`, `ModelStatusBadge`, `CaptureIndicator`, native macOS 26+ `.glassEffect` / `GlassEffectContainer` / `.glassProminent` / `.glass` helpers with macOS 14–15 fallbacks), and updated `Dashboard.swift`, `NexusApp.swift`, `SessionViews.swift`, `LibraryPanel.swift`, and `SettingsPanel.swift` for responsive layout (`minWidth: 740`, `ViewThatFits`, adaptive `LazyVGrid`), live streaming indicators (`StreamingCursor`, per-answer latency badge, copy buttons, quick starter/follow-up pills), and liquid-glass visual hierarchy.
- **Not verified on screen yet:** visual appearance of the updated Liquid Glass UI in the running app window.

## Latest verified tests

2026-12-10, after the polish pass, `bash scripts/swift.sh test` in the working folder on `ae5fe67`, with OpenAI Codex's one uncommitted test: 354 tests, 342 passed, 12 skipped, 0 failed. `ec3ddfc` alone, in a clean worktree: 347 tests, 335 passed, 12 skipped, 0 failed, 0 warnings. The opt-in tests were not run; the owner asked for no screenshots. The opt-in moved-frame test now uses a 420 x 460 frame, above the panel's new least size, and has not been run since. The runner's Python tests were not rerun; the runner did not change.

2026-12-10, `bash scripts/swift.sh test` in the working folder on `e868d15`, with OpenAI Codex's one uncommitted test: 346 tests, 334 passed, 12 skipped, 0 failed. The twelve skipped are the opt-in tests, now including the two screenshot tests. With `NEXUS_RENDER_STUDIO=1`, `StudioScreenshotTests` passed and captured 29 screenshots. The runner's Python tests were not rerun; the runner did not change.

2026-12-09, `bash scripts/swift.sh test` in the working folder on `5d93d96`, which also holds OpenAI Codex's one uncommitted test: 341 tests, 331 passed, 10 skipped, 0 failed. The ten skipped are the opt-in tests, now including the panel's four on-screen tests. With `NEXUS_RENDER_STUDIO=1`, `AnswerPanelTests` and `ConcealmentPolicyTests` all passed (31 tests, at 02:16). The runner's Python tests were not rerun; the runner did not change.

2026-12-08, after step 3 of the answer panel, `bash scripts/swift.sh test` in the working folder on `5103782`, which also holds OpenAI Codex's one uncommitted test: 333 tests, 325 passed, 8 skipped, 0 failed. The eight skipped are the opt-in tests, now including the panel's two on-screen tests. With `NEXUS_RENDER_STUDIO=1`, `AnswerPanelTests` and `ConcealmentPolicyTests` all passed (23 tests, at 18:52). The runner's Python tests were not rerun; the runner did not change.

2026-12-04, `bash scripts/swift.sh test` in a fresh clone of GitHub `main` at `f40c13a`: 309 tests, 303 passed, 6 skipped, 0 failed, 0 warnings. The six skipped are the opt-in live tests. The runner's Python tests were not rerun; the runner did not change.

2026-12-03, `bash scripts/swift.sh test` in a clean clone of `54f91fd` (the code of `a9521a0`): 309 tests, 303 passed, 6 skipped, 0 failed, 0 warnings. The six skipped are the opt-in live tests. The runner's Python tests were not rerun; the runner did not change.

2026-12-03, `bash scripts/swift.sh test` on the VERI-3 code (byte-identical to `4900336` and `bd23483`), in a clean clone: 292 tests, 286 passed, 6 skipped, 0 failed, 0 warnings. `bash scripts/test-runner.sh`: 9 passed. The opt-in live tests all passed once ([record](benchmarks/results/2026-12-03-live-runs.md)).

2026-12-02, `bash scripts/swift.sh test` on `af9e8ff`: 271 tests, 266 passed, 5 skipped, 0 failed, 0 warnings.

2026-12-02, `bash scripts/swift.sh test` on `1214911`: 257 tests, 252 passed, 5 skipped, 0 failed, 0 warnings.

2026-12-02, `bash scripts/swift.sh test` on `a8e851d`: 253 tests, 248 passed, 5 skipped, 0 failed, 0 warnings.

2026-12-01, `bash scripts/swift.sh test` on `e2a5f47`: 240 tests, 235 passed, 5 skipped, 0 failed, 0 warnings.

2026-12-01, `bash scripts/swift.sh test` on `87252b0`: 208 tests, 203 passed, 5 skipped, 0 failed, 0 warnings. The same five opt-in tests are skipped.

2026-11-30 at 20:12, `bash scripts/swift.sh test` in the real folder, on the tree later committed unchanged as `40d85a1`: 187 tests, 182 passed, 5 skipped, 0 failed, 0 warnings. The same five opt-in tests are skipped.

Before that, on the tree committed as `99627c5`: 160 tests, 155 passed, 5 skipped, 0 failed, 0 warnings. The skipped tests are opt-in: `LiveOllamaTests`, `testLiveContainerCases`, `testLiveGeneratedEdgeCases`, `testLiveLatencyBenchmark` and `StudioRenderTests`.

At `325aefa` the suite had 152 tests, 149 passed and 3 skipped. The results for each commit are in "Committing the reviewed work".

Earlier on 2026-11-30, inside the terminal sandbox (`./scripts/swift.sh test --disable-sandbox`):

- `NexusDesktopTests`: 67 passed, 0 failed.
- `NexusIntelligenceTests`: 15 passed, 1 skipped (opt-in `LiveOllamaTests`).
- `NexusVerificationTests`: 7 passed, 1 skipped (opt-in `testLiveContainerCases`).
- `NexusStorageTests` / `NexusCaptureTests` under the terminal seatbelt sandbox: 2 host-dependent tests failed (`testVaultFolderIsExcludedFromBackup` due to `NSURLIsExcludedFromBackupKey`, `testVisionReadsOnlySelectedRegionAndMasksFrozenImage` due to `CVPixelBuffer` allocation inside sandbox); those modules were not modified.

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

Everything on `main` up to the polish pass of 2026-12-10 is on GitHub (`origin/main`).

| Commit | Summary |
|---|---|
| `24374f3` | Add a download page for NEXUS AI in site/ (also on the `gh-pages` branch as `ad68a93`) |
| `d96bee2` | Describe the polish fixes in the design note and the checklist |
| `ae5fe67` | Keep the answer panel's answer and question in view when it is small |
| `ec3ddfc` | Fix the polish review's findings on the studio pages |
| `43d4a09` | Polish the answer panel's layout |
| `f55fc25` | Polish the Dashboard and the window shell |
| `ba4d468` | Polish the session pages: Live, Coding, Mock and the spoken-question review |
| `b481cbd` | Polish the Library and Settings pages into grouped settings rows |
| `2adfbfa`, `a839fd0` | Documents only: the redesign in the handover and the project status |
| `e868d15` | Describe the new design, and update the checklist for it |
| `4cd93d0` | Add opt-in screenshots of the studio and the answer panel |
| `3e457bf` | Restyle the answer panel to match the studio |
| `65f7cab` | Restyle the studio in a calm, neutral design |
| `5d93d96` | Say "still being heard" to assistive apps for an unfinished line |
| `eae7c8f` | Read and press the answer panel through its accessibility tree |
| `be35f06` | Test the answer panel's window behaviour on screen |
| `c375d93`–`76060e8` | Documents only: the answer panel and its capture limits, its on-screen checks, DESK-R1 check 1, the handover and the project status |
| `5103782` | Show the transcript and the Live answer in the answer panel |
| `bb1922e` | Add a floating answer panel window, opened from the Session menu |
| `ad98717` | Add a source check that no window is hidden from screen capture |
| `ee623bb`–`ba11f3e` | Documents only: the cleanup record, the on-screen checklist, and the DESK-24 on-screen results |
| `f40c13a` | Correct the README's claim that isolated execution never ran end to end |
| `5a84e0c` | Make the inference benchmark compile again, and add a compile-only check |
| `34bf835` | Call SpokenQuestion.resembles directly and drop the controller's forwarder |
| `16b2873` | Remove CodeVerifier's unused fallback-socket initializer |
| `b85958a` | Remove the unused NexusTheme.rose colour |
| `4f24254` | Remove the unused CoreMedia import from ScreenAnalysis.swift |
| `8f60a22` | Drop the unused NexusIntelligence dependency of nexus-bench |
| `44e36be` | Record the five fixes and their verification in the handover |
| `54f91fd` | Record CRIT-2, DATA-8, DATA-9, TEST-1 and DESK-22 in the project status |
| `f3a29b2` | Mark DATA-8, DATA-9, CRIT-2 and DESK-22 done in the roadmap |
| `be743c2` | Describe the withheld-turn label, answer sources and profile check |
| `a9521a0` | Ask before saving over an unreadable profile (DESK-22) |
| `006597a` | Test the answer cache and cached replays (TEST-1) |
| `f7f7d7a` | Count withheld earlier turns in every cloud route label (DATA-8) |
| `1163eb6` | Tag each answer only with the sources its route sent (DATA-9) |
| `76da13b` | Report local routes explicitly instead of reading the label (CRIT-2) |
| `9dca08d` | Record the document corrections in the handover |
| `c830115` | Say that a default-Colima fallback's host shares are checked and listed |
| `cc0b5e6` | Describe the CRIT-1 stop as a control in the threat model |
| `f7bd676` | Record the measured verifier latency in the roadmap |
| `b7383a2` | Bring the roadmap's documents, packaging and CI items up to date |
| `7839e14` | Point NOTICE to the third-party notices file (DOC-1) |
| `dcd4c78` | Say which code each live run used |
| `bd23483` | Record live verifier and local inference runs on the current code |
| `4bb8a5e` | Describe the verifier's socket rule and host-share check in the docs (VERI-3) |
| `4900336` | Run untrusted code only in a VM known to share no host folder (VERI-3) |
| `e63193b` | Stop an answer that could still reach the cloud when permission narrows (CRIT-1) |
| `f73bda0` | Ship the licence and a source pointer with the app, and name DMGs by what was done |
| `c5c582e` | Test the verification container's runner (VERI-1) |
| `4d50978` | Describe the step-7 fixes in the threat model and inference notes |
| `af9e8ff` | Render the review card at the width it gets in the narrowest window |
| `86f7316` | Make the first-cut mask test shorten the transcript it describes |
| `78cd565` | Test the review card's counts, warnings and edge cases that no test pinned |
| `12d60af` | Finish a source's transcript lines when its capture stops |
| `4574dff` | Leave a transcript speaker label alone after a keyword at a line end |
| `835af89` | Choose the local model from the typed or the spoken question alone |
| `3d822fa` | Say on the review card what the filter hides and how to leave the question line out |
| `c19ec7f` | Count withheld earlier turns only within the four a prompt sends (DATA-7) |
| `c39b16e` | Credit a spoken answer only to the question and excerpt that were sent (DESK-R1) |
| `e0d2d1d` | Describe the reviewed spoken question in the threat model and inference notes |
| `1214911` | Say in Settings and PRIVACY.md that history keeps reviewed spoken questions |
| `59f1c03` | Add the spoken-question review card to the Live page (DESK-R1) |
| `e0a90e3` | Share one rule for which earlier turns a cloud request may carry (DATA-7) |
| `a8e851d` | Wire the spoken-question review into the studio (DESK-R1) |
| `e2a5f47` | Add a pure model for reviewing a spoken question before it is sent (DESK-R1) |
| `dc3539f` | Publish the live transcript's lines and share the question heuristic (DESK-R1) |
| `b440592` | Send a reviewed spoken question as untrusted evidence in its own field (DESK-R1) |
| `7a79f50` | Shrink the transcript last and say when it was shortened (DESK-R1) |
| `87252b0` | Test that a token masked by the first transcript cut stays masked |
| `2519211` | Shorten the transcript newest-first in the prompt (INFE-3, DATA-1) |
| `9546b18` | Keep the newest speech when a transcript excerpt is clipped (INFE-3) |
| `2e998c1` | Match email addresses in linear time |
| `ed8cc83` | Mask run-together secrets, secrets after non-Latin text and wrapped Bearer headers |
| `594113f` | Record DESK-24 in the handover, status, roadmap and threat model |
| `40d85a1` | Ask before closing the studio or quitting discards session work (DESK-24) |
| `ab71030` | Record the review of Codex's 14:06 changes and the DATA-6/DATA-7 fixes |
| `99627c5` | Refuse unshared attachments on every cloud request and withhold turns derived from them (DATA-6, DATA-7; started by Codex) |
| `ae903ea` | Record the reviewed commits in the handover, status and roadmap |
| `c6ed738` | Add governance, privacy, security and packaging documents (Codex; threat model corrected, PACK-2) |
| `325aefa` | Size the local context window from measured token counts and never let Ollama truncate (INFE-1) |
| `90f4dac` | Harden ending the session when the studio window closes (DESK-23) |
| `56ee389` | Keep Live and Coding choices across pages and end the session when the window closes (Codex) |
| `ec4788b` | Treat the transcript as scoped evidence and stop hybrid fallback dropping attachments (Codex) |
| `070944a` | Learn steady background noise, watch only the analysed region and read capture permissions (Codex) |
| `ed61bf5` | Check the seccomp profile, pin the verifier image and reject vacuous tests (Codex) |
| `58e4a0f` | Preserve the verified responsive macOS studio redesign (Antigravity) |
| `03a1771` | Record the owner's on-screen check of the End-session dialog |
| `0d7d7c7` | Ask before "End session" discards the session's work (DESK-10) |
| `21f18f4` | Move inference settings into ProviderSettings with an injected key store (Phase 2) |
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
- **Isolated execution.** Untrusted code runs only in hardened, network-less containers. They run in the dedicated Colima `nexus` VM, and only after a check that the VM shares no host folder. Another Docker daemon is used only when the `nexus` socket is absent and a developer names that daemon's socket in `NEXUS_VERIFY_FALLBACK_SOCKET`; its host shares are reported but do not stop a run (VERI-3).
- **Storage.** Record payloads are encrypted with AES-GCM; the key is held in the Keychain.
- **Testing.** Live tests (Ollama, Docker) are opt-in through environment variables and kept in separate test cases from mocked tests.
- **Code style.** Existing code is not mass-reformatted. Code that is touched gets one statement per line.

## Remaining tasks

See [DEVELOPMENT_ROADMAP.md](DEVELOPMENT_ROADMAP.md). The next items in order:

1. Phase 2, continued: the owner's on-screen checks of the answer panel and of the DESK-R1 review card.
2. The owner clicks through every page and triggers the microphone and screen permission prompts once by hand, and the results are recorded.

## Known bugs (most important)

Compiled 2026-12-20 by Claude Code (written in on 2026-12-27, checked against `d46e9b1`) from PROJECT_AUDIT.md sections 7 and 8, this file's earlier table, Fixed list and review sections, DEVELOPMENT_ROADMAP.md (M3, Phases 4 and 12), PROJECT_STATUS.md, docs/ON_SCREEN_CHECKS.md, docs/THREAT_MODEL.md and the redaction benchmark results. Decisions marked "proposed" are the owner's to confirm. "Regression test fails on the parent commit" was not checked unless stated. Severity is that of what is still open. IDs that no source gave (OCR-LEAK, OLLAMA-PORT and the like) are short labels used here.

For the GAP-* rows: the figures are text-path results from benchmarks/results/2026-12-16-redaction.md (`ccfa669`, development split, descriptive; a gap's status is judged only on a held-out split). `ScreenPrivacy.swift` was last changed in `57abc0d` (2 lines) and before that in `ffc8f0b`; it was not read for this table.

On-screen checks that were never run (DESK-24.1–24.7, DESK-R1.2–R1.7, INFE-1.1–1.5, PANEL.2, 3, 4 and 6) are not defects and have no row. Running them is the owner's (docs/ON_SCREEN_CHECKS.md).

| ID | Severity | Summary | Status | Decision (proposed) | Evidence |
|---|---|---|---|---|---|
| OCR-LEAK | high | After the app's own Vision read, 396 of 11,429 scored covered span-renderings stayed visible (393 exposed, 3 partly), in 100 templates and 48 rows. The text path missed 0 of 2,880. | open | Investigate which renderings Vision misreads, then choose between a wider match and masking the whole line. Re-measure on the development split; held-out mode only with the owner's go-ahead. | `ebd9b12`, benchmarks/results/2026-12-17-redaction-ocr.md (rendered images, not captured frames). No fix commit. |
| INT-12 (with INFE-4) | high | `Prompt.redact`, also used for transcript evidence, has narrower patterns than screen redaction: it masked 589 of 2,880 covered spans and altered 464 of 2,025 ordinary items. | partly fixed | Fix: share one implementation with screen redaction (roadmap Phase 4), with tests in both directions. The owner decides whether the deferral ends now (open decision in the results file). | `ed8cc83` and `2e998c1` closed specific gaps; 2026-12-16 results, finding 5. The audit rated it low; high here, because it is the last filter before a cloud provider for typed text, profile, history and speech. |
| GAP-TWO-LINE-K8S, -PLIST | high | Two-line pairs (Kubernetes `name:`/`value:`, plist `<key>`/`<string>`) are not masked. | open | Deferred to the owner's M2 gap review. | 0/18 masked in each. |
| GAP-OCR-DIGIT-NAME, -SPLIT-NAME | high | Labels misread by OCR (`PASSW0RD`, `API_ KEY`) are not recognised. | open | Investigate a tolerant label match; measure its over-redaction first. | 0/18 in each. |
| GAP-LABEL-HI, GAP-PHONE-LABEL-HI | high | Non-English credential and phone labels are not recognised. Only Hindi is measured. | open | Deferred: the owner decides whether Hindi labels are added. Other languages were cut from the benchmark (owner, 2026-12-13) and stay unmeasured. | 0/18 in each; benchmarks/redaction/PROTOCOL.md. |
| GAP-POSITIONAL | high | Passwords passed as positional arguments (`mysqli_connect(…, "pw")`, `HTTPBasicAuth("u", "pw")`) are not masked. | open | Deferred: hard to tell from ordinary code; the owner decides. | 0/18. |
| GAP-CONNSTRING-PASSWORD | high | Connection-string `Password=…;` values are not masked by screen redaction. | open | Fix later: one candidate rule, after measuring its over-redaction. | 0/18 on the text path; 12/18 on screen-to-prompt. |
| GAP-XML-ELEMENT | high | Credentials in XML elements are not masked. | open | Deferred to the M2 gap review. | 0/24. |
| GAP-PEM-PGP, GAP-PEM-NODASH | high | PGP blocks and PEM blocks with non-dash headers are not masked. | open | Fix later: the shapes are specific, so the over-redaction risk is low. | 0/18 in each. |
| GAP-WEAK-PLAINWORD | high | Plain-word values for weak names (`secret: supersecretvalue`) are not masked. | open | Deferred: a trade-off with ordinary words; the owner decides. | 0/18. |
| GAP-ID-PAN, -SSN, -PASSPORT | high | PAN, SSN and passport numbers are not masked. | open | Fix later for PAN and SSN (fixed formats); a passport needs a label rule. The owner decides. | 0/18 in each. |
| GAP-BEARER-PLAIN | high | All-lowercase or all-digit Bearer values are not masked by screen redaction, so the screen preview shows them. | open | Investigate: add them to screen redaction so the preview and the prompt agree. | 0/18 on the text path. The prompt filter masks 18/18 on screen-to-prompt, which closes no gap. |
| GAP-* (23 others) | high | The benchmark's other known gaps: AADHAAR-UNGROUPED, six ASSIGN-* categories, CARD-19-GROUPED, DATALINE-CAPITALISED, EMAIL-MIXED-CASE, EMAIL-UNLISTED-ENDING, FLAG-ATTACHED, JWE, JWT-UNSECURED, PHONE-INTL-DOTS, QUERY-FRAGMENT, QUERY-NAMES, TOK-SLACK-OTHER, TOK-TELEGRAM-BARE, UPI-NAMED, URL-PASSWORD-RAW, WEBHOOK-DISCORD-VERSIONED, WEBHOOK-SLACK-WORKFLOW. | open | Deferred to the M2 gap review, one decision per category. | No known gap is masked on the text path; the only partial exposure is GAP-URL-PASSWORD-RAW/env-at (6 spans). Severities differ; most are credentials. |
| STO-2 | medium | The vault key is in the file-based login keychain, which Time Machine backs up. Backups made before `5ac7856` or before an erase hold both the database and its key. | open | Deferred until Developer ID signing exists (the data-protection keychain needs it). A migration must never replace an existing key (STO-1). Keep the limit stated in PRIVACY.md and the threat model. | `Credentials.swift` sets no `kSecUseDataProtectionKeychain`; docs/THREAT_MODEL.md. The audit rated it low, one source high. |
| DESK-R1 | medium | A spoken question was sent without review while the cloud switch called the transcript "reviewed". Fixed in code: a card reviews it before sending (`59f1c03`) and the one-click path is gone; step 7's checks are done (`c39b16e`–`af9e8ff`, 110 of 111 mutants caught). | partly fixed | The owner runs on-screen checks 2–7 (paused at the owner's request); close after. | Check 1 passed on screen (2026-12-08). SpokenQuestionReviewTests, SpokenQuestionWorkspaceTests, SpokenQuestionPromptTests. |
| CAPT-1 | medium | The speech gate can learn a steady voice as noise with ~100 ms packets. | open | Investigate with real audio under M4 before any fix; add a sustained-tone test. | Unmeasured. `SpeechGate` is unchanged since `070944a`; the M4 draft (`ffb8b98`) plans the measurement. |
| CAP-3 | medium | Non-steady background noise still holds the speech gate open, so an utterance ends only at the 40 s cap. Steady noise is learned. | partly fixed | Deferred with CAPT-1 until real-audio measurements exist. | `070944a`; CaptureTests.testSteadyNoiseSettlesAndSpeechReopensTheGate (synthetic levels). |
| CAP-4 | medium | Voice processing lowers other apps' audio, a video call included. Ducking is set to the minimum; the API cannot switch it off. | partly fixed | The owner listens once during a call with capture on; then close it or record it as a limit. | `070944a`; `duckingLevel: .min` in CaptureController.swift. No test. |
| CAP-5 | medium | Only the analysed region is hashed (`070944a`), and since `f16d78b` OCR is paced: a large change is read at the chosen rate, a small one backs off to 4 s, an identical frame is never read, and a frozen still keeps the frame read last (a copy since `01caf87`). Left: the `ScreenChannel` wiring (the rate hand-over, the recheck timer, cancel on close) is exercised by no test, and the thresholds, the OCR runs saved and the real-frame OCR cost are unmeasured on a real share. | partly fixed | Fixed in code; the constants are provisional (owner step 17). Measure on a real share with docs/CAPTURE.md's interactive check 9 and M4's measurements (performance, not safety). | `070944a`; `f16d78b`, `01caf87`. FrameChangeTests (16), OCRPacingTests (11) and PacedScreenReadingTests (8, real Vision reads of drawn frames) are real; 14 of 14 mutants caught (Process 30). CaptureTests.testVisionReadsOnlySelectedRegionAndMasksFrozenImage. No test of the region-only hash found. |
| CAP-8 | medium | The whole-transcript button is gone and the detector suggests the card's question line. Since `85f0006` `SpokenQuestionDetector` finds a Hindi question without "?" or a listed opening, Hinglish, question tags and English interview prompts, and is linear on long lines since `01caf87`. Left: no Apple Speech transcript has been run through it, a question asked by tone alone is missed, and the source lists other limits (a polite Hindi request without a listed word is missed; an exclamation such as "कितना अच्छा है" reads as a question). | partly fixed | Fixed in code for Hindi; the user can still tick a missed line by hand. Check with real Hindi and Hinglish speech in docs/CAPTURE.md's interactive check 2 and the review card's on-screen checks. | Button removed in `56ee389`; `dc3539f`, `59f1c03`; `85f0006`, `01caf87`. SpokenQuestionDetectorTests (17, real, both directions, with a hostile-input timing test); TranscriptLineTests.testTheEarlierQuestionCasesStillHold. |
| DESK-24 | medium | Close and quit ask first, with known gaps: a Dock Quit, logout or scripted quit during the question quits without asking again; `NSWindow.close()` from code does not ask; the close guard relies on non-public SwiftUI window setup seen only on macOS 27.3, and fails open. | partly fixed | The owner runs check 6 (logout, Part 5). Not fixed: the AppKit gaps stay documented limits, rechecked after each macOS update. | `40d85a1`; checks 1–5 and 7 pass (cases B–H owner-reported only). SessionExitTests, StudioCloseGuardTests, AppTerminationTests. |
| PANEL.5 | medium | Unknown whether NEXUS AI's own capture reads its own windows (answer panel, studio) in a shared display, which would feed earlier answers and transcript back as screen text. | unconfirmed | Investigate: the owner runs PANEL.5. If confirmed, keep its own windows out of its own analysis input only (M3), with ConcealmentPolicyTests green. | The picker leaves the app out of its list (`excludedBundleIDs`); no code was found that keeps its windows out of a shared display's frames. |
| PANEL.1–7 | medium | The answer panel's on-screen checks have no recorded result: the owner's PANEL.1 answers left no trace in the log. Never seen: activation, drawing over a full-screen Space, real screenshots, "Capture off" contrast in Dark. | unconfirmed | The owner runs Part 4 of docs/ON_SCREEN_CHECKS.md on a bundle built from `ae5fe67` or later. | Automated checks only (`be35f06`, `eae7c8f`, `5d93d96`). |
| OLLAMA-PORT | medium | The local Ollama endpoint is not authenticated. When Ollama is not running, any process running as the user can listen on its port and receive local and hybrid requests with their attachments, which need no cloud consent. | open | Deferred with the documented risk; consider checking the listener before sending (Phase 5). | docs/THREAT_MODEL.md, which also trusts code running as the user. No fix commit. |
| VAULT-INTEGRITY | medium | Integrity covers single records, not the table: rows can be deleted, or an older record restored, without detection. | open | Deferred: needs a table-level design; do it in the STO-5 migration. | docs/THREAT_MODEL.md. |
| OCR-NOT-FROZEN | medium | Each request attaches what the screen region reads at that moment, not a frozen text. | open | Investigate freezing the text at review time, as the spoken question is. | docs/THREAT_MODEL.md. |
| BENCH-ALT | medium | Screen redaction alters 15 ordinary templates (72 items) that Appendix A does not list; ORD-SSH-TARGET 42/108, likely through the email rule. | open | The owner decides: fix, or document in docs/CAPTURE.md (open decision in the results file). | `ccfa669`, 2026-12-16 results, finding 3. The BenchmarkRunTests gate records current behaviour only. |
| CLOUD-LIVE | medium | No cloud provider has ever been called. The cloud path, its consent and its scope are tested with mocks only. | unconfirmed | Deferred until the owner supplies a test key; then one opt-in live test with cloud consent on and off. | No key is configured (Outstanding dependencies). |
| S8-2 | medium | docs/STATUS.md describes a bundled, packaged and launched app in milestones 1–5 without saying which are done. | partly fixed | Add one status line per milestone that points to PROJECT_STATUS.md. | The bundle, DMG script and install guide now exist; docs/STATUS.md has no per-milestone status. |
| GAP-PHONE-NANP-BARE, -SPACED, GAP-PHONE-IN-55 | medium | US numbers without separators or a label, and unlabelled Indian 5-5 numbers, are not masked. | open | Deferred: a high false-positive risk on ordinary digits. | 0/18 in each. |
| GAP-EMAIL-OBFUSCATED | medium | Emails written as "name at domain dot com" are not masked. | open | Deferred: rare, and easy to over-redact. | 0/18 on the text and screen-to-prompt paths. |
| DESK-9 | medium | `ForEach($studio.caseRows)` with rows removed in place: a possible SwiftUI stale-index crash. | unconfirmed | Investigate on screen (add and remove rows quickly); close if there is no crash. | `CaseRow` is `Identifiable` and rows are removed by id, the safer form. No commit names DESK-9. |
| CAP-6 | low | Speech callbacks reach the decoder through unordered tasks, so a stale partial can rarely win. | open | Deferred (rare, cosmetic). When fixed: a per-segment sequence number, with a test. | SpeechStream.swift is unchanged since `070944a`. |
| CAP-7 | low | The gate opened on one loud packet, so typing started recognitions. A 35 ms onset is now required. | partly fixed | Deferred until real-audio measurements; recheck with real typing. | `070944a`; CaptureTests.testIsolatedKeystrokesNeverStartRecognition. |
| CAP-11 | low | The stream size is fixed at start and does not follow a resized source. | open | Deferred (roadmap Phase 4). | `CaptureController.beginScreen`. |
| CAP-12 | low | The latest frame stays in memory so the region can be re-cropped. | open | Not fixed: needed for re-cropping, and cleared when capture stops. | `latestBuffer` in CaptureController.swift. |
| CAP-13 | low | Raw screen-permission error text is shown; the permissions panel is read-only. | partly fixed | Deferred, with the permissions onboarding. | `070944a`, `56ee389`. No test. |
| CAP-14 | low | Audio packets are dropped silently when the consumer falls behind (a buffer of 8). | open | Deferred (roadmap). | `bufferingNewest` in SpeechStream.swift. |
| CAP-15 | low | A transcript trim edge case; the audit gives no detail. | unconfirmed | Close as unconfirmed unless the original audit output names it. | TranscriptLineTests.testTheTranscriptKeepsItsNewest16000Characters. |
| CAP-16 | low | No restart when the audio route changes: the microphone stops and the status says so. | partly fixed | Not fixed: capture starts only from a user action. | CaptureController.swift. No test. |
| INT-1 | low | The answer cache and definition matching never hit after the first turn, because history is included. | open | Not fixed for now; decide whether to keep the cache, which the app cannot turn off. | `Prompt.canonicalQuestion` requires an empty history. |
| INT-5 | low | A length stop is still raised as an error, though its message says the text is partial; the limit is configurable. | partly fixed | Not fixed, unless the owner wants it shown as a truncated, completed answer. | `325aefa`; LocalContextTests.testAnAnswerThatHitsTheLimitSaysSo. |
| INT-6 | low | A cloud stream that ends without `[DONE]` is treated as incomplete. | unconfirmed | Investigate with one real provider before changing anything (CLOUD-LIVE). | InferenceTests.testCloudStreamAndUnterminatedStream covers the strict case only. |
| INT-7 | low | Cloud error bodies are discarded, so the user sees only the status. | partly fixed | Deferred to provider reliability; then show a short, redacted excerpt. | Ollama's HTTP 400 body is read since `325aefa`. |
| INT-8 | low | No cloud retry, backoff or `Retry-After`. | partly fixed | Fixed in code in `6405a81` and `418894a`: up to 3 attempts for a lost connection before any response, 429, 502, 503 or 504; Retry-After up to 10 s; never after a 2xx or the first token. Left: never run against a real provider (CLOUD-LIVE). | `RetryPolicy.cloud`; CloudRetryPolicyTests (real), CloudRequestTests (mocked). |
| INT-9 | low | Routing picks models by file size only. | open | Deferred; the preferred-model setting is the workaround. | `LocalRouting` (shared with the UI since `25da6b1`). |
| INT-10 | low | Request timeouts are fixed constants. | open | Not fixed: the limits are reasoned and documented in docs/INFERENCE.md. | `InferenceEngine.makeSession`. |
| INT-11 | low | Prompt redaction also alters code in local-only prompts. | open | Decide with INT-12. Never weaken cloud redaction to fix it. | `Prompt.build`. |
| INT-13 | low | Endpoints with a query string are refused. | open | Not fixed: a query string can carry a credential. Say so in the docs. | ProviderSettingsTests.testSaveProviderRejectsAnythingButAFullHTTPSEndpoint. |
| INT-14 | low | The Ollama host was fixed to 127.0.0.1:11434. Since `8cd1b8f` the port is a setting (1024 to 65535, default 11434; a port chosen during an inventory read is read next since `01caf87`); the host stays 127.0.0.1. | partly fixed | Port fixed in code. The host is not changed on purpose: loopback only protects privacy, and another host would need consent and a label. Left: only the default port has been used with a real Ollama. Does not fix OLLAMA-PORT. | `OllamaEndpoint` (replaces `InferenceEngine.localBase`). OllamaEndpointValidationTests (6, real); OllamaEndpointRequestTests (8) and OllamaPortSettingTests (13), mocked. |
| INT-15 | low | An old Ollama that reports no capabilities can never receive an image. | open | Deferred; state the minimum Ollama version. | `ModelRecord.localChat`. |
| INT-16 | low | Benchmark "−1 values"; the bare `swiftc` part is fixed. | partly fixed | Investigate the −1 values at the next benchmark run. | `5a84e0c` (`--check`). |
| INT-17 | low | SSE lines that end in a bare CR are not parsed; the stream is rejected, not misread. | open | Deferred (rare). | `receiveLines` in Wire.swift. |
| INT-19 | low | The model inventory is fetched on every request. | open | Deferred: a small cost that avoids stale model names. | `InferenceEngine.localAnswer`. |
| INFE-5 | low | Hybrid does not fall back to the cloud when Ollama fails to load a model. | open | Not fixed for now: a wider fallback sends more to the cloud, so the owner decides. | `InferenceEngine.canFallback`. No test. |
| INFE-6 | low | The system prompt's rule against embedded instructions is weaker than the baseline's. | open | Investigate with a small injection test set, then strengthen the wording. | Recorded in `ec4788b`'s message; that sentence is unchanged since (`git log -S`). |
| INFE-7 | low | The hybrid test checks the route and the reply, not that the image is in the sent body. | open | Fix: assert the image in the request body. | InferenceTests.testHybridOnlyFallsBackForAvailabilityAndPreservesAttachments; its fixture does not record bodies. |
| VER-3 | low | A case that times out still says "The runner exceeded its time or output limit."; slow probes are fixed. | partly fixed | Not fixed: the wording is accurate for case timeouts. | `ed61bf5`. |
| VER-7 | low | A cancel-and-create race might orphan a container. | unconfirmed | Investigate with a live cancel test; the 30 s kill bounds the harm. | VerificationTests.testCancellationStopsClient checks the client only. |
| VER-8 | low | Every case recompiles in a new container. | open | Deferred: speed only. Keep one fresh container per untrusted run. | `CodeVerifier.verify`. |
| VER-9 | low | Socket discovery has no liveness check before selection. | partly fixed | Not fixed: the probe fails closed. | `4900336`; VerificationTests.testDaemonSelectionRequiresConsentForTheSpecificFallback. |
| VER-11 | low | SQL errors are reported as runtime errors. | open | Deferred (wording only). | runner.py exit 31; test_runner.py pins the mapping. |
| VER-12 | low | "Copy generated code to editor" drops the first line of an untagged multi-line fence. | open | Fix, with a view-model test of the extraction. | The same expression, run on its own (not in the app), keeps only `line2` of an untagged fence holding `line1` and `line2`. Coding page, SessionViews.swift. |
| STO-3 | low | Keychain prompts may follow each ad-hoc rebuild. Clicking Deny would leave history unreadable until allowed; STO-1 keeps the key. | unconfirmed | Investigate by hand with two builds in one account; otherwise defer to a signed build. | FIRST.1 (`874d6f8`) not run. The audit: uncertain. |
| STO-5 | low | No vault schema version or migration. | partly fixed | Fixed in code in `8418e17` and `418894a`: format 1 in `user_version`, format 0 upgraded in a transaction with every record unchanged, newer or write-protected vaults refused unchanged. Left: an on-screen upgrade record (criterion 14). | VaultFormatTests and VaultUpgradeTests (real). |
| STO-6 | low | The `day` column is plaintext and not authenticated. | open | Fix with STO-5 in one migration. | `Vault.put`. |
| STO-7 (with DESK-11) | low | The API key is looked up with the endpoint as typed, not as saved and trimmed. A new endpoint gets an empty key; no other endpoint's key is sent. | open | Fix now: use the saved, trimmed endpoint, with a test. | `AnswerSession.perform`; `ProviderSettings.saveProvider` trims. |
| STO-9 | low | Retention runs only when the history reloads (launch, picker change). | open | Deferred; an expiry after each save would close it. | `SavedData.reload`. |
| STO-10 | low | History shows at most 500 rows. | open | Not fixed: state the limit on the History page. | `Vault.sessions()`. |
| STO-12 | low | Folder mode 0700 is set only when the folder is created; the database file has no explicit mode. | partly fixed | Fix: correct an existing folder and set 0600 on the file, with a test (defence in depth). | `Vault.prepareDirectory`. |
| STO-17 | low | No file lock, so a second process could open the same database. | partly fixed | Not fixed: unlikely for a single-window app. | WorkspaceFlowTests.testConcurrentFirstOpensShareOneConnection (in process only). |
| DESK-7 | low | Streaming re-parses the whole answer on every update. | open | Deferred until a long answer is measured slow. | `FormattedAnswer`. |
| DESK-12 | low | The Performance page's OCR time is not observed, so it may not refresh. | open | Investigate on screen, then observe capture in that view. | `Workspace` forwards its child models and `frozenJPEG`, not `lastOCRMilliseconds`. |
| DESK-13 | low | A picker that does nothing; the audit names no control. | unconfirmed | Close as unconfirmed unless the original audit output names it. | No matching code or commit. |
| DESK-14 | low | Activation policy set too late or too early. | unconfirmed | Investigate only if a launch problem is seen; otherwise close. | `AppLifecycle.applicationDidFinishLaunching`. |
| DESK-15 | low | A Swift 6 isolation warning. | unconfirmed | Check the warning count in the next build log; close at 0. | Not built for this table. |
| DESK-16 | low | Type resolution in the highlighter. | unconfirmed | Close if the next build shows no issue. | `FormattedAnswer.highlight`. |
| DESK-19 | low | The answer path checks consent only for Live requests. | unconfirmed | Investigate which path the audit meant. | `Workspace.submit`. Capture consent is in the model since `f59b127`; cloud use has its own consent and scope. |
| DESK-R6 | low | StudioRenderTests detects a blank page only by PNG size, and is opt-in. | partly fixed | Not fixed: low value. | StudioRenderTests (over 10,000 bytes). |
| DESK-R1.1 | low | "Answer spoken question" looked less prominent than "Discard", perhaps because the window was inactive. | unconfirmed | Recheck with the window in front at the next sitting. | docs/ON_SCREEN_CHECKS.md, DESK-R1.1. |
| PANEL.7 | low | Since DESK-26, assistive apps probably cannot select text within a transcript line. | unconfirmed | Investigate in PANEL.7; then accept the trade-off or switch to visible text. | The DESK-26 entry below. |
| ROUTE-WORDING | low | While a model is chosen, the card reads "Streaming tokens from Selecting model". | open | Fix: drop the prefix while selecting, with a small test. | AnswerSession.swift and SessionViews.swift. The checklist calls it a known wording issue. |
| MOCK-FOCUS | low | The Mock studio's "Your response" box draws no focus ring. | open | Fix: a focus state and `wellFocusRing`, with a layout test. | `PromptEditor` in SessionViews.swift has no focus handling; docs/ON_SCREEN_CHECKS.md, Part 6. |
| POLISH-1 | low | Four deferred design items: secondary text about 3.9:1 in Light (an estimate); "still being heard" against "still being transcribed"; the Dashboard title and Stop or Cancel; a compact layout chosen by height. | open | Deferred: measure the contrast, then the owner decides. | "The polish pass and its review fixes". |
| AUDIO-RESTARTS | low | The voice-processing unit was torn down and reopened several times in a minute during check 5. | unconfirmed | Reproduce with no clicks and read the log (M3). | Possibly the owner's own clicks. |
| CPU-SPACE | low | About 30–40 % CPU while full screen on another Space, against about 3 %. | unconfirmed | Measure under M4 once its protocol is approved. | Seen once (2026-12-04). |
| OLLAMA-MEMORY | low | Each request keeps the model loaded for 5 minutes; an accidental answer loaded qwen3-coder:30b (about 18 GiB wired, 4.7 GiB swap). | open | The owner decides: a shorter `keep_alive`, or document the cost (M4 memory). | `keep_alive` "5m" in InferenceEngine.swift. |
| FIRST-PROMPTS | low | No macOS permission prompt has been seen from the bundle. Unknown: whether the system-audio usage string ever shows, and whether a single window captures that app's audio. | unconfirmed | Investigate in FIRST.1 and DESK-R1.1; change Info.plist only if a mismatch is seen. | The rest of DESK-3/CAP-9; "Remaining tasks", item 2. |
| S8-4 | low | docs/CAPTURE.md says an utterance ends "after about one second of quiet", which fails with non-steady noise (CAP-3). | partly fixed | Add "in steady noise" to the sentence. | `57abc0d` softened the claim. |
| S8-5 | low | docs/CAPTURE.md said question detection uses "final punctuation"; the code accepted "?" anywhere. Since `85f0006` the doc describes `SpokenQuestionDetector`, including "a question mark that ends a word", as the code does. | fixed | Corrected in `85f0006` (reworded again in `01caf87`). The row can move to the Fixed list. | docs/CAPTURE.md, "Question detection (`SpokenQuestionDetector`)…"; `SpokenQuestionCue.questionMark`. Documentation only, no test. |
| S8-6 | low | docs/CAPTURE.md says "Transcript labels use local language identification"; the labels name the source. | partly fixed | Reword: labels name the source; the language is detected separately. | `57abc0d` corrected the indicator claim. |
| S8-7 | low | docs/CAPTURE.md's heading "Interactive validation on the release build", though no release exists and the DMG carries no verifier image. | partly fixed | Say "development build" until a release exists. | docs/INSTALLATION.md, docs/releases/v1.0.0-dev.1.md. |
| S8-8 | low | docs/INFERENCE.md describes warm-up and disabling the cache; the app reaches neither. | open | Say "engine only" in the doc, or add the controls later. | No use of `warmUp` or `cacheEnabled` in Sources/NexusDesktop. |
| SBOM-1 | low | scripts/app-sbom.py hard-coded the version 1.0.0 and kept ", weak" in weak-linked library versions. | partly fixed | Fixed in code in `5bda22c` (version from Info.plist, annotations stripped, 22 mocked tests; its output matched `otool -L` on the 34a1b4d binary). Left: no build runs it and no SBOM ships; whether one does is the owner's decision. | DEVELOPMENT_ROADMAP.md, Phase 12; `5bda22c`. |
| DOCS-PRIVSEC | low | Small inaccuracies reported in PRIVACY.md and SECURITY.md. | unconfirmed | Investigate: check both against the code. | Codex review; NOTICE was fixed (`7839e14`) and the SBOM is SBOM-1. |
| RUNNER-PINS | low | Only the runner image's Debian base is pinned; compilers and runtimes install unpinned. | open | Deferred: pin them at the next image rebuild. | docs/THREAT_MODEL.md. |
| CARD-ROWS | low | About 3 % of rows of four 4-digit numbers pass the Luhn check and are hidden. | open | Not fixed: inherent to a Luhn rule; keep the warning in docs/CAPTURE.md. | 3,387 of 100,000 random rows (2026-12-16 results). |
| LINES-120 | low | 97 lines over 120 characters in Sources. | open | Deferred: reformat a file when it is substantially touched (CLAUDE.md). | Counted at `d46e9b1`. |

**Consent, saved data and cloud (release criterion 2).** No open item was found that lets capture start without consent: the model enforces it since `f59b127` (mocked tests; the on-screen re-check is the owner's). Three items could meet the other conditions. PANEL.5 (unconfirmed): if NEXUS AI reads its own windows, transcript lines and answers could reach a cloud provider as screen text when only screen text is shared, outside the per-source scope. OLLAMA-PORT (open): a process listening on the Ollama port gets local and hybrid requests with their attachments without cloud consent; it is not a cloud provider, and the threat model trusts code running as the user. STO-3 (unconfirmed): denying a Keychain prompt after a rebuild would leave saved history unreadable until allowed; nothing is deleted. Also: the cloud path's consent and scope are mock-tested only (CLOUD-LIVE), and STO-5 could make records unreadable only after a future format change. The redaction rows (OCR-LEAK, INT-12, GAP-*) send unmasked secrets only within the consent and scope the user gave, so they do not meet the criterion's wording, but they limit what the privacy claims may say.

Fixed:
- DESK-26 (an unfinished transcript line in the answer panel never told assistive apps it was still being heard) in `5d93d96`, with a regression test that reads the accessibility tree in process. Read in process, the line no longer offers assistive apps text selection, so they probably cannot select within it. Not checked with VoiceOver on screen (PANEL.7).
- STO-8 (erasing kept the API keys and provider settings) on 2026-12-20, in code only, with 11 mocked tests (DeleteEverythingTests) and 12 of 13 mutants caught: "Delete everything…" in Settings asks first, then ends the session, resets the provider and inference settings, deletes every stored API key (accounts starting `cloud-` under the app's Keychain service; the vault key is kept until the vault erase destroys it) and erases saved data. Its name, wording and button styling are provisional until the owner approves them. Unverified: `Credentials.deleteAllAPIKeys` against the real Keychain (the surviving mutant), and the dialog on screen.
- DESK-25 (the Session menu acted on the studio when it was minimised or on another Space) on 2026-12-19 in `25da6b1`: `StudioPresenter` brings the studio forward first. SessionMenuTests, 4 tests. Not checked on screen.
- M3's other smaller defects in `25da6b1`, not checked on screen: the close dialog's confirm button was red on red (SessionExitTests.testTheConfirmButtonsWordsHaveStandardContrast; removing the destructive style is provisional until the owner decides); an empty accessibility value on spoken-question lines (SpokenQuestionCardAccessibilityTests, 3 tests; VoiceOver not run, DESK-R1.6); the Dashboard and sidebar named the inventory's first model (ModelInUseTests, LocalRoutingTests).
- Capture consent was enforced only in the view (M3): enforced in the model in `f59b127`, with mocked CaptureConsentTests such as testEveryStartIsRefusedWithoutConsent. The on-screen re-check is the owner's.
- DESK-1 and DESK-2 (build) in Phase 1.1.
- DESK-3/CAP-9 (no bundle) in Phase 1.2, although a live permission prompt has not been observed yet (row FIRST-PROMPTS).
- CAP-1 (redaction) in Phase 1.4: the audited formats are masked on the text path (RedactionTests; benchmark 2,880 of 2,880 covered spans). The known remaining leaks are rows above: OCR-LEAK, INT-12 and GAP-*.
- STO-1 and DESK-8 (lost key, unreadable records) in Phase 1.4.
- STO-4 (erase) in Phase 1.4, for this Mac. See STO-2 for backups.
- DESK-6, INT-18 and DESK-20 (context and history scoped to their page) in Phase 1.4.
- CAP-2, CAP-17 and CAP-18 (over-redaction of numbers, `@` and Bearer prose) after Phase 1.4. Known gaps are in docs/CAPTURE.md; see rows BENCH-ALT and CARD-ROWS.
- DESK-4 (`busy` stuck after an early return in the save path) in Phase 2, with a regression test.
- DESK-10 (End session discarded work without asking) in `0d7d7c7`, with WorkspaceFacadeTests.testEndSessionAsksFirstAndClearsNothingUntilConfirmed.
- DESK-17 (a save error counted as a failed request) in `b3c0ddf`, with WorkspaceFlowTests.testFailedSaveIsReportedButNotCountedAsAFailedRequest.
- DESK-23 (closing the main window did not end the session) in Phase 2, with 4 tests (`56ee389`, `90f4dac`). Since DESK-24 (`40d85a1`), close and quit ask first when there is work.
- INT-2 and INFE-1 (no context window; then a budget that rejected 2 KB questions) in Phase 2, with 15 tests (`325aefa`).
- Codex's reviewed work (`ed61bf5`–`56ee389`):
  - fixed: VER-1, VER-5, VER-10, INT-3 (the transcript is sent as untrusted evidence), INT-4 in the hybrid fallback, DESK-5 and DESK-21
  - partly fixed: CAP-3, CAP-5 (only the region is hashed; the adaptive OCR rate and real-frame cost are open), CAP-7 and CAP-13 (rows above)
  - CAP-4: ducking is set to the minimum, not yet checked by ear (row above)
  - DESK-18: answers render as plain text, so links in model output are not clickable. Not checked on screen.
- Also in Codex's reviewed work: VER-4 (compiler output overflow reported as a limit) in `ed61bf5`, tested in `c5c582e` (test_compiler_diagnostics_are_drained_but_only_the_prefix_is_retained); CAP-10 (a pending picker or prompt could not be seen) in `070944a`, with CaptureTests.testStoppingDuringMicrophonePromptPreventsSpeechOrCapture (the match to the one-line audit entry is inferred).
- STO-11 (a weak vault test): VaultTests has 16 tests since `382bc02` and `5ac7856`, including testAuthenticatedPersistenceRetentionAndDeletion.
- PACK-2 and PACK-3 (false threat-model claims) in `c6ed738`.
- DATA-6 (the plain cloud route dropped unshared attachments) and DATA-7 (earlier turns repeated unshared content) in `99627c5`, with 6 mocked tests and 11 mutations.
- DESK-R3 (a reviewed image was dropped) and History's placeholder question in `a8e851d`, with SpokenQuestionWorkspaceTests.testTheReviewedImageTravelsWithTheSpokenQuestion and testHistoryKeepsTheReviewedQuestion.
- From Codex's reviewed work on 2026-12-03: VERI-1 (`c5c582e`), CRIT-1 (`e63193b`, mocked tests) and VERI-3 (`4900336`, verified live). VER-2 (the `nexus` VM mounted `$HOME`) is fixed with VERI-3 (`4900336`, `4bb8a5e`; VerificationTests.testTheDedicatedVMRunsNothingUnlessItSharesNoHostFolder).
- DOC-1 (NOTICE said no third-party notices file exists) in `7839e14`, with the owner's approval.
- On 2026-12-03, with mocked tests: CRIT-2 (a cloud host named "Ollama" was taken for the local model) in `76da13b`, DATA-9 (answers tagged with turns never sent) in `1163eb6`, DATA-8 (withheld turns not labelled) in `f7f7d7a` and DESK-22 (an unreadable profile replaced without asking) in `a9521a0`. TEST-1's untested cache and replay behaviour is covered since `006597a`.
- INFE-3 and DATA-1 (clipping could drop the newest question) in `9546b18` and `2519211`. Prompt redaction gaps (run-together tokens, tokens after non-Latin text, Bearer swallowing the next line, quadratic email matching) in `ed8cc83` and `2e998c1`.
- The answer panel's upheld review findings (an open review replaced, a stale route, a partial answer that looked finished) in `5103782`, with AnswerPanelTests.testShowReviewKeepsAnOpenReviewAndItsEdits, testALiveAnswerThatFailsBeforeChoosingAModelShowsNoRoute and testACancelledLiveAnswerIsMarkedUnfinished.
- No unit test covered quitting with only a transcript (docs/ON_SCREEN_CHECKS.md, check 5): `3923368` adds SessionExitTests.testTranscriptAloneAsksBeforeQuittingAndCancelKeepsIt (mocked). The checklist's sentence is now out of date.
- Documents and configuration, with no tests: STO-13 (LICENSE and NOTICE disagreed) in `57abc0d`; STO-14 and S8-11 (NOTICE and COPYRIGHT named missing files) in `c6ed738`, `57abc0d` and `7839e14`; STO-15 (`.gitignore`) in `c0a5e81`; STO-16 (no run script) in `6da4fe6`; S8-1 (a release report that did not exist) in `57abc0d`; S8-3, S8-9 and S8-10 (false claims about redaction, hybrid fallback and seccomp) with CAP-1, INT-4 and VER-1; the DMG's missing licence text and misleading name in `f73bda0`, checked by hand.
- Closed as not defects: VER-6 (refuted by the audit's second reviewer; all nine languages passed live on 2026-12-03); spoken questions not answered automatically, the old question line staying ticked, and Command-Return doing nothing with an empty question (the DESK-R1 design; checklist notes); the window frame at relaunch (DESK-24 check 7 passed).

## Outstanding dependencies and blockers

- **Apple Developer ID** (owner, paid). Needed for Developer ID signing and notarisation. Ad-hoc signing works without it.
- **Verifier runner image.** Built by Codex on 2026-11-30 (`core` at 09:20, `full` at 09:30), and still on the `nexus` VM. The live tests passed with it on 2026-12-03. A rebuild needs network access to Debian mirrors.
- **Cloud provider keys** (owner). None configured; only needed for live cloud tests.
- **GitHub remote.** `origin` is https://github.com/VineetBhatt-bit/NEXUS (public). Push only when the owner asks. Never force-push.

## Exact next steps (Phase 2, rest)

0. **Step by step:** [docs/ON_SCREEN_CHECKS.md](docs/ON_SCREEN_CHECKS.md) turns items 2 and 3 into 19 checks with exact steps and expected results, every quoted string checked against the code at `236420a`. It also notes where the handover's wording no longer matches the code: DESK-R1 check 5's warnings and refusal do not use the same words, and DESK-23 is now DESK-24 check 2. It also flags one possible bug for check 6: each line checkbox sets an accessibility value, which may stop VoiceOver from saying whether it is ticked. On 2026-12-08, Part 4 added 6 checks of the answer panel (PANEL.1–6), written against `5103782`, and logout moved to Part 5. On 2026-12-09, Part 4 gained a note on what tests now cover and PANEL.7 (VoiceOver and selecting a line), against `5d93d96`.
1. **The answer panel** (steps 1–4 are done, and the automated checks of 2026-12-09): the owner's seven on-screen checks, Part 4 of the checklist, on a bundle built from `ae5fe67` or later (PANEL.3 needs it; the other checks need `5d93d96` or later). `dist/` holds one built from `b2076e7` on 2026-12-09. macOS may ask again for capture permissions after a rebuild, because the build is signed ad hoc. Record the results here, and fix what they find, DESK-25 included if it shows. If the owner prefers VoiceOver users to keep selecting within a transcript line (PANEL.7 step 7 shows whether they lost it), replace the DESK-26 fix with visible text (see "Last completed task").
2. **DESK-R1, the rest** (steps 1–7 are done): check 1 passes (2026-12-08). Checks 2–7 of the review card are paused at the owner's request. Check 1 left three lines, all ticked, and check 2 step 4 needs an unticked one, so play more speech before check 2. Record the results here, and fix what they find.
3. **Owner checks on screen:** INFE-1 (Part 3 of the checklist), then DESK-24 check 6 (logout, Part 5) last. DESK-24 checks 1–5 and 7 and DESK-23 are done (see "DESK-24 on-screen checks 1–5 and 7").
4. **Not checked on screen, and needing setup:** the DESK-22 alert (needs a profile saved under another vault key) and the longer cloud route label (needs a cloud endpoint and key).
5. **Push only when the owner asks.** The owner asked on 2026-12-01 for verified commits to be pushed as separate contributions. Never force-push.
6. **The owner's plan after the polish pass:**
   - Step 3, the download page, is done and live at https://vineetbhatt-bit.github.io/NEXUS/. Vercel is not set up; see "The download page".
   - Step 4: the DMG is built and checked, and the owner approved publishing it. It is waiting for the owner's GitHub CLI sign-in; see "The development build, built and not yet published" for the exact commands.
   - Step 5: the next milestones, M1 to M6, agreed on 2026-12-12 and recorded in DEVELOPMENT_ROADMAP.md, "Next milestones". M1, seeing the built app working, comes first. Its preparation is done (2026-12-12): every quoted string was rechecked, the checklist gained Parts 6 to 8 (MOCK, FIRST, CODE), and the owner approved 22 release criteria (DEVELOPMENT_ROADMAP.md, Phase 12). Next are the owner's on-screen sittings with the checked development image, in the order the checklist's "Before you start" gives.
   - NEXUS AI stays free to use. The branding review in docs/BRANDING.md has not been done.

**Codex's branches.** Both are reviewed (see "Review of OpenAI Codex's unreviewed work (2026-12-03)"). Still on them, not taken: the spoken-question sheet (superseded), the capture hook and acceptance harness (a proposal until it can be built), the CI workflow (owner: not now), the universal build and SBOM, and the 2026-12-01 record. Keep both branches local (the owner confirmed this on 2026-12-04). They are not on GitHub; besides the main repository, `.claude/worktrees/codex-review/preserve` holds `9abbb8f` and the probe clones hold `629c605`. Codex returned before its stated limit date, so before it works again, agree with the owner which agent owns which files.

`docs/ASSIGNMENT-DRAFT.md` stays uncommitted at the owner's choice, until counsel has reviewed it.

**Local scratch.** The 49 clones under `.claude/worktrees/` back the review records, which cite their reflogs, branches, scripts and `dist/` files. Their build output was removed on 2026-12-04, and a build recreates it. Do not delete the clones themselves without checking those citations (see "Cleanup (2026-12-04)"). The refs `refs/archive/unreachable-2026-12-04/*` keep 21 superseded commits from `git gc`.

## Session log

| Date | Agent | Summary |
|---|---|---|
| 2026-11-29 | OpenAI Codex | Built the initial tree in parallel sub-sessions (about 10 minutes). Stopped before compiling the app or packaging. |
| 2026-11-29 | Claude Code | Audit. Commits `0a26599` (baseline), `c0a5e81` (.gitignore), `f7d2138` (Phase 0 documents), `4bd7e5c` (build fix), `6da4fe6` (app bundle), `c20ba1d` (live Ollama test, 3/3 passes), `6d031c5` (CAP-1 redaction rewrite, adversarially probed), `382bc02` (STO-1/DESK-8 lost-key refusal), `5ac7856` (STO-4 erase), `3f419a4` (DESK-6, Phase 1.4 complete), `ffc8f0b` (CAP-2/17/18: redaction no longer damages code; two adversarial rounds, about 3,800 probe lines), and the Phase 2 `Workspace` split (storage and answering models, 38 mocked tests, DESK-4 and erase races fixed, two review rounds, 25 mutations). |
| 2026-11-30 | Claude Code | `b3c0ddf` (Phase 2 part 1: storage and answering models; DESK-4 and erase races fixed), the Phase 2 part 2 coding model (`CodingSession`, 8 mocked tests, 10 mutations). |
| 2026-11-30 | Claude Code | AGPL-3.0-only adopted by the owner; pre-publication audit and fixes; README; GitHub's initial commit merged; first push to the public repository `VineetBhatt-bit/NEXUS`. |
| 2026-11-30 | Claude Code | Phase 2 part 3: mock interview model (`MockInterview`, 6 mocked tests, 12 mutations). Pushed later, up to `03a1771`. |
| 2026-11-30 | Claude Code | Phase 2 part 4: provider settings model (`ProviderSettings`, 11 mocked tests, 17 mutations); the `Workspace` split is complete. Pushed later, up to `03a1771`. |
| 2026-11-30 | Claude Code | DESK-10: "End session" asks first (4 mocked tests, 7 mutations); DESK-23 found (window close does not end the session). Pushed up to `03a1771`. |
| 2026-11-30 | Antigravity | Responsive Liquid Glass UI overhaul across `NexusDesktop` (`GlassComponents.swift`, `Dashboard.swift`, `NexusApp.swift`, `SessionViews.swift`, `LibraryPanel.swift`, `SettingsPanel.swift`); rebuilt and re-signed release `dist/NEXUS AI.app`; `NexusDesktopTests` 67/67 pass. Not pushed. |
| 2026-11-30 | OpenAI Codex | Left uncommitted: DESK-23 close observer, DESK-5/DESK-21 state, CAP-13 permissions panel, INT-2 budget, transcript context, verifier and packaging changes, governance documents. Built both runner images. Reviewed and committed by Claude Code (`ed61bf5`–`56ee389`, `c6ed738`). See "Review of Codex's work". |
| 2026-11-30 | Claude Code | DESK-23 reviewed and hardened (observer moved into `StudioWindow`, click-through, 3 more tests, 7 mutations). Suite 134 passed, 3 skipped. Committed in `90f4dac`. |
| 2026-11-30 | Claude Code | Reviewed Codex's uncommitted work (6 area reviewers, adversarial verification, critic; 46 findings kept). Fixed INFE-1: measured token counts and Ollama's truncation live, added `TokenEstimate`, `truncate`/`shift` off, 16K/4K defaults with Models pickers, hybrid fallback on overflow (15 tests, 25 mutations, independent review). Suite 149 passed, 3 skipped. Committed in `325aefa`. |
| 2026-11-30 | Claude Code | Committed the reviewed work in 7 commits (`ed61bf5`–`c6ed738`); each code commit was replayed, built and tested in a scratch clone first. Corrected docs/THREAT_MODEL.md (PACK-2, PACK-3; two independent checks). Found that both runner images exist. Not pushed. |
| 2026-11-30 | OpenAI Codex | At 14:06, uncommitted changes to four files: transcript refusal and newest-first clipping, cloud refusal of unshared attachments, per-turn sources, two opt-in live verifier tests. Ran the live container tests (all nine languages) and the latency benchmark in its own session; not reproduced. A recorded reply answered its two questions; its turn then stopped on a usage limit. |
| 2026-11-30 | Claude Code | Reviewed Codex's 14:06 changes (4 reviewers with adversarial verifiers, a probe, a scratch build): the transcript part broke "Answer spoken question" and 1 test, and the removed INFE-1 message failed another. Kept the DATA-6 and DATA-7 fixes, removed the transcript refusal, restored the INFE-1 message, added 6 mocked tests (11 mutations). Committed in `99627c5`. Suite 155 passed, 5 skipped. Not pushed. |
| 2026-11-30 | Claude Code | DESK-24: closing the studio window or quitting asks first when the session has work. Owner decision confirmed. Three designs and a judge; built in a scratch clone; 27 mocked tests; 29 mutations (28 caught, 1 equivalent); independent review (9 confirmed findings fixed or recorded). Suite 182 passed, 5 skipped. App bundle rebuilt. Committed in `40d85a1` after the owner's OK; not checked on screen. Not pushed. |
| 2026-12-01 | OpenAI Codex | 23:48–01:11: wrote its own spoken-question sheet, consent cancellation, VERI-3 start, a CI workflow, script changes and a live-run record (live Ollama test, full verifier and inference benchmark passed). Stopped on a usage limit. Uncommitted; kept as `629c605` on a local branch. |
| 2026-12-01 | Claude Code | Preserved Codex's batch on `codex/unreviewed-2026-12-01`. DESK-R1 step 1: newest-first transcript clipping and prompt redaction fixes, 21 unit tests, three review rounds (12, 16 and 4 confirmed findings), mutation check. Four code commits `ed8cc83`–`2519211`, each built and tested on its own, a test commit `87252b0` after a pre-push fact-check, and documents; pushed to GitHub. |
| 2026-12-01 | Claude Code | DESK-R1 steps 2–4: untrusted `spokenQuestion` field, transcript shrinks last with a route label, capture publishes its lines, and a pure review model. Two independent reviews (15 and 11 confirmed findings, fixed), mutation checks 41 of 41. Commits `7a79f50`–`e2a5f47`, each built and tested on its own; pushed to GitHub. |
| 2026-12-02 | Claude Code | DESK-R1 step 5: `Workspace` reviews and sends a spoken question, with the reviewed image and the reviewed question in history. 13 mocked tests, mutation check, independent review (4 confirmed test gaps, fixed). Commit `a8e851d`; pushed to GitHub. |
| 2026-12-02 | Claude Code | DESK-R1 step 6, with the owner's card choices: the review card on the Live page, the one-click path removed, the Settings and PRIVACY.md disclosure. 3 new mocked tests and 1 unit test, render check at 740 points, 19 of 19 mutants caught, independent review (18 confirmed findings; fixed, except the on-screen checks). Commits `e0a90e3`–`1214911`, each built and tested on its own; pushed to GitHub. Not checked on screen. |
| 2026-12-02 | Claude Code | DESK-R1 step 7: final mutation check of steps 1–6 (111 mutants, 110 caught; M2 survives, and a 10,800-prompt fuzz found it changes no prompt sent, only the token count in 4 refusals), an independent review (31 agents, resumed once after the usage limit; 12 findings upheld), six fixes and 14 new tests, mutants on the fixed code (33 of 38 caught: 23 from the review, 15 for the fixes; 5 survivors in pre-DESK-R1 cache, history-recording and Hybrid-label code, TEST-1), a redaction probe, a pre-push fact-check. A restart cleared the session's /tmp scratch; work moved to the git-ignored `.claude/worktrees/`. Commits `c39b16e`–`af9e8ff`, each built and tested on its own; pushed to GitHub. |
| 2026-12-03 | OpenAI Codex | Restored the Dec 1 live-run record (`benchmarks/results/2026-12-01-live-runs.md`, kept on `codex/unreviewed-2026-12-03`) from the preserved branch. Ollama and all nine verifier languages passed, three inference answers matched, and Qwen unloaded. Completed VERI-3 with explicit per-socket fallback consent and live host-share reporting (the nexus VM reported zero supported shares), then reran all nine languages. Added seven passing VERI-1 tests without changing the runner. Default Swift suite on `ef17bef` plus these edits: 273 passed, six skipped, zero failures. Built and mounted the arm64 development DMG, matched its LICENSE byte for byte and verified its SHA-256 and ad-hoc signature. Developer ID signing, notarization and the owner's on-screen DESK-R1 check remain pending. Changes are uncommitted. Review note by Claude Code (2026-12-03): VERI-3 was not complete (the build script still fell back silently, the share report did not gate the run, the documents were unchanged); the record was restored unchanged, with no newer runs; "zero supported shares" follows Codex's own `--mount none` restart of the VM. Preserved as `9abbb8f`; the reviewed parts landed in `c5c582e`–`bd23483`. |
| 2026-12-03 | Claude Code | Reviewed OpenAI Codex's two unreviewed batches (two read-only multi-agent reviews, 162 agents; builds and suites reproduced) and preserved the newest as `9abbb8f`. With the owner's four decisions, took VERI-1 (`c5c582e`), the packaging fixes (`f73bda0`), CRIT-1 (`e63193b`) and VERI-3 with a share check before running (`4900336`, `4bb8a5e`), VERI-1, CRIT-1 and VERI-3 each mutation-checked (10 of 10, 10 of 10 and 14 of 14 mutants caught), built and tested on its own; the packaging fixes have no tests and were checked by building, mounting and verifying a development DMG in a clean clone; all pushed. Reproduced the live verifier and Ollama runs on the current code (`bd23483`). The `nexus` VM was started for the live runs and stopped afterwards; the model was unloaded. |
| 2026-12-03 | Claude Code | With the owner's approval, pointed NOTICE to THIRD_PARTY_LICENSES.md (DOC-1, `7839e14`); the licence terms are unchanged. |
| 2026-12-03 | Claude Code | At the owner's request, corrected document lines that described fixed problems as open or misdescribed the code: the roadmap's NOTICE, packaging and notarisation items (`b7383a2`), CRIT-1 in the threat model (`cc0b5e6`), the fallback share report in the threat model and docs/VERIFICATION.md (`c830115`, wrong since `4bb8a5e`), and the isolated-execution decision in the handover. Also recorded the owner's decision to leave CI out (`b7383a2`), the measured verifier latency (`f7bd676`) and the missing rows of this commit list. Documents only. A fact-check against the code (32 agents) upheld 3 of 14 findings, and a re-check of the fixes narrowed the fallback wording once more; all fixed. |
| 2026-12-03 | Claude Code | At the owner's request ("fix everything"), closed CRIT-2 (`76da13b`), DATA-9 (`1163eb6`), DATA-8 (`f7f7d7a`), TEST-1 (`006597a`) and DESK-22 (`a9521a0`), each with mocked tests, a mutation check (28 mutants, all caught) and the full suite, then updated the threat model, docs/INFERENCE.md, the roadmap and the project status (`be743c2`, `f3a29b2`, `54f91fd`). All pushed. Not fixed: STO-2, CAPT-1 and CAP-3 (they need a signed build or real audio), and DESK-R1 (the owner's on-screen checks). |
| 2026-12-04 | Claude Code | At the owner's request, removed unnecessary things after verifying each: five pieces of dead code (`8f60a22`–`34bf835`), the benchmark broken since CRIT-2 fixed, with a compile-only check (`5a84e0c`), and a stale README sentence (`f40c13a`), each built, tested and pushed on its own. In the git-ignored scratch, scanned 49 clones and had an independent 3-agent check confirm it. Deleted only their build output (9.69 GB), keeping every clone, log, record and the 8 probe files found in build folders. Pinned 21 unprotected commits with local `refs/archive/` refs. A fresh clone of `main` built from source and passed (303 passed, 6 skipped, 0 failed). |
| 2026-12-04 to 2026-12-06 | Claude Code | Guided the owner through DESK-24 on-screen checks 1–5 and 7 and compared each with the macOS log: all pass, with check 4's cases B–H and parts of checks 2, 5 and 7 owner-reported only. Recorded the results in the checklist (`904156a`, `614aee6`) and the findings (low-contrast confirm button, CPU while full screen on another Space, audio input restarts, the unobvious spoken-question step). No code changed. |
| 2026-12-07 | OpenAI Codex | Rechecked `ba11f3e` and added one mocked regression for quitting with only a microphone transcript, cancelling, and ending the session. With `NEXUS_RENDER_STUDIO=1 ./scripts/swift.sh test`, 305 passed and five opted out. All five then passed across separate live runs. Nine Python runner tests passed. The local Qwen integration streamed an answer (12.74 s to first text from unloaded), and `scripts/benchmark-inference.sh 3` returned three exact answers (warm median 143.1 ms to first text). Confirmed Qwen unloaded. All 27 verifier tests passed with the full runner, latency and mount checks enabled. All nine languages passed, the VM reported no host shares, and the Python one-case median was 1017 ms over 25 runs. Restored the VM to stopped. The existing app signature, bundled licence and development DMG checksum verified. The owner’s DESK-R1 and INFE-1 on-screen checks and DESK-24 logout remain pending. No manual quit case was reclassified. |
| 2026-12-08 | Claude Code | Guided the owner through DESK-R1 on-screen check 1: pass; the owner then paused checks 2–7. At the owner's request, added a floating answer panel in five planned steps, declining a version hidden from screen capture (no-concealment rule): a source check that no window is hidden (`ad98717`), the panel window (`bb1922e`, 9 of 9 mutants) and its content (`5103782`, 14 of 15 mutants and one equivalent, although its message says 15), the last two each with an independent review, all three pushed, then the documents and Part 4 of the checklist. 23 panel tests pass with the opt-in ones; full suite 333 tests, 325 passed, 8 skipped, 0 failed. Not checked on screen yet. Codex's uncommitted row and test left untouched. |
| 2026-12-09 | Claude Code | At the owner's request ("Automate what's possible"), after the log showed no sign that PANEL.1's panel was ever opened, automated what can be checked of the answer panel without a person, in three approved steps: window tests (`be35f06`), accessibility tests of its text and buttons with the DESK-26 fix they found (`eae7c8f`, `5d93d96`), and this record. Steps 1 and 2 each had a mutation check, an independent review with rechecks, and the full suite (at the end 341 tests, 331 passed, 10 skipped, 0 failed); the record had a review. The three code commits are pushed. Rebuilt the app bundle from `b2076e7` for the Part 4 checks. Activation, clicks, other desktops, VoiceOver and a real relaunch still need the owner (PANEL.1–7). Codex's uncommitted row and test left untouched. |
| 2026-12-10 | Claude Code | At the owner's request, restyled the studio and the answer panel in the visible design language of smog-ai.com, without anything that hides the app from capture (`65f7cab`, `3e457bf`), added opt-in on-screen screenshots (`4cd93d0`) and a design note (`e868d15`). An independent review and a recheck upheld 28 findings, all fixed. Full suite 346 tests, 334 passed, 12 skipped, 0 failed. Owner decision: NEXUS AI stays free to use. Not yet seen on screen by a person. Codex's uncommitted row and test left untouched. |
| 2026-12-10 | Claude Code | Step 2 of the owner's plan: a multi-agent polish pass of every page (`b481cbd`–`43d4a09`) and its review fixes (`ec3ddfc`, `ae5fe67`, documents `d96bee2`), with model-routed reviews (Opus design, Sonnet regressions, Haiku conventions, Sonnet skeptics), and no screenshots, at the owner's request. New offscreen layout tests found one bug; 13 mutants caught. Full suite 354 tests, 342 passed, 12 skipped, 0 failed. Not seen on screen. Codex's uncommitted row and test left untouched. |
| 2026-12-10 | Claude Code | Step 3 of the owner's plan: a download page in `site/` (`24374f3`), written from cited repository facts and checked by model-routed reviewers (160 checks, 11 upheld findings fixed). Published, with the owner's approval, on GitHub Pages from a `gh-pages` branch: https://vineetbhatt-bit.github.io/NEXUS/, live files byte-identical to `site/`. No screenshots. Vercel not set up. Codex's uncommitted row and test left untouched. |
| 2026-12-10 to 2026-12-12 | Claude Code | Step 4 of the owner's plan: built the development DMG in a clean checkout of `46d2a97` and checked it (checksum, image, signature, contents, Gatekeeper's rejection, and the suite: 353 tests, 341 passed, 12 skipped). Wrote release notes, reviewed with 77 checks, in `docs/releases/v1.0.0-dev.1.md`. The owner approved publishing it as pre-release `v1.0.0-dev.1`, but the GitHub CLI sign-in failed, so nothing is tagged or published. Codex's uncommitted row and test left untouched. |
| 2026-12-12 | Claude Code | Step 5 of the owner's plan: next milestones M1–M6, proposed by three Opus planners (release readiness, measured quality, value to the learner), merged by an Opus judge and fact-checked by Sonnet (78 claims, 5 corrected). The owner agreed them, and they are recorded in DEVELOPMENT_ROADMAP.md; a second check of the recorded section tested 75 claims and upheld none. Codex's uncommitted row and test left untouched. |
| 2026-12-12 | Claude Code | M1 preparation, part 1: checked every string docs/ON_SCREEN_CHECKS.md quotes against the code at `6dd88c8`. A script matched 159 of 221 distinct strings. Eight Sonnet classifiers sorted the other 62: 42 built from templates, 12 inputs or examples, 5 the checklist's own words and 3 macOS text. Spot checks confirmed the riskiest. None was stale, so no check changed; the header records the date. Codex's uncommitted row and test left untouched. |
| 2026-12-12 | Claude Code | M1 preparation, part 2: Part 6 of docs/ON_SCREEN_CHECKS.md, six on-screen checks of the Mock studio (MOCK.1–6): a round, Next question and tracks, a stopped review, End session, the keyboard and VoiceOver. All 50 strings it quotes were matched to the code or classed as not app text. An independent Sonnet check of 60 statements upheld 5 findings, all fixed: check order, the missing focus ring on "Your response" (recorded as a known gap), VoiceOver order, plain-text feedback in the report, and the opt-in render tests. Codex's uncommitted row and test left untouched. |
| 2026-12-12 | Claude Code | M1 preparation, part 3: check A as Part 7 of docs/ON_SCREEN_CHECKS.md (FIRST.1), a first launch in a new standard account: copy the checked image and verify its checksum, record each permission prompt against packaging/Info.plist, confirm that nothing is created at launch, and record the first vault folder and Keychain item and any Keychain dialog. All 32 quoted strings accounted for. An independent Sonnet check of 28 statements upheld 6 findings, all fixed, including fast user switching instead of logging out and the checksum step. Codex's uncommitted row and test left untouched. |
| 2026-12-12 | Claude Code | M1 preparation, part 4: check B as Part 8 of docs/ON_SCREEN_CHECKS.md (CODE.1–3), the first run of the container path from the app: the refusal with the VM stopped, a passing run of the GCD exercise in the `nexus` VM, a wrong answer, a syntax error, a runtime error, an endless loop stopped by the 24-second CPU limit, a cancelled check, no containers left, and stopping the VM. All 35 quoted strings accounted for. An independent Sonnet check of 38 statements upheld 3 findings, all fixed, including the limit that stops an endless loop. Codex's uncommitted row and test left untouched. |
| 2026-12-12 | Claude Code | M1 preparation, part 5: drafted release criteria in DEVELOPMENT_ROADMAP.md, Phase 12 (22 criteria, each with how it is checked and where it stands, plus a floor for development pre-releases). An Opus completeness critic and a Sonnet fact-checker upheld 18 findings, all applied after spot checks; one unsupported claim (about SECURITY.md) was left out. Not yet approved by the owner. Codex's uncommitted row and test left untouched. |
| 2026-12-12 | Claude Code | The owner approved the 22 release criteria ("Approve them"). DEVELOPMENT_ROADMAP.md marks them approved, and PROJECT_STATUS.md measures "Not releasable" against them: two met for the development image, each with an exception, two partly met, the rest not met. M1's preparation is complete. Codex's uncommitted row and test left untouched. |
| 2026-12-12 | Claude Code | M2, step 1: the redaction benchmark's protocol, benchmarks/redaction/PROTOCOL.md (version 1), committed before any corpus or scoring exists. It defines the paths, spans, outcomes, metrics, statistics, categories, corpus rules, held-out independence, OCR rendering, the gate and the reporting. Reviewed before commit: an Opus methods critic and a Sonnet fact-checker upheld 24 findings, and a consistency check of the rewrite upheld 8 more; all applied. Owner decisions pending: who writes the held-out split, the privacy default for it, and the size targets. Codex's uncommitted row and test left untouched. |
| 2026-12-12 | Claude Code | The owner chose an agent session to write the redaction benchmark's held-out split ("An agent session"). Recorded in the protocol's decisions: it works outside this repository, starts only after Appendix A and the template-format specification are committed, and its model and transcript are recorded. The privacy default and the size targets are still to be confirmed. Codex's uncommitted row and test left untouched. |
| 2026-12-12 | Claude Code | M2, step 2: Appendix A of the redaction protocol: 71 covered categories (24 with bare and assigned rows), 56 known gaps, 23 ordinary, 3 policy-dependent and 6 OTHER shapes, each with its exact form, span boundary, target and public source, plus the assignment rule's names and values. Three Sonnet readers mapped the 55 rules and Opus drafted it. 181 examples, one per category, were run through ScreenPrivacy.redact in a temporary, uncommitted probe: 180 matched, and the one false gap was removed. A completeness reader's points were confirmed by 19 more runs and applied. docs/CAPTURE.md gains the 23 gaps found in mapping and one over-redaction (`var password: String?` is hidden). Owner confirmations listed in the appendix. Codex's uncommitted row and test left untouched. |
| 2026-12-12 | Claude Code | M2, step 3: the template-format specification that the protocol names, benchmarks/redaction/TEMPLATE_FORMAT.md. It covers files and fields, span markers and category tags, the placeholder classes (character, number, JWT/JWE, EMAIL, PHONE, CARD, Aadhaar, IBAN, SSN and others), recipes, three kinds of template, seeded generation with one SplitMix64 stream per item, seven item checks, errors and reports, the corpus-hash serialisation, the project-source fixture and the skeleton. Testing: an implementer read and a held-out-writer read (51 agents, a skeptic per finding) upheld 41 findings, all applied; a re-check (17 agents) found 39 resolved, 2 partly resolved, and 25 new findings, all applied; a last check (4 agents) confirmed 40 of 41 fixes (the 41st, a hex-value warning, was refuted as no longer needed) and 5 small contradictions, applied. Three form claims were confirmed by running ScreenPrivacy.redact in a temporary, uncommitted probe: gap label items stay kept with or without a space after the separator; `+49 301 2345` is masked and `+ 49 301 2345` is not; only an email's last label decides mixed case. PROTOCOL.md gains a dated "Clarified before any corpus" list of the matching fixes, and its last two 78-name counts become 70. No generator, corpus or result exists yet. Codex's uncommitted row and test left untouched. |
| 2026-12-13 | Claude Code | M2, generator step 1 of 5 (the owner's "Yes, step 1"): the template reader, in a new test target, RedactionBenchmarkTests (Tests/RedactionBenchmarkTests/Generator). It reads a template file and checks every rule that needs no generated value: the file and line rules, a strict JSON reader that reports duplicate keys, the fields, the item markup and CHOICE, each class's arguments, the span rules of each kind of template, tags, and where EMAIL and PHONE may stand. Category, email-ending and OTHER lists are checked against PROTOCOL.md's Appendix A, and the format's 17 examples against the reader. 77 unit tests on synthetic templates; 1 is skipped on purpose: an unknown IBAN country is not rejected yet, because the IBAN table needs the SWIFT IBAN Registry, which comes with step 2. An independent review (4 readers, a skeptic each) upheld 29 findings, among them a crash on an overflowing CARD group list, canonical-equivalence matching of category IDs (a Kelvin-sign K passed) and errors hidden behind earlier ones; all were fixed with regression tests. A confirmation pass found 25 of them fixed, 3 deferred as recorded, 1 partly fixed and 9 new small faults, all then fixed with tests. Those last fixes were checked by the tests only, not by a further review. Full suite: 431 tests, 0 failures, 13 skipped. Codex's uncommitted row and test left untouched. Next: generator step 2, random draws and the value classes. |
| 2026-12-13 | Claude Code | M2, generator step 2 of 5 (the owner's "Yes, step 2"): the random draws and value classes, in Tests/RedactionBenchmarkTests/Generator. SplitMix64 is checked against reference values recomputed in Python; each item's stream is seeded as the format says, checked against vectors computed in Python. The word list has 233 words, and Luhn, Verhoeff (its tables checked against the dihedral group D5) and MOD 97-10 are tested against published examples. Every class is drawn: characters, G, W, WORDS, NUM, JWT and JWE (from random bytes, so the base64url is canonical), EMAIL, 13 PHONE formats with their heads and styles, 10 CARD networks, AADHAAR, UAN, PAN, SSN, PASSPORT:IN and CHOICE. A pin test hashes every class's output for fixed streams. An independent review (3 reviewers, a skeptic each) upheld 24 findings, and all were fixed. Four were drawn values that fell inside covered forms, so a gap item would have been masked: INTL-DOTS reading as NXX.NXX.XXXX; SSN areas 001-009 reading as 00 numbers; a 19-digit card whose tail read as a UK number; and a bare Aadhaar starting 91 and 6-9. All four were confirmed by a temporary, uncommitted probe of ScreenPrivacy.redact. A fifth let G hold token markers such as AKIA, which item check 3 rejects; most of the rest strengthened the tests. TEMPLATE_FORMAT.md and Appendix A rows changed to match, recorded in PROTOCOL.md's clarification list. IBAN is not done: SWIFT refuses scripted downloads (HTTP 403), so the owner downloads the IBAN Registry TXT; the table stays empty and the IBAN test skipped until then. Full suite: 468 tests, 0 failures, 13 skipped. Codex's uncommitted row and test left untouched. |
| 2026-12-13 | Claude Code | M2, generator step 3 of 5 (the owner's "Yes, step 3"): the item checks, generation, reports and corpus hash, in Tests/RedactionBenchmarkTests/Generator (ItemBuilder, ItemChecks, Labels, Skeleton, CorpusGenerator, Fixture). The seven item checks are written from TEMPLATE_FORMAT.md and Appendix A, never from the redaction code. Each failed attempt is counted under its first failing check; an item that fails 20 attempts is an error; and a corpus with any error, in the templates, the fixture or generation, keeps no item and no hash. The reports give targets for every Appendix A category and row (absent ones included), duplicate skeletons, email shares, North American counts, unindented ordinary categories and the held-out overlap skip. Two hashes of fixed items, and two generated corpora (one with redraws, one with several placeholders per item), match an independent Python implementation. An independent review (3 reviewers, a skeptic each) upheld 39 findings and refuted 2. All were fixed, and a confirmation pass (3 Sonnet checkers) found 33 fixed and 6 partly fixed, which were then finished: the email-shape check is now a linear scan; the email, IBAN and camel-case checks agree with independent oracles on 45,000 fixed random values (two mutants were caught); long values are checked quickly; and the draw-failure path is tested. An unknown IBAN country is now a reader error. While the table is empty, every IBAN template is refused, until the owner supplies the SWIFT IBAN Registry TXT. TEMPLATE_FORMAT.md gained six clarifications, recorded in PROTOCOL.md's list; no protocol rule changed. Full suite: 531 tests, 0 failures, 12 skipped. Codex's uncommitted row and test left untouched. |
| 2026-12-13 | Claude Code | M2, generator step 4, first part (the owner's "Yes, step 4" and "Yes, record them"): recorded the owner's decisions in benchmarks/redaction/PROTOCOL.md before any template was written. Confirmed: the size targets (decision 3); held-out templates stay private until retired (decision 2); the covered target applies to each token, webhook and PEM row; the 3 % reading; and the free substitutes for the paid ISO standards (the SWIFT IBAN Registry and public Luhn and MOD 97-10 descriptions). The owner kept Hindi as the one non-English label-gap language, so 13 known gaps were removed (GAP-LABEL-DE/ES/FR/PT/ZH/JA/RU and GAP-PHONE-LABEL-DE/ES/FR/PT/JA/RU). That leaves 43 known gaps, so the development split needs at least 129 known-gap templates, 475 covered templates and 1,000 ordinary items. The covered PII-PHONE-LABEL-DE and -ZH stay. The dropped languages are recorded as unmeasured. The generator's category list, the IN-55 rule and the tests changed to match, with a test that the dropped IDs are now unknown categories. A Sonnet consistency check found one wrong claim (that Hindi was the only non-English label language measured), a conditional left on the ISO decision, a missing note on why a pre-corpus change stays inside version 1, and a stale count in DEVELOPMENT_ROADMAP.md. All were fixed. Full suite: 532 tests, 0 failures, 12 skipped. Codex's uncommitted row and test left untouched. Next: the template-writing batches; PII-IBAN waits for the SWIFT registry file. |
| 2026-12-13 | Claude Code | M2, generator step 4, batch 1 of 4 (the owner's "Yes, first batch"): benchmarks/redaction/dev-templates.jsonl now holds 240 development templates for the 24 token, webhook and PEM categories, 5 bare and 5 assigned per category, which make 1,440 items. Every row meets its target of 5 templates and 30 spans, with no duplicate skeletons. Eight Opus writers worked from TEMPLATE_FORMAT.md and Appendix A only, never the redaction code, and a Sonnet reviewer checked each group; it upheld one near-duplicate, which was replaced. An added check, written from Appendix A's forms (.claude/worktrees/m2-batch1/tools/overlap.py, git-ignored), found no S or K assignment name. It found three bare items whose token also sat in a CRED-FLAG or CRED-SPACED form (a Vault login table, and 'client secret GOCSPX-…' twice). They were rewritten, so that only the token rule covers each span. Ten PEM-PRIVATE-CUT sources that read 'As PEM-PRIVATE' were resolved to the documents it names. New DevelopmentTemplateTests reads the file (or a draft named by NEXUS_TEMPLATE_FILE), generates it under seeds 1 to 3 with no error, asserts every written row meets its target, and prints the report. Full suite: 534 tests, 0 failures, 12 skipped. Codex's uncommitted row and test left untouched. Next: batch 2, the other 47 covered categories; PII-IBAN waits for the SWIFT registry file. |
| 2026-12-14 | Claude Code | M2, generator step 4, batch 2 of 4 (the owner's "Yes, batch 2"; a usage limit and a session end interrupted it, and it was resumed): benchmarks/redaction/dev-templates.jsonl gains 230 templates, 5 for each of 46 covered categories (credentials, assignments and personal data). PII-IBAN waits for the SWIFT registry file. The file now holds 470 templates, which make 2,820 items. Every category and row meets its target, and the upper-case email share is 4 of 10. Twelve Opus writers worked from TEMPLATE_FORMAT.md and Appendix A only, and a Sonnet reviewer checked each group. Three findings were upheld and fixed: two near-duplicates, and an Aadhaar layout that could partly read as a 00 number. The overlap check (now .claude/worktrees/m2-batch1/tools/overlap3.py, git-ignored) models Appendix A's names, value classes and decision. It flags no span covered by a second form in any of the 470 templates, and finds every ASSIGN line hidden by a name of the kind its row needs. Its earlier version had misread CRED-FLAG as not needing a leading dash, which line 158 shows it does. That misreading had made two batch-1 rewrites unnecessary, though both replacements are valid, and had pushed writers away from natural forms. Four templates were then restored or widened: CRED-SPACED's PostgreSQL value, CRED-FLAG's '=' branch with an S word, a CRED-QUERY S name, and ASSIGN-HEADER's Token scheme. Stale notes were corrected. Appendix A's wording was clarified, as checked against the cited lines, and recorded in PROTOCOL.md's list: CRED-FLAG needs a '-' or '--', and CRED-SQL-IDENTIFIED-BY, PII-BANK-ACCOUNT and PII-ACCOUNT-NO match in any case. Known limits, each recorded in a template note: three PII layouts (single-space cards and spaced Aadhaar) can sometimes be partly covered by a phone form; PII-UPI-MOBILE uses 1-5 starts to keep line 206 out; and the PHONE:LABEL grouped and plus styles are not used because other phone forms also cover them. DevelopmentTemplateTests now also asserts the upper-case email share. Full suite: 534 tests, 0 failures, 12 skipped. Codex's uncommitted row and test left untouched. Next: batch 3, the 43 known gaps. |
| 2026-12-14 | Claude Code | M2, generator step 4, batch 3 of 4 (the owner's "Yes, batch 3"; a session end interrupted the first run, and it was resumed): benchmarks/redaction/dev-templates.jsonl gains 129 known-gap templates, 3 for each of the 43 known gaps, in Appendix A's known-gap order. The file now holds 599 templates, which make 3,594 items, and every category and row meets its target. Eleven Opus writers worked from TEMPLATE_FORMAT.md and Appendix A only, and a Sonnet reviewer checked each group. Two of its three findings were applied: GAP-URL-PASSWORD-RAW now also has the raw '@' variant, which the row says is partly hidden, and a note's length was corrected. One was rejected: GAP-TOK-SLACK-OTHER keeps xoxe-, the only prefix its sources document. Four independent Opus readers, grouped differently from the writers, an Opus audit of the checking tool and a Haiku check of notes against items followed, each verified by a Sonnet skeptic. They upheld three template findings and two false notes, all fixed: a .properties passphrase template that GAP-ASSIGN-IDENT-VALUE also explained became a Markdown note (U-DATA), a Discord log line now answers 200 OK to wait=true, and three notes were corrected. The checking tool, now .claude/worktrees/m2-batch1/tools/overlap7.py (git-ignored), models every covered form of Appendix A. The writers found three blind spots in overlap4 (CRED-SPACED consumed the next word, Bearer values were not tested against the hiding condition, WORDS rendered as characters). The audit found 21 more differences (no card, Aadhaar, IBAN or labelled-number forms; too few CHOICE, NUM and PHONE renderings; over-flags), and the Sonnet verification found 3 more. All are fixed and self-tested in both directions. The tool flags none of the 599 templates, with every combination checked. Appendix A's wording was clarified and checked twice by Sonnet: two references to notes that never existed, GAP-OCR-DIGIT-NAME's digit sentence, what the assignment rule implies for GAP-QUERY-NAMES and GAP-QUERY-FRAGMENT, and what 'no label' means in three rows. No form changed. For the owner: a complete presigned URL is hidden through its credential parameter, so GAP-QUERY-NAMES measures a signature shown without one; item check 4 does not test account, bank-account or UAN labels, which only the overlap tool checks. Full suite: 534 tests, 0 failures, 12 skipped. Codex's uncommitted row and test left untouched. Next: batch 4, the ordinary items (at least 1,000) and the 3 policy categories; PII-IBAN waits for the SWIFT registry file. |
| 2026-12-15 | Claude Code | M2, generator step 4, batch 4 of 4 (the owner's "Yes, batch 4"): benchmarks/redaction/dev-templates.jsonl gains 404 templates: 384 for the 23 ordinary categories (12 to 23 per category, 58 to 132 items each, 2,025 ordinary items in all against the 1,000 required, each category with an indented item) and 20 policy templates. The protocol sets no policy target, so POL-EXAMPLE-EMAIL and POL-CARD-ROW-LIKE have 5 each and POL-EXAMPLE-PHONE has 10, one for each covered phone form. The file now holds 1,003 templates, which make 5,739 items, and every one of the 163 category and row targets is met. Ten Opus writers worked from TEMPLATE_FORMAT.md and Appendix A only. Ordinary items were written as they occur, neither seeking nor avoiding what the code would alter, and the overlap tool was not used to shape them. A Sonnet reviewer and an Opus fixer per group followed (near-duplicates, contradictory draws, two quoted paths outside ORD-CRED-PATH's form). Eight independent Opus readers and a Haiku note check, each verified by a Sonnet skeptic, raised 47 more findings: 42 upheld, 4 uncertain and 1 refuted. All but the refuted one were applied by Opus fixers, re-verified by Sonnet and finished by a second Opus pass, and a last Sonnet check confirmed the twelve templates changed last. Most findings were values drawn independently that contradicted each other, untrue facts, invalid syntax and wrong command output. Four new sources were set to the row's exact text. DevelopmentTemplateTests now also asserts an indented item in each written ordinary category and, once all are written, at least 1,000 ordinary items, and its report prints both. Checks: the source column matches all 1,003; overlap7 flags none of the secret and policy templates. A descriptive scan, not used to change any item, finds 34 ordinary templates that can produce text a covered form of Appendix A would alter, mostly ssh targets in the email form, typed declarations and card-shaped rows (item check 4 redraws any row that would pass). Kept on purpose: three POL-CARD-ROW-LIKE rows use one space, so in about 1 draw in 10 their last 12 digits also fit a phone form, as in PII-CARD-4X4; each has a note, and a generator rule could exclude it. Full suite: 534 tests, 0 failures, 12 skipped. Codex's uncommitted row and test left untouched. Next: generator step 5, the corpus version and fixture, with the owner's review of each fixture line; PII-IBAN waits for the SWIFT registry file. |
| 2026-12-15 | Claude Code | M2, generator step 5, first part (the owner's "Yes, Step 5", the owner's choices of a 300-line fixture, version 1 after the IBAN templates, and the probe first, and "All 300 approved"): benchmarks/redaction/source-fixture.txt holds 300 lines from Sources/ at 398e2fc. Every Swift line there that is not empty or only spaces and tabs was ranked by the SHA-256 of nexus-redaction-fixture-v1|<path>|<line number>. Haiku and Sonnet screened the first 360 candidates independently and agreed on one drop, a comment holding scheme://user@host. The first 300 kept lines are stored in path and line order, and the owner reviewed and approved each one. A Sonnet check re-derived the file from the rule byte for byte. New test testTheProjectSourceFixtureReadsAndGeneratesCleanly reads it with the generator's reader and generates the development corpus with it; it fails on a fixture with a blank line. Before any hash, a temporary probe (not kept; a copy is in the git-ignored .claude/worktrees/m2-step5/) ran the development items through ScreenPrivacy.redact under seeds 1 to 3. It found no template outside its form: every covered span was masked, and every known-gap span stayed visible apart from GAP-URL-PASSWORD-RAW's raw '@' variant, which its row says is partly hidden. Example-line emails and phones were kept. About 5 % of ordinary items (306 of 6,075) were altered, mostly ssh targets, typed credential declarations and placeholders after flags, all in Appendix A's list of false-alteration sources. No template was changed because of them; this is not a benchmark result. PROTOCOL.md records the decisions and the probe. Full suite: 535 tests, 0 failures, 12 skipped. Codex's uncommitted row and test left untouched. Next: the owner downloads "IBAN Registry (TXT)" from SWIFT; then the IBAN table, the PII-IBAN templates, and the rest of step 5: the development seed, the first corpus hash and the default-run hash test. |
| 2026-12-16 | Claude Code | M2, IBAN table, step 2 of 5 (the owner's "Use another source", "Yes, step 1" and "Yes, step 2"): the owner could not get SWIFT's IBAN Registry file, so the IBAN table will be filled from python-stdnum's stdnum/iban.dat at 6070c60 (2026-01-04, LGPL-2.1-or-later), whose header says it was generated from SWIFT's iban-registry-v101.txt. Step 1, with no project change: downloaded that file, php-iban's registry.txt at f68c3f7 and Apache Commons Validator's IBANValidator.java at 4098f0c into the git-ignored .claude/worktrees/m2-iban/sources/ (SHA-256 recorded in step1-report.md there) and compared every country; independent Sonnet and Haiku scripts agreed: the same 89 countries, 87 identical, and Brazil and Honduras differing in php-iban only, both from its pull request 169 of 2026-12-13. The owner kept release 101 as is. Step 2: PROTOCOL.md records the decision, notes it on decision 4 of 2026-12-13, updates the held-out writer's documents and adds a limitation; TEMPLATE_FORMAT.md's IBAN:CC row and IBAN spread recipe name the file and give the length rule. An Opus critic and a Sonnet fact-checker, each with a skeptic, upheld 6 findings (5 refuted), all applied; a Sonnet recheck found 3 more wording fixes, applied. The commit date and licence were confirmed on GitHub. RedactionBenchmarkTests: 181 tests, 0 failures; the full suite was not run for this documentation-only change. Codex's uncommitted row and test left untouched. Next: step 3, fill IbanTable.swift from the file with tests and a THIRD_PARTY_LICENSES.md entry; then the PII-IBAN templates, and the development seed, first corpus hash and hash test. |
| 2026-12-16 | Claude Code | M2, IBAN table, step 3 of 5 (the owner's "Yes, step 3"): IbanTable.swift now holds the 89 countries of python-stdnum's stdnum/iban.dat at 6070c60 (release 101 by its header), in the file's order, generated by a script that also checked every length against Apache Commons Validator's. It names the file, commit and release. New IbanTableTests pin a SHA-256 of the codes and patterns computed from the file, the count, order, lengths (NO 15 shortest, RU 33 longest, last groups 13/23/20/33) and five hand-copied entries; an opt-in test (NEXUS_IBAN_SOURCE=<path to the file>) compares the table with the file line by line and passed on the downloaded copy. The empty-table branches of three tests became filled-table checks: every country draws valid IBANs, and a German IBAN goes through generation as one whole span. THIRD_PARTY_LICENSES.md lists the data (LGPL-2.1-or-later). A mutation check caught 13 of 13 mutants after two test gaps were closed (alphanumeric positions drawn from one alphabet only; empty groups hidden by split). An Opus code review and a Sonnet data check, each with a skeptic, upheld 4 findings, all applied (one optional PROTOCOL.md wording point was left), and a Sonnet recheck confirmed them. Full suite: 543 tests, 13 skipped, 0 failures, with Codex's uncommitted test in the folder. Codex's uncommitted row and test left untouched. Next: step 4, the 5 PII-IBAN templates; then step 5, the development seed, first corpus hash and hash test. |
| 2026-12-16 | Claude Code | M2, IBAN table, step 4 of 5 (the owner's "Yes, step 4"): benchmarks/redaction/dev-templates.jsonl gains the 5 PII-IBAN templates (30 spans), after PII-AADHAAR-LABELLED as in Appendix A: an invoice footer (KW, 30 characters, spaced), a support chat (GI, 23, spaced), a CSV row (NO, 15, the shortest, bare), a log line (RU, 33, the longest, bare) and a German letter (LU, 20, spaced), so last groups of 1 to 4 are covered. The file now holds 1,008 templates, which make 5,769 items, and every category with templates meets its target. Written by Opus from TEMPLATE_FORMAT.md and Appendix A only; a Sonnet review and an Opus adversarial check found no problem. The overlap tool became overlap8 (all 89 table countries instead of 12 samples; same output as overlap7 on the old file), and a new random-draw probe (git-ignored .claude/worktrees/m2-iban/tools/) runs its judge on random IBANs: spaced NO, RU, NL and MT fall into phone forms, so NO and RU are bare and NL and MT were replaced. At 100,000 draws KW and GI showed no other form; LU's spaced form showed PII-PHONE-INTL-00 on two digit groups in 7 draws, never the whole span, which its note records. Source check 0 mismatches, overlap8 flagged 0, DevelopmentTemplateTests pass, full suite 543 tests, 13 skipped, 0 failures, with Codex's uncommitted test in the folder. Codex's uncommitted row and test left untouched. Next: step 5: run the temporary probe on the PII-IBAN items as on the others, then fix the development seed, record the first corpus hash and add the default-run hash test. |
| 2026-12-16 | Claude Code | M2, IBAN table, step 5 of 5 (the owner's "Yes, step 5"): corpus version 1. The temporary text-path probe (not kept) was run again under trial seeds 1 to 3 before any hash: all 90 PII-IBAN spans masked, every other count the same as on 2026-12-15. The development seed is 5240278010183294023, the first 8 bytes big-endian of SHA-256("nexus-redaction-development-seed-v1"), a rule the owner approved before any corpus was generated with it (CorpusGenerator.developmentSeed). The development corpus hash of corpus version 1 is 4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb (1,008 templates, 5,769 items, 300 fixture lines), identical in three separate processes and in a fresh clone. New CorpusVersionTests recomputes the seed, asserts the hash and checks that PROTOCOL.md records it; mutants of the seed, one item and one fixture line fail it, and a note change does not. PROTOCOL.md records corpus version 1. An Opus critic found that the hash pinned only the words the corpus draws (107 of 233), so ValuePinTests now pins the whole word list and the range method for fixed bounds, both computed outside Swift, and its class pin includes IBAN; TEMPLATE_FORMAT.md says what pins what, and that a development defect found after the hash and before any result is a new corpus version. A Sonnet fact-check found no problem; a Sonnet recheck's 3 wording fixes applied. The roadmap's Corpus bullet notes version 1. Left open for the owner: where later corpus versions are recorded, and whether recording one changes the protocol version. Full suite 547 tests, 13 skipped, 0 failures, with Codex's uncommitted test in the folder. Codex's uncommitted row and test left untouched. Next: the harness (text and prompt paths, outcomes, Wilson intervals, the gate baseline) and the owner's choice of the held-out writer. |
| 2026-12-16 | Claude Code | M2 harness, step 1 of 7 (the owner's "Plan the harness" and "Yes, step 1"): the OCR refactor PROTOCOL.md requires before any scoring. Sources/NexusCapture/ScreenAnalysis.swift gains an internal enum ScreenText: makeRequest() holds the app's Vision settings (accurate, no language correction, automatic language detection) and recognize(_:) returns Vision's lines and the request revision. ScreenFrameAnalyzer.read calls it in place of its own copy of that code; nothing else in read changed. A temporary test (not committed) hashed read's text, summary and frozen JPEG and the duplicate-frame shortcut on 4 rendered fixtures (two with a fake token): two runs before and one after the refactor were identical. New CaptureTests check that read returns exactly the described and redacted ScreenText lines, in order, with pins independent of ScreenText; that the frozen image blacks out the token line and not an ordinary line; and the request settings and revision. 6 mutants, all caught. A Sonnet review (6 nits, all refuted) and an Opus privacy review (2 upheld: independent pins, and a comment that now says the lines are unredacted and the benchmark will use it) were applied. Full suite 549 tests, 13 skipped, 0 failures, with Codex's uncommitted test in the folder. Codex's uncommitted row and test left untouched. Next: step 2, the owner's decisions on the readings the protocol leaves open, recorded before any scoring. |
| 2026-12-16 | Claude Code | M2 harness, step 2 of 7 (the owner's "Yes, step 2" and answers to 13 questions, all the recommended options): PROTOCOL.md gains "Owner decisions before any scoring, 2026-12-16", 13 points, each labelled a clarification or a pre-scoring amendment, with the body changed to match every amendment: policy-dependent figures on every path; the gate covers example-line items in each path's documented direction, never card-like rows, and now says "any secret span"; the card-like share counted per line over POL-CARD-ROW-LIKE and ORD-CARD-ROW items plus the exact share of random rows (3.387 %) as the figure compared with 3 %; the OCR reference is the joined text the app redacts, from the same Vision request as the output, with per-setting split, out-of-order and unread counts; nearest-rank percentiles; Bonferroni k counts intervals (z 3.388 to 3.467 for all covered rows); OCR recall over cleanly read spans; low n for policy categories; collateral pooled with a median, text and prompt paths only; merged templates by own-category spans; the fixture has no templates; policy items use the ordinary reference. New benchmarks/redaction/CORPUS_VERSIONS.md logs corpus versions (version 1 copied in), and CorpusVersionTests checks its version-1 row. The readings were drafted, checked by an Opus critic and a Sonnet fact-check (14 findings upheld, 3 recommendations corrected before the owner saw them), and the written entry was reviewed by both again (18 upheld, applied; 2 more owner questions) and rechecked by Sonnet. No scoring has run. Full suite 549 tests, 13 skipped, 0 failures, with Codex's uncommitted test in the folder. Codex's uncommitted row and test left untouched. Next: step 3, the scoring core. |
| 2026-12-16 | Claude Code | M2 harness, step 3 of 7 (the owner's "Yes, step 3" and two more pre-scoring answers): the scoring core, in Tests/RedactionBenchmarkTests/Harness/ (SpanScoring, Stats, Tally, CardLike), pure code that links no redaction module: span outcomes over Unicode scalars after NFC, the mask as U+0000 and line breaks removed in multi-line items; exposure severity; altered by byte comparison; each path's reference text; collateral by longest common subsequence; Wilson intervals, Bonferroni z, medians and nearest-rank percentiles; the tally per category and row (tagged secret spans under their tag, policy spans kept in their POL cell, merged skeletons, all-masked by untagged spans, low n, the fixture without templates); card rows per line and the exact random-row share (3,387 of 100,000, from the generator's table). A Sonnet oracle computed the expected values in Python from the protocol alone; an Opus implementer matched all of them but one, the card-row count, which it reported instead of bending: review upheld the code's every-window reading (item check 4), and the oracle was corrected. The owner then decided that collateral neutralises the mask and trims the TranscriptExcerpt row's item; PROTOCOL.md decision 10 and the body record both. 32 scoring-core tests (oracle and hand-worked; nothing mocked), 15 of 15 mutants caught, a Sonnet code review and an Opus protocol review with skeptics, and a Sonnet recheck. The oracle and vectors are in the git-ignored .claude/worktrees/m2-harness/step3/. No scoring has run. Full suite 581 tests, 13 skipped, 0 failures, with Codex's uncommitted test in the folder. Codex's uncommitted row and test left untouched. Next: step 4, the report and gate machinery, tested with fake redactors. |
| 2026-12-16 | Claude Code | M2 harness, step 4 of 7 (the owner's "Yes, step 4" and one more pre-scoring answer): the report and gate machinery, in Tests/RedactionBenchmarkTests/Harness/ (HarnessScoring, Report, GateFiles, Gate), tested only with fake redactors (mocked; no redaction module linked). It builds the corpus to score (generator items plus the fixture as SRC-FIXTURE#n), scores one path into the step-3 core, writes a Markdown report (counts, Wilson intervals, labels per the owner's decisions; POL-CARD-ROW-LIKE gets no kept share and no "masked by design"), and runs the gate: per-path records by item ID and span position, a baseline file with protocol and corpus version and hash, the protocol's failure rules plus decision 2's example-line rules, improvements listed and never failing, the same-corpus ID check, new corpus versions comparing shared IDs, and write mode that refuses any unapproved regression. Approvals name one transition (<from>-><to>), so an approval stops matching once the baseline records it and stays in the file as the record; unused ones are listed. Records accept only registered categories, and a test forbids any item, span or output text, and any 8-character run of a span, in every report, record, baseline and message. PROTOCOL.md point 14 records the owner's answer: three figures are counts only (pooled collateral, corpus card-like share, exact random-row share). An Opus implementation; a Sonnet code review and an Opus protocol and privacy review with skeptics (8 upheld or uncertain, all addressed); a Sonnet recheck; mutation checks: 42 during implementation (all caught after 2 gaps were closed) and 14 afterwards on the gate rules, labels and privacy test, all caught, in scratch copies. 46 new tests. No scoring has run. Full suite 627 tests, 13 skipped, 0 failures, with Codex's uncommitted test in the folder. Codex's uncommitted row and test left untouched. Next: step 5, the real text and prompt paths, the first baseline and the first development results file. |
| 2026-12-16 | Claude Code | M2 harness, step 5 of 7, first part (the owner's "Yes, step 5" and three rulings: commit the baseline as is, the template ID stands for the shape of ordinary and policy items, keep the prompt-path phone label with a factual note): the FIRST SCORING. RedactionBenchmarkTests now links NexusCapture and NexusIntelligence (@testable, for Prompt.redact); Harness/RealPaths.swift holds the four redactors; BenchmarkRunTests (default suite, about 34 s) asserts corpus version 1's hash, scores the text, Prompt.redact, TranscriptExcerpt.redacted and screen-to-prompt paths, prints each report and failure list (category, template, shape, outcomes; never a value) and runs the gate against benchmarks/redaction/gate-baseline.txt (first baseline, written in write mode, 6,231 records per gated path, about 992 KB; screen-to-prompt not gated) with gate-approvals.txt (comments only). GeneratorImportTests checks the generator imports neither module. The step-3 and step-4 scoring code was frozen and is unchanged. After the first output, the run test's own privacy check (not the scoring) was changed twice: its first exemption made a printed word-list value impossible to catch, so it now treats a match as public only inside a template ID or shape printed as a field; 0 findings, with controls. Gate mutation check on real code, in a scratch copy: removing ScreenPrivacy's gh[pousr]_ pattern failed 60 text records, dropping p from Prompt.redact's gh[pousr] failed 28 per prompt function, masking every 4-digit number failed 422 kept items; restored, it passed. Development results (descriptive only): text path masked all 2,880 covered spans and altered 102 of 2,025 ordinary items and 0 of 300 fixture lines; Prompt.redact masked 589 of 2,880 covered spans. The results file follows in the next commit. Full suite 641 tests, 13 skipped, 0 failures, with Codex's uncommitted test in the folder. Codex's uncommitted row and test left untouched. |
| 2026-12-16 | Claude Code | M2 harness, step 5 of 7, second part: the first development results file, benchmarks/results/2026-12-16-redaction.md (development split, descriptive only; no held-out result). It records the setup (commit 5d54708, corpus version 1's hash, a clean-checkout run whose report and failure blocks are byte-identical to the working-folder runs), how to read the reports (with the factual note on POL-EXAMPLE-PHONE's "masked by design" label), the gate and its real-rule mutation check, the changes made after the first output (the run test's privacy check only; the scoring code did not change), a comparison of the text path's ordinary alterations with Appendix A (8 templates, 30 items explained; 15 templates, 72 items not listed, led by ORD-SSH-TARGET 42/108, likely PII-EMAIL's exemption; three "explained" readings given as bounds), eight findings, three open decisions with no recommendation (the 15 unlisted shapes: fix or document in docs/CAPTURE.md; INT-12's deferral; whether to measure TranscriptExcerpt.prepare), and the four reports and failure lists copied from the clean run's log by script (heading levels and code fences only). An independent review upheld 15 wording points and 1 uncertain one; all were applied and rechecked. No code, protocol, baseline or test changed. Codex's uncommitted row and test left untouched. |
| 2026-12-16 | Claude Code | M2 harness, step 6 of 7, first part (the owner's "Yes, step 6" and three readings, all the recommended options: on the OCR path line breaks are removed before every match and spacing-only spans are scored with whitespace removed; low n is judged on scored spans and templates; the confusable figure covers every span): the opt-in OCR path, committed before any OCR result exists. New in Tests/RedactionBenchmarkTests: Harness/OCRRendering.swift (8 settings, Menlo and the system monospaced font at 13 pt, two themes, 1x and 2x, Core Text into an sRGB BGRA pixel buffer, 16 pt margins, the 2,560 px frame cap with Core Graphics high-quality interpolation), Harness/OCRReading.swift (the only new importer of NexusCapture: one ScreenText.recognize pass gives Vision's joined text and describe's output), Harness/OCRScoring.swift (tags exact, split, spacing-only, misread, not read; output and folded outcomes; policy kept; alteration; over-redaction; character error rate; layout counts; Vision text or output at describe's 12,000-character limit is a harness error), OCRTally.swift and OCRReport.swift (per-setting cells with Wilson intervals, recall by tag, pooled counts only, a failure list by template and shape), and OCRRunTests (NEXUS_BENCH_OCR=pilot or full; privacy check over every setting's Vision text and output before printing). 53 new tests, mocked Vision data except one real-Vision equality test; an independent Python oracle (git-ignored) matched 132 test values and 5,989 differential cases. BenchmarkRunTests' DevelopmentCorpus and GeneratedTextCheck are now internal, GeneratorImportTests allows OCRReading.swift, and RealPaths.swift's comment says so; the step-5 reports, failure lists and gate are byte-identical. Pilot (timings only, 152 items x 8 settings): median read 25 to 33 ms, repeats identical 152/152, harness path equal to ScreenFrameAnalyzer.read 80/80, Vision revision 3, 0 harness errors, projected full run 0.66 h; more workers gave a 1.05x speedup, so the full run uses one. CLAUDE.md notes the opt-in run. Full suite 694 tests, 15 skipped, 0 failures, with Codex's uncommitted test in the folder. Codex's uncommitted row and test left untouched. |
| 2026-12-17 | Claude Code | M2 harness, step 6 of 7, second part (the owner's "Continue to Complete it"): the first OCR-path results, benchmarks/results/2026-12-17-redaction-ocr.md (development split, descriptive only). The first full run on macOS 27.3 stopped part way through the fifth setting when the Mac restarted for a macOS update, before any report was printed; no figure from it exists. On macOS 27.4 (26D5036g) the pilot was repeated (repeats identical 152/152 in every setting, harness path equal to ScreenFrameAnalyzer.read 80/80, Vision revision 3), then the full run at 4adf9d5 in a clean checkout: 48,552 images, 0 harness errors, privacy findings 0, 1,868 s. Main findings, all for the owner to decide: 396 of 11,429 scored covered span-renderings (spans Vision read exactly or with spacing differences only) were left visible after OCR, in 100 templates and 48 rows, against 0 missed on the text path; the likely cause is text outside the span (prefix, name, quote, flag or @) read differently; Vision read about half the covered span-renderings exactly (11,400 of 23,040), long tokens almost never; over-redaction of ordinary items 4.9 % to 5.7 % per setting; 35 templates altered only on the OCR path; 41 known-gap span-renderings masked (no gap status changes). The analysis was figure-checked against the log (about 1,150 figures, 7 wording fixes) and the file reviewed (9 wording fixes); its report blocks are copied verbatim from the log by script. Codex's uncommitted row and test left untouched. |
| 2026-12-17 | Claude Code | M2 harness, step 7 of 7 (the owner's "Continue to Complete it"): held-out mode, opt-in, tested only on temporary files and never run (no held-out split exists). New in Tests/RedactionBenchmarkTests: Harness/HeldOut.swift (the order of a run: clean working tree by git with fixed arguments and a PATH and HOME environment; templates file outside the repository, symlinks, case and hard links included; generation with the seed from the run log; the generated hash and skip count must equal the recorded ones; then the run row is appended and read back before anything is scored or printed, so an aborted run still counts), Harness/HeldOutRunLog.swift (the strict format of benchmarks/results/heldout-runs.md: a corpus section written by hand before the first scoring, then one row per run, "held-out" for run 1 and "re-used, run k" after), Harness/HeldOutReport.swift (primary results first, counts per category only, the protocol's claim wording with "closed" never used for fewer than 10 templates, a re-used label on every claim line, OTHER grouped by its OTHER-* ID with the shape sentence withheld and kept out of the claims, no failure list), Harness/HeldOutPrivacy.swift (nothing is public: item and span texts, span runs, outputs, template IDs, shape sentences and literal pieces are all forbidden; texts under 8 scalars are counted, not searched, as in the development check, because a false finding after the append would use up the split), HeldOutRunTests (NEXUS_BENCH_HELDOUT=1) and HeldOutTests (20 tests, mocked or synthetic, each checking that the real run log is unchanged). Owner to confirm two additions: a privacy control and a stand-in document check run before the append, so a collision with fixed report words refuses the run instead of using it up. benchmarks/results/heldout-runs.md does not exist yet. CLAUDE.md notes the mode. Full suite 715 tests, 16 skipped, 0 failures, with Codex's uncommitted test in the folder; the step-5 blocks are byte-identical. Next: the held-out writer session (owner decision of 2026-12-12: an agent session outside the repository), then the corpus section, then one held-out run with the owner's go-ahead. Codex's uncommitted row and test left untouched. |
| 2026-12-18 | Claude Code | M2, held-out writer plan, step 1 (the owner's "Plan the writer session", "Yes, step 1", "Draft version 2" and "Do it"): PROTOCOL.md version 2, 2026-12-18, which changes only Appendix A's public sources. Appendix A requires each writer document to be confirmed before the writer's session and a source to say "no public format; generator follows the code's pattern" where the cited section does not state the format. The 111 listed documents were checked on 2026-12-17 (one agent each, re-checked by a second; Sonnet), plus RFC 3339, GitHub's npm token announcement and Microsoft's SqlConnection.ConnectionString reference: 12 Appendix A source cells change (TOK-NPM, TOK-PYPI, TOK-SLACK, TOK-STRIPE, TOK-HUGGINGFACE, GAP-TOK-SLACK-OTHER, GAP-WEBHOOK-SLACK-WORKFLOW, GAP-CONNSTRING-PASSWORD, PII-AADHAAR, GAP-AADHAAR-UNGROUPED, PEM-PRIVATE, ORD-TIMESTAMP) and 6 entries of the writer's document list. Not obtained, and not given to the writer: NANPA, NPCI, the Income Tax Department, the SSA, ICAO and SWIFT refuse automated access (the owner was asked to save them by hand; nothing reached /Users/Shared/nexus-heldout-staging by 2026-12-18), the DoT plan's PDF could not be reached, EPFO's UAN pages are gone, no Passport Seva page states the number format, and ISO 8601 is sold (RFC 3339 given instead). The entry names the results already seen by file and commit only, since the writer reads it. benchmarks/redaction/HELDOUT_SOURCES.md records the URLs (114 rows). dev-templates.jsonl: 106 `source` values now equal their rows' cells, nothing else changed; `source` is not in the corpus hash, which is unchanged. The harness records protocol 2: GateBaseline.currentProtocol is 2, the gate baseline was regenerated in write mode and differs only in its `protocol` line, GateTests derive the version, and held-out mode prints it. Two Sonnet reviews (text and sources; code and data) were applied. Full suite 715 tests, 16 skipped, 0 failures before the last text-only edits; RedactionBenchmarkTests 359, 4 skipped, 0 failures after them; the step-5 blocks are byte-identical. Next (plan step 2): the opt-in held-out check tool. Codex's uncommitted row and test left untouched. |
| 2026-12-18 | Claude Code | M2, held-out writer plan, step 2 (the owner's "Yes, step 2"): the opt-in held-out check, Harness/HeldOutCheck.swift with HeldOutCheckRunTests (NEXUS_BENCH_HELDOUT_CHECK=1) and HeldOutCheckTests (21 tests, temporary files only). It generates a writer's delivery from outside the repository with a given seed and never runs a redactor (a source test checks the files name none). The console gets counts only: errors, Appendix A size targets (every row, absent ones as zero), the 1,000 ordinary items, indented ordinary items, upper-case email shares, redraws, skipped overlaps (count only), changes since the previous delivery, held-out mode's privacy control and dry document check, and the corpus hash only when every condition holds in a clean working tree. Details (errors, shortfalls, collisions, changes by the writer's own template IDs, never the skipped IDs) go to a report file outside the repository; a refusal after valid inputs replaces it with a fixed-word notice. Held-out mode changes: its privacy rule no longer treats TEMPLATE_FORMAT's placeholder arguments, or text inside a printed Appendix A ID, as private (a trial with the development templates as a delivery found 64 such false collisions in 31 templates, mostly PHONE format names inside category IDs, which would have made every realistic held-out run refuse; 9 in 3 templates remain, ordinary prose such as " of the " matching the documents' fixed wording, an owner decision); its templates file must be a regular file. An independent Sonnet recheck found no way the narrower rule lets held-out text through. CLAUDE.md notes the check. Full suite 739 tests, 17 skipped, 0 failures, with Codex's uncommitted test in the folder; the step-5 blocks are byte-identical. Codex's uncommitted row and test left untouched. |
| 2026-12-18 | Claude Code | M2, held-out privacy rule (the owner's "Yes, make it public", 2026-12-18): a held-out template's literal piece (literal text or CHOICE option, 8 scalars or more) that occurs whole inside the report documents laid out from the public development split is public and not searched for. HeldOutRun.publicDocuments lays those documents out from the development templates and fixture only (run 1 and run 2), with two stand-in scorings: unchanged, and every item masked, so both claim wordings are covered; its inputs are the repository root, the commit and the date, and a test shows two different held-out files give the same documents. Template IDs, shapes, item texts, span runs and outputs stay strict. Held-out mode and the held-out check use one public set for the control, the dry check and the check after scoring; the dry check now also lays out the all-masked variant, so wording only masked outcomes produce is caught before a run's entry is appended. Trial (the development templates as a delivery): 0 collisions, down from 9; about 65 s added to a check or a run (debug). An independent Sonnet recheck found no way the rule hides a real leak. Full suite 748 tests, 17 skipped, 0 failures, with Codex's uncommitted test in the folder; the step-5 blocks are byte-identical. Next (plan step 3): the committed writer record and seed. Codex's uncommitted row and test left untouched. |
| 2026-12-18 | Claude Code | M2, held-out writer plan, step 3 (the owner's "Yes, step 3" and four choices, all the recommended options): the committed writer record before anything is written. benchmarks/redaction/HELDOUT_WRITER.md records the decisions: the writer is Claude Opus 5.5 (cutoff June 2026 as the vendor states, before the first commit 2026-11-29, same family as the rules' authors, helpers on the same model); a separate standard macOS account with the owner's home at mode 700, the exchange folder /Users/Shared/nexus-heldout-exchange/ as its only outside path; the owner runs each held-out check from Terminal while no agent session runs; the seed 4382014342385616698 (first 8 bytes big-endian of SHA-256("nexus-redaction-held-out-seed-v1"); the same rule gives the development seed); "writer fixes" = templates added, removed or changed between the first and final deliveries, the first kept unchanged; the transcript kept by the owner with the templates. It lists what the writer gets (PROTOCOL.md at 6a7c62c and TEMPLATE_FORMAT.md at 549a392 with their SHA-256, BRIEF.md, the confirmed documents and SOURCES.md, iban.dat) and what PROTOCOL.md itself tells the writer about development work. benchmarks/redaction/HELDOUT_BRIEF.md is the brief's exact text: pointers to protocol sections and the size targets quoted word for word, no paraphrase of a form. A Sonnet review verified the seed, the hashes and every quotation; its 9 points were applied. Next (step 4): the owner prepares the account and folder, with downloads of the confirmed documents on the owner's OK, and a probe of the isolation. Codex's uncommitted row and test left untouched. |
| 2026-12-18 | Claude Code | M2, held-out writer plan, step 4, first part (the owner's "Yes, step 4", "Yes, download them" and "Yes, download both"): the writer's folder, prepared in /Users/Shared/nexus-heldout-staging/writer-folder/ (49 MB, 124 files): PROTOCOL.md (6a7c62c), TEMPLATE_FORMAT.md (549a392), BRIEF.md, SOURCES.md, iban.dat, .claude/settings.json and 118 documents in sources/, each saved as its publisher served it. Every page was checked for real text and its key string. AWS's S3 query-authentication pages and the Swift book's pages are built by script; the Swift book is given as its source chapter (swiftlang/swift-book at 16a2a4c), and S3-PRESIGN is not supplied (AWS's S3 API Reference PDF, downloaded on approval, lacks the section, so it was left out). benchmarks/redaction/HELDOUT_WRITER_FILES.sha256 lists every file's SHA-256 (verified with shasum -c); HELDOUT_WRITER.md and HELDOUT_SOURCES.md say so. Drafts for the owner in .claude/worktrees/m2-heldout/step4/ (git-ignored): SETUP-CHECKLIST.md (chmod 700 of the owner's home, the exchange folder, a Standard account, copying the folder, Claude Code CLI with no connectors) and PROBE.md (an isolation probe against a canary file, then deleting the probe's history). Next: the owner's manual setup and the probe, whose result is recorded here. Codex's uncommitted row and test left untouched. |
| 2026-12-19 | Claude Code | The owner's "Commit, Push And Contribute till now Separately" and his choices (all four options): four separate commits, then one push. (1) `3923368`: OpenAI Codex's mocked regression in Tests/NexusDesktopTests/SessionExitTests.swift and its 2026-12-07 HANDOVER row (SessionExitTests 12 tests, 0 failures). (2) `b4e093c`: Codex's Dec 1 live-run record, benchmarks/results/2026-12-01-live-runs.md, unreviewed; identical to the copy on codex/unreviewed-2026-12-01 and -12-03 except line 3, whose local home path now reads "the repository root" (the owner's choice, so the path is not published; a local branch backup/pre-redaction-2026-12-19 keeps the unredacted commits and was not pushed). (3) `8ba16d5`: docs/ASSIGNMENT-DRAFT.md, the draft contribution copyright assignment, unchanged; it had been held back until counsel review, and no review is recorded. (4) docs/CONTRIBUTIONS.md, a new contributions and AI-assistance log in the form the owner keeps elsewhere: Vineet Bhatt as the human contributor and owner, AI systems as tools only, one dated row per strand of work from 2026-11-29 to 2026-12-19 with the owner's recorded decisions and words, the tool and the model only where recorded, and the commits; drafted by an Opus agent from HANDOVER.md, git history and the status files, checked row by row by a Sonnet agent (7 fixes applied). The owner has yet to review the log. The isolation probe of the held-out plan's step 4 is not yet recorded: on 2026-12-18 no exchange folder, writer account or probe output existed. |
| 2026-12-19 | Claude Code | The owner's "Complete it whole in one go … Commit, Push, and Contribute after Each Process Completion". Process 1: PROJECT_STATUS.md re-audited for the work since `d96bee2` (Opus audit, Sonnet check, fixes applied): overall ≈ 41 % (table 39.46 → 40.72): M4 45 → 48 %, M9 72 → 74 %, M10 35 → 45 %, M11 33 → 35 %; release criterion 7 now partly met (DEVELOPMENT_ROADMAP.md's line matches); no feature status changed; no build or test run for the re-audit. |
| 2026-12-19 | Claude Code | Process 2 (M3, consent in the model): `CaptureService` (new, `@MainActor`) is injected into `Workspace` like `VaultService` and `AnswerEngine`, with the real `CaptureController` as default. `startMicrophone()` and `chooseScreen()` refuse without session consent; the Live buttons go through `toggleMicrophone()`/`toggleScreen()`; withdrawing consent stops microphone and screen capture, pending starts included, on any page (the Live page's `.onChange` stop is gone); re-granting restarts nothing. CaptureConsentTests (10 mocked, labelled) and a labelled source check (2); 11 of 13 guard mutants killed, one rejected by the compiler, one equivalent. docs/THREAT_MODEL.md updated. Full suite 760 tests, 17 skipped, 0 failures, 0 warnings. Opus build, Sonnet review: no high or medium defects; lows recorded (the race is covered at controller level only; the source check matches text). On-screen re-check pending (owner). |
| 2026-12-19 | Claude Code | Process 3 (M3, smaller defects; Opus build, Sonnet review, no blocking findings). DESK-25: `SessionMenu` brings the studio forward first (`StudioPresenter`: unhide, activate, restore from the Dock, order front, or reopen the scene), for End Session… and Open Live Session and for the answer panel's studio buttons. Close dialog: `hasDestructiveAction` removed, so its confirm button reaches standard contrast (measured offscreen 2.40:1 → 13.0:1 Light, 2.98:1 → 10.0:1 Dark); wording, warning style and no Return key unchanged; provisional, an open owner decision (restoring a destructive style needs that test changed). SpokenQuestionCard: no empty accessibility value; tags move into the label. Model naming: `LocalRouting.model(for:in:preferred:)` (NexusIntelligence, also used by `InferenceEngine`) and `ProviderSettings.modelInUse(for:)`; the Dashboard and sidebar name the model the next request would use, or why none. 20 new tests; 8 mutants caught. Full suite 780 tests, 17 skipped, 0 failures, 0 warnings. On-screen checks pending (owner): the studio on another Space, hidden or minimised; VoiceOver reading the ticked state; the names on the Dashboard and sidebar. |
| 2026-12-20 | Claude Code | Process 4 (M3, STO-8; Opus build, Sonnet review, fixes applied): "Delete everything…" beside "Delete all saved sessions and profile…" in Settings. It asks first (`DeleteEverythingAlert`, app-modal; only its confirm button deletes; Return deletes nothing), then ends the session, resets the provider and inference settings (`ProviderSettings.resetToDefaults`, every UserDefaults key removed), deletes every stored API key for every endpoint (`Credentials.deleteAllAPIKeys`: accounts starting `cloud-` under the app's service; attributes only, never secrets) and erases saved data as erase does, naming any step that failed. Review fixes: a second run and a provider save are refused while it deletes (`deletingEverything`), and the tests name the settings literally. Mocked: 11 DeleteEverythingTests, 12 of 13 mutants caught; the survivor is the real Keychain deletion, which no test touches. Full suite 791 tests, 17 skipped, 0 failures, 0 warnings. Provisional until the owner approves: the name, the question's words and the button styling. Not checked on screen. |
| 2026-12-20 | Claude Code | Process 5 (M4, protocol first; Opus draft, Sonnet methods review, 13 findings applied): benchmarks/feedback/PROTOCOL.md, "Draft, version 0, not yet approved by the owner", covers feedback quality (a blinded judge counts planted flaws named), models, latency (short, the 3 KB Orchard problem, near 16,384 tokens; cold and warm defined; at least 20 samples; nearest-rank P50/P95), memory, TokenEstimate calibration, CPU, audio packets, the routing note and the results file, and lists 15 decisions for the owner. benchmarks/feedback/answers/ holds a strong, a partial and a weak answer for each of the 18 Mock questions (checked against `MockInterview.questions(for:)`), each weak one with one planted flaw in its own field. README.md explains the files. Nothing was run or measured; no harness yet. The owner approves the protocol and answers, picks and pulls the smaller models, and decides the 15 listed items. |
| 2026-12-27 | Claude Code | Process 6 (release criterion 2; four Sonnet collectors, one per source, an Opus writer and a Sonnet verifier, no errors found in the section): "Known bugs (most important)" is now the single table of every defect named in PROJECT_AUDIT.md sections 7 and 8, this file, the roadmap (M3, Phases 4 and 12), PROJECT_STATUS.md and docs/ON_SCREEN_CHECKS.md: 98 rows (57 open: 12 high, 8 medium, 37 low; 22 partly fixed; 19 unconfirmed; recounted 2026-12-27 during the release-candidate check, first stated as 97, 56 and 11), each with a severity, a status, a proposed decision and evidence (commits and test names checked to exist; no test run, and no regression test checked against its parent commit). 24 items were added to the Fixed list. Consent, saved data and cloud: no open item lets capture start without consent; PANEL.5, OLLAMA-PORT and STO-3 are named. Severities and every decision are proposals for the owner. CRIT-2 is used for two different items; the owner should retire one. |
| 2026-12-27 | Claude Code | Process 7 (M5, rubric-scored practice feedback; Opus build, three Sonnet reviews, Opus fixes, Sonnet verification). docs/RUBRIC.md: draft version 0, pending the owner's approval: criteria per track family, levels in words, no numbers shown; `Rubric.swift` holds the same rubric and `RubricTests` compares them line for line (new CLAUDE.md rule). `RubricDecoder`: a strict reader for one JSON object of an exact shape (one ```json fence tolerated, 16,384-byte bound, unknown, duplicate or extra keys rejected, levels matched exactly, hidden characters and stated scores refused); a criterion left out or without a grounded quote shows "Not scored", never a level. Grounding: NFC, whitespace collapsed, case-sensitive substring of the redacted answer on word and character boundaries, 20 to 300 characters with at least 10 letters or digits besides placeholders; no word check for scripts from U+0590 up (documented). The scoring request carries the track's instructions and the rubric in the system prompt, no earlier turns, and the question and answer as JSON data in the user message; it goes through the existing engine, so cloud consent and scope checks apply, and it is never cached, saved or added to turns. Mock page: "Score against the rubric" beside the existing review, one row per criterion with an "Estimate" label; the raw model reply is not kept or shown. Review fixes: the raw-reply disclosure removed, the cache bypassed for scoring, the status line says "Scored" only when a level shows, apostrophes inside words, a letters-or-digits minimum, more stated-score forms, and rubric rewordings so no level names an M4 planted flaw. Mocked tests only (fixed model text, URLProtocol); 71 of 71 mutants caught. Full suite 859 tests, 17 skipped, 0 failures, 0 warnings; benchmark-inference.sh --check compiles. Not done: the owner's approval of the rubric and wording, acceptance targets, the live evaluation on M4's answers, and the MOCK on-screen checks on a rebuilt bundle. |
| 2026-12-27 | Claude Code | Process 8 (M6, release-candidate check; one build agent, four Sonnet criteria checks, an Opus writer, a Sonnet verifier whose two corrections were applied): commit `34a1b4d` built in a clean clone under .claude/worktrees/m6/ (git-ignored, so its logs stay on this Mac): release build 0 warnings; full suite 859 tests, 17 skipped, 0 failures, ConcealmentPolicyTests passed; "NEXUS-AI-1.0.0-arm64-development.dmg", 1,712,105 bytes, SHA-256 497b03329ff8dd71ca5685b807b95f35f4eda6bfd7a8a2e35a11977629a23c06; SOURCE.txt names the commit with no uncommitted changes; codesign valid (ad hoc), spctl rejects it as expected; launched from the mounted image and quit cleanly (not quarantined, so Gatekeeper untested; no window looked at). Record: docs/releases/release-candidate-check-2026-12-27.md. Of the 22 criteria none is met, 8 are partly met and 14 not met; the pre-release floor is not met. Seven roadmap "Now:" lines are out of date (3, 6, 7, 8, 10, 12, 17). The known-bugs table was recounted: 98 rows, 57 open (12 high). Nothing was published, tagged or signed. Owner-only: tag, signing decision, a second Mac or VM, the Gatekeeper override, on-screen checks, branding review, publishing approval. |
| 2026-12-27 | Claude Code | Process 9 (status, at the owner's "Commit, Push, & Contribute"; Opus update, Sonnet fact-check, fixes applied): PROJECT_STATUS.md re-audited for d72d00c..d1c2e3d: overall ≈ 41 % (table 40.72 → 41.48): M7 22 → 30 % (rubric scoring, mocked only), M9 74 → 76 % (consent in the model, STO-8, both mocked), M11 35 → 36 % (first launch from a clean-clone image); M4's drafts earn nothing under the file's own rule; Tests row 859 / 17 skipped / 0 failures on `34a1b4d`; Release readiness 0 met, 8 partly, 14 not met; a Known defects row (98, 57 open, 12 high). DEVELOPMENT_ROADMAP.md: the "Now:" lines of criteria 3, 6, 7, 8, 10, 12 and 17 rewritten to the check record, M3–M6 annotated. docs/THREAT_MODEL.md: the STO-8 gap updated, and the opening line now says exactly which later changes the page covers and that it has not been claim-checked since. HANDOVER.md: current status, current phase and an owner-only next-steps list. No code changed. |
| 2026-12-30 | Claude Code | Process 10 (release criteria 9 and 16, in the app; Opus build in a worktree, Sonnet review, one test message fixed): `ExperimentalCloudNotice` ("Experimental: tested with mocks only, never with a real provider.", provisional wording) on the Cloud provider card and above the cloud consent checkbox on the Hybrid and Cloud routes; About reads "1.0.0 (1)" from the app's own Info.plist through `BuildIdentity` (only an Info.plist with bundle id dev.vineetbhatt.nexusai counts; under xctest or swift run it shows "Unknown"), with the Development labels kept. ReleaseLabelTests: 9 mocked tests, 7 of 7 mutants caught. Not looked at on screen; VoiceOver and contrast of the notice unchecked. |
| 2026-12-30 | Claude Code | Process 11 (release criteria 14 and 12, in NexusStorage; Opus build in a worktree, Sonnet review): Tests/NexusStorageTests/Fixtures/vault-46d2a97.sqlite, written by the vault code of the published build 46d2a97 in a scratch clone with a test-only key (SHA-256 3412546c…8870; generator and steps in Fixtures/README.md). VaultUpgradeTests (4) opens it at HEAD and reads every record unchanged, saves and expires after the upgrade, and refuses without the key; Vault.swift is byte-identical since 46d2a97, and 5 format mutants are caught only by these tests. `Credentials.deleteAllAPIKeys(service:)` (internal) lets CredentialsKeychainTests (2, opt-in, NEXUS_KEYCHAIN_LIVE=1) use dev.vineetbhatt.nexusai.test.<UUID>; it passed once against the login keychain with no prompt, 3 live mutants caught. Four throwaway items an early tearDown left behind were deleted by name. Still open for 14: STO-5 (no format version), STO-3, STO-6, the Keychain side of an upgrade and the on-screen record. Full suite with this batch: 874 tests, 19 skipped, 0 failures. |
| 2026-12-30 | Claude Code | Process 12 (release criterion 19, SBOM; Opus build in a worktree, Sonnet review): scripts/app-sbom.py reads CFBundleShortVersionString and CFBundleVersion from the app's Info.plist (refusing a missing, malformed or foreign one) and keeps only each library's current version, stripping ", weak" and other annotations; it refuses unexpected otool lines. scripts/test-sbom.sh: 22 tests with a fake otool and the release candidate's recorded otool -L (home path shortened). Run on the 34a1b4d binary, its library list matched otool -L. verification-sbom.py checked, neither defect present (not run: it needs the VM). No build runs the scripts yet; whether a release ships an SBOM is the owner's decision. |
| 2026-12-30 | Claude Code | Process 13 (release criteria 13, 20, 5 and 12; Opus writer, Sonnet review checked every path, key, service and label against the code): docs/INSTALLATION.md "Removing NEXUS AI completely" (vault and journal files, Keychain service and accounts, the preferences domain and its nine keys, privacy permissions with tccutil, the verifier folder and images, what stays with Ollama and backups); written from the code, not yet followed in a temporary account. SECURITY.md "Withdrawing a release": draft pending the owner's approval, not dry-run; it keeps tags (AGPL source) and never replaces an asset under the same tag, which departs from criterion 20's "remove or replace" and needs the owner's decision. docs/ON_SCREEN_CHECKS.md Parts 9 to 12 (STO-8.1–3, RUBRIC.1–3, A11Y.1–4, a contrast procedure with WCAG 2.2 AA thresholds), all blank, so criterion 1's blank count rises. |
| 2026-12-30 | Claude Code | Process 14 (release criteria 10, 9 and 18; Opus claim check with a log in .claude/worktrees/criteria/claims-log.md, Sonnet review spot-checked about 25 claims, no defects): docs/THREAT_MODEL.md 90 claims and PRIVACY.md 41 claims checked against the code at e275f92 (not the screen filter's rules, which agents do not read); both now dated 2026-12-30 with that exception stated. Changes: exact lighter-filter coverage, Delete everything under Controls, explicit gaps (PANEL.5, OCR-NOT-FROZEN, CRIT-1 consent read at request start, vault metadata, CLOUD-LIVE, OCR-LEAK 396 of 11,429), the SBOM control updated for 5bda22c. README.md and site/index.html: cloud called experimental and tested with mocks only (HTML comments mark the wording as a draft for the owner), figures aligned with PROJECT_STATUS.md and the release-candidate check. Not done: matching the Gaps to a new release's Known issues (no new notes yet); the site is not republished (gh-pages unchanged). |
| 2026-12-30 | Claude Code | Process 15 (release criterion 6, live tests): benchmarks/results/2026-12-30-live-runs.md. On `48308bd`, clean tree: LiveOllamaTests passed with qwen3-coder:30b (Ollama 0.34.2, digest 06c1097efce0431c…, Q4_K_M), 20.202 s from cold, then the model was unloaded; with the VM stopped first. Colima `nexus` started with `--mount none` (docs/VERIFICATION.md): NexusVerificationTests core 27/2 skipped/0 failures, full 27/2/0 (9 languages tested, TypeScript slowest at 2396 ms), mount inventory "host shares: none", latency n=25 P50 1032 ms, P95 1097 ms, P99 1109 ms; the VM was stopped again. test-runner.sh 9 OK, test-sbom.sh 22 OK, benchmark-inference.sh --check compiled. Criterion 6 stays partly met: the clean-checkout build and suite were last run on 34a1b4d, and everything must be repeated on the release commit. Memory and swap during the Ollama run were not sampled. |
| 2026-12-30 | Claude Code | Process 16 (status; Opus update, Sonnet fact-check, three findings applied): PROJECT_STATUS.md overall ≈ 42 % (table 41.48 → 41.68): M9 76 → 78 % (CredentialsKeychainTests, one live pass; VaultUpgradeTests), M11 36 → 37 % (SBOM fix, half credit); Tests row 874 / 19 skipped / 0 failures on the 2026-12-30 working tree, live tests on 48308bd. DEVELOPMENT_ROADMAP.md: release criteria now 0 met, 15 partly met (2, 4, 6, 7, 8, 9, 10, 12, 13, 14, 16, 17, 18, 19, 20), 7 not met (1, 3, 5, 11, 15, 21, 22); criterion 1 counts 41 of 48 checks blank. This is not a new release-candidate check. HANDOVER.md current status and owner-only steps 12–16 (cloud label wording and draft markers, the withdrawal plan's departure, the removal steps in a temporary account, on-screen Parts 9–12, whether to ship an SBOM). Found: 46d2a97 was called "the published build" in 35f8466, though v1.0.0-dev.1 was never published; SBOM-1 in Known bugs is stale. |
| 2026-12-30 | Claude Code | Process 17 (corrections): VaultUpgradeTests and Tests/NexusStorageTests/Fixtures/README.md no longer call 46d2a97 "the published build" (v1.0.0-dev.1 was built but never published; the GitHub CLI sign-in failed and the owner deferred on 2026-12-12); the four tests are renamed …DevelopmentBuild… and the class says it is a fixture test, not an end-to-end upgrade (criterion 14). The wrong word stays in 35f8466's commit message. Known bugs: SBOM-1 now partly fixed (`5bda22c`). VaultUpgradeTests 4 passed. |
| 2026-12-30 | Claude Code | Process 18 (criterion 18): README.md and site/index.html now date the live inference and verifier claims to the 2026-12-30 runs on 48308bd (record linked from README); the site is not republished (gh-pages unchanged). |
| 2026-12-30 | Claude Code | Process 19 (STO-5, vault format version; Opus build in a worktree, Sonnet review pending at commit time): `Vault` creates new vaults at PRAGMA user_version 1, upgrades format 0 in place in a transaction without changing a record, and refuses a newer format with `StorageError.unsupportedVaultFormat` without modifying the file. VaultFormatTests (real tests, temporary files, in-memory key; a copy of the 46d2a97 fixture is upgraded and reads back unchanged). NexusStorageTests 32 tests, 2 skipped (opt-in Keychain). Error wording provisional. |
| 2026-12-30 | Claude Code | Process 20 (STAR practice; Opus build in a worktree): `StarStory` (four fields, empty-element check, assembly in STAR order; real tests) and `StarHelperSection` on the Mock page for the Behavioral and HR tracks; "Use as my response" replaces the reply only after asking when it has other text; the outline counts as session work for the close question; review and scoring unchanged. StarStoryTests and StarHelperWorkspaceTests (mocked), 23 of 23 mutants caught. Not checked on screen; wording provisional. |
| 2026-12-30 | Claude Code | Process 21 (session reports; Opus build in a worktree): `SessionReport` (pure Markdown builder) and `SessionReportButton` (toolbar, NSSavePanel; nothing written without the user's save). `AnswerSession` keeps a `RunRecord` per answer (page, route, local or cloud, what was sent, timings), cleared with the answers. Rubric levels appear only with grounded quotes; the raw reply never appears; cloud-shared items are marked. `MarkdownText` block-quotes and escapes all person and model text. SessionReportTests real, SessionReportWorkspaceTests mocked. Not checked on screen. |
| 2026-12-30 | Claude Code | Process 22 (providers; Opus build in a worktree, Sonnet review: one medium finding applied): `ChatProvider` protocol with `OllamaChatProvider` and `OpenAICompatibleProvider`; consent and scope moved verbatim into `permitCloud` at the same point; cache digest unchanged. `RetryPolicy.cloud`: 3 attempts, 1 s and 2 s, Retry-After up to 10 s, only lost connection, 429, 502, 503, 504, never after the first token. Review fix: the comment and docs/INFERENCE.md had claimed consent is re-checked before a retry; the re-check sees only the starting settings, so the docs now say cancellation (CRIT-1) is what stops it. `CloudBudget`: cloud prompts estimated and refused over the budget (setting, default 8,192, choices to 131,072). ChatProviderTests, CloudRetryPolicyTests, CloudBudgetTests real; CloudRequestTests mocked (URLProtocol). 182 intelligence and related tests pass; benchmark --check compiles. Cloud still never called for real. |
| 2026-12-30 | Claude Code | Process 23 (model health check and memory-aware selection; Opus build in a worktree, Sonnet review: low findings only; one merge conflict in InferenceConfiguration resolved by keeping both new fields): `OllamaModelCheck` runs only from the "Check model" button (/api/show, then a 1-token generate); `MemoryBudget.thisMac` and `Difficulty.choose` prefer the largest installed model that fits physical memory with a 25 % reserve when no preferred model is set; the Dashboard warns when the model in use does not fit; qwen3-coder:30b fits this Mac with about 0.77 GB to spare by that rule. OllamaReplyTests and ModelSelectionTests real; ModelHealthTests and ModelHealthCheckTests mocked; LiveModelHealthTests opt-in, not run. Full suite 1,011 tests, 21 skipped, 0 failures, 0 warnings; benchmark --check compiles. Reserve value provisional. |
| 2026-12-30 | Claude Code | Process 24 (menu bar and configurable shortcuts; Opus build in a worktree, Sonnet review: low findings only): `MenuBarStatus` (MenuBarExtra, not removable by the app, no hide or activation-policy call): session and capture state, Open Studio, End Session… through `requestEnd`, Quit through the existing quit question. `KeyboardShortcuts` model: every shortcut needs ⌘, reserved ⌘Q/W/H/M/, refused, conflicts refused, a refused change writes nothing, reset removes the keys; `ShortcutSettingsCard` in Settings; the Session menu reads the shortcuts. KeyboardShortcutTests real, MenuBarTests mocked. NexusDesktopTests 363, 7 skipped, 0 failures. docs/INSTALLATION.md notes the shortcut keys for removal. Not checked on screen. |
| 2026-12-30 | Claude Code | Process 25 (capture rate and pause/resume; Opus build in a worktree, Sonnet review: low findings only; one SettingsPanel conflict resolved by keeping both cards): `ScreenAnalysisRate` (0.5, 1, 2 fps; default 2; nearest, ties slower, NaN default) feeds `ScreenStreamSettings.configuration`; `CaptureSettings` stores it and a running stream gets `updateConfiguration`. Pause and resume for the microphone and screen through `CaptureService`; `Workspace.resumeMicrophone`/`resumeScreen` check consent; stop, end and consent withdrawal clear a pause; screen text and frozen image cleared while paused; Live page shows "Paused". 47 tests (real: rate, settings, button words; simulated-source controller tests; mocked workspace and render tests). Full suite with all seven features: 1,101 tests, 21 skipped, 0 failures, 0 warnings. Not tried with real ScreenCaptureKit or audio hardware (docs/CAPTURE.md checks 7–8 blank). |
| 2026-12-30 | Claude Code | Process 26 (review fixes for processes 19–25; Opus fixes, Sonnet verification found no false claims): STAR outline cleared on track change (medium) and `useStarStory(replacingTypedText:)`; cloud failures after a 2xx are wrapped in `Accepted` and not retried; session reports staged 0600 with O_EXCL|O_NOFOLLOW then renamed; a write-protected format-0 vault refused with a message and unchanged, and a concurrent upgrade not repeated (timing-based test, 0.5 s window); /api/show and the inventory read leniently field by field; the model check result cleared by end of session and Delete everything; `StreamRateUpdates` serialises rate changes; 14 more reserved shortcuts. Rejected with reasons: the U+200B/U+FEFF test assumption (passes here), duplicate route events (consumers overwrite). Full suite 1,118 tests, 21 skipped, 0 failures, 0 warnings. |
| 2026-12-30 | Claude Code | Process 27 (status after processes 19–26; Opus update, Sonnet fact-check, one correction applied): PROJECT_STATUS.md ≈ 43 % (table 41.68 → 43.48): M2 25 → 27, M3 35 → 37, M4 48 → 50, M5 33 → 36, M7 30 → 35, M8 50 → 53, M9 78 → 80 %; the NexusDesktop size corrected to about 9,300 lines. Feature table: configurable capture frequency, pause/resume, retries, STAR, session reports, menu bar, shortcuts and model health now 🧪; memory-aware selection 🟡. Known bugs: STO-5 and INT-8 partly fixed. Flagged: the live Ollama test predates the provider refactor (6405a81) and has not been rerun; the 25 % memory reserve says qwen3-coder:30b fits, though CLAUDE.md records heavy swapping. |
| 2026-12-30 | Claude Code | Process 28 (M10 performance tests; Opus build in a worktree, resumed after a restart; its earlier run had left a live mutant in Interview.swift, restored before the patch): HotPathSupport (nearest-rank percentiles, the guard), HotPathPerformanceTests (8, opt-in NEXUS_PERF=1, debug-build timings printed, none committed), HotPathGrowthTests (default run, ratio limit 8 for 4× input, best of 5, 3 attempts; measured ratios 1.0–4.14), HotPathSupportTests. 10 of 11 mutants caught. No source change. CLAUDE.md line added. Release-build timings not measured. |
| 2026-12-30 | Claude Code | Process 29 (question detection and screen-text classification; Opus build in a worktree): `SpokenQuestionDetector` (behind the unchanged `SpokenQuestion.resembles`) finds Hindi questions without "?" (CAP-8), Hinglish, request verbs, question tags and English interview prompts, and keeps statements out (reported clauses, "क्यों कि"). `ScreenTextClassifier` replaces the keyword block in `ScreenStructure.describe` with error, stack-trace and language recognition for nine language families; the redacted text the benchmark uses is unchanged and BenchmarkRunTests passes. Real tests only. docs/CAPTURE.md corrected (S8-5). |
| 2026-12-30 | Claude Code | Process 30 (screen change detection and OCR pacing; Opus build in a worktree, resumed after a restart): `FrameSignature`/`FrameChange` (Rec. 601 grayscale 4×4 cells, ≤32×32 tiles, change >10/255, large at 0.5 % of tiles), `OCRPacing` (large changes at the chosen rate, small ones backing off to max(chosen, 4 s), identical frames never read, never faster than the chosen rate), `FrameRecheck` for a still screen; a frozen still keeps the last-read frame so masks match. Real tests (FrameChangeTests 16, OCRPacingTests 11, PacedScreenReadingTests 7 with real Vision), 14 of 14 mutants caught; one survivor shows the ScreenChannel wiring is untested (needs ScreenCaptureKit). NexusCaptureTests 116, 0 failures; BenchmarkRunTests passes. Constants provisional. |
| 2026-12-30 | Claude Code | Process 31 (syntax highlighting; Opus build in a worktree): `CodeTokenizer` (pure, linear-time, nine languages: comments, strings with escapes, triple quotes, template literals, raw strings, numbers, keywords, types) and `CodeHighlighter` replace the keyword colouring in SessionViews; untrusted model text cannot crash it (CodeTokenizerFuzzTests). CodeTokenizerTests and CodeHighlightTests real. 45 tests pass. Not checked on screen. |
| 2026-12-30 | Claude Code | Process 32 (routing and session context; Opus build in a worktree, resumed): `RouteClassifier` (documented point rule: code evidence, coding requests and tasks, behavioural framing, deep tasks and topics, length; long requests read through a head-and-tail excerpt) behind `Difficulty.classify`; `historyTurns` setting (default 4, choices to 6), stored, reset by Delete everything (key in `Keys.all`, DeleteEverythingTests list updated), passed to `Prompt.build`; docs/INFERENCE.md and THREAT_MODEL.md updated. HotPathGrowthTests' window control assumed the old keyword classifier and was restated. Real tests. Full suite after merge 1,294 tests, 29 skipped, 0 failures (one failure fixed before commit); benchmark --check compiles. |
| 2026-12-30 | Claude Code | Process 33 (Ollama port setting; Opus build in a worktree, resumed; four merge conflicts with the routing patch resolved by keeping both settings): `OllamaEndpoint` (loopback 127.0.0.1 only, port 1024–65535, default 11434) used by the engine, inventory and `ModelHealth`; `ollamaPort` stored, in `Keys.all`, reset by Delete everything; a port change clears the inventory and the check result; Settings card says only this Mac is reachable; docs/INFERENCE.md, INSTALLATION.md, THREAT_MODEL.md and PRIVACY.md updated. OllamaEndpointTests real, OllamaPortSettingTests mocked; 12 of 12 mutants caught. Does not fix OLLAMA-PORT. Full suite after merge 1,320 tests, 29 skipped, 0 failures, 0 warnings; benchmark --check compiles. |
| 2026-12-30 | Claude Code | Process 34 (live re-run after the provider refactor): on `af1c5a0`, LiveOllamaTests passed (17.505 s) through the new `OllamaChatProvider`; LiveModelHealthTests passed both tests, the full check (NEXUS_LIVE_OLLAMA_CHECK=1) reporting qwen3-coder:30b loadable (30.5B, Q4_K_M) in 9.168 s; model unloaded after each run. Recorded in benchmarks/results/2026-12-30-live-runs.md. |
| 2026-12-30 | Claude Code | Process 35 (review fixes for processes 28–33; Opus fixes, Sonnet verification found no false claims): 19 of 34 findings applied (all 6 mediums), 11 rejected with reasons, 4 skipped. Found while fixing: `ScreenTextClassifier` was cubic on long whitespace runs in untrusted OCR text (35 s for 2,000 spaces, release build) and `SpokenQuestionDetector` quadratic on long lines (9.6 s for 20,000 words); both now linear, with hostile-input tests. Also: question-tag and filler false positives, Hindi reported clauses per sentence, the port-change race in `refreshModels`, held frames copied off the pool buffer, tokenizer continuation, JSX, member and # comment cases, a retrying power check in the perf guard. Full suite 1,338 tests, 29 skipped, 0 failures, 0 warnings; the redaction gate and benchmark --check pass. |
| 2026-12-30 | Claude Code | Process 36 (status after processes 28–35; Opus update, Sonnet fact-check, two findings applied): PROJECT_STATUS.md ≈ 44 % (table 43.48 → 44.40): M3 37 → 38, M4 50 → 52, M5 36 → 38, M6 40 → 41, M8 53 → 54 (the model health check's success path verified live, the rest half), M10 45 → 47 %. Feature table: change detection 🧪, model health check 🟡. Known bugs: S8-5 fixed, INT-14 partly fixed, CAP-5 and CAP-8 updated; recount 98 rows, 52 open (12 high, 8 medium, 32 low), 26 partly fixed, 19 unconfirmed, 1 fixed. benchmarks/results/2026-12-30-live-runs.md: the second run's time corrected from 18:40–18:50 (my error) to 18:01–18:02 IST, from the logs. Release criteria unchanged: 0 met, 15 partly, 7 not met. |
