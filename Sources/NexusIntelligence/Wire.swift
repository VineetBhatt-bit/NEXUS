// Copyright (c) 2026 Vineet Bhatt
import Foundation

enum WireProtocol {
    /// Ollama's NDJSON on this Mac, and the cloud protocols: Chat Completions (`cloud`), Anthropic's
    /// Messages API and Google's Gemini API, each a stream of server-sent events.
    case ollama, cloud, anthropic, gemini

    /// Whether replies are server-sent events: every cloud protocol.
    var isEventStream: Bool {
        self != .ollama
    }
}

struct StreamRecord {
    let text: String
    let finished: Bool
}

struct StreamDecoder {
    let format: WireProtocol
    private var eventData: [String] = []
    private var eventSize = 0
    /// Why the answer stopped, when the event that said so also carried text: thrown at the next line,
    /// or at the end of the stream, after that text was shown.
    private var pendingFailure: Error?

    init(_ format: WireProtocol) { self.format = format }

    mutating func accept(_ line: String) throws -> StreamRecord? {
        if let failure = pendingFailure {
            pendingFailure = nil
            throw failure
        }
        switch format {
        case .ollama:
            guard !line.isEmpty else { return nil }
            return try parse(line)
        case .cloud, .anthropic, .gemini:
            if line.isEmpty {
                guard !eventData.isEmpty else { return nil }
                let data = eventData.joined(separator: "\n")
                eventData.removeAll(keepingCapacity: true)
                eventSize = 0
                return try parse(data)
            }
            if line.hasPrefix("data:") {
                var value = line.dropFirst(5)
                if value.first == " " { value = value.dropFirst() }
                eventSize += value.utf8.count + 1
                guard eventSize <= 262_144 else { throw InferenceFailure.oversized }
                eventData.append(String(value))
            }
            return nil
        }
    }

    private mutating func parse(_ data: String) throws -> StreamRecord {
        if format == .cloud && data.trimmingCharacters(in: .whitespaces) == "[DONE]" {
            return StreamRecord(text: "", finished: true)
        }
        guard let object = try? JSONSerialization.jsonObject(with: Data(data.utf8)) as? [String: Any] else {
            throw InferenceFailure.invalidStream
        }
        if object["error"] != nil { throw InferenceFailure.providerError }
        if format == .anthropic {
            return try record(AnthropicStream.reading(object))
        }
        if format == .gemini {
            return try record(GeminiStream.reading(object))
        }
        if format == .ollama {
            guard let done = object["done"] as? Bool else { throw InferenceFailure.invalidStream }
            if done, let reason = object["done_reason"] as? String, reason != "stop" {
                // "length": the answer hit num_predict or, with shift off, the window's end.
                throw reason == "length" ? InferenceFailure.answerLimitReached : InferenceFailure.incomplete
            }
            let message = object["message"] as? [String: Any]
            return StreamRecord(text: message?["content"] as? String ?? "", finished: done)
        }
        guard let choices = object["choices"] as? [[String: Any]] else { throw InferenceFailure.invalidStream }
        if let reason = choices.first?["finish_reason"] as? String, reason != "stop" { throw InferenceFailure.incomplete }
        let delta = choices.first?["delta"] as? [String: Any]
        return StreamRecord(text: delta?["content"] as? String ?? delta?["refusal"] as? String ?? "", finished: false)
    }

    /// A native provider's reading as a record. A failure is thrown at once when the event carried no
    /// text, and otherwise after its text, at the next line.
    private mutating func record(_ reading: StreamReading) throws -> StreamRecord {
        switch reading.end {
        case nil:
            return StreamRecord(text: reading.text, finished: false)
        case .finished:
            return StreamRecord(text: reading.text, finished: true)
        case .failed(let failure):
            guard !reading.text.isEmpty else {
                throw failure
            }
            pendingFailure = failure
            return StreamRecord(text: reading.text, finished: false)
        }
    }
}

/// Consume one bounded line at a time. The caller's awaited token handler provides backpressure.
///
/// A line ends at LF or CRLF. In an event stream (`eventStream`) a bare CR ends one too, as the
/// server-sent events specification allows (INT-17): the line is passed on at the CR, without
/// waiting for the next byte, and an LF straight after that CR only completes the same line end,
/// even when it arrives in a later chunk. Ollama's NDJSON lines end at LF, so there a CR ends
/// nothing, and one just before the LF is dropped.
func receiveLines<Bytes: AsyncSequence>(_ bytes: Bytes, limit: Int, eventStream: Bool,
                                        consume: (String) async throws -> Bool) async throws -> Bool
where Bytes.Element == UInt8 {
    var line = Data()
    var total = 0
    var afterCarriageReturn = false
    for try await byte in bytes {
        total += 1
        guard total <= limit else { throw InferenceFailure.oversized }
        let completesLineEnd = afterCarriageReturn && byte == 10
        afterCarriageReturn = false
        if completesLineEnd {
            continue
        }
        if byte == 10 || (eventStream && byte == 13) {
            afterCarriageReturn = byte == 13
            if line.last == 13 { line.removeLast() }
            guard let text = String(data: line, encoding: .utf8) else { throw InferenceFailure.invalidStream }
            if try await consume(text) { return true }
            line.removeAll(keepingCapacity: true)
        } else {
            guard line.count < 262_144 else { throw InferenceFailure.oversized }
            line.append(byte)
        }
    }
    if !line.isEmpty {
        if line.last == 13 { line.removeLast() }
        guard let text = String(data: line, encoding: .utf8) else { throw InferenceFailure.invalidStream }
        if try await consume(text) { return true }
    }
    return false
}

final class NoRedirect: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

/// Ollama's refusal of a prompt longer than the context window, sent when a request sets
/// `truncate: false`. Observed with Ollama 0.34.2 as HTTP 400 with the body
/// `{"error":"{\"error\":{\"code\":400,…,\"type\":\"exceed_context_size_error\",
/// \"n_prompt_tokens\":2028,\"n_ctx\":1024}}"}`: the outer `error` is a JSON string.
struct ContextRefusal: Equatable {
    let promptTokens: Int
    let window: Int

    init?(ollamaBody: Data) {
        guard let outer = try? JSONSerialization.jsonObject(with: ollamaBody) as? [String: Any] else {
            return nil
        }
        var detail = outer["error"]
        if let text = detail as? String {
            detail = try? JSONSerialization.jsonObject(with: Data(text.utf8))
        }
        if let wrapped = (detail as? [String: Any])?["error"] as? [String: Any] {
            detail = wrapped
        }
        guard let fields = detail as? [String: Any],
              fields["type"] as? String == "exceed_context_size_error",
              let promptTokens = fields["n_prompt_tokens"] as? Int,
              let window = fields["n_ctx"] as? Int,
              promptTokens > 0, window > 0 else {
            return nil
        }
        self.promptTokens = promptTokens
        self.window = window
    }
}
