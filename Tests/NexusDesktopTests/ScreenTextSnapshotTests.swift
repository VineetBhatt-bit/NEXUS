// Copyright (c) 2026 Vineet Bhatt
//
// The screen-text copy a Live request attaches (OCR-NOT-FROZEN): the value, what the Live page
// shows, the copy it passes when the user asks, the answer card's note and the review card's
// state. Mocked: a fake answer engine, a temporary vault and a fake capture service stand in for
// Ollama, the real vault and ScreenCaptureKit, and screen text is set straight on the capture
// controller, so no screen, Vision read, model or network is involved. No test renders the Live
// page and clicks, so that the button passes the copy it drew is checked by reading the code only.
// The copy's time (frozenocr review F1, F3) is checked against times the test chooses, and one test reads
// the review card's text from SwiftUI's accessibility tree with the card hosted offscreen; how it looks is
// not checked.
import AppKit
import Foundation
import SwiftUI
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

    /// The copy's text, without when it was taken.
    private func content(_ snapshot: ScreenTextSnapshot?) -> [String]? {
        snapshot.map { [$0.summary, $0.text] }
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
        XCTAssertEqual(content(workspace.shownScreenText), ["", shown])
        let at = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(workspace.shownScreenText(copiedAt: at).copiedAt, at)
        let before = Date()
        XCTAssertGreaterThanOrEqual(workspace.shownScreenText.copiedAt, before, "A copy is dated when it is taken")
    }

    // MARK: Typed questions and follow-ups

    func testATypedQuestionSendsTheCopyThePageDrewEvenWhenANewerReadingArrivesFirst() async throws {
        let engine = FakeEngine()
        let workspace = sharingWorkspace(engine, showing: shown)
        // What LivePanel copies when it draws the text and the button, here a minute before the click.
        let drewAt = Date() - 60
        let drawn = workspace.shownScreenText(copiedAt: drewAt)
        // A newer reading lands after the page was drawn and before the click builds the request.
        workspace.capture.screenText = newer
        workspace.ask("How do I solve this?", as: .technical, page: .live, screen: drawn)
        await finish(workspace)

        let request = try await lastRequest(engine)
        XCTAssertEqual(request.screen, "\n" + shown, "Exactly the text the user could see")
        XCTAssertFalse(request.screen.contains("LRUCache"), "A reading the page never drew is not sent")
        let used = try XCTUnwrap(workspace.screenTextUsed)
        XCTAssertEqual(used.snapshot, drawn)
        XCTAssertEqual(used.moment, .asked)
        XCTAssertEqual(used.at, drewAt, "The note's time is when the page copied the text, not the click")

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

    /// Regression (frozenocr review F1): the note gave the time of the click, though the text is the copy the page
    /// took when it last drew, which can be earlier. It gives the copy's time now.
    func testTheNoteSaysWhichScreenTextWasUsedAndWhenItWasCopied() {
        let at = Date(timeIntervalSince1970: 1_800_000_000)
        let time = at.formatted(date: .omitted, time: .standard)
        let copy = ScreenTextSnapshot(summary: "", text: shown, copiedAt: at)
        XCTAssertEqual(copy.copiedTime, time)
        XCTAssertEqual(ScreenTextUse(snapshot: copy, moment: .asked).at, at)
        XCTAssertEqual(ScreenTextUse(snapshot: copy, moment: .asked).note,
                       "Attached the screen text as the Live page showed it at " + time + ".")
        XCTAssertEqual(ScreenTextUse(snapshot: copy, moment: .reviewed).note,
                       "Attached the screen text frozen with the spoken-question review at " + time + ".")
    }

    /// Mocked flow: the answer card's note on the workspace carries the copy's time, a minute before the click.
    func testTheAnsweredNoteGivesTheTimeThePageCopiedTheText() async throws {
        let engine = FakeEngine()
        let workspace = sharingWorkspace(engine, showing: shown)
        let drewAt = Date(timeIntervalSince1970: 1_800_000_000)
        workspace.ask("How do I solve this?", as: .technical, page: .live,
                      screen: workspace.shownScreenText(copiedAt: drewAt))
        await finish(workspace)
        let note = try XCTUnwrap(workspace.screenTextUsed?.note)
        XCTAssertEqual(note, "Attached the screen text as the Live page showed it at "
                       + drewAt.formatted(date: .omitted, time: .standard) + ".")
    }

    func testTheNoteFollowsTheLatestLiveRequest() async throws {
        let engine = FakeEngine()
        let workspace = sharingWorkspace(engine, showing: shown)
        hear(workspace, "How would you solve this?")
        workspace.reviewSpokenQuestion()
        let review = try XCTUnwrap(workspace.spokenReview)
        workspace.answerSpokenQuestion()
        await finish(workspace)
        let used = try XCTUnwrap(workspace.screenTextUsed)
        XCTAssertEqual(used, ScreenTextUse(snapshot: review.screen, moment: .reviewed))
        XCTAssertEqual(content(used.snapshot), ["", shown])
        XCTAssertEqual(used.at, review.frozenAt, "The review's screen text was copied at the freeze")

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
        XCTAssertEqual(ScreenTextSnapshot.none.copiedAt, .distantPast, "No copy, no time")
        XCTAssertEqual(try XCTUnwrap(SpokenQuestionReview(lines: [line])).screen, .none)
    }

    func testTheCardKnowsWhatTheReviewSends() throws {
        let workspace = sharingWorkspace(FakeEngine(), showing: shown)
        hear(workspace, "How would you solve this?")
        workspace.reviewSpokenQuestion()
        workspace.capture.screenText = newer
        XCTAssertEqual(content(workspace.reviewScreenText), ["", shown])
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
        XCTAssertEqual(content(workspace.reviewScreenText), ["", newer], "Review again")
        XCTAssertFalse(workspace.reviewMissesScreenText)

        workspace.discardSpokenReview()
        XCTAssertNil(workspace.reviewScreenText)
        XCTAssertFalse(workspace.reviewMissesScreenText, "No review, no note")
    }

    /// Regression (frozenocr review F3): the review card said only that the frozen text was "shown when this review
    /// was frozen", though it can be older than the screen when answered. It now says when it was read.
    func testTheReviewCardSaysWhenTheFrozenScreenTextWasRead() throws {
        let at = Date(timeIntervalSince1970: 1_800_000_000)
        let time = at.formatted(date: .omitted, time: .standard)
        XCTAssertEqual(Workspace.frozenScreenTextNote(ScreenTextSnapshot(summary: "", text: shown, copiedAt: at)),
                       "The screen text the Live page showed at " + time + ", when this review was frozen. "
                       + "Newer screen text is not sent.")

        // Mocked flow: the review copies the screen text at its freeze, so the card's time is the review's.
        let workspace = sharingWorkspace(FakeEngine(), showing: shown)
        hear(workspace, "How would you solve this?")
        workspace.reviewSpokenQuestion()
        let review = try XCTUnwrap(workspace.spokenReview)
        let frozen = try XCTUnwrap(workspace.reviewScreenText)
        XCTAssertEqual(frozen.copiedAt, review.frozenAt)
        XCTAssertEqual(Workspace.frozenScreenTextNote(frozen),
                       "The screen text the Live page showed at "
                       + review.frozenAt.formatted(date: .omitted, time: .standard)
                       + ", when this review was frozen. Newer screen text is not sent.")
        // A newer reading changes neither the text nor its time.
        workspace.capture.screenText = newer
        XCTAssertEqual(workspace.reviewScreenText, frozen)

        // The card itself shows that line above the frozen text (SwiftUI's accessibility tree, offscreen).
        let card = SpokenQuestionCard(capture: workspace.capture, review: review)
            .environmentObject(workspace)
            .frame(width: 600)
        let window = AccessibilityTree.host(card, size: NSSize(width: 640, height: 1_400), in: self)
        let shownTexts = labels(in: window)
        XCTAssertTrue(shownTexts.contains(Workspace.frozenScreenTextNote(frozen)), "\(shownTexts)")
        XCTAssertTrue(shownTexts.contains(shown), "Control: the frozen text itself is shown")
    }

    /// Every accessibility label and string value in `window`.
    private func labels(in window: NSWindow) -> [String] {
        var found: [String] = []
        let valueSelector = NSSelectorFromString("accessibilityValue")
        func visit(_ node: AnyObject) {
            if let label = node.accessibilityLabel?() ?? nil, !label.isEmpty {
                found.append(label)
            }
            if node.responds(to: valueSelector),
               let value = node.perform(valueSelector)?.takeUnretainedValue() as? String, !value.isEmpty {
                found.append(value)
            }
            for child in (node.accessibilityChildren?() ?? nil) ?? [] {
                visit(child as AnyObject)
            }
        }
        for child in window.contentView?.accessibilityChildren() ?? [] {
            visit(child as AnyObject)
        }
        return found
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
