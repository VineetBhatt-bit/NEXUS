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
}

struct KeychainAPIKeyStore: APIKeyStore {
    func saveAPIKey(_ key: String, endpoint: String) throws {
        try Credentials.saveAPIKey(key, endpoint: endpoint)
    }

    func apiKey(endpoint: String) throws -> String {
        try Credentials.apiKey(endpoint: endpoint)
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
    }

    /// The preferred local model, context window and answer length are remembered as soon as
    /// they are chosen. The cloud endpoint and model are remembered only by `saveProvider`.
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
        }
    }
    @Published private(set) var models = [LocalModel]()
    @Published private(set) var modelStatus = "Inventory has not been checked."
    @Published private(set) var loadingModels = false

    private let engine: AnswerEngine
    private let keys: APIKeyStore
    private let defaults: UserDefaults
    private let report: @MainActor (String) -> Void

    init(
        engine: AnswerEngine,
        keys: APIKeyStore,
        defaults: UserDefaults,
        report: @escaping @MainActor (String) -> Void
    ) {
        self.engine = engine
        self.keys = keys
        self.defaults = defaults
        self.report = report
        var loaded = InferenceConfiguration()
        loaded.cloudEndpoint = defaults.string(forKey: Keys.endpoint) ?? ""
        loaded.cloudModel = defaults.string(forKey: Keys.cloudModel) ?? ""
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
        // Set the stored value directly, so `didSet` does not write it back.
        _config = Published(initialValue: loaded)
    }

    /// Read the local model inventory from Ollama. Does nothing while a refresh runs.
    func refreshModels() async {
        guard !loadingModels else { return }
        loadingModels = true
        defer { loadingModels = false }
        do {
            models = try await engine.localModels()
            if models.isEmpty {
                modelStatus = "No compatible model in Ollama."
            } else {
                modelStatus = "\(models.count) local model\(models.count == 1 ? "" : "s") available"
            }
        } catch {
            models = []
            modelStatus = "Ollama unavailable. Start Ollama and refresh."
        }
    }

    /// Remember the cloud endpoint and model, and change the stored API key when asked.
    /// Only a full HTTPS endpoint with a path, and no credentials, query or fragment, is
    /// accepted. Saving never turns cloud processing on.
    func saveProvider(key: String, changeKey: Bool) async {
        let endpoint = config.cloudEndpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: endpoint), url.scheme == "https", url.host != nil, url.user == nil,
              url.password == nil, url.query == nil, url.fragment == nil, url.path.count > 1 else {
            report("Enter the full HTTPS chat completions endpoint.")
            return
        }
        do {
            if changeKey {
                let keys = self.keys
                try await Task.detached { try keys.saveAPIKey(key, endpoint: endpoint) }.value
            }
            defaults.set(endpoint, forKey: Keys.endpoint)
            defaults.set(config.cloudModel, forKey: Keys.cloudModel)
            report("Saved provider settings.")
        } catch {
            report(error.localizedDescription)
        }
    }

    /// End of session: withdraw cloud consent and the cloud context scope, and return to
    /// local inference. Consent is per session.
    func endSession() {
        config.cloudConsent = false
        config.cloudContext = []
        config.mode = .local
    }
}
