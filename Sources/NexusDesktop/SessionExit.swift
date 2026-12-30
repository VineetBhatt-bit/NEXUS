// Copyright (c) 2026 Vineet Bhatt
import AppKit

/// How the user is leaving the session (DESK-24).
enum SessionExit: Equatable {
    case closeWindow
    case quit
}

/// What `Workspace.end()` would discard that the user made or received this session.
///
/// Settings, switches, cloud consent, blank test cases and capture that has heard nothing
/// are not work. Text counts only if it is not blank, the same test `Workspace.ask` uses.
struct SessionWork {
    var question = ""
    /// The answer on screen, including partial text left by a cancel or a failure.
    var answer = ""
    var answering = false
    /// This session's answered turns, including ones also saved to history.
    var turns = 0
    var problem = ""
    var code = ""
    var cases: [CaseRow] = []
    var checking = false
    var hasReport = false
    var reply = ""
    var reviews = 0
    /// The Mock page's STAR outline, assembled (`StarStory.assembled`).
    var starStory = ""
    var transcript = ""
    /// A spoken question is waiting for review (DESK-R1).
    var reviewing = false

    var exists: Bool {
        if answering || checking || hasReport || reviewing || turns > 0 || reviews > 0 {
            return true
        }
        let texts = [question, answer, problem, code, reply, starStory, transcript]
        if texts.contains(where: Self.hasText) {
            return true
        }
        return cases.contains { Self.hasText($0.input) || Self.hasText($0.expected) }
    }

    static func hasText(_ text: String) -> Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// The question asked before closing the studio or quitting discards session work
/// (DESK-24). It names what is cleared, but never shows any of the session's content.
@MainActor
enum SessionExitAlert {
    static let cleared = "Capture stops, and this session's questions and answers, transcript, code and test "
        + "cases, and practice replies and reviews are cleared. Cloud consent is withdrawn and inference returns "
        + "to local. Saved history and your saved profile are kept."

    static func title(for exit: SessionExit) -> String {
        switch exit {
        case .closeWindow:
            return "Close the studio and end this session?"
        case .quit:
            return "Quit NEXUS AI and end this session?"
        }
    }

    static func message(for exit: SessionExit) -> String {
        switch exit {
        case .closeWindow:
            return "Closing the studio window ends the session. " + cleared
        case .quit:
            return "Quitting ends the session. " + cleared
        }
    }

    static func confirmTitle(for exit: SessionExit) -> String {
        switch exit {
        case .closeWindow:
            return "End session and close"
        case .quit:
            return "End session and quit"
        }
    }

    /// Builds the question without showing it.
    static func make(for exit: SessionExit) -> NSAlert {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title(for: exit)
        alert.informativeText = message(for: exit)
        let confirm = alert.addButton(withTitle: confirmTitle(for: exit))
        // Provisional, until the owner decides the destructive button's styling (M3): a standard
        // push button. With `hasDestructiveAction`, macOS 27 drew red text on a pale red button,
        // about 2.4:1 in Light and 3.0:1 in Dark, measured on an offscreen render; NSAlert kept
        // that look when given a bezel colour or a tint prominence. The warning style and the
        // words say what it does.
        // No default button: Return does nothing, as in the "End session" dialog.
        confirm.keyEquivalent = ""
        let cancel = alert.addButton(withTitle: "Cancel")
        cancel.keyEquivalent = "\u{1b}"
        return alert
    }

    static func confirmed(_ response: NSApplication.ModalResponse) -> Bool {
        response == .alertFirstButtonReturn
    }

    /// Asks and waits for the answer. This is the app's `confirmExit`; tests inject their own.
    ///
    /// The question is app-modal. Callers must not be in a `Task` or a main-queue block, and
    /// must not await: main-actor work waits until the question is answered.
    static func ask(_ exit: SessionExit) -> Bool {
        bringForward()
        return confirmed(make(for: exit).runModal())
    }

    /// Bring the app forward for the question. macOS may keep another app in front, so an
    /// inactive app also bounces its Dock icon once.
    static func bringForward() {
        let wasActive = NSApp.isActive
        if NSApp.isHidden {
            NSApp.unhide(nil)
        }
        NSApp.activate()
        if !wasActive {
            NSApp.requestUserAttention(.informationalRequest)
        }
    }
}
