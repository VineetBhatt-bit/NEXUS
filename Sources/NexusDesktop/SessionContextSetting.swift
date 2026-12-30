// Copyright (c) 2026 Vineet Bhatt
import NexusIntelligence

/// The words of the Models page's "Earlier turns" setting (session context): how many of a page's
/// newest earlier questions and answers each request sends (`InferenceConfiguration.historyTurns`).
enum SessionContextText {
    /// The setting's name, which is also its picker's accessibility label.
    static let title = "Earlier turns"

    /// What the picker shows for `turns`.
    static func choice(_ turns: Int) -> String {
        switch turns {
        case 0:
            return "None"
        case 1:
            return "Newest 1"
        default:
            return "Newest \(turns)"
        }
    }

    /// The note under the Models page's settings.
    static let footnote = "Earlier turns are the newest questions and answers from the same page that each "
        + "request sends with a new question, so follow-up questions have context. They go to the local "
        + "model and, when \u{201C}Allow earlier turns in cloud requests\u{201D} is on, to the cloud. More "
        + "turns use more of the window or the cloud prompt budget; a small window may send fewer. The "
        + "default is \(InferenceConfiguration.defaultHistoryTurns), the most "
        + "\(InferenceConfiguration.maximumHistoryTurns)."
}
