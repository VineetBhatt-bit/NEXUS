// Copyright (c) 2026 Vineet Bhatt
//
// Transcript line tests (DESK-R1 step 3). Unit tests: speech updates are fed straight to the
// capture controller, so no microphone, speech recognizer or permission is involved.
import XCTest
@testable import NexusCapture

@MainActor
final class TranscriptLineTests: XCTestCase {
    private let system = TranscriptLine.systemAudio
    private let microphone = TranscriptLine.microphone

    func testLinesMirrorTheTranscriptAndAFinalLineStaysFixed() {
        let capture = CaptureController()
        let first = UUID()
        let second = UUID()
        capture.receive(update(first, "What is a", final: false, language: "en-GB"), source: system)
        capture.receive(update(first, "What is a heap?", final: true, language: "en-US"), source: system)
        capture.receive(update(first, "changed after it was final", final: true, language: "hi-IN"), source: system)
        XCTAssertEqual(capture.detectedLanguage, "en-US", "An update ignored for a final line changes nothing")
        capture.receive(update(second, "Let me think", final: false, language: "en-IN"), source: microphone)

        XCTAssertEqual(capture.lines.map(\.rendered), ["System audio: What is a heap?", "Microphone: Let me think"])
        XCTAssertEqual(capture.lines.map(\.isFinal), [true, false])
        XCTAssertEqual(capture.lines.map(\.id), [first, second])
        XCTAssertEqual(capture.transcript, capture.lines.map(\.rendered).joined(separator: "\n"))
        XCTAssertEqual(capture.detectedLanguage, "en-IN", "The newest applied update sets the language")
        XCTAssertEqual(capture.questionCount, 1)
    }

    func testStoppingASourceFinishesItsLinesStillBeingTranscribed() {
        // A stopped recognizer sends no more updates, so a cut-off line must not stay "still being
        // transcribed" for good. Only the stopped source's lines are finished.
        let capture = CaptureController()
        let mine = UUID()
        let theirs = UUID()
        capture.receive(update(mine, "I would shard by", final: false), source: microphone)
        capture.receive(update(theirs, "How would you shard this", final: false), source: system)
        capture.stopScreen()
        XCTAssertEqual(capture.lines.map(\.isFinal), [false, true])
        XCTAssertEqual(capture.lines.map(\.text), ["I would shard by", "How would you shard this"])
        capture.stopMicrophone()
        XCTAssertEqual(capture.lines.map(\.isFinal), [true, true])
        capture.receive(update(theirs, "How would you shard this table?", final: true), source: system)
        XCTAssertEqual(capture.lines.last?.text, "How would you shard this", "A finished line stays as it was")
        capture.clearTranscript()
        let next = UUID()
        capture.receive(update(next, "Next question", final: false), source: system)
        XCTAssertEqual(capture.lines.map(\.id), [next], "Clearing after a stop leaves nothing to ignore")
    }

    func testLinesKeepTheNewest64AndClearingEmptiesThem() {
        let capture = CaptureController()
        let ids = (0..<70).map { _ in UUID() }
        for (index, id) in ids.enumerated() {
            capture.receive(update(id, "Why line \(index)", final: true), source: microphone)
        }
        XCTAssertEqual(capture.lines.count, 64)
        XCTAssertEqual(capture.lines.first?.text, "Why line 6")
        XCTAssertEqual(capture.lines.last?.id, ids.last)
        XCTAssertEqual(capture.transcript, capture.lines.map(\.rendered).joined(separator: "\n"))
        XCTAssertFalse(capture.transcript.contains("Why line 5\n"), "Trimmed lines leave the transcript too")
        XCTAssertEqual(capture.questionCount, 70)

        // A segment still being recognized when the transcript is cleared does not come back.
        let pending = UUID()
        capture.receive(update(pending, "still talking", final: false), source: microphone)
        capture.clearTranscript()
        XCTAssertTrue(capture.lines.isEmpty)
        XCTAssertEqual(capture.transcript, "")
        XCTAssertEqual(capture.questionCount, 0)
        XCTAssertEqual(capture.detectedLanguage, "")
        capture.receive(update(pending, "still talking more", final: false), source: microphone)
        XCTAssertTrue(capture.lines.isEmpty, "Nor does a later partial update of that segment")
        capture.receive(update(pending, "still talking, finished", final: true), source: microphone)
        XCTAssertTrue(capture.lines.isEmpty)
        capture.receive(update(UUID(), "new speech", final: true), source: microphone)
        XCTAssertEqual(capture.lines.map(\.text), ["new speech"])
    }

    func testTheTranscriptKeepsItsNewest16000Characters() {
        let capture = CaptureController()
        let word = String(repeating: "word ", count: 100)
        for _ in 0..<40 {
            capture.receive(update(UUID(), word, final: true), source: system)
        }
        let joined = capture.lines.map(\.rendered).joined(separator: "\n")
        XCTAssertGreaterThan(joined.count, 16_000, "Control: the lines are longer than the limit")
        XCTAssertEqual(capture.transcript, String(joined.suffix(16_000)))
        XCTAssertEqual(capture.transcript.count, 16_000)
    }

    func testTheQuestionHeuristicIsUnchanged() {
        // One case per opening, without "?", in mixed case and after spaces, plus near misses.
        let questions = [
            "  How does it scale", "Why is it slow", "WHAT is a heap", "Can you walk me through it",
            "Could You explain the trade-offs", "Tell me about yourself", "Explain binary search",
            "describe the design",
            "क्या यह सही है", "कैसे काम करता है", "क्यों धीमा है", "बताइए अपने बारे में",
            "Is it sorted?"
        ]
        let statements = ["however it works", "Show me the code", "A statement.", "whatever you prefer"]
        for text in questions {
            XCTAssertTrue(SpokenQuestion.resembles(text), text)
            XCTAssertTrue(CaptureController.resemblesQuestion(text), text)
        }
        for text in statements {
            XCTAssertFalse(SpokenQuestion.resembles(text), text)
            XCTAssertFalse(CaptureController.resemblesQuestion(text), text)
        }
    }

    private func update(_ id: UUID, _ text: String, final: Bool, language: String = "en-US") -> TranscriptUpdate {
        TranscriptUpdate(segment: id, text: text, language: language, final: final)
    }
}
