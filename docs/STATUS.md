# Development status

Product owner: Vineet Bhatt. Target release: 1.0.0. Working name: NEXUS AI.

## Milestones and acceptance evidence

1. Inspect the machine and confirm an available inference model. Read the actual Ollama inventory and complete one loopback chat.
2. Build separately testable native capture, inference, verification, and encrypted storage modules. Exercise them with synthetic inputs.
3. Connect the modules to a SwiftUI desktop application. Test mock practice, model streaming, privacy settings, the source picker and code verification through their supported entry points.
4. Measure latency on this Mac, test release builds, launch the packaged app, render its window and verify the installer checksum.
5. Prepare the Git history, dependency and ownership records, release workflows and a landing page. The owner adopted AGPL-3.0-only and published the repository on 2026-11-30; branding remains an owner decision.

## Architecture decisions

Use a macOS 14+ SwiftPM executable bundled as an AppKit/SwiftUI application. Use on-device Speech and Vision and the ScreenCaptureKit source picker. Ollama receives loopback requests, and cloud routing requires consent. Use encrypted record payloads in SQLite with a Keychain-held AES key. Place untrusted code execution in a separate Linux VM via a restricted container. Keep capture text and interview prompts outside command execution paths.

## Initial inventory

Apple M4 Pro (12 CPU cores), 24 GB memory, arm64 macOS 27.3 (26C5047e). Swift 6.4.2, Apple Clang 21.0.0, Xcode 27.2 installed, Command Line Tools selected. Git 2.55.0 with an existing author identity. The original workspace contained no repository. Local Ollama inventory includes qwen3-coder:30b. No Developer ID signing identity appeared in the initial check. No release report exists yet. See PROJECT_STATUS.md for tested outcomes and outstanding work.
