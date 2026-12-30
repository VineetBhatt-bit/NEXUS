// Copyright (c) 2026 Vineet Bhatt
import AppKit

/// The question asked before "Delete everything" (STO-8). It names exactly what is deleted and
/// what is kept. Only its confirm button deletes: Cancel, Escape, and any other way the question
/// ends delete nothing.
///
/// Provisional: the name "Delete everything", these words and the confirm button's styling await
/// the owner's approval (M3).
@MainActor
enum DeleteEverythingAlert {
    static let title = "Delete everything NEXUS AI stored on this Mac?"

    static let message = "This permanently deletes saved answers, the profile, the job description and their "
        + "encryption key; every API key NEXUS AI stored in your login keychain, for any endpoint; and the "
        + "provider and inference settings. Settings return to their defaults: Local inference, automatic model "
        + "choice, the default context window and answer length, no cloud endpoint or model, and cloud processing "
        + "off. This cannot be undone, and it also ends the current session. Ollama's models, the app itself, and "
        + "whether and for how long answers are saved are kept. Time Machine backups or snapshots made earlier may "
        + "still hold copies of the history and of your login keychain."

    static let confirmTitle = "Delete everything"

    /// Builds the question without showing it.
    static func make() -> NSAlert {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        let confirm = alert.addButton(withTitle: confirmTitle)
        // Provisional, as in the close dialog (`SessionExitAlert`), until the owner decides the
        // destructive button's styling (M3): a standard push button, because NSAlert's destructive
        // style drew red text on a pale red button below standard contrast. The warning style and
        // the words say what it does.
        // No default button: Return deletes nothing.
        confirm.keyEquivalent = ""
        let cancel = alert.addButton(withTitle: "Cancel")
        cancel.keyEquivalent = "\u{1b}"
        return alert
    }

    /// Only the confirm button confirms. Cancel, and a question stopped or aborted, do not.
    static func confirmed(_ response: NSApplication.ModalResponse) -> Bool {
        response == .alertFirstButtonReturn
    }

    /// Asks and waits for the answer. This is the app's `confirmDeleteEverything`; tests inject
    /// their own.
    ///
    /// The question is app-modal. Call it straight from a button's action, not from a `Task`.
    static func ask() -> Bool {
        confirmed(make().runModal())
    }
}

/// What "Delete everything" did, for the status line (STO-8). The settings reset cannot fail, so
/// only the two other steps can.
struct DeleteEverythingResult: Equatable {
    /// Why saved data was not fully deleted, or nil when it was.
    var savedData: String?
    /// Why the stored API keys were not all deleted, or nil when they were.
    var apiKeys: String?

    var message: String {
        if savedData == nil && apiKeys == nil {
            return "Everything was deleted from this Mac: saved answers, the profile, the job description and "
                + "their encryption key, every stored API key, and the provider and inference settings."
        }
        var failed: [String] = []
        var done: [String] = []
        if let savedData {
            failed.append("Saved answers, profile and job description: " + savedData)
        } else {
            done.append("saved answers, the profile, the job description and their encryption key were deleted")
        }
        if let apiKeys {
            failed.append("Stored API keys: " + apiKeys)
        } else {
            done.append("every stored API key was deleted")
        }
        done.append("the provider and inference settings were reset")
        return "Not everything was deleted. " + failed.joined(separator: " ")
            + " Done: " + done.joined(separator: "; ") + ". Choose Delete everything again to retry."
    }
}
