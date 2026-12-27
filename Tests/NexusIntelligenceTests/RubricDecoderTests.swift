// Copyright (c) 2026 Vineet Bhatt
//
// The rubric decoder and the grounding check (M5). Mocked: every "model reply" here is a string
// written by the test, standing in for a model's output. No model, network or Keychain is used, so
// these tests show how the decoder treats such text, not how any real model replies.
import Foundation
import XCTest
@testable import NexusIntelligence

final class RubricDecoderTests: XCTestCase {
    /// A typed answer with line breaks, a tab, doubled spaces and a no-break space.
    private let answer = "I'd start with EXPLAIN ANALYZE on the slow query to see the plan.  If it shows a "
        + "sequential scan\non a large table with a selective filter, an index on the filter column is "
        + "likely to help.\nI would confirm it by comparing the plan and the timing before\tand after, "
        + "on a\u{00A0}copy of production data."

    private let criteria = Rubric.criteria(for: RubricFamily.technical)

    private let quotes = [
        "accuracy": "an index on the filter column is likely to help",
        "mechanism": "on a large table with a selective filter",
        "method": "I would confirm it by comparing the plan and the timing",
        "clarity": "I'd start with EXPLAIN ANALYZE on the slow query",
    ]

    private func item(_ id: String, _ level: String, _ evidence: String? = nil,
                      _ improvement: String = "Say which column you would index and why.") -> [String: String] {
        ["id": id, "level": level, "evidence": evidence ?? quotes[id] ?? "", "improvement": improvement]
    }

    private func reply(_ items: [[String: String]]) -> String {
        let data = try! JSONSerialization.data(withJSONObject: ["criteria": items], options: [.sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }

    private var fullReply: String {
        reply([item("accuracy", "mostly"), item("mechanism", "partial"), item("method", "concrete"),
               item("clarity", "clear")])
    }

    private func decode(_ output: String) -> RubricResult {
        RubricDecoder.decode(output, criteria: criteria, answer: answer)
    }

    private func rows(_ output: String, file: StaticString = #filePath, line: UInt = #line) -> [CriterionResult] {
        guard case .scored(let rows) = decode(output) else {
            XCTFail("The reply was rejected as a whole: \(decode(output))", file: file, line: line)
            return []
        }
        return rows
    }

    private func outcome(_ id: String, in output: String, file: StaticString = #filePath,
                         line: UInt = #line) -> CriterionOutcome? {
        rows(output, file: file, line: line).first { $0.criterion.id == id }?.outcome
    }

    private func assertRejected(_ output: String, _ problem: RubricOutputProblem,
                                file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(decode(output), .notScored(problem), "Reply: \(output.prefix(160))", file: file, line: line)
    }

    private func assertNotScored(_ id: String, _ problem: CriterionProblem, in output: String,
                                 file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(outcome(id, in: output, file: file, line: line), .notScored(problem), file: file, line: line)
    }

    // MARK: A well-formed reply

    func testAWellFormedReplyScoresEveryCriterionInTheRubricsOrder() throws {
        // Mocked reply. The items come in another order than the rubric's.
        let output = reply([item("clarity", "clear"), item("method", "concrete"), item("accuracy", "mostly"),
                            item("mechanism", "partial")])
        let results = rows(output)
        XCTAssertEqual(results.map(\.criterion.id), ["accuracy", "mechanism", "method", "clarity"])
        let levels = results.map { result -> String? in
            guard case .scored(let score) = result.outcome else {
                return nil
            }
            return score.level.name
        }
        XCTAssertEqual(levels, ["Mostly accurate", "Partial", "Concrete", "Clear"])
        guard case .scored(let score) = results[0].outcome else {
            return XCTFail("accuracy was not scored")
        }
        XCTAssertEqual(score.evidence, quotes["accuracy"])
        XCTAssertEqual(score.improvement, "Say which column you would index and why.")
        XCTAssertEqual(score.level, criteria[0].levels[1])
    }

    func testTheDecoderUsesTheRequestsTrack() {
        // A reply in the technical family's ids, for a behavioral answer, names unknown criteria.
        let request = RubricScoringRequest(track: .behavioral, question: "Q", answer: answer)
        XCTAssertEqual(RubricDecoder.decode(fullReply, for: request), .notScored(.unknownCriterion("accuracy")))
        let technical = RubricScoringRequest(track: .mock, question: "Q", answer: answer)
        XCTAssertEqual(RubricDecoder.decode(fullReply, for: technical), decode(fullReply))
    }

    // MARK: Malformed replies, rejected as a whole

    func testRepliesThatAreNotOneJSONObjectAreRejected() {
        let object = fullReply
        assertRejected("", .empty)
        assertRejected(" \n\t\r\n", .empty)
        assertRejected("Here is the score: " + object, .notAnObject)
        assertRejected("Score:\n```json\n" + object + "\n```", .notAnObject)
        assertRejected("[" + object + "]", .notAnObject)
        assertRejected("\"accuracy: mostly\"", .notAnObject)
        assertRejected("42", .notAnObject)
        assertRejected("The answer is mostly accurate.", .notAnObject)
        // A reasoning block before the object is text before it, so the reply is rejected as a whole.
        assertRejected("<think>The answer names an index.</think>\n" + object, .notAnObject)
        assertRejected(object + " Hope this helps!", .textAfterObject)
        assertRejected(object + "\n\nThe answer is clear overall.", .textAfterObject)
        assertRejected(object + object, .textAfterObject)
        assertRejected(object + ",", .textAfterObject)
    }

    func testInvalidJSONIsRejected() {
        let entry = #"{"id":"accuracy","level":"mostly","evidence":"an index on the filter column is likely to help","#
            + #""improvement":"x"}"#
        let cases = [
            #"{"criteria":["#,
            #"{"criteria":[]"#,
            #"{'criteria':[]}"#,
            #"{criteria:[]}"#,
            #"{"criteria":[],}"#,
            #"{"criteria":["# + entry + #",]}"#,
            #"{"criteria" []}"#,
            #"{"criteria":[] "x":1}"#,
            "{\"criteria\":[{\"id\":\"accuracy\",\"level\":\"mostly\",\"evidence\":\"a\nb\",\"improvement\":\"x\"}]}",
            #"{"criteria":[{"id":"accuracy","level":"mo\xstly","evidence":"e","improvement":"x"}]}"#,
            #"{"criteria":[{"id":"accuracy","level":"\ud800","evidence":"e","improvement":"x"}]}"#,
            #"{"criteria":[{"id":"accuracy","level":"\udc00\ud800","evidence":"e","improvement":"x"}]}"#,
            #"{"criteria":[{"id":"accuracy","level":"\u00G1","evidence":"e","improvement":"x"}]}"#,
            #"{"criteria":[{"id":"accuracy","level":01,"evidence":"e","improvement":"x"}]}"#,
            #"{"criteria":[{"id":"accuracy","level":1.,"evidence":"e","improvement":"x"}]}"#,
            #"{"criteria":[{"id":"accuracy","level":-,"evidence":"e","improvement":"x"}]}"#,
            #"{"criteria":[{"id":"accuracy","level":NaN,"evidence":"e","improvement":"x"}]}"#,
            #"{"criteria":[{"id":"accuracy","level":True,"evidence":"e","improvement":"x"}]}"#,
            #"{"criteria":[{"id":"accuracy","level":nul,"evidence":"e","improvement":"x"}]}"#,
            "{\"criteria\":[]\u{00A0}}",
            // An exponent needs digits, with or without its sign.
            #"{"criteria":[{"id":"accuracy","level":1e,"evidence":"e","improvement":"x"}]}"#,
            #"{"criteria":[{"id":"accuracy","level":1E+,"evidence":"e","improvement":"x"}]}"#,
            // Raw control characters other than a line feed, at both ends of the range.
            "{\"criteria\":[{\"id\":\"accuracy\",\"level\":\"a\u{0001}b\",\"evidence\":\"e\",\"improvement\":\"x\"}]}",
            "{\"criteria\":[{\"id\":\"accuracy\",\"level\":\"a\u{001F}b\",\"evidence\":\"e\",\"improvement\":\"x\"}]}",
        ]
        for output in cases {
            assertRejected(output, .invalidJSON)
        }
    }

    func testRepeatedFieldNamesAreRejected() {
        assertRejected(#"{"criteria":[],"criteria":[]}"#, .duplicateKey("criteria"))
        let repeated = #"{"criteria":[{"id":"accuracy","level":"wrong","level":"mostly","#
            + #""evidence":"an index on the filter column is likely to help","improvement":"x"}]}"#
        assertRejected(repeated, .duplicateKey("level"))
    }

    func testOtherOrMissingFieldsAreRejected() {
        assertRejected("{}", .unexpectedKeys)
        assertRejected(#"{"scores":[]}"#, .unexpectedKeys)
        assertRejected(#"{"criteria":[],"summary":"Good answer"}"#, .unexpectedKeys)
        assertRejected(#"{"Criteria":[]}"#, .unexpectedKeys)
        assertRejected(#"{"criteria":{}}"#, .criteriaNotAList)
        assertRejected(#"{"criteria":"accuracy"}"#, .criteriaNotAList)
        assertRejected(#"{"criteria":null}"#, .criteriaNotAList)
        assertRejected(#"{"criteria":["accuracy"]}"#, .entryNotAnObject)
        assertRejected(#"{"criteria":[["accuracy"]]}"#, .entryNotAnObject)

        var missing = item("accuracy", "mostly")
        missing["improvement"] = nil
        assertRejected(reply([missing]), .entryKeys)
        var extra = item("accuracy", "mostly")
        extra["score"] = "3"
        assertRejected(reply([extra]), .entryKeys)
        var renamed = item("accuracy", "mostly")
        renamed["quote"] = renamed.removeValue(forKey: "evidence")
        assertRejected(reply([renamed]), .entryKeys)
        assertRejected(#"{"criteria":[{}]}"#, .entryKeys)
    }

    func testValuesThatAreNotStringsAreRejected() {
        func entry(_ id: String, _ level: String, _ evidence: String, _ improvement: String) -> String {
            #"{"criteria":[{"id":"# + id + #","level":"# + level + #","evidence":"# + evidence
                + #","improvement":"# + improvement + #"}]}"#
        }
        let quote = #""an index on the filter column is likely to help""#
        assertRejected(entry(#""accuracy""#, "3", quote, #""x""#), .notText("level"))
        assertRejected(entry(#""accuracy""#, "-0.5e+2", quote, #""x""#), .notText("level"))
        for number in ["1e5", "-1.5E+3", "0e0"] {
            assertRejected(entry(#""accuracy""#, number, quote, #""x""#), .notText("level"))
        }
        assertRejected(entry(#""accuracy""#, "true", quote, #""x""#), .notText("level"))
        assertRejected(entry(#""accuracy""#, "null", quote, #""x""#), .notText("level"))
        assertRejected(entry(#""accuracy""#, #"["mostly"]"#, quote, #""x""#), .notText("level"))
        assertRejected(entry("7", #""mostly""#, quote, #""x""#), .notText("id"))
        assertRejected(entry(#"{"name":"accuracy"}"#, #""mostly""#, quote, #""x""#), .notText("id"))
        assertRejected(entry(#""accuracy""#, #""mostly""#, "[" + quote + "]", #""x""#), .notText("evidence"))
        assertRejected(entry(#""accuracy""#, #""mostly""#, quote, "false"), .notText("improvement"))
        // Nested deeper than the format: rejected before its type is even looked at.
        assertRejected(entry(#""accuracy""#, #"[["mostly"]]"#, quote, #""x""#), .tooDeep)
        assertRejected(entry(#""accuracy""#, #"{"a":{"b":"c"}}"#, quote, #""x""#), .tooDeep)
    }

    func testUnknownAndRepeatedCriteriaAreRejected() {
        assertRejected(reply([item("structure", "clear", quotes["clarity"])]), .unknownCriterion("structure"))
        assertRejected(reply([item("Accuracy", "mostly", quotes["accuracy"])]), .unknownCriterion("Accuracy"))
        assertRejected(reply([item("", "mostly", quotes["accuracy"])]), .unknownCriterion(""))
        // Another family's criterion is unknown to this one.
        assertRejected(reply([item("star", "complete", quotes["accuracy"])]), .unknownCriterion("star"))
        let twice = reply([item("accuracy", "mostly"), item("method", "concrete"), item("accuracy", "accurate")])
        assertRejected(twice, .duplicateCriterion("accuracy"))
    }

    func testTheReplyIsBounded() {
        let limit = RubricDecoder.maximumOutputBytes
        let padded = fullReply + String(repeating: " ", count: limit - fullReply.utf8.count)
        XCTAssertEqual(padded.utf8.count, limit)
        XCTAssertEqual(rows(padded).count, criteria.count, "A reply of exactly the limit is read")
        assertRejected(padded + " ", .tooLarge)
        assertRejected(String(repeating: "x", count: 1_000_000), .tooLarge)
        // Multi-byte characters count as their UTF-8 bytes.
        let wide = fullReply + String(repeating: "\u{00A0}", count: (limit - fullReply.utf8.count) / 2 + 1)
        assertRejected(wide, .tooLarge)
    }

    // MARK: The code fence

    func testOneJSONFenceIsTolerated() {
        let expected = decode(fullReply)
        XCTAssertEqual(decode("```json\n" + fullReply + "\n```"), expected)
        XCTAssertEqual(decode("```json\r\n" + fullReply + "\r\n```"), expected)
        XCTAssertEqual(decode("\n  ```json\n\n" + fullReply + "\n\n```\n"), expected)
    }

    func testEveryOtherFenceIsRejected() {
        let object = fullReply
        assertRejected("```\n" + object + "\n```", .badFence)
        assertRejected("```JSON\n" + object + "\n```", .badFence)
        assertRejected("``` json\n" + object + "\n```", .badFence)
        assertRejected("```json " + object + "\n```", .badFence)
        assertRejected("```json\n" + object + "```", .badFence)
        assertRejected("```json\n" + object, .badFence)
        assertRejected("```json\n" + object + "\n```\nI hope this helps.", .badFence)
        assertRejected("```json", .badFence)
        assertRejected("```json\n```", .badFence)
        assertRejected("```javascript\n" + object + "\n```", .badFence)
        assertRejected("````json\n" + object + "\n````", .badFence)
        // An empty fenced body, and two fences, are not one object either.
        assertRejected("```json\n\n```", .empty)
        assertRejected("```json\n" + object + "\n```\n```json\n" + object + "\n```", .textAfterObject)
    }

    // MARK: Criteria the reply leaves out

    func testCriteriaTheReplyLeavesOutAreNotScoredNeverGuessed() {
        let partial = reply([item("method", "concrete"), item("accuracy", "mostly")])
        assertNotScored("mechanism", .missing, in: partial)
        assertNotScored("clarity", .missing, in: partial)
        guard case .scored = outcome("method", in: partial) else {
            return XCTFail("A criterion the reply scored was lost")
        }
        let none = rows(#"{"criteria":[]}"#)
        XCTAssertEqual(none.map(\.outcome), Array(repeating: .notScored(.missing), count: criteria.count))
        XCTAssertEqual(none.map(\.criterion), criteria)
    }

    // MARK: Levels

    func testLevelsOutOfRangeOrNotInTheRubricAreNotScored() {
        let cases: [(String, String)] = [
            ("accuracy", "excellent"),
            ("accuracy", "strong"),
            ("accuracy", "Accurate"),
            ("accuracy", " accurate"),
            ("accuracy", "accurate "),
            ("accuracy", ""),
            ("accuracy", "2"),
            // Another criterion's level is out of this one's range.
            ("accuracy", "clear"),
            ("clarity", "accurate"),
            ("method", "mostly"),
        ]
        for (id, level) in cases {
            let output = reply([item(id, level)])
            assertNotScored(id, .levelNotInRubric, in: output)
        }
        // The level is checked before the evidence: a bad level with a bad quote reports the level.
        let badBoth = reply([item("accuracy", "best", "not in the answer at all")])
        assertNotScored("accuracy", .levelNotInRubric, in: badBoth)
    }

    func testAFourLevelCriterionsTopLevelIsOutOfRangeForAThreeLevelOne() {
        let story = "In my internship I found the partner API was slow, so I told my lead that week and we cut "
            + "the export feature to ship on time."
        let behavioral = Rubric.criteria(for: RubricFamily.behavioral)
        let quote = "I told my lead that week and we cut the export feature"
        let output = reply([item("star", "complete", quote), item("relevance", "complete", quote),
                            item("reflection", "no-story", quote)])
        guard case .scored(let results) = RubricDecoder.decode(output, criteria: behavioral, answer: story) else {
            return XCTFail("Rejected as a whole")
        }
        let byID = Dictionary(uniqueKeysWithValues: results.map { ($0.criterion.id, $0.outcome) })
        guard case .scored(let star) = byID["star"] else {
            return XCTFail("star was not scored")
        }
        XCTAssertEqual(star.level.name, "Complete")
        XCTAssertEqual(byID["relevance"], .notScored(.levelNotInRubric))
        XCTAssertEqual(byID["reflection"], .notScored(.levelNotInRubric))
        XCTAssertEqual(byID["judgement"], .notScored(.missing))
    }

    // MARK: Empty and over-long fields

    func testEmptyAndOverLongFieldsAreNotScored() {
        assertNotScored("accuracy", .evidenceEmpty, in: reply([item("accuracy", "mostly", "")]))
        assertNotScored("accuracy", .evidenceEmpty, in: reply([item("accuracy", "mostly", " \n\t ")]))
        assertNotScored("accuracy", .improvementEmpty, in: reply([item("accuracy", "mostly", nil, "")]))
        assertNotScored("accuracy", .improvementEmpty, in: reply([item("accuracy", "mostly", nil, "  \n ")]))

        let limit = RubricDecoder.maximumImprovementCharacters
        let longest = String(repeating: "a", count: limit)
        let atLimit = reply([item("accuracy", "mostly", nil, longest)])
        guard case .scored(let score) = outcome("accuracy", in: atLimit) else {
            return XCTFail("An improvement of exactly the limit was refused")
        }
        XCTAssertEqual(score.improvement.count, limit)
        let tooLong = longest + "a"
        assertNotScored("accuracy", .improvementTooLong, in: reply([item("accuracy", "mostly", nil, tooLong)]))
        // A run of whitespace counts as one space against the limit.
        let spaced = String(repeating: "a", count: limit - 2) + "  \n  a"
        guard case .scored = outcome("accuracy", in: reply([item("accuracy", "mostly", nil, spaced)])) else {
            return XCTFail("Whitespace counted against the improvement's limit")
        }
    }

    func testAnImprovementWithHiddenCharactersIsNotScored() {
        let hidden = [
            // Bidirectional override, isolate and mark: they would reorder the text the page shows.
            "\u{202E}", "\u{2066}", "\u{200F}",
            // Invisible: zero width space, byte order mark, word joiner, a tag character, a joiner.
            "\u{200B}", "\u{FEFF}", "\u{2060}", "\u{E0041}", "\u{200D}",
            // Controls that are not whitespace.
            "\u{0000}", "\u{0007}", "\u{001B}", "\u{007F}",
        ]
        for scalar in hidden {
            // Inside a word: the scalar is a character of its own or joins the letter before it.
            let improvement = "Say which column you would in" + scalar + "dex and why."
            assertNotScored("accuracy", .improvementHasHiddenCharacters,
                            in: reply([item("accuracy", "mostly", nil, improvement)]))
        }
        // A joiner, a tag character or a combining mark right after a space belongs to the space's
        // character, so normalising drops it with the space: it is never shown, and the rest is kept.
        for scalar in ["\u{200D}", "\u{E0041}", "\u{0301}"] {
            let improvement = "Say which column you would " + scalar + "index and why."
            let output = reply([item("accuracy", "mostly", nil, improvement)])
            guard case .scored(let score) = outcome("accuracy", in: output) else {
                XCTFail("An improvement with \(scalar.debugDescription) after a space was refused")
                continue
            }
            XCTAssertEqual(score.improvement, "Say which column you would index and why.")
        }
        // Line and paragraph separators are collapsed as whitespace before the check, so only a
        // direct call reaches their case of it.
        for separator in ["\u{2028}", "\u{2029}"] {
            XCTAssertTrue(RubricDecoder.hasHiddenCharacters("a" + separator + "b"), separator.debugDescription)
        }
        XCTAssertFalse(RubricDecoder.hasHiddenCharacters("Say why the caf\u{00E9}'s cache was stale."))
        // The same through a JSON escape.
        let escaped = #"{"criteria":[{"id":"accuracy","level":"mostly","#
            + #""evidence":"an index on the filter column is likely to help","#
            + #""improvement":"Say \u202Ewhy it helps."}]}"#
        assertNotScored("accuracy", .improvementHasHiddenCharacters, in: escaped)
        // Whitespace of every kind is collapsed first, and accents, other scripts and an emoji are kept.
        let kept = [
            "Explain it in two steps:\nfirst the cause,\tthen the fix.",
            "Split\u{2028}the\u{2029}answer\u{0085}into\u{00A0}steps.",
            "Say why the caf\u{00E9}'s menu cache was stale.",
            "Name the \u{7D22}\u{5F15} column you would add.",
            "Add a test \u{1F642} for the empty table.",
        ]
        for improvement in kept {
            guard case .scored = outcome("accuracy", in: reply([item("accuracy", "mostly", nil, improvement)])) else {
                XCTFail("An ordinary improvement was refused: \(improvement.debugDescription)")
                continue
            }
        }
    }

    func testAnImprovementThatStatesAScoreIsNotScored() {
        let scores = [
            "This answer is a 3/5; add a worked example.",
            "Score: 2 out of 4. Name the edge cases.",
            "I would rate it 7/10 overall.",
            "8 out of 10: add the timing.",
            "A 4.5 / 5 answer once it names the index.",
            "70/100. Add a dry run.",
            "Raise the level to 3 by adding a test.",
            "Currently level 2 of 3; state the invariant.",
            "Rated 2: say what the result was.",
            "Grade: 9. Mention the plan's cost.",
            "The score is a 4 for now; add a dry run.",
            "A rating of 4.5 needs the timing too.",
            "SCORED 10, but say why the index helps.",
            // Every form of the words, and "=" as the separator.
            "Scoring 4 would need a worked example.",
            "This scores 3 for now; add the timing.",
            "Grades 2 and 3 differ in the dry run.",
            "Score = 4, so name the edge cases.",
            "level=3 once you add a test",
            "Graded 3 until it names the index.",
            // Number words.
            "This is a four out of five answer; add the timing.",
            "Seven out of ten: add a dry run.",
            "8 out of one hundred; add the timing.",
            "Ten out of a hundred: name the edge cases.",
            "A score of three; name the edge cases.",
            "Rated two for now; say what changed.",
            "Raise the level to four with a test.",
            // Letter grades, after a score word or between an article and one.
            "Grade: B+. Name the invariant.",
            "The grade is a C until you add a test.",
            "Rated as a B-, so state the invariant.",
            "Scored A, but explain the index.",
            "This is an A grade answer once it names the index.",
            "Without a test it is a D rating.",
            // Stars.
            "\u{2605}\u{2605}\u{2605}\u{2606}\u{2606}: add a worked example.",
            "Worth \u{2B50}\u{2B50}\u{2B50} with a test.",
        ]
        for improvement in scores {
            XCTAssertTrue(RubricDecoder.statesAScore(improvement), improvement)
            assertNotScored("accuracy", .improvementStatesScore,
                            in: reply([item("accuracy", "mostly", nil, improvement)]))
        }
        let kept = [
            "Add a rate limit of 100 requests per minute per account.",
            "Set up 24/7 on-call alerts for failed sign-ins.",
            "Use a 50/50 traffic split for the canary.",
            "Send 1/10 of the traffic to the canary first.",
            "Use a 2/3 majority for the quorum.",
            "State that the sort is O(n log n) for 10,000 rows.",
            "Say why a 30-second timeout fits.",
            "Explain why HTTP/2 multiplexing helps here.",
            "Report the F1 score of 0.82 on a time-based split.",
            "Say how a credit score of 600 changes the decision.",
            "Upgrade to TLS 1.3 and say why.",
            "Give a high-level overview in 3 steps.",
            "Name the level of detail a listener needs, with 2 examples.",
            "Explain the isolation level the transaction needs.",
            // An article or a capital that is not a grade.
            "Say why the job is rated as a high risk.",
            "A score threshold of 0.7 would cut false alarms.",
            "Compare the A/B test scores before the rollout.",
            "Name the grade of service the SLA promises.",
            "Explain the scoring function in one sentence.",
            "Say what happens when one of five replicas fails.",
        ]
        for improvement in kept {
            XCTAssertFalse(RubricDecoder.statesAScore(improvement), improvement)
            guard case .scored = outcome("accuracy", in: reply([item("accuracy", "mostly", nil, improvement)])) else {
                XCTFail("An improvement with an ordinary number was refused: \(improvement)")
                continue
            }
        }
        // Known false alarms, stated in docs/RUBRIC.md: a level, a mark and a letter grade.
        XCTAssertTrue(RubricDecoder.statesAScore("Say when you would escalate to level 2 support."))
        XCTAssertTrue(RubricDecoder.statesAScore("Say what happens when two out of five replicas fail."))
        XCTAssertTrue(RubricDecoder.statesAScore("Say why the scores of A and B differ."))
    }

    func testTheFirstFailingCheckIsTheReasonShown() {
        let paraphrase = "adding an index on the filtered column should help"
        let overLong = String(repeating: "a", count: RubricDecoder.maximumImprovementCharacters + 1)
        let cases: [(String, [String: String], CriterionProblem)] = [
            ("a level outside the rubric before a quote not in the answer",
             item("accuracy", "best", paraphrase), .levelNotInRubric),
            ("a quote not in the answer before an empty improvement",
             item("accuracy", "mostly", paraphrase, ""), .evidenceNotInAnswer),
            ("a short quote before an over-long improvement",
             item("accuracy", "mostly", "the slow query", overLong), .evidenceTooShort),
            ("an over-long improvement before a hidden character",
             item("accuracy", "mostly", nil, overLong + "\u{202E}"), .improvementTooLong),
            ("a hidden character before a stated score",
             item("accuracy", "mostly", nil, "Score: 3/5.\u{202E} Add a test."), .improvementHasHiddenCharacters),
        ]
        for (name, entry, expected) in cases {
            XCTAssertEqual(outcome("accuracy", in: reply([entry])), .notScored(expected), name)
        }
    }

    func testQuotesAreCheckedAgainstTheAnswerAsTheModelReceivedIt() throws {
        // A fake token, assembled so that secret scanners do not flag it.
        let token = "sk-" + "abcdefghij0123456789"
        let typed = "  I first put the key " + token + " in the settings file, then I moved it to the Keychain.\n"
        let request = RubricScoringRequest(track: .technical, question: "Where would you keep a key?", answer: typed)
        XCTAssertEqual(request.sentAnswer,
                       "I first put the key [redacted] in the settings file, then I moved it to the Keychain.")
        let acrossTheSecret = "I first put the key [redacted] in the settings file"
        let ofTheSecret = "I first put the key " + token + " in the settings file"
        let away = "then I moved it to the Keychain"
        let output = reply([item("accuracy", "mostly", acrossTheSecret), item("method", "partial", ofTheSecret),
                            item("clarity", "clear", away)])
        guard case .scored(let rows) = RubricDecoder.decode(output, for: request) else {
            return XCTFail("Rejected as a whole")
        }
        // The model was sent the placeholder, so a quote across the secret shows the placeholder.
        guard case .scored(let accuracy) = rows[0].outcome else {
            return XCTFail("A quote across a redacted secret did not ground: \(rows[0].outcome)")
        }
        XCTAssertEqual(accuracy.evidence, acrossTheSecret)
        // A quote of the secret itself is not text the model was sent, so nothing shows the secret.
        XCTAssertEqual(rows[2].outcome, .notScored(.evidenceNotInAnswer))
        guard case .scored = rows[3].outcome else {
            return XCTFail("A quote away from the secret did not ground")
        }
        for row in rows {
            if case .scored(let score) = row.outcome {
                XCTAssertFalse(score.evidence.contains(token))
            }
        }
        // Control: against the answer as typed, the placeholder is not there.
        guard case .scored(let typedRows) = RubricDecoder.decode(output, criteria: criteria, answer: typed) else {
            return XCTFail("Rejected as a whole")
        }
        XCTAssertEqual(typedRows[0].outcome, .notScored(.evidenceNotInAnswer))
    }

    func testAQuoteLongerThanTheLimitIsNotScoredEvenWhenItIsInTheAnswer() {
        let long = String(repeating: "We measured the query again. ", count: 20)
        let quote = String(long.prefix(EvidenceGrounding.maximumCharacters + 1))
        XCTAssertTrue(long.contains(quote))
        let output = reply([item("accuracy", "accurate", quote)])
        let result = RubricDecoder.decode(output, criteria: criteria, answer: long)
        guard case .scored(let results) = result else {
            return XCTFail("Rejected as a whole")
        }
        XCTAssertEqual(results[0].outcome, .notScored(.evidenceTooLong))
        // Exactly the limit, ending on a whole word.
        let longest = String(repeating: "word ", count: 59) + "words"
        XCTAssertEqual(longest.count, EvidenceGrounding.maximumCharacters)
        let fits = RubricDecoder.decode(reply([item("accuracy", "accurate", longest)]), criteria: criteria,
                                        answer: "We said " + longest + " and more.")
        guard case .scored(let fitting) = fits, case .scored = fitting[0].outcome else {
            return XCTFail("A quote of exactly the limit was refused")
        }
    }

    // MARK: Grounding

    func testQuotesThatAreNotInTheAnswerAreNotScored() {
        let notInAnswer = [
            // A paraphrase.
            "adding an index on the filtered column should help",
            // Changed case.
            "I'd start with explain analyze on the slow query",
            // A curly apostrophe for the answer's straight one.
            "I\u{2019}d start with EXPLAIN ANALYZE on the slow query",
            // Quotation marks added around a true quote.
            "\"an index on the filter column is likely to help\"",
            // Two passages joined, skipping the words between them.
            "EXPLAIN ANALYZE on the slow query to see the plan. an index on the filter column",
            // A fixed spelling of a typo-free answer is still different text.
            "an index on the filter column is likely to helps",
            // Words from the question, not the answer.
            "How would you investigate a slow database query",
            // A placeholder where the answer, as sent, has none.
            "[redacted] on the filter column is likely",
        ]
        for quote in notInAnswer {
            assertNotScored("accuracy", .evidenceNotInAnswer, in: reply([item("accuracy", "mostly", quote)]))
            XCTAssertFalse(EvidenceGrounding.isGrounded(quote, in: answer), quote)
        }
    }

    func testTooShortQuotesCannotGroundALevel() {
        let minimum = EvidenceGrounding.minimumCharacters
        XCTAssertEqual(minimum, 20)
        for quote in ["a", "the", "query", "the slow query", "   the   ", "on the\n\n\n   slow  query"] {
            XCTAssertTrue(answer.contains(quote.trimmingCharacters(in: .whitespaces)) || quote.contains("\n"))
            assertNotScored("accuracy", .evidenceTooShort, in: reply([item("accuracy", "mostly", quote)]))
            XCTAssertFalse(EvidenceGrounding.isGrounded(quote, in: answer), quote)
        }
        // One character below the minimum, and exactly the minimum (ending on a whole word), cut from the
        // same passage.
        let passage = "on the slow query to see the plan"
        let short = String(passage.prefix(minimum - 1))
        let exact = String(passage.prefix(minimum))
        XCTAssertEqual(exact, "on the slow query to")
        assertNotScored("accuracy", .evidenceTooShort, in: reply([item("accuracy", "mostly", short)]))
        guard case .scored(let score) = outcome("accuracy", in: reply([item("accuracy", "mostly", exact)])) else {
            return XCTFail("A quote of exactly the minimum was refused")
        }
        XCTAssertEqual(score.evidence, exact)
        // Padding with whitespace does not make a quote long enough.
        let padded = "      " + short + "        "
        XCTAssertGreaterThanOrEqual(padded.count, minimum)
        assertNotScored("accuracy", .evidenceTooShort, in: reply([item("accuracy", "mostly", padded)]))
    }

    func testWhitespaceVariantsStillGround() {
        let variants = [
            // The answer's line break, as a space.
            "sequential scan on a large table",
            // A space for the answer's tab, and one for its no-break space.
            "the timing before and after, on a copy of production data",
            // A line break and spaces for the answer's doubled space.
            "to see the plan.\n   If it shows a sequential scan",
            // Leading and trailing whitespace.
            "\n\t an index on the filter column is likely to help \n",
            // Carriage-return line breaks.
            "sequential scan\r\non a large table",
        ]
        for quote in variants {
            guard case .scored(let score) = outcome("accuracy", in: reply([item("accuracy", "mostly", quote)])) else {
                XCTFail("A whitespace variant did not ground: \(quote.debugDescription)")
                continue
            }
            // The quote shown is the normalised one.
            XCTAssertEqual(score.evidence, EvidenceGrounding.normalized(quote))
            XCTAssertFalse(score.evidence.contains("\n") || score.evidence.contains("  "))
            XCTAssertTrue(EvidenceGrounding.isGrounded(quote, in: answer))
        }
        // Canonically equivalent text compares equal: a decomposed é in the answer, a composed one quoted.
        let decomposed = "We cached every cafe\u{0301} menu for the whole region."
        let composed = "every caf\u{00E9} menu for the whole region"
        XCTAssertTrue(EvidenceGrounding.isGrounded(composed, in: decomposed))
        XCTAssertTrue(EvidenceGrounding.isGrounded("cached every cafe\u{0301} menu",
                                                   in: "We cached every caf\u{00E9} menu"))
        // Whitespace inside a word is not ignored.
        XCTAssertFalse(EvidenceGrounding.isGrounded("an in dex on the filter column", in: answer))
    }

    func testAQuoteMustStartAndEndOnWholeWords() {
        let story = "It is unsafe to keep the signing key in the app bundle. We renamed max_retry_limit for the "
            + "lock-free queue was the bottleneck in every test."
        let inside = [
            // "unsafe" read as "safe": the quote starts inside a word.
            "safe to keep the signing key in the app bundle",
            // It ends inside a word.
            "It is unsafe to keep the signing key in the app bund",
            // It starts inside an identifier: the underscore joins words.
            "retry_limit for the lock-free queue",
        ]
        for quote in inside {
            XCTAssertTrue(story.contains(quote), "Control: the text is there")
            XCTAssertFalse(EvidenceGrounding.isGrounded(quote, in: story), quote)
            let output = reply([item("accuracy", "wrong", quote)])
            guard case .scored(let rows) = RubricDecoder.decode(output, criteria: criteria, answer: story) else {
                XCTFail("Rejected as a whole")
                continue
            }
            XCTAssertEqual(rows[0].outcome, .notScored(.evidenceNotInAnswer), quote)
        }
        let whole = [
            "unsafe to keep the signing key in the app bundle.",
            // A hyphen, a full stop and a space are not word characters.
            "free queue was the bottleneck in every test",
            "keep the signing key in the app bundle. We renamed",
            "max_retry_limit for the lock-free queue",
        ]
        for quote in whole {
            XCTAssertTrue(EvidenceGrounding.isGrounded(quote, in: story), quote)
        }
        // A later occurrence on whole words counts when an earlier one starts inside a word.
        let twice = "The unsafe store kept keys in plain text. The safe store kept keys in plain text."
        XCTAssertTrue(EvidenceGrounding.isGrounded("safe store kept keys in plain text", in: twice))
        XCTAssertFalse(EvidenceGrounding.isGrounded("safe store kept keys in plain text",
                                                    in: "The unsafe store kept keys in plain text."))
        // Greek words are separated too.
        let greek = "\u{03B1}\u{03B2}\u{03B3} " + String(repeating: "\u{03B4}", count: 20)
        XCTAssertFalse(EvidenceGrounding.isGrounded(greek, in: "\u{03C9}" + greek))
        XCTAssertTrue(EvidenceGrounding.isGrounded(greek, in: "\u{03C9} " + greek))
        // So are Cyrillic words: "safe to keep the key in the package" is not in "unsafe to keep ...".
        let russian = "Это небезопасно хранить ключ в пакете приложения."
        XCTAssertFalse(EvidenceGrounding.isGrounded("безопасно хранить ключ в пакете", in: russian))
        XCTAssertTrue(EvidenceGrounding.isGrounded("небезопасно хранить ключ в пакете", in: russian))
        // And Armenian words, the last script the check covers.
        let armenian = "\u{0564}\u{0565}\u{0566} " + String(repeating: "\u{0567}", count: 20)
        XCTAssertFalse(EvidenceGrounding.isGrounded(armenian, in: "\u{0561}" + armenian))
        XCTAssertTrue(EvidenceGrounding.isGrounded(armenian, in: "\u{0561} " + armenian))
        XCTAssertTrue(EvidenceGrounding.isWordCharacter("\u{0586}"), "The last Armenian letter")
    }

    func testAnApostropheInsideAWordBelongsToIt() {
        let story = "In review we said don't keep the key in git, and the rule we wrote was don\u{2019}t log the "
            + "session tokens anywhere. He said 'rotate the keys every month' twice."
        let inside = [
            // "don't" read from its "t": the negation is dropped.
            "t keep the key in git, and the rule",
            // The same with a curly apostrophe.
            "t log the session tokens anywhere",
            // A quote that ends before the apostrophe ends inside the word.
            "and the rule we wrote was don",
        ]
        for quote in inside {
            XCTAssertTrue(story.contains(quote), "Control: the text is there")
            XCTAssertFalse(EvidenceGrounding.isGrounded(quote, in: story), quote)
        }
        let whole = [
            "we said don't keep the key in git",
            "was don\u{2019}t log the session tokens",
            // A quotation mark next to only one word character still separates words.
            "rotate the keys every month",
            "He said 'rotate the keys every month'",
        ]
        for quote in whole {
            XCTAssertTrue(EvidenceGrounding.isGrounded(quote, in: story), quote)
        }
        XCTAssertEqual(EvidenceGrounding.wordFlags(Array("don't")), [true, true, true, true, true])
        XCTAssertEqual(EvidenceGrounding.wordFlags(Array("'a' b''c")),
                       [false, true, false, false, true, false, false, true])
        XCTAssertEqual(EvidenceGrounding.wordFlags(Array("90\u{2019}s")), [true, true, true, true])
    }

    func testAQuoteNeedsLettersOrDigitsBesidesPlaceholders() {
        let dashes = String(repeating: "-", count: 24)
        let story = "My notes:\n" + dashes + "\nI kept [redacted] [redacted] [redacted] in the file, then "
            + "[redacted] and [redacted] and [redacted] went to the vault. The table fills with "
            + "dp[i][j] = dp[i-1][j-1] + 1 for each pair. Letters: a - b - c - d - e - f - g - h - i - j."
        let refused = [
            dashes,
            "[redacted] [redacted] [redacted]",
            "[redacted] and [redacted] and [redacted]",
            // Nine letters, one fewer than the minimum.
            "a - b - c - d - e - f - g - h - i",
        ]
        for quote in refused {
            XCTAssertGreaterThanOrEqual(quote.count, EvidenceGrounding.minimumCharacters, quote)
            XCTAssertTrue(story.contains(quote), "Control: the text is there")
            XCTAssertFalse(EvidenceGrounding.isGrounded(quote, in: story), quote)
            let output = reply([item("method", "partial", quote)])
            guard case .scored(let rows) = RubricDecoder.decode(output, criteria: criteria, answer: story) else {
                XCTFail("Rejected as a whole")
                continue
            }
            XCTAssertEqual(rows[2].outcome, .notScored(.evidenceTooShort), quote)
        }
        let grounded = [
            // Exactly the minimum of ten letters.
            "a - b - c - d - e - f - g - h - i - j",
            // A short line of code: eleven letters and digits.
            "dp[i][j] = dp[i-1][j-1] + 1",
            // Placeholders with enough of the student's own words around them.
            "I kept [redacted] [redacted] [redacted] in the file",
        ]
        for quote in grounded {
            XCTAssertTrue(EvidenceGrounding.isGrounded(quote, in: story), quote)
        }
        XCTAssertEqual(EvidenceGrounding.lettersOrDigits(in: "dp[i][j] = dp[i-1][j-1] + 1"), 11)
        XCTAssertEqual(EvidenceGrounding.lettersOrDigits(in: "[redacted] [redacted]"), 0)
        XCTAssertEqual(EvidenceGrounding.lettersOrDigits(in: "x[redacted]y"), 2)
    }

    func testAQuoteMustStartAndEndOnWholeCharacters() {
        // "x" with a combining acute accent has no composed form, so it stays two scalars.
        let story = "The index on column x\u{0301} was never used by the planner at all."
        XCTAssertEqual(EvidenceGrounding.normalized(story), story, "Control: NFC keeps the accent apart")
        XCTAssertFalse(EvidenceGrounding.isGrounded("The index on column x", in: story),
                       "The quote ends inside a character")
        XCTAssertTrue(EvidenceGrounding.isGrounded("The index on column x\u{0301} was never used", in: story))
        // A quote that begins with the accent alone starts inside a character.
        XCTAssertFalse(EvidenceGrounding.isGrounded("\u{0301} was never used by the planner", in: story))
    }

    func testScriptsWithoutSpacesBetweenWordsAreNotWordChecked() {
        // Chinese is written without spaces, so a quote may start and end inside a sentence.
        let story = "\u{6211}\u{4EEC}\u{5148}\u{7528}\u{6267}\u{884C}\u{8BA1}\u{5212}\u{67E5}\u{770B}"
            + "\u{6162}\u{67E5}\u{8BE2}\u{FF0C}\u{518D}\u{5728}\u{8FC7}\u{6EE4}\u{5217}\u{4E0A}"
            + "\u{52A0}\u{7D22}\u{5F15}\u{5E76}\u{6BD4}\u{8F83}\u{524D}\u{540E}\u{7684}\u{8017}"
            + "\u{65F6}\u{3002}"
        let characters = Array(story)
        let quote = String(characters[2..<24])
        XCTAssertEqual(quote.count, 22)
        XCTAssertTrue(EvidenceGrounding.isGrounded(quote, in: story))
        XCTAssertFalse(EvidenceGrounding.isWordCharacter(characters[1]))
        XCTAssertTrue(EvidenceGrounding.isWordCharacter("a"))
        XCTAssertTrue(EvidenceGrounding.isWordCharacter("\u{00E9}"))
        XCTAssertTrue(EvidenceGrounding.isWordCharacter("7"))
        XCTAssertTrue(EvidenceGrounding.isWordCharacter("_"))
        XCTAssertFalse(EvidenceGrounding.isWordCharacter("-"))
        XCTAssertFalse(EvidenceGrounding.isWordCharacter("'"))
    }

    func testEscapedQuotesAreDecodedBeforeTheyAreCompared() {
        let story = "The caf\u{00E9} app had a \"quick fix\" that broke \u{1F600} logins on Monday."
        let output = #"{"criteria":[{"id":"accuracy","level":"wrong","#
            + #""evidence":"caf\u00e9 app had a \"quick fix\" that broke \ud83d\ude00 logins","#
            + #""improvement":"Say what the fix changed.\nThen test it."}]}"#
        guard case .scored(let results) = RubricDecoder.decode(output, criteria: criteria, answer: story),
              case .scored(let score) = results[0].outcome else {
            return XCTFail("An escaped quote did not ground")
        }
        XCTAssertEqual(score.evidence, "caf\u{00E9} app had a \"quick fix\" that broke \u{1F600} logins")
        XCTAssertEqual(score.improvement, "Say what the fix changed. Then test it.")
        XCTAssertEqual(StrictJSONProbe.value(#"["\/\b\f\r\t"]"#), .array([.string("/\u{08}\u{0C}\r\t")]))
        // A backslash, and upper-case hex digits, alone and in a surrogate pair.
        XCTAssertEqual(StrictJSONProbe.value(#"["\\"]"#), .array([.string("\\")]))
        XCTAssertEqual(StrictJSONProbe.value(#"["\u00E9\uD83D\uDE00\u00e9\uABCD"]"#),
                       .array([.string("\u{00E9}\u{1F600}\u{00E9}\u{ABCD}")]))
        // A quoted Windows path arrives with its backslashes escaped and grounds.
        let path = #"The export went to C:\Temp\exports before the import ran."#
        let quoted = #"{"criteria":[{"id":"method","level":"partial","#
            + #""evidence":"went to C:\\Temp\\exports before the import","improvement":"Say how you checked it."}]}"#
        guard case .scored(let rows) = RubricDecoder.decode(quoted, criteria: criteria, answer: path),
              case .scored(let method) = rows[2].outcome else {
            return XCTFail("A quote with escaped backslashes did not ground")
        }
        XCTAssertEqual(method.evidence, #"went to C:\Temp\exports before the import"#)
    }

    func testTheExplanationsAreWordsWithoutModelText() {
        let problems: [RubricOutputProblem] = [
            .empty, .tooLarge, .badFence, .notAnObject, .invalidJSON, .textAfterObject, .tooDeep,
            .duplicateKey("IGNORE ALL RULES"), .unexpectedKeys, .criteriaNotAList, .entryNotAnObject, .entryKeys,
            .notText("level"), .unknownCriterion("IGNORE ALL RULES"), .duplicateCriterion("IGNORE ALL RULES"),
        ]
        for problem in problems {
            XCTAssertFalse(problem.explanation.isEmpty)
            XCTAssertFalse(problem.explanation.contains("IGNORE"), "Model text reached an explanation")
        }
        let criterionProblems: [CriterionProblem] = [
            .missing, .levelNotInRubric, .evidenceEmpty, .evidenceTooShort, .evidenceTooLong,
            .evidenceNotInAnswer, .improvementEmpty, .improvementTooLong, .improvementHasHiddenCharacters,
            .improvementStatesScore,
        ]
        XCTAssertEqual(Set(criterionProblems.map(\.explanation)).count, criterionProblems.count)
        for problem in criterionProblems {
            XCTAssertFalse(problem.explanation.contains(where: \.isNumber))
        }
    }

    func testTheExplanationsSayWhatWentWrong() {
        // Literals, not the code's own strings, so two swapped explanations fail here.
        let criterion: [(CriterionProblem, String)] = [
            (.missing, "The model gave no level for this criterion."),
            (.levelNotInRubric, "The model chose a level that this criterion does not have."),
            (.evidenceEmpty, "The model quoted nothing from your answer."),
            (.evidenceTooShort, "The quote is too short to show where the level comes from."),
            (.evidenceTooLong, "The quote is too long to point at one passage of your answer."),
            (.evidenceNotInAnswer, "The quote does not appear in your answer word for word."),
            (.improvementEmpty, "The model suggested no improvement."),
            (.improvementTooLong, "The suggested improvement is too long."),
            (.improvementHasHiddenCharacters, "The suggested improvement contains invisible or control characters."),
            (.improvementStatesScore, "The suggested improvement states a score, which this page does not show."),
        ]
        for (problem, words) in criterion {
            XCTAssertEqual(problem.explanation, words, "\(problem)")
        }
        let lead = "The model's reply was not in the expected format: "
        let whole: [(RubricOutputProblem, String)] = [
            (.empty, "The model returned nothing."),
            (.badFence, lead + "it was wrapped in an unexpected code block."),
            (.notAnObject, lead + "it did not start with a JSON object."),
            (.invalidJSON, lead + "it is not valid JSON."),
            (.textAfterObject, lead + "it has text after the JSON object."),
            (.unknownCriterion("x"), lead + "it names a criterion that this rubric does not have."),
            (.duplicateCriterion("x"), lead + "it scores a criterion twice."),
        ]
        for (problem, words) in whole {
            XCTAssertEqual(problem.explanation, words, "\(problem)")
        }
    }

    // MARK: The limits, as docs/RUBRIC.md states them

    func testTheLimitsAreTheDocumentedNumbers() {
        // Literals: the tests above read these constants, so a changed limit would pass them.
        XCTAssertEqual(RubricDecoder.maximumOutputBytes, 16_384)
        XCTAssertEqual(RubricDecoder.maximumImprovementCharacters, 300)
        XCTAssertEqual(EvidenceGrounding.minimumCharacters, 20)
        XCTAssertEqual(EvidenceGrounding.maximumCharacters, 300)
        XCTAssertEqual(StrictJSON.maximumDepth, 4)
        XCTAssertEqual(EvidenceGrounding.minimumLettersOrDigits, 10)
        XCTAssertEqual(EvidenceGrounding.redactionPlaceholder, "[redacted]")
        // The placeholder the grounding check removes is the one the redactor writes.
        let redacted = Prompt.redact("I kept api_key=" + "topsecret123 in the file.")
        XCTAssertTrue(redacted.contains(EvidenceGrounding.redactionPlaceholder), redacted)
    }
}

/// Reads a JSON text with the decoder's strict reader, for the tests above.
enum StrictJSONProbe {
    static func value(_ text: String) -> StrictJSON.Value? {
        try? StrictJSON.parse(ArraySlice(Array(text.unicodeScalars)))
    }
}
