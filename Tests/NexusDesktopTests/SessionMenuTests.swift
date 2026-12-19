// Copyright (c) 2026 Vineet Bhatt
//
// The Session menu brings the studio forward before it acts (DESK-25). Mocked: `WorkspaceTestCase`
// supplies a temporary vault, a fake engine and a fake capture service, and the step that brings
// the studio forward is a recording closure, so no window is shown, moved or activated. Whether
// the real studio comes back from the Dock, from another Space or from a hidden app stays an
// on-screen check.
import AppKit
import XCTest
@testable import NexusDesktop

@MainActor
final class SessionMenuTests: WorkspaceTestCase {
    func testOpenLiveSessionBringsTheStudioForwardBeforeChangingThePage() {
        let workspace = makeWorkspace()
        let log = MessageLog()
        let menu = SessionMenu(studio: workspace, presentStudio: {
            log.append("presented on " + workspace.page.rawValue)
        })
        XCTAssertEqual(workspace.page, .dashboard)

        menu.openLiveSession()
        XCTAssertEqual(log.messages, ["presented on Dashboard"],
                       "The studio was not brought forward once, before the page changed")
        XCTAssertEqual(workspace.page, .live)
    }

    func testEndSessionBringsTheStudioForwardBeforeAsking() {
        let workspace = makeWorkspace()
        workspace.question = "Live question"
        let log = MessageLog()
        let menu = SessionMenu(studio: workspace, presentStudio: {
            log.append(workspace.confirmingEnd ? "presented while asking" : "presented before asking")
        })

        menu.endSession()
        XCTAssertEqual(log.messages, ["presented before asking"],
                       "The studio was not brought forward once, before the question")
        XCTAssertTrue(workspace.confirmingEnd, "End Session… did not ask")
        XCTAssertEqual(workspace.question, "Live question", "Asking ended the session")
    }

    /// With no studio window, the presenter opens the studio scene. A window that was closed is
    /// not reused, because its scene may be gone; it is neither shown nor ordered in. Only these
    /// paths are tested: restoring and ordering a real window front would show it on screen.
    func testWithoutAStudioWindowThePresenterOpensTheScene() {
        _ = NSApplication.shared
        let presenter = StudioPresenter()
        var opened = 0
        presenter.openStudio = {
            opened += 1
        }
        presenter.present()
        XCTAssertEqual(opened, 1, "No window, and the studio was not opened")

        let closed = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
                              styleMask: [.titled], backing: .buffered, defer: true)
        closed.isReleasedWhenClosed = false
        presenter.window = closed
        presenter.present()
        XCTAssertEqual(opened, 2, "A closed studio window was brought back instead of opening the studio")
        XCTAssertFalse(closed.isVisible, "A closed studio window was shown again")
    }

    private var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    /// A source check, not a behaviour test: the app's SwiftUI scene and its menus cannot be
    /// hosted in a test. Without these lines a menu command could act on a studio out of sight.
    func testTheSessionMenuAndThePanelBringTheStudioForward() throws {
        let file = root.appendingPathComponent("Sources/NexusDesktop/NexusApp.swift")
        let app = try String(contentsOf: file, encoding: .utf8)
        XCTAssertTrue(app.contains(#"Button("Open Live Session") { sessionMenu.openLiveSession() }"#),
                      "Open Live Session does not go through the Session menu's actions")
        XCTAssertTrue(app.contains(#"Button("End Session…") { sessionMenu.endSession() }"#),
                      "End Session… does not go through the Session menu's actions")
        XCTAssertTrue(app.contains("SessionMenu(studio: studio, presentStudio: { presenter.present() })"),
                      "The Session menu does not use the studio presenter")
        XCTAssertTrue(app.contains("let presenter = delegate.studioPresenter"),
                      "The Session menu's presenter is not the app's")
        XCTAssertTrue(app.contains(".background(StudioWindowReader(presenter: presenter))"),
                      "The presenter is never told which window is the studio")
        XCTAssertTrue(app.contains("presenter.openStudio = {"), "The presenter cannot reopen a closed studio")
        XCTAssertTrue(app.contains("panel?.showStudio = {\n                presenter.present()"),
                      "The answer panel's buttons do not use the studio presenter")
    }
}
