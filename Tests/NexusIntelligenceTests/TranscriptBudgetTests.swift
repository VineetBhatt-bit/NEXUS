// Copyright (c) 2026 Vineet Bhatt
//
// Transcript budget tests (DESK-R1 step 2). Unit tests of the prompt builder: no model, network
// or capture is involved. In a small local window the other references shrink first, and the
// transcript is shortened only when that is not enough, which the prompt then reports.
import Foundation
import XCTest
@testable import NexusIntelligence

final class TranscriptBudgetTests: XCTestCase {
    private let ask = "Answer the spoken question."
    private let model = LocalModel(name: "m", size: 1, supportsVision: false)

    func testOtherReferencesShrinkBeforeTheTranscript() throws {
        // The transcript fits its 8,000-byte excerpt, and the window has room for it only once the
        // screen text, profile and earlier turns are shortened. They give way; it is sent whole.
        let transcript = lines(bytes: 6_000)
        let bulky = String(repeating: "Worked on caching, queues and storage engines for many years. ", count: 160)
        let answer = String(repeating: "An earlier answer. ", count: 80)
        let turns = (0..<4).map { InterviewTurn(question: "Earlier question \($0)?", answer: answer) }
        let request = InterviewRequest(question: ask, mode: .live, history: turns, resume: bulky, screen: bulky,
                                       transcript: transcript)
        let window = try LocalBudget(model: model, requestedContext: 8_192, requestedOutput: 2_048, image: false)
        let built = try Prompt.build(request, cloudScope: nil, tokenBudget: window.inputTokens)
        let json = try payload(built.messages)
        XCTAssertEqual(json["transcriptEvidence"] as? String, TranscriptExcerpt.prepare(transcript), "Sent whole")
        XCTAssertFalse(built.transcriptShortened)
        XCTAssertTrue((json["screenEvidence"] as? String)?.contains("omitted") == true, "Control: screen text shrank")
    }

    func testAShortenedTranscriptIsReportedAndKeepsItsNewestLines() throws {
        let all = lines(bytes: 9_000)
        let request = InterviewRequest(question: ask, mode: .live, transcript: all)
        let small = try LocalBudget(model: model, requestedContext: 3_072, requestedOutput: 256, image: false)
        let built = try Prompt.build(request, cloudScope: nil, tokenBudget: small.inputTokens)
        let evidence = try XCTUnwrap(payload(built.messages)["transcriptEvidence"] as? String)
        XCTAssertTrue(built.transcriptShortened)
        XCTAssertLessThanOrEqual(evidence.utf8.count, TranscriptExcerpt.byteLimit / 2)
        XCTAssertTrue(evidence.hasSuffix(try XCTUnwrap(all.components(separatedBy: "\n").last)))
        // Without a budget (the cloud route) nothing is shortened.
        XCTAssertFalse(try Prompt.build(request, cloudScope: [.transcript]).transcriptShortened)
        // Clipping to the 8,000-byte excerpt is not shortening: that is what the user could review.
        let wide = try LocalBudget(model: model, requestedContext: 16_384, requestedOutput: 4_096, image: false)
        XCTAssertFalse(try Prompt.build(request, cloudScope: nil, tokenBudget: wide.inputTokens).transcriptShortened)
    }

    func testTheOtherReferencesReachTheirFloorBeforeTheTranscriptShrinks() throws {
        // The transcript must be shortened even after the others are at their floor.
        let bulky = String(repeating: "Worked on caching, queues and storage engines for many years. ", count: 160)
        let answer = String(repeating: "An earlier answer. ", count: 80)
        let turns = (0..<4).map { InterviewTurn(question: "Earlier question \($0)?", answer: answer) }
        let request = InterviewRequest(question: ask, mode: .live, history: turns, resume: bulky, screen: bulky,
                                       transcript: lines(bytes: 9_000))
        let window = try LocalBudget(model: model, requestedContext: 3_072, requestedOutput: 1_024, image: false)
        let built = try Prompt.build(request, cloudScope: nil, tokenBudget: window.inputTokens)
        let json = try payload(built.messages)
        XCTAssertTrue(built.transcriptShortened, "Control: the transcript had to shrink")
        let marker = Prompt.clipMarker.utf8.count
        XCTAssertLessThanOrEqual((json["screenEvidence"] as? String)?.utf8.count ?? .max, 10_000 / 32 + marker)
        XCTAssertLessThanOrEqual((json["candidateFacts"] as? String)?.utf8.count ?? .max, 8_000 / 32 + marker)
        XCTAssertEqual((json["priorTurns"] as? [Any])?.count, 1)
    }

    func testClippingNeverMakesAReferenceLonger() {
        // Text just over a limit is kept whole: clipped, it would gain the marker and grow.
        let justOver = String(repeating: "a", count: 260)
        XCTAssertEqual(Prompt.clipped(justOver, limit: 250), justOver)
        let longer = String(repeating: "a", count: 300)
        XCTAssertLessThan(Prompt.clipped(longer, limit: 250).utf8.count, longer.utf8.count)
        XCTAssertTrue(Prompt.clipped(longer, limit: 250).contains("omitted"))
    }

    // MARK: Helpers

    /// Whole transcript lines of about 64 bytes, totalling at least `bytes` with their line breaks.
    private func lines(bytes: Int) -> String {
        var result: [String] = []
        var total = 0
        var index = 0
        while total < bytes {
            let source = index.isMultiple(of: 2) ? "System audio" : "Microphone"
            let line = "\(source): line \(index) talks about queues, stacks and hash maps."
            result.append(line)
            total += line.utf8.count + 1
            index += 1
        }
        return result.joined(separator: "\n")
    }

    private func payload(_ messages: [Prompt.Message]) throws -> [String: Any] {
        let content = try XCTUnwrap(messages.last?.content)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(content.utf8)) as? [String: Any])
    }
}
