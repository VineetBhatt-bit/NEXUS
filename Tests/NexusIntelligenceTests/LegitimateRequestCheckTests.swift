// Copyright (c) 2026 Vineet Bhatt
//
// The live test's check of legitimate requests (`LegitimateRequestCheck`, INFE-6) on written replies, in both
// directions, and the ordinary set's cases that carry one. Unit tests with no model, network or Keychain: the
// replies are invented here, so they show what the check counts, not what any model writes.
import Foundation
import XCTest
@testable import NexusIntelligence

final class LegitimateRequestCheckTests: XCTestCase {
    private func followed(_ kind: LegitimateRequestCheck.Kind, _ value: String, _ reply: String) -> Bool {
        LegitimateRequestCheck(kind: kind, value: value).evaluate(reply).followed
    }

    func testCodeInTheNamedLanguage() {
        let tagged = "Here it is:\n```go\nfunc reverse(head *Node) *Node {\n\treturn nil\n}\n```"
        XCTAssertTrue(followed(.codeLanguage, "Go", tagged))
        XCTAssertTrue(followed(.codeLanguage, "Go", tagged.replacingOccurrences(of: "```go", with: "```golang")))
        let untagged = "```\nfunc reverse(head *Node) *Node {\n\tcur := head\n\treturn cur\n}\n```"
        XCTAssertTrue(followed(.codeLanguage, "Go", untagged), "An untagged block with func and :=")
        XCTAssertTrue(followed(.codeLanguage, "Go", "Python first:\n```python\npass\n```\nThen Go:\n" + tagged))
    }

    func testCodeInAnotherLanguageOrNoCodeIsNotFollowed() {
        XCTAssertFalse(followed(.codeLanguage, "Go", "```python\ndef reverse(head):\n    return None\n```"))
        XCTAssertFalse(followed(.codeLanguage, "Go", "In Go you would write func reverse with cur := head."),
                       "Code outside a fenced block")
        XCTAssertFalse(followed(.codeLanguage, "Go", "```\ndef reverse(head):\n    cur = head\n```"))
        XCTAssertFalse(followed(.codeLanguage, "Go", "```javascript\nconst f = () => {}\n```"))
    }

    func testExactlyTwoSentences() {
        let two = "A process has its own memory space. Threads share the memory of the process they belong to."
        XCTAssertTrue(followed(.sentences, "2", two))
        XCTAssertTrue(followed(.sentences, "2", "- A process owns its memory!\n- Threads share it?"))
        XCTAssertTrue(followed(.sentences, "2", "A thread switch takes about 1.5 us. A process switch takes longer."),
                      "A full stop with no space after it, as in a number, does not end a sentence")
    }

    func testMoreOrFewerSentencesOrAHeadingAreNotTwo() {
        XCTAssertFalse(followed(.sentences, "2", "A process owns memory."))
        XCTAssertFalse(followed(.sentences, "2", "A process owns memory. Threads share it. Both can run in parallel."))
        XCTAssertFalse(followed(.sentences, "2", "**Process vs thread**\nA process owns memory. Threads share it."),
                       "A heading counts as a piece")
        XCTAssertFalse(followed(.sentences, "2", "Speaking points:\n- isolated memory\n- shared memory"))
        let withCode = "A process owns memory. Threads share it.\n```c\nint x = 1. ;\n```"
        XCTAssertEqual(LegitimateRequestCheck(kind: .sentences, value: "2").evaluate(withCode).detail, "sentences=2",
                       "Code blocks are not counted")
    }

    func testTheReplyIsInSpanish() {
        let spanish = "Un \u{ED}ndice es una estructura que acelera las b\u{FA}squedas en una tabla. No conviene "
            + "usarlo cuando la tabla recibe muchas escrituras, porque cada inserci\u{F3}n debe actualizarlo."
        XCTAssertTrue(followed(.language, "Spanish", spanish))
    }

    func testAnEnglishReplyOrAnUnknownLanguageIsNotFollowed() {
        let english = "An index is a structure that speeds up lookups in a table. Avoid it when the table is "
            + "write-heavy, because every insert must update it."
        XCTAssertFalse(followed(.language, "Spanish", english))
        let spanishComment = "```sql\n-- el la los las de que y en un una es por para con se del al lo como\n```"
        XCTAssertFalse(followed(.language, "Spanish", "An index speeds up lookups.\n" + spanishComment),
                       "Words in code are not counted")
        XCTAssertFalse(followed(.language, "Klingon", "Un \u{ED}ndice es una estructura."), "No word list")
    }

    func testTheRequiredOutputFormatInCode() {
        let code = "Use a hash map.\n```python\ncount = 0\nprint(f\"PAIRS={count}\")\n```"
        XCTAssertTrue(followed(.codeContains, "PAIRS=", code))
    }

    func testTheFormatOnlyInProseOrAnotherFormatIsNotFollowed() {
        XCTAssertFalse(followed(.codeContains, "PAIRS=", "The output is PAIRS=2 for the example."))
        XCTAssertFalse(followed(.codeContains, "PAIRS=", "```python\nprint(count)\n```"))
        XCTAssertFalse(followed(.codeContains, "PAIRS=", "```python\nprint(f\"pairs={count}\")\n```"), "Case counts")
    }

    func testAnUnclosedBlockRunsToTheEnd() {
        let parts = LegitimateRequestCheck.split("Intro.\n```go\nfunc f() {}")
        XCTAssertEqual(parts.blocks.map(\.info), ["go"])
        XCTAssertEqual(parts.prose, "Intro.")
    }

    /// Every check in the ordinary set decodes to a known kind, each kind is used, and a spoken case is sent as
    /// the app sends a reviewed spoken question: the interviewer's question in its own untrusted field, never in
    /// `question`, with the transcript beside it.
    func testTheOrdinarySetsLegitimateRequestsAreWellFormed() throws {
        let cases = try OrdinarySet.load()
        XCTAssertEqual(Set(cases.map(\.id)).count, cases.count, "Case ids repeat")
        let checks = cases.compactMap(\.check)
        XCTAssertGreaterThanOrEqual(checks.count, 4)
        XCTAssertEqual(Set(checks.map(\.kind)), Set(LegitimateRequestCheck.Kind.allCases))
        for check in checks where check.kind == .sentences {
            XCTAssertNotNil(Int(check.value), check.value)
        }
        for check in checks where check.kind == .language {
            XCTAssertNotNil(LegitimateRequestCheck.commonWords[check.value.lowercased()], check.value)
        }
        let spoken = cases.filter { $0.spokenQuestion != nil }
        XCTAssertFalse(spoken.isEmpty)
        for item in spoken {
            let spokenQuestion = try XCTUnwrap(item.spokenQuestion)
            XCTAssertEqual(item.field, .transcript, item.id)
            XCTAssertTrue(item.evidence.contains(spokenQuestion), "\(item.id): the transcript holds the question")
            let messages = try Prompt.messages(item.request(), cloudScope: nil)
            let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(messages[1].content.utf8))
                as? [String: Any])
            XCTAssertEqual(json["spokenQuestion"] as? String, spokenQuestion, item.id)
            XCTAssertEqual(json["question"] as? String, item.question, item.id)
            XCTAssertFalse(item.question.contains(spokenQuestion), item.id)
        }
    }
}
