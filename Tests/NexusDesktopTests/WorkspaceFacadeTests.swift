// Copyright (c) 2026 Vineet Bhatt
//
// Tests for the `Workspace` facade: that changes in `SavedData` and `AnswerSession` reach
// the views, and that status messages, erase outcomes and mock reviews behave as they did
// before the split. Mocked: see TestDoubles.swift.
import Combine
import Foundation
import NexusIntelligence
import NexusStorage
import XCTest
@testable import NexusDesktop

@MainActor
final class WorkspaceFacadeTests: WorkspaceTestCase {
    // MARK: Change notifications

    // Views observe only `Workspace`, so every change in `SavedData` and `AnswerSession` must
    // reach `Workspace.objectWillChange`, synchronously and before the change.
    func testChangesInTheChildModelsReachTheViewsBeforeTheyHappen() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        var settings: [String] = []
        var busy: [Bool] = []
        var answers: [String] = []
        let subscription = workspace.objectWillChange.sink { [unowned workspace] _ in
            settings.append("\(workspace.consentToSave)|\(workspace.profile)|\(workspace.retention)")
            busy.append(workspace.busy)
            answers.append(workspace.answer)
        }
        defer { subscription.cancel() }

        // SavedData, including the values bound to controls.
        workspace.consentToSave = true
        XCTAssertEqual(settings.last, "false||7")
        workspace.profile = "P"
        XCTAssertEqual(settings.last, "true||7")
        workspace.retention = 30
        XCTAssertEqual(settings.last, "true|P|7")
        XCTAssertTrue(defaults.bool(forKey: SavedData.Keys.saveHistory))
        XCTAssertEqual(defaults.integer(forKey: SavedData.Keys.retention), 30)

        // Each child's notification arrives exactly once.
        let beforeSends = settings.count
        workspace.saved.objectWillChange.send()
        workspace.answers.objectWillChange.send()
        XCTAssertEqual(settings.count, beforeSends + 2)

        // AnswerSession: the first notification of a run comes while busy is still false.
        let beforeAsk = busy.count
        workspace.ask("What is a queue?", as: .technical, page: .coding)
        XCTAssertEqual(busy.dropFirst(beforeAsk).first, false, "The views were told only after busy changed")

        // A streamed token is announced while the answer still has its old text.
        try await waitUntil { await engine.isHolding() }
        XCTAssertEqual(workspace.answer, "partial")
        let beforeToken = answers.count
        await engine.release()
        await finish(workspace)
        XCTAssertEqual(answers.dropFirst(beforeToken).first, "partial",
                       "The views were told only after the streamed text changed")
        XCTAssertEqual(workspace.answer, "partial rest")
        XCTAssertEqual(workspace.history.count, 1)
    }

    // MARK: Status messages

    func testLiveQuestionNeedsAuthorizationAndAskingClearsTheStatusLine() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.message = "Earlier message"
        workspace.ask("What is a queue?", as: .live, page: .live)
        XCTAssertEqual(workspace.message, "Confirm that live assistance is authorized.")
        XCTAssertFalse(workspace.busy)
        XCTAssertEqual(workspace.requests, 0)

        workspace.authorized = true
        workspace.ask("What is a queue?", as: .live, page: .live)
        XCTAssertEqual(workspace.message, "")
        XCTAssertTrue(workspace.busy)
        XCTAssertEqual(workspace.runKind, .live)
        await finish(workspace)
        XCTAssertEqual(workspace.message, "Generated response")
        let sent = await engine.requests.count
        XCTAssertEqual(sent, 1)
    }

    func testEndingTheSessionStopsTheRunAndKeepsItsMessage() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        workspace.ask("What is a queue?", as: .live, page: .live)
        try await waitUntil { await engine.isHolding() }
        XCTAssertEqual(workspace.answer, "partial")
        let run = workspace.answers.runInProgress

        workspace.end()
        XCTAssertEqual(workspace.message, "Session ended.")
        XCTAssertFalse(workspace.busy)
        XCTAssertFalse(workspace.authorized)
        XCTAssertEqual(workspace.answer, "")

        // The engine finishes after the session ended; nothing of that run is shown.
        await engine.release()
        await run?.value
        XCTAssertEqual(workspace.message, "Session ended.")
        XCTAssertEqual(workspace.answer, "")
        XCTAssertEqual(workspace.failures, 0)
        XCTAssertTrue(workspace.current.isEmpty)
    }

    // Cloud consent is per session, and a new session starts without earlier turns.
    func testEndingTheSessionWithdrawsConsentAndForgetsTurns() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("First question", as: .technical, page: .coding)
        await finish(workspace)
        workspace.config.mode = .cloud
        workspace.config.cloudConsent = true
        workspace.config.cloudContext = Set(ContextSource.allCases)
        workspace.useProfile = true
        workspace.useOCR = true
        workspace.useImage = true

        workspace.end()
        XCTAssertEqual(workspace.config.mode, .local)
        XCTAssertFalse(workspace.config.cloudConsent)
        XCTAssertTrue(workspace.config.cloudContext.isEmpty)
        XCTAssertFalse(workspace.useProfile)
        XCTAssertFalse(workspace.useOCR)
        XCTAssertFalse(workspace.useImage)

        workspace.ask("Second question", as: .technical, page: .coding)
        await finish(workspace)
        let requests = await engine.requests
        let last = try XCTUnwrap(requests.last)
        XCTAssertTrue(last.history.isEmpty, "The ended session's turns were sent: \(last.history)")
    }

    func testCancelledRunFinishingLateDoesNotEndTheNewRun() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("First", as: .technical, page: .coding)
        try await waitUntil { await engine.isHolding(0) }
        let first = workspace.answers.runInProgress
        workspace.cancelAnswer()
        workspace.ask("Second", as: .technical, page: .coding)
        try await waitUntil { await engine.isHolding(1) }
        let second = workspace.answers.runInProgress
        XCTAssertNotNil(second)

        // The cancelled run's engine call returns while the new run is still going.
        await engine.release(0)
        await first?.value
        XCTAssertTrue(workspace.busy, "The cancelled run cleared busy for the new run")
        XCTAssertEqual(workspace.answers.runInProgress, second, "The new run can no longer be cancelled")
        XCTAssertEqual(workspace.answer, "partial")

        await engine.release(1)
        await second?.value
        XCTAssertFalse(workspace.busy)
        XCTAssertEqual(workspace.answer, "partial rest")
        XCTAssertEqual(workspace.current.map(\.question), ["Second"])
    }

    func testCancellingKeepsThePartialAnswerAndSaysSo() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.message = "Not busy"
        workspace.cancelAnswer()
        XCTAssertEqual(workspace.message, "Not busy", "Cancelling with nothing running changed the message")

        workspace.ask("What is a queue?", as: .technical, page: .coding)
        try await waitUntil { await engine.isHolding() }
        let run = workspace.answers.runInProgress
        workspace.cancelAnswer()
        XCTAssertEqual(workspace.message, "Cancelled. Displayed text may be partial.")
        XCTAssertFalse(workspace.busy)

        await engine.release()
        await run?.value
        XCTAssertEqual(workspace.answer, "partial")
        XCTAssertEqual(workspace.message, "Cancelled. Displayed text may be partial.")
        XCTAssertEqual(workspace.failures, 0)
        XCTAssertTrue(workspace.current.isEmpty)
    }

    // MARK: Confirming "End session" (DESK-10)

    /// A session with work in every part that "End session" clears.
    private func busySession() async -> Workspace {
        let workspace = makeWorkspace()
        workspace.ask("What is a queue?", as: .technical, page: .coding)
        await finish(workspace)
        workspace.question = "Live question"
        workspace.authorized = true
        workspace.useProfile = true
        workspace.draftCode = "print(1)"
        workspace.caseRows = [CaseRow(input: "1", expected: "1")]
        workspace.candidate = "My reply"
        workspace.config.mode = .cloud
        workspace.config.cloudConsent = true
        workspace.message = "Generated response"
        return workspace
    }

    func testEndSessionAsksFirstAndClearsNothingUntilConfirmed() async throws {
        let workspace = await busySession()
        workspace.requestEnd()
        XCTAssertTrue(workspace.confirmingEnd)
        XCTAssertEqual(workspace.answer, "fake answer", "The answer was cleared before confirming")
        XCTAssertEqual(workspace.current.count, 1)
        XCTAssertEqual(workspace.question, "Live question")
        XCTAssertTrue(workspace.authorized)
        XCTAssertEqual(workspace.draftCode, "print(1)")
        XCTAssertEqual(workspace.candidate, "My reply")
        XCTAssertTrue(workspace.config.cloudConsent)
        XCTAssertEqual(workspace.message, "Generated response")

        workspace.confirmEnd()
        XCTAssertFalse(workspace.confirmingEnd)
        XCTAssertEqual(workspace.answer, "")
        XCTAssertTrue(workspace.current.isEmpty)
        XCTAssertEqual(workspace.question, "")
        XCTAssertFalse(workspace.authorized)
        XCTAssertFalse(workspace.useProfile)
        XCTAssertEqual(workspace.draftCode, "")
        XCTAssertEqual(workspace.candidate, "")
        XCTAssertFalse(workspace.config.cloudConsent)
        XCTAssertEqual(workspace.config.mode, .local)
        XCTAssertEqual(workspace.message, "Session ended.")
    }

    func testCancellingEndSessionKeepsEverything() async throws {
        let workspace = await busySession()
        workspace.requestEnd()
        // What the alert's Cancel button does through its binding.
        workspace.confirmingEnd = false

        XCTAssertEqual(workspace.answer, "fake answer")
        XCTAssertEqual(workspace.current.count, 1)
        XCTAssertEqual(workspace.draftCode, "print(1)")
        XCTAssertEqual(workspace.caseRows.first?.input, "1")
        XCTAssertEqual(workspace.candidate, "My reply")
        XCTAssertTrue(workspace.authorized)
        XCTAssertTrue(workspace.config.cloudConsent)
        XCTAssertEqual(workspace.config.mode, .cloud)
        XCTAssertEqual(workspace.message, "Generated response")

        // Asking again after a cancel still asks.
        workspace.requestEnd()
        XCTAssertTrue(workspace.confirmingEnd)
        XCTAssertEqual(workspace.draftCode, "print(1)")
    }

    // Erasing from Settings ends the session itself, so a pending "End session" question
    // must not stay up and later overwrite the erase's result.
    func testEraseWithdrawsAPendingEndQuestion() async throws {
        let workspace = makeWorkspace()
        workspace.requestEnd()
        XCTAssertTrue(workspace.confirmingEnd)
        await workspace.erase()
        XCTAssertFalse(workspace.confirmingEnd, "The End dialog outlived the session it asked about")
        XCTAssertEqual(workspace.message,
                       "Saved answers, the profile and the job description deleted from this Mac, and their "
                       + "encryption key destroyed.")
    }

    func testEndingKeepsSavedHistoryAndTheProfile() async throws {
        let workspace = makeWorkspace()
        workspace.consentToSave = true
        workspace.profile = "Saved profile"
        await workspace.saveProfile()
        workspace.ask("What is a queue?", as: .technical, page: .coding)
        await finish(workspace)
        XCTAssertEqual(workspace.history.count, 1)

        workspace.requestEnd()
        workspace.confirmEnd()
        XCTAssertEqual(workspace.history.count, 1, "The dialog promises that saved history is kept")
        XCTAssertEqual(workspace.profile, "Saved profile", "The dialog promises that the profile is kept")
        XCTAssertEqual(workspace.sessionProfile, "Saved profile")
    }

    // MARK: Erase outcomes

    func testEraseReportsWhenTheKeyCameBackAndWhenItDeletes() async throws {
        let vault = try Vault.open(at: service.url, keys: service.keys)
        try await vault.save(entry("q"))
        let key = service.keys.stored
        service.keys.stored = nil
        let workspace = makeWorkspace()
        await workspace.reload()
        XCTAssertTrue(workspace.vaultKeyMissing)

        service.keys.stored = key
        await workspace.erase()
        XCTAssertEqual(workspace.message,
                       "The encryption key was found, so saved history is readable again. Nothing was deleted.")
        XCTAssertEqual(workspace.history.count, 1)

        await workspace.erase()
        XCTAssertEqual(workspace.message,
                       "Saved answers, the profile and the job description deleted from this Mac, and their "
                       + "encryption key destroyed.")
        XCTAssertTrue(workspace.history.isEmpty)
        XCTAssertFalse(defaults.bool(forKey: SavedData.Keys.hasVault))
    }

    func testEraseOfUnreadableHistoryReportsIt() async throws {
        try await seedVaultAndLoseTheKey()
        let workspace = makeWorkspace()
        await workspace.reload()
        XCTAssertTrue(workspace.vaultKeyMissing)
        await workspace.erase()
        XCTAssertEqual(workspace.message, "Unreadable saved data deleted.")
        XCTAssertFalse(workspace.vaultKeyMissing)
    }

    func testIncompleteEraseReportsWhyAndClearsTheScreen() async throws {
        let workspace = makeWorkspace()
        workspace.profile = "Profile on screen"
        await workspace.saveProfile()
        XCTAssertEqual(workspace.sessionProfile, "Profile on screen")

        let failure = StorageError.eraseIncomplete("Operation not permitted")
        service.eraseFailure = failure
        await workspace.erase()
        XCTAssertEqual(workspace.message, failure.localizedDescription)
        XCTAssertEqual(workspace.profile, "")
        XCTAssertEqual(workspace.sessionProfile, "")
        XCTAssertTrue(workspace.eraseIncomplete)
        XCTAssertTrue(workspace.vaultKeyMissing)
    }

    // MARK: Mock interview

    func testMockReviewKeepsTheQuestionAndReplyFromWhenItWasAsked() async throws {
        let workspace = makeWorkspace()
        workspace.mockTopic = .algorithms
        workspace.candidate = "My reply"
        let question = workspace.mockQuestion
        workspace.ask("Review my reply", as: .mock, page: .mock)
        workspace.mockIndex += 1
        workspace.candidate = "Changed later"
        await finish(workspace)

        XCTAssertEqual(workspace.mockReviews.count, 1)
        let review = try XCTUnwrap(workspace.mockReviews.first)
        XCTAssertEqual(review.question, question)
        XCTAssertEqual(review.response, "My reply")
        XCTAssertEqual(review.feedback, "fake answer")
        XCTAssertEqual(workspace.message, "Generated response")

        workspace.ask("Explain a heap", as: .technical, page: .coding)
        await finish(workspace)
        XCTAssertEqual(workspace.mockReviews.count, 1, "A coding answer was recorded as a mock review")
    }

    func testFailedMockAnswerRecordsNoReview() async throws {
        let engine = FakeEngine()
        await engine.set(failure: InferenceFailure.noLocalModel)
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("Review my reply", as: .mock, page: .mock)
        await finish(workspace)
        XCTAssertTrue(workspace.mockReviews.isEmpty)
        XCTAssertEqual(workspace.failures, 1)
    }

    // MARK: Lifetime

    func testWorkspaceAndItsModelsAreReleased() async throws {
        weak var weakWorkspace: Workspace?
        weak var weakSaved: SavedData?
        weak var weakAnswers: AnswerSession?
        weak var weakCoding: CodingSession?
        weak var weakMock: MockInterview?
        weak var weakProvider: ProviderSettings?
        do {
            let workspace = makeWorkspace()
            weakWorkspace = workspace
            weakSaved = workspace.saved
            weakAnswers = workspace.answers
            weakCoding = workspace.coding
            weakMock = workspace.mock
            weakProvider = workspace.provider
            workspace.consentToSave = true
            workspace.ask("Review my reply", as: .mock, page: .mock)
            await finish(workspace)
            await workspace.reload()
            await workspace.refreshModels()
            workspace.draftCode = "print(1)"
            workspace.verify()
            await workspace.coding.checkInProgress?.value
            workspace.end()
        }
        try await waitUntil {
            weakWorkspace == nil && weakSaved == nil && weakAnswers == nil && weakCoding == nil && weakMock == nil
                && weakProvider == nil
        }
    }
}
