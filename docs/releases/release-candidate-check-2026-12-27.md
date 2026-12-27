# Release-candidate check, 27 December 2026

Copyright (c) 2026 Vineet Bhatt.

**A release-candidate check, not a release. Nothing was published, tagged or signed.**

This file records one check of commit `34a1b4d` against the 22 release criteria and the development pre-release
floor in DEVELOPMENT_ROADMAP.md ("Release criteria", approved by the owner on 2026-12-12). One agent built and tested
the candidate in a clean clone. Four further checks, read-only, compared the repository and that build with criteria
1–5, 6–10, 11–16 and 17–22 plus the floor. They did not read `Sources/NexusCapture/ScreenPrivacy.swift` or any
held-out check report.

**Result.** Of the 22 criteria, 0 are met, 8 are partly met and 14 are not met. The pre-release floor is not met:
1 of its 7 items is met, 3 are partly met and 3 are not met. PROJECT_STATUS.md's "Not releasable" stays correct.

## What was built

- **Commit:** `34a1b4d60bb46d3f53a93c6ac35225e6f04819ad`, "Log M5 rubric scoring in the contributions log". It has no
  tag. `git status` in the main repository was clean before the build.
- **Clone:** `.claude/worktrees/m6/rc-34a1b4d`, checked out detached at that commit. No older clone existed, so nothing
  was removed. Its only remote is the `origin` that `git clone` set to the local folder. It was still clean at the end.
- **Mac:** the development Mac, an Apple M4 Pro (arm64), on macOS 27.4 (build 26D5036g).
- **Toolchain:** Xcode 27.3 (build 27C47); Apple Swift 6.4.4 (swiftlang-6.4.4.3.6, clang-2100.5.3.3). The package has
  no dependencies.
- **Signing:** `NEXUS_DEVELOPER_ID` and `NEXUS_NOTARY_PROFILE` were not set, and the scripts were run with `env -u` for
  both. No signing identity, notarisation or Apple credential was used.

### Artifacts

All are in the clone's `dist/` folder.

| Artifact | Size | Hash |
|---|---|---|
| `NEXUS AI.app` | 5.4 MB on disk; the executable is 5,517,536 bytes, arm64 only | SHA-256 not recorded; CDHash `ecce55e3c8f485543725a3433a94b1ca086f2b7d` |
| `NEXUS-AI-1.0.0-arm64-development.dmg` (UDIF, zlib-compressed) | 1,712,105 bytes | SHA-256 `497b03329ff8dd71ca5685b807b95f35f4eda6bfd7a8a2e35a11977629a23c06` |
| `NEXUS-AI-1.0.0-arm64-development.dmg.sha256`, written by `package-dmg.sh` | not recorded | holds the image's SHA-256 |

- `hdiutil verify` reports the image's checksum as VALID (exit 0). The criteria 17–22 check re-ran it, recomputed the
  SHA-256 with `shasum -a 256` and found that it matches the `.sha256` file.
- `package-dmg.sh` runs `build-app.sh release` again, so the app in `dist/` is the second build. The app on the image
  is identical to it: same executable, same CDHash.
- The image has the same file name as the `v1.0.0-dev.1` image built from `46d2a97`, so the name alone does not show
  which build a file is.
- No SBOM was produced. `build-app.sh` does not run `scripts/app-sbom.py` or `scripts/verification-sbom.py`, and they
  were not run.
- The app's Resources folder holds COPYRIGHT, LICENSE, NOTICE, PRIVACY.md, THIRD_PARTY_LICENSES.md, SOURCE.txt and
  Nexus.icns.

### SOURCE.txt

Identical in the app, on the image and in `dist/`. It names the commit and has no "with uncommitted changes" note:

```
NEXUS AI is free software under the GNU Affero General Public License,
version 3 only (see LICENSE). Its source code is published at
https://github.com/VineetBhatt-bit/NEXUS

This copy was built from commit 34a1b4d60bb46d3f53a93c6ac35225e6f04819ad.
```

### Signature and Info.plist

- `codesign -dv --verbose=4`: identifier `dev.vineetbhatt.nexusai`, flags 0x10002 (adhoc,runtime), `Signature=adhoc`,
  `TeamIdentifier=not set`, Runtime Version 14.0.0.
- The only entitlement is `com.apple.security.device.audio-input`.
- `codesign --verify --deep --strict` reports "valid on disk" and "satisfies its Designated Requirement" (exit 0), on
  the `dist/` copy and on the mounted copy.
- `spctl -a -vv -t exec` printed `NEXUS AI.app: rejected` and exited 3, with no `source=` line. That is the expected
  result for an ad-hoc build.
- `plutil -p` (same values on the mounted image): `CFBundleIdentifier` dev.vineetbhatt.nexusai,
  `CFBundleShortVersionString` 1.0.0, `CFBundleVersion` 1, `LSMinimumSystemVersion` 14.0.
- Usage strings:
  - `NSMicrophoneUsageDescription`: "Transcribe your voice during a session you choose to record."
  - `NSSpeechRecognitionUsageDescription`: "Transcribe authorized interview audio on this Mac."
  - `NSScreenCaptureUsageDescription`: "Analyze the window or display you select for this session."
  - `NSAudioCaptureUsageDescription`: "Transcribe system audio only when you select it in capture controls."

## How it was built

1. In the main repository: `git status` clean, HEAD `34a1b4d`.
2. `git clone` of the main repository into `.claude/worktrees/m6/rc-34a1b4d`, then a detached checkout of
   `34a1b4d`.
3. In the clone, with `env -u NEXUS_DEVELOPER_ID -u NEXUS_NOTARY_PROFILE`:
   - `bash scripts/swift.sh build -c release`, from scratch;
   - `bash scripts/swift.sh test`;
   - `scripts/build-app.sh`;
   - `scripts/package-dmg.sh`.
4. Checks on the outputs: `hdiutil verify`, `codesign -dv --verbose=4`, `codesign --verify --deep --strict`,
   `spctl -a -vv -t exec` and `plutil -p`.
5. The smoke launch from the image (below).
6. A copy of the image in `.claude/worktrees/m6/download-check/`, with its own `.sha256` file (identical to the
   script's), checked with `shasum -a 256 -c`. It printed "OK" (exit 0).

The exact command lines and their output are in `.claude/worktrees/m6/build-log.md`, with raw logs beside it:
`release-build.txt`, `test-suite.txt`, `test-suite-exit.txt`, `build-app.txt` and `package-dmg.txt`. These files are
under `.claude/worktrees/`, which `.gitignore` excludes, so they exist only on the development Mac and are not part of
the repository.

The build left the main repository unchanged: same HEAD, clean, no tag, remotes untouched. This record is the only
file added since.

## The suite and warnings

### Warnings

| Build | Exit | Warnings | Errors |
|---|---|---|---|
| `bash scripts/swift.sh build -c release`, from scratch | 0 (14 s) | 0 | 0 |
| Debug build inside `bash scripts/swift.sh test` | — | 0 | 0 |
| `scripts/build-app.sh` | 0 | 0 | — |
| `scripts/package-dmg.sh` | 0 | 0 | — |

- The criteria 6–10 check counted `warning:` lines in the four raw logs and found 0 in each.
- `grep -i warning` on the test output finds 16 lines. All are test or benchmark item names, not compiler warnings.
- The only warnings anywhere were from `hdiutil`, saying that `attach` and `detach` are deprecated in favour of
  `diskutil`.

### Suite totals

`bash scripts/swift.sh test`, exit 0, 94 s (`test-suite-exit.txt` reads "exit=0 seconds=94").

| Bundle | Executed | Skipped | Failures |
|---|---:|---:|---:|
| RedactionBenchmarkTests | 392 | 5 | 0 |
| NexusVerificationTests | 27 | 4 | 0 |
| NexusStorageTests | 16 | 0 | 0 |
| NexusIntelligenceTests | 142 | 1 | 0 |
| NexusDesktopTests | 256 | 7 | 0 |
| NexusCaptureTests | 26 | 0 | 0 |
| **Total** | **859** | **17** | **0** |

- 842 passed and 17 were skipped. No failure was unexpected.
- The criteria 6–10 check confirmed the NexusDesktopTests and NexusCaptureTests lines in the log. It did not re-add the
  total.
- All 17 skips are opt-in tests whose switches were not set:
  - held-out run, held-out check, OCR pilot, OCR full run and the IBAN line-by-line test;
  - 4 live container tests;
  - live Ollama;
  - 7 on-screen render tests.
- ConcealmentPolicyTests ran and passed, 2 of 2. BenchmarkRunTests (the redaction regression gate), RubricTests and
  RedactionTests also passed.
- The view-model tests use injected fakes (CLAUDE.md), and the consent and reset tests named below are mocked. A
  passing suite is not end-to-end verification.

### Not run for this commit

- The opt-in live Ollama and container tests. The roadmap says they last passed on 2026-12-03 code.
- `bash scripts/test-runner.sh`.
- `scripts/benchmark-inference.sh --check`.
- The held-out run, the held-out check and the OCR runs, which need the owner's go-ahead or a long run.

## The smoke launch, and what it does not show

- `hdiutil attach -readonly -nobrowse` mounted the image at `/Volumes/NEXUS AI`, read-only and nobrowse.
- `open` exited 0. After 15 s, `pgrep` showed pid 37122 running from the volume, using about 107 MB.
- `osascript ... quit` exited 0 and the app was gone within 1 s, so no kill was needed. No crash report appeared.
- `hdiutil detach` ejected the disk.
- Nothing was captured: no screenshots, no microphone, no screen recording.

What it does not show:

- **No quarantine, no Gatekeeper.** The image was built locally and never downloaded, so macOS did not quarantine it,
  and Gatekeeper's first-open block and override were not exercised. The checksum check on a copy is likewise a local
  copy without a quarantine attribute, not a download from a release.
- **No window.** Only the process was watched. No window, page or permission prompt was looked at, so this is not an
  on-screen check and counts for none of docs/ON_SCREEN_CHECKS.md.
- **One Mac.** It ran on the development Mac, on macOS 27.4 only. It was not recorded as a fresh standard account. It
  is not criterion 3's stranger's path.

## The criteria

Status is for this candidate, `34a1b4d`. "Whose" says who can do what is left. Line numbers are those the checks
cited at `34a1b4d`.

| # | Criterion | Status | Evidence | What is left | Whose |
|---|---|---|---|---|---|
| 1 | Every on-screen check has a result | Not met | `grep -c '☐ pass ☐ fail' docs/ON_SCREEN_CHECKS.md` prints 29; the file has 36 checks and 7 ticked passes (DESK-24.1–5 and 7, DESK-R1.1, 2026-12-04 to 2026-12-08). Every commit those results name has 8 to 21 later commits that touch the bundle's build inputs (236420a: 21; 46d2a97 and ae5fe67: 8 each), counted with the criterion's pathspec. No on-screen check has been run on the `34a1b4d` bundle, and the smoke launch is not one. | Run all 36 checks on the `34a1b4d` bundle, or record owner-accepted deferrals; then re-run the two commands. | Owner; agent re-runs the commands |
| 2 | Every known defect has a decision | Partly met | HANDOVER.md "Known bugs" (line 1036) has 98 rows: 57 open (12 high, 8 medium, 37 low), 22 partly fixed, 19 unconfirmed (counted row by row; HANDOVER first stated 97, 56 and 11), each with a severity, status, proposed decision and evidence (2026-12-27 log row). The decisions are proposals. CRIT-2 names two different items. The check did not re-read the table row by row. | Confirm or change severities and decisions; retire one CRIT-2. For each row marked fixed, check that its regression test fails on the parent commit (needs a build). Re-check PANEL.5, OLLAMA-PORT and STO-3. | Owner decides; agent checks |
| 3 | It has run beyond the development Mac | Not met | `LSMinimumSystemVersion` is 14.0. benchmarks/results/ holds four records, none of them a stranger's path, a macOS 14 run or a second Mac. This candidate ran only on macOS 27.4 on the development Mac, without quarantine. | The stranger's path on macOS 14 (or raise the minimum) and on one other Mac, in a fresh standard account, with a quarantined download and every Gatekeeper step and prompt recorded word for word. The notes' "macOS 27.3" wording needs updating. | Owner |
| 4 | The stated requirements match what was tested | Partly met | The notes (line 23) and the site (lines 199 and 267) name qwen3-coder:30b, about 19 GB, heavy swapping on a 24 GB Mac, smaller models unmeasured. No model digest and no memory requirement is stated. benchmarks/results/ has no typed-answer or Mock-review run record. No record was found for the 30–40 % CPU on another Space. README.md was not checked in detail. | Add the digest and the memory statement once a run record exists; check README.md and Known issues. Judge which CPU or swap figures are high; measure (M4) or accept that smaller Macs stay untested. | Agent; owner judges |
| 5 | The privacy controls are accessible | Not met | Keyboard and VoiceOver checks exist only for the review card (DESK-R1.6), the answer panel (PANEL.7) and the Mock studio (MOCK.5, MOCK.6), all blank. No check title names the consent checkbox, Start or Stop mic, Choose window or display, cloud consent and sharing switches, or "Delete saved data" (the check text was not searched). No contrast is measured; the secondary text's 3.9:1 in Light is an estimate. | Write the missing checks and a contrast procedure. Run them with VoiceOver and the keyboard. Decide the secondary text colour. | Agent writes; owner runs and decides |
| 6 | A clean build and suite | Partly met | Clean clone of `34a1b4d`: 0 warnings; 859 tests, 17 skipped, 0 failures. | Live Ollama and container tests on this commit, or on one with no change to the code they test; `bash scripts/test-runner.sh`; `scripts/benchmark-inference.sh --check`; record the results in HANDOVER.md and PROJECT_STATUS.md. | Agent or owner (the live tests need Ollama and Colima, and memory is tight) |
| 7 | Redaction is measured | Partly met | BenchmarkRunTests, the regression gate, passed in this candidate's suite. No held-out result exists. | The held-out run, with the owner's go-ahead (every run is recorded); then publish the results and known gaps in benchmarks/results/ and docs/CAPTURE.md. | Owner, then agent |
| 8 | Consent is enforced in the model, and nothing is hidden | Partly met | Since M3 (`f59b127`, 2026-12-19) Workspace and CaptureService enforce consent. CaptureConsentTests has 10 mocked tests and 2 source checks; the source checks and ConcealmentPolicyTests (2 of 2) passed in this candidate's log. HANDOVER.md records 11 of 13 guard mutants killed, one rejected by the compiler, one equivalent; whether the two named mutations were among them is unconfirmed. docs/THREAT_MODEL.md line 22 still lists the name search as a gap. | The owner's review of the whole app at the release commit for anything that hides it, including a search for `SLSSetWindowSharingState` and names built at run time, recorded in HANDOVER.md. The on-screen consent check. Confirm or run the two named mutations. | Owner (review, on-screen); agent (mutations) |
| 9 | Cloud is verified or labelled | Not met | No cloud provider has ever been called (HANDOVER.md, CLOUD-LIVE). "Tested with mocks only" appears in the notes (line 32) and on the site (line 238), without "experimental". The app has no label (the Cloud provider card, SettingsPanel.swift line 160), nor does README.md. | Label cloud "experimental, tested with mocks only" in the app (with a test), the notes and the site; or record one live call. | Agent (labels); owner supplies a test key for a live call |
| 10 | The privacy documents match the release | Not met | docs/THREAT_MODEL.md line 3 still says "present in the code on 2026-12-08", though it changed on 2026-12-19 (`f59b127`); PRIVACY.md is undated and last changed before M3. Gaps entries missing from the notes' Known issues include erase keeping keys (STO-8), the answer panel's possible self-capture (PANEL.5), the lighter filter on transcripts and profiles, unfrozen OCR text, cloud consent read only when a request starts, and vault metadata leaks. Unverified inference from the 10 and 12 checks: Gaps still lists STO-8, which `c00c202` changed. No claim check or Gaps match has been done. | Run the claim check of both documents against the code; write the Gaps-to-Known-issues match; confirm the reasons. | Agent; owner confirms |
| 11 | Security reports have a working channel | Not met | SECURITY.md calls this a development build, names no supported versions, and offers private reporting only "if" it is enabled. HANDOVER.md has no owner confirmation of the setting. DOCS-PRIVSEC (low, unconfirmed) is unchecked. | Enable private vulnerability reporting and record it. After the owner decides the release's status, rewrite SECURITY.md and claim-check it. | Owner; then agent |
| 12 | A full reset removes everything | Partly met | `c00c202` adds "Delete everything" (STO-8): it resets provider and inference settings, deletes API keys (`Credentials.deleteAllAPIKeys`) and erases the vault. DeleteEverythingTests.swift has 11 mocked tests; 12 of 13 mutants were caught, the survivor being the real Keychain deletion, which no test touches. Not checked on screen; name, wording and styling are provisional. | Add the on-screen check to docs/ON_SCREEN_CHECKS.md (optionally a real-Keychain test with a throwaway service name). Approve the wording and styling, then run the check. | Agent; owner |
| 13 | Removing the app completely is documented | Not met | docs/INSTALLATION.md, README.md and the release notes have no removal section. | Write the section in INSTALLATION.md and the notes; follow it in a temporary account and confirm nothing remains. | Agent writes; owner or a temporary-account run verifies |
| 14 | Upgrading keeps the user's data | Not met | STO-5 is open (no vault format version; `CREATE TABLE IF NOT EXISTS`). STO-6 and VAULT-INTEGRITY are open. STO-3 is unconfirmed and untested. STO-2 waits for Developer ID. No fixture test was found (the Tests folder was not fully searched), and no upgrade has been tried. | A fixture test that opens a vault written by the previous build's code (and a format version if the format changes). An on-screen upgrade record in a temporary account. | Agent (test); owner (record) |
| 15 | The signing path is decided and works | Not met (not decided) | No decision is recorded. This candidate is ad hoc: flags 0x10002 (adhoc,runtime), TeamIdentifier not set, `spctl` rejected (exit 3), as expected. It was not quarantined, and no second person or Mac has verified override steps. | Choose signed (Developer ID and notarisation, done by the owner only) or ad hoc (record it). A second person or Mac verifies the steps on each macOS version the notes name. Write the override steps after the decision. | Owner; second person; agent writes |
| 16 | The build says what it is | Not met (expected for a development build) | 1.0.0 (1). SettingsPanel.swift line 240 hard-codes "Development version", 1.0.0; line 249 says "Development build". No test covers the labels. About was not looked at on screen. | Add a label test, read the version from the bundle, drop the labels for a release and match the tag. Decide the version and tag. Look at About on the release image. | Agent; owner decides; both look |
| 17 | The image is the tagged commit, and its checksum holds after a download | Partly met | Clean clone; SOURCE.txt names `34a1b4d` with no "uncommitted changes" note; `hdiutil verify` VALID and SHA-256 matching (both re-run). No tag exists. Nothing is published; the `shasum -c` OK on a local copy does not count. | Name the tag; create it only with the owner's approval; publish; then download and run `shasum -a 256 -c`. A tag at any later commit, including one that only adds this record, changes SOURCE.txt and the checksum, so it needs a rebuild in a clean clone. | Owner; agent with approval |
| 18 | Every public claim cites a record | Not met | The site was claim-checked on 2026-12-10 (160 checks) and the notes from 2026-12-10 to 2026-12-12 (77 checks, `d2210f8`); neither since. docs/releases/v1.0.0-dev.1.md names `46d2a97`, the old SHA-256 and a 353-test suite. | Update the notes for this candidate (commit, checksum, test totals, launch record); run a fresh claim check of the notes, README.md and site/; review it; record it in HANDOVER.md. | Agent; owner reviews |
| 19 | The licence obligations are met, and control claims match what exists | Partly met | LICENSE, NOTICE, COPYRIGHT, THIRD_PARTY_LICENSES.md, PRIVACY.md and SOURCE.txt are in the bundle (whether they are current was not re-checked). No tag, so the corresponding source is not yet "the release's tag". docs/THREAT_MODEL.md line 116 lists the SBOM scripts as a control; `scripts/app-sbom.py` hard-codes 1.0.0 (line 19) and keeps ", weak", and this binary has 14 weak-linked libraries (`otool -L`). No SBOM exists. | Choose: fix `app-sbom.py` (version from Info.plist, strip ", weak", a test) and compare its output on the image's binary with `otool -L`; or drop the SBOM line from the threat model. The tag (17). | Owner chooses; agent does it |
| 20 | A withdrawal plan exists before anything is published | Not met | SECURITY.md and GOVERNANCE.md have no withdrawal section. `gh-pages` exists locally and on `origin`. | Draft the SECURITY.md section; approve it; dry-run the website step on an unpublished branch. | Agent drafts; owner approves |
| 21 | The branding review is done | Not met (not done) | docs/BRANDING.md asserts no clearance; HANDOVER.md (lines 72 and 1203) says the review with counsel has not been done. docs/ASSIGNMENT-DRAFT.md is also unreviewed by counsel. | The owner's review with counsel, recorded. | Owner |
| 22 | The owner approves | Not met | No tag or release. The earlier approval (2026-12-10 to 2026-12-12) was for `v1.0.0-dev.1` at `46d2a97`; the GitHub CLI sign-in failed and the owner deferred on 2026-12-12. Nothing approves `34a1b4d`. | Approve the exact commit, in words quoted in HANDOVER.md, and sign in to the GitHub CLI. | Owner |
| — | Development pre-release floor | Not met | 1 of 7 items met, 3 partly met, 3 not met (table below). | See the items. | Owner and agent |

### The pre-release floor, item by item

| Item | Status | Evidence | What is left |
|---|---|---|---|
| Labelled a development build in the release title, the notes and About | Partly met | Both About labels are in the code, and the image name says "development". The notes were drafted for `46d2a97`. No release title exists yet. | Rewrite the notes for this candidate; give the release a development title when publishing. |
| Clean checkout of a tagged commit, SOURCE.txt naming it | Partly met | The clean clone and SOURCE.txt are verified. No tag. | The tag, with the owner's approval. |
| Full suite with 0 failures, ConcealmentPolicyTests included | Met (per the build log; the checks did not re-run it) | 859 executed, 17 skipped, 0 failures, exit 0; ConcealmentPolicyTests 2 of 2. | Nothing, unless the tag moves to a later commit. |
| Launched from the image at least once, M1 findings in Known issues | Partly met | Launched (pid 37122), quit cleanly, no crash report; only the process was watched. The notes still describe `46d2a97`. Whether M1's findings are all in Known issues was not checked. | Update the notes: record this launch, remove the "not launched" wording, claim-check Known issues. |
| Notes list what it has not passed | Not met | The notes have not been regenerated against the current criteria. | Regenerate them; this record can be the source. |
| Published SHA-256 checked with `shasum -a 256 -c` on a download | Not done | Nothing is published. | Straight after publishing. |
| The owner approves publishing (criterion 22) | Not met | See criterion 22. | Owner. |

## Owner-only steps

- Decide whether to publish a development pre-release from `34a1b4d`, or from a later commit after a clean rebuild;
  name the tag; approve it in words quoted in HANDOVER.md; sign in to the GitHub CLI (17, 22, floor).
- Run the 36 on-screen checks on the `34a1b4d` bundle or record deferrals (1); later, the consent (8), "Delete
  everything" (12) and keyboard and VoiceOver (5) checks once written.
- Confirm or change the defect decisions, and retire one of the two CRIT-2 items (2).
- Run, or arrange, the stranger's path on macOS 14 and on a second Mac (3), and decide the signing path (15).
- Give or withhold the go-ahead for the held-out redaction run (7).
- Review the app for anything that hides it from capture, and record the review (8).
- Supply a test key for one live cloud call, or accept the "experimental, tested with mocks only" labels (9).
- Turn on and confirm GitHub private vulnerability reporting (11).
- Decide the SBOM fix or its removal (19), approve the withdrawal plan (20), and do the branding review with counsel
  (21).
- Judge the CPU and swap figures (4), the secondary text colour (5), the "Delete everything" wording (12) and the
  release version (16), and approve any deferral.

## Out-of-date Now lines

These roadmap "Now:" lines no longer match the repository or this candidate:

- **3.** "Only macOS 27.3, on one Mac." The development Mac now runs macOS 27.4, on which this candidate was built and
  launched. Still one Mac; the status is unchanged.
- **6.** It names `46d2a97` and a 353-test suite. For `34a1b4d`: 0 warnings, 859 tests, 17 skipped, 0 failures. The live
  tests still last passed on 2026-12-03 code. Still partly met.
- **7.** "No release commit has been measured." The regression gate has now passed on a clean clone of the candidate
  `34a1b4d`, which is not yet a tagged release commit. Still partly met.
- **8.** "Not met. Consent is enforced in the view." Since M3 (`f59b127`, 2026-12-19) it is enforced in the model, with
  mocked tests and source checks, and docs/THREAT_MODEL.md says so. Now partly met.
- **10.** Out of date in detail. One of its examples of a missing Gaps entry, consent enforced only in the view, no
  longer describes the code after M3. The release notes it compares against were written for `46d2a97`. Still not
  met.
- **12.** "Erase keeps the API keys and the settings." Since `c00c202` (2026-12-20) "Delete everything" removes them,
  with mocked tests only. Now partly met.
- **17.** "Met for the `v1.0.0-dev.1` image." That image, built from `46d2a97` with SHA-256 `2b240e3b…`, is no longer
  the candidate. For `34a1b4d` it is partly met: no tag and no download.

The other fifteen still match. Two notes:

- **1.** The 29-of-36 and 7-ticked counts match. The criteria 1–5 check's summary called the counts "drifted slightly",
  but its own detailed count found them matching and named no drift.
- **18 and 19.** True as written, but they describe the `46d2a97` notes and image, not this candidate.

Other records out of date:

- PROJECT_STATUS.md "Release readiness" puts criterion 2 among those not met, although the roadmap has said partly met
  since 2026-12-27. This check also finds 8 and 12 partly met, and finds 17 and 19 only partly met for this candidate,
  where that line calls them met for the development image.
- docs/releases/v1.0.0-dev.1.md names `46d2a97`, SHA-256 `2b240e3b…`, 353 tests and macOS 27.3.
- This build is not yet recorded in HANDOVER.md or PROJECT_STATUS.md, as criterion 6 asks. This record changed no other
  file.
