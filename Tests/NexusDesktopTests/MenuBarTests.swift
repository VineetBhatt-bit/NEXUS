// Copyright (c) 2026 Vineet Bhatt
//
// The menu bar item and the Session menu's capture commands.
//
// - `MenuBarStatusTests` is real, not mocked: it runs the pure status logic on plain values.
// - `CaptureMenuCommandTests` is mocked: `WorkspaceTestCase` supplies a temporary vault, a fake
//   engine and a fake capture service, and bringing the studio forward is a recording closure, so
//   no microphone, picker or window is used.
// - `MenuBarSourceTests` are source checks, not behaviour tests: SwiftUI's scenes, menus and menu
//   bar items cannot be hosted in a test.
// How the menu bar item looks, and that it updates while capture runs, stay on-screen checks.
import AppKit
import XCTest
@testable import NexusDesktop

final class MenuBarStatusTests: XCTestCase {
    private func capture(mic: Bool = false, micPending: Bool = false, screen: Bool = false,
                         screenPending: Bool = false, audio: Bool = false) -> MenuBarCapture {
        MenuBarCapture(microphoneActive: mic, microphonePending: micPending, screenActive: screen,
                       screenPending: screenPending, systemAudioActive: audio)
    }

    func testWithNothingCapturedItSaysSo() {
        let status = capture()
        XCTAssertFalse(status.capturing)
        XCTAssertFalse(status.starting)
        XCTAssertEqual(status.symbol, "n.circle")
        XCTAssertEqual(status.headline, "Not recording")
        XCTAssertEqual(status.accessibilityTitle, "NEXUS AI: Not recording")
        XCTAssertEqual(status.microphoneLine, "Microphone: off")
        XCTAssertEqual(status.screenLine, "Screen: off")
        XCTAssertNil(status.systemAudioLine)
    }

    func testEachRecordedSourceShowsTheRecordSymbolAndIsNamed() {
        let cases: [(MenuBarCapture, String)] = [
            (capture(mic: true), "Recording microphone"),
            (capture(screen: true), "Recording screen"),
            (capture(audio: true), "Recording system audio"),
            (capture(mic: true, screen: true), "Recording microphone and screen"),
            (capture(mic: true, screen: true, audio: true), "Recording microphone, screen and system audio"),
            // A start waiting for a prompt does not hide what is already recorded.
            (capture(micPending: true, screen: true), "Recording screen"),
        ]
        for (status, headline) in cases {
            XCTAssertTrue(status.capturing, headline)
            XCTAssertFalse(status.starting, headline)
            XCTAssertEqual(status.symbol, "record.circle.fill", headline)
            XCTAssertEqual(status.headline, headline)
            XCTAssertEqual(status.accessibilityTitle, "NEXUS AI: " + headline)
        }
        XCTAssertEqual(capture(mic: true).microphoneLine, "Microphone: on")
        XCTAssertEqual(capture(screen: true).screenLine, "Screen: on")
        XCTAssertEqual(capture(screen: true, audio: true).systemAudioLine, "System audio: on")
    }

    func testAStartWaitingForAPromptIsShownAsStarting() {
        for status in [capture(micPending: true), capture(screenPending: true)] {
            XCTAssertFalse(status.capturing)
            XCTAssertTrue(status.starting)
            XCTAssertEqual(status.symbol, "record.circle")
            XCTAssertEqual(status.headline, "Starting capture…")
        }
        XCTAssertEqual(capture(micPending: true).microphoneLine, "Microphone: starting…")
        XCTAssertEqual(capture(screenPending: true).screenLine, "Screen: starting…")
        XCTAssertEqual(capture(mic: true, micPending: true).microphoneLine, "Microphone: on", "Running counts first")
    }

    func testListsReadAsASentence() {
        XCTAssertEqual(MenuBarCapture.list([]), "")
        XCTAssertEqual(MenuBarCapture.list(["a"]), "a")
        XCTAssertEqual(MenuBarCapture.list(["a", "b"]), "a and b")
        XCTAssertEqual(MenuBarCapture.list(["a", "b", "c"]), "a, b and c")
    }

    func testASessionIsActiveWhileAnythingWouldBeEndedOrStopped() {
        XCTAssertFalse(MenuBarSession.isActive(hasWork: false, consent: false, capture: capture()))
        XCTAssertTrue(MenuBarSession.isActive(hasWork: true, consent: false, capture: capture()))
        XCTAssertTrue(MenuBarSession.isActive(hasWork: false, consent: true, capture: capture()))
        XCTAssertTrue(MenuBarSession.isActive(hasWork: false, consent: false, capture: capture(audio: true)))
        XCTAssertTrue(MenuBarSession.isActive(hasWork: false, consent: false, capture: capture(screenPending: true)))
        XCTAssertEqual(MenuBarSession.line(active: true), "Session active")
        XCTAssertEqual(MenuBarSession.line(active: false), "No active session")
    }

    func testCaptureCommandTitlesFollowTheLivePageButtons() {
        XCTAssertEqual(CaptureCommandTitle.microphone(active: false, pending: false), "Start Microphone")
        XCTAssertEqual(CaptureCommandTitle.microphone(active: true, pending: false), "Stop Microphone")
        XCTAssertEqual(CaptureCommandTitle.microphone(active: false, pending: true), "Cancel Microphone Request")
        XCTAssertEqual(CaptureCommandTitle.screen(active: false, pending: false), "Choose Window or Display…")
        XCTAssertEqual(CaptureCommandTitle.screen(active: true, pending: false), "Stop Sharing")
        XCTAssertEqual(CaptureCommandTitle.screen(active: false, pending: true), "Cancel Sharing Request")
    }
}

@MainActor
final class CaptureMenuCommandTests: WorkspaceTestCase {
    func testStartMicrophoneShowsTheLivePageThenStartsWithConsent() async {
        let workspace = makeWorkspace()
        workspace.authorized = true
        let log = MessageLog()
        let menu = SessionMenu(studio: workspace, presentStudio: {
            log.append("presented on " + workspace.page.rawValue)
        })

        await menu.toggleMicrophone()?.value
        XCTAssertEqual(log.messages, ["presented on Dashboard"], "The studio was not brought forward first")
        XCTAssertEqual(workspace.page, .live)
        XCTAssertEqual(captureService.starts, [.startMicrophone(.automatic)])
        XCTAssertTrue(captureService.isMicrophoneActive)

        XCTAssertNil(menu.toggleMicrophone(), "Stopping returned a start")
        XCTAssertEqual(captureService.calls.last, .stopMicrophone)
        XCTAssertFalse(captureService.isMicrophoneActive)
    }

    func testWithoutConsentNeitherCommandStartsCapture() async {
        let workspace = makeWorkspace()
        let menu = SessionMenu(studio: workspace, presentStudio: {})

        await menu.toggleMicrophone()?.value
        await menu.toggleScreen()?.value
        XCTAssertEqual(captureService.starts, [], "A menu command started capture without consent")
        XCTAssertEqual(workspace.message, "Confirm that you have consent to capture this session.")
        XCTAssertEqual(workspace.page, .live, "The Live page, with the consent switch, was not shown")
    }

    func testChooseScreenShowsTheLivePageThenOpensThePickerWithConsent() async {
        let workspace = makeWorkspace()
        workspace.authorized = true
        workspace.includeSystemAudio = true
        let log = MessageLog()
        let menu = SessionMenu(studio: workspace, presentStudio: {
            log.append("presented on " + workspace.page.rawValue)
        })

        await menu.toggleScreen()?.value
        XCTAssertEqual(log.messages, ["presented on Dashboard"])
        XCTAssertEqual(workspace.page, .live)
        XCTAssertEqual(captureService.starts, [.chooseScreen(includeSystemAudio: true, locale: .automatic)])

        XCTAssertNil(menu.toggleScreen())
        XCTAssertEqual(captureService.calls.last, .stopScreen)
    }

    /// A request still waiting for the picker is cancelled, as on the Live page.
    func testAPendingRequestIsCancelled() async {
        let workspace = makeWorkspace()
        workspace.authorized = true
        captureService.holdsStarts = true
        let menu = SessionMenu(studio: workspace, presentStudio: {})

        await menu.toggleScreen()?.value
        XCTAssertTrue(captureService.isScreenPending)
        XCTAssertNil(menu.toggleScreen())
        XCTAssertEqual(captureService.calls.last, .stopScreen)
        XCTAssertFalse(captureService.isScreenPending)
    }

    /// The menu bar item's End Session… is the Session menu's, so it asks before anything ends.
    /// This exercises only `SessionMenu.endSession`, which predates the menu bar item, so it passes
    /// without the menu bar code. That the item calls it is checked by a source test
    /// (`testTheAppShowsTheMenuBarItemAndTheCommandsReadTheShortcuts`).
    func testEndSessionFromTheMenuBarAsksFirst() {
        let workspace = makeWorkspace()
        workspace.question = "Live question"
        let menu = SessionMenu(studio: workspace, presentStudio: {})
        menu.endSession()
        XCTAssertTrue(workspace.confirmingEnd)
        XCTAssertEqual(workspace.question, "Live question", "Asking ended the session")
    }
}

final class MenuBarSourceTests: XCTestCase {
    private var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func source(_ path: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    func testTheAppShowsTheMenuBarItemAndTheCommandsReadTheShortcuts() throws {
        let app = try source("Sources/NexusDesktop/NexusApp.swift")
        XCTAssertTrue(app.contains("MenuBarExtra {"), "No menu bar item")
        XCTAssertFalse(app.contains("isInserted"), "The menu bar item can be removed")
        XCTAssertTrue(app.contains("MenuBarStatusMenu(studio: studio, capture: studio.capture,"))
        XCTAssertTrue(app.contains("openStudio: { delegate.studioPresenter.present() }"),
                      "Open Studio does not use the studio presenter")
        XCTAssertTrue(app.contains("endSession: { sessionMenu.endSession() })"),
                      "The menu bar's End Session… does not go through the Session menu's confirmation")
        XCTAssertTrue(app.contains("MenuBarStatusLabel(capture: studio.capture)"))
        XCTAssertTrue(app.contains("@StateObject var shortcuts = ShortcutSettings.shared"))
        XCTAssertTrue(app.contains(".keyboardShortcut(shortcuts.keyboardShortcut(for: .endSession))"),
                      "End Session… does not read its shortcut")
        XCTAssertTrue(app.contains("CaptureMenuCommands(capture: studio.capture, menu: sessionMenu, "
                                   + "shortcuts: shortcuts.map)"),
                      "The Session menu has no capture commands")
    }

    /// The app's fixed menu shortcuts are reserved, so no command can take them. Every app source file is
    /// scanned, not only NexusApp.swift, so a fixed shortcut added elsewhere is caught too.
    func testTheAppsFixedMenuShortcutsAreReserved() throws {
        let app = try source("Sources/NexusDesktop/NexusApp.swift")
        let fixed = [
            (#".keyboardShortcut("l", modifiers: [.command, .shift])"#, "shift+cmd+l"),
            (#".keyboardShortcut("p", modifiers: [.command, .option])"#, "opt+cmd+p"),
        ]
        for (line, storage) in fixed {
            XCTAssertTrue(app.contains(line), "The app no longer has \(line)")
            XCTAssertTrue(ReservedShortcut.all.contains { $0.storage == storage }, "\(storage) is not reserved")
        }
        let folder = root.appendingPathComponent("Sources/NexusDesktop")
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .filter { $0.hasSuffix(".swift") && $0 != "KeyboardShortcuts.swift" }
        XCTAssertTrue(names.contains("NexusApp.swift"))
        var bound = 0
        for name in names {
            let text = try source("Sources/NexusDesktop/" + name)
            bound += text.components(separatedBy: ".keyboardShortcut(\"").count - 1
        }
        XCTAssertEqual(bound, fixed.count, "A new fixed menu shortcut is not in the reserved list")
    }

    func testTheLivePageAsksWithTheUsersShortcut() throws {
        for path in ["Sources/NexusDesktop/SessionViews.swift", "Sources/NexusDesktop/SpokenQuestionCard.swift"] {
            let text = try source(path)
            XCTAssertTrue(text.contains("shortcuts.keyboardShortcut(for: .ask)"), "\(path) ignores the Ask shortcut")
            XCTAssertFalse(text.contains(": .generateShortcut"), "\(path) still binds the fixed ⌘↩")
            XCTAssertFalse(text.contains("? .generateShortcut"), "\(path) still binds the fixed ⌘↩")
            XCTAssertTrue(text.contains("AskShortcutCaption.suffix(shortcuts.shortcut(for: .ask)"),
                          "\(path) names a fixed shortcut")
        }
    }

    /// The menu bar item never hides the app or a window, never makes the app an accessory without a
    /// Dock icon, and starts no capture: its menu has no capture command.
    func testTheMenuBarItemNeitherHidesTheAppNorStartsCapture() throws {
        let text = try source("Sources/NexusDesktop/MenuBarStatus.swift")
        for name in ["hide(", "orderOut", "setActivationPolicy", ".accessory", "miniaturize", "alphaValue",
                     "isVisible = false"] {
            XCTAssertFalse(text.lowercased().contains(name.lowercased()), "MenuBarStatus.swift calls \(name)")
        }
        let start = try XCTUnwrap(text.range(of: "struct MenuBarStatusLabel"), "No menu bar label")
        let menuBar = String(text[start.lowerBound...])
        XCTAssertTrue(menuBar.contains("struct MenuBarStatusMenu"), "The menu is not after the label")
        for name in ["toggle", "startMicrophone", "chooseScreen", "authorized ="] {
            XCTAssertFalse(menuBar.contains(name), "The menu bar item uses \(name)")
        }
        XCTAssertTrue(menuBar.contains("NSApp.terminate(nil)"), "Quit does not go through the app's quit check")
    }
}
