// Copyright (c) 2026 Vineet Bhatt
//
// Closing the studio window asks first when the session has work (DESK-24).
// Mocked: `WorkspaceTestCase` supplies a temporary vault, fake engine, fake runner and fake
// key store (see TestDoubles.swift). `RecordingWindowDelegate` stands in for the delegate
// SwiftUI installs, and `ExitAnswers` answers the question. The windows are real but never
// shown on screen. Whether SwiftUI's own window delegate behaves the same can only be
// checked in the running app.
import AppKit
import SwiftUI
import XCTest
@testable import NexusDesktop

@MainActor
final class StudioCloseGuardTests: WorkspaceTestCase {
    /// A window that is never shown, and is kept after closing so the test can inspect it.
    private func makeWindow() -> NSWindow {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 580),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        return window
    }

    private func installedGuard(_ window: NSWindow) throws -> StudioCloseGuard {
        try XCTUnwrap(window.delegate as? StudioCloseGuard, "The close guard is not installed")
    }

    // MARK: The guard

    func testTheGuardAsksFirstThenLetsTheWindowsDelegateDecide() throws {
        let window = makeWindow()
        let recorder = RecordingWindowDelegate()
        window.delegate = recorder
        let log = MessageLog()
        let allow = Flag(false)
        let view = StudioCloseView(onClose: { log.append("closed") }, shouldClose: {
            log.append("asked")
            return allow.value
        })
        try XCTUnwrap(window.contentView).addSubview(view)
        let closeGuard = try installedGuard(window)
        XCTAssertTrue(closeGuard.original === recorder)

        // Refused: the window's own delegate is not even asked.
        window.performClose(nil)
        XCTAssertEqual(log.messages, ["asked"])
        XCTAssertEqual(recorder.calls, [])

        // Agreed, but the window's own delegate keeps its say.
        allow.value = true
        recorder.allowsClose = false
        window.performClose(nil)
        XCTAssertEqual(log.messages, ["asked", "asked"])
        XCTAssertEqual(recorder.calls, ["shouldClose"])

        // Other delegate messages still reach it.
        window.setContentSize(NSSize(width: 800, height: 600))
        XCTAssertEqual(recorder.calls, ["shouldClose", "didResize"])
        XCTAssertFalse(closeGuard.responds(to: #selector(NSWindowDelegate.windowDidMiniaturize(_:))))

        recorder.allowsClose = true
        window.performClose(nil)
        XCTAssertEqual(recorder.calls, ["shouldClose", "didResize", "shouldClose", "willClose"])
        XCTAssertEqual(log.messages, ["asked", "asked", "asked", "closed"])
    }

    /// The window holds its delegate weakly. If the guard did too, a freed original would make
    /// the window's next delegate message crash the app.
    func testTheGuardKeepsTheWindowsDelegateAlive() throws {
        let window = makeWindow()
        let view = StudioCloseView(onClose: {})
        var recorder: RecordingWindowDelegate? = RecordingWindowDelegate()
        // Drain the references AppKit hands back autoreleased, so that afterwards only the
        // guard can be keeping the delegate alive.
        try autoreleasepool {
            window.delegate = recorder
            try XCTUnwrap(window.contentView).addSubview(view)
        }
        recorder = nil
        window.setContentSize(NSSize(width: 800, height: 600))
        window.close()
        let original = try installedGuard(window).original as? RecordingWindowDelegate
        XCTAssertEqual(original?.calls, ["didResize", "willClose"])
    }

    func testTwoGuardsInOneWindowAskOnce() throws {
        let window = makeWindow()
        let recorder = RecordingWindowDelegate()
        window.delegate = recorder
        let log = MessageLog()
        let first = StudioCloseView(onClose: {}, shouldClose: {
            log.append("first")
            return true
        })
        let second = StudioCloseView(onClose: {}, shouldClose: {
            log.append("second")
            return true
        })
        let content = try XCTUnwrap(window.contentView)
        content.addSubview(first)
        content.addSubview(second)
        XCTAssertTrue(try installedGuard(window).original === recorder, "One guard wraps the other")
        window.performClose(nil)
        XCTAssertEqual(log.messages, ["second"])
        XCTAssertEqual(recorder.calls, ["shouldClose", "willClose"])
    }

    func testAReplacedDelegateIsGuardedAgainWhenTheWindowBecomesKey() throws {
        let window = makeWindow()
        let first = RecordingWindowDelegate()
        window.delegate = first
        let view = StudioCloseView(onClose: {})
        try XCTUnwrap(window.contentView).addSubview(view)
        XCTAssertTrue(try installedGuard(window).original === first)
        let replacement = RecordingWindowDelegate()
        window.delegate = replacement
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        XCTAssertTrue(try installedGuard(window).original === replacement)
    }

    func testMovingTheViewGivesTheFirstWindowItsDelegateBack() throws {
        let first = makeWindow()
        let second = makeWindow()
        let firstRecorder = RecordingWindowDelegate()
        let secondRecorder = RecordingWindowDelegate()
        first.delegate = firstRecorder
        second.delegate = secondRecorder
        let log = MessageLog()
        let view = StudioCloseView(onClose: { log.append("closed") }, shouldClose: {
            log.append("asked")
            return true
        })
        try XCTUnwrap(first.contentView).addSubview(view)
        try XCTUnwrap(second.contentView).addSubview(view)
        XCTAssertTrue(first.delegate === firstRecorder, "The first window lost its own delegate")
        XCTAssertTrue(try installedGuard(second).original === secondRecorder)
        first.performClose(nil)
        XCTAssertEqual(log.messages, [], "The former window still asks or ends the session")
        XCTAssertEqual(firstRecorder.calls, ["shouldClose", "willClose"])
    }

    /// When SwiftUI updates the representable, the newest question is asked, and a delegate
    /// replaced since is guarded again.
    func testAnUpdateUsesTheNewestQuestionAndGuardsAgain() throws {
        let log = MessageLog()
        let window = makeWindow()
        let host = NSHostingView(rootView: StudioCloseObserver(onClose: {}, shouldClose: {
            log.append("old")
            return false
        }))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        host.rootView = StudioCloseObserver(onClose: {}, shouldClose: {
            log.append("new")
            return false
        })
        host.layoutSubtreeIfNeeded()
        window.performClose(nil)
        XCTAssertEqual(log.messages, ["new"])

        let replacement = RecordingWindowDelegate()
        window.delegate = replacement
        host.rootView = StudioCloseObserver(onClose: {}, shouldClose: { false })
        host.layoutSubtreeIfNeeded()
        XCTAssertTrue(try installedGuard(window).original === replacement)
    }

    // MARK: The studio window

    private func hostStudio(_ workspace: Workspace) -> NSWindow {
        let window = makeWindow()
        let host = NSHostingView(rootView: StudioWindow().environmentObject(workspace))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        return window
    }

    func testClosingTheStudioWithWorkAsksAndKeepsTheWorkUntilConfirmed() throws {
        let answers = ExitAnswers(false)
        let workspace = makeWorkspace(confirmExit: answers.ask)
        let window = hostStudio(workspace)
        workspace.question = "Synthetic question"
        workspace.draftCode = "print(1)"
        let closeButton = try XCTUnwrap(window.standardWindowButton(.closeButton))

        closeButton.performClick(nil)
        XCTAssertEqual(answers.asked, [.closeWindow])
        XCTAssertEqual(workspace.question, "Synthetic question")
        XCTAssertEqual(workspace.draftCode, "print(1)")
        XCTAssertNotEqual(workspace.message, "Session ended.")

        answers.answer = true
        closeButton.performClick(nil)
        XCTAssertEqual(answers.asked, [.closeWindow, .closeWindow])
        XCTAssertTrue(workspace.question.isEmpty)
        XCTAssertTrue(workspace.draftCode.isEmpty)
        XCTAssertEqual(workspace.message, "Session ended.")
    }

    func testClosingTheStudioWithoutWorkDoesNotAsk() throws {
        // The default question fails the test if it is asked.
        let workspace = makeWorkspace()
        let window = hostStudio(workspace)
        try XCTUnwrap(window.standardWindowButton(.closeButton)).performClick(nil)
        XCTAssertEqual(workspace.message, "Session ended.")
    }

    /// Confirming a close that quits the app asks once, not again for the quit.
    func testClosingTheLastWindowThenQuittingAsksOnce() {
        let answers = ExitAnswers(true)
        let workspace = makeWorkspace(confirmExit: answers.ask)
        let window = hostStudio(workspace)
        workspace.question = "Synthetic question"
        window.performClose(nil)
        XCTAssertEqual(answers.asked, [.closeWindow])

        let lifecycle = AppLifecycle()
        lifecycle.studio = workspace
        XCTAssertEqual(lifecycle.applicationShouldTerminate(NSApplication.shared), .terminateNow)
        XCTAssertEqual(answers.asked, [.closeWindow])
    }

    /// `NSWindow.close()` is not a user's close, so it never asks; it still ends the session.
    func testAProgrammaticCloseNeverAsks() {
        let workspace = makeWorkspace()
        let window = hostStudio(workspace)
        workspace.question = "Synthetic question"
        window.close()
        XCTAssertTrue(workspace.question.isEmpty)
    }
}
