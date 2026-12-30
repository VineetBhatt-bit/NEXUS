// Copyright (c) 2026 Vineet Bhatt
import CryptoKit
import Foundation

/// A streaming chat provider (M5): how one chat request is written, and how a refusal of it is read.
///
/// A provider only formats. The engine decides whether a request may be sent at all before it makes
/// a provider: cloud consent, per-source sharing, the endpoint's shape and the token budget. It also
/// keeps the session choice, the refusal of redirects, the answer cache, the retries and the stream
/// limits. So a provider cannot widen what leaves the Mac or where it goes.
protocol ChatProvider: Sendable {
    /// The reply's wire protocol. Only `.ollama` goes to the local service, through the
    /// loopback-only session.
    var wire: WireProtocol { get }
    /// Where the request goes.
    var endpoint: URL { get }
    /// The SHA-256 digest of the credential the request carries, for the answer cache, so an answer
    /// fetched with one credential is not reused with another. The digest of empty text when the
    /// request carries none.
    var credentialDigest: Data { get }
    /// The request body for `messages` and an optional reviewed JPEG: JSON with sorted keys, so
    /// equal requests have equal bodies.
    func body(messages: [Prompt.Message], image: Data?) throws -> Data
    /// The HTTP request that carries `body`.
    func request(body: Data) -> URLRequest
    /// How many bytes from the start of a refused reply's body `failure` reads: 0 when the status
    /// alone decides.
    func refusalBodyLimit(status: Int) -> Int
    /// The error for a reply whose status is not 2xx, given at most `refusalBodyLimit` bytes of its body.
    func failure(for response: HTTPURLResponse, body: Data) -> Error
}

extension ChatProvider {
    /// Whether the local model on this Mac answers: true only for the Ollama protocol, which the
    /// engine sends through the loopback-only session. It is never read from a route label (CRIT-2).
    var isLocal: Bool {
        wire == .ollama
    }
}

/// What every provider's body shares: the messages as JSON objects, and the reviewed image check.
enum ChatPayload {
    static func messages(_ messages: [Prompt.Message]) -> [[String: Any]] {
        messages.map { ["role": $0.role, "content": $0.content] }
    }

    /// The image as base64, if it is a JPEG of at most 3 MB.
    static func encodedImage(_ image: Data) throws -> String {
        guard image.count <= 3_000_000, image.starts(with: [0xff, 0xd8, 0xff]) else {
            throw InferenceFailure.invalid("Attach a reviewed JPEG image of 3 MB or less.")
        }
        return image.base64EncodedString()
    }

    static func encoded(_ body: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
    }
}

/// Ollama's chat API on this Mac, with the window and answer length of a `LocalBudget`.
struct OllamaChatProvider: ChatProvider {
    let endpoint: URL
    let model: String
    let budget: LocalBudget

    var wire: WireProtocol {
        .ollama
    }

    var credentialDigest: Data {
        Data(SHA256.hash(data: Data()))
    }

    func body(messages: [Prompt.Message], image: Data?) throws -> Data {
        var wire = ChatPayload.messages(messages)
        if let image {
            let encoded = try ChatPayload.encodedImage(image)
            wire[wire.count - 1]["images"] = [encoded]
        }
        let body: [String: Any] = [
            "model": model,
            "messages": wire,
            "stream": true,
            "keep_alive": "5m",
            "options": ["num_ctx": budget.context, "num_predict": budget.output],
            // Without these, Ollama silently drops the start of an over-long prompt (the system
            // instructions) and, when an answer reaches the end of the window, discards the
            // start of the context to keep going. With them it refuses the prompt (HTTP 400)
            // or stops the answer, which the user sees as incomplete.
            "truncate": false,
            "shift": false,
        ]
        return try ChatPayload.encoded(body)
    }

    func request(body: Data) -> URLRequest {
        var http = URLRequest(url: endpoint)
        http.httpMethod = "POST"
        http.setValue("application/json", forHTTPHeaderField: "Content-Type")
        http.setValue("application/x-ndjson", forHTTPHeaderField: "Accept")
        http.httpBody = body
        return http
    }

    /// Ollama explains an HTTP 400 in its body.
    func refusalBodyLimit(status: Int) -> Int {
        status == 400 ? 16_384 : 0
    }

    /// A prompt longer than the window becomes `contextRefused` with Ollama's exact counts; any
    /// other refusal reports its status.
    func failure(for response: HTTPURLResponse, body: Data) -> Error {
        if response.statusCode == 400, let refusal = ContextRefusal(ollamaBody: body) {
            return InferenceFailure.contextRefused(promptTokens: refusal.promptTokens, window: refusal.window)
        }
        return InferenceFailure.rejected(response.statusCode)
    }
}

/// An OpenAI-compatible Chat Completions endpoint, streamed as server-sent events.
struct OpenAICompatibleProvider: ChatProvider {
    let endpoint: URL
    let model: String
    /// The bearer credential, or empty when the endpoint takes none. It comes from the Keychain
    /// through the app and is held only for the request.
    let apiKey: String

    var wire: WireProtocol {
        .cloud
    }

    var credentialDigest: Data {
        Data(SHA256.hash(data: Data(apiKey.utf8)))
    }

    func body(messages: [Prompt.Message], image: Data?) throws -> Data {
        var wire = ChatPayload.messages(messages)
        if let image {
            let encoded = try ChatPayload.encodedImage(image)
            let last = wire.count - 1
            wire[last]["content"] = [
                ["type": "text", "text": messages[last].content],
                ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64," + encoded]],
            ]
        }
        let body: [String: Any] = ["model": model, "messages": wire, "stream": true]
        return try ChatPayload.encoded(body)
    }

    func request(body: Data) -> URLRequest {
        var http = URLRequest(url: endpoint)
        http.httpMethod = "POST"
        http.setValue("application/json", forHTTPHeaderField: "Content-Type")
        http.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        if !apiKey.isEmpty {
            http.setValue("Bearer " + apiKey, forHTTPHeaderField: "Authorization")
        }
        http.httpBody = body
        return http
    }

    /// The status, and any Retry-After header, decide; the body is never read.
    func refusalBodyLimit(status: Int) -> Int {
        0
    }

    func failure(for response: HTTPURLResponse, body: Data) -> Error {
        ProviderRejection(status: response.statusCode,
                          retryAfter: RetryAfter.seconds(response.value(forHTTPHeaderField: "Retry-After"),
                                                         now: Date()))
    }
}
