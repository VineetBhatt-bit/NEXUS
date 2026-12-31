// Copyright (c) 2026 Vineet Bhatt
//
// The screen-text copy a Live request attaches (OCR-NOT-FROZEN): the value, what the Live page
// shows, the copy it passes when the user asks, the answer card's note and the review card's
// state. Mocked: a fake answer engine, a temporary vault and a fake capture service stand in for
// Ollama, the real vault and ScreenCaptureKit, and screen text is set straight on the capture
// controller, so no screen, Vision read, model or network is involved. No test renders the Live
// page and clicks, so that the button passes the copy it drew is checked by reading the code only.
import Foundation
import XCTest
@testable import NexusCapture
@testable import NexusDesktop
import NexusIntelligence

@MainActor
final class ScreenTextSnapshotTests: WorkspaceTestCase {
    private let shown = "def two_sum(numbers, target):"
    private let newer = "class LRUCache:"

    private func hear(_ workspace: Workspace, _ text: String) {
        let update = TranscriptUpdate(segment: UUID(), text: text, language: "en-US", final: true)
        workspace.capture.receive(update, source: TranscriptLine.systemAudio)
    }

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

    // MARK: The value

    func testTheCopyJoinsTheSummaryAndTheTextAsLiveRequestsDid() {
        let both = ScreenTextSnapshot(summary: "Likely Python", text: shown)
        XCTAssertEqual(both.attached, "Likely Python\n" + shown)
        XCTAssertFalse(both.isBlank)
        XCTAssertEqual(ScreenTextSnapshot(summary: "", text: shown).attached, "\n" + shown)
        XCTAssertFalse(ScreenTextSnapshot(summary: "Table rows", text: "").isBlank, "A summary alone is text")
        XCTAssertTrue(ScreenTextSnapshot.none.isBlank)
        XCTAssertTrue(ScreenTextSnapshot(summary: " ", text: "\n\t ").isBlank, "Blank text is never attached")
    }

    func testThePageShowsScreenTextOnlyWhileAnalysisRuns() {
        let workspace = makeWorkspace()
        workspace.capture.screenText = shown
        XCTAssertEqual(workspace.shownScreenText, .none, "The page hides the text while analysis is off")
        workspace.capture.isScreenActive = true
        XCTAssertEqual(workspace.shownScreenText, ScreenTextSnapshot(summary: "", text: shown))
    }

    // MARK: Typed questions and follow-ups

    func testATypedQuestionSendsTheCopyThePageDrewEvenWhenANewerReadingArrivesFirst() async throws {
        let engine = FakeEngine()
        let workspace = sharingWorkspace(engine, showing: shown)
        // What LivePanel copies when it draws the text and the button.
        let drawn = workspace.shownScreenText
        // A newer reading lands after the page was drawn and before the click builds the request.
        workspace.capture.screenText = newer
        let before = Date()
        workspace.ask("How do I solve this?", as: .technical, page: .live, screen: drawn)
        await finish(workspace)

        let request = try await lastRequest(engine)
        XCTAssertEqual(request.screen, "\n" + shown, "Exactly the text the user could see")
        XCTAssertFalse(request.screen.contains("LRUCache"), "A reading the page never drew is not sent")
        let used = try XCTUnwrap(workspace.screenTextUsed)
        XCTAssertEqual(used.snapshot, drawn)
        XCTAssertEqual(used.moment, .asked)
        XCTAssertGreaterThanOrEqual(used.at, before)

        // A later reading never changes the request already made.
        workspace.capture.screenText = "struct Graph {"
        let requests = await engine.requests
        XCTAssertEqual(requests.map(\.screen), ["\n" + shown])
    }

    func testWithoutACopyTheTextShownWhenAskingIsSent() async throws {
        let engine = FakeEngine()
        let workspace = sharingWorkspace(engine, showing: shown)
        workspace.capture.screenText = newer
        workspace.ask("How do I solve this?", as: .technical, page: .live)
        await finish(workspace)
        let request = try await lastRequest(engine)
        XCTAssertEqual(request.screen, "\n" + newer)
        XCTAssertEqual(workspace.attachedScreenText, "\n" + newer)
    }

    func testAPassedCopyStillNeedsConsentTheSwitchAndTheRunningAnalysis() async throws {
        let engine = FakeEngine()
        let workspace = sharingWorkspace(engine, showing: shown)
        let drawn = workspace.shownScreenText
        let cases: [(String, (Workspace) -> Void)] = [
            ("consent withdrawn", { $0.authorized = false }),
            ("switch off", { $0.useOCR = false }),
            ("analysis stopped", { $0.capture.isScreenActive = false })
        ]
        for (name, change) in cases {
            workspace.authorized = true
            workspace.useOCR = true
            workspace.capture.isScreenActive = true
            change(workspace)
            workspace.ask("How do I solve this?", as: .technical, page: .live, screen: drawn)
            await finish(workspace)
            let request = try await lastRequest(engine)
            XCTAssertEqual(request.screen, "", name)
            XCTAssertNil(workspace.screenTextUsed, name)
        }
        let requests = await engine.requests
        XCTAssertEqual(requests.count, cases.count, "Control: every question was sent")
    }

    // MARK: The answer card's note

    func testTheNoteSaysWhichScreenTextWasUsed() {
        let at = Date(timeIntervalSince1970: 1_800_000_000)
        let time = at.formatted(date: .omitted, time: .standard)
        let copy = ScreenTextSnapshot(summary: "", text: shown)
        XCTAssertEqual(ScreenTextUse(snapshot: copy, moment: .asked, at: at).note,
                       "Attached the screen text as shown when you asked, at " + time + ".")
        XCTAssertEqual(ScreenTextUse(snapshot: copy, moment: .reviewed, at: at).note,
                       "Attached the screen text frozen with the spoken-question review at " + time + ".")
    }

    func testTheNoteFollowsTheLatestLiveRequest() async throws {
        let engine = FakeEngine()
        let workspace = sharingWorkspace(engine, showing: shown)
        hear(workspace, "How would you solve this?")
        workspace.reviewSpokenQuestion()
        let review = try XCTUnwrap(workspace.spokenReview)
        workspace.answerSpokenQuestion()
        await finish(workspace)
        XCTAssertEqual(workspace.screenTextUsed,
                       ScreenTextUse(snapshot: ScreenTextSnapshot(summary: "", text: shown), moment: .reviewed,
                                     at: review.frozenAt))

        // A Live question with nothing attached has no note.
        workspace.useOCR = false
        workspace.ask("And the complexity?", as: .technical, page: .live)
        await finish(workspace)
        XCTAssertNil(workspace.screenTextUsed)

        // Another page's request never carries screen text, so it has no note either.
        workspace.useOCR = true
        workspace.ask("How do I solve this?", as: .technical, page: .live)
        await finish(workspace)
        XCTAssertNotNil(workspace.screenTextUsed, "Control: a Live note")
        workspace.ask("Two sum", as: .algorithms, page: .coding)
        await finish(workspace)
        XCTAssertNil(workspace.screenTextUsed)
        let coding = try await lastRequest(engine)
        XCTAssertEqual(coding.screen, "")

        workspace.ask("How do I solve this?", as: .technical, page: .live)
        await finish(workspace)
        XCTAssertNotNil(workspace.screenTextUsed, "Control: a Live note")
        workspace.end()
        XCTAssertNil(workspace.screenTextUsed, "Ending the session forgets it")
    }

    // MARK: The review

    func testAReviewKeepsTheScreenTextItWasFrozenWith() throws {
        let line = TranscriptLine(id: UUID(), source: TranscriptLine.systemAudio, text: "How?", isFinal: true)
        let copy = ScreenTextSnapshot(summary: "", text: shown)
        XCTAssertEqual(try XCTUnwrap(SpokenQuestionReview(lines: [line], screen: copy)).screen, copy)
        XCTAssertEqual(try XCTUnwrap(SpokenQuestionReview(lines: [line])).screen, .none)
    }

    func testTheCardKnowsWhatTheReviewSends() throws {
        let workspace = sharingWorkspace(FakeEngine(), showing: shown)
        hear(workspace, "How would you solve this?")
        workspace.reviewSpokenQuestion()
        workspace.capture.screenText = newer
        XCTAssertEqual(workspace.reviewScreenText, ScreenTextSnapshot(summary: "", text: shown))
        XCTAssertFalse(workspace.reviewMissesScreenText)
        XCTAssertEqual(workspace.attachedScreenText, "\n" + newer, "A typed question would send the newer text")

        workspace.useOCR = false
        XCTAssertNil(workspace.reviewScreenText)
        XCTAssertFalse(workspace.reviewMissesScreenText, "Nothing is expected while the switch is off")

        // A review frozen while the page showed no text sends none, and the card says so.
        workspace.useOCR = true
        workspace.capture.isScreenActive = false
        workspace.reviewSpokenQuestion()
        workspace.capture.isScreenActive = true
        XCTAssertNil(workspace.reviewScreenText)
        XCTAssertTrue(workspace.reviewMissesScreenText)
        workspace.reviewSpokenQuestion()
        XCTAssertEqual(workspace.reviewScreenText, ScreenTextSnapshot(summary: "", text: newer), "Review again")
        XCTAssertFalse(workspace.reviewMissesScreenText)

        workspace.discardSpokenReview()
        XCTAssertNil(workspace.reviewScreenText)
        XCTAssertFalse(workspace.reviewMissesScreenText, "No review, no note")
    }

    func testSharingWarningsNameOCRTextOnlyWhenTheReviewSendsIt() throws {
        let workspace = makeWorkspace()
        workspace.authorized = true
        workspace.useOCR = true
        hear(workspace, "How would you solve this?")
        workspace.reviewSpokenQuestion()
        var cloud = workspace.config
        cloud.mode = .cloud
        cloud.cloudConsent = true
        cloud.cloudContext = [.transcript]
        workspace.config = cloud
        // Sharing starts after the freeze: the review sends no screen text, so no switch is named.
        workspace.capture.isScreenActive = true
        workspace.capture.screenText = shown
        XCTAssertEqual(workspace.spokenSharingWarnings, [])

        workspace.reviewSpokenQuestion()
        XCTAssertEqual(workspace.spokenSharingWarnings,
                       ["The cloud needs \u{201C}Allow attached OCR text in cloud requests\u{201D}."])
    }
}
