// Copyright (c) 2026 Vineet Bhatt
//
// Line ends in streamed replies (INT-17). Unit tests: `receiveLines` reads bytes from an in-memory
// stream, so no network, provider or Ollama is involved.
import XCTest
@testable import NexusIntelligence

/// Opened by the test's line consumer; waited for by the code that sends the next chunk.
private actor Signal {
    private var isOpen = false

    func open() {
        isOpen = true
    }

    /// Whether the signal was opened within `seconds`, checked every 10 ms.
    func wait(seconds: Double) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while !isOpen && Date() < deadline {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        return isOpen
    }
}

final class StreamLineTests: XCTestCase {
    /// The lines `receiveLines` passes on for `text`, sent as one stream of bytes.
    private func lines(_ text: String, eventStream: Bool = true) async throws -> [String] {
        let (bytes, continuation) = AsyncStream<UInt8>.makeStream()
        for byte in Array(text.utf8) {
            continuation.yield(byte)
        }
        continuation.finish()
        var received: [String] = []
        let stopped = try await receiveLines(bytes, limit: 1_000_000, eventStream: eventStream) { line in
            received.append(line)
            return false
        }
        XCTAssertFalse(stopped)
        return received
    }

    func testEachLineEndOfTheEventStreamFormatEndsALine() async throws {
        let lineFeed = try await lines("data: a\n\n")
        XCTAssertEqual(lineFeed, ["data: a", ""], "LF")
        let pair = try await lines("data: a\r\n\r\n")
        XCTAssertEqual(pair, ["data: a", ""], "CRLF")
        let carriageReturn = try await lines("data: a\r\r")
        XCTAssertEqual(carriageReturn, ["data: a", ""], "CR")
    }

    func testMixedLineEndsAreEachReadOnce() async throws {
        let mixed = try await lines("data: a\rdata: b\n\r\ndata: c\r\n\r")
        XCTAssertEqual(mixed, ["data: a", "data: b", "", "data: c", ""])
        // A CR, then a CRLF: two line ends. An LF, then a CR: two line ends.
        let doubled = try await lines("a\r\r\nb\n\rc")
        XCTAssertEqual(doubled, ["a", "", "b", "", "c"])
        // A CR ends a data line, so what follows it is another line, which the decoder ignores.
        let split = try await lines("data: one\rtwo\n\n")
        XCTAssertEqual(split, ["data: one", "two", ""])
    }

    func testACarriageReturnAtAChunkBoundaryEndsTheLineAtOnce() async throws {
        // The CR is the last byte of the first chunk, and its LF the first byte of the next one.
        // The line must be passed on before the next chunk is sent, and the LF must not end
        // another line, which would split one event in two.
        let (bytes, continuation) = AsyncStream<UInt8>.makeStream()
        for byte in Array("data: a\r".utf8) {
            continuation.yield(byte)
        }
        let lineSeen = Signal()
        let sender = Task {
            // Gives up after 2 s, so a reader that waits for the byte after a CR fails, not hangs.
            let seenFirst = await lineSeen.wait(seconds: 2)
            for byte in Array("\ndata: b\r\n\r\n".utf8) {
                continuation.yield(byte)
            }
            continuation.finish()
            return seenFirst
        }
        var received: [String] = []
        _ = try await receiveLines(bytes, limit: 1_000_000, eventStream: true) { line in
            received.append(line)
            if line == "data: a" {
                await lineSeen.open()
            }
            return false
        }
        let passedOnAtTheCarriageReturn = await sender.value
        XCTAssertTrue(passedOnAtTheCarriageReturn, "The line waited for the next chunk")
        XCTAssertEqual(received, ["data: a", "data: b", ""])
    }

    func testABareCarriageReturnStreamDecodesAsALineFeedStreamDoes() async throws {
        let events = "data: {\"choices\":[{\"delta\":{\"content\":\"Hello\"}}]}\r\r"
            + "data: {\"choices\":[{\"delta\":{\"content\":\" there\"}}]}\r\r"
            + "data: [DONE]\r\r"
        for text in [events, events.replacingOccurrences(of: "\r", with: "\n")] {
            var decoder = StreamDecoder(.cloud)
            var answer = ""
            let (bytes, continuation) = AsyncStream<UInt8>.makeStream()
            for byte in Array(text.utf8) {
                continuation.yield(byte)
            }
            continuation.finish()
            let finished = try await receiveLines(bytes, limit: 1_000_000, eventStream: true) { line in
                guard let record = try decoder.accept(line) else {
                    return false
                }
                answer += record.text
                return record.finished
            }
            XCTAssertTrue(finished)
            XCTAssertEqual(answer, "Hello there")
        }
    }

    func testOllamaLinesEndOnlyAtALineFeed() async throws {
        // NDJSON separates records with LF. A CR inside a line is not a line end, and one just
        // before the LF, or at the very end, is dropped as before.
        let ndjson = try await lines("{\"a\":1,\r\"b\":2}\r\n{\"c\":3}\n{\"d\":4}\r", eventStream: false)
        XCTAssertEqual(ndjson, ["{\"a\":1,\r\"b\":2}", "{\"c\":3}", "{\"d\":4}"])
    }

    func testTheConsumerCanStopTheStreamAtACarriageReturn() async throws {
        let (bytes, continuation) = AsyncStream<UInt8>.makeStream()
        for byte in Array("first\rsecond\r".utf8) {
            continuation.yield(byte)
        }
        continuation.finish()
        var received: [String] = []
        let stopped = try await receiveLines(bytes, limit: 1_000_000, eventStream: true) { line in
            received.append(line)
            return true
        }
        XCTAssertTrue(stopped)
        XCTAssertEqual(received, ["first"])
    }
}
