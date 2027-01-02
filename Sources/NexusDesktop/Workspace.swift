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

/// The part of the shared screen that analysis reads, as a fraction of the frame.
enum AnalysisRegion: String, CaseIterable {
    case full = "Full", left = "Left half", right = "Right half", center = "Center"
    var rect: CGRect {
        switch self {
        case .full: return CGRect(x: 0, y: 0, width: 1, height: 1)
        case .left: return CGRect(x: 0, y: 0, width: 0.5, height: 1)
        case .right: return CGRect(x: 0.5, y: 0, width: 0.5, height: 1)
        case .center: return CGRect(x: 0.15, y: 0.15, width: 0.7, height: 0.7)
        }
    }
}

/// The app's view model. It holds page and editing state, and composes the models with
/// real logic: `SavedData` (the encrypted vault), `AnswerSession` (answering),
/// `CodingSession` (the Coding page's isolated test run), `MockInterview` (the Mock
/// studio's practice round) and `ProviderSettings` (inference settings and cloud consent).
/// Their properties are forwarded under the names the views already use, and their change
/// notifications are relayed, so the views observe only this object. Capture starts and stops
/// through an injected `CaptureService`, and only this model starts it, with consent (M3).
@MainActor
final class Workspace: ObservableObject {
    @Published var page: Page = .dashboard
    @Published var question = ""
    @Published var speechLocale = CaptureLanguage.automatic
    @Published var includeSystemAudio = false
    @Published var captureRegion = AnalysisRegion.full {
        didSet {
            capture.setRegion(captureRegion.rect)
            useImage = false
        }
    }
    @Published var message = ""
    @Published var mode: InterviewMode = .technical
    /// The session's consent to capture and to live assistance. Capture starts only while it is
    /// on, from any page or button (M3).
    @Published var authorized = false {
        didSet {
            // Withdrawing consent stops the microphone, system audio and screen capture, and a
            // start still waiting for a prompt or the picker, whatever page is shown (M3). It also
            // discards a spoken question waiting for review (DESK-R1), and stops a Live answer
            // that could still reach the cloud (CRIT-1).
            if !authorized {
                captureService.stopAll()
                spokenReview = nil
                answers.stopLiveAnswerBoundForTheCloud()
            }
            // Only a withdrawal, consent turned from on to off, leaves every turn made from captured
            // content out of later requests for the rest of the session, without deleting it
            // (LIVE-HISTORY-AFTER-WITHDRAWAL). Setting it off again while it is off withdraws nothing.
            if oldValue && !authorized {
                answers.withholdCapturedTurns()
            }
        }
    }
    /// The spoken question being reviewed before anything is sent (DESK-R1), or nil.
    @Published var spokenReview: SpokenQuestionReview?
    /// The screen text the latest Live request attached, for the note in its answer card, or nil
    /// when it attached none (OCR-NOT-FROZEN).
    @Published private(set) var screenTextUsed: ScreenTextUse?
    @Published var useProfile = false
    /// The Live page's switch that includes the job description (job-description context).
    @Published var useJobDescription = false
    @Published var useOCR = false
    @Published var useImage = false
    /// "End session" was chosen and is waiting for confirmation (DESK-10).
    @Published var confirmingEnd = false
    /// "Delete everything" was confirmed and is still deleting (STO-8). While it is, it cannot be
    /// chosen again and no provider can be saved.
    @Published private(set) var deletingEverything = false
    /// The capture controller the views observe: transcript, screen text, status and state.
    let capture: CaptureController
    /// What starts and stops capture: `capture` itself unless a test injects another. Private,
    /// so only this model starts it, after checking consent (M3).
    private let captureService: any CaptureService
    /// The stored screen-analysis rate, handed to `captureService` at once and on every change.
    let captureSettings: CaptureSettings
    let saved: SavedData
    let answers: AnswerSession
    let coding: CodingSession
    let mock = MockInterview()
    let provider: ProviderSettings
    /// "Check connections" (connection health), through the same engine and key store. Runs only
    /// when the user asks.
    let connections: ConnectionHealth
    private let engine: AnswerEngine
    private let confirmExit: @MainActor (SessionExit) -> Bool
    /// Asks before "Delete everything" (STO-8): true only when the user confirms.
    private let confirmDeleteEverything: @MainActor () -> Bool
    /// The end-of-session question is showing (DESK-24).
    private var askingToExit = false
    private var subscriptions: Set<AnyCancellable> = []

    init(
        engine: AnswerEngine = InferenceEngine(),
        vaultService: VaultService = DefaultVaultService(),
        codeRunner: CodeRunner = CodeVerifier(),
        keyStore: APIKeyStore = KeychainAPIKeyStore(),
        modelCheck: any ModelChecking = OllamaModelCheck(),
        captureService: (any CaptureService)? = nil,
        defaults: UserDefaults = .standard,
        confirmExit: @escaping @MainActor (SessionExit) -> Bool = SessionExitAlert.ask,
        confirmDeleteEverything: @escaping @MainActor () -> Bool = DeleteEverythingAlert.ask,
        verifierCheck: @escaping @Sendable () async -> VerifierAvailability.Status = {
            await VerifierAvailability.check()
        }
    ) {
        self.confirmExit = confirmExit
        self.confirmDeleteEverything = confirmDeleteEverything
        let capture = CaptureController()
        self.capture = capture
        let service = captureService ?? capture
        self.captureService = service
        self.captureSettings = CaptureSettings(defaults: defaults) { rate in
            service.screenAnalysisRate = rate
        }
        let relay = MessageRelay()
        let saved = SavedData(service: vaultService, defaults: defaults, report: { relay.send($0) })
        self.saved = saved
        // The key is read through the injected store, so tests never reach the Keychain.
        self.answers = AnswerSession(engine: engine, saved: saved, apiKey: { try keyStore.apiKey(endpoint: $0) },
                                     report: { relay.send($0) })
        self.coding = CodingSession(runner: codeRunner)
        self.provider = ProviderSettings(engine: engine, keys: keyStore, defaults: defaults, report: { relay.send($0) },
                                         modelCheck: modelCheck)
        self.engine = engine
        // The verifier's check is injected so a test never reaches the real VM.
        self.connections = ConnectionHealth(probes: ConnectionProbes(engine: engine, keys: keyStore,
                                                                     verifier: verifierCheck))
        relay.target = self
        saved.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        answers.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        coding.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        mock.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        provider.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        // Whether a Live request carries an image can change the model it uses (M3), and the
        // image can go without a change here, for example when screen capture stops.
        capture.$frozenJPEG
            .map { $0 != nil }
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
    }

    // MARK: Forwarded state

    var history: [SessionEntry] { saved.history }
    var olderHistoryExists: Bool { saved.olderHistoryExists }
    var sessionProfile: String { saved.sessionProfile }
    var vaultKeyMissing: Bool { saved.vaultKeyMissing }
    var eraseIncomplete: Bool { saved.eraseIncomplete }
    var profile: String {
        get { saved.profile }
        set { saved.profile = newValue }
    }
    var confirmingProfileReplacement: Bool {
        get { saved.confirmingProfileReplacement }
        set { saved.confirmingProfileReplacement = newValue }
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
    var language: CodingLanguage {
        get { coding.language }
        set { coding.language = newValue }
    }
    var problem: String {
        get { coding.problem }
        set { coding.problem = newValue }
    }
    var draftCode: String {
        get { coding.draftCode }
        set { coding.draftCode = newValue }
    }
    var caseRows: [CaseRow] {
        get { coding.caseRows }
        set { coding.caseRows = newValue }
    }
    var report: VerificationReport? {
        get { coding.report }
        set { coding.report = newValue }
    }
    var checking: Bool { coding.checking }
    var mockTopic: InterviewMode {
        get { mock.topic }
        set { mock.topic = newValue }
    }
    var mockIndex: Int {
        get { mock.index }
        set { mock.index = newValue }
    }
    var candidate: String {
        get { mock.reply }
        set { mock.reply = newValue }
    }
    var mockReviews: [MockReview] { mock.reviews }
    var mockRubricReviews: [RubricReview] { mock.rubricReviews }
    /// The latest run scores a practice answer against the rubric (M5).
    var runScoresRubric: Bool { answers.runScoresRubric }
    var mockQuestion: String { mock.question }
    var mockReviewPrompt: String { mock.reviewPrompt }
    var config: InferenceConfiguration {
        get { provider.config }
        set {
            provider.config = newValue
            // Narrowing what may be sent stops an answer that could still reach the cloud (CRIT-1).
            answers.stopIfCloudNoLongerAllowed(by: newValue)
        }
    }
    var models: [LocalModel] { provider.models }
    var modelStatus: String { provider.modelStatus }
    var loadingModels: Bool { provider.loadingModels }

    // MARK: Lifecycle

    func bootstrap() async {
        await refreshModels()
        if saved.consentToSave || saved.hasVault {
            await saved.reload()
        }
    }

    func refreshModels() async {
        await provider.refreshModels()
    }

    /// The model the next request from this page would use, as the sidebar and the Dashboard
    /// name it (M3), rather than the inventory's first model. See `ProviderSettings.modelInUse`.
    var modelInUse: ModelInUse {
        provider.modelInUse(for: nextRequest)
    }

    /// What routing would read from the next request: the Coding page's problem, the Mock
    /// studio's review, or, on every other page, the Live page's question with its image switch.
    /// While a spoken question waits for its answer, ⌘↩ answers it, so its question is read instead.
    /// Routing reads only the question, the interview mode and whether an image is attached.
    private var nextRequest: InterviewRequest {
        switch page {
        case .coding:
            return InterviewRequest(question: coding.problem, mode: .algorithms)
        case .mock:
            return InterviewRequest(question: mock.reviewPrompt, mode: .mock)
        default:
            let spoken = returnAnswersSpokenReview ? spokenReview?.sentQuestion ?? "" : ""
            return InterviewRequest(question: spoken.isEmpty ? question : Self.spokenPrompt, mode: mode,
                                    image: useImage ? capture.frozenJPEG : nil, spokenQuestion: spoken)
        }
    }

    // MARK: Saved data

    func reload() async {
        await saved.reload()
    }

    func saveProfile(replacingUnreadable: Bool = false) async {
        await saved.saveProfile(replacingUnreadable: replacingUnreadable)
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
                    : "Saved answers, the profile and the job description deleted from this Mac, and their "
                        + "encryption key destroyed."
            case .keptBecauseKeyFound:
                message = "The encryption key was found, so saved history is readable again. Nothing was deleted."
            }
        } catch {
            message = error.localizedDescription
        }
    }

    /// "Delete everything" (STO-8). Asks first; unless the user confirms, nothing changes.
    ///
    /// After confirmation the session ends and the provider and inference settings return to
    /// their defaults at once, before anything is awaited, so no request can start with the old
    /// provider meanwhile. Then every stored API key is deleted, and saved data is erased as
    /// `erase()` erases it. Each step runs even when another fails, and the status line names any
    /// that failed. Every step can be repeated, so choosing it again finishes the job.
    ///
    /// Like `erase()`, it is available while an answer is generating: ending the session stops
    /// the answer. While a deletion runs, choosing it again asks nothing and does nothing.
    /// Returns the deletion, so a test can wait for it, or nil when nothing was started.
    @discardableResult
    func requestDeleteEverything() -> Task<Void, Never>? {
        guard !deletingEverything else {
            return nil
        }
        guard confirmDeleteEverything() else {
            return nil
        }
        deletingEverything = true
        end()
        provider.resetToDefaults()
        // The stored API keys are about to go, so a connection report is no longer current.
        connections.forget()
        return Task {
            await self.deleteStoredData()
            self.deletingEverything = false
        }
    }

    private func deleteStoredData() async {
        var result = DeleteEverythingResult()
        do {
            try await provider.deleteAllAPIKeys()
        } catch {
            result.apiKeys = error.localizedDescription
        }
        do {
            // The question names saved history whether or not it can be read, so unlike
            // `erase()`, a key that came back after a missing-key warning does not keep it.
            _ = try await saved.erase(keyWasMissing: false)
        } catch {
            result.savedData = error.localizedDescription
        }
        message = result.message
    }

    func saveProvider(key: String, changeKey: Bool) async {
        // A provider saved now would keep its endpoint while its key is deleted (STO-8).
        guard !deletingEverything else {
            message = "Delete everything is still running. Save the provider when it has finished."
            return
        }
        await provider.saveProvider(key: key, changeKey: changeKey)
        // A saved or removed key changes the connection report's cloud line, which its inputs cannot see.
        if changeKey {
            connections.forget()
        }
    }

    // MARK: Answering

    /// The app's own request for a spoken question. The question itself travels as untrusted
    /// evidence in its own field, never in the request (INT-3).
    static let spokenPrompt = "Answer the interview question quoted in spokenQuestion, "
        + "using transcriptEvidence for context."

    /// Freezes the live transcript's lines, and the screen text the page shows, for review. Nothing is sent.
    func reviewSpokenQuestion(anchor: TranscriptLine.ID? = nil) {
        guard authorized else {
            message = "Confirm that live assistance is authorized."
            return
        }
        // The screen text is copied at the freeze, so the card shows when it was read (frozenocr review F3).
        let frozenAt = Date()
        guard let review = SpokenQuestionReview(lines: capture.lines, anchor: anchor, frozenAt: frozenAt,
                                                screen: shownScreenText(copiedAt: frozenAt)) else {
            message = "Nothing has been heard yet."
            return
        }
        spokenReview = review
    }

    func discardSpokenReview() {
        spokenReview = nil
    }

    /// Sends the reviewed question and excerpt with the Live page's switches, as a typed question
    /// would go, including the reviewed image (DESK-R3). The review stays, so a refused or failed
    /// request can be sent again without reviewing again.
    func answerSpokenQuestion() {
        guard let review = spokenReview, review.canSend else {
            return
        }
        guard authorized else {
            message = "Confirm that live assistance is authorized."
            return
        }
        // The review counts as answered only when an answer to what was sent arrives: a request
        // refused or failed before then, or an edit made while the answer ran, leaves it
        // unanswered, and ⌘↩ still answers it.
        let reviewID = review.id
        let sentQuestion = review.sentQuestion
        let excerpt = review.excerpt
        // The screen text frozen with the review, which its card shows, never a newer reading (OCR-NOT-FROZEN).
        let screen = ScreenTextUse(snapshot: review.screen, moment: .reviewed)
        submit(Self.spokenPrompt, as: mode, page: .live, image: capture.frozenJPEG,
               transcript: excerpt, spokenQuestion: sentQuestion, screen: screen) { [weak self] _ in
            guard let self, self.spokenReview?.id == reviewID else {
                return
            }
            self.spokenReview?.markAnswered(sentQuestion: sentQuestion, excerpt: excerpt)
        }
    }

    /// ⌘↩ answers the spoken-question review instead of the typed question while a review is
    /// open and not yet answered (the owner's choice, 2026-12-02).
    var returnAnswersSpokenReview: Bool {
        guard let review = spokenReview else {
            return false
        }
        return review.answeredAt == nil
    }

    /// The OCR text a typed Live question would attach now: the screen text the page shows, if its
    /// switch is on (see `attachableScreenText`). A spoken question attaches `reviewScreenText` instead.
    var attachedScreenText: String {
        attachableScreenText(shownScreenText)?.attached ?? ""
    }

    /// Whether a Live request would attach OCR text now. Blank text is never attached (DESK-20).
    var attachesScreenText: Bool {
        !attachedScreenText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The most earlier turns `Prompt.build` sends: the newest the "Earlier turns" setting allows
    /// (four by default) that it may share.
    private var promptTurnLimit: Int {
        config.historyTurnLimit
    }

    /// How many earlier Live turns a spoken request would carry on its first route: all of the newest
    /// `promptTurnLimit` locally and in Hybrid, only those the cloud may receive in Cloud mode
    /// (DATA-7). A small local window can send fewer.
    var spokenEarlierTurnsSent: Int {
        let turns = answers.sendableTurns(for: .live, turnLimit: promptTurnLimit)
        guard config.mode == .cloud else {
            return min(turns.count, promptTurnLimit)
        }
        return min(turns.filter { $0.isShareable(in: config.cloudContext) }.count, promptTurnLimit)
    }

    /// What the review card points out before a spoken question goes to the cloud: cloud consent
    /// that is off, the sharing switches its attachments need (DATA-6), and earlier turns that
    /// will be left out (DATA-7). A local request has none.
    var spokenSharingWarnings: [String] {
        guard config.mode != .local else {
            return []
        }
        let hybrid = config.mode == .hybrid
        guard config.cloudConsent else {
            return [hybrid
                ? "Hybrid inference will not fall back to the cloud: cloud processing is off for this session."
                : "The cloud will refuse it: cloud processing is off for this session."]
        }
        let lead = hybrid ? "If this falls back to the cloud, it" : "The cloud"
        let context = config.cloudContext
        var sources: [ContextSource] = [.transcript]
        if useImage && capture.frozenJPEG != nil {
            sources.append(.image)
        }
        if reviewScreenText != nil {
            sources.append(.screen)
        }
        if useProfile && !saved.sessionProfile.isEmpty {
            sources.append(.resume)
        }
        if useJobDescription && !attachableJobDescription.isEmpty {
            sources.append(.jobDescription)
        }
        var warnings = sources.filter { !context.contains($0) }.map(Self.needsSwitch(lead))
        // Only the newest `promptTurnLimit` can be sent, so only they can be left out because of a switch.
        let turns = answers.sendableTurns(for: .live, turnLimit: promptTurnLimit).suffix(promptTurnLimit)
        let withheld = turns.filter { !$0.isShareable(in: context) }
        if let note = Self.withheldTurnsNote(Array(withheld), context: context, hybrid: hybrid) {
            warnings.append(note)
        }
        return warnings
    }

    /// Why earlier Live turns will be left out of a cloud request, or nil when none are.
    private static func withheldTurnsNote(_ withheld: [InterviewTurn], context: Set<ContextSource>,
                                          hybrid: Bool) -> String? {
        guard !withheld.isEmpty else {
            return nil
        }
        let subject: String
        let reason: String
        if !context.contains(.history) {
            subject = "earlier Live turns are"
            reason = "\u{201C}Allow earlier turns in cloud requests\u{201D} is off"
        } else {
            let needed = withheld.reduce(into: Set<ContextSource>()) { $0.formUnion($1.sources ?? []) }
            let switches = ContextSource.allCases.filter { needed.contains($0) && !context.contains($0) }.map {
                "\u{201C}Allow " + $0.sharingLabel + " in cloud requests\u{201D}"
            }
            subject = withheld.count == 1 ? "1 earlier Live turn is" : "\(withheld.count) earlier Live turns are"
            reason = (withheld.count == 1 ? "it needs " : "they need ") + switches.joined(separator: " and ")
        }
        let sentence = subject + " left out of cloud requests: " + reason + "."
        if hybrid {
            return "If this falls back to the cloud, " + sentence
        }
        return sentence.prefix(1).uppercased() + sentence.dropFirst()
    }

    private static func needsSwitch(_ lead: String) -> (ContextSource) -> String {
        { source in lead + " needs \u{201C}Allow " + source.sharingLabel + " in cloud requests\u{201D}." }
    }

    /// `screen` is the screen text the page drew when the user asked: the Live page passes the copy it
    /// shows, so a reading that arrives after it is never attached (OCR-NOT-FROZEN). Without one, the
    /// text the page shows now is copied.
    func ask(_ prompt: String, as interviewMode: InterviewMode, page origin: Page, image: Data? = nil,
             screen: ScreenTextSnapshot? = nil) {
        // Dated when the page copied it, not when the user clicked (frozenocr review F1).
        let shown = ScreenTextUse(snapshot: screen ?? shownScreenText, moment: .asked)
        submit(prompt, as: interviewMode, page: origin, image: image, transcript: "", spokenQuestion: "",
               screen: shown)
    }

    private func submit(_ prompt: String, as interviewMode: InterviewMode, page origin: Page,
                        image: Data?, transcript: String, spokenQuestion: String, screen: ScreenTextUse,
                        onAnswer: (@MainActor (String) -> Void)? = nil) {
        guard !answers.busy, !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if interviewMode == .live && !authorized {
            message = "Confirm that live assistance is authorized."
            return
        }
        guard let requestOrigin = origin.requestOrigin else { return }
        // Only the copy of the screen text the user saw is attached, never what the region reads
        // now, and only with consent while its switch is on (OCR-NOT-FROZEN).
        let attachedScreen = attachableScreenText(screen.snapshot) == nil ? nil : screen
        // The Live page's switches attach context to Live requests only (DESK-6).
        var attachments = LiveAttachments(
            screen: attachedScreen?.snapshot.attached ?? "",
            image: useImage ? image : nil,
            profile: useProfile ? saved.sessionProfile : "",
            transcript: transcript,
            spokenQuestion: spokenQuestion
        )
        attachments.jobDescription = useJobDescription ? attachableJobDescription : ""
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
            request.onAnswer = mock.reviewRecorder(run: { [weak self] in self?.answers.lastRecord })
            request.practice = mock.practice
        } else {
            request.onAnswer = onAnswer
        }
        // The guards above are `AnswerSession.ask`'s, so this request starts.
        screenTextUsed = requestOrigin == .live ? attachedScreen : nil
        answers.ask(request)
    }

    /// "Score against the rubric" on the Mock page (M5; provisional, like docs/RUBRIC.md). Scores the
    /// current reply to the current question with the track's rubric. It goes the way every answer
    /// goes, through `AnswerSession` and the engine, so a cloud request needs the session's cloud
    /// consent and is checked against the sharing switches as any other. The request carries no
    /// earlier turn, and the reply becomes a rubric review, never a turn or a saved answer.
    func scoreMockAnswer() {
        guard !answers.busy, !mock.reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        var request = AnswerRequest(
            prompt: RubricPrompt.requestLabel,
            mode: mock.topic,
            origin: .mock,
            page: .mock,
            language: language.displayName,
            attachments: LiveAttachments(),
            configuration: config
        )
        request.scoring = mock.scoringRequest
        request.practice = mock.practice
        request.onAnswer = mock.rubricRecorder(run: { [weak self] in self?.answers.lastRecord })
        answers.ask(request)
    }

    func cancelAnswer() {
        answers.cancel()
    }

    /// Ask before ending the session, because ending discards this session's work: its
    /// answers, transcript, code, test cases, practice reviews and cloud consent (DESK-10).
    func requestEnd() {
        confirmingEnd = true
    }

    /// The user confirmed "End session".
    func confirmEnd() {
        end()
    }

    /// What ending the session now would discard (DESK-24).
    var sessionWork: SessionWork {
        SessionWork(question: question, answer: answers.answer, answering: answers.busy,
                    turns: answers.current.count, problem: coding.problem, code: coding.draftCode,
                    cases: coding.caseRows, checking: coding.checking, hasReport: coding.report != nil,
                    reply: mock.reply, reviews: mock.reviews.count + mock.rubricReviews.count,
                    starStory: mock.star.assembled,
                    transcript: capture.transcript,
                    reviewing: spokenReview != nil)
    }

    var hasSessionWork: Bool {
        sessionWork.exists
    }

    /// Whether closing the studio or quitting may go ahead. With session work, asks first
    /// (DESK-24). It never ends the session itself: that happens only when the window really
    /// closes (DESK-23), so a refused or cancelled exit loses nothing.
    ///
    /// A second exit that arrives while the question is showing is refused, so the user is
    /// never asked twice at once.
    func mayEndSession(_ exit: SessionExit) -> Bool {
        guard hasSessionWork else {
            return true
        }
        guard !askingToExit else {
            return false
        }
        askingToExit = true
        defer {
            askingToExit = false
        }
        return confirmExit(exit)
    }

    /// End the session at once. Used after confirmation, and by erase and "Delete everything",
    /// which have their own confirmation. A pending "End session" question is withdrawn, because
    /// the session it asked about is gone.
    func end() {
        confirmingEnd = false
        answers.reset()
        screenTextUsed = nil
        coding.reset()
        captureService.stopAll()
        capture.clearTranscript()
        question = ""
        speechLocale = .automatic
        includeSystemAudio = false
        captureRegion = .full
        // Withdrawing consent also discards a spoken question waiting for review (DESK-R1).
        authorized = false
        useOCR = false
        useImage = false
        useProfile = false
        useJobDescription = false
        provider.endSession()
        mock.reset()
        message = "Session ended."
        let engine = self.engine
        Task {
            await engine.clearCache()
        }
    }

    // MARK: Capture

    /// The Live page's microphone button: stops a running, requested or paused microphone capture
    /// at once, or else starts one, which `startMicrophone` refuses without consent. Returns the
    /// start, so a test can wait for it.
    @discardableResult
    func toggleMicrophone() -> Task<Void, Never>? {
        if captureService.isMicrophoneActive || captureService.isMicrophonePending
            || captureService.isMicrophonePaused {
            captureService.stopMicrophone()
            return nil
        }
        return Task {
            await self.startMicrophone()
        }
    }

    /// The Live page's screen button: stops a running, requested or paused screen capture at once,
    /// or else starts one, which `chooseScreen` refuses without consent. Returns the start, so a
    /// test can wait for it.
    @discardableResult
    func toggleScreen() -> Task<Void, Never>? {
        if captureService.isScreenActive || captureService.isScreenPending || captureService.isScreenPaused {
            captureService.stopScreen()
            return nil
        }
        return Task {
            await self.chooseScreen()
        }
    }

    /// Starts on-device transcription of the microphone. Without the session's consent nothing
    /// is started (M3).
    ///
    /// The check and the start run in one main-actor turn, and `CaptureController` records the
    /// request before it first suspends, so a withdrawal after the check stops the request.
    func startMicrophone() async {
        guard consentAllowsCapture() else {
            return
        }
        await captureService.startMicrophone(locale: speechLocale)
    }

    /// Shows the macOS picker for a window, application or display, with system audio if its
    /// switch is on. Without the session's consent nothing is started (M3).
    func chooseScreen() async {
        guard consentAllowsCapture() else {
            return
        }
        await captureService.chooseScreen(includeSystemAudio: includeSystemAudio, locale: speechLocale)
    }

    func stopMicrophone() {
        captureService.stopMicrophone()
    }

    func stopScreen() {
        captureService.stopScreen()
    }

    /// The Live page's pause button for the microphone: resumes it while paused, which
    /// `resumeMicrophone` refuses without consent, or else pauses it. Returns the resume, so a test
    /// can wait for it.
    @discardableResult
    func togglePauseMicrophone() -> Task<Void, Never>? {
        guard captureService.isMicrophonePaused else {
            captureService.pauseMicrophone()
            return nil
        }
        return Task {
            await self.resumeMicrophone()
        }
    }

    /// The same for screen analysis.
    @discardableResult
    func togglePauseScreen() -> Task<Void, Never>? {
        guard captureService.isScreenPaused else {
            captureService.pauseScreen()
            return nil
        }
        return Task {
            await self.resumeScreen()
        }
    }

    /// Starts the paused microphone again, in the Live page's speech language. Without the
    /// session's consent nothing is resumed (M3).
    func resumeMicrophone() async {
        guard consentAllowsCapture() else {
            return
        }
        await captureService.resumeMicrophone(locale: speechLocale)
    }

    /// Reads the paused source again, with system audio if its switch is on. Without the session's
    /// consent nothing is resumed (M3).
    func resumeScreen() async {
        guard consentAllowsCapture() else {
            return
        }
        await captureService.resumeScreen(includeSystemAudio: includeSystemAudio, locale: speechLocale)
    }

    /// Whether capture may start now. Says why not on the status line.
    private func consentAllowsCapture() -> Bool {
        guard authorized else {
            message = "Confirm that you have consent to capture this session."
            return false
        }
        return true
    }

    // MARK: Verification

    func verify() {
        coding.verify()
    }

    func cancelCheck() {
        coding.cancelCheck()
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
