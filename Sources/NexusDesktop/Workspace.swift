// Copyright (c) 2026 Vineet Bhatt
import AppKit
import Combine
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

/// The app's view model. It holds page and editing state, and composes the two models
/// with real logic, `SavedData` (the encrypted vault) and `AnswerSession` (answering).
/// Their properties are forwarded under the names the views already use, and their
/// change notifications are relayed, so the views observe only this object.
@MainActor
final class Workspace: ObservableObject {
    @Published var page: Page = .dashboard
    @Published var question = ""
    @Published var message = ""
    @Published var mode: InterviewMode = .technical
    @Published var config = InferenceConfiguration()
    @Published var models = [LocalModel]()
    @Published var modelStatus = "Inventory has not been checked."
    @Published var loadingModels = false
    @Published var authorized = false
    @Published var useProfile = false
    @Published var useOCR = false
    @Published var useImage = false
    @Published var language = CodingLanguage.python
    @Published var draftCode = ""
    @Published var caseRows = [CaseRow()]
    @Published var report: VerificationReport?
    @Published var checking = false
    @Published var mockTopic: InterviewMode = .technical
    @Published var mockIndex = 0
    @Published var candidate = ""
    @Published var mockReviews = [MockReview]()
    let capture = CaptureController()
    let saved: SavedData
    let answers: AnswerSession
    private let engine: AnswerEngine
    private let defaults: UserDefaults
    private var checkTask: Task<Void, Never>?
    private var subscriptions: Set<AnyCancellable> = []

    init(
        engine: AnswerEngine = InferenceEngine(),
        vaultService: VaultService = DefaultVaultService(),
        defaults: UserDefaults = .standard
    ) {
        let relay = MessageRelay()
        let saved = SavedData(service: vaultService, defaults: defaults, report: { relay.send($0) })
        self.saved = saved
        self.answers = AnswerSession(engine: engine, saved: saved, report: { relay.send($0) })
        self.engine = engine
        self.defaults = defaults
        relay.target = self
        config.cloudEndpoint = defaults.string(forKey: "endpoint") ?? ""
        config.cloudModel = defaults.string(forKey: "cloudModel") ?? ""
        config.localModel = defaults.string(forKey: "localModel") ?? ""
        saved.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        answers.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
    }

    // MARK: Forwarded state

    var history: [SessionEntry] { saved.history }
    var sessionProfile: String { saved.sessionProfile }
    var vaultKeyMissing: Bool { saved.vaultKeyMissing }
    var eraseIncomplete: Bool { saved.eraseIncomplete }
    var profile: String {
        get { saved.profile }
        set { saved.profile = newValue }
    }
    var consentToSave: Bool {
        get { saved.consentToSave }
        set { saved.consentToSave = newValue }
    }
    var retention: Int {
        get { saved.retention }
        set { saved.retention = newValue }
    }
    var answer: String { answers.answer }
    var route: String { answers.route }
    var busy: Bool { answers.busy }
    var current: [SessionEntry] { answers.current }
    var failures: Int { answers.failures }
    var requests: Int { answers.requests }
    var runKind: Page { answers.runKind }

    // MARK: Lifecycle

    func bootstrap() async {
        await refreshModels()
        if saved.consentToSave || saved.hasVault {
            await saved.reload()
        }
    }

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

    // MARK: Saved data

    func reload() async {
        await saved.reload()
    }

    func saveProfile() async {
        await saved.saveProfile()
    }

    func deleteEntry(_ entry: SessionEntry) async {
        do {
            try await saved.delete(entry)
            // A deleted answer must not be sent as an earlier turn again.
            answers.forget(entry.id)
            await engine.clearCache()
        } catch {
            message = error.localizedDescription
        }
    }

    func erase() async {
        let keyWasMissing = saved.vaultKeyMissing
        end()
        do {
            switch try await saved.erase(keyWasMissing: keyWasMissing) {
            case .erased:
                message = keyWasMissing
                    ? "Unreadable saved data deleted."
                    : "Saved answers and profile deleted from this Mac, and their encryption key destroyed."
            case .keptBecauseKeyFound:
                message = "The encryption key was found, so saved history is readable again. Nothing was deleted."
            }
        } catch {
            message = error.localizedDescription
        }
    }

    func saveProvider(key: String, changeKey: Bool) async {
        let endpoint = config.cloudEndpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: endpoint), url.scheme == "https", url.host != nil, url.user == nil,
              url.password == nil, url.query == nil, url.fragment == nil, url.path.count > 1 else {
            message = "Enter the full HTTPS chat completions endpoint."
            return
        }
        do {
            if changeKey {
                try await Task.detached { try Credentials.saveAPIKey(key, endpoint: endpoint) }.value
            }
            defaults.set(endpoint, forKey: "endpoint")
            defaults.set(config.cloudModel, forKey: "cloudModel")
            message = "Saved provider settings."
        } catch {
            message = error.localizedDescription
        }
    }

    // MARK: Answering

    func ask(_ prompt: String, as interviewMode: InterviewMode, page origin: Page, image: Data? = nil) {
        guard !answers.busy, !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if interviewMode == .live && !authorized {
            message = "Confirm that live assistance is authorized."
            return
        }
        guard let requestOrigin = origin.requestOrigin else { return }
        // The Live page's switches attach context to Live requests only (DESK-6).
        let attachments = LiveAttachments(
            screen: useOCR ? [capture.screenSummary, capture.screenText].joined(separator: "\n") : "",
            image: useImage ? image : nil,
            profile: useProfile ? saved.sessionProfile : ""
        )
        var request = AnswerRequest(
            prompt: prompt,
            mode: interviewMode,
            origin: requestOrigin,
            page: origin,
            language: language.displayName,
            attachments: attachments,
            configuration: config
        )
        if origin == .mock {
            let selectedMock = mockQuestion
            let selectedReply = candidate
            request.onAnswer = { [weak self] answer in
                self?.mockReviews.append(MockReview(question: selectedMock, response: selectedReply, feedback: answer))
            }
        }
        answers.ask(request)
    }

    func cancelAnswer() {
        answers.cancel()
    }

    func end() {
        answers.reset()
        cancelCheck()
        capture.stopAll()
        capture.clearTranscript()
        question = ""
        authorized = false
        useOCR = false
        useImage = false
        useProfile = false
        config.cloudConsent = false
        config.cloudContext = []
        config.mode = .local
        candidate = ""
        mockReviews = []
        mockIndex = 0
        draftCode = ""
        caseRows = [CaseRow()]
        report = nil
        message = "Session ended."
        let engine = self.engine
        Task {
            await engine.clearCache()
        }
    }

    // MARK: Verification

    func verify() {
        guard !checking else { return }
        let cases = caseRows.map { VerificationCase(input: $0.input, expectedOutput: $0.expected) }
        let source = draftCode
        let lang = language
        checking = true
        report = nil
        checkTask = Task {
            let result = await CodeVerifier().verify(language: lang, source: source, cases: cases)
            guard !Task.isCancelled else { return }
            report = result
            checking = false
        }
    }

    func cancelCheck() {
        checkTask?.cancel()
        checkTask = nil
        checking = false
    }
}

/// Delivers status-line messages from the child models to the workspace, which is not
/// fully initialised when the children are created.
@MainActor
private final class MessageRelay {
    weak var target: Workspace?

    func send(_ message: String) {
        target?.message = message
    }
}

struct CaseRow: Identifiable {
    let id = UUID()
    var input = ""
    var expected = ""
}

struct MockReview: Identifiable {
    let id = UUID()
    let question: String
    let response: String
    let feedback: String
}

extension Workspace {
    var mockQuestion: String {
        let questions: [String]
        switch mockTopic {
        case .hr, .behavioral:
            questions = [
                "Tell me about a time you changed your mind after a disagreement.",
                "How did you handle a deadline that was at risk?",
                "Describe feedback that changed how you work.",
            ]
        case .systemDesign, .cloudComputing:
            questions = [
                "Design a notification service that can recover from a regional outage.",
                "How would you keep a read-heavy service consistent?",
                "How would you reduce the cost of a bursty workload?",
            ]
        case .machineLearning, .mlops, .research:
            questions = [
                "Your offline evaluation improved but production results fell. How would you investigate?",
                "Design an experiment that separates signal from data leakage.",
                "How would you monitor a model after launch?",
            ]
        case .cybersecurity:
            questions = [
                "How would you protect credentials in a desktop app?",
                "Walk through a threat model for a file import feature.",
                "How would you detect and contain a compromised service account?",
            ]
        case .algorithms:
            questions = [
                "Find the longest substring with no repeated characters. Explain your invariant.",
                "How would you detect a cycle in a directed graph?",
                "How would you merge overlapping intervals?",
            ]
        default:
            questions = [
                "How would you investigate a slow database query?",
                "Explain a concurrency bug and how you would test the fix.",
                "When would you choose a queue over a direct service call?",
            ]
        }
        return questions[mockIndex % questions.count]
    }
}
