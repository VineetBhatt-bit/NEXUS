// Copyright (c) 2026 Vineet Bhatt
import CryptoKit
import Foundation

/// Anthropic's Messages API, streamed as server-sent events (M5, native providers). Swift has no
/// official Anthropic SDK, so the request is plain HTTP.
///
/// Written from Anthropic's API reference for API version 2026-10-21, as the task gave it on
/// 2026-12-30. It has never been sent to the service: no Anthropic key exists for this project.
struct AnthropicMessagesProvider: ChatProvider {
    /// The endpoint Anthropic documents.
    static let documentedEndpoint = "https://api.anthropic.com/v1/messages"
    /// The API version every request names.
    static let apiVersion = "2026-10-21"

    let endpoint: URL
    let model: String
    /// The credential, or empty when the endpoint takes none. It comes from the Keychain through the
    /// app and is held only for the request.
    let apiKey: String

    var wire: WireProtocol {
        .anthropic
    }

    var credentialDigest: Data {
        Data(SHA256.hash(data: Data(apiKey.utf8)))
    }

    /// The app's instructions go in `system`, never in a turn. No temperature, top_p or top_k is sent
    /// (this API version refuses them), and the last turn is always the user's (prefill is refused).
    /// A reviewed image goes in the last user turn as a base64 block before its text.
    func body(messages: [Prompt.Message], image: Data?) throws -> Data {
        let (system, turns) = try NativePayload.split(messages)
        var wire: [[String: Any]] = turns.map { ["role": $0.role, "content": $0.content] }
        if let image {
            let encoded = try ChatPayload.encodedImage(image)
            let last = wire.count - 1
            let source: [String: Any] = ["type": "base64", "media_type": "image/jpeg", "data": encoded]
            wire[last]["content"] = [
                ["type": "image", "source": source],
                ["type": "text", "text": turns[last].content],
            ]
        }
        var body: [String: Any] = [
            "model": model,
            "max_tokens": CloudAnswerLength.tokens,
            "messages": wire,
            "stream": true,
        ]
        if !system.isEmpty {
            body["system"] = system
        }
        return try ChatPayload.encoded(body)
    }

    func request(body: Data) -> URLRequest {
        var http = URLRequest(url: endpoint)
        http.httpMethod = "POST"
        http.setValue("application/json", forHTTPHeaderField: "content-type")
        if !apiKey.isEmpty {
            http.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        }
        http.setValue(Self.apiVersion, forHTTPHeaderField: "anthropic-version")
        http.httpBody = body
        return http
    }

    /// The status, and any retry-after header, decide whether the request is retried: HTTP 429
    /// (rate_limit_error) and 529 (overloaded_error) are retried by `RetryPolicy`, 429 after its
    /// retry-after wait; 400, 401, 403 and 500 (api_error) are not. The start of the body is read
    /// only for the failure message's excerpt (INT-7).
    func refusalBodyLimit(status: Int) -> Int {
        ProviderErrorExcerpt.bodyByteLimit
    }

    func failure(for response: HTTPURLResponse, body: Data) -> Error {
        ProviderRejection(response, body: body, knownSecrets: [apiKey])
    }
}

/// Reads one event of a Messages stream (M5, native providers). Every event's data carries its
/// `type`, so the `event:` line is not needed.
///
/// - `content_block_delta` with a `text_delta` carries answer text. Other deltas, such as thinking
///   or signature deltas, carry none and are skipped. So are `message_start`, `content_block_stop`,
///   `ping`, and event types added after this was written, as Anthropic asks clients to do.
/// - `message_delta` carries the stop reason. `end_turn` and `stop_sequence` end the answer
///   normally; `max_tokens` and `refusal` are reported to the user as what they are; any other
///   reason (for example `tool_use` or `pause_turn`, which this app never asks for) is reported
///   as an incomplete answer.
/// - `message_stop` ends the stream, and an `error` event fails it.
enum AnthropicStream {
    static func reading(_ event: [String: Any]) throws -> StreamReading {
        guard let type = event["type"] as? String else {
            throw InferenceFailure.invalidStream
        }
        switch type {
        case "content_block_start":
            // A text block may start with text. Thinking and tool blocks carry none of the answer.
            guard let block = event["content_block"] as? [String: Any], block["type"] as? String == "text" else {
                return StreamReading(text: "", end: nil)
            }
            return StreamReading(text: block["text"] as? String ?? "", end: nil)
        case "content_block_delta":
            guard let delta = event["delta"] as? [String: Any] else {
                throw InferenceFailure.invalidStream
            }
            guard delta["type"] as? String == "text_delta" else {
                return StreamReading(text: "", end: nil)
            }
            guard let text = delta["text"] as? String else {
                throw InferenceFailure.invalidStream
            }
            return StreamReading(text: text, end: nil)
        case "message_delta":
            guard let reason = (event["delta"] as? [String: Any])?["stop_reason"] as? String else {
                return StreamReading(text: "", end: nil)
            }
            return StreamReading(text: "", end: stop(reason))
        case "message_stop":
            return StreamReading(text: "", end: .finished)
        case "error":
            throw InferenceFailure.providerError
        default:
            return StreamReading(text: "", end: nil)
        }
    }

    /// How a stop reason ends the answer: nil for a normal end, which `message_stop` then finishes.
    private static func stop(_ reason: String) -> StreamEnd? {
        switch reason {
        case "end_turn", "stop_sequence":
            return nil
        case "max_tokens":
            return .failed(InferenceFailure.cloudAnswerLimitReached)
        case "refusal":
            return .failed(InferenceFailure.cloudRefused)
        default:
            return .failed(InferenceFailure.incomplete)
        }
    }
}

/// One stream event's answer text, and whether it ends the answer.
struct StreamReading {
    let text: String
    /// Nil while the answer goes on.
    let end: StreamEnd?
}

/// How a stream event ends the answer.
enum StreamEnd {
    /// The answer is complete.
    case finished
    /// The answer stopped early, for the reason given. Any text the same event carried is shown first.
    case failed(Error)
}
