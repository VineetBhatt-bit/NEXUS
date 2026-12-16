# Third-party notices and provenance

NEXUS AI integrates system libraries and optional external services. Original project material is licensed under AGPL-3.0-only. Third-party terms remain with their respective rights holders.

| Component | How it is used | Source and terms |
| --- | --- | --- |
| Apple SDKs and macOS frameworks | The installed OS supplies SwiftUI, AppKit, AVFoundation, ScreenCaptureKit, Speech, Vision, Security, Core Image, PDFKit and related frameworks. | [Apple developer agreements](https://developer.apple.com/support/terms/). No framework binary is copied into the installer. |
| Swift toolchain and runtime | Xcode compiles the app. The system supplies the runtime libraries referenced by the Mach-O. | [Swift license](https://www.swift.org/LICENSE.txt), Apache-2.0 with runtime library exception as applicable. |
| SQLite | The Swift shim binds the system `libsqlite3`. | [SQLite public-domain dedication](https://sqlite.org/copyright.html). |
| Ollama | Optional separately installed model service. NEXUS calls its local HTTP API and distributes no Ollama binary. | [Ollama source and license](https://github.com/ollama/ollama/blob/main/LICENSE). |
| Qwen3-Coder | Optional separately obtained model. The benchmark identifies the local Ollama tag. Check the exact model and its terms before redistribution. | [Qwen3-Coder-30B-A3B-Instruct model card](https://huggingface.co/Qwen/Qwen3-Coder-30B-A3B-Instruct). No weights or datasets in the installer. |
| Docker CLI, Colima, Debian packages | Optional external Linux verification toolchain. The app bundle contains the verifier client. The runner image is built separately. | [Docker CLI](https://github.com/docker/cli), [Colima](https://github.com/abiosoft/colima), [Debian package copyrights](https://www.debian.org/doc/debian-policy/ch-docs.html). See the runner inventory script and copyright files inside each image. |
| Cloud services | Optional, chosen and configured by the owner. | The provider's terms apply to service use. No credentials or service access are included. |
| IBAN country formats | The redaction benchmark's test code (`Tests/RedactionBenchmarkTests/Generator/IbanTable.swift`) copies each country's code and BBAN pattern from python-stdnum's `stdnum/iban.dat` at commit 6070c60af5d4eb747551963105d8a12e3e1d24ff, whose header says it was generated from the SWIFT IBAN Registry, release 101. Test code only: nothing from it is in the app. | [python-stdnum](https://github.com/arthurdejong/python-stdnum) by Arthur de Jong, [GNU LGPL 2.1 or later](https://github.com/arthurdejong/python-stdnum/blob/6070c60af5d4eb747551963105d8a12e3e1d24ff/COPYING). |

The original vector mark is in `assets/mark.svg`. The app icon derives from this source. Native SF Symbols are loaded through system APIs. UI screenshots in the site are rendered from the app with synthetic or empty session state. The repository contains synthetic test inputs, handwritten practice prompts, and AI-assisted implementation work. No third-party training corpus is distributed.

Generate the release-specific application inventory with `python3 scripts/app-sbom.py "dist/NEXUS AI.app/Contents/MacOS/NexusDesktop"`. Export the installed verifier image inventory with `scripts/verification-sbom.py full`. The optional model inventory is user-specific and can change independently of this package.
