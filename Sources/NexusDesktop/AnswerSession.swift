// Copyright (c) 2026 Vineet Bhatt
import Foundation
import NexusIntelligence
import NexusStorage

/// The inference calls the app makes. `InferenceEngine` provides them; tests use a fake.
protocol AnswerEngine: Sendable {
    func answer(_ request: InterviewRequest, configuration: InferenceConfiguration,
                onEvent: @escaping InferenceEngine.EventHandler) async throws
    func clearCache() async
    func localModels() async throws -> [LocalModel]
}

extension InferenceEngine: AnswerEngine {}

/// One question to answer, with everything it needs.
struct AnswerRequest {
    let prompt: String
    let mode: InterviewMode
    let origin: RequestOrigin
    let page: Page
    let language: String
    let attachments: LiveAttachments
    let configuration: InferenceConfiguration
    /// Called with the finished answer, for example to record a mock-interview review.
    var onAnswer: (@MainActor (String) -> Void)?
}

/// Streams answers, keeps this session's turns, and saves completed answers.
///
/// Status-line messages go through `report`. Inference goes through the injected
/// `AnswerEngine`, and saving through `SavedData`, so this model can be unit-tested.
@MainActor
final class AnswerSession: ObservableObject {
    @Published private(set) var answer = ""
    @Published private(set) var route = ""
    @Published private(set) var busy = false
    @Published private(set) var current = [SessionEntry]()
    @Published private(set) var failures = 0
    @Published private(set) var requests = 0
    @Published private(set) var runKind: Page = .live

    private let engine: AnswerEngine
    private let saved: SavedData
    private let apiKey: @Sendable (String) throws -> String
    private let report: @MainActor (String) -> Void
    /// Completed turns of this session, tagged with their page, so each page's requests
    /// see only that page's history.
    private var conversation: [ConversationTurn] = []
    private var generation: Task<Void, Never>?
    private var serial = UUID()

    init(
        engine: AnswerEngine,
        saved: SavedData,
        apiKey: @escaping @Sendable (String) throws -> String = { try Credentials.apiKey(endpoint: $0) },
        report: @escaping @MainActor (String) -> Void
    ) {
        self.engine = engine
        self.saved = saved
        self.apiKey = apiKey
        self.report = report
    }

    /// The run in progress, if any. For tests.
    var runInProgress: Task<Void, Never>? {
        generation
    }

    func ask(_ input: AnswerRequest) {
        guard !busy, !input.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        // The page's own switches decide what context travels with the request (DESK-6).
        let request = RequestBuilder.request(
            question: input.prompt,
            mode: input.mode,
            language: input.language,
            origin: input.origin,
            conversation: conversation,
            live: input.attachments
        )
        let run = UUID()
        serial = run
        busy = true
        runKind = input.page
        answer = ""
        route = "Selecting model"
        report("")
        requests += 1
        // Saved only if saving was on when asked and is still on when the answer completes.
        let keepRecord = saved.consentToSave
        generation = Task {
            await perform(request, input: input, run: run, keepRecord: keepRecord)
            if serial == run {
                busy = false
                generation = nil
            }
        }
    }

    /// Runs one request. Returns early only when the run was cancelled or replaced, in
    /// which case `busy` belongs to whoever replaced it.
    private func perform(_ request: InterviewRequest, input: AnswerRequest, run: UUID, keepRecord: Bool) async {
        let start = ProcessInfo.processInfo.systemUptime
        let timing = TokenTiming()
        do {
            var settings = input.configuration
            if settings.mode != .local && settings.cloudConsent {
                let endpoint = settings.cloudEndpoint
                let apiKey = self.apiKey
                settings.cloudAPIKey = try await Task.detached { try apiKey(endpoint) }.value
            }
            try await engine.answer(request, configuration: settings) { [weak self] event in
                await self?.receive(event, run: run, timing: timing, start: start)
            }
            try Task.checkCancellation()
        } catch {
            if serial == run && !Task.isCancelled {
                report(error.localizedDescription)
                failures += 1
            }
            return
        }
        guard serial == run else { return }

        let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1000
        // A spoken answer is recorded under the question the user reviewed (already redacted),
        // not the app's own request text (DESK-R1).
        let spoken = request.spokenQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        let asked = spoken.isEmpty ? input.prompt : spoken
        let entry = SessionEntry(mode: input.mode.rawValue, question: asked, answer: answer, model: route,
                                 firstTokenMS: timing.first, elapsedMS: elapsed)
        current.append(entry)
        if current.count > 100 {
            current.removeFirst()
        }
        // The turn records what it was derived from, so a cloud request without those
        // sharing permissions leaves it out (DATA-7).
        let turn = InterviewTurn(question: asked, answer: answer, sources: request.derivedSources)
        conversation.append(ConversationTurn(id: entry.id, origin: input.origin, turn: turn))
        if conversation.count > 100 {
            conversation.removeFirst()
        }
        input.onAnswer?(answer)

        // The answer itself succeeded, so a storage error is reported on its own and is
        // not counted as a failed request.
        var saveProblem: String?
        if keepRecord {
            do {
                try await saved.saveAnswer(entry, stillWanted: { [weak self] in self?.serial == run })
            } catch {
                saveProblem = "Answer shown but not saved. " + error.localizedDescription
            }
        }
        if serial == run {
            report(saveProblem ?? "Generated response")
        }
    }

    private func receive(_ event: InferenceEvent, run: UUID, timing: TokenTiming, start: Double) {
        guard run == serial else { return }
        switch event {
        case .route(let name):
            route = name
        case .token(let text):
            if timing.first == nil && !text.isEmpty {
                timing.first = (ProcessInfo.processInfo.systemUptime - start) * 1000
            }
            answer += text
        }
    }

    func cancel() {
        serial = UUID()
        generation?.cancel()
        generation = nil
        if busy {
            report("Cancelled. Displayed text may be partial.")
        }
        busy = false
    }

    /// End the session: cancel any run and forget this session's answers and turns.
    func reset() {
        cancel()
        answer = ""
        route = ""
        current = []
        conversation = []
    }

    /// Remove a deleted answer so it is not sent as an earlier turn again.
    func forget(_ id: UUID) {
        current.removeAll { $0.id == id }
        conversation.removeAll { $0.id == id }
    }

    /// The earlier turns of this session from `origin`, before any cloud filtering. The spoken-question
    /// review card and tests read them.
    func turns(for origin: RequestOrigin) -> [InterviewTurn] {
        conversation.filter { $0.origin == origin }.map(\.turn)
    }
}

@MainActor private final class TokenTiming {
    var first: Double?
}
