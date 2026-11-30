// Copyright (c) 2026 Vineet Bhatt
import AppKit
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

    func testClosingOtherWindowKeepsSessionAndClosingStudioEndsIt() {
        let workspace = makeWorkspace()
        _ = NSApplication.shared
        let studioWindow = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 220, height: 160),
                                    styleMask: [.titled, .closable], backing: .buffered, defer: false)
        let secondary = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        studioWindow.isReleasedWhenClosed = false
        secondary.isReleasedWhenClosed = false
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
}
