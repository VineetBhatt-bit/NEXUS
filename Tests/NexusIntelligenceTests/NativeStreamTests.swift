// Copyright (c) 2026 Vineet Bhatt
//
// Reading the native providers' streams (M5): Anthropic's Messages events and Gemini's
// `streamGenerateContent` chunks, through the engine's own `StreamDecoder`. Pure unit tests: no network,
// no fake and no stub. The event streams below were written by hand from the providers' API references.
// They were not captured from the services, which this project has never called, so they show that the
// app reads the documented format, not that a real service sends exactly this.
import Foundation
import XCTest
@testable import NexusIntelligence

final class NativeStreamTests: XCTestCase {
    /// What the engine would make of `stream`: the text it would show, whether the stream finished,
    /// and the error it would end with. It feeds the decoder one line at a time as the engine does,
    /// stops at a finished record, and at the end of the stream offers the empty line the engine
    /// offers an event stream that ended without one.
    private struct Outcome {
        var text = ""
        var finished = false
        var error: Error?
    }

    private func read(_ stream: String, _ format: WireProtocol) -> Outcome {
        var decoder = StreamDecoder(format)
        var outcome = Outcome()
        func offer(_ line: String) throws -> Bool {
            guard let record = try decoder.accept(line) else {
                return false
            }
            outcome.text += record.text
            return record.finished
        }
        do {
            for line in stream.components(separatedBy: "\n") {
                let trimmed = line.hasSuffix("\r") ? String(line.dropLast()) : line
                if try offer(trimmed) {
                    outcome.finished = true
                    return outcome
                }
            }
            outcome.finished = try offer("")
        } catch {
            outcome.error = error
        }
        return outcome
    }

    private func assertFailure(_ outcome: Outcome, _ expected: InferenceFailure, text: String,
                               file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(outcome.text, text, "The text shown before the failure", file: file, line: line)
        XCTAssertFalse(outcome.finished, file: file, line: line)
        guard let failure = outcome.error as? InferenceFailure else {
            return XCTFail("Expected \(expected), got \(String(describing: outcome.error))", file: file, line: line)
        }
        XCTAssertEqual(String(describing: failure), String(describing: expected), file: file, line: line)
    }

    // MARK: Anthropic

    private static func event(_ name: String, _ data: String) -> String {
        "event: \(name)\ndata: \(data)\n\n"
    }

    private static let messageStart = event("message_start", #"{"type":"message_start","message":{"#
        + #""id":"msg_fixture","type":"message","role":"assistant","content":[],"model":"fixture","#
        + #""stop_reason":null,"stop_sequence":null,"usage":{"input_tokens":25,"output_tokens":1}}}"#)

    private static func textDelta(_ text: String, index: Int = 1) -> String {
        event("content_block_delta", #"{"type":"content_block_delta","index":\#(index),"#
              + #""delta":{"type":"text_delta","text":"\#(text)"}}"#)
    }

    private static func stop(_ reason: String) -> String {
        event("message_delta", #"{"type":"message_delta","delta":{"stop_reason":"\#(reason)","#
              + #""stop_sequence":null},"usage":{"output_tokens":15}}"#)
    }

    private static let messageStop = event("message_stop", #"{"type":"message_stop"}"#)

    /// A whole answer as the reference describes it: a thinking block first, then a text block, with a
    /// ping between deltas.
    private static let anthropicAnswer = messageStart
        + event("content_block_start", #"{"type":"content_block_start","index":0,"#
                + #""content_block":{"type":"thinking","thinking":""}}"#)
        + event("content_block_delta", #"{"type":"content_block_delta","index":0,"#
                + #""delta":{"type":"thinking_delta","thinking":"Not the answer."}}"#)
        + event("content_block_delta", #"{"type":"content_block_delta","index":0,"#
                + #""delta":{"type":"signature_delta","signature":"fixture"}}"#)
        + event("content_block_stop", #"{"type":"content_block_stop","index":0}"#)
        + event("content_block_start", #"{"type":"content_block_start","index":1,"#
                + #""content_block":{"type":"text","text":""}}"#)
        + event("ping", #"{"type": "ping"}"#)
        + textDelta("A heap is ")
        + textDelta("a complete binary tree.")
        + event("content_block_stop", #"{"type":"content_block_stop","index":1}"#)
        + stop("end_turn")
        + messageStop

    func testAnAnthropicAnswerIsItsTextDeltasAndEndsAtMessageStop() {
        let outcome = read(Self.anthropicAnswer, .anthropic)
        XCTAssertNil(outcome.error)
        XCTAssertTrue(outcome.finished)
        XCTAssertEqual(outcome.text, "A heap is a complete binary tree.", "Thinking text leaked into the answer")
    }

    func testCRLFLinesAndAStreamWithNoFinalBlankLineAreRead() {
        let crlf = Self.anthropicAnswer.replacingOccurrences(of: "\n", with: "\r\n")
        XCTAssertEqual(read(crlf, .anthropic).text, "A heap is a complete binary tree.")
        XCTAssertTrue(read(crlf, .anthropic).finished)
        let unterminated = String(Self.anthropicAnswer.dropLast(2))
        XCTAssertTrue(read(unterminated, .anthropic).finished, "The last event was lost without its blank line")
    }

    func testAStopSequenceEndsAnAnswerNormallyAndUnknownEventsAreSkipped() {
        let stream = Self.messageStart
            + Self.event("future_event", #"{"type":"future_event","detail":{"text":"Not the answer."}}"#)
            + Self.textDelta("Done.")
            + Self.stop("stop_sequence")
            + Self.messageStop
        let outcome = read(stream, .anthropic)
        XCTAssertNil(outcome.error)
        XCTAssertTrue(outcome.finished)
        XCTAssertEqual(outcome.text, "Done.")
    }

    func testAnAnthropicAnswerCutAtMaxTokensIsReportedAsCut() {
        let outcome = read(Self.messageStart + Self.textDelta("A heap is") + Self.stop("max_tokens")
                           + Self.messageStop, .anthropic)
        assertFailure(outcome, .cloudAnswerLimitReached, text: "A heap is")
    }

    func testAnAnthropicRefusalIsReportedAsARefusal() {
        let partial = read(Self.messageStart + Self.textDelta("I can") + Self.stop("refusal") + Self.messageStop,
                           .anthropic)
        assertFailure(partial, .cloudRefused, text: "I can")
        let silent = read(Self.messageStart + Self.stop("refusal") + Self.messageStop, .anthropic)
        assertFailure(silent, .cloudRefused, text: "")
    }

    func testAnyOtherStopReasonIsAnIncompleteAnswer() {
        for reason in ["tool_use", "pause_turn", "a_reason_added_later"] {
            let outcome = read(Self.messageStart + Self.textDelta("Part") + Self.stop(reason) + Self.messageStop,
                               .anthropic)
            assertFailure(outcome, .incomplete, text: "Part")
        }
    }

    func testAnErrorEventFailsTheStream() {
        let error = Self.event("error", #"{"type":"error","error":{"type":"overloaded_error","#
                               + #""message":"Overloaded"}}"#)
        assertFailure(read(Self.messageStart + Self.textDelta("Part") + error, .anthropic), .providerError,
                      text: "Part")
        // Read by its type even without the shared check for an "error" field.
        XCTAssertThrowsError(try AnthropicStream.reading(["type": "error"]))
    }

    func testAStreamThatStopsBeforeMessageStopIsNotFinished() {
        let outcome = read(Self.messageStart + Self.textDelta("Part"), .anthropic)
        XCTAssertNil(outcome.error)
        XCTAssertFalse(outcome.finished, "The engine would show this as a complete answer")
        XCTAssertEqual(outcome.text, "Part")
    }

    func testMalformedAnthropicEventsAreRefused() {
        for data in ["not json", #"{"index":0}"#, #"{"type":"content_block_delta","index":0}"#,
                     #"{"type":"content_block_delta","index":0,"delta":{"type":"text_delta"}}"#] {
            let outcome = read(Self.event("content_block_delta", data), .anthropic)
            assertFailure(outcome, .invalidStream, text: "")
        }
    }

    func testOnlyATextBlockStartCarriesAnswerText() throws {
        let text = try AnthropicStream.reading(["type": "content_block_start",
                                                "content_block": ["type": "text", "text": "Hi"]])
        XCTAssertEqual(text.text, "Hi")
        let tool = try AnthropicStream.reading(["type": "content_block_start",
                                                "content_block": ["type": "tool_use", "text": "No"]])
        XCTAssertEqual(tool.text, "")
    }

    // MARK: Gemini

    private static func chunk(_ text: String?, finish: String? = nil, extraPart: String? = nil) -> String {
        var parts: [String] = []
        if let extraPart {
            parts.append(extraPart)
        }
        if let text {
            parts.append(#"{"text":"\#(text)"}"#)
        }
        let reason = finish.map { #","finishReason":"\#($0)""# } ?? ""
        return #"data: {"candidates":[{"content":{"parts":[\#(parts.joined(separator: ","))],"role":"model"}"#
            + reason + #","index":0}],"usageMetadata":{"promptTokenCount":9,"candidatesTokenCount":3,"#
            + #""totalTokenCount":12},"modelVersion":"fixture"}"# + "\n\n"
    }

    func testAGeminiAnswerIsItsTextPartsAndEndsAtSTOP() {
        let thought = #"{"text":"Not the answer.","thought":true}"#
        let stream = Self.chunk("A heap is ", extraPart: thought) + Self.chunk("a complete ")
            + Self.chunk("binary tree.", finish: "STOP")
        let outcome = read(stream, .gemini)
        XCTAssertNil(outcome.error)
        XCTAssertTrue(outcome.finished)
        XCTAssertEqual(outcome.text, "A heap is a complete binary tree.", "A thought part leaked into the answer")
    }

    func testAGeminiStreamThatClosesBeforeAFinishReasonIsNotFinished() {
        let outcome = read(Self.chunk("A heap is"), .gemini)
        XCTAssertNil(outcome.error)
        XCTAssertFalse(outcome.finished, "Gemini has no end marker: only a finish reason completes the answer")
        let unterminated = String(Self.chunk("Done.", finish: "STOP").dropLast(2))
        XCTAssertTrue(read(unterminated, .gemini).finished, "The last chunk was lost without its blank line")
    }

    func testGeminiShowsTheLastTextBeforeReportingTheLengthLimit() {
        for reason in ["MAX_TOKENS", "CONTINUATION"] {
            let outcome = read(Self.chunk("A heap ") + Self.chunk("is a", finish: reason), .gemini)
            assertFailure(outcome, .cloudAnswerLimitReached, text: "A heap is a")
        }
    }

    func testGeminiBlockedContentIsReportedAsARefusal() {
        for reason in GeminiStream.declined.sorted() {
            assertFailure(read(Self.chunk(nil, finish: reason), .gemini), .cloudRefused, text: "")
        }
        let blocked = #"data: {"promptFeedback":{"blockReason":"SAFETY","safetyRatings":[]}}"# + "\n\n"
        assertFailure(read(blocked, .gemini), .cloudRefused, text: "")
        let unspecified = #"data: {"promptFeedback":{"blockReason":"BLOCK_REASON_UNSPECIFIED"}}"# + "\n\n"
        XCTAssertNil(read(unspecified + Self.chunk("Fine.", finish: "STOP"), .gemini).error)
    }

    /// Regression (native-providers review, low): `LANGUAGE`, content Google flagged for an unsupported
    /// language, read as an incomplete answer instead of the provider declining, whose text says to rephrase.
    func testGeminiLanguageFinishReasonIsARefusal() {
        assertFailure(read(Self.chunk("Part", finish: "LANGUAGE"), .gemini), .cloudRefused, text: "Part")
        assertFailure(read(Self.chunk("Part", finish: "NO_IMAGE"), .gemini), .incomplete, text: "Part")
    }

    func testAnyOtherGeminiFinishReasonIsAnIncompleteAnswer() {
        let others = ["OTHER", "NO_IMAGE", "MALFORMED_FUNCTION_CALL", "UNEXPECTED_TOOL_CALL", "A_REASON_ADDED_LATER"]
        for reason in others {
            assertFailure(read(Self.chunk("Part", finish: reason), .gemini), .incomplete, text: "Part")
        }
        XCTAssertFalse(read(Self.chunk("Part", finish: "FINISH_REASON_UNSPECIFIED"), .gemini).finished)
    }

    func testAGeminiErrorOrMalformedChunkFailsTheStream() {
        let error = #"data: {"error":{"code":500,"message":"Internal","status":"INTERNAL"}}"# + "\n\n"
        assertFailure(read(Self.chunk("Part") + error, .gemini), .providerError, text: "Part")
        assertFailure(read("data: not json\n\n", .gemini), .invalidStream, text: "")
        XCTAssertThrowsError(try GeminiStream.reading(["error": ["code": 500]]))
        // A chunk of usage alone carries no answer and does not end it.
        let usage = try? GeminiStream.reading(["usageMetadata": ["totalTokenCount": 1]])
        XCTAssertEqual(usage?.text, "")
        XCTAssertNil(usage?.end)
    }

    // MARK: The decoder's pending failure

    func testAFailureAfterTextIsThrownAtTheNextLineEvenMidStream() {
        var decoder = StreamDecoder(.gemini)
        for line in Self.chunk("Last words", finish: "MAX_TOKENS").components(separatedBy: "\n").dropLast(2) {
            XCTAssertNoThrow(try decoder.accept(line))
        }
        let record = try? decoder.accept("")
        XCTAssertEqual(record?.text, "Last words")
        XCTAssertEqual(record?.finished, false)
        XCTAssertThrowsError(try decoder.accept("data: {}")) { error in
            XCTAssertEqual(String(describing: error), String(describing: InferenceFailure.cloudAnswerLimitReached))
        }
    }

    func testTheChatCompletionsStreamIsReadAsBefore() {
        let stream = "data: {\"choices\":[{\"delta\":{\"content\":\"Cloud \"}}]}\n\n"
            + "data: {\"choices\":[{\"delta\":{\"content\":\"answer.\"},\"finish_reason\":\"stop\"}]}\n\n"
            + "data: [DONE]\n\n"
        let outcome = read(stream, .cloud)
        XCTAssertNil(outcome.error)
        XCTAssertTrue(outcome.finished)
        XCTAssertEqual(outcome.text, "Cloud answer.")
    }
}
