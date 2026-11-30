// Copyright (c) 2026 Vineet Bhatt
//
// Quitting asks first when the session has work (DESK-24).
// Mocked: `WorkspaceTestCase` supplies a temporary vault, fake engine, fake runner and fake
// key store (see TestDoubles.swift). The delegate's methods are called directly, so nothing
// quits, and the question is answered by `ExitAnswers`.
import AppKit
import XCTest
@testable import NexusDesktop

@MainActor
final class AppTerminationTests: WorkspaceTestCase {
    func testWithoutAStudioQuittingGoesAhead() {
        XCTAssertEqual(AppLifecycle().applicationShouldTerminate(NSApplication.shared), .terminateNow)
    }

    func testWithoutWorkQuittingGoesAheadWithoutAsking() {
        let lifecycle = AppLifecycle()
        let workspace = makeWorkspace()
        lifecycle.studio = workspace
        XCTAssertEqual(lifecycle.applicationShouldTerminate(NSApplication.shared), .terminateNow)
    }

    func testWithWorkTheAnswerDecides() {
        let answers = ExitAnswers(false)
        let workspace = makeWorkspace(confirmExit: answers.ask)
        workspace.question = "Live question"
        let lifecycle = AppLifecycle()
        lifecycle.studio = workspace

        XCTAssertEqual(lifecycle.applicationShouldTerminate(NSApplication.shared), .terminateCancel)
        XCTAssertEqual(answers.asked, [.quit])
        XCTAssertEqual(workspace.question, "Live question")

        answers.answer = true
        XCTAssertEqual(lifecycle.applicationShouldTerminate(NSApplication.shared), .terminateNow)
        XCTAssertEqual(answers.asked, [.quit, .quit])
    }

    func testClosingTheLastWindowStillQuits() {
        XCTAssertTrue(AppLifecycle().applicationShouldTerminateAfterLastWindowClosed(NSApplication.shared))
    }

    private var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    /// Sudden or automatic termination would let macOS quit the app without asking.
    func testTheBundleDoesNotAllowQuittingWithoutAsking() throws {
        let data = try Data(contentsOf: root.appendingPathComponent("packaging/Info.plist"))
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        XCTAssertNotNil(plist["CFBundleIdentifier"], "This is not the app's Info.plist")
        XCTAssertNotEqual(plist["NSSupportsSuddenTermination"] as? Bool, true)
        XCTAssertNotEqual(plist["NSSupportsAutomaticTermination"] as? Bool, true)
    }

    /// A source check, not a behaviour test: the app's SwiftUI scene cannot be hosted in a
    /// test. Without these two lines, quitting with work would end the session without asking.
    func testTheAppConnectsTheStudioAndTheRealQuestion() throws {
        let sources = root.appendingPathComponent("Sources/NexusDesktop")
        let app = try String(contentsOf: sources.appendingPathComponent("NexusApp.swift"), encoding: .utf8)
        XCTAssertTrue(app.contains(".onAppear { delegate.studio = studio }"),
                      "The studio is not connected to the quit check")
        let workspace = try String(contentsOf: sources.appendingPathComponent("Workspace.swift"), encoding: .utf8)
        let realQuestion = "confirmExit: @escaping @MainActor (SessionExit) -> Bool = SessionExitAlert.ask"
        XCTAssertTrue(workspace.contains(realQuestion), "The app does not ask with the real question by default")
    }
}
