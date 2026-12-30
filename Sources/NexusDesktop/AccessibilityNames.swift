// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// The names assistive apps read for controls a page can show more than once, so that no two
/// controls on one page share a name (release criterion 5, PageAccessibilityAuditTests). Each name
/// starts with, or holds, the words the control shows, and adds only what tells it apart.
enum AccessibilityNames {
    /// A code block's copy button: "Copy python code", or "Copy code" when the block names no
    /// language. When the answer has more than one block, which block; when the page shows more
    /// than one answer, which answer, as `answer` names it.
    static func copyCode(language: String?, block: Int, of blocks: Int, answer: String? = nil) -> String {
        let shown = language.flatMap { $0.isEmpty ? nil : $0.lowercased() } ?? "code"
        var name = shown == "code" ? "Copy code" : "Copy " + shown + " code"
        if blocks > 1 {
            name += ", block \(block) of \(blocks)"
        }
        if let answer, !answer.isEmpty {
            name += ", " + answer
        }
        return name
    }

    /// A test case's box on the Coding page, such as "Standard input, test case 2".
    static func testCaseField(_ field: String, number: Int) -> String {
        field + ", test case \(number)"
    }

    /// The button that removes a test case, such as "Remove test case 2".
    static func removeTestCase(number: Int) -> String {
        "Remove test case \(number)"
    }

    /// When a saved answer was saved, to the second. The row shows it to the minute, which two
    /// answers to one question can share.
    static func savedTime(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .standard)
    }

    /// When a saved answer was saved, as its Session history row shows it: to the minute.
    static func shownTime(_ date: Date, locale: Locale = .autoupdatingCurrent) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale))
    }

    /// A saved answer's row in Session history: its question, the time the row shows, the second, and its
    /// mode, such as "What is a heap?, Dec 30, 2026 at 10:15 AM and 5 seconds, Technical". The shown time
    /// is kept whole, so the name holds the row's words in any clock (WCAG 2.5.3): with a 12-hour clock,
    /// "10:15 AM" is not part of "10:15:05 AM". The second tells two answers saved in one minute apart.
    static func savedAnswerRow(question: String, date: Date, mode: String,
                               locale: Locale = .autoupdatingCurrent) -> String {
        let second = Calendar.current.component(.second, from: date)
        let seconds = second == 1 ? "1 second" : "\(second) seconds"
        return question + ", " + shownTime(date, locale: locale) + " and " + seconds + ", " + mode
    }

    /// The button that deletes one saved answer.
    static func deleteSavedAnswer(date: Date) -> String {
        "Delete saved answer from " + savedTime(date)
    }

    /// Which saved answer a code block belongs to, for `copyCode(answer:)`.
    static func savedAnswer(date: Date) -> String {
        "answer saved " + savedTime(date)
    }

    /// A heard line's control in the spoken-question review, with the line's place in the list,
    /// such as "…, line 4", when another line would give the control the same name: "Okay." can be
    /// heard more than once.
    static func transcriptLine(_ name: String, number: Int, repeated: Bool) -> String {
        repeated ? name + ", line \(number)" : name
    }

    /// A Practice report row: its question, and, when the same question was reviewed more than once
    /// this session, which review it is, such as "…, review 2 of 2". `questions` are every row's
    /// questions in order, and `index` is this row's place among them.
    static func practiceReview(questions: [String], index: Int) -> String {
        guard questions.indices.contains(index) else {
            return ""
        }
        let question = questions[index]
        let same = questions.indices.filter { questions[$0] == question }
        guard same.count > 1, let place = same.firstIndex(of: index) else {
            return question
        }
        return question + ", review \(place + 1) of \(same.count)"
    }
}
