# Development status

Product owner: Vineet Bhatt. Target release: 1.0.0. Working name: NEXUS AI.

## Milestones and acceptance evidence

These five milestones are the original plan. They do not match the weighted milestones M1 to M11 of [PROJECT_STATUS.md](../PROJECT_STATUS.md) one to one, so each status line names the rows there that hold the figures. The status words are that file's, as last updated on 2026-12-31.

1. Inspect the machine and confirm an available inference model. Read the actual Ollama inventory and complete one loopback chat.
   - **Status:** verified live: the Ollama inventory and streaming with `qwen3-coder:30b` (PROJECT_STATUS.md, M8).
2. Build separately testable native capture, inference, verification, and encrypted storage modules. Exercise them with synthetic inputs.
   - **Status:** partially implemented. The full suite exercises the modules with synthetic inputs; capture is implemented but untested, and no test uses audio hardware (PROJECT_STATUS.md, M1, M3 to M6 and M9).
3. Connect the modules to a SwiftUI desktop application. Test mock practice, model streaming, privacy settings, the source picker and code verification through their supported entry points.
   - **Status:** implemented but untested. The bundle launches and shows its main window; individual pages are not yet exercised (PROJECT_STATUS.md, M2).
4. Measure latency on this Mac, test release builds, launch the packaged app, render its window and verify the installer checksum.
   - **Status:** partially implemented. The verifier's latency and the local model's time to first text are measured, but not memory, CPU or transcription latency; three development DMGs were built, all three passed `hdiutil verify` and two also passed a checksum check; the app was launched from one, but only its process was watched, not its window. Not releasable (PROJECT_STATUS.md, M10, M11 and Release readiness).
5. Prepare the Git history, dependency and ownership records, release workflows and a landing page. The owner adopted AGPL-3.0-only and published the repository on 2026-11-30; branding remains an owner decision.
   - **Status:** partially implemented. The history, the licence and third-party records and the download page exist; there is no CI, release workflow or published release (PROJECT_STATUS.md, M1 and M11).

## Architecture decisions

Use a macOS 14+ SwiftPM executable bundled as an AppKit/SwiftUI application. Use on-device Speech and Vision and the ScreenCaptureKit source picker. Ollama receives loopback requests, and cloud routing requires consent. Use encrypted record payloads in SQLite with a Keychain-held AES key. Place untrusted code execution in a separate Linux VM via a restricted container. Keep capture text and interview prompts outside command execution paths.

## Initial inventory

Apple M4 Pro (12 CPU cores), 24 GB memory, arm64 macOS 27.3 (26C5047e). Swift 6.4.2, Apple Clang 21.0.0, Xcode 27.2 installed, Command Line Tools selected. Git 2.55.0 with an existing author identity. The original workspace contained no repository. Local Ollama inventory includes qwen3-coder:30b. No Developer ID signing identity appeared in the initial check. No release has been published yet: docs/releases/ holds the notes of an unpublished development build and a release-candidate check. See PROJECT_STATUS.md for tested outcomes and outstanding work.
