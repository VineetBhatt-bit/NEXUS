// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// A copy of the screen text the Live page shows: the summary line and the selected region's
/// redacted OCR text (OCR-NOT-FROZEN), and when the copy was taken.
///
/// The page replaces its screen text whenever a newer reading arrives. A Live request attaches the
/// copy the page took when it last drew before the user asked, and a spoken-question review attaches
/// the copy frozen with it, which its card shows. A reading that arrives later never changes a request
/// already made, and text the page never showed is never attached.
struct ScreenTextSnapshot: Equatable {
    /// The line the page shows above the text (language, diagnostics, tables), or "".
    let summary: String
    /// The region's redacted OCR text, as the page shows it.
    let text: String
    /// When the copy was taken: when the Live page drew this text, or when a review froze it. The answer
    /// card's note and the review card show this time, not when the user clicked (frozenocr review F1, F3).
    let copiedAt: Date

    init(summary: String, text: String, copiedAt: Date = Date()) {
        self.summary = summary
        self.text = text
        self.copiedAt = copiedAt
    }

    /// No screen text: the page shows none. Nothing was copied, so its time is never shown.
    static let none = ScreenTextSnapshot(summary: "", text: "", copiedAt: .distantPast)

    /// The time of the copy as the cards show it.
    var copiedTime: String {
        copiedAt.formatted(date: .omitted, time: .standard)
    }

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
        /// Copied by the Live page when it drew, and passed when the user asked a typed question or a follow-up.
        case asked
        /// Frozen with the spoken-question review the answer was for.
        case reviewed
    }

    let snapshot: ScreenTextSnapshot
    let moment: Moment

    /// When the attached copy was taken (`ScreenTextSnapshot.copiedAt`): when the page drew it, which can be
    /// before the click, or when the review was frozen (frozenocr review F1).
    var at: Date {
        snapshot.copiedAt
    }

    /// The answer card's note: which screen text was sent, and when it was copied.
    var note: String {
        switch moment {
        case .asked:
            return "Attached the screen text as the Live page showed it at " + snapshot.copiedTime + "."
        case .reviewed:
            return "Attached the screen text frozen with the spoken-question review at " + snapshot.copiedTime + "."
        }
    }
}

extension Workspace {
    /// The screen text the Live page shows now, copied now. It shows the region's text only while
    /// screen analysis runs, so otherwise there is none.
    var shownScreenText: ScreenTextSnapshot {
        shownScreenText(copiedAt: Date())
    }

    /// The screen text the Live page shows now, as a copy dated `copiedAt`.
    func shownScreenText(copiedAt: Date) -> ScreenTextSnapshot {
        guard capture.isScreenActive else {
            return .none
        }
        return ScreenTextSnapshot(summary: capture.screenSummary, text: capture.screenText, copiedAt: copiedAt)
    }

    /// The line above the frozen screen text on the spoken-question review card: when that text was
    /// read from the Live page, and that newer text is not sent (frozenocr review F3).
    static func frozenScreenTextNote(_ screen: ScreenTextSnapshot) -> String {
        "The screen text the Live page showed at " + screen.copiedTime + ", when this review was frozen. "
            + "Newer screen text is not sent."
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
