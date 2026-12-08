// Copyright (c) 2026 Vineet Bhatt
//
// The floating answer panel: its window settings, the no-concealment rule, and how closing it
// or closing the studio affects the session (DESK-23, DESK-24).
// Mocked: `WorkspaceTestCase` supplies a temporary vault, fake engine, fake runner and fake
// key store (see TestDoubles.swift). Speech is fed straight to the capture controller, so no
// microphone, recognizer, model or network is used. The windows are real but never shown on
// screen, except in the opt-in tests at the end, which put the panel on screen.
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
        XCTAssertTrue(app.contains("StudioWindow(answerPanel: delegate.answerPanel)"),
                      "The studio does not close the panel")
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

    /// Puts the panel on screen and asks the window server whether other apps may capture it.
    /// It needs a graphical session; it does not need Screen Recording permission.
    func testOnScreenTheWindowServerReportsThePanelAsCapturable() throws {
        guard ProcessInfo.processInfo.environment["NEXUS_RENDER_STUDIO"] == "1" else {
            throw XCTSkip("Opt in with NEXUS_RENDER_STUDIO=1 in a graphical macOS session.")
        }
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
    /// is drawn in process, which leaves out glass effects, so the capture indicator's capsule
    /// and its contrast can only be judged on screen.
    func testOnScreenThePanelRendersInLightAndDark() async throws {
        guard ProcessInfo.processInfo.environment["NEXUS_RENDER_STUDIO"] == "1" else {
            throw XCTSkip("Opt in with NEXUS_RENDER_STUDIO=1 in a graphical macOS session.")
        }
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
