// Copyright (c) 2026 Vineet Bhatt
//
// OCR-NOT-FROZEN regression tests: a Live request attaches the screen text the user saw, never a
// newer reading, and never screen text the page did not show or that consent does not allow.
// Mocked: a fake answer engine, a temporary vault and a fake capture service stand in for Ollama,
// the real vault and ScreenCaptureKit. Screen text and speech are set straight on the capture
// controller, so no screen, Vision read, microphone, recognizer, model or network is involved.
// The tests use only API that existed before the fix, so they also build against the unfixed code.
import Foundation
import XCTest
@testable import NexusCapture
@testable import NexusDesktop
import NexusIntelligence

@MainActor
final class FrozenScreenTextTests: WorkspaceTestCase {
    private let shown = "def two_sum(numbers, target):"
    private let newer = "class LRUCache:"

    private func hear(_ workspace: Workspace, _ text: String) {
        let update = TranscriptUpdate(segment: UUID(), text: text, language: "en-US", final: true)
        workspace.capture.receive(update, source: TranscriptLine.systemAudio)
    }

    /// Consent on, screen analysis showing `text`, and "Attach this OCR text" on.
    private func sharingWorkspace(_ engine: FakeEngine, showing text: String) -> Workspace {
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        workspace.capture.isScreenActive = true
        workspace.capture.screenText = text
        workspace.useOCR = true
        return workspace
    }

    private func lastRequest(_ engine: FakeEngine) async throws -> InterviewRequest {
        let requests = await engine.requests
        return try XCTUnwrap(requests.last)
    }

    func testASpokenAnswerSendsTheScreenTextFrozenWithItsReviewNotANewerReading() async throws {
        let engine = FakeEngine()
        let workspace = sharingWorkspace(engine, showing: shown)
        hear(workspace, "How would you solve this?")
        workspace.reviewSpokenQuestion()
        // A newer reading replaces the page's text while the review is open, before the request is built.
        workspace.capture.screenText = newer
        workspace.answerSpokenQuestion()
        await finish(workspace)

        let first = try await lastRequest(engine)
        XCTAssertEqual(first.screen, "\n" + shown, "The text frozen with the review, which its card shows")
        XCTAssertFalse(first.screen.contains("LRUCache"), "The newer reading was never reviewed")

        // "Answer again" after yet another reading still sends the same frozen text.
        workspace.capture.screenText = "struct Graph {"
        workspace.answerSpokenQuestion()
        await finish(workspace)
        let again = try await lastRequest(engine)
        XCTAssertEqual(again.screen, "\n" + shown)
        let requests = await engine.requests
        XCTAssertEqual(requests.count, 2, "Control: both answers were sent")
    }

    func testAReviewFrozenBeforeAnyScreenTextWasShownSendsNone() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        hear(workspace, "How would you solve this?")
        workspace.reviewSpokenQuestion()
        // Sharing starts after the freeze, so its text was never part of the review.
        workspace.capture.isScreenActive = true
        workspace.capture.screenText = shown
        workspace.useOCR = true
        workspace.answerSpokenQuestion()
        await finish(workspace)

        let request = try await lastRequest(engine)
        XCTAssertEqual(request.screen, "")
        XCTAssertEqual(request.spokenQuestion, "How would you solve this?", "Control: the review was sent")
    }

    func testTheOCRSwitchWhenAnsweringDecidesWhetherTheFrozenTextIsSent() async throws {
        let engine = FakeEngine()
        let workspace = sharingWorkspace(engine, showing: shown)
        workspace.useOCR = false
        hear(workspace, "How would you solve this?")
        // The review keeps the text the page showed even with the switch off.
        workspace.reviewSpokenQuestion()
        workspace.capture.screenText = newer
        workspace.answerSpokenQuestion()
        await finish(workspace)
        let off = try await lastRequest(engine)
        XCTAssertEqual(off.screen, "", "Switched off: nothing is attached")

        workspace.useOCR = true
        workspace.answerSpokenQuestion()
        await finish(workspace)
        let on = try await lastRequest(engine)
        XCTAssertEqual(on.screen, "\n" + shown, "Switched on: the frozen copy, not the newer reading")
    }

    func testASpokenAnswerSendsNoScreenTextOnceSharingHasStopped() async throws {
        let engine = FakeEngine()
        let workspace = sharingWorkspace(engine, showing: shown)
        hear(workspace, "How would you solve this?")
        workspace.reviewSpokenQuestion()
        // Sharing stops: the controller clears its text, and the page hides the OCR switch.
        workspace.capture.isScreenActive = false
        workspace.capture.screenText = ""
        workspace.answerSpokenQuestion()
        await finish(workspace)

        let request = try await lastRequest(engine)
        XCTAssertEqual(request.screen, "", "Its switch can no longer be seen or turned off, so nothing is attached")
    }

    func testScreenTextThePageDoesNotShowIsNeverAttached() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        workspace.useOCR = true
        workspace.capture.screenText = shown
        XCTAssertFalse(workspace.capture.isScreenActive, "Control: the page shows screen text only while it runs")
        workspace.ask("How do I solve this?", as: .technical, page: .live)
        await finish(workspace)

        let request = try await lastRequest(engine)
        XCTAssertEqual(request.screen, "")
        XCTAssertFalse(workspace.attachesScreenText)
    }

    func testNothingIsAttachedWithoutCaptureConsent() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.capture.isScreenActive = true
        workspace.capture.screenText = shown
        workspace.useOCR = true
        XCTAssertFalse(workspace.authorized, "Control: no consent")
        // A typed question in an ordinary mode is not refused without consent, so it must carry no screen text.
        workspace.ask("How do I solve this?", as: .technical, page: .live)
        await finish(workspace)
        let typed = try await lastRequest(engine)
        XCTAssertEqual(typed.screen, "")
        XCTAssertFalse(workspace.attachesScreenText)

        // Withdrawing consent discards a review with its frozen screen text, so it can never be sent.
        workspace.authorized = true
        hear(workspace, "How would you solve this?")
        workspace.reviewSpokenQuestion()
        XCTAssertNotNil(workspace.spokenReview, "Control: a review was frozen")
        workspace.authorized = false
        XCTAssertNil(workspace.spokenReview)
        workspace.answerSpokenQuestion()
        await finish(workspace)
        let requests = await engine.requests
        XCTAssertEqual(requests.count, 1, "Only the typed question was sent")
    }
}
