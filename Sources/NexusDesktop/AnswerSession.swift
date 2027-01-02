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
    /// The models Ollama lists on `endpoint`: this Mac's loopback address, on the port the user chose.
    func localModels(at endpoint: OllamaEndpoint) async throws -> [LocalModel]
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
    /// Set for a rubric score of a practice answer (M5). The request is then built from it alone,
    /// with no earlier turn, and its reply is given only to `onAnswer`: it is not a turn of the
    /// conversation, an entry of this session's answers, or saved.
    var scoring: RubricScoringRequest?
    /// Set for one new practice question (question bank). The request is then built from it alone, like a
    /// rubric score, and its reply is given only to `onAnswer`, never kept as a turn, an entry or a saved answer.
    var questionBank: QuestionBankRequest?
    /// The generated practice question a Mock review or rubric score is about, or nil for a fixed question.
    var practice: PracticeQuestion?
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
    /// The latest run scores a practice answer against the rubric (M5), so its text is the model's
    /// raw reply, which the Mock page does not show as a response.
    @Published private(set) var runScoresRubric = false
    /// The latest run asks for a new practice question (question bank), so its text is the model's raw reply,
    /// which the Mock page does not show as a response.
    @Published private(set) var runGeneratesQuestion = false

    private let engine: AnswerEngine
    private let saved: SavedData
    private let apiKey: @Sendable (String) throws -> String
    private let report: @MainActor (String) -> Void
    /// Completed turns of this session, tagged with their page, so each page's requests
    /// see only that page's history.
    private var conversation: [ConversationTurn] = []
    /// The turns of `conversation` derived from captured content (`capturedSources`), by id.
    private var capturedTurns: Set<UUID> = []
    /// Captured turns that are never sent as an earlier turn again, because the session's consent was
    /// withdrawn after they were asked (LIVE-HISTORY-AFTER-WITHDRAWAL). They stay in `conversation`, and their
    /// answers in `current`, so nothing the user sees is deleted (the answer shown, the session report, saved
    /// history); only later requests leave them out. Granting consent again does not return them: the consent
    /// they were captured under is gone, and a new grant covers only new capture. Ending the session forgets
    /// them with every other turn.
    private var withheldTurns: Set<UUID> = []
    /// How many times this session's consent has been withdrawn. A run remembers the count it was asked
    /// under, so a captured answer still running when consent is withdrawn is withheld once it completes.
    private var withdrawals = 0
    private var generation: Task<Void, Never>?
    private var serial = UUID()
    /// The settings the running answer started with, while it can still reach a cloud provider
    /// (CRIT-1): a Cloud answer until it completes, and a Hybrid one until it completes or starts
    /// streaming from the local model, after which it cannot fall back. Nil otherwise.
    private var cloudBound: InferenceConfiguration?
    /// How each answer in `current` went, by entry id, for the session report.
    private(set) var records: [UUID: RunRecord] = [:]
    /// How the latest completed run went, answer or rubric score. It is set before `onAnswer` is
    /// called, so the Mock studio's recorders can keep it with a review.
    private(set) var lastRecord: RunRecord?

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
        // The page's own switches decide what context travels with the request (DESK-6). A rubric
        // score is built from its scoring request alone, never from the conversation (M5).
        let request: InterviewRequest
        if let scoring = input.scoring {
            request = RequestBuilder.scoringRequest(scoring, practice: input.practice)
        } else if let bank = input.questionBank {
            request = RequestBuilder.questionRequest(bank)
        } else {
            // Withheld turns never travel, on any route (LIVE-HISTORY-AFTER-WITHDRAWAL).
            let earlier = sendableConversation(for: input.origin, turnLimit: input.configuration.historyTurnLimit)
            request = RequestBuilder.request(
                question: input.prompt,
                mode: input.mode,
                language: input.language,
                origin: input.origin,
                conversation: earlier,
                live: input.attachments,
                practice: input.practice
            )
        }
        let run = UUID()
        serial = run
        let askedAfter = withdrawals
        busy = true
        runKind = input.page
        runScoresRubric = input.scoring != nil
        runGeneratesQuestion = input.questionBank != nil
        let settings = input.configuration
        cloudBound = settings.mode != .local && settings.cloudConsent ? settings : nil
        answer = ""
        route = Self.selectingRoute
        report("")
        requests += 1
        // Saved only if saving was on when asked and is still on when the answer completes.
        let keepRecord = saved.consentToSave
        generation = Task {
            await perform(request, input: input, run: run, keepRecord: keepRecord, askedAfter: askedAfter)
            if serial == run {
                busy = false
                generation = nil
                cloudBound = nil
            }
        }
    }

    /// Runs one request. Returns early only when the run was cancelled or replaced, in
    /// which case `busy` belongs to whoever replaced it. `askedAfter` is the number of consent withdrawals
    /// when it was asked.
    private func perform(_ request: InterviewRequest, input: AnswerRequest, run: UUID, keepRecord: Bool,
                         askedAfter: Int) async {
        let start = ProcessInfo.processInfo.systemUptime
        let progress = RunProgress(sources: request.derivedSources)
        do {
            var settings = input.configuration
            if settings.mode != .local && settings.cloudConsent {
                // Save provider stores the key under the trimmed endpoint, so the key is read with that
                // endpoint, and the request goes to the same one: a key reaches only the endpoint it was
                // saved for (STO-7, DESK-11).
                let endpoint = ProviderSettings.savedEndpoint(settings.cloudEndpoint)
                settings.cloudEndpoint = endpoint
                let apiKey = self.apiKey
                settings.cloudAPIKey = try await Task.detached { try apiKey(endpoint) }.value
            }
            try await engine.answer(request, configuration: settings) { [weak self] event in
                await self?.receive(event, run: run, progress: progress, start: start)
            }
            try Task.checkCancellation()
            // The answer is complete: withdrawing permission no longer stops it, even while it is saved.
            if serial == run {
                cloudBound = nil
            }
        } catch {
            if serial == run && !Task.isCancelled {
                report(error.localizedDescription)
                failures += 1
            }
            return
        }
        guard serial == run else { return }
        if let scoring = input.scoring {
            // A rubric score is the model's reply in the rubric's format, not an answer: it never
            // becomes an earlier turn, a session entry or a saved answer (M5).
            let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1000
            lastRecord = record(of: progress, input: input, elapsedMS: elapsed, entryID: nil)
            input.onAnswer?(answer)
            report(Self.scoringReport(RubricDecoder.decode(answer, for: scoring)))
            return
        }
        if input.questionBank != nil {
            // A generated question is model output, not an answer: like a rubric score, it never becomes an
            // earlier turn, a session entry or a saved answer.
            let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1000
            lastRecord = record(of: progress, input: input, elapsedMS: elapsed, entryID: nil)
            input.onAnswer?(answer)
            report(Self.questionReport(QuestionBank.extract(answer)))
            return
        }

        let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1000
        // A spoken answer is recorded under the question the user reviewed (already redacted),
        // not the app's own request text (DESK-R1).
        let spoken = request.spokenQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        let asked = spoken.isEmpty ? input.prompt : spoken
        let entry = SessionEntry(mode: input.mode.rawValue, question: asked, answer: answer, model: route,
                                 firstTokenMS: progress.first, elapsedMS: elapsed)
        current.append(entry)
        if current.count > 100 {
            let dropped = current.removeFirst()
            records[dropped.id] = nil
        }
        let completed = record(of: progress, input: input, elapsedMS: elapsed, entryID: entry.id)
        records[entry.id] = completed
        lastRecord = completed
        // The turn records what it was derived from, so a cloud request without those
        // sharing permissions leaves it out (DATA-7): what its route sent, not every earlier
        // turn on the page (DATA-9). A spoken question is the reviewed transcript, so its turn is derived from
        // the transcript whatever its route reported. A later cloud request then needs transcript sharing to
        // carry it, and a follow-up that carries it is derived from the transcript too.
        var sources = progress.sources
        if !spoken.isEmpty {
            sources.insert(.transcript)
        }
        let turn = InterviewTurn(question: asked, answer: answer, sources: sources)
        conversation.append(ConversationTurn(id: entry.id, origin: input.origin, turn: turn))
        // A turn is captured when it was derived from capture: a spoken question, attached screen text or a
        // reviewed image, or an earlier captured turn it carried (LIVE-HISTORY-AFTER-WITHDRAWAL).
        if !sources.isDisjoint(with: Self.capturedSources) {
            capturedTurns.insert(entry.id)
            // Asked before consent was withdrawn and completed after: withheld like the turns before it.
            if askedAfter != withdrawals {
                withheldTurns.insert(entry.id)
            }
        }
        if conversation.count > 100 {
            let dropped = conversation.removeFirst()
            capturedTurns.remove(dropped.id)
            withheldTurns.remove(dropped.id)
        }
        input.onAnswer?(answer)

        // The answer itself succeeded, so a storage error is reported on its own and is
        // not counted as a failed request. A saved answer whose retention failed, or whose list could not be
        // refreshed, is reported as saved (SAVE-REFRESH-STATUS).
        var saveProblem: String?
        if keepRecord {
            do {
                saveProblem = try await saved.saveAnswer(entry, stillWanted: { [weak self] in self?.serial == run })
            } catch {
                saveProblem = "Answer shown but not saved. " + error.localizedDescription
            }
        }
        if serial == run {
            report(saveProblem ?? "Generated response")
        }
    }

    /// How a completed run went, as its route reported it, for the session report. A run whose
    /// engine reported no route is recorded as neither local nor cloud.
    private func record(of progress: RunProgress, input: AnswerRequest, elapsedMS: Double,
                        entryID: UUID?) -> RunRecord {
        RunRecord(page: input.page, label: route, isLocal: progress.routed ? progress.local : nil,
                  sources: progress.sources, firstTokenMS: progress.first, elapsedMS: elapsedMS,
                  entryID: entryID)
    }

    /// The status line after a rubric score (M5). It says "Scored" only when at least one criterion
    /// shows a level, so it never contradicts the card. It decodes the reply as the Mock page's
    /// recorder does, against the same scoring request, and adds no number.
    static func scoringReport(_ result: RubricResult) -> String {
        guard case .scored(let rows) = result else {
            return "Not scored: the model's reply was not in the expected format"
        }
        let anyLevel = rows.contains { row in
            if case .scored = row.outcome {
                return true
            }
            return false
        }
        return anyLevel ? "Scored against the rubric" : "Not scored: no criterion could be shown with a level"
    }

    /// The status line after a request for a new practice question. It reads the reply as the Mock page's
    /// recorder does.
    static func questionReport(_ question: String?) -> String {
        question == nil
            ? "No new question: the model's reply had no line of text"
            : "New practice question generated. It is not checked"
    }

    /// What `route` reads from the moment a question is asked until the engine names the model it chose.
    nonisolated static let selectingRoute = "Selecting model"

    /// The line under "Thinking through your request…" on the Response card: the model the answer streams
    /// from, or, while a model is still being chosen, only that (ROUTE-WORDING).
    nonisolated static func streamingLine(route: String) -> String {
        if route.isEmpty || route == selectingRoute {
            return selectingRoute
        }
        return "Streaming tokens from " + route
    }

    private func receive(_ event: InferenceEvent, run: UUID, progress: RunProgress, start: Double) {
        guard run == serial else { return }
        switch event {
        case .route(let chosen):
            route = chosen.label
            progress.routed = true
            progress.local = chosen.isLocal
            progress.sources = chosen.sources
        case .token(let text):
            if progress.first == nil && !text.isEmpty {
                progress.first = (ProcessInfo.processInfo.systemUptime - start) * 1000
            }
            // Once the local model streams, a Hybrid answer can no longer fall back to the cloud.
            // The engine says which route is local; the label is not evidence (CRIT-2).
            if !text.isEmpty && progress.local {
                cloudBound = nil
            }
            answer += text
        }
    }

    func cancel() {
        serial = UUID()
        generation?.cancel()
        generation = nil
        cloudBound = nil
        if busy {
            report("Cancelled. Displayed text may be partial.")
        }
        busy = false
    }

    /// Stops the running answer when it could still reach a cloud provider and `settings` no longer
    /// allow what it started with: Local inference, cloud consent off, another endpoint or provider
    /// kind, or a context source no longer shared (CRIT-1). A changed model does not stop it, and a
    /// completed answer is never stopped.
    func stopIfCloudNoLongerAllowed(by settings: InferenceConfiguration) {
        guard busy, let started = cloudBound else {
            return
        }
        if settings.mode == .local {
            stop(because: "inference was switched to Local")
        } else if !settings.cloudConsent {
            stop(because: "cloud processing was turned off")
        } else if settings.cloudEndpoint != started.cloudEndpoint {
            stop(because: "the cloud endpoint changed")
        } else if settings.cloudProvider != started.cloudProvider {
            // The page withdraws consent when the kind changes, but any other change must stop it too.
            stop(because: "the cloud provider changed")
        } else if !started.cloudContext.isSubset(of: settings.cloudContext) {
            stop(because: "a cloud sharing switch was turned off")
        }
    }

    /// Stops a running Live-page answer that could still reach a cloud provider, because live
    /// assistance is no longer authorized (CRIT-1).
    func stopLiveAnswerBoundForTheCloud() {
        guard busy, runKind == .live, cloudBound != nil else {
            return
        }
        stop(because: "live assistance is no longer authorized")
    }

    private func stop(because reason: String) {
        serial = UUID()
        generation?.cancel()
        generation = nil
        cloudBound = nil
        busy = false
        report("Stopped the answer because " + reason + ". Anything already sent to the cloud provider cannot "
               + "be recalled. The text shown may be partial.")
    }

    /// End the session: cancel any run and forget this session's answers and turns.
    func reset() {
        cancel()
        answer = ""
        route = ""
        runScoresRubric = false
        runGeneratesQuestion = false
        current = []
        conversation = []
        capturedTurns = []
        withheldTurns = []
        records = [:]
        lastRecord = nil
    }

    /// Remove a deleted answer so it is not sent as an earlier turn again.
    func forget(_ id: UUID) {
        current.removeAll { $0.id == id }
        conversation.removeAll { $0.id == id }
        capturedTurns.remove(id)
        withheldTurns.remove(id)
        records[id] = nil
    }

    /// The sources that come from capture: speech, screen text and a reviewed image.
    nonisolated static let capturedSources: Set<ContextSource> = [.transcript, .screen, .image]

    /// The session's consent was withdrawn (LIVE-HISTORY-AFTER-WITHDRAWAL): every turn made from captured
    /// content so far, and a captured answer still running, is left out of every later request, local or
    /// cloud, for the rest of the session, even if consent is granted again. Nothing is deleted: the turns and
    /// their answers stay in the session, and ending the session forgets them as before.
    func withholdCapturedTurns() {
        withheldTurns.formUnion(capturedTurns)
        withdrawals += 1
    }

    /// The earlier turns from `origin` a request may carry: the page's newest `RequestBuilder.historyLimit`
    /// turns, without the withheld ones. `turnLimit` (0 to `historyLimit`) is the most earlier turns the
    /// request's prompt sends (`InferenceConfiguration.historyTurnLimit`); it keeps the newest it is given.
    /// When a withheld turn is among them, they are first cut to the newest `turnLimit`, so that withholding
    /// only ever leaves turns out: an older turn the prompt would not have sent never takes a withheld turn's
    /// place (LIVE-HISTORY-AFTER-WITHDRAWAL). A cloud prompt may send fewer still (DATA-7).
    private func sendableConversation(for origin: RequestOrigin, turnLimit: Int) -> [ConversationTurn] {
        let window = conversation.filter { $0.origin == origin }.suffix(RequestBuilder.historyLimit)
        guard window.contains(where: { withheldTurns.contains($0.id) }) else {
            return Array(window)
        }
        return window.suffix(turnLimit).filter { !withheldTurns.contains($0.id) }
    }

    /// Every earlier turn of this session from `origin`, withheld ones included, before any cloud filtering.
    /// Tests read them.
    func turns(for origin: RequestOrigin) -> [InterviewTurn] {
        conversation.filter { $0.origin == origin }.map(\.turn)
    }

    /// The earlier turns from `origin` that a request whose prompt sends at most `turnLimit` of them would
    /// carry, before any cloud filtering (see `sendableConversation`). The spoken-question review card reads
    /// them.
    func sendableTurns(for origin: RequestOrigin, turnLimit: Int) -> [InterviewTurn] {
        sendableConversation(for: origin, turnLimit: turnLimit).map(\.turn)
    }

    /// How many times this session's consent has been withdrawn. For tests.
    var withdrawalCount: Int {
        withdrawals
    }

    /// How many of this session's turns are withheld. For tests.
    var withheldTurnCount: Int {
        withheldTurns.count
    }
}

/// What one run has reported so far.
@MainActor private final class RunProgress {
    /// Milliseconds from asking to the first non-empty token.
    var first: Double?
    /// Whether the latest route is the local model.
    var local = false
    /// Whether the engine has reported a route.
    var routed = false
    /// The sources of what the latest route sent. Until a route reports them, everything the
    /// request held, which is never less.
    var sources: Set<ContextSource>

    init(sources: Set<ContextSource>) {
        self.sources = sources
    }
}
