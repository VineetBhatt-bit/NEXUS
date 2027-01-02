// Copyright (c) 2026 Vineet Bhatt
import Foundation
import NexusIntelligence
import NexusVerification

/// One line of "Check connections" (connection health): what was checked, OK, missing or
/// unreachable, and why.
struct ConnectionLine: Equatable, Identifiable {
    enum Item: String, CaseIterable {
        case ollama = "Ollama"
        case preferredModel = "Preferred model"
        case cloudProvider = "Cloud provider"
        case verifier = "Verifier VM"
    }

    enum State: String {
        case ok = "OK"
        case missing = "Missing"
        case unreachable = "Unreachable"
    }

    let item: Item
    let state: State
    let reason: String

    var id: Item { item }
}

/// The settings a check's lines depend on. A report is shown only while they are unchanged, so a
/// new port, preferred model or provider never shows an older result. Whether an API key is saved is
/// not a setting: saving or removing one forgets the report instead (`ConnectionHealth.forget`).
struct ConnectionCheckInputs: Equatable {
    let ollama: OllamaEndpoint
    let preferredModel: String
    /// The endpoint as a cloud answer uses it, and as Save provider stores its key: trimmed
    /// (`ProviderSettings.savedEndpoint`). Its key is read with it, so the check finds the key the answer finds.
    let cloudEndpoint: String
    let cloudModel: String

    init(_ config: InferenceConfiguration) {
        ollama = config.localEndpoint
        preferredModel = config.localModel
        cloudEndpoint = ProviderSettings.savedEndpoint(config.cloudEndpoint)
        cloudModel = config.cloudModel
    }
}

/// The result of one "Check connections".
struct ConnectionHealthReport: Equatable {
    let inputs: ConnectionCheckInputs
    let lines: [ConnectionLine]
    let checkedAt: Date
}

/// Whether the Keychain holds an API key for the cloud endpoint. Only presence is kept: the key
/// itself is never stored, shown or sent.
enum KeyPresence: Equatable {
    case present
    case absent
    /// The Keychain could not be read.
    case unreadable
    /// Not read, because the endpoint or the model is not usable anyway.
    case notChecked
}

/// What each line says for what the probes found. Pure: it reaches nothing.
enum ConnectionEvaluation {
    static func lines(inputs: ConnectionCheckInputs, inventory: Result<[LocalModel], Error>, key: KeyPresence,
                      verifier: VerifierAvailability.Status) -> [ConnectionLine] {
        [ollama(inventory, endpoint: inputs.ollama),
         preferredModel(inventory, preferred: inputs.preferredModel),
         cloudProvider(endpoint: inputs.cloudEndpoint, model: inputs.cloudModel, key: key),
         self.verifier(verifier)]
    }

    /// Ollama answered `GET /api/tags` on the configured loopback port, or why not.
    static func ollama(_ inventory: Result<[LocalModel], Error>, endpoint: OllamaEndpoint) -> ConnectionLine {
        switch inventory {
        case .success(let models):
            let listed: String
            if models.isEmpty {
                listed = "lists no compatible local chat model"
            } else {
                listed = "lists \(models.count) compatible local model" + (models.count == 1 ? "" : "s")
            }
            return ConnectionLine(item: .ollama, state: .ok,
                                  reason: "Ollama answered on \(endpoint.address) and " + listed + ".")
        case .failure(let error):
            return ConnectionLine(item: .ollama, state: .unreachable, reason: unreachable(error, endpoint: endpoint))
        }
    }

    /// Why the inventory read on `endpoint` failed.
    static func unreachable(_ error: Error, endpoint: OllamaEndpoint) -> String {
        let address = endpoint.address
        if let failure = error as? URLError {
            switch failure.code {
            case .cannotConnectToHost, .cannotFindHost, .networkConnectionLost, .notConnectedToInternet:
                return "Nothing answered on \(address). Start Ollama, or set the port it listens on under Ollama "
                    + "connection in Models."
            case .timedOut:
                return "Nothing answered on \(address) in time. Ollama may be busy or stopped."
            default:
                return "The request to \(address) failed: " + failure.localizedDescription
            }
        }
        if let failure = error as? InferenceFailure {
            switch failure {
            case .rejected(let code, _):
                return "The service on \(address) answered with HTTP \(code), not with Ollama's model list."
            case .oversized:
                return "The reply on \(address) was larger than a model list can be."
            case .invalidStream:
                return "The reply on \(address) was not an HTTP response."
            default:
                break
            }
        }
        if error is DecodingError {
            return "The service on \(address) answered, but not with Ollama's model list."
        }
        return "The request to \(address) failed: " + error.localizedDescription
    }

    /// The preferred model is listed by name, as the engine requires; with automatic routing, there
    /// is at least one model to route to.
    static func preferredModel(_ inventory: Result<[LocalModel], Error>, preferred: String) -> ConnectionLine {
        guard case .success(let models) = inventory else {
            return ConnectionLine(item: .preferredModel, state: .unreachable,
                                  reason: "Not checked, because Ollama did not answer.")
        }
        if preferred.isEmpty {
            guard !models.isEmpty else {
                return ConnectionLine(item: .preferredModel, state: .missing,
                                      reason: "No preferred model is set, and Ollama lists no compatible local "
                                        + "chat model to route to. Pull a model in Ollama.")
            }
            let choice = models.count == 1 ? "uses the one listed model"
                : "chooses among the \(models.count) listed models"
            return ConnectionLine(item: .preferredModel, state: .ok,
                                  reason: "No preferred model is set: automatic routing " + choice + ".")
        }
        guard models.contains(where: { $0.name == preferred }) else {
            return ConnectionLine(item: .preferredModel, state: .missing,
                                  reason: preferred + " is not listed by Ollama as an installed local chat model. "
                                    + "Pull it in Ollama, or choose another preferred model in Models.")
        }
        return ConnectionLine(item: .preferredModel, state: .ok, reason: preferred + " is installed.")
    }

    /// Why `endpoint` would be refused as a cloud endpoint, or nil when it would be used. These are
    /// the conditions `InferenceEngine` checks before a cloud request (`InferenceFailure.invalidEndpoint`).
    static func endpointProblem(_ endpoint: String) -> String? {
        guard let url = URL(string: endpoint), url.scheme?.lowercased() == "https" else {
            return "it is not an HTTPS address"
        }
        guard let host = url.host, !host.isEmpty else {
            return "it has no host"
        }
        guard url.user == nil, url.password == nil else {
            return "it carries a user name or password"
        }
        guard url.query == nil, url.fragment == nil else {
            return "it carries a query or a fragment"
        }
        guard !url.path.isEmpty, url.path != "/" else {
            return "it has no path, such as /v1/chat/completions"
        }
        return nil
    }

    /// Whether the model ID would be accepted: not blank, and at most 256 bytes, as the engine
    /// requires.
    static func modelUsable(_ model: String) -> Bool {
        !model.trimmingCharacters(in: .whitespaces).isEmpty && model.utf8.count <= 256
    }

    /// The cloud provider is set up: a usable endpoint and model, and an API key in the Keychain.
    /// The provider itself is never contacted.
    static func cloudProvider(endpoint: String, model: String, key: KeyPresence) -> ConnectionLine {
        func missing(_ reason: String) -> ConnectionLine {
            ConnectionLine(item: .cloudProvider, state: .missing, reason: reason)
        }
        guard !endpoint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return missing("No cloud provider is set. It is optional: local inference needs none.")
        }
        if let problem = endpointProblem(endpoint) {
            return missing("The endpoint would be refused: " + problem + ".")
        }
        guard modelUsable(model) else {
            return missing("No usable cloud model ID is set.")
        }
        let host = URL(string: endpoint)?.host ?? endpoint
        switch key {
        case .present:
            return ConnectionLine(item: .cloudProvider, state: .ok,
                                  reason: "\(host) with model \(model) and an API key in the Keychain. Not "
                                    + "contacted: this check never sends anything to the provider.")
        case .absent:
            return missing("No API key is saved in the Keychain for this endpoint.")
        case .unreadable:
            return ConnectionLine(item: .cloudProvider, state: .unreachable,
                                  reason: "The Keychain could not be read, so the API key was not checked.")
        case .notChecked:
            return missing("The API key was not checked.")
        }
    }

    static func verifier(_ status: VerifierAvailability.Status) -> ConnectionLine {
        let state: ConnectionLine.State
        switch status.state {
        case .ready:
            state = .ok
        case .missing:
            state = .missing
        case .unreachable:
            state = .unreachable
        }
        return ConnectionLine(item: .verifier, state: state, reason: status.reason)
    }
}

/// What "Check connections" may reach. Production reads the inventory through the app's
/// `AnswerEngine` and the key through its `APIKeyStore`; tests pass fakes. None of these can send
/// a request to a cloud provider.
struct ConnectionProbes: Sendable {
    /// Ollama's model list on the given loopback endpoint (`GET /api/tags`).
    var inventory: @Sendable (OllamaEndpoint) async throws -> [LocalModel]
    /// Whether an API key is stored for the endpoint.
    var hasAPIKey: @Sendable (String) throws -> Bool
    /// The verifier's read-only availability check.
    var verifier: @Sendable () async -> VerifierAvailability.Status

    init(inventory: @escaping @Sendable (OllamaEndpoint) async throws -> [LocalModel],
         hasAPIKey: @escaping @Sendable (String) throws -> Bool,
         verifier: @escaping @Sendable () async -> VerifierAvailability.Status) {
        self.inventory = inventory
        self.hasAPIKey = hasAPIKey
        self.verifier = verifier
    }

    init(engine: any AnswerEngine, keys: any APIKeyStore,
         verifier: @escaping @Sendable () async -> VerifierAvailability.Status = {
             await VerifierAvailability.check()
         }) {
        inventory = { endpoint in
            try await engine.localModels(at: endpoint)
        }
        hasAPIKey = { endpoint in
            try !keys.apiKey(endpoint: endpoint).isEmpty
        }
        self.verifier = verifier
    }
}

/// "Check connections" (connection health): Ollama, the preferred model, the cloud provider's
/// settings and the verifier VM, checked only when the user asks. Nothing here runs by itself.
@MainActor
final class ConnectionHealth: ObservableObject {
    @Published private(set) var report: ConnectionHealthReport?
    @Published private(set) var checking = false
    private let probes: ConnectionProbes
    /// Counts `forget` calls, so a check that was running when one came drops its result.
    private var generation = 0

    init(probes: ConnectionProbes) {
        self.probes = probes
    }

    /// The last report, when it was made with `config`'s current settings; nil otherwise.
    func report(for config: InferenceConfiguration) -> ConnectionHealthReport? {
        guard let report, report.inputs == ConnectionCheckInputs(config) else {
            return nil
        }
        return report
    }

    /// Forgets the last report, and the result of a check still running. Called when an API key is saved
    /// or removed, which the report's inputs cannot show: a report that said "No API key is saved", or
    /// that the key was there, would otherwise still be shown as current.
    func forget() {
        generation += 1
        report = nil
    }

    /// Check every connection with `config`'s settings. Only the button calls this; does nothing
    /// while a check runs. The three probes run at the same time.
    func check(_ config: InferenceConfiguration) async {
        guard !checking else {
            return
        }
        checking = true
        defer {
            checking = false
        }
        let started = generation
        let inputs = ConnectionCheckInputs(config)
        let probes = self.probes
        async let inventory = Self.inventory(probes, endpoint: inputs.ollama)
        async let key = Self.keyPresence(probes, endpoint: inputs.cloudEndpoint, model: inputs.cloudModel)
        async let verifier = probes.verifier()
        let lines = await ConnectionEvaluation.lines(inputs: inputs, inventory: inventory, key: key,
                                                     verifier: verifier)
        guard generation == started else {
            return
        }
        report = ConnectionHealthReport(inputs: inputs, lines: lines, checkedAt: Date())
    }

    nonisolated private static func inventory(_ probes: ConnectionProbes,
                                              endpoint: OllamaEndpoint) async -> Result<[LocalModel], Error> {
        do {
            return .success(try await probes.inventory(endpoint))
        } catch {
            return .failure(error)
        }
    }

    /// Reads the Keychain only for an endpoint and model a request could use.
    nonisolated private static func keyPresence(_ probes: ConnectionProbes, endpoint: String,
                                                model: String) async -> KeyPresence {
        guard !endpoint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              ConnectionEvaluation.endpointProblem(endpoint) == nil,
              ConnectionEvaluation.modelUsable(model) else {
            return .notChecked
        }
        do {
            return try probes.hasAPIKey(endpoint) ? .present : .absent
        } catch {
            return .unreadable
        }
    }
}
