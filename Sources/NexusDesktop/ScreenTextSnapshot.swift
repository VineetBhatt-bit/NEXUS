// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// A copy of the screen text the Live page shows: the summary line and the selected region's
/// redacted OCR text (OCR-NOT-FROZEN).
///
/// The page replaces its screen text whenever a newer reading arrives. A Live request attaches a
/// copy taken when the user asked, as the page drew it, and a spoken-question review attaches the
/// copy frozen with it, which its card shows. A reading that arrives later never changes a request
/// already made, and text the page never showed is never attached.
struct ScreenTextSnapshot: Equatable {
    /// The line the page shows above the text (language, diagnostics, tables), or "".
    let summary: String
    /// The region's redacted OCR text, as the page shows it.
    let text: String

    /// No screen text: the page shows none.
    static let none = ScreenTextSnapshot(summary: "", text: "")

    /// What a request attaches: the summary line, then the text, as Live requests always joined them.
    var attached: String {
        [summary, text].joined(separator: "\n")
    }

    /// Whether there is nothing to attach. Blank text is never attached (DESK-20).
    var isBlank: Bool {
        attached.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// The screen text a Live answer attached and when it was copied, for the note in its answer card.
struct ScreenTextUse: Equatable {
    enum Moment: Equatable {
        /// Copied when the user asked a typed question or a follow-up.
        case asked
        /// Frozen with the spoken-question review the answer was for.
        case reviewed
    }

    let snapshot: ScreenTextSnapshot
    let moment: Moment
    /// When the user asked, or when the review was frozen.
    let at: Date

    /// The answer card's note: which screen text was sent.
    var note: String {
        let time = at.formatted(date: .omitted, time: .standard)
        switch moment {
        case .asked:
            return "Attached the screen text as shown when you asked, at " + time + "."
        case .reviewed:
            return "Attached the screen text frozen with the spoken-question review at " + time + "."
        }
    }
}

extension Workspace {
    /// The screen text the Live page shows now. It shows the region's text only while screen
    /// analysis runs, so otherwise there is none.
    var shownScreenText: ScreenTextSnapshot {
        guard capture.isScreenActive else {
            return .none
        }
        return ScreenTextSnapshot(summary: capture.screenSummary, text: capture.screenText)
    }

    /// `snapshot` if a Live request may attach it now, else nil: only with the session's consent,
    /// while "Attach this OCR text" is on and screen analysis runs (the page shows that switch only
    /// then), and never blank text.
    func attachableScreenText(_ snapshot: ScreenTextSnapshot) -> ScreenTextSnapshot? {
        guard authorized, useOCR, capture.isScreenActive, !snapshot.isBlank else {
            return nil
        }
        return snapshot
    }

    /// The screen text answering the open spoken-question review would attach: the copy frozen
    /// with the review, never what the region reads now. Nil when nothing would be attached.
    var reviewScreenText: ScreenTextSnapshot? {
        guard let review = spokenReview else {
            return nil
        }
        return attachableScreenText(review.screen)
    }

    /// "Attach this OCR text" is on while screen analysis runs, but the open review froze no screen
    /// text, so answering it sends none. Its card says so.
    var reviewMissesScreenText: Bool {
        spokenReview != nil && authorized && useOCR && capture.isScreenActive && reviewScreenText == nil
    }
}
