// Copyright (c) 2026 Vineet Bhatt
//
// Session lifecycle tests: what navigation keeps, and what ending the session clears,
// including ending it by closing the studio window (DESK-23).
// Mocked: `WorkspaceTestCase` supplies a temporary vault, fake engine, fake runner and fake
// key store (see TestDoubles.swift). The windows are real but never shown on screen.
import AppKit
import SwiftUI
import XCTest
@testable import NexusDesktop

@MainActor
final class StudioLifecycleTests: WorkspaceTestCase {
    func testDraftsAndCaptureChoicesSurviveNavigationAndResetAtEnd() {
        let workspace = makeWorkspace()
        workspace.page = .coding
        workspace.problem = "Find a shortest path"
        workspace.page = .live
        workspace.includeSystemAudio = true
        workspace.speechLocale = .hindi
        workspace.captureRegion = .right
        workspace.page = .dashboard
        workspace.page = .coding
        XCTAssertEqual(workspace.problem, "Find a shortest path")
        workspace.page = .live
        XCTAssertTrue(workspace.includeSystemAudio)
        XCTAssertEqual(workspace.captureRegion, .right)
        XCTAssertEqual(workspace.speechLocale, .hindi)
        workspace.end()
        XCTAssertTrue(workspace.problem.isEmpty)
        XCTAssertFalse(workspace.includeSystemAudio)
        XCTAssertEqual(workspace.speechLocale, .automatic)
        XCTAssertEqual(workspace.captureRegion, .full)
    }

    // MARK: Closing the studio window (DESK-23)

    /// A window that is never shown, and is kept after closing so the test can inspect it.
    private func makeWindow() -> NSWindow {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 580),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        return window
    }

    func testClosingOtherWindowKeepsSessionAndClosingStudioEndsIt() {
        let workspace = makeWorkspace()
        let studioWindow = makeWindow()
        let secondary = makeWindow()
        studioWindow.contentView = StudioCloseView(onClose: workspace.end)
        workspace.question = "Synthetic question"
        workspace.authorized = true
        secondary.close()
        XCTAssertEqual(workspace.question, "Synthetic question")
        studioWindow.close()
        XCTAssertTrue(workspace.question.isEmpty)
        XCTAssertFalse(workspace.authorized)
        XCTAssertEqual(workspace.message, "Session ended.")
    }

    /// The studio view itself installs the observer, so the window that shows it ends the
    /// session when it closes, wherever the scene puts it.
    func testClosingTheWindowShowingTheStudioEndsTheSession() {
        let workspace = makeWorkspace()
        let window = makeWindow()
        let host = NSHostingView(rootView: StudioWindow().environmentObject(workspace))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        workspace.question = "Synthetic question"
        workspace.draftCode = "print(1)"
        window.close()
        XCTAssertTrue(workspace.question.isEmpty, "Closing the studio window did not end the session")
        XCTAssertTrue(workspace.draftCode.isEmpty)
        XCTAssertEqual(workspace.message, "Session ended.")
    }

    /// Moved to another window, the view stops watching the first one.
    func testTheObserverFollowsItsViewToAnotherWindow() throws {
        let closes = MessageLog()
        let first = makeWindow()
        let second = makeWindow()
        let view = StudioCloseView { closes.append("closed") }
        view.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        try XCTUnwrap(first.contentView).addSubview(view)
        try XCTUnwrap(second.contentView).addSubview(view)
        XCTAssertNil(view.hitTest(NSPoint(x: 50, y: 50)), "The observer would block clicks")
        first.close()
        XCTAssertEqual(closes.messages, [], "Closing the view's former window ended the session")
        second.close()
        XCTAssertEqual(closes.messages, ["closed"])
    }

    /// When SwiftUI updates the representable, the newest close action is the one that runs.
    func testTheNewestCloseActionRuns() {
        let calls = MessageLog()
        let window = makeWindow()
        let host = NSHostingView(rootView: StudioCloseObserver { calls.append("old") })
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        host.rootView = StudioCloseObserver { calls.append("new") }
        host.layoutSubtreeIfNeeded()
        window.close()
        XCTAssertEqual(calls.messages, ["new"])
    }
}
