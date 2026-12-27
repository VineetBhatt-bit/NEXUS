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
    private let localBase = URL(string: "http://127.0.0.1:11434")!
    private var cache: [(key: Data, answer: String)] = []
    private var cacheGeneration = UUID()

    public init() {
        network = Self.makeSession(local: false)
        localNetwork = Self.makeSession(local: true)
    }

    init(session: URLSession) { network = session; localNetwork = session }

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

    public func localModels() async throws -> [LocalModel] {
        struct Inventory: Decodable { let models: [ModelRecord] }
        var request = URLRequest(url: localBase.appending(path: "api/tags"))
        request.timeoutInterval = 6
        let (bytes, response) = try await localNetwork.bytes(for: request)
        defer { bytes.task.cancel() }
        try check(response)
        var data = Data()
        for try await byte in bytes {
            guard data.count < 2_000_000 else { throw InferenceFailure.oversized }
            data.append(byte)
        }
        return try JSONDecoder().decode(Inventory.self, from: data).models.compactMap(\.localChat).sorted { $0.name < $1.name }
    }

    /// Load an installed model into the local service before an interview. No user text is sent.
    /// Pass the window later requests will use: a different `num_ctx` makes Ollama reload the model.
    public func warmUp(model name: String,
                       contextTokens: Int = InferenceConfiguration.defaultLocalContextTokens) async throws {
        let inventory = try await localModels()
        let model = try Difficulty.quick.choose(inventory, preferred: name, vision: false)
        let window = try LocalBudget(model: model, requestedContext: contextTokens,
                                     requestedOutput: InferenceConfiguration.defaultLocalOutputTokens, image: false)
        var request = URLRequest(url: localBase.appending(path: "api/generate"))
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
        guard configuration.cloudConsent else { throw InferenceFailure.cloudDisabled }
        // Every cloud request, plain or fallback, refuses an attachment it may not send (DATA-6).
        let missing = request.attachmentSources.subtracting(configuration.cloudContext)
        if !missing.isEmpty {
            throw InferenceFailure.invalid(Self.missingSharingMessage(missing, fallbackReason: fallbackReason))
        }
        let key = configuration.cloudAPIKey
        guard key.utf8.count < 4096, !key.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains),
              let url = URL(string: configuration.cloudEndpoint), url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil, !url.path.isEmpty, url.path != "/",
              !configuration.cloudModel.trimmingCharacters(in: .whitespaces).isEmpty,
              configuration.cloudModel.utf8.count <= 256 else { throw InferenceFailure.invalidEndpoint }
        let built = try Prompt.build(request, cloudScope: configuration.cloudContext)
        let image = configuration.cloudContext.contains(.image) ? request.image : nil
        let body = try payload(model: configuration.cloudModel, messages: built.messages, image: image, format: .cloud)
        let label = "\(host) · \(configuration.cloudModel)" + Self.withheldNote(built.withheldTurns)
        do {
            try await exchange(url: url, body: body, modelLabel: label, sources: built.sources, format: .cloud,
                               key: key, cacheEnabled: Self.usesCache(request, configuration), onEvent: onEvent)
        } catch let error as Partial { throw error.cause }
    }

    /// Whether a reply may come from, and go into, the answer cache. A rubric score never does (M5):
    /// a reply the decoder rejected would otherwise come back unchanged each time the user scored the
    /// same answer again, and repeated scores of one answer would not be independent.
    static func usesCache(_ request: InterviewRequest, _ configuration: InferenceConfiguration) -> Bool {
        configuration.cacheEnabled && request.scoring == nil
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
        case .rejected(let status): return [502, 503, 504].contains(status)
        default: return false
        }
    }

    private func localAnswer(_ request: InterviewRequest, configuration: InferenceConfiguration,
                             onEvent: @escaping EventHandler) async throws {
        let models = try await localModels()
        let model = try LocalRouting.model(for: request, in: models, preferred: configuration.localModel)
        let budget = try LocalBudget(model: model, requestedContext: configuration.localContextTokens,
                                     requestedOutput: configuration.localOutputTokens, image: request.image != nil)
        let built = try Prompt.build(request, cloudScope: nil, tokenBudget: budget.inputTokens)
        let body = try payload(model: model.name, messages: built.messages, image: request.image, format: .ollama,
                               budget: budget)
        let url = localBase.appending(path: "api/chat")
        // The label says when the window forced the transcript below the excerpt the user could review.
        let label = Self.localRoutePrefix + model.name + (built.transcriptShortened ? " · transcript shortened" : "")
        do {
            try await exchange(url: url, body: body, modelLabel: label, sources: built.sources, format: .ollama,
                               key: "", cacheEnabled: Self.usesCache(request, configuration), onEvent: onEvent)
        } catch let error as URLError where [.networkConnectionLost, .timedOut].contains(error.code) {
            // Retry a local transient failure only before the first answer token.
            try await Task.sleep(nanoseconds: 200_000_000)
            try await exchange(url: url, body: body, modelLabel: label, sources: built.sources, format: .ollama,
                               key: "", cacheEnabled: Self.usesCache(request, configuration), onEvent: onEvent)
        }
    }

    /// Read Ollama's HTTP 400 body. A prompt longer than the window becomes `contextRefused`
    /// with Ollama's exact counts; anything else stays `rejected(400)`.
    private static func throwLocalRefusal(_ bytes: URLSession.AsyncBytes) async throws -> Never {
        var body = Data()
        for try await byte in bytes {
            guard body.count < 16_384 else { break }
            body.append(byte)
        }
        if let refusal = ContextRefusal(ollamaBody: body) {
            throw InferenceFailure.contextRefused(promptTokens: refusal.promptTokens, window: refusal.window)
        }
        throw InferenceFailure.rejected(400)
    }

    private func check(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { throw InferenceFailure.invalidStream }
        guard (200..<300).contains(http.statusCode) else { throw InferenceFailure.rejected(http.statusCode) }
    }

    private func payload(model: String, messages: [Prompt.Message], image: Data?, format: WireProtocol, budget: LocalBudget? = nil) throws -> Data {
        var wire: [[String: Any]] = messages.map { ["role": $0.role, "content": $0.content] }
        if let image {
            guard image.count <= 3_000_000, image.starts(with: [0xff, 0xd8, 0xff]) else {
                throw InferenceFailure.invalid("Attach a reviewed JPEG image of 3 MB or less.")
            }
            let encoded = image.base64EncodedString()
            let last = wire.count - 1
            if format == .cloud {
                wire[last]["content"] = [["type": "text", "text": messages[last].content],
                                         ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64," + encoded]]]
            } else { wire[last]["images"] = [encoded] }
        }
        var body: [String: Any] = ["model": model, "messages": wire, "stream": true]
        if let budget {
            body["keep_alive"] = "5m"
            body["options"] = ["num_ctx": budget.context, "num_predict": budget.output]
            // Without these, Ollama silently drops the start of an over-long prompt (the system
            // instructions) and, when an answer reaches the end of the window, discards the
            // start of the context to keep going. With them it refuses the prompt (HTTP 400)
            // or stops the answer, which the user sees as incomplete.
            body["truncate"] = false
            body["shift"] = false
        }
        return try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
    }

    private struct Partial: Error { let cause: Error }

    private func exchange(url: URL, body: Data, modelLabel: String, sources: Set<ContextSource>,
                          format: WireProtocol, key: String, cacheEnabled: Bool,
                          onEvent: @escaping EventHandler) async throws {
        try Task.checkCancellation()
        let generation = cacheGeneration
        var digest = SHA256()
        digest.update(data: Data(url.absoluteString.utf8))
        digest.update(data: Data(SHA256.hash(data: Data(key.utf8))))
        digest.update(data: body)
        let cacheKey = Data(digest.finalize())
        // Only the Ollama protocol goes to the local service, through the loopback-only session.
        let isLocal = format == .ollama
        if cacheEnabled, let hit = cache.first(where: { $0.key == cacheKey }) {
            // The same body carried the same attachments and earlier turns.
            await onEvent(.route(InferenceRoute(label: modelLabel + " · cached", isLocal: isLocal, sources: sources)))
            try Task.checkCancellation()
            await onEvent(.token(hit.answer))
            return
        }
        await onEvent(.route(InferenceRoute(label: modelLabel, isLocal: isLocal, sources: sources)))
        try Task.checkCancellation()
        var http = URLRequest(url: url)
        http.httpMethod = "POST"
        http.setValue("application/json", forHTTPHeaderField: "Content-Type")
        http.setValue(format == .ollama ? "application/x-ndjson" : "text/event-stream", forHTTPHeaderField: "Accept")
        if !key.isEmpty { http.setValue("Bearer " + key, forHTTPHeaderField: "Authorization") }
        http.httpBody = body
        let session = isLocal ? localNetwork : network
        let (bytes, response) = try await session.bytes(for: http)
        defer { bytes.task.cancel() }
        if format == .ollama, (response as? HTTPURLResponse)?.statusCode == 400 {
            try await Self.throwLocalRefusal(bytes)
        }
        try check(response)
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
                var finished = try await receiveLines(bytes, limit: 8_000_000, consume: dispatch)
                if !finished && format == .cloud { finished = try await dispatch("") }
                guard finished else { throw InferenceFailure.incomplete }
                guard !collected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw InferenceFailure.noAnswer }
                try Task.checkCancellation()
            } onCancel: { bytes.task.cancel() }
        } catch {
            if !collected.isEmpty { throw Partial(cause: error) }
            throw error
        }
        if cacheEnabled, generation == cacheGeneration {
            cache.removeAll { $0.key == cacheKey }
            cache.append((key: cacheKey, answer: collected))
            if cache.count > 8 { cache.removeFirst() }
        }
    }
}
