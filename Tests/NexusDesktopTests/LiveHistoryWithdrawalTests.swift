// Copyright (c) 2026 Vineet Bhatt
//
// LIVE-HISTORY-AFTER-WITHDRAWAL regression tests: once the session's consent is withdrawn, no earlier
// turn made from captured content (a spoken question's transcript, screen text or a reviewed image) is
// sent as an earlier turn with a later request, local or cloud, for the rest of the session.
//
// Mocked: a fake answer engine that records each request it is given, a temporary vault, an in-memory
// key store and a fake capture service (see TestDoubles.swift). Speech and screen text are set straight
// on the capture controller, so no microphone, recognizer, screen, model or network is involved. These
// tests check the request the app builds, not what a real provider receives. Most use only API that existed
// before the fix; the repeated-withdrawal test reads two counters added for tests, and the classification
// test reads the new `AnswerSession.capturedSources`.
import Foundation
import XCTest
@testable import NexusCapture
@testable import NexusDesktop
@testable import NexusIntelligence

@MainActor
final class LiveHistoryWithdrawalTests: WorkspaceTestCase {
    private let typed = "What is a queue?"
    private let spoken = "What is a heap?"
    private let screenQuestion = "Explain this code."
    private let imageQuestion = "What does this diagram show?"
    private let captured: Set<ContextSource> = [.transcript, .screen, .image]

    private func hear(_ workspace: Workspace, _ text: String) {
        let update = TranscriptUpdate(segment: UUID(), text: text, language: "en-US", final: true)
        workspace.capture.receive(update, source: TranscriptLine.systemAudio)
    }

    /// A typed Live question with nothing attached.
    private func askTyped(_ workspace: Workspace, _ text: String) async {
        workspace.ask(text, as: .technical, page: .live)
        await finish(workspace)
    }

    /// A spoken question, reviewed and answered. Needs consent.
    private func askSpoken(_ workspace: Workspace, _ text: String) async {
        hear(workspace, text)
        workspace.reviewSpokenQuestion()
        workspace.answerSpokenQuestion()
        await finish(workspace)
        workspace.discardSpokenReview()
    }

    /// A typed question with the screen text the page shows attached, then "Attach this OCR text" off again.
    private func askWithScreenText(_ workspace: Workspace) async {
        workspace.capture.isScreenActive = true
        workspace.capture.screenText = "def two_sum(numbers, target):"
        workspace.useOCR = true
        await askTyped(workspace, screenQuestion)
        workspace.useOCR = false
    }

    /// A typed question with a reviewed image attached, then "Attach reviewed image" off again.
    private func askWithImage(_ workspace: Workspace) async {
        workspace.useImage = true
        workspace.ask(imageQuestion, as: .technical, page: .live, image: Data([0xFF, 0xD8, 0xFF, 0xD9]))
        await finish(workspace)
        workspace.useImage = false
    }

    private func lastRequest(_ engine: FakeEngine) async throws -> InterviewRequest {
        let requests = await engine.requests
        return try XCTUnwrap(requests.last)
    }

    /// One typed turn, one turn made from `source` by `capture`, consent withdrawn, then a typed follow-up:
    /// the follow-up carries the typed turn only, and every turn stays in the session.
    private func assertWithheldAfterWithdrawal(
        _ source: ContextSource,
        question: String,
        capture: (Workspace) async -> Void,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        await askTyped(workspace, typed)
        await capture(workspace)
        let made = try XCTUnwrap(workspace.answers.turns(for: .live).last, file: file, line: line)
        XCTAssertEqual(made.question, question, file: file, line: line)
        XCTAssertTrue(made.sources?.contains(source) ?? false, "Control: the turn came from \(source)",
                      file: file, line: line)

        workspace.authorized = false
        await askTyped(workspace, "Shorter, please.")

        let followUp = try await lastRequest(engine)
        XCTAssertEqual(followUp.history.map(\.question), [typed],
                       "A turn made from \(source) is not sent after consent is withdrawn", file: file, line: line)
        XCTAssertTrue(followUp.derivedSources.isDisjoint(with: captured), file: file, line: line)
        // Nothing the user sees is deleted: the answers stay on the page and the turns stay in the session.
        XCTAssertEqual(workspace.answers.current.map(\.question), [typed, question, "Shorter, please."],
                       file: file, line: line)
        XCTAssertEqual(workspace.answers.turns(for: .live).count, 3, file: file, line: line)
    }

    func testASpokenTurnIsNotSentAfterConsentIsWithdrawn() async throws {
        try await assertWithheldAfterWithdrawal(.transcript, question: spoken) { workspace in
            await self.askSpoken(workspace, self.spoken)
        }
    }

    func testAScreenTextTurnIsNotSentAfterConsentIsWithdrawn() async throws {
        try await assertWithheldAfterWithdrawal(.screen, question: screenQuestion) { workspace in
            await self.askWithScreenText(workspace)
        }
    }

    func testAnImageTurnIsNotSentAfterConsentIsWithdrawn() async throws {
        try await assertWithheldAfterWithdrawal(.image, question: imageQuestion) { workspace in
            await self.askWithImage(workspace)
        }
    }

    func testASpokenTurnAndAFollowUpThatCarriedItAreWithheldEvenWhenItsRouteReportsNoSource() async throws {
        // Its question is the reviewed transcript, whatever the route says it sent, so its turn is derived from
        // the transcript, and so is a follow-up that carries it.
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        await askTyped(workspace, typed)
        await engine.set(routeSources: [])
        await askSpoken(workspace, spoken)
        await engine.set(routeSources: nil)
        let spokenEntry = try XCTUnwrap(workspace.answers.current.last)
        XCTAssertEqual(workspace.answers.records[spokenEntry.id]?.sources, [],
                       "Control: the route reported no source, and the session report says so")
        let spokenTurn = try XCTUnwrap(workspace.answers.turns(for: .live).last)
        XCTAssertEqual(spokenTurn.sources, [.transcript])
        XCTAssertFalse(spokenTurn.isShareable(in: [.history]),
                       "A cloud request needs transcript sharing to carry it as an earlier turn (DATA-7)")

        await askTyped(workspace, "And its time complexity?")
        let carried = try await lastRequest(engine)
        XCTAssertEqual(carried.history.map(\.question), [typed, spoken], "Control: consent on, both are sent")
        XCTAssertEqual(workspace.answers.turns(for: .live).last?.sources, [.transcript],
                       "The follow-up that carried the spoken turn is derived from the transcript too")

        workspace.authorized = false
        await askTyped(workspace, "Shorter, please.")
        let followUp = try await lastRequest(engine)
        XCTAssertEqual(followUp.history.map(\.question), [typed],
                       "Neither the spoken turn nor the follow-up that carried it is sent after the withdrawal")
    }

    func testTypedTurnsStillTravelAndATurnThatCarriedCapturedContentIsWithheld() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        await askTyped(workspace, typed)
        await askSpoken(workspace, spoken)
        // A typed follow-up that carried the spoken turn may repeat it, so it counts as made from it.
        await askTyped(workspace, "And its time complexity?")
        let carried = try await lastRequest(engine)
        XCTAssertEqual(carried.history.map(\.question), [typed, spoken], "Control: consent on, both are sent")
        XCTAssertEqual(workspace.answers.turns(for: .live).last?.sources, [.transcript])

        workspace.authorized = false
        await askTyped(workspace, "What is a stack?")
        let first = try await lastRequest(engine)
        XCTAssertEqual(first.history.map(\.question), [typed])
        await askTyped(workspace, "Shorter, please.")
        let second = try await lastRequest(engine)
        XCTAssertEqual(second.history.map(\.question), [typed, "What is a stack?"],
                       "Typed turns, before and after the withdrawal, are still sent")
    }

    func testGrantingConsentAgainDoesNotSendTheWithheldTurns() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        await askTyped(workspace, typed)
        await askSpoken(workspace, spoken)
        workspace.authorized = false
        workspace.authorized = true

        await askTyped(workspace, "What is a stack?")
        let regranted = try await lastRequest(engine)
        XCTAssertEqual(regranted.history.map(\.question), [typed],
                       "Consent granted again does not bring back a turn withheld in this session")
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, 2,
                       "The review card counts only the turns that would be sent")

        // A turn made under the new consent is sent, until consent is withdrawn again.
        await askSpoken(workspace, "What is a trie?")
        await askTyped(workspace, "Shorter, please.")
        let afterNewCapture = try await lastRequest(engine)
        XCTAssertEqual(afterNewCapture.history.map(\.question), [typed, "What is a stack?", "What is a trie?"])

        // Withdrawn again: the trie turn and the follow-up that carried it are withheld too. The first typed
        // turn stays out: it is older than the newest four turns the prompt sends, with the withheld turns
        // still counted among them, so withholding does not bring it back.
        workspace.authorized = false
        await askTyped(workspace, "What is a graph?")
        let withdrawnAgain = try await lastRequest(engine)
        XCTAssertEqual(withdrawnAgain.history.map(\.question), ["What is a stack?"])
    }

    func testTheReviewCardNamesNoWithheldTurnAsLeftOutOfCloudRequests() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        var settings = workspace.config
        settings.mode = .cloud
        settings.cloudEndpoint = "https://api.example.com/v1/chat/completions"
        settings.cloudModel = "model"
        settings.cloudConsent = true
        settings.cloudContext = [.history, .transcript]
        workspace.config = settings
        workspace.authorized = true
        await askTyped(workspace, typed)
        await askSpoken(workspace, spoken)
        settings.cloudContext = [.history]
        workspace.config = settings
        let note = "1 earlier Live turn is left out of cloud requests"
        XCTAssertTrue(workspace.spokenSharingWarnings.contains { $0.contains(note) },
                      "Control: with consent on, the card names the spoken turn the cloud scope leaves out")

        workspace.authorized = false
        workspace.authorized = true
        XCTAssertFalse(workspace.spokenSharingWarnings.contains { $0.contains("earlier Live turn") },
                       "A withheld turn is never sent, so the card does not count it")
    }

    func testANewSessionStartsWithoutTheExclusion() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        await askTyped(workspace, typed)
        await askSpoken(workspace, spoken)
        workspace.authorized = false
        workspace.end()
        XCTAssertTrue(workspace.answers.turns(for: .live).isEmpty, "Ending the session forgets its turns")

        workspace.authorized = true
        await askSpoken(workspace, "What is a trie?")
        await askTyped(workspace, "Shorter, please.")
        let followUp = try await lastRequest(engine)
        XCTAssertEqual(followUp.history.map(\.question), ["What is a trie?"],
                       "In a new session, a turn made from captured content is sent while consent is on")
    }

    func testACapturedAnswerStillRunningWhenConsentIsWithdrawnIsWithheldToo() async throws {
        let engine = HoldingRecorder(held: [1])
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        await askTyped(workspace, typed)
        hear(workspace, spoken)
        workspace.reviewSpokenQuestion()
        workspace.answerSpokenQuestion()
        let run = workspace.answers.runInProgress
        try await waitUntil { await engine.isHolding(1) }

        // A local answer is not stopped by the withdrawal (only one that could reach the cloud is, CRIT-1).
        workspace.authorized = false
        XCTAssertTrue(workspace.busy, "Control: the local answer still runs")
        await engine.release(1)
        await run?.value
        XCTAssertEqual(workspace.answers.current.map(\.question), [typed, spoken], "Control: it completed")

        await askTyped(workspace, "Shorter, please.")
        let requests = await engine.requests
        let followUp = try XCTUnwrap(requests.last)
        XCTAssertEqual(followUp.history.map(\.question), [typed],
                       "An answer asked before the withdrawal and completed after it is withheld too")
    }

    func testWithdrawalDoesNotBringBackAnOlderTurnFromOutsideTheWindow() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        await askTyped(workspace, "Old typed question")
        for index in 0..<6 {
            await askSpoken(workspace, "Spoken question \(index)?")
        }
        await askTyped(workspace, "Before the withdrawal")
        let before = try await lastRequest(engine)
        XCTAssertEqual(before.history.map(\.question), (0..<6).map { "Spoken question \($0)?" },
                       "Control: the typed turn is older than the newest six, so it is not sent")

        workspace.authorized = false
        await askTyped(workspace, "After the withdrawal")
        let after = try await lastRequest(engine)
        XCTAssertEqual(after.history.map(\.question), [],
                       "Withholding the captured turns only leaves turns out; the older typed turn stays out")
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, 1, "The review card counts the one typed turn since")
    }

    /// Two typed turns, four spoken turns, consent withdrawn, then a typed follow-up, with the "Earlier turns"
    /// setting at `historyTurns`: the follow-up carries `expected`.
    private func assertHistoryAfterWithdrawal(
        historyTurns: Int,
        expected: [String],
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        var settings = workspace.config
        settings.historyTurns = historyTurns
        workspace.config = settings
        workspace.authorized = true
        await askTyped(workspace, "First typed")
        await askTyped(workspace, "Second typed")
        for index in 0..<4 {
            await askSpoken(workspace, "Spoken question \(index)?")
        }
        workspace.authorized = false
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, expected.count,
                       "The review card counts the turns a request would carry", file: file, line: line)
        await askTyped(workspace, "Shorter, please.")
        let followUp = try await lastRequest(engine)
        XCTAssertEqual(followUp.history.map(\.question), expected, file: file, line: line)
        let sent = try Prompt.build(followUp, cloudScope: nil, historyTurns: historyTurns)
        XCTAssertFalse(sent.messages.contains { $0.content.contains("Spoken question") }, file: file, line: line)
    }

    func testWithdrawalDoesNotBringBackATurnThePromptWouldNotHaveSent() async throws {
        // The prompt sends the newest four earlier turns by default: the four spoken turns. Once they are
        // withheld, the two typed turns before them must not take their place, or a follow-up would be
        // answered about a question the user asked long before.
        try await assertHistoryAfterWithdrawal(historyTurns: 4, expected: [])
        // With a larger setting the prompt sent the typed turns before the withdrawal too, so they stay.
        try await assertHistoryAfterWithdrawal(historyTurns: 5, expected: ["Second typed"])
        try await assertHistoryAfterWithdrawal(historyTurns: 6, expected: ["First typed", "Second typed"])
    }

    func testSettingConsentOffAgainWithdrawsNothingMore() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        await askSpoken(workspace, spoken)
        workspace.authorized = false
        XCTAssertEqual(workspace.answers.withdrawalCount, 1)
        XCTAssertEqual(workspace.answers.withheldTurnCount, 1)

        // A turn made from a reviewed image while consent is off. The image is passed in as the Live page
        // passes a frozen frame; in the app a withdrawal discards that frame, so this turn only makes a second
        // withholding visible.
        await askWithImage(workspace)
        XCTAssertEqual(workspace.answers.withheldTurnCount, 1, "Control: made after the withdrawal")

        workspace.authorized = false
        XCTAssertEqual(workspace.answers.withdrawalCount, 1, "Off while already off is not a withdrawal")
        XCTAssertEqual(workspace.answers.withheldTurnCount, 1)
        await askTyped(workspace, "Shorter, please.")
        let followUp = try await lastRequest(engine)
        XCTAssertEqual(followUp.history.map(\.question), [imageQuestion])
    }

    func testEveryContextSourceIsEitherCapturedOrListedAsNotCaptured() {
        // Sources the user typed or saved, and earlier turns, which are withheld by their own sources. A new
        // source must be added here or to `AnswerSession.capturedSources`, so a capture-derived one cannot be
        // left out of the withdrawal by accident.
        let notCaptured: Set<ContextSource> = [.history, .resume, .jobDescription]
        XCTAssertTrue(AnswerSession.capturedSources.isDisjoint(with: notCaptured))
        XCTAssertEqual(AnswerSession.capturedSources.union(notCaptured), Set(ContextSource.allCases),
                       "Every context source is classified as captured or not")
    }

    func testCloudScopingIsUnchanged() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        var settings = workspace.config
        settings.mode = .cloud
        settings.cloudEndpoint = "https://api.example.com/v1/chat/completions"
        settings.cloudModel = "model"
        settings.cloudConsent = true
        settings.cloudContext = [.history, .transcript]
        workspace.config = settings
        workspace.authorized = true
        await askTyped(workspace, typed)
        await askSpoken(workspace, spoken)
        let spokenTurn = try XCTUnwrap(workspace.answers.turns(for: .live).last)
        XCTAssertTrue(spokenTurn.isShareable(in: settings.cloudContext),
                      "Control: the cloud scope alone would let the spoken turn through")

        workspace.authorized = false
        await askTyped(workspace, "Shorter, please.")
        let followUp = try await lastRequest(engine)
        XCTAssertEqual(followUp.history.map(\.question), [typed])
        XCTAssertEqual(followUp.history.map(\.sources), [[]])
        // Withdrawing live consent changes no cloud setting: the request still goes with them.
        let configurations = await engine.configurations
        let used = try XCTUnwrap(configurations.last)
        XCTAssertEqual(used.mode, .cloud)
        XCTAssertTrue(used.cloudConsent)
        XCTAssertEqual(used.cloudContext, [.history, .transcript])
        // The engine's cloud filter still applies to what is sent: with earlier turns shared the typed turn
        // goes, and without that switch it is left out (DATA-7, DATA-8).
        let shared = try Prompt.build(followUp, cloudScope: used.cloudContext)
        XCTAssertEqual(shared.withheldTurns, 0)
        XCTAssertTrue(shared.messages.contains { $0.content.contains(typed) })
        let narrowed = try Prompt.build(followUp, cloudScope: [.transcript])
        XCTAssertEqual(narrowed.withheldTurns, 1)
        XCTAssertFalse(narrowed.messages.contains { $0.content.contains(typed) })
    }
}

/// An engine that records every request and holds the calls in `held`, numbered from 0, until the test
/// releases them. Each answer reports a local route with everything the request held. Mocked: nothing
/// reaches a model.
private actor HoldingRecorder: AnswerEngine {
    private(set) var requests: [InterviewRequest] = []
    private let held: Set<Int>
    private var calls = 0
    private var released: Set<Int> = []
    private var waiting: [Int: CheckedContinuation<Void, Never>] = [:]

    init(held: Set<Int>) {
        self.held = held
    }

    func isHolding(_ call: Int) -> Bool {
        waiting[call] != nil
    }

    func release(_ call: Int) {
        released.insert(call)
        waiting.removeValue(forKey: call)?.resume()
    }

    func answer(_ request: InterviewRequest, configuration: InferenceConfiguration,
                onEvent: @escaping InferenceEngine.EventHandler) async throws {
        let call = calls
        calls += 1
        requests.append(request)
        await onEvent(.route(InferenceRoute(label: "Ollama · model", isLocal: true, sources: request.derivedSources)))
        if held.contains(call) && !released.contains(call) {
            // Let go after 5 s rather than hang if the test never releases it.
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                await self?.release(call)
            }
            await withCheckedContinuation { waiting[call] = $0 }
        }
        await onEvent(.token("answer"))
    }

    func clearCache() async {}

    func localModels() async throws -> [LocalModel] {
        []
    }
}

/// A withheld turn inside the 6-turn page window but older than the prompt's newest 4 turns must stay out
/// of the request, or the cloud prompt's reach-back (DATA-7) would send it. Found by the Fable review of the
/// app7 fix pass (its probe G1); no other test pinned this property. Mocked: fake engine, as above.
@MainActor
final class LiveHistoryWindowGuardTests: WorkspaceTestCase {
    private func hear(_ workspace: Workspace, _ text: String) {
        let update = TranscriptUpdate(segment: UUID(), text: text, language: "en-US", final: true)
        workspace.capture.receive(update, source: TranscriptLine.systemAudio)
    }

    private func askTyped(_ workspace: Workspace, _ text: String) async {
        workspace.ask(text, as: .technical, page: .live)
        await finish(workspace)
    }

    func testAWithheldTurnOutsideThePromptWindowStaysOutOfTheCloudReachBack() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        hear(workspace, "Secret spoken?")
        workspace.reviewSpokenQuestion()
        workspace.answerSpokenQuestion()
        await finish(workspace)
        workspace.discardSpokenReview()
        workspace.authorized = false
        await askTyped(workspace, "T1?")
        await askTyped(workspace, "T2?")
        await askTyped(workspace, "T3?")
        workspace.jobDescription = "A posting for a backend role."
        workspace.useJobDescription = true
        await askTyped(workspace, "T4 with job?")
        workspace.useJobDescription = false
        await askTyped(workspace, "T5?")
        await askTyped(workspace, "Probe")
        let requests = await engine.requests
        let probe = try XCTUnwrap(requests.last)
        XCTAssertFalse(probe.history.map(\.question).contains("Secret spoken?"), "The request")
        let built = try Prompt.build(probe, cloudScope: [.history, .transcript], historyTurns: 4)
        let text = built.messages.map(\.content).joined(separator: "\n")
        XCTAssertFalse(text.contains("Secret spoken?"), "The cloud prompt's reach-back")
    }
}
