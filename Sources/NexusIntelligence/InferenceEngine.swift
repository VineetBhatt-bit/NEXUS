// Copyright (c) 2026 Vineet Bhatt
import CryptoKit
import Foundation

public actor InferenceEngine {
    public typealias EventHandler = @Sendable (InferenceEvent) async -> Void
    /// How every local route label starts ("Ollama · <model>"). A cloud route label starts with
    /// the endpoint's host, which can be the same word, so whether a route is local is reported
    /// in `InferenceRoute.isLocal`, not read from the label (CRIT-2).
    static let localRoutePrefix = "Ollama · "
    private let network: URLSession
    private let localNetwork: URLSession
    private var cache: [(key: Data, answer: String)] = []
    private var cacheGeneration = UUID()
    /// Waits between cloud attempts. Tests pass one that records the waits instead of sleeping.
    typealias Pause = @Sendable (TimeInterval) async throws -> Void
    private let cloudRetry: RetryPolicy
    private let pause: Pause

    public init() {
        network = Self.makeSession(local: false)
        localNetwork = Self.makeSession(local: true)
        cloudRetry = .cloud
        pause = Self.sleep
    }

    init(session: URLSession, cloudRetry: RetryPolicy = .cloud, pause: @escaping Pause = InferenceEngine.sleep) {
        network = session
        localNetwork = session
        self.cloudRetry = cloudRetry
        self.pause = pause
    }

    /// Sleeps for `seconds`, or until the task is cancelled, which throws.
    @Sendable static func sleep(_ seconds: TimeInterval) async throws {
        try await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
    }

    /// The longest a local request may take, start to finish: an 8,192-token answer at about
    /// 10 tokens per second, plus a cold model load. The 45-second idle limit still ends a
    /// stalled request, and the user can cancel.
    static let localResourceTimeout: TimeInterval = 900

    static func makeSession(local: Bool) -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 45
        config.timeoutIntervalForResource = local ? localResourceTimeout : 150
        config.waitsForConnectivity = false
        if local {
            config.connectionProxyDictionary = ["HTTPEnable": false, "HTTPSEnable": false, "SOCKSEnable": false,
                                                "ProxyAutoConfigEnable": false, "ProxyAutoDiscoveryEnable": false]
        }
        return URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
    }

    public func clearCache() {
        cache.removeAll()
        cacheGeneration = UUID()
    }

    /// The models Ollama lists on its default port, 11434. For the live tests and the benchmark.
    public func localModels() async throws -> [LocalModel] {
        try await localModels(at: .standard)
    }

    /// The models Ollama lists on `endpoint`, which is always on this Mac's loopback address.
    public func localModels(at endpoint: OllamaEndpoint) async throws -> [LocalModel] {
        var request = URLRequest(url: endpoint.url("api/tags"))
        request.timeoutInterval = 6
        let (bytes, response) = try await localNetwork.bytes(for: request)
        defer { bytes.task.cancel() }
        try check(response)
        var data = Data()
        for try await byte in bytes {
            guard data.count < 2_000_000 else { throw InferenceFailure.oversized }
            data.append(byte)
        }
        return try OllamaInventory.decode(data)
    }

    /// Load an installed model into the local service before an interview. No user text is sent.
    /// Pass the window later requests will use: a different `num_ctx` makes Ollama reload the model.
    public func warmUp(model name: String,
                       contextTokens: Int = InferenceConfiguration.defaultLocalContextTokens,
                       at endpoint: OllamaEndpoint = .standard) async throws {
        let inventory = try await localModels(at: endpoint)
        let model = try Difficulty.quick.choose(inventory, preferred: name, vision: false)
        let window = try LocalBudget(model: model, requestedContext: contextTokens,
                                     requestedOutput: InferenceConfiguration.defaultLocalOutputTokens, image: false)
        var request = URLRequest(url: endpoint.url("api/generate"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model.name, "stream": false, "keep_alive": "5m", "prompt": "", "options": ["num_ctx": window.context]
        ])
        let (bytes, response) = try await localNetwork.bytes(for: request)
        defer { bytes.task.cancel() }
        try check(response)
        var result = Data()
        for try await byte in bytes {
            guard result.count < 16_384 else { throw InferenceFailure.oversized }
            result.append(byte)
        }
        guard let record = try JSONSerialization.jsonObject(with: result) as? [String: Any],
              record["error"] == nil, record["done"] as? Bool == true else { throw InferenceFailure.providerError }
    }

    /// Calls the handler in wire order. Cancelling the caller cancels the underlying HTTP exchange.
    public func answer(_ request: InterviewRequest, configuration: InferenceConfiguration,
                       onEvent: @escaping EventHandler) async throws {
        try Task.checkCancellation()
        var fallbackReason: String?
        if configuration.mode != .cloud {
            do {
                try await localAnswer(request, configuration: configuration, onEvent: onEvent)
                return
            } catch let error as Partial {
                throw error.cause
            } catch {
                try Task.checkCancellation()
                guard configuration.mode == .hybrid, configuration.cloudConsent, Self.canFallback(error) else { throw error }
                fallbackReason = Self.fallbackReason(error)
            }
        }
        try Self.permitCloud(request, configuration, fallbackReason: fallbackReason)
        let key = configuration.cloudAPIKey
        guard key.utf8.count < 4096, !key.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains),
              let url = URL(string: configuration.cloudEndpoint), url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil, !url.path.isEmpty, url.path != "/",
              !configuration.cloudModel.trimmingCharacters(in: .whitespaces).isEmpty,
              configuration.cloudModel.utf8.count <= 256 else { throw InferenceFailure.invalidEndpoint }
        let image = configuration.cloudContext.contains(.image) ? request.image : nil
        // The prompt is fitted to the cloud budget as a local one is to its window, and refused
        // before anything is sent when even the question does not fit (INFE-1).
        let budget = try CloudBudget(promptTokens: configuration.cloudPromptTokens, image: image != nil)
        let built: Prompt.Built
        do {
            built = try Prompt.build(request, cloudScope: configuration.cloudContext, tokenBudget: budget.inputTokens,
                                     historyTurns: configuration.historyTurnLimit)
        } catch InferenceFailure.contextExceeded(let needed, let available) {
            throw InferenceFailure.cloudContextExceeded(needed: needed, available: available)
        }
        // The kind only chooses the format: every kind passed the checks above and takes the same
        // budget, retry, cache and redirect rules below.
        let provider = try CloudProviders.make(configuration.cloudProvider, endpoint: url,
                                               model: configuration.cloudModel, apiKey: key)
        let body = try provider.body(messages: built.messages, image: image)
        let shortened = built.transcriptShortened ? " · transcript shortened" : ""
        let label = "\(host) · \(configuration.cloudModel)" + shortened + Self.withheldNote(built.withheldTurns)
        let cacheEnabled = Self.usesCache(request, configuration)
        do {
            // A retry waits, then is sent only if the task was not cancelled: the app cancels a
            // running answer when cloud permission narrows (CRIT-1), and that cancellation is what
            // stops a retry after consent is withdrawn. `permitCloud` runs again, but on the settings
            // the request started with, so it cannot see a later change by itself. Nothing is
            // retried after the first answer token (`Partial`), or once the provider has accepted
            // the request with a success status (`Accepted`), since it may already be billing it.
            try await cloudRetry.run(pause: pause, permit: {
                try Task.checkCancellation()
                try Self.permitCloud(request, configuration, fallbackReason: fallbackReason)
            }, attempt: {
                try await exchange(provider, body: body, modelLabel: label, sources: built.sources,
                                   cacheEnabled: cacheEnabled, onEvent: onEvent)
            })
        } catch let error as Partial {
            throw error.cause
        } catch let error as Accepted {
            throw error.cause
        } catch let rejection as ProviderRejection {
            throw InferenceFailure.rejected(rejection.status, excerpt: rejection.excerpt)
        }
    }

    /// Whether a cloud request may be sent: the session's cloud consent, and a sharing permission
    /// for every attachment. Checked before the first attempt and again before each retry.
    static func permitCloud(_ request: InterviewRequest, _ configuration: InferenceConfiguration,
                            fallbackReason: String?) throws {
        guard configuration.cloudConsent else {
            throw InferenceFailure.cloudDisabled
        }
        // Every cloud request, plain or fallback, refuses an attachment it may not send (DATA-6), and a
        // generated practice question derived from a source it may not send (DATA-9).
        let missing = request.sharingNeeded.subtracting(configuration.cloudContext)
        if !missing.isEmpty {
            throw InferenceFailure.invalid(Self.missingSharingMessage(missing, fallbackReason: fallbackReason))
        }
    }

    /// Whether a reply may come from, and go into, the answer cache. A rubric score never does (M5):
    /// a reply the decoder rejected would otherwise come back unchanged each time the user scored the
    /// same answer again, and repeated scores of one answer would not be independent. Nor does a request
    /// marked `freshReply`, such as "New question": its body is the same for the same track and job
    /// description, so the cache would return the first question on every press.
    static func usesCache(_ request: InterviewRequest, _ configuration: InferenceConfiguration) -> Bool {
        configuration.cacheEnabled && request.scoring == nil && !request.freshReply
    }

    /// The route label's note on earlier turns a cloud request left out, plain or fallback (DATA-8).
    static func withheldNote(_ count: Int) -> String {
        switch count {
        case 0:
            return ""
        case 1:
            return " · 1 earlier turn withheld"
        default:
            return " · \(count) earlier turns withheld"
        }
    }

    /// Why a hybrid request left the Mac, for messages about the cloud fallback (INFE-1).
    private static func fallbackReason(_ error: Error) -> String {
        switch error {
        case InferenceFailure.contextExceeded, InferenceFailure.contextRefused:
            return "This request is too large for the local context window."
        default:
            return "Local inference is unavailable."
        }
    }

    /// Names each unshared attachment by its switch on the "Inference permissions" card.
    static func missingSharingMessage(_ missing: Set<ContextSource>, fallbackReason: String?) -> String {
        let names = missing.map(\.sharingLabel).sorted().joined(separator: ", ")
        let subject = fallbackReason.map { $0 + " The cloud fallback" } ?? "Cloud inference"
        return subject + " needs permission to send the \(names). "
            + "Allow sharing under Inference permissions, remove the attachment, or use local inference."
    }

    private static func canFallback(_ error: Error) -> Bool {
        if let error = error as? URLError {
            return [.cannotConnectToHost, .cannotFindHost, .timedOut, .networkConnectionLost, .notConnectedToInternet].contains(error.code)
        }
        guard let failure = error as? InferenceFailure else { return false }
        switch failure {
        // A request too large for the local window can still go to the cloud, with the same
        // consent and sharing checks.
        case .noLocalModel, .contextExceeded, .contextRefused: return true
        case .rejected(let status, _): return [502, 503, 504].contains(status)
        default: return false
        }
    }

    private func localAnswer(_ request: InterviewRequest, configuration: InferenceConfiguration,
                             onEvent: @escaping EventHandler) async throws {
        let models = try await localModels(at: configuration.localEndpoint)
        let model = try LocalRouting.model(for: request, in: models, preferred: configuration.localModel,
                                           memory: configuration.localMemory)
        let budget = try LocalBudget(model: model, requestedContext: configuration.localContextTokens,
                                     requestedOutput: configuration.localOutputTokens, image: request.image != nil)
        let built = try Prompt.build(request, cloudScope: nil, tokenBudget: budget.inputTokens,
                                     historyTurns: configuration.historyTurnLimit)
        let provider = OllamaChatProvider(endpoint: configuration.localEndpoint.url("api/chat"), model: model.name,
                                          budget: budget)
        let body = try provider.body(messages: built.messages, image: request.image)
        // The label says when the window forced the transcript below the excerpt the user could review.
        let label = Self.localRoutePrefix + model.name + (built.transcriptShortened ? " · transcript shortened" : "")
        let cacheEnabled = Self.usesCache(request, configuration)
        do {
            try await exchange(provider, body: body, modelLabel: label, sources: built.sources,
                               cacheEnabled: cacheEnabled, onEvent: onEvent)
        } catch let error as URLError where [.networkConnectionLost, .timedOut].contains(error.code) {
            // Retry a local transient failure only before the first answer token.
            try await Task.sleep(nanoseconds: 200_000_000)
            try await exchange(provider, body: body, modelLabel: label, sources: built.sources,
                               cacheEnabled: cacheEnabled, onEvent: onEvent)
        }
    }

    /// At most `limit` bytes from the start of a refused reply's body; nothing is read for 0.
    /// With `partialOnFailure`, a failure while reading, other than cancellation, ends the read with
    /// what arrived, so the refusal is still reported by its status: a cloud body is read only for the
    /// failure message's excerpt (INT-7). Without it, as for Ollama's explained HTTP 400, the
    /// failure is thrown.
    private static func refusalBody(_ bytes: URLSession.AsyncBytes, limit: Int,
                                    partialOnFailure: Bool = false) async throws -> Data {
        var body = Data()
        guard limit > 0 else {
            return body
        }
        do {
            for try await byte in bytes {
                guard body.count < limit else {
                    break
                }
                body.append(byte)
            }
        } catch {
            guard partialOnFailure, !Task.isCancelled else {
                throw error
            }
        }
        return body
    }

    private func check(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { throw InferenceFailure.invalidStream }
        guard (200..<300).contains(http.statusCode) else { throw InferenceFailure.rejected(http.statusCode) }
    }

    /// A failure after answer text arrived. It is never retried and never falls back.
    private struct Partial: Error { let cause: Error }

    /// A cloud failure after the provider answered with a success status but before any answer text,
    /// such as a connection lost mid-stream. The provider accepted the request and may bill it, so it
    /// is never retried (`RetryPolicy` stops for any error it does not know).
    private struct Accepted: Error { let cause: Error }

    private func exchange(_ provider: some ChatProvider, body: Data, modelLabel: String,
                          sources: Set<ContextSource>, cacheEnabled: Bool,
                          onEvent: @escaping EventHandler) async throws {
        try Task.checkCancellation()
        let generation = cacheGeneration
        var digest = SHA256()
        digest.update(data: Data(provider.endpoint.absoluteString.utf8))
        digest.update(data: provider.credentialDigest)
        digest.update(data: body)
        let cacheKey = Data(digest.finalize())
        // Only the Ollama protocol goes to the local service, through the loopback-only session.
        let isLocal = provider.isLocal
        if cacheEnabled, let hit = cache.first(where: { $0.key == cacheKey }) {
            // The same body carried the same attachments and earlier turns.
            await onEvent(.route(InferenceRoute(label: modelLabel + " · cached", isLocal: isLocal, sources: sources)))
            try Task.checkCancellation()
            await onEvent(.token(hit.answer))
            return
        }
        await onEvent(.route(InferenceRoute(label: modelLabel, isLocal: isLocal, sources: sources)))
        try Task.checkCancellation()
        let session = isLocal ? localNetwork : network
        let (bytes, response) = try await session.bytes(for: provider.request(body: body))
        defer { bytes.task.cancel() }
        guard let http = response as? HTTPURLResponse else {
            throw InferenceFailure.invalidStream
        }
        guard (200..<300).contains(http.statusCode) else {
            let refusal = try await Self.refusalBody(bytes, limit: provider.refusalBodyLimit(status: http.statusCode),
                                                     partialOnFailure: !isLocal)
            throw provider.failure(for: http, body: refusal)
        }
        let format = provider.wire
        var collected = ""
        do {
            try await withTaskCancellationHandler {
                var decoder = StreamDecoder(format)
                var length = 0
                func dispatch(_ line: String) async throws -> Bool {
                    try Task.checkCancellation()
                    guard let record = try decoder.accept(line) else { return false }
                    if !record.text.isEmpty {
                        length += record.text.utf8.count
                        guard length <= 160_000 else { throw InferenceFailure.oversized }
                        collected += record.text
                        await onEvent(.token(record.text))
                    }
                    return record.finished
                }
                var finished = try await receiveLines(bytes, limit: 8_000_000, eventStream: format.isEventStream,
                                                      consume: dispatch)
                if !finished && format.isEventStream { finished = try await dispatch("") }
                guard finished else { throw InferenceFailure.incomplete }
                guard !collected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw InferenceFailure.noAnswer }
                try Task.checkCancellation()
            } onCancel: { bytes.task.cancel() }
        } catch {
            if !collected.isEmpty { throw Partial(cause: error) }
            if !isLocal { throw Accepted(cause: error) }
            throw error
        }
        if cacheEnabled, generation == cacheGeneration {
            cache.removeAll { $0.key == cacheKey }
            cache.append((key: cacheKey, answer: collected))
            if cache.count > 8 { cache.removeFirst() }
        }
    }
}
