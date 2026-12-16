// Copyright (c) 2026 Vineet Bhatt
// The app's redaction functions as the benchmark's redactors (harness step 5; PROTOCOL.md, "What is measured"). This
// file, BenchmarkRunTests.swift and Harness/OCRReading.swift (the OCR path's reader, step 6) are the only files of the
// target that may import the redaction modules (GeneratorImportTests checks it). Nothing here changes or reimplements
// a redaction rule: each path calls the app's own function, and `Prompt.redact`, which is internal, is reached through
// `@testable import`.

import NexusCapture
@testable import NexusIntelligence

enum RealPaths {
    /// The function or composition of functions each path scores (`HarnessPath.functionName` names it).
    static func redactor(for path: HarnessPath) -> (String) -> String {
        switch path {
        case .text:
            return { ScreenPrivacy.redact($0) }
        case .promptRedact:
            return { Prompt.redact($0) }
        case .transcriptExcerpt:
            return { TranscriptExcerpt.redacted($0) }
        case .screenToPrompt:
            return { Prompt.redact(ScreenPrivacy.redact($0)) }
        }
    }
}
