// Copyright (c) 2026 Vineet Bhatt
//
// Opt-in timings of the hot paths that run on every request or reply (M10). Skipped unless
// NEXUS_PERF=1, so default runs stay fast:
//
//     NEXUS_PERF=1 bash scripts/swift.sh test --filter HotPathPerformanceTests
//
// Each test runs XCTest's measure block with XCTClockMetric for 20 iterations and prints one
// "NEXUS-PERF" line with the nearest-rank P50 and P95 of one call. Nothing is asserted about time:
// the numbers depend on the machine, its load and the build (debug unless `-c release`). The inputs
// are synthetic text written by the test (HotPathInputs); HotPathGrowthTests checks that each one runs
// its whole path. The rubric reply stands in for a model's output (mocked input); every function
// timed runs for real. No model, network or Keychain is used.
import Foundation
import XCTest
@testable import NexusIntelligence

final class HotPathPerformanceTests: XCTestCase {
    func testRedactingA48KBPrompt() throws {
        let prompt = HotPathInputs.prompt(bytes: 48_000)
        try measureHotPath("Prompt.redact", detail: "48,000-byte prompt with code and fake secrets") {
            Prompt.redact(prompt).utf8.count
        }
    }

    func testDecodingA16KBRubricReply() throws {
        let criteria = Rubric.criteria(for: RubricFamily.technical)
        let answer = HotPathInputs.prose(bytes: 4_096, seed: 2)
        let reply = HotPathInputs.rubricReply(bytes: RubricDecoder.maximumOutputBytes, criteria: criteria,
                                              answer: answer)
        try measureHotPath("RubricDecoder.decode",
                           detail: "16,384-byte reply, 4 criteria scored, 4,096-byte answer") {
            guard case .scored(let rows) = RubricDecoder.decode(reply, criteria: criteria, answer: answer) else {
                return 0
            }
            return rows.count
        }
    }

    func testGroundingAQuoteInA48KBAnswer() throws {
        let answer = HotPathInputs.prose(bytes: 48_000, seed: 2)
        let quote = HotPathInputs.quote(in: answer, from: 0.95, characters: 200)
        try measureHotPath("EvidenceGrounding.isGrounded",
                           detail: "\(quote.count)-character quote near the end of a 48,000-byte answer") {
            EvidenceGrounding.isGrounded(quote, in: answer) ? 1 : 2
        }
    }

    func testEstimatingTokensIn64KB() throws {
        let text = HotPathInputs.mixedText(bytes: 65_536)
        try measureHotPath("TokenEstimate.tokens", detail: "65,536 bytes of prose, code and mixed scripts") {
            TokenEstimate.tokens(in: text)
        }
    }

    func testClassifyingATypicalQuestion() throws {
        let request = InterviewRequest(question: HotPathInputs.typicalQuestion)
        try measureHotPath("Difficulty.classify",
                           detail: "\(HotPathInputs.typicalQuestion.utf8.count)-byte typed question, "
                               + "1,000 calls per iteration", batch: 1_000) {
            Difficulty.classify(request) == .quick ? 1 : 2
        }
    }

    func testClassifyingA48KBQuestion() throws {
        let request = InterviewRequest(question: HotPathInputs.prose(bytes: 48_000, seed: 3))
        try measureHotPath("Difficulty.classify", detail: "48,000-byte typed question") {
            Difficulty.classify(request) == .deep ? 1 : 2
        }
    }

    func testPreparingA64KBTranscript() throws {
        let transcript = HotPathInputs.transcript(bytes: 65_536)
        try measureHotPath("TranscriptExcerpt.prepare",
                           detail: "65,536-byte transcript redacted and clipped to 8,000 bytes") {
            TranscriptExcerpt.prepare(transcript).utf8.count
        }
    }

    func testClippingA48KBReference() throws {
        let reference = HotPathInputs.prompt(bytes: 48_000)
        try measureHotPath("Prompt.clipped",
                           detail: "48,000-byte reference to 10,000 bytes, 100 calls per iteration",
                           batch: 100) {
            Prompt.clipped(reference, limit: 10_000).utf8.count
        }
    }
}
