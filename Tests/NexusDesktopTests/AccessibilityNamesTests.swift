// Copyright (c) 2026 Vineet Bhatt
//
// The names that keep repeated controls apart for assistive apps (AccessibilityNames.swift), and the
// review card's checkbox name for a line that reads the same as another. Real tests of pure
// functions: no view, fake or tree is involved. PageAccessibilityAuditTests checks the pages use them.
import XCTest
@testable import NexusCapture
@testable import NexusDesktop

final class AccessibilityNamesTests: XCTestCase {
    /// 10:15:05 and 10:15:40 on one day: one minute as a row shows it, two times to the second.
    private let first = Date(timeIntervalSinceReferenceDate: 820_000_505)
    private let second = Date(timeIntervalSinceReferenceDate: 820_000_540)

    func testACopyButtonNamesItsLanguageAndBlockAndAnswer() {
        XCTAssertEqual(AccessibilityNames.copyCode(language: "Python", block: 1, of: 1), "Copy python code")
        XCTAssertEqual(AccessibilityNames.copyCode(language: nil, block: 1, of: 1), "Copy code")
        XCTAssertEqual(AccessibilityNames.copyCode(language: "", block: 1, of: 1), "Copy code")
        XCTAssertEqual(AccessibilityNames.copyCode(language: "code", block: 1, of: 1), "Copy code",
                       "The block's own tag \u{201C}code\u{201D} was doubled")
        XCTAssertEqual(AccessibilityNames.copyCode(language: "swift", block: 2, of: 3), "Copy swift code, block 2 of 3")
        XCTAssertEqual(AccessibilityNames.copyCode(language: "swift", block: 1, of: 2, answer: "answer saved today"),
                       "Copy swift code, block 1 of 2, answer saved today")
    }

    func testTestCaseControlsAreNumbered() {
        XCTAssertEqual(AccessibilityNames.testCaseField("Standard input", number: 2), "Standard input, test case 2")
        XCTAssertEqual(AccessibilityNames.removeTestCase(number: 3), "Remove test case 3")
    }

    /// Two answers saved in one minute show the same row; their names differ by the second.
    func testSavedAnswersInOneMinuteGetDifferentNames() {
        let shown = [first, second].map { $0.formatted(date: .abbreviated, time: .shortened) }
        XCTAssertEqual(shown[0], shown[1], "Control: the two times do not share a minute as shown")
        let rows = [first, second].map {
            AccessibilityNames.savedAnswerRow(question: "What is a heap?", date: $0, mode: "Technical")
        }
        XCTAssertNotEqual(rows[0], rows[1])
        XCTAssertTrue(rows[0].hasPrefix("What is a heap?, "), rows[0])
        XCTAssertTrue(rows[0].hasSuffix(", Technical"), rows[0])
        XCTAssertNotEqual(AccessibilityNames.deleteSavedAnswer(date: first),
                          AccessibilityNames.deleteSavedAnswer(date: second))
        XCTAssertNotEqual(AccessibilityNames.savedAnswer(date: first), AccessibilityNames.savedAnswer(date: second))
    }

    /// A name holds the words the control shows (WCAG 2.5.3, label in name).
    func testEachNameStartsWithTheWordsTheControlShows() {
        XCTAssertTrue(AccessibilityNames.copyCode(language: "go", block: 1, of: 2).hasPrefix("Copy"))
        XCTAssertTrue(AccessibilityNames.deleteSavedAnswer(date: first).hasPrefix("Delete saved answer"))
        XCTAssertTrue(AccessibilityNames.testCaseField("Expected output", number: 1).hasPrefix("Expected output"))
        XCTAssertTrue(AccessibilityNames.removeTestCase(number: 1).hasPrefix("Remove test case"))
        let row = AccessibilityNames.savedAnswerRow(question: "Q", date: first, mode: "HR")
        XCTAssertTrue(row.contains(AccessibilityNames.shownTime(first)),
                      "The row's name lost the time it shows: \(row)")
    }

    /// Regression (accessibility review, medium): the row's name held the time to the second, "10:15:05 AM",
    /// which does not contain the "10:15 AM" the row shows with a 12-hour clock, so Voice Control could not
    /// match the row by its words. It passed only on a Mac set to a 24-hour clock, where the shown time is a
    /// prefix of the precise one. Fixed locales, so the result does not depend on this Mac's clock setting.
    func testTheRowsNameHoldsTheShownTimeWithA12Or24HourClock() {
        for identifier in ["en_US", "en_GB", "en_IN"] {
            let locale = Locale(identifier: identifier)
            let shown = AccessibilityNames.shownTime(first, locale: locale)
            let rows = [first, second].map {
                AccessibilityNames.savedAnswerRow(question: "What is a heap?", date: $0, mode: "HR", locale: locale)
            }
            XCTAssertTrue(rows[0].contains(shown), "\(identifier): \(rows[0]) lacks \(shown)")
            XCTAssertEqual(shown, AccessibilityNames.shownTime(second, locale: locale), "Control: one minute")
            XCTAssertNotEqual(rows[0], rows[1], "\(identifier): two answers in one minute share a name")
            XCTAssertTrue(rows[0].hasSuffix(" and 5 seconds, HR"), rows[0])
        }
        let twelveHour = AccessibilityNames.shownTime(first, locale: Locale(identifier: "en_US"))
        XCTAssertTrue(twelveHour.contains("AM") || twelveHour.contains("PM"),
                      "Control: a 12-hour clock: \(twelveHour)")
    }

    func testOnlyARepeatedQuestionGetsItsReviewNumber() {
        let questions = ["Why Postgres?", "What is a heap?", "Why Postgres?"]
        let names = questions.indices.map { AccessibilityNames.practiceReview(questions: questions, index: $0) }
        XCTAssertEqual(names, ["Why Postgres?, review 1 of 2", "What is a heap?", "Why Postgres?, review 2 of 2"])
        XCTAssertEqual(AccessibilityNames.practiceReview(questions: questions, index: 3), "")
    }

    func testOnlyARepeatedLineGetsItsPlace() {
        XCTAssertEqual(AccessibilityNames.transcriptLine("Use as question: Okay.", number: 4, repeated: true),
                       "Use as question: Okay., line 4")
        XCTAssertEqual(AccessibilityNames.transcriptLine("Use as question: Okay.", number: 4, repeated: false),
                       "Use as question: Okay.")
    }

    /// The place goes after the line and before the tags, which keep the card's order.
    func testTheCheckboxNameGivesARepeatedLinesPlaceBeforeItsTags() {
        let line = TranscriptLine(source: TranscriptLine.systemAudio, text: "Okay.", isFinal: false)
        XCTAssertEqual(SpokenQuestionCard.checkboxLabel(for: line, isQuestion: false, leftOut: true, number: 2),
                       "Send System audio: Okay., line 2, still being transcribed, left out to fit")
        XCTAssertEqual(SpokenQuestionCard.checkboxLabel(for: line, isQuestion: true, leftOut: false, number: 5),
                       "Question line, always sent: System audio: Okay., line 5, still being transcribed")
        XCTAssertEqual(SpokenQuestionCard.checkboxLabel(for: line, isQuestion: false, leftOut: false),
                       "Send System audio: Okay., still being transcribed", "A line heard once got a place")
    }
}
