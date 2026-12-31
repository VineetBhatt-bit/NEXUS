// Copyright (c) 2026 Vineet Bhatt
//
// The order of speech updates (CAP-6). Unit tests: numbered results are applied in a chosen order,
// so no microphone, speech recognizer or permission is involved. The decoder's own wiring, which
// numbers each recognizer callback and applies it through `CandidateResult`, needs the Speech
// framework and is not run here.
import os
import XCTest
@testable import NexusCapture

final class SpeechOrderTests: XCTestCase {
    func testAnOlderPartialNeverReplacesANewerOne() {
        var candidate = CandidateResult()
        XCTAssertTrue(candidate.apply(sequence: 1, text: "What", score: 0, completed: false))
        XCTAssertTrue(candidate.apply(sequence: 3, text: "What is a heap", score: 0, completed: false))
        XCTAssertFalse(candidate.apply(sequence: 2, text: "What is", score: 0, completed: false),
                       "The older partial arrived last")
        XCTAssertEqual(candidate.text, "What is a heap")
        XCTAssertEqual(candidate.sequence, 3)
        XCTAssertFalse(candidate.apply(sequence: 3, text: "Repeated", score: 0, completed: false),
                       "A number is applied once")
        XCTAssertEqual(candidate.text, "What is a heap")
    }

    func testAStalePartialNeitherChangesNorReopensAFinishedCandidate() {
        var candidate = CandidateResult()
        XCTAssertTrue(candidate.apply(sequence: 1, text: "What is", score: 0, completed: false))
        XCTAssertTrue(candidate.apply(sequence: 3, text: "What is a heap?", score: 0.9, completed: true))
        let finalScore = candidate.score
        XCTAssertFalse(candidate.apply(sequence: 2, text: "What is a", score: 0, completed: false))
        XCTAssertTrue(candidate.finished, "A stale partial reopened the finished candidate")
        XCTAssertEqual(candidate.text, "What is a heap?")
        XCTAssertEqual(candidate.score, finalScore)
    }

    func testANewerResultWithoutTextKeepsTheTextAndRecordsTheEnd() {
        var candidate = CandidateResult()
        XCTAssertTrue(candidate.apply(sequence: 1, text: "Hello", score: 0.5, completed: false))
        let score = candidate.score
        XCTAssertEqual(score, 0.5 + 5 * 0.0002, accuracy: 1e-12)
        // An error ends the candidate with no text: the last text stays.
        XCTAssertTrue(candidate.apply(sequence: 2, text: "", score: 0, completed: true))
        XCTAssertEqual(candidate.text, "Hello")
        XCTAssertEqual(candidate.score, score)
        XCTAssertTrue(candidate.finished)
    }

    func testOneSegmentsCallbacksGetIncreasingNumbersFromAnyThread() {
        let sequence = SegmentSequence()
        XCTAssertEqual([sequence.next(), sequence.next()], [1, 2])
        let numbers = OSAllocatedUnfairLock(initialState: [UInt64]())
        DispatchQueue.concurrentPerform(iterations: 1_000) { _ in
            let number = sequence.next()
            numbers.withLock { $0.append(number) }
        }
        let handedOut = numbers.withLock { $0.sorted() }
        XCTAssertEqual(handedOut, Array(3...1_002), "Every number was handed out once")
    }

    @MainActor
    func testTheControllerNeverLetsAnOlderUpdateReplaceANewerOne() {
        let capture = CaptureController()
        let first = UUID()
        let second = UUID()
        let source = TranscriptLine.systemAudio
        capture.receive(update(first, "What is a heap", sequence: 2), source: source)
        capture.receive(update(first, "What is", sequence: 1), source: source)
        XCTAssertEqual(capture.lines.map(\.text), ["What is a heap"], "The older update arrived last")
        XCTAssertEqual(capture.transcript, "System audio: What is a heap")
        // Another segment's updates are compared only with that segment's.
        capture.receive(update(second, "Let me think", sequence: 1), source: source)
        capture.receive(update(first, "What is a heap?", sequence: 4, final: true), source: source)
        capture.receive(update(first, "What is a", sequence: 3), source: source)
        XCTAssertEqual(capture.lines.map(\.text), ["What is a heap?", "Let me think"])
        XCTAssertEqual(capture.lines.map(\.isFinal), [true, false])
        capture.receive(update(second, "Let me think about it", sequence: 5), source: source)
        XCTAssertEqual(capture.lines.last?.text, "Let me think about it")
    }

    /// The behaviour chosen for enginefixes review R2: updates without a number (sequence 0), as tests and any
    /// caller that applies them in order on the main actor make, are all applied as they arrive, as before CAP-6.
    @MainActor
    func testUnnumberedUpdatesAreAppliedInTheOrderTheyArrive() {
        let capture = CaptureController()
        let id = UUID()
        let source = TranscriptLine.microphone
        capture.receive(TranscriptUpdate(segment: id, text: "What", language: "English", final: false), source: source)
        capture.receive(TranscriptUpdate(segment: id, text: "What is", language: "English", final: false),
                        source: source)
        XCTAssertEqual(capture.lines.map(\.text), ["What is"], "A second unnumbered partial was dropped")
        capture.receive(TranscriptUpdate(segment: id, text: "What is a heap?", language: "English", final: true),
                        source: source)
        XCTAssertEqual(capture.lines.map(\.text), ["What is a heap?"])
        XCTAssertEqual(capture.lines.map(\.isFinal), [true])
    }

    /// An unnumbered update after a numbered one of the same segment counts as older (0 is below every number),
    /// so it never replaces the decoder's newer text. Other segments are not affected.
    @MainActor
    func testAnUnnumberedUpdateNeverReplacesANumberedOne() {
        let capture = CaptureController()
        let first = UUID()
        let second = UUID()
        let source = TranscriptLine.systemAudio
        capture.receive(update(first, "What is a heap", sequence: 1), source: source)
        capture.receive(update(first, "What", sequence: 0), source: source)
        XCTAssertEqual(capture.lines.map(\.text), ["What is a heap"])
        capture.receive(update(second, "Let me think", sequence: 0), source: source)
        XCTAssertEqual(capture.lines.map(\.text), ["What is a heap", "Let me think"], "Control: another segment")
    }

    private func update(_ id: UUID, _ text: String, sequence: UInt64, final: Bool = false) -> TranscriptUpdate {
        TranscriptUpdate(segment: id, text: text, language: "English", final: final, sequence: sequence)
    }
}
