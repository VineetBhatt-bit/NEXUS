// Copyright (c) 2026 Vineet Bhatt
//
// The floating answer panel: its window settings, the no-concealment rule, and how closing it
// or closing the studio affects the session (DESK-23, DESK-24).
// Mocked: `WorkspaceTestCase` supplies a temporary vault, fake engine, fake runner and fake
// key store (see TestDoubles.swift). The windows are real but never shown on screen, except in
// the opt-in test at the end, which puts the panel on screen to read what the window server
// reports for it.
import AppKit
import CoreGraphics
import SwiftUI
import XCTest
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

    func testThePanelAndTheWorkspaceAreReleased() async throws {
        weak var weakWorkspace: Workspace?
        weak var weakPanel: NSPanel?
        do {
            let workspace = makeWorkspace()
            weakWorkspace = workspace
            let controller = AnswerPanelController()
            weakPanel = controller.prepare(for: workspace)
            controller.close()
            workspace.end()
        }
        try await waitUntil {
            weakWorkspace == nil && weakPanel == nil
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
        XCTAssertTrue(app.contains("StudioWindow(answerPanel: delegate.answerPanel)"),
                      "The studio does not close the panel")
        XCTAssertTrue(app.contains("delegate.answerPanel.show(for: studio)"), "Nothing opens the panel")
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
}
