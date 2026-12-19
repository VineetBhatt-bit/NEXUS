// Copyright (c) 2026 Vineet Bhatt
//
// The floating answer panel: its window settings, the no-concealment rule, and how closing it
// or closing the studio affects the session (DESK-23, DESK-24).
// Mocked: `WorkspaceTestCase` supplies a temporary vault, fake engine, fake runner and fake
// key store (see TestDoubles.swift). Speech is fed straight to the capture controller, so no
// microphone, recognizer, model or network is used. The windows are real but never shown on
// screen, except in the opt-in tests at the end, which put the panel on screen. Two of those
// save its frame in the test runner's own defaults, under a name of their own, never the app's,
// and remove it afterwards. The accessibility tests turn on SwiftUI's accessibility tree for the
// whole test process while each one runs, and read it in process; no assistive app is involved.
import AppKit
import CoreGraphics
import SwiftUI
import XCTest
@testable import NexusCapture
@testable import NexusDesktop

@MainActor
final class AnswerPanelTests: WorkspaceTestCase {
    // MARK: Window settings

    func testThePanelIsShareableFloatsAndIsNotRestored() {
        _ = NSApplication.shared
        let panel = AnswerPanelController.makePanel(rootView: EmptyView())
        XCTAssertEqual(panel.sharingType, .readOnly, "The panel must stay visible in screen shares and recordings")
        XCTAssertEqual(panel.title, "NEXUS AI · Answer panel")
        XCTAssertTrue(panel.isFloatingPanel)
        XCTAssertEqual(panel.level, .floating)
        XCTAssertTrue(panel.collectionBehavior.contains(.canJoinAllSpaces))
        XCTAssertTrue(panel.collectionBehavior.contains(.fullScreenAuxiliary))
        XCTAssertFalse(panel.hidesOnDeactivate, "The panel would vanish whenever the user is in another app")
        XCTAssertFalse(panel.isRestorable, "macOS could reopen the panel at launch, before the studio")
        XCTAssertFalse(panel.isReleasedWhenClosed)
        XCTAssertTrue(panel.styleMask.contains(.closable))
        // Settings only: whether the panel really shows over another app's full-screen Space is
        // an on-screen check.
        XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel), "Clicking the panel would take focus")
        XCTAssertTrue(panel.becomesKeyOnlyIfNeeded)
        XCTAssertTrue(panel.contentView is NSHostingView<EmptyView>, "The panel does not host its SwiftUI content")
    }

    func testTheAppKeepsThePanelFrameUnderItsOwnName() {
        XCTAssertEqual(AppLifecycle().answerPanel.savedFrameName, "NEXUS AI Answer Panel",
                       "A new name would lose the panel position users saved")
        XCTAssertEqual(AnswerPanelController.frameName, "NEXUS AI Answer Panel")
    }

    func testPreparingTwiceKeepsOnePanelForTheWorkspace() throws {
        let workspace = makeWorkspace()
        let controller = AnswerPanelController()
        let panel = controller.prepare(for: workspace)
        XCTAssertTrue(controller.prepare(for: workspace) === panel)
        XCTAssertEqual(panel.sharingType, .readOnly)
        let content = try XCTUnwrap(panel.contentView)
        XCTAssertTrue(NSStringFromClass(type(of: content)).contains("NSHostingView"),
                      "The panel does not host the answer panel's SwiftUI content")
    }

    /// A frame saved before the panel's least height grew comes back at least that big, with the
    /// same top-left corner, and the grown frame is saved. AppKit does this when it restores the
    /// frame (seen on macOS 27); a review on 2026-12-10 expected it not to. Offscreen: the panel is
    /// never shown.
    func testASavedFrameSmallerThanTheLeastSizeComesBackGrown() throws {
        let controller = makeControllerWithItsOwnFrameName()
        let panel = controller.prepare(for: makeWorkspace())
        // As a build whose least height was 220 points could have saved it.
        let old = panel.frameRect(forContentRect: NSRect(x: 200, y: 300, width: 300, height: 220))
        panel.setFrame(old, display: false)
        XCTAssertEqual(panel.contentRect(forFrameRect: panel.frame).height, 220, accuracy: 0.5,
                       "The setup did not make the panel smaller than its least size")
        panel.saveFrame(usingName: controller.savedFrameName)
        panel.setFrame(panel.frameRect(forContentRect: NSRect(x: 0, y: 0, width: 500, height: 600)), display: false)

        controller.restoreFrame(of: panel)
        let content = panel.contentRect(forFrameRect: panel.frame)
        XCTAssertEqual(content.size, NSSize(width: 300, height: AnswerPanelView.minimumHeight))
        XCTAssertEqual(content.minX, 200, accuracy: 0.5, "The panel moved sideways")
        XCTAssertEqual(content.maxY, 520, accuracy: 0.5, "The panel's top edge moved")
        XCTAssertEqual(panel.frameAutosaveName, controller.savedFrameName)

        // A second controller under the same name stands in for a relaunch.
        let relaunched = AnswerPanelController(savedFrameName: controller.savedFrameName)
        let reopened = relaunched.prepare(for: makeWorkspace())
        XCTAssertTrue(reopened.setFrameUsingName(controller.savedFrameName))
        XCTAssertEqual(reopened.contentRect(forFrameRect: reopened.frame).height, AnswerPanelView.minimumHeight,
                       accuracy: 0.5, "The grown frame was not saved")
    }

    // MARK: Closing

    /// A window that is never shown, and is kept after closing so the test can inspect it.
    private func makeWindow() -> NSWindow {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 580),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        return window
    }

    /// Records each close of `window`.
    private func recordCloses(of window: NSWindow) -> MessageLog {
        let log = MessageLog()
        let token = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window,
                                                           queue: nil) { _ in
            MainActor.assumeIsolated {
                log.append("closed")
            }
        }
        addTeardownBlock {
            NotificationCenter.default.removeObserver(token)
        }
        return log
    }

    private func hostStudio(_ workspace: Workspace, panel: AnswerPanelController) -> NSWindow {
        let window = makeWindow()
        let host = NSHostingView(rootView: StudioWindow(answerPanel: panel).environmentObject(workspace))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        return window
    }

    func testClosingThePanelNeitherAsksNorEndsTheSession() throws {
        // The default question fails the test if it is asked.
        _ = NSApplication.shared
        let workspace = makeWorkspace()
        let panel = AnswerPanelController().prepare(for: workspace)
        // Build the SwiftUI content, so anything in it that watches the window is in place.
        try XCTUnwrap(panel.contentView).layoutSubtreeIfNeeded()
        let closes = recordCloses(of: panel)
        workspace.question = "Synthetic question"
        workspace.authorized = true

        try XCTUnwrap(panel.standardWindowButton(.closeButton)).performClick(nil)
        XCTAssertEqual(closes.messages, ["closed"], "The panel did not close")
        XCTAssertEqual(workspace.question, "Synthetic question")
        XCTAssertTrue(workspace.authorized)
        XCTAssertNotEqual(workspace.message, "Session ended.")
    }

    func testClosingTheStudioAsksOnceEndsTheSessionAndClosesThePanel() {
        let answers = ExitAnswers(true)
        let workspace = makeWorkspace(confirmExit: answers.ask)
        let controller = AnswerPanelController()
        let closes = recordCloses(of: controller.prepare(for: workspace))
        let studio = hostStudio(workspace, panel: controller)
        workspace.question = "Synthetic question"

        studio.performClose(nil)
        XCTAssertEqual(answers.asked, [.closeWindow])
        XCTAssertEqual(workspace.message, "Session ended.")
        XCTAssertTrue(workspace.question.isEmpty)
        XCTAssertEqual(closes.messages, ["closed"], "The panel stayed open after the session ended")
    }

    func testCancellingTheStudioCloseKeepsThePanelAndTheWork() {
        let answers = ExitAnswers(false)
        let workspace = makeWorkspace(confirmExit: answers.ask)
        let controller = AnswerPanelController()
        let closes = recordCloses(of: controller.prepare(for: workspace))
        let studio = hostStudio(workspace, panel: controller)
        workspace.question = "Synthetic question"

        studio.performClose(nil)
        XCTAssertEqual(answers.asked, [.closeWindow])
        XCTAssertEqual(workspace.question, "Synthetic question")
        XCTAssertEqual(closes.messages, [])
    }

    // MARK: Lifetime

    func testThePanelItsControllerAndTheWorkspaceAreReleased() async throws {
        weak var weakWorkspace: Workspace?
        weak var weakPanel: NSPanel?
        weak var weakController: AnswerPanelController?
        do {
            let workspace = makeWorkspace()
            weakWorkspace = workspace
            let controller = AnswerPanelController()
            weakController = controller
            let panel = controller.prepare(for: workspace)
            weakPanel = panel
            try XCTUnwrap(panel.contentView).layoutSubtreeIfNeeded()
            controller.close()
            workspace.end()
        }
        try await waitUntil {
            weakWorkspace == nil && weakPanel == nil && weakController == nil
        }
    }

    // MARK: Content

    private func hear(_ workspace: Workspace, _ text: String, from source: String = TranscriptLine.systemAudio,
                      final: Bool = true) {
        let update = TranscriptUpdate(segment: UUID(), text: text, language: "en-US", final: final)
        workspace.capture.receive(update, source: source)
    }

    private func state(_ workspace: Workspace) -> AnswerPanelState {
        AnswerPanelState(studio: workspace, capture: workspace.capture)
    }

    func testThePanelShowsTheNewestTranscriptLinesOldestFirst() {
        let workspace = makeWorkspace()
        XCTAssertEqual(state(workspace).lines, [])
        for number in 1...6 {
            hear(workspace, "Line \(number).")
        }
        hear(workspace, "I would use a heap", from: TranscriptLine.microphone, final: false)
        let shown = state(workspace).lines
        XCTAssertEqual(shown.count, AnswerPanelState.lineLimit)
        XCTAssertEqual(shown.map(\.rendered), [
            "System audio: Line 4.",
            "System audio: Line 5.",
            "System audio: Line 6.",
            "Microphone: I would use a heap",
        ])
        XCTAssertFalse(shown.last?.isFinal ?? true, "An unfinished line is shown as it is heard")
    }

    /// A unit test of the words only. That they are drawn after the grey line is an on-screen
    /// check (PANEL.3).
    func testAnUnfinishedLineIsTaggedInWordsNotOnlyInGrey() {
        let workspace = makeWorkspace()
        hear(workspace, "How would you design a cache?")
        hear(workspace, "I would use a heap", from: TranscriptLine.microphone, final: false)
        XCTAssertEqual(state(workspace).lines.map(AnswerPanelView.stateTag(for:)), [nil, "still being heard"])
    }

    /// The line given the most room is the one the studio's review would take as the question:
    /// from system audio, where the interviewer's question comes from, even while the user's own
    /// answer is newer, and a question rather than a later remark.
    func testTheQuestionLineIsTheOneTheStudiosReviewWouldChoose() {
        let workspace = makeWorkspace()
        XCTAssertNil(AnswerPanelView.questionLine(in: state(workspace).lines))
        hear(workspace, "I would start with the API.", from: TranscriptLine.microphone)
        XCTAssertEqual(AnswerPanelView.questionLine(in: state(workspace).lines)?.text, "I would start with the API.",
                       "With no system audio, the newest line is the question line")
        hear(workspace, "How would you design a URL shortener?")
        hear(workspace, "Take your time.")
        hear(workspace, "I would use a hash", from: TranscriptLine.microphone, final: false)
        XCTAssertEqual(AnswerPanelView.questionLine(in: state(workspace).lines)?.text,
                       "How would you design a URL shortener?")
    }

    /// A compact panel keeps the question in view while the user answers in several lines. Found
    /// 2026-12-10 in review: it showed only the newest two lines, so two lines of the user's
    /// answer pushed the question out.
    func testACompactPanelShowsTheQuestionLineAndTheNewestLine() {
        let workspace = makeWorkspace()
        hear(workspace, "How would you design a URL shortener?")
        hear(workspace, "Okay, so first.", from: TranscriptLine.microphone)
        hear(workspace, "I would use a hash", from: TranscriptLine.microphone, final: false)
        let lines = state(workspace).lines
        XCTAssertEqual(AnswerPanelView.shownLines(lines, compact: true).map(\.text),
                       ["How would you design a URL shortener?", "I would use a hash"])
        XCTAssertEqual(AnswerPanelView.shownLines(lines, compact: false).map(\.text), lines.map(\.text))

        // When the question line is the newest, the line before it shows too.
        hear(workspace, "And how would you count the visits?")
        XCTAssertEqual(AnswerPanelView.shownLines(state(workspace).lines, compact: true).map(\.text),
                       ["I would use a hash", "And how would you count the visits?"])
        XCTAssertEqual(AnswerPanelView.shownLines([], compact: true), [])
    }

    func testThePanelShowsLiveAnswersOnly() async {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("What is a queue?", as: .technical, page: .coding)
        await finish(workspace)
        XCTAssertFalse(workspace.answer.isEmpty)
        XCTAssertEqual(state(workspace).answer, "", "A Coding answer appeared in the panel")
        XCTAssertEqual(state(workspace).route, "")

        workspace.ask("What is a stack?", as: .technical, page: .live)
        await finish(workspace)
        XCTAssertEqual(state(workspace).answer, workspace.answer)
        XCTAssertFalse(state(workspace).answer.isEmpty)
        XCTAssertEqual(state(workspace).route, workspace.route)
        XCTAssertFalse(state(workspace).answering)
    }

    func testThePanelFollowsAStreamingLiveAnswer() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("What is a queue?", as: .technical, page: .live)
        try await waitUntil { await engine.isHolding() }
        XCTAssertEqual(state(workspace).answer, "partial")
        XCTAssertTrue(state(workspace).answering)
        await engine.release()
        await finish(workspace)
        XCTAssertEqual(state(workspace).answer, "partial rest")
        XCTAssertFalse(state(workspace).answering)
        XCTAssertFalse(state(workspace).unfinished, "A finished answer was marked unfinished")
    }

    func testACancelledLiveAnswerIsMarkedUnfinished() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("What is a queue?", as: .technical, page: .live)
        try await waitUntil { await engine.isHolding() }
        XCTAssertFalse(state(workspace).unfinished, "A running answer was marked unfinished")
        workspace.cancelAnswer()
        XCTAssertEqual(state(workspace).answer, "partial")
        XCTAssertFalse(state(workspace).answering)
        XCTAssertTrue(state(workspace).unfinished, "A cancelled answer looked complete")
        await engine.releaseAll()
        await finish(workspace)
    }

    func testALiveAnswerThatFailsBeforeChoosingAModelShowsNoRoute() async {
        let engine = FakeEngine()
        await engine.set(failure: URLError(.cannotConnectToHost))
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("What is a queue?", as: .technical, page: .live)
        await finish(workspace)
        XCTAssertFalse(workspace.route.isEmpty, "The studio keeps the stale label this test is about")
        XCTAssertEqual(state(workspace).route, "", "The panel showed a route for an answer that never ran")
        XCTAssertEqual(state(workspace).answer, "")
        XCTAssertFalse(state(workspace).unfinished)
    }

    func testACodingAnswerInProgressIsNotShown() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("What is a queue?", as: .technical, page: .coding)
        try await waitUntil { await engine.isHolding() }
        XCTAssertTrue(workspace.busy)
        XCTAssertFalse(state(workspace).answering, "The panel showed a Coding answer as running")
        XCTAssertEqual(state(workspace).answer, "")
        await engine.release()
        await finish(workspace)
    }

    func testEndingTheSessionEmptiesThePanel() async {
        let workspace = makeWorkspace()
        workspace.authorized = true
        hear(workspace, "How would you design a cache?")
        workspace.ask("What is a stack?", as: .technical, page: .live)
        await finish(workspace)
        XCTAssertNotEqual(state(workspace).answer, "")
        XCTAssertTrue(state(workspace).canReview)

        workspace.end()
        XCTAssertEqual(state(workspace).lines, [])
        XCTAssertEqual(state(workspace).answer, "")
        XCTAssertFalse(state(workspace).answering)
        XCTAssertFalse(state(workspace).canReview)
    }

    func testReviewNeedsConsentAndSomethingHeard() {
        let workspace = makeWorkspace()
        XCTAssertFalse(state(workspace).canReview)
        workspace.authorized = true
        hear(workspace, "  ", final: false)
        XCTAssertEqual(state(workspace).lines, [], "A blank line was shown")
        XCTAssertFalse(state(workspace).canReview, "Only a blank line was heard")
        workspace.authorized = false
        hear(workspace, "How would you design a cache?")
        XCTAssertFalse(state(workspace).canReview, "No review without consent")
        workspace.authorized = true
        XCTAssertTrue(state(workspace).canReview)
    }

    func testReviewInStudioOpensAReviewOnTheLivePageAndSendsNothing() async {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        workspace.page = .coding
        hear(workspace, "Thanks for joining.")
        hear(workspace, "How would you design a URL shortener?")
        let shown = MessageLog()
        let controller = AnswerPanelController()
        controller.showStudio = {
            shown.append("studio")
        }

        controller.reviewInStudio(workspace)
        XCTAssertEqual(workspace.spokenReview?.question, "How would you design a URL shortener?")
        XCTAssertEqual(workspace.page, .live, "The review card is on the Live page")
        XCTAssertEqual(shown.messages, ["studio"])
        await finish(workspace)
        let requests = await engine.requests
        XCTAssertTrue(requests.isEmpty, "Reviewing from the panel sent a request")
    }

    func testShowReviewKeepsAnOpenReviewAndItsEdits() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        hear(workspace, "How would you design a URL shorter?")
        workspace.reviewSpokenQuestion()
        workspace.spokenReview?.question = "How would you design a URL shortener?"
        let review = try XCTUnwrap(workspace.spokenReview)
        hear(workspace, "Why not use a hash?")
        XCTAssertTrue(state(workspace).reviewing)
        XCTAssertTrue(state(workspace).canReview)
        workspace.page = .history
        let shown = MessageLog()
        let controller = AnswerPanelController()
        controller.showStudio = {
            shown.append("studio")
        }

        controller.reviewInStudio(workspace)
        XCTAssertEqual(workspace.spokenReview?.id, review.id, "The open review was replaced")
        XCTAssertEqual(workspace.spokenReview?.question, "How would you design a URL shortener?",
                       "The user's edit was lost")
        XCTAssertEqual(workspace.page, .live)
        XCTAssertEqual(shown.messages, ["studio"])
        await finish(workspace)
        let requests = await engine.requests
        XCTAssertTrue(requests.isEmpty)
    }

    func testReviewInStudioWithoutConsentShowsTheStudioWithTheReason() {
        let workspace = makeWorkspace()
        hear(workspace, "How would you design a URL shortener?")
        let shown = MessageLog()
        let controller = AnswerPanelController()
        controller.showStudio = {
            shown.append("studio")
        }

        controller.reviewInStudio(workspace)
        XCTAssertNil(workspace.spokenReview)
        XCTAssertEqual(workspace.message, "Confirm that live assistance is authorized.")
        XCTAssertEqual(workspace.page, .live)
        XCTAssertEqual(shown.messages, ["studio"])
    }

    // MARK: Read and pressed through the accessibility tree, in process
    //
    // These call the methods an accessibility client reaches, on SwiftUI's own elements, without
    // an assistive app or the accessibility server. VoiceOver on screen is not yet checked.

    /// One element of the panel's accessibility tree.
    private struct Element: Equatable {
        let role: String
        /// The label, or the value when there is no label, as SwiftUI gives static text.
        let text: String
        let enabled: Bool
        let help: String?
    }

    /// The panel's content for `workspace`, offscreen, with its accessibility tree turned on.
    ///
    /// SwiftUI builds that tree only while an assistive app is connected. VoiceOver tells an app
    /// by setting the `AXEnhancedUserInterface` attribute on it, which is not public API. This sets
    /// it for the test process and clears it after the test.
    private func hostAccessiblePanel(_ workspace: Workspace, controller: AnswerPanelController) throws -> NSView {
        _ = NSApplication.shared
        let setter = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        let attribute = "AXEnhancedUserInterface"
        _ = NSApp.perform(setter, with: true as NSNumber, with: attribute)
        addTeardownBlock {
            MainActor.assumeIsolated {
                _ = NSApp.perform(setter, with: false as NSNumber, with: attribute)
            }
        }
        let content = try XCTUnwrap(controller.prepare(for: workspace).contentView)
        content.layoutSubtreeIfNeeded()
        return content
    }

    /// The tree's elements, depth first in child order, with the objects that answer a press.
    private func accessibilityElements(of view: NSView) -> [(element: Element, object: AnyObject)] {
        view.layoutSubtreeIfNeeded()
        var found: [(element: Element, object: AnyObject)] = []
        func visit(_ node: AnyObject) {
            let role = (node.accessibilityRole?() ?? nil)?.rawValue ?? ""
            let label = node.accessibilityLabel?() ?? nil
            let valueSelector = NSSelectorFromString("accessibilityValue")
            let value = node.responds(to: valueSelector)
                ? node.perform(valueSelector)?.takeUnretainedValue() as? String
                : nil
            let element = Element(role: role,
                                  text: label ?? value ?? "",
                                  enabled: node.isAccessibilityEnabled?() ?? false,
                                  help: node.accessibilityHelp?() ?? nil)
            found.append((element, node))
            for child in (node.accessibilityChildren?() ?? nil) ?? [] {
                visit(child as AnyObject)
            }
        }
        for child in view.accessibilityChildren() ?? [] {
            visit(child as AnyObject)
        }
        return found
    }

    private func readPanel(_ view: NSView) -> [Element] {
        accessibilityElements(of: view).map(\.element)
    }

    /// Calls `accessibilityPerformPress` on the button with `title`: the method an accessibility
    /// press reaches.
    @discardableResult
    private func press(_ title: String, in view: NSView, file: StaticString = #filePath,
                       line: UInt = #line) throws -> Bool {
        let button = accessibilityElements(of: view).first {
            $0.element.role == NSAccessibility.Role.button.rawValue && $0.element.text == title
        }
        let object = try XCTUnwrap(button?.object, "No button " + title, file: file, line: line)
        return object.accessibilityPerformPress?() ?? false
    }

    private static let heading = "AXHeading"
    private static let staticText = NSAccessibility.Role.staticText.rawValue
    private static let button = NSAccessibility.Role.button.rawValue
    private static let placeholder = "Live answers appear here. Review a spoken question in the studio to get one."

    /// What PANEL.1 step 2 asks a person to read, in the tree's order. The window's title is
    /// checked elsewhere; whether the panel is readable on screen, in light and dark, stays an
    /// on-screen check.
    func testThePanelReadsAsPanelOneExpectsBeforeAnythingIsHeard() throws {
        let controller = AnswerPanelController()
        let view = try hostAccessiblePanel(makeWorkspace(), controller: controller)
        XCTAssertEqual(readPanel(view), [
            Element(role: Self.staticText, text: "Capture off", enabled: true, help: nil),
            Element(role: Self.heading, text: "Transcript", enabled: true, help: nil),
            Element(role: Self.staticText, text: "Nothing heard yet.", enabled: true, help: nil),
            Element(role: Self.heading, text: "Answer", enabled: true, help: nil),
            Element(role: Self.staticText, text: Self.placeholder, enabled: true, help: nil),
            Element(role: Self.button, text: "Review spoken question…", enabled: false,
                    help: "Open a review of the newest spoken question in the studio. Nothing is sent."),
            Element(role: Self.button, text: "Open studio", enabled: true, help: nil),
        ])
    }

    func testPressingOpenStudioBringsTheStudioForward() async throws {
        let workspace = makeWorkspace()
        workspace.page = .coding
        let controller = AnswerPanelController()
        let shown = MessageLog()
        controller.showStudio = {
            shown.append("studio")
        }
        let view = try hostAccessiblePanel(workspace, controller: controller)

        try press("Open studio", in: view)
        try await waitUntil {
            shown.messages == ["studio"]
        }
        // Only the studio comes forward: no review, and the studio stays on its page.
        XCTAssertNil(workspace.spokenReview)
        XCTAssertEqual(workspace.page, .coding)
        XCTAssertNotEqual(workspace.message, "Confirm that live assistance is authorized.")
    }

    func testPressingTheGreyedOutReviewButtonDoesNothing() async throws {
        let workspace = makeWorkspace()
        workspace.page = .coding
        let controller = AnswerPanelController()
        let shown = MessageLog()
        controller.showStudio = {
            shown.append("studio")
        }
        let view = try hostAccessiblePanel(workspace, controller: controller)

        try press("Review spoken question…", in: view)
        // Nothing to wait for: give a press time to arrive, then check nothing happened.
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(shown.messages, [], "The greyed-out button acted")
        XCTAssertNil(workspace.spokenReview)
        XCTAssertEqual(workspace.page, .coding)
        XCTAssertNotEqual(workspace.message, "Confirm that live assistance is authorized.")
    }

    func testPressingReviewOpensAReviewInTheStudioAndSendsNothing() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        workspace.page = .coding
        hear(workspace, "How would you design a URL shortener?")
        let controller = AnswerPanelController()
        let shown = MessageLog()
        controller.showStudio = {
            shown.append("studio")
        }
        let view = try hostAccessiblePanel(workspace, controller: controller)
        let help = "Open a review of the newest spoken question in the studio. Nothing is sent."
        let reviewButton = Element(role: Self.button, text: "Review spoken question…", enabled: true, help: help)
        try await waitUntil {
            self.readPanel(view).contains(reviewButton)
        }

        try press("Review spoken question…", in: view)
        try await waitUntil {
            shown.messages == ["studio"]
        }
        XCTAssertEqual(workspace.spokenReview?.question, "How would you design a URL shortener?")
        XCTAssertEqual(workspace.page, .live)
        let showReview = Element(role: Self.button, text: "Show review", enabled: true,
                                 help: "Show the open review in the studio. Nothing is sent.")
        try await waitUntil {
            self.readPanel(view).contains(showReview)
        }
        await finish(workspace)
        let requests = await engine.requests
        XCTAssertTrue(requests.isEmpty, "Pressing the panel's review button sent a request")
    }

    /// With text selection on, SwiftUI puts each line in its private AppKitTextInteractionView,
    /// which exposed only the line's text. Read in process, the tree gave an unfinished line
    /// without ", still being heard" (found 2026-12-09, macOS 27). Not yet checked with VoiceOver.
    func testAnUnfinishedLineIsReadAsStillBeingHeardAndKeepsItsTextSelectionView() throws {
        let workspace = makeWorkspace()
        hear(workspace, "How would you design a cache?")
        hear(workspace, "I would use a heap", from: TranscriptLine.microphone, final: false)
        let controller = AnswerPanelController()
        let view = try hostAccessiblePanel(workspace, controller: controller)
        // The whole tree, so a second element for a line, without the state, would fail too.
        XCTAssertEqual(readPanel(view), [
            Element(role: Self.staticText, text: "Capture off", enabled: true, help: nil),
            Element(role: Self.heading, text: "Transcript", enabled: true, help: nil),
            Element(role: Self.staticText, text: "System audio: How would you design a cache?", enabled: true,
                    help: nil),
            Element(role: Self.staticText, text: "Microphone: I would use a heap, still being heard", enabled: true,
                    help: nil),
            Element(role: Self.heading, text: "Answer", enabled: true, help: nil),
            Element(role: Self.staticText, text: Self.placeholder, enabled: true, help: nil),
            Element(role: Self.button, text: "Review spoken question…", enabled: false,
                    help: "Open a review of the newest spoken question in the studio. Nothing is sent."),
            Element(role: Self.button, text: "Open studio", enabled: true, help: nil),
        ])
        // SwiftUI's own name for the view that makes text selectable, seen on macOS 27. If a
        // later macOS renames it, this fails and needs the new name, not a weaker check.
        let selectable = view.subviews.filter { String(describing: type(of: $0)) == "AppKitTextInteractionView" }
        XCTAssertEqual(selectable.count, 2, "The transcript lines lost SwiftUI's text-selection view")
    }

    /// The action bar's background reaches this far above its top button: 12 points of padding
    /// and a 1-point hairline.
    private static let actionBarReach: CGFloat = 13
    /// The panel's margin around its content.
    private static let margin: CGFloat = 16

    /// Two lines of the transcript's 12-point text: each is a little over 14 points.
    private static let twoLinesOfTranscript: CGFloat = 28

    private static let longLine = "How would you design a rate limiter for an API that serves many clients at once?"
    /// The four lines the crowded panel shows: two of the interviewer's, then two of the user's
    /// answer, the newest still being heard.
    private static let allLines = [2, 3].map { "System audio: \($0). " + longLine }
        + ["Microphone: 1. " + longLine, "Microphone: " + longLine + ", still being heard"]
    /// The two a compact panel shows: the question line and the newest line.
    private static let compactLines = [allLines[1], allLines[3]]

    /// The panel at its fullest: three long questions and two long lines of the user's answer,
    /// the newest still being heard, and a cancelled answer with its unfinished note, offscreen
    /// with its accessibility tree turned on.
    private func hostCrowdedPanel() async throws -> NSView {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        for number in 1...3 {
            hear(workspace, "\(number). " + Self.longLine)
        }
        hear(workspace, "1. " + Self.longLine, from: TranscriptLine.microphone)
        hear(workspace, Self.longLine, from: TranscriptLine.microphone, final: false)
        workspace.ask("What is a queue?", as: .technical, page: .live)
        try await waitUntil { await engine.isHolding() }
        workspace.cancelAnswer()
        await engine.releaseAll()
        await finish(workspace)
        XCTAssertTrue(state(workspace).unfinished, "The setup did not leave an unfinished answer")
        return try hostAccessiblePanel(workspace, controller: AnswerPanelController())
    }

    /// Makes the panel 300 points wide, where the action bar's buttons sit one above the other,
    /// and `height` tall. Then checks, from the frames the accessibility tree gives, that the
    /// panel reads `lines`, that its newest system-audio line, the one most likely to hold the
    /// question, is at least `questionLineHeight` tall and the answer at least `answerHeight`, and
    /// that the status, the answer's heading, the answer and its unfinished note all lie above the
    /// action bar, the note by the panel's margin. Nothing is drawn on screen or captured.
    private func assertTheAnswerStaysAboveTheButtons(in view: NSView, height: CGFloat, lines: [String],
                                                     questionLineHeight: CGFloat = 0, answerHeight: CGFloat,
                                                     file: StaticString = #filePath,
                                                     line: UInt = #line) async throws {
        let panel = try XCTUnwrap(view.window, file: file, line: line)
        panel.setContentSize(NSSize(width: 300, height: height))
        try await waitUntil({
            let read = self.readPanel(view).map(\.text).filter {
                $0.hasPrefix("System audio:") || $0.hasPrefix("Microphone:")
            }
            return read == lines
        }, file: file, line: line)

        let elements = accessibilityElements(of: view)
        func frame(_ role: String, _ text: String? = nil) throws -> NSRect {
            let match = elements.first { $0.element.role == role && (text == nil || $0.element.text == text) }
            let object = try XCTUnwrap(match?.object, "No \(role) \(text ?? "")", file: file, line: line)
            return try XCTUnwrap(object.accessibilityFrame?(), "No frame for \(role) \(text ?? "")",
                                 file: file, line: line)
        }
        // Screen coordinates: y grows upwards.
        let content = panel.convertToScreen(view.convert(view.bounds, to: nil))
        let review = try frame(Self.button, "Review spoken question…")
        let studio = try frame(Self.button, "Open studio")
        let barTop = max(review.maxY, studio.maxY) + Self.actionBarReach
        let status = try frame(Self.staticText, "Capture off")
        let heading = try frame(Self.heading, "Answer")
        let note = try frame(Self.staticText, "This answer stopped before it finished. The studio says why.")
        let answer = try frame(NSAccessibility.Role.scrollArea.rawValue)
        let questionText = try XCTUnwrap(lines.last { $0.hasPrefix("System audio:") }, file: file, line: line)
        let question = try frame(Self.staticText, questionText)
        let report = "At \(height) points: content \(content), status \(status), question line \(question), "
            + "heading \(heading), answer \(answer), note \(note), review \(review), studio \(studio)"

        XCTAssertLessThanOrEqual(status.maxY, content.maxY + 0.5, "The status is above the window. " + report,
                                 file: file, line: line)
        XCTAssertGreaterThanOrEqual(min(review.minY, studio.minY), content.minY - 0.5,
                                    "A button is below the window. " + report, file: file, line: line)
        XCTAssertGreaterThanOrEqual(heading.minY, barTop - 0.5, "The answer's heading is under the bar. " + report,
                                    file: file, line: line)
        XCTAssertGreaterThanOrEqual(answer.minY, barTop - 0.5, "The answer is under the bar. " + report,
                                    file: file, line: line)
        XCTAssertGreaterThanOrEqual(question.height, questionLineHeight - 0.5,
                                    "The question line is shorter than it should be. " + report, file: file, line: line)
        XCTAssertGreaterThanOrEqual(answer.height, answerHeight - 0.5,
                                    "The answer is shorter than its least height. " + report, file: file, line: line)
        XCTAssertGreaterThanOrEqual(note.minY, barTop + Self.margin - 0.5,
                                    "The unfinished note is under the bar or its margin. " + report,
                                    file: file, line: line)
    }

    /// At the least size the window allows, a compact panel reads only the question line and the
    /// newest line, gives the question two lines of text although the user's own speech is newer,
    /// and keeps the answer, about two lines at least, above the buttons. Found 2026-12-10 in review:
    /// at the old least height, 220 points, the answer lay under the buttons; at 340, this test
    /// found the unfinished note 2 points under them.
    func testAtItsLeastSizeThePanelKeepsTheAnswerAboveTheButtons() async throws {
        let view = try await hostCrowdedPanel()
        let panel = try XCTUnwrap(view.window)
        XCTAssertEqual(panel.contentMinSize, NSSize(width: 300, height: AnswerPanelView.minimumHeight))
        try await assertTheAnswerStaysAboveTheButtons(in: view, height: AnswerPanelView.minimumHeight,
                                                      lines: Self.compactLines,
                                                      questionLineHeight: Self.twoLinesOfTranscript, answerHeight: 44)
    }

    /// Either side of the height where all four lines come back, and above it, the answer stays
    /// above the buttons, and with all four lines it keeps about three lines: the lines give up
    /// height before the answer does. Found 2026-12-10 in review: the answer's least height had
    /// dropped to about two lines in the full layout too.
    func testFromTheCompactBoundaryUpThePanelKeepsTheAnswerAboveTheButtons() async throws {
        let view = try await hostCrowdedPanel()
        let boundary = AnswerPanelView.compactHeight
        try await assertTheAnswerStaysAboveTheButtons(in: view, height: boundary - 1,
                                                      lines: Self.compactLines, answerHeight: 44)
        for height in [boundary, boundary + 20, boundary + 100] {
            try await assertTheAnswerStaysAboveTheButtons(in: view, height: height, lines: Self.allLines,
                                                          answerHeight: 64)
        }
    }

    // MARK: Wiring

    private var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    /// A source check, not a behaviour test: the app's SwiftUI scene cannot be hosted in a
    /// test. Without these lines the panel would not open, or would stay open after the
    /// studio closed and ended the session.
    func testTheStudioOpensAndClosesThePanel() throws {
        let file = root.appendingPathComponent("Sources/NexusDesktop/NexusApp.swift")
        let app = try String(contentsOf: file, encoding: .utf8)
        let studio = "StudioWindow(answerPanel: delegate.answerPanel, presenter: delegate.studioPresenter)"
        XCTAssertTrue(app.contains(studio), "The studio does not close the panel")
        XCTAssertTrue(app.contains("delegate.answerPanel.show(for: studio)"), "Nothing opens the panel")
        XCTAssertTrue(app.contains("panel?.showStudio = {"), "The panel's buttons cannot bring the studio forward")
    }

    /// A source check: ⌘↩ answers the spoken question in the studio's review card. A shortcut in
    /// the panel could answer from a window that does not show what is sent (DESK-R1).
    func testThePanelBindsNoKeyboardShortcut() throws {
        let file = root.appendingPathComponent("Sources/NexusDesktop/AnswerPanel.swift")
        let panel = try String(contentsOf: file, encoding: .utf8)
        XCTAssertFalse(panel.contains("keyboardShortcut"))
        XCTAssertFalse(panel.contains("answerSpokenQuestion"), "The panel must not send a spoken question")
    }

    // MARK: On screen (opt-in)

    private func requireOnScreenOptIn() throws {
        guard ProcessInfo.processInfo.environment["NEXUS_RENDER_STUDIO"] == "1" else {
            throw XCTSkip("Opt in with NEXUS_RENDER_STUDIO=1 in a graphical macOS session.")
        }
    }

    /// A controller that keeps the panel's frame under a new name in the test runner's defaults.
    /// The saved frame is removed after the test. Every test run shares those defaults, so the
    /// name starts with the runner's process ID: frames left by runs that have exited without
    /// their teardown are removed first, and those of runs still going are kept.
    private func makeControllerWithItsOwnFrameName() -> AnswerPanelController {
        let prefix = "NSWindow Frame NEXUS AI Answer Panel test "
        for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix(prefix) {
            let owner = key.dropFirst(prefix.count).split(separator: " ").first.flatMap { pid_t($0) }
            if let owner, kill(owner, 0) == 0 || errno == EPERM {
                continue
            }
            UserDefaults.standard.removeObject(forKey: key)
        }
        let name = "NEXUS AI Answer Panel test \(ProcessInfo.processInfo.processIdentifier) " + UUID().uuidString
        addTeardownBlock {
            UserDefaults.standard.removeObject(forKey: "NSWindow Frame " + name)
        }
        return AnswerPanelController(savedFrameName: name)
    }

    /// The window server's entry for `window` among the windows on screen, once it appears.
    /// Number, layer, owner and bounds are reported without Screen Recording permission.
    private func onScreenEntry(for window: NSWindow) async throws -> [String: Any] {
        var entry: [String: Any]?
        try await waitUntil {
            let listed = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
            entry = listed.first { ($0[kCGWindowNumber as String] as? Int) == window.windowNumber }
            return entry != nil
        }
        return try XCTUnwrap(entry, "The window server does not list the window on screen")
    }

    /// The window's size as the window server reports it.
    private func onScreenSize(of window: NSWindow) async throws -> CGSize {
        let entry = try await onScreenEntry(for: window)
        let bounds = try XCTUnwrap(entry[kCGWindowBounds as String] as? NSDictionary)
        return try XCTUnwrap(CGRect(dictionaryRepresentation: bounds)).size
    }

    private func assertFrame(_ frame: NSRect, equals expected: NSRect, _ message: String,
                             file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(frame.minX, expected.minX, accuracy: 1, message, file: file, line: line)
        XCTAssertEqual(frame.minY, expected.minY, accuracy: 1, message, file: file, line: line)
        XCTAssertEqual(frame.width, expected.width, accuracy: 1, message, file: file, line: line)
        XCTAssertEqual(frame.height, expected.height, accuracy: 1, message, file: file, line: line)
    }

    /// Opens the panel as Session > Show Answer Panel does and asks the window server about it.
    /// It covers part of PANEL.1: on first use the panel opens at its default size, centred
    /// across the screen (step 2), at the floating level and not as the key window (step 3).
    /// The rest of PANEL.1 stays on screen, including real clicks (steps 3 and 4), other desktops
    /// (step 5) and reading the panel (steps 2 and 8).
    ///
    /// It cannot see activation. In the test runner, which keeps its default activation policy,
    /// `NSApp.activate` left the app inactive when tried on 2026-12-09, so a version of `show`
    /// that activates the app passed this test too.
    func testOnScreenThePanelOpensCentredFloatingAndNotKey() async throws {
        try requireOnScreenOptIn()
        let workspace = makeWorkspace()
        let controller = makeControllerWithItsOwnFrameName()
        controller.show(for: workspace)
        let panel = try XCTUnwrap(controller.panel)
        defer {
            panel.close()
        }
        XCTAssertTrue(panel.isVisible)
        XCTAssertEqual(panel.frameAutosaveName, controller.savedFrameName)
        XCTAssertEqual(panel.contentRect(forFrameRect: panel.frame).size, NSSize(width: 360, height: 440),
                       "First use did not open at the default size")
        let screen = try XCTUnwrap(panel.screen)
        XCTAssertEqual(panel.frame.midX, screen.visibleFrame.midX, accuracy: 1, "First use did not centre the panel")
        XCTAssertTrue(screen.visibleFrame.contains(panel.frame), "The panel opened partly off screen")

        let entry = try await onScreenEntry(for: panel)
        XCTAssertEqual(entry[kCGWindowLayer as String] as? Int, Int(CGWindowLevelForKey(.floatingWindow)),
                       "The window server does not float the panel above other apps' windows")
        XCTAssertEqual(entry[kCGWindowOwnerPID as String] as? Int, Int(ProcessInfo.processInfo.processIdentifier))
        // Give a change of key window, if anything asked for one, time to arrive.
        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertFalse(panel.isKeyWindow, "Opening the panel made it the key window")
    }

    /// Moves and resizes the panel, then reopens it after closing it, and with a second controller
    /// in the same process, standing in for a relaunch. Of what it covers, two parts stay on
    /// screen: a real drag goes through the window server (PANEL.1 step 6), and whether the frame
    /// survives a real quit and relaunch is PANEL.6 step 8.
    func testOnScreenAMovedPanelReopensWhereItWasLeft() async throws {
        try requireOnScreenOptIn()
        let workspace = makeWorkspace()
        let first = makeControllerWithItsOwnFrameName()
        first.show(for: workspace)
        let panel = try XCTUnwrap(first.panel)
        defer {
            panel.close()
        }
        // Centred across and low: Stage Manager pushes windows out of the strip it keeps at one side.
        let visible = try XCTUnwrap(panel.screen).visibleFrame
        // Taller than the panel's least size with its title bar, so macOS takes it as given.
        let moved = NSRect(x: visible.midX - 210, y: visible.minY + 60, width: 420, height: 460)
        panel.setFrame(moved, display: true)
        assertFrame(panel.frame, equals: moved, "macOS did not take the test's frame")
        // Wait until the new size is saved. The saved text is "x y width height", then the screen.
        let key = "NSWindow Frame " + first.savedFrameName
        try await waitUntil {
            let saved = UserDefaults.standard.string(forKey: key) ?? ""
            let numbers = saved.split(separator: " ").compactMap { Double($0) }
            return numbers.count >= 4 && numbers[2] == moved.width && numbers[3] == moved.height
        }

        first.close()
        XCTAssertFalse(panel.isVisible, "The panel did not close")
        first.show(for: workspace)
        XCTAssertTrue(first.panel === panel)
        assertFrame(panel.frame, equals: moved, "Reopening after closing moved the panel")

        // Stand-in for quitting: the old panel gives up the name, which only one window may use.
        first.close()
        panel.setFrameAutosaveName("")
        let second = AnswerPanelController(savedFrameName: first.savedFrameName)
        second.show(for: workspace)
        let reopened = try XCTUnwrap(second.panel)
        defer {
            reopened.close()
        }
        XCTAssertFalse(reopened === panel)
        assertFrame(reopened.frame, equals: moved, "A second controller did not restore the saved frame")
        XCTAssertEqual(reopened.frameAutosaveName, first.savedFrameName,
                       "The reopened panel stopped saving its frame")
        let size = try await onScreenSize(of: reopened)
        XCTAssertEqual(size.width, moved.width, accuracy: 1)
        XCTAssertEqual(size.height, moved.height, accuracy: 1)
    }

    /// Puts the panel on screen and asks the window server whether other apps may capture it.
    /// It needs a graphical session; it does not need Screen Recording permission.
    func testOnScreenTheWindowServerReportsThePanelAsCapturable() throws {
        try requireOnScreenOptIn()
        let workspace = makeWorkspace()
        let panel = AnswerPanelController().prepare(for: workspace)
        panel.setFrame(NSRect(x: 120, y: 120, width: 360, height: 440), display: true)
        panel.orderFront(nil)
        defer {
            panel.close()
        }
        // `.optionAll`, filtered by number: `.optionIncludingWindow` on its own listed nothing.
        let number = panel.windowNumber
        let all = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
        let listed = all.first { ($0[kCGWindowNumber as String] as? Int) == number }
        let entry = try XCTUnwrap(listed, "The window server does not list the panel")
        let state = try XCTUnwrap(entry[kCGWindowSharingState as String] as? UInt32)
        XCTAssertNotEqual(state, CGWindowSharingType.none.rawValue, "Other apps cannot capture the panel")
    }

    /// Renders the panel with a transcript and a Live answer, in light and dark. With
    /// NEXUS_RENDER_DIRECTORY set, it writes the images there for a person to look at. The image
    /// is drawn in process, so it can differ from the window on screen; StudioScreenshotTests
    /// captures the real window. Whether the text is readable is a person's judgement.
    func testOnScreenThePanelRendersInLightAndDark() async throws {
        try requireOnScreenOptIn()
        let workspace = makeWorkspace()
        workspace.authorized = true
        hear(workspace, "Thanks for joining.")
        hear(workspace, "How would you design a URL shortener?")
        hear(workspace, "I would start with the write path", from: TranscriptLine.microphone, final: false)
        workspace.ask("What is a URL shortener?", as: .technical, page: .live)
        await finish(workspace)
        let panel = AnswerPanelController().prepare(for: workspace)
        panel.setFrame(NSRect(x: 140, y: 140, width: 360, height: 440), display: true)
        panel.orderFront(nil)
        defer {
            panel.close()
        }
        let destination = ProcessInfo.processInfo.environment["NEXUS_RENDER_DIRECTORY"].map {
            URL(fileURLWithPath: $0, isDirectory: true)
        }
        if let destination {
            try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        }
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            panel.appearance = NSAppearance(named: appearance)
            try await Task.sleep(nanoseconds: 350_000_000)
            // The frame view, so the window's own background is in the image.
            let view = try XCTUnwrap(panel.contentView?.superview)
            view.layoutSubtreeIfNeeded()
            panel.displayIfNeeded()
            let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
            XCTAssertGreaterThan(png.count, 10_000, "Empty render in " + name)
            if let destination {
                try png.write(to: destination.appendingPathComponent("answer-panel-\(name).png"), options: .atomic)
            }
        }
    }
}
