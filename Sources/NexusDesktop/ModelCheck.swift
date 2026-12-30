// Copyright (c) 2026 Vineet Bhatt
import Foundation
import NexusIntelligence

/// Checks a local model when the user asks (model health check). Production uses
/// `OllamaModelCheck`; tests use a fake.
protocol ModelChecking: Sendable {
    /// Whether the installed model `name` is listed, described and answers a one-token request,
    /// loaded with a window of `contextTokens`.
    func check(model name: String, contextTokens: Int) async -> ModelHealth
    /// The same check against the Ollama service on `endpoint`, the port the user chose.
    func check(model name: String, contextTokens: Int, endpoint: OllamaEndpoint) async -> ModelHealth
}

extension OllamaModelCheck: ModelChecking {}

/// The result of the last "Check model", with the model it checked.
struct ModelHealthReport: Equatable {
    let model: String
    let health: ModelHealth

    /// What Ollama said about the model, when it described it.
    var details: ModelDetails? {
        switch health {
        case .loadable(let details, _), .installed(let details, _):
            return details
        case .notInstalled, .notResponding:
            return nil
        }
    }

    /// Whether the model answered the one-token request.
    var isLoadable: Bool {
        if case .loadable = health {
            return true
        }
        return false
    }
}

/// Which model "Check model" checks.
enum ModelCheckTarget {
    /// The preferred model when one is set, even one that is not installed, so the check can say
    /// so. With automatic routing, the local model the next request would use, as the Dashboard
    /// names it; nil when that is not a local model (Cloud mode, or no inventory).
    static func name(preferred: String, inUse: ModelInUse) -> String? {
        if !preferred.isEmpty {
            return preferred
        }
        if case .local(let name, _) = inUse {
            return name
        }
        return nil
    }
}

/// The words the Models page and the Dashboard use for model checks and memory fit.
enum ModelCheckText {
    /// Memory in the units macOS reports it in, so that 75 % of "24 GB" reads as "18 GB".
    static func memory(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .memory)
    }

    /// The Dashboard's warning that `model` does not fit in `memory`.
    static func memoryWarning(model: LocalModel, memory: MemoryBudget) -> String {
        let physical = Self.memory(Int64(clamping: memory.physicalMemory))
        return "\(model.name) takes about \(Self.memory(model.size)) of memory, more than the "
            + "\(Self.memory(memory.modelLimit)) this Mac leaves for a model (\(physical) with "
            + "\(memory.reservePercent) % kept free). It may swap or fail to load."
    }

    /// Beside "Check model": which model it checks, or why it cannot.
    static func target(_ name: String?) -> String {
        guard let name else {
            return "Choose a preferred model, or refresh the inventory, to check a model."
        }
        return "Check whether \(name) is installed and answers a one-token request. "
            + "This loads the model into memory, as a question would."
    }

    /// One sentence on what the check found.
    static func summary(_ report: ModelHealthReport) -> String {
        switch report.health {
        case .loadable(_, let seconds):
            let time = seconds.map { " in " + Self.seconds($0) } ?? ""
            return "\(report.model) is installed and answered a one-token request\(time)."
        case .installed(_, let problem):
            return "\(report.model) is installed but did not answer. \(problem)"
        case .notInstalled:
            // Also a model that is installed but is not a local chat model: a cloud model, or one without
            // the completion capability (models review, finding 3).
            return "\(report.model) is not an installed local chat model in Ollama. Refresh the inventory, "
                + "or pull the model in Ollama."
        case .notResponding(let reason):
            return "\(report.model) could not be checked. \(reason)"
        }
    }

    static func seconds(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1))) + " s"
    }

    /// What Ollama said about the model, such as "30.5B parameters · Q4_K_M · 262,144-token
    /// context · 17.28 GB".
    static func facts(_ details: ModelDetails) -> String {
        var parts: [String] = []
        if let size = details.parameterSize {
            parts.append(size + " parameters")
        }
        if let quantization = details.quantization {
            parts.append(quantization)
        }
        if let context = details.contextLength {
            parts.append("\(context.formatted())-token context")
        }
        parts.append(memory(details.fileSize))
        return parts.joined(separator: " · ")
    }

    /// An inventory row's labels, such as "30.5B · Q4_K_M", or nil when Ollama gave none.
    static func inventoryLabels(_ model: LocalModel) -> String? {
        let parts = [model.parameterSize, model.quantization].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

extension ProviderSettings {
    /// The Dashboard's warning when `inUse` is an installed local model that does not fit in the
    /// memory routing uses; nil otherwise, and always for a cloud model.
    func memoryWarning(for inUse: ModelInUse) -> String? {
        guard case .local(let name, _) = inUse,
              let model = models.first(where: { $0.name == name }),
              !config.localMemory.fits(model) else {
            return nil
        }
        return ModelCheckText.memoryWarning(model: model, memory: config.localMemory)
    }
}

extension Workspace {
    /// The last "Check model" result.
    var modelHealth: ModelHealthReport? { provider.health }
    var checkingModel: Bool { provider.checkingModel }

    /// The model "Check model" would check now (`ModelCheckTarget`).
    var modelToCheck: String? {
        ModelCheckTarget.name(preferred: config.localModel, inUse: modelInUse)
    }

    /// "Check model": check `modelToCheck`. Only the button calls this; nothing checks a model by
    /// itself.
    func checkModel() async {
        guard let name = modelToCheck else {
            return
        }
        await provider.checkModel(named: name)
    }

    /// Set when the model the next request would use does not fit in this Mac's memory.
    var memoryWarning: String? {
        provider.memoryWarning(for: modelInUse)
    }
}
