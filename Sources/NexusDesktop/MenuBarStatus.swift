// Copyright (c) 2026 Vineet Bhatt
import AppKit
import NexusCapture
import SwiftUI

// The menu bar item and the Session menu's capture commands.
//
// The menu bar item is always shown while the app runs. It says whether a session is active and
// what is being captured, and offers Open Studio, End Session… and Quit. It never hides the app or
// a window, and it starts no capture: the capture commands are in the Session menu, and only
// `Workspace` starts capture, after checking the session's consent (M3).

/// What is captured now, as the menu bar item shows it. Pure: it reads only the values given.
struct MenuBarCapture: Equatable {
    enum Source: Equatable {
        case off
        /// Asked for and not started: a permission prompt or the picker may be showing.
        case starting
        case on
    }

    var microphone: Source
    var screen: Source
    var systemAudio: Bool

    init(microphoneActive: Bool, microphonePending: Bool, screenActive: Bool, screenPending: Bool,
         systemAudioActive: Bool) {
        microphone = Self.source(active: microphoneActive, pending: microphonePending)
        screen = Self.source(active: screenActive, pending: screenPending)
        systemAudio = systemAudioActive
    }

    @MainActor
    init(_ capture: CaptureController) {
        self.init(microphoneActive: capture.isMicrophoneActive, microphonePending: capture.isMicrophonePending,
                  screenActive: capture.isScreenActive, screenPending: capture.isScreenPending,
                  systemAudioActive: capture.isSystemAudioActive)
    }

    private static func source(active: Bool, pending: Bool) -> Source {
        if active {
            return .on
        }
        return pending ? .starting : .off
    }

    /// Anything is being recorded now.
    var capturing: Bool {
        microphone == .on || screen == .on || systemAudio
    }

    /// Nothing is recorded yet, but a start is waiting for a prompt or the picker.
    var starting: Bool {
        !capturing && (microphone == .starting || screen == .starting)
    }

    /// The menu bar symbol: the record symbol while recording, its outline while a start waits,
    /// and the app's letter otherwise.
    var symbol: String {
        if capturing {
            return "record.circle.fill"
        }
        return starting ? "record.circle" : "n.circle"
    }

    /// The first line of the menu, beside the same symbol.
    var headline: String {
        if capturing {
            return "Recording " + Self.list(recorded)
        }
        return starting ? "Starting capture…" : "Not recording"
    }

    /// What the menu bar item is read as by assistive apps, and its tooltip.
    var accessibilityTitle: String {
        "NEXUS AI: " + headline
    }

    var microphoneLine: String {
        "Microphone: " + Self.word(microphone)
    }

    var screenLine: String {
        "Screen: " + Self.word(screen)
    }

    /// Shown only while system audio is recorded.
    var systemAudioLine: String? {
        systemAudio ? "System audio: on" : nil
    }

    private var recorded: [String] {
        var names: [String] = []
        if microphone == .on {
            names.append("microphone")
        }
        if screen == .on {
            names.append("screen")
        }
        if systemAudio {
            names.append("system audio")
        }
        return names
    }

    private static func word(_ source: Source) -> String {
        switch source {
        case .off:
            return "off"
        case .starting:
            return "starting…"
        case .on:
            return "on"
        }
    }

    /// "a", "a and b", "a, b and c".
    static func list(_ names: [String]) -> String {
        guard let last = names.last else {
            return ""
        }
        let rest = names.dropLast()
        return rest.isEmpty ? last : rest.joined(separator: ", ") + " and " + last
    }
}

/// Whether a session is active, as the menu bar item says it. A session is active while it holds
/// anything "End session" would clear or stop: work, the consent to capture, or capture running
/// or waiting to start.
enum MenuBarSession {
    static func isActive(hasWork: Bool, consent: Bool, capture: MenuBarCapture) -> Bool {
        hasWork || consent || capture.capturing || capture.starting
    }

    static func line(active: Bool) -> String {
        active ? "Session active" : "No active session"
    }
}

/// The Session menu's titles for the capture commands, which follow the Live page's buttons.
enum CaptureCommandTitle {
    static func microphone(active: Bool, pending: Bool) -> String {
        if pending {
            return "Cancel Microphone Request"
        }
        return active ? "Stop Microphone" : "Start Microphone"
    }

    static func screen(active: Bool, pending: Bool) -> String {
        if pending {
            return "Cancel Sharing Request"
        }
        return active ? "Stop Sharing" : "Choose Window or Display…"
    }
}

extension SessionMenu {
    /// "Start Microphone" or "Stop Microphone": brings the studio forward on the Live page, where
    /// the consent switch and the capture state show, then starts or stops the microphone through
    /// `Workspace`, which refuses to start without the session's consent (M3). Returns the start,
    /// so a test can wait for it.
    @discardableResult
    func toggleMicrophone() -> Task<Void, Never>? {
        presentStudio()
        studio.page = .live
        return studio.toggleMicrophone()
    }

    /// "Choose Window or Display…" or "Stop Sharing", as `toggleMicrophone` does for the screen.
    @discardableResult
    func toggleScreen() -> Task<Void, Never>? {
        presentStudio()
        studio.page = .live
        return studio.toggleScreen()
    }
}

/// The Session menu's capture commands, titled for what each would do now, with the user's shortcuts.
struct CaptureMenuCommands: View {
    @ObservedObject var capture: CaptureController
    let menu: SessionMenu
    let shortcuts: ShortcutMap

    var body: some View {
        Button(CaptureCommandTitle.microphone(active: capture.isMicrophoneActive,
                                              pending: capture.isMicrophonePending)) {
            menu.toggleMicrophone()
        }
        .keyboardShortcut(shortcuts.shortcut(for: .microphone)?.keyboardShortcut)
        Button(CaptureCommandTitle.screen(active: capture.isScreenActive, pending: capture.isScreenPending)) {
            menu.toggleScreen()
        }
        .keyboardShortcut(shortcuts.shortcut(for: .screen)?.keyboardShortcut)
    }
}

/// The menu bar item's symbol. It shows the record symbol while anything is recorded.
struct MenuBarStatusLabel: View {
    @ObservedObject var capture: CaptureController

    var body: some View {
        let status = MenuBarCapture(capture)
        Image(systemName: status.symbol)
            .accessibilityLabel(status.accessibilityTitle)
            .help(status.accessibilityTitle)
    }
}

/// The menu bar item's menu: what is recorded, whether a session is active, then the actions.
struct MenuBarStatusMenu: View {
    @ObservedObject var studio: Workspace
    @ObservedObject var capture: CaptureController
    /// Brings the studio forward. The app's is `StudioPresenter.present`.
    let openStudio: @MainActor () -> Void
    /// The Session menu's End Session…, which brings the studio forward and asks first.
    let endSession: @MainActor () -> Void

    var body: some View {
        let status = MenuBarCapture(capture)
        let active = MenuBarSession.isActive(hasWork: studio.hasSessionWork, consent: studio.authorized,
                                             capture: status)
        Label(status.headline, systemImage: status.symbol)
        Text(status.microphoneLine)
        Text(status.screenLine)
        if let line = status.systemAudioLine {
            Text(line)
        }
        Text(MenuBarSession.line(active: active))
        Divider()
        Button("Open Studio") {
            openStudio()
        }
        Button("End Session…") {
            endSession()
        }
        Divider()
        // Quitting asks first when the session has work (DESK-24), as ⌘Q does.
        Button("Quit NEXUS AI") {
            NSApp.terminate(nil)
        }
    }
}
