// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// What a model health check found (inventory only). Nothing here runs by itself: the app checks
/// only when the user presses "Check model".
public enum ModelHealth: Sendable, Equatable {
    /// Ollama lists the model, described it, and the model answered a one-token request. `seconds`
    /// is how long Ollama says that request took, a cold load included, when it said.
    case loadable(ModelDetails, seconds: Double?)
    /// Ollama lists and described the model, but the one-token request failed: `problem` says why,
    /// for example in Ollama's own words when the model needs more memory than is free.
    case installed(ModelDetails, problem: String)
    /// Ollama answered, but lists no local chat model by this name.
    case notInstalled
    /// Ollama did not answer, or its answer could not be read: `reason` says which.
    case notResponding(String)
}

/// Checks one installed model against the local Ollama service: is it listed (`GET /api/tags`),
/// what does Ollama say about it (`POST /api/show`: size, quantisation, context length), and does
/// it answer a one-token request (`POST /api/generate` with `num_predict` 1).
///
/// Only the loopback address is contacted, on the port the user chose (`OllamaEndpoint`), through a
/// session configured like the engine's local one (no proxy, cookies, cache or redirects). The
/// one-token request carries the app's own fixed prompt, never the user's text, and the context
/// window later requests use, so the model it loads stays loaded for them; it can take a lot of
/// memory for as long as Ollama keeps the model.
public struct OllamaModelCheck: Sendable {
    /// The one-token request's prompt: the app's own text.
    static let probePrompt = "Reply with OK."
    static let inventoryTimeout: TimeInterval = 6
    static let describeTimeout: TimeInterval = 15
    /// A cold load of a large model from disk can take a minute or more.
    static let answerTimeout: TimeInterval = 180
    /// How long Ollama keeps the model loaded afterwards, as for every local request.
    static let keepAlive = "5m"
    /// The longest reply read: `/api/show` carries the model's licence and modelfile.
    static let replyLimit = 2_000_000

    private static let sharedSession = InferenceEngine.makeSession(local: true)
    private let session: URLSession
    private let endpoint: OllamaEndpoint

    /// A check of the service on `endpoint`, Ollama's default port unless the user chose another.
    public init(endpoint: OllamaEndpoint = .standard) {
        session = Self.sharedSession
        self.endpoint = endpoint
    }

    /// A check through `session`, for tests.
    init(session: URLSession, endpoint: OllamaEndpoint = .standard) {
        self.session = session
        self.endpoint = endpoint
    }

    /// `check(model:contextTokens:)` against the service on `endpoint` instead, the port the user
    /// chose. The app calls this one, so a changed port applies to the next check.
    public func check(model name: String, contextTokens: Int, endpoint: OllamaEndpoint) async -> ModelHealth {
        await OllamaModelCheck(session: session, endpoint: endpoint).check(model: name, contextTokens: contextTokens)
    }

    /// Check the installed model `name`, loading it with a window of `contextTokens` (at most the
    /// model's own context length), as a local request would.
    public func check(model name: String, contextTokens: Int) async -> ModelHealth {
        let inventory: [LocalModel]
        do {
            inventory = try await models()
        } catch {
            return .notResponding(Self.reason(error, endpoint: endpoint))
        }
        guard let model = inventory.first(where: { $0.name == name }) else {
            return .notInstalled
        }
        let details: ModelDetails
        do {
            details = try await describe(model)
        } catch OllamaReplyFailure.notFound {
            // Removed after the inventory was read.
            return .notInstalled
        } catch {
            return .notResponding(Self.reason(error, endpoint: endpoint))
        }
        do {
            let seconds = try await answerOneToken(model, contextTokens: contextTokens)
            return .loadable(details, seconds: seconds)
        } catch OllamaReplyFailure.notFound {
            return .notInstalled
        } catch {
            return .installed(details, problem: Self.reason(error, endpoint: endpoint))
        }
    }

    /// What `POST /api/show` says about the installed model `name`. For the opt-in live test.
    ///
    /// - Throws: `InferenceFailure.noLocalModel` when the inventory does not list `name`, or the
    ///   failure of either request.
    public func details(of name: String) async throws -> ModelDetails {
        guard let model = try await models().first(where: { $0.name == name }) else {
            throw InferenceFailure.noLocalModel
        }
        return try await describe(model)
    }

    // MARK: Requests

    /// The local chat models Ollama lists, read as `InferenceEngine.localModels` reads them.
    private func models() async throws -> [LocalModel] {
        var request = URLRequest(url: endpoint.url("api/tags"))
        request.timeoutInterval = Self.inventoryTimeout
        let body: Data
        do {
            body = try await successBody(request)
        } catch OllamaReplyFailure.notFound {
            // No inventory at all: whatever answers is not an Ollama this app can read.
            throw OllamaReplyFailure.status(404)
        }
        do {
            return try OllamaInventory.decode(body)
        } catch {
            throw OllamaReplyFailure.unreadable
        }
    }

    private func describe(_ model: LocalModel) async throws -> ModelDetails {
        let request = try post("api/show", ["model": model.name], timeout: Self.describeTimeout)
        return try ModelDetails(ollamaShow: try await successBody(request), fileSize: model.size)
    }

    private func answerOneToken(_ model: LocalModel, contextTokens: Int) async throws -> Double? {
        let window = try LocalBudget(model: model, requestedContext: contextTokens, requestedOutput: 1,
                                     image: false).context
        let request = try post("api/generate", [
            "model": model.name,
            "prompt": Self.probePrompt,
            "stream": false,
            "keep_alive": Self.keepAlive,
            "options": ["num_predict": 1, "num_ctx": window],
        ], timeout: Self.answerTimeout)
        return try OllamaGenerateReply.seconds(try await successBody(request))
    }

    private func post(_ path: String, _ body: [String: Any], timeout: TimeInterval) throws -> URLRequest {
        var request = URLRequest(url: endpoint.url(path))
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
        return request
    }

    /// The reply's body when its status is 200–299, read up to `replyLimit` bytes.
    ///
    /// - Throws: the transport's error, `InferenceFailure.oversized`, or the failure an HTTP error
    ///   reply stands for (`OllamaGenerateReply.failure`).
    private func successBody(_ request: URLRequest) async throws -> Data {
        let (bytes, response) = try await session.bytes(for: request)
        defer {
            bytes.task.cancel()
        }
        guard let http = response as? HTTPURLResponse else {
            throw OllamaReplyFailure.unreadable
        }
        var body = Data()
        for try await byte in bytes {
            guard body.count < Self.replyLimit else {
                throw InferenceFailure.oversized
            }
            body.append(byte)
        }
        guard (200..<300).contains(http.statusCode) else {
            throw OllamaGenerateReply.failure(status: http.statusCode, body: body)
        }
        return body
    }

    // MARK: Reasons

    /// One sentence for the user on why a step failed, naming the address of the service on `endpoint`.
    static func reason(_ error: Error, endpoint: OllamaEndpoint = .standard) -> String {
        switch error {
        case let error as URLError:
            switch error.code {
            case .cannotConnectToHost, .cannotFindHost, .networkConnectionLost, .notConnectedToInternet:
                return "Ollama is not running at \(endpoint.address)."
            case .timedOut:
                return "Ollama did not answer in time."
            case .cancelled:
                return "The check was cancelled."
            default:
                return "The connection to Ollama failed (\(error.code.rawValue))."
            }
        case OllamaReplyFailure.reported(let text):
            return "Ollama reported: " + text
        case OllamaReplyFailure.status(let status):
            return "Ollama returned HTTP \(status)."
        case OllamaReplyFailure.notFound:
            return "Ollama does not have the model."
        case OllamaReplyFailure.unfinished:
            return "Ollama stopped before the request was done."
        case OllamaReplyFailure.unreadable, InferenceFailure.oversized:
            return "Ollama's reply could not be read."
        case let error as InferenceFailure:
            // The app's own message, such as a window too small for the model.
            return error.localizedDescription
        default:
            return "The check failed."
        }
    }
}
