// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI
import NexusCapture
import NexusIntelligence
import NexusStorage
import NexusVerification

enum Page: String, CaseIterable, Identifiable {
    case dashboard = "Dashboard", live = "Live session", coding = "Coding workspace", mock = "Mock studio"
    case knowledge = "Knowledge base", history = "Session history", analytics = "Analytics"
    case models = "Models", privacy = "Privacy", api = "API configuration", performance = "Performance", about = "About"
    var id: Self { self }
    var symbol: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .live: return "waveform"
        case .coding: return "chevron.left.forwardslash.chevron.right"
        case .mock: return "person.2"
        case .knowledge: return "books.vertical"
        case .history: return "clock.arrow.circlepath"
        case .analytics: return "chart.bar"
        case .models: return "cpu"
        case .privacy: return "hand.raised"
        case .api: return "network"
        case .performance: return "gauge.with.dots.needle.50percent"
        case .about: return "info.circle"
        }
    }
    /// The pages that send questions. Other pages never do.
    var requestOrigin: RequestOrigin? {
        switch self {
        case .live: return .live
        case .coding: return .coding
        case .mock: return .mock
        default: return nil
        }
    }
}

@MainActor
final class Workspace: ObservableObject {
    @Published var page: Page = .dashboard
    @Published var question = ""
    @Published var answer = ""
    @Published var route = ""
    @Published var message = ""
    @Published var mode: InterviewMode = .technical
    @Published var config = InferenceConfiguration()
    @Published var models = [LocalModel]()
    @Published var modelStatus = "Inventory has not been checked."
    @Published var loadingModels = false
    @Published var busy = false
    @Published var authorized = false
    @Published var useProfile = false
    @Published var useOCR = false
    @Published var useImage = false
    @Published var sessionProfile = ""
    @Published var profile = ""
    @Published var history = [SessionEntry]()
    @Published var current = [SessionEntry]()
    @Published var failures = 0
    @Published var requests = 0
    @Published var consentToSave = UserDefaults.standard.bool(forKey: "saveHistory") {
        didSet { UserDefaults.standard.set(consentToSave, forKey: "saveHistory") }
    }
    @Published var retention = UserDefaults.standard.object(forKey: "retention") as? Int ?? 7 {
        didSet { UserDefaults.standard.set(retention, forKey: "retention") }
    }
    @Published var language = CodingLanguage.python
    @Published var draftCode = ""
    @Published var caseRows = [CaseRow()]
    @Published var report: VerificationReport?
    @Published var checking = false
    @Published var mockTopic: InterviewMode = .technical
    @Published var mockIndex = 0
    @Published var candidate = ""
    @Published var mockReviews = [MockReview]()
    @Published var runKind: Page = .live
    let capture = CaptureController()
    let engine = InferenceEngine()
    private var vault: Vault?
    /// Saved history exists but its Keychain key is gone (STO-1). Saving is unavailable
    /// until the key is restored or the unreadable history is deleted.
    @Published var vaultKeyMissing = false
    /// An erase destroyed the key but could not delete every file. Persisted so the next
    /// launch does not suggest restoring a key that was destroyed on purpose.
    @Published var eraseIncomplete = UserDefaults.standard.bool(forKey: "eraseIncomplete") {
        didSet { UserDefaults.standard.set(eraseIncomplete, forKey: "eraseIncomplete") }
    }
    private var opening: Task<Vault, Error>?
    private var erasing = false
    /// Completed turns of this session, tagged with their page, so each page's requests
    /// see only that page's history.
    private var conversation: [ConversationTurn] = []
    private var generation: Task<Void, Never>?, checkTask: Task<Void, Never>?
    private var serial = UUID()
    /// Changed by every erase. An open that started before the change must not install its
    /// connection afterwards, because it points at deleted files.
    private var storageGeneration = UUID()

    init() {
        config.cloudEndpoint = UserDefaults.standard.string(forKey: "endpoint") ?? ""
        config.cloudModel = UserDefaults.standard.string(forKey: "cloudModel") ?? ""
        config.localModel = UserDefaults.standard.string(forKey: "localModel") ?? ""
    }
    func bootstrap() async {
        await refreshModels()
        if consentToSave || UserDefaults.standard.bool(forKey: "hasVault") { await reload() }
    }
    func refreshModels() async {
        guard !loadingModels else { return }
        loadingModels = true
        defer { loadingModels = false }
        do {
            models = try await engine.localModels()
            modelStatus = models.isEmpty ? "No compatible model in Ollama." : "\(models.count) local model\(models.count == 1 ? "" : "s") available"
        } catch {
            models = []
            modelStatus = "Ollama unavailable. Start Ollama and refresh."
        }
    }
    func database() async throws -> Vault {
        if let vault { return vault }
        guard !erasing else { throw StorageError.database("Saved data is being erased.") }
        let generationAtStart = storageGeneration
        // Callers that arrive while the vault is opening share that one open, so two
        // first-time opens cannot race each other.
        if let opening {
            let opened = try await opening.value
            try checkNotErased(since: generationAtStart)
            return opened
        }
        let task = Task.detached { try Vault.openDefault() }
        opening = task
        defer { opening = nil }
        let keyWasMissing = vaultKeyMissing
        do {
            let opened = try await task.value
            try checkNotErased(since: generationAtStart)
            vault = opened
            vaultKeyMissing = false
            eraseIncomplete = false
            UserDefaults.standard.set(true, forKey: "hasVault")
            if keyWasMissing {
                message = "The encryption key was found. Saved history is readable again."
            }
            return opened
        } catch StorageError.vaultKeyMissing(let records) {
            vaultKeyMissing = true
            throw StorageError.vaultKeyMissing(records: records)
        }
    }

    private func checkNotErased(since generation: UUID) throws {
        guard generation == storageGeneration else {
            throw StorageError.database("Saved data was erased while it was being opened.")
        }
    }

    /// Load history and the profile independently, so that a problem with one does not
    /// hide the other (DESK-8).
    func reload() async {
        let store: Vault
        do {
            store = try await database()
        } catch {
            message = error.localizedDescription
            return
        }
        var problems: [String] = []
        do {
            try await store.expire(before: Date().addingTimeInterval(-Double(retention) * 86400))
            let loaded = try await store.sessions()
            history = loaded.entries
            let skipped = loaded.unreadableCount
            if skipped > 0 {
                let noun = skipped == 1 ? "answer could" : "answers could"
                problems.append("\(skipped) saved \(noun) not be read and \(skipped == 1 ? "was" : "were") skipped.")
            }
        } catch {
            problems.append(error.localizedDescription)
        }
        do {
            profile = try await store.profile()
            sessionProfile = profile
        } catch StorageError.invalidRecord {
            problems.append("The saved profile could not be decrypted.")
        } catch {
            problems.append(error.localizedDescription)
        }
        if !problems.isEmpty {
            message = problems.joined(separator: " ")
        }
    }
    func saveProfile() async {
        do {
            let text = profile
            let store = try await database()
            try await store.saveProfile(text)
            sessionProfile = text
            message = "Confirmed profile saved in the encrypted vault."
        } catch { message = error.localizedDescription }
    }
    func deleteEntry(_ entry: SessionEntry) async {
        do {
            let store = try await database()
            try await store.delete(entry.id)
            history.removeAll { $0.id == entry.id }
            current.removeAll { $0.id == entry.id }
            // A deleted answer must not be sent as an earlier turn again.
            conversation.removeAll { $0.id == entry.id }
            await engine.clearCache()
        } catch { message = error.localizedDescription }
    }
    func erase() async {
        let keyWasMissing = vaultKeyMissing
        end()
        do {
            if try await eraseStore(keyWasMissing: keyWasMissing) {
                clearSavedDataFromScreen()
                message = keyWasMissing
                    ? "Unreadable saved data deleted."
                    : "Saved answers and profile deleted from this Mac, and their encryption key destroyed."
            }
        } catch StorageError.eraseIncomplete(let reason) {
            // The key is gone, so nothing saved can be shown again.
            clearSavedDataFromScreen()
            eraseIncomplete = true
            vaultKeyMissing = true
            message = StorageError.eraseIncomplete(reason).localizedDescription
        } catch {
            message = error.localizedDescription
        }
    }

    private func clearSavedDataFromScreen() {
        profile = ""
        sessionProfile = ""
        history = []
    }

    /// Erase saved data: destroy the vault key, then delete the database files (STO-4).
    /// This works whatever state the store is in, because it never needs to read it.
    /// Returns false when nothing was deleted because the key turned up after the warning
    /// that led the user to confirm.
    private func eraseStore(keyWasMissing: Bool) async throws -> Bool {
        if keyWasMissing && !eraseIncomplete {
            // The confirmation was given for unreadable data. If the key is back, or its
            // state cannot be checked, delete nothing.
            do {
                _ = try await database()
                await reload()
                message = "The encryption key was found, so saved history is readable again. Nothing was deleted."
                return false
            } catch StorageError.vaultKeyMissing {
                // Still unreadable: erase as confirmed.
            } catch {
                let keyAbsent = try await Task.detached { try KeychainVaultKeys().existingKey() == nil }.value
                guard keyAbsent else { throw error }
            }
        }
        // From here on, no open may install a connection to the files being deleted.
        erasing = true
        storageGeneration = UUID()
        vault = nil
        defer {
            erasing = false
            storageGeneration = UUID()
            vault = nil
        }
        try await Task.detached { try Vault.erase(at: Vault.defaultURL(), keys: KeychainVaultKeys()) }.value
        vaultKeyMissing = false
        eraseIncomplete = false
        UserDefaults.standard.set(false, forKey: "hasVault")
        return true
    }
    func saveProvider(key: String, changeKey: Bool) async {
        let endpoint = config.cloudEndpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: endpoint), url.scheme == "https", url.host != nil, url.user == nil,
              url.password == nil, url.query == nil, url.fragment == nil, url.path.count > 1 else {
            message = "Enter the full HTTPS chat completions endpoint."; return
        }
        do {
            if changeKey { try await Task.detached { try Credentials.saveAPIKey(key, endpoint: endpoint) }.value }
            UserDefaults.standard.set(endpoint, forKey: "endpoint")
            UserDefaults.standard.set(config.cloudModel, forKey: "cloudModel")
            message = "Saved provider settings."
        } catch { message = error.localizedDescription }
    }

    func ask(_ prompt: String, as interviewMode: InterviewMode, page origin: Page, image: Data? = nil) {
        guard !busy, !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if interviewMode == .live && !authorized { message = "Confirm that live assistance is authorized."; return }
        guard let requestOrigin = origin.requestOrigin else { return }
        // The Live page's switches attach context to Live requests only (DESK-6).
        let attachments = LiveAttachments(
            screen: useOCR ? [capture.screenSummary, capture.screenText].joined(separator: "\n") : "",
            image: useImage ? image : nil,
            profile: useProfile ? sessionProfile : ""
        )
        let request = RequestBuilder.request(
            question: prompt,
            mode: interviewMode,
            language: language.displayName,
            origin: requestOrigin,
            conversation: conversation,
            live: attachments
        )
        let selectedConfig = config
        let run = UUID()
        serial = run; busy = true; runKind = origin; answer = ""; message = ""; route = "Selecting model"
        requests += 1
        let selectedMock = mockQuestion
        let selectedReply = candidate
        let keepRecord = consentToSave
        generation = Task {
            let start = ProcessInfo.processInfo.systemUptime
            let timing = TokenTiming()
            do {
                var settings = selectedConfig
                if settings.mode != .local && settings.cloudConsent {
                    let endpoint = settings.cloudEndpoint
                    settings.cloudAPIKey = try await Task.detached { try Credentials.apiKey(endpoint: endpoint) }.value
                }
                try await engine.answer(request, configuration: settings) { [weak self] event in
                    await self?.receive(event, run: run, timing: timing, start: start)
                }
                try Task.checkCancellation()
                guard serial == run else { return }
                let entry = SessionEntry(mode: interviewMode.rawValue, question: prompt, answer: answer, model: route,
                    firstTokenMS: timing.first, elapsedMS: (ProcessInfo.processInfo.systemUptime - start) * 1000)
                current.append(entry)
                if current.count > 100 { current.removeFirst() }
                conversation.append(ConversationTurn(id: entry.id, origin: requestOrigin,
                                                     turn: InterviewTurn(question: prompt, answer: answer)))
                if conversation.count > 100 { conversation.removeFirst() }
                if origin == .mock { mockReviews.append(MockReview(question: selectedMock, response: selectedReply, feedback: answer)) }
                var saveProblem: String?
                if keepRecord && consentToSave {
                    // The answer itself succeeded, so a storage error is reported on its own
                    // and is not counted as a failed request.
                    do {
                        let store = try await database()
                        guard serial == run && consentToSave else { return }
                        try await store.save(entry)
                        guard serial == run else { return }
                        history = try await store.sessions().entries
                    } catch {
                        saveProblem = "Answer shown but not saved. " + error.localizedDescription
                    }
                }
                if serial == run {
                    message = saveProblem ?? "Generated response"
                }
            } catch {
                if serial == run && !Task.isCancelled { message = error.localizedDescription; failures += 1 }
            }
            if serial == run { busy = false; generation = nil }
        }
    }
    private func receive(_ event: InferenceEvent, run: UUID, timing: TokenTiming, start: Double) {
        guard run == serial else { return }
        switch event {
        case .route(let name): route = name
        case .token(let text):
            if timing.first == nil && !text.isEmpty { timing.first = (ProcessInfo.processInfo.systemUptime - start) * 1000 }
            answer += text
        }
    }
    func cancelAnswer() {
        serial = UUID(); generation?.cancel(); generation = nil
        if busy { message = "Cancelled. Displayed text may be partial." }
        busy = false
    }
    func end() {
        cancelAnswer(); cancelCheck(); capture.stopAll(); capture.clearTranscript()
        question = ""; answer = ""; route = ""; current = []; conversation = []; authorized = false
        useOCR = false; useImage = false; useProfile = false; config.cloudConsent = false; config.cloudContext = []
        config.mode = .local
        candidate = ""; mockReviews = []; mockIndex = 0
        draftCode = ""; caseRows = [CaseRow()]; report = nil
        message = "Session ended."
        Task { await engine.clearCache() }
    }
    func verify() {
        guard !checking else { return }
        let cases = caseRows.map { VerificationCase(input: $0.input, expectedOutput: $0.expected) }
        let source = draftCode, lang = language
        checking = true; report = nil
        checkTask = Task {
            let result = await CodeVerifier().verify(language: lang, source: source, cases: cases)
            guard !Task.isCancelled else { return }
            report = result; checking = false
        }
    }
    func cancelCheck() { checkTask?.cancel(); checkTask = nil; checking = false }
}
@MainActor private final class TokenTiming { var first: Double? }
struct CaseRow: Identifiable { let id = UUID(); var input = ""; var expected = "" }
struct MockReview: Identifiable { let id = UUID(); let question, response, feedback: String }

extension Workspace {
    var mockQuestion: String {
        let questions: [String]
        switch mockTopic {
        case .hr, .behavioral: questions = ["Tell me about a time you changed your mind after a disagreement.", "How did you handle a deadline that was at risk?", "Describe feedback that changed how you work."]
        case .systemDesign, .cloudComputing: questions = ["Design a notification service that can recover from a regional outage.", "How would you keep a read-heavy service consistent?", "How would you reduce the cost of a bursty workload?"]
        case .machineLearning, .mlops, .research: questions = ["Your offline evaluation improved but production results fell. How would you investigate?", "Design an experiment that separates signal from data leakage.", "How would you monitor a model after launch?"]
        case .cybersecurity: questions = ["How would you protect credentials in a desktop app?", "Walk through a threat model for a file import feature.", "How would you detect and contain a compromised service account?"]
        case .algorithms: questions = ["Find the longest substring with no repeated characters. Explain your invariant.", "How would you detect a cycle in a directed graph?", "How would you merge overlapping intervals?"]
        default: questions = ["How would you investigate a slow database query?", "Explain a concurrency bug and how you would test the fix.", "When would you choose a queue over a direct service call?"]
        }
        return questions[mockIndex % questions.count]
    }
}
