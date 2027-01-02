// Copyright (c) 2026 Vineet Bhatt
import CryptoKit
import Foundation

/// Google's Gemini API, `models/{model}:streamGenerateContent` streamed as server-sent events
/// (`alt=sse`) (M5, native providers).
///
/// Written from Google's Gemini API reference, checked on 2026-12-30: the method's path, the request's
/// `contents` (role `user` or `model`, with `parts`), `systemInstruction`, `generationConfig` with
/// `maxOutputTokens`, a part's `text`, `inlineData` with `mimeType` and `data`, and `thought`, and the
/// response's `candidates`, `content`, `finishReason` and `promptFeedback.blockReason`. The key goes
/// in the `x-goog-api-key` header, never in the URL. It has never been sent to the service: no Gemini
/// key exists for this project.
struct GeminiProvider: ChatProvider {
    /// The base URL Google documents. The user's endpoint is a base URL like it.
    static let documentedBase = "https://generativelanguage.googleapis.com/v1beta"

    /// The base URL, the model's path and the method, with `alt=sse`.
    let endpoint: URL
    /// The model's ID, without the "models/" prefix.
    let model: String
    /// The credential, or empty when the endpoint takes none. It comes from the Keychain through the
    /// app and is held only for the request.
    let apiKey: String

    /// `base` has passed the engine's endpoint checks: HTTPS, a host, a path, and no credentials,
    /// query or fragment. The model must be one path segment: letters, digits, ".", "-" and "_",
    /// optionally after "models/". Anything else could change the request's path, so it is refused.
    init(base: URL, model: String, apiKey: String) throws {
        if let problem = Self.baseProblem(base) {
            throw InferenceFailure.invalid(problem)
        }
        var name = model.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.hasPrefix("models/") {
            name = String(name.dropFirst("models/".count))
        }
        guard Self.isPathSegment(name) else {
            throw InferenceFailure.invalid("A Gemini model ID may contain only letters, digits, \".\", \"-\" and "
                                           + "\"_\", such as the ID in Google's model list.")
        }
        var text = base.absoluteString
        while text.hasSuffix("/") {
            text.removeLast()
        }
        guard let url = URL(string: text + "/models/" + name + ":streamGenerateContent?alt=sse") else {
            throw InferenceFailure.invalidEndpoint
        }
        endpoint = url
        self.model = name
        self.apiKey = apiKey
    }

    /// Why `base` is refused as a base URL, or nil: a path holding ":" or a "models" segment would change
    /// the request's path. Save provider asks the same (`CloudProviderKind.endpointProblem`), so a base URL
    /// it saves is never refused here at the first request.
    static func baseProblem(_ base: URL) -> String? {
        let path = base.path
        guard !path.contains(":"), !path.split(separator: "/").contains("models") else {
            return "Enter the Gemini API's base URL, such as \(documentedBase), and the model name separately in "
                + "Model ID."
        }
        return nil
    }

    private static func isPathSegment(_ name: String) -> Bool {
        guard !name.isEmpty, name != ".", name != "..", name.utf8.count <= 256 else {
            return false
        }
        return name.unicodeScalars.allSatisfy { scalar in
            scalar.isASCII && (CharacterSet.alphanumerics.contains(scalar) || ".-_".unicodeScalars.contains(scalar))
        }
    }

    var wire: WireProtocol {
        .gemini
    }

    var credentialDigest: Data {
        Data(SHA256.hash(data: Data(apiKey.utf8)))
    }

    /// The app's instructions go in `systemInstruction`, the turns in `contents` with "assistant"
    /// written as Gemini's "model". The last turn is the user's. A reviewed image goes in the last
    /// user turn as inline data before its text.
    func body(messages: [Prompt.Message], image: Data?) throws -> Data {
        let (system, turns) = try NativePayload.split(messages)
        var contents: [[String: Any]] = turns.map { turn in
            ["role": turn.role == "assistant" ? "model" : "user", "parts": [["text": turn.content]]]
        }
        if let image {
            let encoded = try ChatPayload.encodedImage(image)
            let last = contents.count - 1
            contents[last]["parts"] = [
                ["inlineData": ["mimeType": "image/jpeg", "data": encoded]],
                ["text": turns[last].content],
            ]
        }
        var body: [String: Any] = [
            "contents": contents,
            "generationConfig": ["maxOutputTokens": CloudAnswerLength.tokens],
        ]
        if !system.isEmpty {
            body["systemInstruction"] = ["parts": [["text": system]]]
        }
        return try ChatPayload.encoded(body)
    }

    func request(body: Data) -> URLRequest {
        var http = URLRequest(url: endpoint)
        http.httpMethod = "POST"
        http.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.isEmpty {
            http.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        }
        http.httpBody = body
        return http
    }

    /// The status, and any Retry-After header, decide whether the request is retried. The start of
    /// the body is read only for the failure message's excerpt (INT-7).
    func refusalBodyLimit(status: Int) -> Int {
        ProviderErrorExcerpt.bodyByteLimit
    }

    func failure(for response: HTTPURLResponse, body: Data) -> Error {
        ProviderRejection(response, body: body, knownSecrets: [apiKey])
    }
}

/// Reads one chunk of a Gemini stream (M5, native providers): a `GenerateContentResponse`, one per
/// `data:` event.
///
/// - The first candidate's text parts are the answer. Parts marked `thought` are the model's
///   thinking, not its answer, and are skipped; so are parts with no text.
/// - `finishReason` `STOP` completes the answer. `MAX_TOKENS` and `CONTINUATION` mean it reached
///   its length limit. The reasons Google gives for blocked or flagged content (`SAFETY`,
///   `RECITATION`, `LANGUAGE`, which its reference describes as content "flagged for using an
///   unsupported language", `BLOCKLIST`, `PROHIBITED_CONTENT`, `SPII`, the image ones, `ESCALATION`
///   and `PUP_LIMITED_DISABLED`) are reported as the provider declining, whose text suggests
///   rephrasing. Any other reason is an incomplete answer, `NO_IMAGE` included: the app never asks
///   for an image.
/// - `promptFeedback.blockReason` means the prompt was blocked and no answer comes.
/// - The stream has no end marker: a stream that closes before a finish reason is incomplete.
enum GeminiStream {
    /// The finish reasons Google's reference gives for content it blocked, flagged or stopped (checked
    /// again on 2026-12-30 for `LANGUAGE`).
    static let declined: Set<String> = [
        "SAFETY", "RECITATION", "LANGUAGE", "BLOCKLIST", "PROHIBITED_CONTENT", "SPII", "IMAGE_SAFETY",
        "IMAGE_PROHIBITED_CONTENT", "IMAGE_RECITATION", "ESCALATION", "PUP_LIMITED_DISABLED",
    ]

    static func reading(_ chunk: [String: Any]) throws -> StreamReading {
        if chunk["error"] != nil {
            throw InferenceFailure.providerError
        }
        if let feedback = chunk["promptFeedback"] as? [String: Any], let reason = feedback["blockReason"] as? String,
           reason != "BLOCK_REASON_UNSPECIFIED" {
            throw InferenceFailure.cloudRefused
        }
        guard let candidate = (chunk["candidates"] as? [[String: Any]])?.first else {
            // A chunk may carry only usage metadata or prompt feedback.
            return StreamReading(text: "", end: nil)
        }
        let parts = (candidate["content"] as? [String: Any])?["parts"] as? [[String: Any]] ?? []
        let text = parts.filter { $0["thought"] as? Bool != true }.compactMap { $0["text"] as? String }.joined()
        guard let reason = candidate["finishReason"] as? String, reason != "FINISH_REASON_UNSPECIFIED" else {
            return StreamReading(text: text, end: nil)
        }
        switch reason {
        case "STOP":
            return StreamReading(text: text, end: .finished)
        case "MAX_TOKENS", "CONTINUATION":
            return StreamReading(text: text, end: .failed(InferenceFailure.cloudAnswerLimitReached))
        case _ where declined.contains(reason):
            return StreamReading(text: text, end: .failed(InferenceFailure.cloudRefused))
        default:
            return StreamReading(text: text, end: .failed(InferenceFailure.incomplete))
        }
    }
}
