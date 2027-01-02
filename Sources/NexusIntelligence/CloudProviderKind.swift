// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// The protocol a cloud endpoint speaks (M5, native providers). Save provider remembers it with the
/// endpoint and model, and Delete everything resets it.
///
/// The kind only chooses how a request is written and how its stream is read. Every kind goes through
/// the same checks in `InferenceEngine`: the session's cloud consent and per-source sharing, before
/// the first attempt and before each retry; the endpoint's shape; the cloud prompt budget; the refusal
/// of redirects; the answer cache; the retries; and the stream limits.
public enum CloudProviderKind: String, CaseIterable, Identifiable, Sendable {
    /// Chat Completions, as OpenAI-compatible services such as Groq serve it.
    case openAICompatible
    /// Anthropic's Messages API.
    case anthropic
    /// Google's Gemini API (`streamGenerateContent`).
    case gemini

    public var id: Self {
        self
    }

    /// The name the API configuration page shows.
    public var title: String {
        switch self {
        case .openAICompatible:
            return "OpenAI-compatible"
        case .anthropic:
            return "Anthropic"
        case .gemini:
            return "Gemini"
        }
    }

    /// The endpoint the service itself documents, or nil when the kind names no one service.
    public var defaultEndpoint: String? {
        switch self {
        case .openAICompatible:
            return nil
        case .anthropic:
            return AnthropicMessagesProvider.documentedEndpoint
        case .gemini:
            return GeminiProvider.documentedBase
        }
    }

    /// What the endpoint field holds, for the API configuration page's messages.
    public var endpointDescription: String {
        switch self {
        case .openAICompatible:
            return "chat completions endpoint"
        case .anthropic:
            return "Messages endpoint"
        case .gemini:
            return "Gemini API base URL"
        }
    }

    /// The API configuration page's explanation of the endpoint field.
    public var endpointHelp: String {
        switch self {
        case .openAICompatible:
            return "Enter a compatible HTTPS Chat Completions endpoint, or use the Groq preset."
        case .anthropic:
            return "Enter Anthropic's HTTPS Messages endpoint. The model name goes in Model ID."
        case .gemini:
            return "Enter the Gemini API's HTTPS base URL. The app adds the model and the streaming method."
        }
    }

    /// The model field's placeholder. Anthropic's is provisional (2026-12-30): a suggestion only, never
    /// filled in or sent unless the user types it.
    public var modelPlaceholder: String {
        switch self {
        case .anthropic:
            return "Model ID, such as claude-opus-5-6"
        case .openAICompatible, .gemini:
            return "Model ID"
        }
    }

    /// Why this kind refuses `endpoint` beyond the checks every kind shares, or nil. The provider itself
    /// and Save provider both ask it, so an endpoint saved as accepted is not refused at the first request.
    public func endpointProblem(_ endpoint: URL) -> String? {
        switch self {
        case .gemini:
            return GeminiProvider.baseProblem(endpoint)
        case .openAICompatible, .anthropic:
            return nil
        }
    }

    /// The endpoint the field should hold after the user picks this kind while it holds `current`.
    ///
    /// An empty field, or a preset's endpoint for another kind, becomes this kind's documented
    /// endpoint (empty for OpenAI-compatible, which has none). Any other endpoint, such as the user's
    /// own gateway, is kept.
    public func endpoint(replacing current: String) -> String {
        let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let preset = CloudProviderPreset.all.first(where: { $0.endpoint == trimmed }) else {
            return trimmed.isEmpty ? defaultEndpoint ?? "" : current
        }
        return preset.kind == self ? current : defaultEndpoint ?? ""
    }
}

/// A service's documented endpoint, filled in on request. Groq is an OpenAI-compatible service, so
/// its preset uses the Chat Completions wire and adds no protocol of its own.
public struct CloudProviderPreset: Sendable, Equatable, Identifiable {
    public let name: String
    public let kind: CloudProviderKind
    public let endpoint: String

    public var id: String {
        name
    }

    /// Groq's OpenAI-compatible Chat Completions endpoint, as its API reference gives it (checked
    /// 2026-12-30).
    public static let groq = CloudProviderPreset(name: "Groq", kind: .openAICompatible,
                                                 endpoint: "https://api.groq.com/openai/v1/chat/completions")
    public static let anthropic = CloudProviderPreset(name: "Anthropic", kind: .anthropic,
                                                      endpoint: AnthropicMessagesProvider.documentedEndpoint)
    public static let gemini = CloudProviderPreset(name: "Gemini", kind: .gemini,
                                                   endpoint: GeminiProvider.documentedBase)
    public static let all = [groq, anthropic, gemini]
}

/// The most tokens a native cloud provider may write in one answer. Anthropic's Messages API needs a
/// `max_tokens`, and the Gemini request sets `maxOutputTokens` to the same value. Provisional
/// (2026-12-30), awaiting the owner's approval: twice the local default answer length, so a model
/// that thinks before it answers has room for both. A model whose own output limit is lower may refuse the
/// request, and no setting lowers this, so the value stays provisional until the owner approves it or asks
/// for a setting. Chat Completions requests set no limit, as before.
public enum CloudAnswerLength {
    public static let tokens = 8_192
}

extension InferenceConfiguration {
    /// Switch the cloud provider's kind, filling in its documented endpoint where
    /// `CloudProviderKind.endpoint(replacing:)` says so. Cloud consent and every sharing switch are
    /// withdrawn, as they are when the endpoint changes, so a request in another format, or to another
    /// place, always needs the user's consent again.
    public mutating func chooseCloudProvider(_ kind: CloudProviderKind) {
        guard kind != cloudProvider else {
            return
        }
        cloudEndpoint = kind.endpoint(replacing: cloudEndpoint)
        cloudProvider = kind
        cloudConsent = false
        cloudContext = []
    }

    /// Fill in `preset`'s kind and endpoint. Cloud consent and sharing are withdrawn when either changes.
    public mutating func apply(_ preset: CloudProviderPreset) {
        guard preset.kind != cloudProvider || preset.endpoint != cloudEndpoint else {
            return
        }
        cloudProvider = preset.kind
        cloudEndpoint = preset.endpoint
        cloudConsent = false
        cloudContext = []
    }
}

/// Makes the chat provider for a cloud request, after the engine has checked consent, sharing, the
/// endpoint's shape and the budget.
enum CloudProviders {
    static func make(_ kind: CloudProviderKind, endpoint: URL, model: String, apiKey: String) throws
        -> any ChatProvider {
        switch kind {
        case .openAICompatible:
            return OpenAICompatibleProvider(endpoint: endpoint, model: model, apiKey: apiKey)
        case .anthropic:
            return AnthropicMessagesProvider(endpoint: endpoint, model: model, apiKey: apiKey)
        case .gemini:
            return try GeminiProvider(base: endpoint, model: model, apiKey: apiKey)
        }
    }
}

extension ProviderRejection {
    /// A refused reply's status, its Retry-After wait, read from the header whatever its case, and the
    /// excerpt of `body`, the start of the reply, with the request's credentials masked (INT-7).
    init(_ response: HTTPURLResponse, body: Data = Data(), knownSecrets: [String] = [], now: Date = Date()) {
        self.init(status: response.statusCode,
                  retryAfter: RetryAfter.seconds(response.value(forHTTPHeaderField: "Retry-After"), now: now),
                  excerpt: ProviderErrorExcerpt(body: body, knownSecrets: knownSecrets))
    }
}

/// What the native providers' bodies share.
enum NativePayload {
    /// The system text, joined, and the conversation's turns with their roles, which must be "user"
    /// or "assistant" and end with the user's turn: the Messages API refuses an assistant turn last
    /// (prefill), and an answer must answer the user.
    static func split(_ messages: [Prompt.Message]) throws -> (system: String, turns: [Prompt.Message]) {
        let system = messages.filter { $0.role == "system" }.map(\.content).joined(separator: "\n\n")
        let turns = messages.filter { $0.role != "system" }
        guard turns.allSatisfy({ $0.role == "user" || $0.role == "assistant" }) else {
            throw InferenceFailure.invalid("A cloud request may carry only user and assistant turns.")
        }
        guard turns.last?.role == "user" else {
            throw InferenceFailure.invalid("A cloud request must end with the user's turn.")
        }
        return (system, turns)
    }
}
