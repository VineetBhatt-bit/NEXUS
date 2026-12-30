// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// One element of a STAR answer to a behavioural question, in the order a listener hears them.
enum StarElement: String, CaseIterable, Identifiable {
    case situation = "Situation"
    case task = "Task"
    case action = "Action"
    case result = "Result"

    var id: Self { self }

    /// What the element's field is for. Provisional wording, like the rest of the STAR helper.
    var hint: String {
        switch self {
        case .situation:
            return "Where and when it happened, and who was involved."
        case .task:
            return "What you had to achieve, and why it mattered."
        case .action:
            return "What you did yourself, step by step."
        case .result:
            return "What changed because of it."
        }
    }
}

/// The Mock page's STAR outline of a behavioural answer: four optional fields the user fills in.
///
/// It is pure text handling, with no model: `assembled` joins the filled fields in STAR order, and
/// `emptyElements` and `checkSummary` name the fields that are still empty. The check looks only at
/// whether a field has text. Whether the story is any good is for the review and the rubric's "star"
/// criterion to say. The outline is never sent by itself: it reaches a request only after the user
/// puts it into the reply (`MockInterview.useStarStory`).
struct StarStory: Equatable {
    var situation = ""
    var task = ""
    var action = ""
    var result = ""

    subscript(element: StarElement) -> String {
        get {
            switch element {
            case .situation:
                return situation
            case .task:
                return task
            case .action:
                return action
            case .result:
                return result
            }
        }
        set {
            switch element {
            case .situation:
                situation = newValue
            case .task:
                task = newValue
            case .action:
                action = newValue
            case .result:
                result = newValue
            }
        }
    }

    /// The elements whose field has no text, in STAR order.
    var emptyElements: [StarElement] {
        StarElement.allCases.filter { !Self.hasText(self[$0]) }
    }

    /// No field has text.
    var isEmpty: Bool {
        emptyElements.count == StarElement.allCases.count
    }

    /// The reply the outline makes: the text of each field that has any, in STAR order, one paragraph
    /// each, separated by a blank line. Whitespace around a field's text is dropped; the text itself is
    /// kept as typed, line breaks included. No element names are added, so the reply reads as it would
    /// be spoken, and the review and the rubric judge the user's own words rather than the labels.
    var assembled: String {
        StarElement.allCases
            .map { self[$0] }
            .filter(Self.hasText)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .joined(separator: "\n\n")
    }

    /// The check shown under the fields: which elements are empty, by name and in STAR order, or that
    /// every element has text.
    var checkSummary: String {
        let names = emptyElements.map(\.rawValue)
        switch names.count {
        case 0:
            return "Every element has text."
        case 1:
            return names[0] + " is empty."
        default:
            let list = names.dropLast().joined(separator: ", ") + " and " + names[names.count - 1]
            return list + " are empty."
        }
    }

    /// Whether `text` has anything visible: whitespace, line breaks and invisible control or format
    /// characters (such as a zero-width space) alone do not count.
    static func hasText(_ text: String) -> Bool {
        let invisible = CharacterSet.whitespacesAndNewlines.union(.controlCharacters)
        return text.unicodeScalars.contains { !invisible.contains($0) }
    }
}
