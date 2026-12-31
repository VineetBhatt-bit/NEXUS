// Copyright (c) 2026 Vineet Bhatt
import Foundation
import NexusIntelligence
import NexusStorage

/// Stores the cloud provider's API key. Production uses the Keychain; tests use a fake.
protocol APIKeyStore: Sendable {
    /// Save `key` for `endpoint`, or remove the stored key when `key` is empty.
    func saveAPIKey(_ key: String, endpoint: String) throws
    /// The key stored for `endpoint`, or empty when there is none.
    func apiKey(endpoint: String) throws -> String
    /// Delete every stored key, for every endpoint (STO-8). Succeeds when there is none.
    func deleteAllAPIKeys() throws
}

/// The model that would answer a request now, as the sidebar and the Dashboard name it (M3).
enum ModelInUse: Equatable {
    /// A model on this Mac. `routed` is true when no preferred model is set, so routing chose it
    /// and another question can go to another installed model.
    case local(name: String, routed: Bool)
    /// Cloud inference: the provider's model.
    case cloud(name: String)
    /// No model would answer, and why, short enough for the sidebar.
    case unavailable(String)

    /// The model's name, or nil when none would answer.
    var name: String? {
        switch self {
        case .local(let name, _), .cloud(let name):
            return name
        case .unavailable:
            return nil
        }
    }
}

struct KeychainAPIKeyStore: APIKeyStore {
    func saveAPIKey(_ key: String, endpoint: String) throws {
        try Credentials.saveAPIKey(key, endpoint: endpoint)
    }

    func apiKey(endpoint: String) throws -> String {
        try Credentials.apiKey(endpoint: endpoint)
    }

    func deleteAllAPIKeys() throws {
        try Credentials.deleteAllAPIKeys()
    }
}

/// Inference settings: the route, the local model inventory and preferred model, and the
/// cloud provider with its session-level consent.
///
/// Status-line messages go through `report`. The inventory comes from the injected
/// `AnswerEngine`, the API key goes to the injected `APIKeyStore`, and settings are kept
/// in the injected `UserDefaults`, so this model can be unit-tested.
@MainActor
final class ProviderSettings: ObservableObject {
    enum Keys {
        static let endpoint = "endpoint"
        static let cloudModel = "cloudModel"
        static let localModel = "localModel"
        static let localContext = "localContextTokens"
        static let localOutput = "localOutputTokens"
        static let cloudPrompt = "cloudPromptTokens"
        static let historyTurns = "historyTurns"
        static let ollamaPort = "ollamaPort"
        static let cloudProvider = "cloudProvider"
        /// Every setting this model keeps in UserDefaults.
        static let all = [endpoint, cloudModel, localModel, localContext, localOutput, cloudPrompt, historyTurns,
                          ollamaPort, cloudProvider]
    }

    /// The preferred local model, context window, answer length, earlier-turn count and Ollama
    /// port are remembered as soon as they are chosen. The cloud provider's kind, endpoint, model and
    /// prompt budget are remembered only by `saveProvider`.
    /// Consent is never remembered.
    @Published var config: InferenceConfiguration {
        didSet {
            if config.localModel != oldValue.localModel {
                defaults.set(config.localModel, forKey: Keys.localModel)
            }
            if config.localContextTokens != oldValue.localContextTokens {
                defaults.set(config.localContextTokens, forKey: Keys.localContext)
            }
            if config.localOutputTokens != oldValue.localOutputTokens {
                defaults.set(config.localOutputTokens, forKey: Keys.localOutput)
            }
            if config.historyTurns != oldValue.historyTurns {
                defaults.set(config.historyTurns, forKey: Keys.historyTurns)
            }
            if config.localEndpoint != oldValue.localEndpoint {
                defaults.set(config.localEndpoint.port, forKey: Keys.ollamaPort)
                // The inventory and the last check came from the service on the old port.
                models = []
                modelStatus = Self.portChangedStatus
                clearHealth()
            }
        }
    }
    @Published private(set) var models = [LocalModel]()
    @Published private(set) var modelStatus = "Inventory has not been checked."
    /// The inventory status after the Ollama port changed, until the next refresh.
    static let portChangedStatus = "The Ollama port changed. Refresh the inventory."
    @Published private(set) var loadingModels = false
    /// The last "Check model" result, or nil before the first check (model health check). Ending the
    /// session and "Delete everything" clear it.
    @Published private(set) var health: ModelHealthReport?
    @Published private(set) var checkingModel = false
    /// Counts the clears of `health`, so a check that was running when it was cleared does not bring a
    /// result back.
    private var healthGeneration = 0

    private let engine: AnswerEngine
    private let modelCheck: any ModelChecking
    private let keys: APIKeyStore
    private let defaults: UserDefaults
    private let report: @MainActor (String) -> Void

    init(
        engine: AnswerEngine,
        keys: APIKeyStore,
        defaults: UserDefaults,
        report: @escaping @MainActor (String) -> Void,
        modelCheck: any ModelChecking = OllamaModelCheck()
    ) {
        self.engine = engine
        self.modelCheck = modelCheck
        self.keys = keys
        self.defaults = defaults
        self.report = report
        var loaded = InferenceConfiguration()
        loaded.cloudEndpoint = defaults.string(forKey: Keys.endpoint) ?? ""
        loaded.cloudModel = defaults.string(forKey: Keys.cloudModel) ?? ""
        if let raw = defaults.string(forKey: Keys.cloudProvider), let kind = CloudProviderKind(rawValue: raw) {
            loaded.cloudProvider = kind
        }
        loaded.localModel = defaults.string(forKey: Keys.localModel) ?? ""
        // Only a value the Models page offers is accepted; anything else keeps the default.
        if let tokens = defaults.object(forKey: Keys.localContext) as? Int,
           InferenceConfiguration.localContextChoices.contains(tokens) {
            loaded.localContextTokens = tokens
        }
        if let tokens = defaults.object(forKey: Keys.localOutput) as? Int,
           InferenceConfiguration.localOutputChoices.contains(tokens) {
            loaded.localOutputTokens = tokens
        }
        if let tokens = defaults.object(forKey: Keys.cloudPrompt) as? Int,
           InferenceConfiguration.cloudPromptChoices.contains(tokens) {
            loaded.cloudPromptTokens = tokens
        }
        if let turns = defaults.object(forKey: Keys.historyTurns) as? Int,
           InferenceConfiguration.historyTurnChoices.contains(turns) {
            loaded.historyTurns = turns
        }
        if let port = defaults.object(forKey: Keys.ollamaPort) as? Int, let endpoint = OllamaEndpoint(port: port) {
            loaded.localEndpoint = endpoint
        }
        // Set the stored value directly, so `didSet` does not write it back.
        _config = Published(initialValue: loaded)
    }

    /// Read the local model inventory from Ollama. Does nothing while a refresh runs, except that a
    /// refresh whose port changed while it read discards what it read and reads the new port, so a
    /// port chosen during a read is read too.
    func refreshModels() async {
        guard !loadingModels else {
            return
        }
        loadingModels = true
        defer {
            loadingModels = false
        }
        var endpoint = config.localEndpoint
        while true {
            let result: Result<[LocalModel], Error>
            do {
                result = .success(try await engine.localModels(at: endpoint))
            } catch {
                result = .failure(error)
            }
            // When the port changed meanwhile, this result is the old service's: read the new one.
            guard endpoint == config.localEndpoint else {
                endpoint = config.localEndpoint
                continue
            }
            show(result)
            return
        }
    }

    private func show(_ result: Result<[LocalModel], Error>) {
        switch result {
        case .success(let found):
            models = found
            if models.isEmpty {
                modelStatus = "No compatible model in Ollama."
            } else {
                modelStatus = "\(models.count) local model\(models.count == 1 ? "" : "s") available"
            }
        case .failure:
            models = []
            modelStatus = "Ollama unavailable. Start Ollama and refresh."
        }
    }

    /// The model `request` would use with these settings and the last inventory read (M3).
    ///
    /// Local and Hybrid requests go to the local model first, chosen by `LocalRouting`, the call
    /// the engine itself makes; a Hybrid fallback to the cloud shows only in the answer's route.
    /// A preferred model that is not installed is refused, as the engine refuses it, and never
    /// replaced. A Cloud request uses the provider's model, and only with the session's consent.
    func modelInUse(for request: InterviewRequest) -> ModelInUse {
        if config.mode == .cloud {
            guard config.cloudConsent else {
                return .unavailable("Cloud processing is off")
            }
            let name = config.cloudModel.trimmingCharacters(in: .whitespaces)
            return name.isEmpty ? .unavailable("No cloud model set") : .cloud(name: name)
        }
        guard !models.isEmpty else {
            return .unavailable(modelStatus)
        }
        let preferred = config.localModel
        do {
            let model = try LocalRouting.model(for: request, in: models, preferred: preferred,
                                               memory: config.localMemory)
            return .local(name: model.name, routed: preferred.isEmpty)
        } catch InferenceFailure.deniedModel {
            return .unavailable("Preferred model not installed")
        } catch InferenceFailure.noVisionModel {
            return .unavailable(preferred.isEmpty ? "No installed model reads images"
                                                  : "Preferred model does not read images")
        } catch {
            return .unavailable(modelStatus)
        }
    }

    /// "Check model" (model health check, inventory only): ask Ollama whether `name` is installed
    /// and answers a one-token request, with the context window requests use. Runs only when the
    /// user asks; does nothing while a check runs.
    func checkModel(named name: String) async {
        guard !checkingModel else {
            return
        }
        checkingModel = true
        defer {
            checkingModel = false
        }
        let generation = healthGeneration
        let result = await modelCheck.check(model: name, contextTokens: config.localContextTokens,
                                            endpoint: config.localEndpoint)
        guard generation == healthGeneration else {
            return
        }
        health = ModelHealthReport(model: name, health: result)
    }

    /// Forgets the last "Check model" result, and the result of a check still running.
    private func clearHealth() {
        healthGeneration += 1
        health = nil
    }

    /// Why Save provider refuses an endpoint with a query string (INT-13). The engine refuses one too.
    static let queryRefusal = "Remove the query string (the part from \"?\") from the endpoint. Endpoints with a "
        + "query string are refused because one can carry a credential, such as ?key=. Put a key in the API key "
        + "field under Update Keychain credential instead; it is kept in the Keychain."

    /// The cloud endpoint as Save provider stores it, and its API key with it: `typed` without the spaces and
    /// line breaks around it. A cloud answer reads the key with it and is sent to it (STO-7, DESK-11), and "Check
    /// connections" checks it, so all three name the same endpoint.
    nonisolated static func savedEndpoint(_ typed: String) -> String {
        typed.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Remember the cloud endpoint and model, and change the stored API key when asked.
    /// Only a full HTTPS endpoint with a path, and no credentials, query or fragment, is
    /// accepted, and only one the provider kind itself accepts. Saving never turns cloud processing on.
    func saveProvider(key: String, changeKey: Bool) async {
        let endpoint = Self.savedEndpoint(config.cloudEndpoint)
        guard let url = URL(string: endpoint), url.scheme == "https", url.host != nil, url.user == nil,
              url.password == nil, url.fragment == nil, url.path.count > 1 else {
            report("Enter the full HTTPS \(config.cloudProvider.endpointDescription).")
            return
        }
        // Refused on purpose, and the message says why (INT-13): a query string can carry a credential.
        guard url.query == nil else {
            report(Self.queryRefusal)
            return
        }
        // The kind's own rule, as its provider applies it (a Gemini base URL holds no model path).
        if let problem = config.cloudProvider.endpointProblem(url) {
            report(problem)
            return
        }
        do {
            if changeKey {
                let keys = self.keys
                try await Task.detached { try keys.saveAPIKey(key, endpoint: endpoint) }.value
            }
            defaults.set(endpoint, forKey: Keys.endpoint)
            defaults.set(config.cloudProvider.rawValue, forKey: Keys.cloudProvider)
            defaults.set(config.cloudModel, forKey: Keys.cloudModel)
            defaults.set(config.cloudPromptTokens, forKey: Keys.cloudPrompt)
            report("Saved provider settings.")
        } catch {
            report(error.localizedDescription)
        }
    }

    /// "Delete everything" (STO-8): return every inference and provider setting to its default.
    /// That is Local inference with automatic model choice, cloud consent off with nothing shared,
    /// the OpenAI-compatible kind with no cloud endpoint or model, and the default context window,
    /// answer length, cloud prompt budget, earlier-turn count and Ollama port. None of them stays in
    /// UserDefaults. Stored API keys are deleted by `deleteAllAPIKeys`.
    func resetToDefaults() {
        clearHealth()
        config = InferenceConfiguration()
        // `didSet` wrote back what changed. Remove every setting, as on a Mac that never chose one.
        for key in Keys.all {
            defaults.removeObject(forKey: key)
        }
    }

    /// "Delete everything" (STO-8): delete every stored API key, for every endpoint it was saved
    /// for, not only the current one.
    func deleteAllAPIKeys() async throws {
        let keys = self.keys
        try await Task.detached { try keys.deleteAllAPIKeys() }.value
    }

    /// End of session: withdraw cloud consent and the cloud context scope, return to local
    /// inference, and forget the last "Check model" result. Consent is per session.
    func endSession() {
        clearHealth()
        config.cloudConsent = false
        config.cloudContext = []
        config.mode = .local
    }
}
