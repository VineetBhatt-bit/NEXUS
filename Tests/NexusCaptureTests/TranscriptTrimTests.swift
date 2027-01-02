// Copyright (c) 2026 Vineet Bhatt
//
// CAP-15 regression tests: the 64-line transcript limit removes the oldest final lines, so a line still
// being transcribed keeps its place and gets its final text there, instead of being dropped and added again
// at the end; and a line removed by the limit or by clearing, partial or final, does not come back when a
// stale update of it arrives later (CAP-6). Unit tests: speech updates are fed straight to the capture
// controller, as in TranscriptLineTests, so no microphone, speech recognizer or permission is involved.
import XCTest
@testable import NexusCapture

@MainActor
final class TranscriptTrimTests: XCTestCase {
    private let system = TranscriptLine.systemAudio
    private let microphone = TranscriptLine.microphone

    func testAPartialLineOlderThan64NewerFinalLinesKeepsItsPlaceAndGetsItsFinalText() {
        let capture = CaptureController()
        let open = UUID()
        capture.receive(update(open, "Can you explain the", final: false), source: microphone)
        let finals = (0..<70).map { _ in UUID() }
        for (index, id) in finals.enumerated() {
            capture.receive(update(id, "Line \(index)", final: true), source: system)
        }
        XCTAssertEqual(capture.lines.count, 64)
        XCTAssertEqual(capture.lines.first?.id, open, "The line still being transcribed is kept in its place")
        XCTAssertEqual(capture.lines.dropFirst().first?.text, "Line 7", "The oldest final lines went instead")
        XCTAssertEqual(capture.lines.last?.id, finals.last)

        capture.receive(update(open, "Can you explain the trade-offs?", final: true), source: microphone)
        XCTAssertEqual(capture.lines.count, 64)
        XCTAssertEqual(capture.lines.filter { $0.id == open }.count, 1, "Its final update is not added again")
        XCTAssertEqual(capture.lines.first?.id, open)
        XCTAssertEqual(capture.lines.first?.text, "Can you explain the trade-offs?")
        XCTAssertEqual(capture.lines.first?.isFinal, true)
        XCTAssertEqual(capture.lines.last?.id, finals.last, "The order is kept")
        XCTAssertEqual(capture.transcript, capture.lines.map(\.rendered).joined(separator: "\n"))

        // Once final, it is the oldest final line, so it is the next one removed.
        capture.receive(update(UUID(), "Line 70", final: true), source: system)
        XCTAssertEqual(capture.lines.count, 64)
        XCTAssertEqual(capture.lines.first?.text, "Line 7")
        XCTAssertFalse(capture.lines.contains { $0.id == open })
    }

    func testTheLimitStillHoldsAndRemovesOnlyFinalLinesWhileAnyRemain() {
        let capture = CaptureController()
        let mine = UUID()
        let theirs = UUID()
        capture.receive(update(mine, "I would shard by", final: false), source: microphone)
        capture.receive(update(theirs, "How would you", final: false), source: system)
        for index in 0..<100 {
            capture.receive(update(UUID(), "Line \(index)", final: true), source: system)
            XCTAssertLessThanOrEqual(capture.lines.count, 64)
        }
        XCTAssertEqual(capture.lines.count, 64)
        XCTAssertEqual(capture.lines.prefix(2).map(\.id), [mine, theirs])
        XCTAssertEqual(capture.lines.prefix(2).map(\.isFinal), [false, false])
        XCTAssertEqual(capture.lines.dropFirst(2).first?.text, "Line 38", "The newest 62 final lines are kept")
        XCTAssertEqual(capture.lines.last?.text, "Line 99")

        // A partial update of a kept line changes it where it is.
        capture.receive(update(theirs, "How would you shard this", final: false), source: system)
        XCTAssertEqual(capture.lines[1].text, "How would you shard this")
        XCTAssertEqual(capture.lines.count, 64)
    }

    func testMoreThan64PartialLinesKeepAtMost64AndARemovedOneNeverComesBack() {
        // Speech cannot leave this many lines open at once; the limit still holds if something does.
        let capture = CaptureController()
        let open = (0..<66).map { _ in UUID() }
        for (index, id) in open.enumerated() {
            capture.receive(update(id, "Partial \(index)", final: false), source: system)
        }
        XCTAssertEqual(capture.lines.count, 64)
        XCTAssertEqual(capture.lines.first?.id, open[2], "The two oldest open lines were removed")

        // A removed line's later updates, its final one included, are ignored, so it does not reappear.
        capture.receive(update(open[0], "Partial 0, longer", final: false), source: system)
        capture.receive(update(open[1], "Partial 1, finished", final: true), source: system)
        XCTAssertEqual(capture.lines.count, 64)
        XCTAssertFalse(capture.lines.contains { $0.id == open[0] || $0.id == open[1] })
        XCTAssertEqual(capture.lines.last?.id, open.last)

        // A kept line still gets its final text in its place.
        capture.receive(update(open[2], "Partial 2, finished", final: true), source: system)
        XCTAssertEqual(capture.lines.first?.text, "Partial 2, finished")
        XCTAssertEqual(capture.lines.first?.isFinal, true)
    }

    func testANewFinalLineStaysWhenEveryOtherLineIsPartial() {
        let capture = CaptureController()
        let open = (0..<64).map { _ in UUID() }
        for (index, id) in open.enumerated() {
            capture.receive(update(id, "Partial \(index)", final: false), source: system)
        }
        let newest = UUID()
        capture.receive(update(newest, "Finished line", final: true), source: microphone)
        XCTAssertEqual(capture.lines.count, 64)
        XCTAssertEqual(capture.lines.last?.id, newest, "The line just heard is kept")
        XCTAssertEqual(capture.lines.first?.id, open[1], "The oldest open line made room for it")
    }

    func testClearingStillEmptiesAndAClearedLineStaysGone() {
        let capture = CaptureController()
        let open = UUID()
        capture.receive(update(open, "Can you explain the", final: false), source: microphone)
        for index in 0..<70 {
            capture.receive(update(UUID(), "Line \(index)", final: true), source: system)
        }
        capture.clearTranscript()
        XCTAssertTrue(capture.lines.isEmpty)
        XCTAssertEqual(capture.transcript, "")
        capture.receive(update(open, "Can you explain the trade-offs", final: false), source: microphone)
        capture.receive(update(open, "Can you explain the trade-offs?", final: true), source: microphone)
        XCTAssertTrue(capture.lines.isEmpty, "A line cleared while partial does not come back")
        capture.receive(update(UUID(), "new speech", final: true), source: system)
        XCTAssertEqual(capture.lines.map(\.text), ["new speech"])
    }

    func testIgnoredSegmentsAreForgottenWhenTheirSourceStops() {
        let capture = CaptureController()
        let mine = UUID()
        let theirs = UUID()
        let answered = UUID()
        capture.receive(update(mine, "I would shard by", final: false), source: microphone)
        capture.receive(update(theirs, "How would you", final: false), source: system)
        capture.receive(update(answered, "What is a", final: false), source: system)
        capture.clearTranscript()
        XCTAssertEqual(capture.ignoredSegmentCount, 3)

        capture.receive(update(answered, "What is a heap?", final: true), source: system)
        XCTAssertEqual(capture.ignoredSegmentCount, 3, "A stale partial update can still follow the final one")
        // A stopped source's updates never reach the controller again, so its segments are forgotten.
        capture.stopMicrophone()
        XCTAssertEqual(capture.ignoredSegmentCount, 2, "Stopping the microphone forgets only its segments")
        capture.stopScreen()
        XCTAssertEqual(capture.ignoredSegmentCount, 0)
        XCTAssertTrue(capture.lines.isEmpty)
    }

    func testAStalePartialUpdateAfterTheFinalOfAClearedLineIsIgnored() {
        // Updates reach the controller through separate tasks, so a partial one can arrive after its final
        // one (CAP-6). A line cleared while partial must not come back that way.
        let capture = CaptureController()
        let segment = UUID()
        capture.receive(update(segment, "What is", final: false, sequence: 1), source: system)
        capture.clearTranscript()
        capture.receive(update(segment, "What is a heap?", final: true, sequence: 3), source: system)
        capture.receive(update(segment, "What is a", final: false, sequence: 2), source: system)
        XCTAssertTrue(capture.lines.isEmpty, "The cleared line does not come back")
        XCTAssertEqual(capture.transcript, "")

        capture.receive(update(UUID(), "new speech", final: true, sequence: 1), source: system)
        XCTAssertEqual(capture.lines.map(\.text), ["new speech"], "Control: new speech still appears")
    }

    func testAStalePartialUpdateAfterTheFinalOfATrimmedPartialLineIsIgnored() {
        // The limit's fallback, when more than 64 lines are partial at once, removes the oldest partial line.
        let capture = CaptureController()
        let open = (0..<65).map { _ in UUID() }
        for (index, id) in open.enumerated() {
            capture.receive(update(id, "Partial \(index)", final: false, sequence: 1), source: system)
        }
        XCTAssertFalse(capture.lines.contains { $0.id == open[0] }, "Control: the oldest partial line went")
        capture.receive(update(open[0], "Partial 0, finished", final: true, sequence: 3), source: system)
        capture.receive(update(open[0], "Partial 0, longer", final: false, sequence: 2), source: system)
        XCTAssertFalse(capture.lines.contains { $0.id == open[0] }, "The trimmed line does not come back")
        XCTAssertEqual(capture.lines.count, 64)
        XCTAssertEqual(capture.lines.last?.id, open.last)
    }

    // MARK: Lines removed after their final update

    func testAStalePartialUpdateAfterAFinalLineWasTrimmedDoesNotBringItBack() {
        // The decoder sends nothing for a segment after its final update, so a later one is a stale partial
        // that lost the race to the main actor (CAP-6). Once the trim has removed the final line, such an
        // update must not add it again at the end.
        let capture = CaptureController()
        let segment = UUID()
        capture.receive(update(segment, "What is", final: false, sequence: 1), source: microphone)
        capture.receive(update(segment, "What is a heap?", final: true, sequence: 3), source: microphone)
        let later = (0..<64).map { _ in UUID() }
        for (index, id) in later.enumerated() {
            capture.receive(update(id, "Line \(index)", final: true), source: system)
        }
        XCTAssertFalse(capture.lines.contains { $0.id == segment }, "Control: the trim removed the final line")

        capture.receive(update(segment, "What is a", final: false, sequence: 2), source: microphone)
        XCTAssertFalse(capture.lines.contains { $0.id == segment }, "The trimmed final line does not come back")
        XCTAssertEqual(capture.lines.count, 64)
        XCTAssertTrue(capture.lines.map(\.id) == later, "Nothing else changed")
        XCTAssertFalse(capture.transcript.contains("What is a"))

        let next = UUID()
        capture.receive(update(next, "Next", final: false, sequence: 4), source: microphone)
        XCTAssertEqual(capture.lines.last?.id, next, "Control: new speech still appears")
        XCTAssertEqual(capture.lines.last?.isFinal, false)
    }

    func testALineThatKeptItsPlaceIsNotBroughtBackByAStaleUpdateAfterItIsTrimmed() {
        // The path the CAP-15 trim makes likely: a partial line keeps its place at the top of a full transcript,
        // gets its final text, and is then the oldest final line, so the next line heard removes it.
        let capture = CaptureController()
        let open = UUID()
        capture.receive(update(open, "Can you explain the", final: false, sequence: 1), source: microphone)
        for index in 0..<70 {
            capture.receive(update(UUID(), "Line \(index)", final: true), source: system)
        }
        capture.receive(update(open, "Can you explain the trade-offs?", final: true, sequence: 3), source: microphone)
        XCTAssertEqual(capture.lines.first?.id, open, "Control: the final text landed in its place")
        let newest = UUID()
        capture.receive(update(newest, "Line 70", final: true), source: system)
        XCTAssertFalse(capture.lines.contains { $0.id == open }, "Control: the next line removed it")

        capture.receive(update(open, "Can you explain the trade", final: false, sequence: 2), source: microphone)
        XCTAssertFalse(capture.lines.contains { $0.id == open }, "It does not come back as a partial line")
        XCTAssertEqual(capture.lines.count, 64)
        XCTAssertEqual(capture.lines.last?.id, newest)
        XCTAssertEqual(capture.lines.first?.text, "Line 7")
    }

    func testAStalePartialUpdateAfterAFinalLineWasClearedDoesNotBringItBack() {
        let capture = CaptureController()
        let heard = UUID()
        let earlier = UUID()
        capture.receive(update(earlier, "Tell me about yourself", final: true), source: system)
        capture.receive(update(heard, "What is", final: false, sequence: 1), source: system)
        capture.receive(update(heard, "What is a heap?", final: true, sequence: 3), source: system)
        capture.clearTranscript()
        XCTAssertTrue(capture.lines.isEmpty)

        capture.receive(update(heard, "What is a", final: false, sequence: 2), source: system)
        capture.receive(update(earlier, "Tell me about", final: false), source: system)
        XCTAssertTrue(capture.lines.isEmpty, "A line cleared after its final update does not come back")
        XCTAssertEqual(capture.transcript, "")
        XCTAssertEqual(capture.questionCount, 0)

        let next = UUID()
        capture.receive(update(next, "new speech", final: false, sequence: 4), source: system)
        capture.receive(update(next, "new speech, finished", final: true, sequence: 5), source: system)
        XCTAssertEqual(capture.lines.map(\.text), ["new speech, finished"], "Control: new speech still appears")
    }

    func testNewSegmentsStillAppearAndUpdateInPlaceAfterFinishedLinesWereRemoved() {
        let capture = CaptureController()
        for index in 0..<100 {
            capture.receive(update(UUID(), "Line \(index)", final: true), source: system)
        }
        capture.clearTranscript()
        let mine = UUID()
        let theirs = UUID()
        capture.receive(update(mine, "I would", final: false, sequence: 1), source: microphone)
        capture.receive(update(theirs, "How would", final: false, sequence: 1), source: system)
        capture.receive(update(mine, "I would shard", final: false, sequence: 2), source: microphone)
        capture.receive(update(theirs, "How would you shard this?", final: true, sequence: 2), source: system)
        XCTAssertEqual(capture.lines.map(\.id), [mine, theirs])
        XCTAssertEqual(capture.lines.map(\.text), ["I would shard", "How would you shard this?"])
        XCTAssertEqual(capture.lines.map(\.isFinal), [false, true])
        XCTAssertEqual(capture.questionCount, 1)
    }

    func testRemovedFinalLinesAreForgottenWhenTheirSourceStops() {
        let capture = CaptureController()
        let mine = (0..<3).map { _ in UUID() }
        let theirs = (0..<2).map { _ in UUID() }
        for (index, id) in mine.enumerated() {
            capture.receive(update(id, "Mine \(index)", final: true), source: microphone)
        }
        for (index, id) in theirs.enumerated() {
            capture.receive(update(id, "Theirs \(index)", final: true), source: system)
        }
        capture.receive(update(UUID(), "still talking", final: false), source: microphone)
        capture.clearTranscript()
        XCTAssertEqual(capture.ignoredSegmentCount, 6, "Five final lines and one partial line are remembered")

        capture.stopMicrophone()
        XCTAssertEqual(capture.ignoredSegmentCount, 2, "Stopping the microphone forgets only its segments")
        capture.stopScreen()
        XCTAssertEqual(capture.ignoredSegmentCount, 0)

        // The trim's removals are forgotten the same way.
        for index in 0..<70 {
            let source = index.isMultiple(of: 2) ? microphone : system
            capture.receive(update(UUID(), "Line \(index)", final: true), source: source)
        }
        XCTAssertEqual(capture.ignoredSegmentCount, 6)
        capture.stopMicrophone()
        XCTAssertEqual(capture.ignoredSegmentCount, 3)
        capture.stopScreen()
        XCTAssertEqual(capture.ignoredSegmentCount, 0)
    }

    func testRememberedFinalLinesAreBounded() {
        // At most 128 segments removed after their final update are remembered, the oldest forgotten first.
        let bound = 128
        let capture = CaptureController()
        var removed: [UUID] = []
        for index in 0..<(64 + 200) {
            let before = Set(capture.lines.map(\.id))
            capture.receive(update(UUID(), "Line \(index)", final: true), source: system)
            removed += before.subtracting(capture.lines.map(\.id))
            XCTAssertLessThanOrEqual(capture.ignoredSegmentCount, bound)
        }
        XCTAssertEqual(removed.count, 200, "Control: every line after the 64th removed one")
        XCTAssertEqual(capture.ignoredSegmentCount, bound)

        // The newest and the oldest still remembered are both ignored.
        for id in [removed[removed.count - 1], removed[removed.count - bound]] {
            capture.receive(update(id, "stale", final: false, sequence: 1), source: system)
            XCTAssertFalse(capture.lines.contains { $0.id == id })
        }
        XCTAssertFalse(capture.transcript.contains("stale"))
        XCTAssertEqual(capture.ignoredSegmentCount, bound)

        let next = UUID()
        capture.receive(update(next, "new speech", final: true), source: system)
        XCTAssertEqual(capture.lines.last?.id, next, "Control: new speech still appears at the bound")
    }

    func testAStoppedSourceFreesItsPlacesInTheBound() {
        // Stopping a source forgets its segments and frees their places in the bound, so segments that can get
        // no more updates do not push out the other source's removals.
        let bound = 128
        let capture = CaptureController()
        var removed: [UUID: String] = [:]
        for index in 0..<(64 + bound) {
            let source = index.isMultiple(of: 2) ? microphone : system
            let before = capture.lines
            capture.receive(update(UUID(), "Line \(index)", final: true), source: source)
            for line in before where !capture.lines.contains(where: { $0.id == line.id }) {
                removed[line.id] = line.source
            }
        }
        XCTAssertEqual(removed.count, bound, "Control: the removals fill the bound, half from each source")
        XCTAssertEqual(capture.ignoredSegmentCount, bound)

        capture.stopMicrophone()
        XCTAssertEqual(capture.ignoredSegmentCount, bound / 2)
        for index in 0..<(bound / 2) {
            capture.receive(update(UUID(), "More \(index)", final: true), source: system)
        }
        XCTAssertEqual(capture.ignoredSegmentCount, bound, "No system-audio segment was pushed out")
        let theirs = removed.filter { $0.value == system }.map(\.key)
        for id in theirs {
            capture.receive(update(id, "stale", final: false, sequence: 1), source: system)
        }
        XCTAssertFalse(capture.transcript.contains("stale"), "Every earlier system-audio removal is still ignored")
    }

    private func update(_ id: UUID, _ text: String, final: Bool, sequence: UInt64 = 0) -> TranscriptUpdate {
        TranscriptUpdate(segment: id, text: text, language: "en-US", final: final, sequence: sequence)
    }
}
