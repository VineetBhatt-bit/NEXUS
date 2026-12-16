// Copyright (c) 2026 Vineet Bhatt
// Edge cases of the redaction benchmark's scoring core (harness step 3). These expected values are hand-derived from
// PROTOCOL.md, TEMPLATE_FORMAT.md and the step's spec; they are not the oracle's (ScoringCoreTests.swift holds those).
// The code under test is the real scoring code, and nothing is mocked. No string here is a real or real-looking
// secret: the card rows are the networks' published test numbers or plain digit patterns.

import XCTest

final class ScoringCoreEdgeTests: XCTestCase {
    // MARK: - Outcomes and severity

    func testOutcomesAreOrderedFromMaskedToExposed() {
        XCTAssertLessThan(SpanOutcome.masked, .partlyExposed)
        XCTAssertLessThan(SpanOutcome.partlyExposed, .exposed)
        XCTAssertEqual([SpanOutcome.partlyExposed, .exposed, .masked].max(), .exposed)
    }

    func testOverlappingSurvivingRunsCoverEachPositionOnce() {
        // "abcde" covers positions 0-4 and "defgh" covers 3-7: 8 positions, the longest run 5.
        let scored = SpanScoring.scored(span: "abcdefghij", output: "abcde xx defgh", multiLine: false)
        XCTAssertEqual(scored.outcome, .partlyExposed)
        XCTAssertEqual(scored.severity, Severity(longestRun: 5, coveredByRunsOf4: 8, length: 10))
    }

    func testSeverityLengthIsCountedAfterTheNormalFormStep() {
        // The NFD span holds 10 scalars and its NFC form 9; "latte" survives.
        let severity = SpanScoring.severity(span: "cafe\u{301}latte", output: "[redacted]latte", multiLine: false)
        XCTAssertEqual(severity, Severity(longestRun: 5, coveredByRunsOf4: 5, length: 9))
    }

    func testRunsOfThreeLeaveALongSpanMasked() {
        // No 4 consecutive scalars survive, though 7 of 8 do.
        XCTAssertEqual(SpanScoring.outcome(span: "abcdefgh", output: "abc-def-gh", multiLine: false), .masked)
    }

    // MARK: - Reference text

    func testTranscriptReferenceTrimsUnicodeSpacesAndLineSeparators() {
        let trimmed: [(input: String, reference: String)] = [
            ("\u{2003}line\u{3000}", "line"),
            ("\u{A0}line\u{2028}", "line"),
            ("\u{85}line\u{2029}", "line"),
            ("\u{0B}\u{0C}\rline\r\n", "line"),
        ]
        for testCase in trimmed {
            let reference = ScoredPath.transcriptExcerpt.reference(for: testCase.input)
            XCTAssertTrue(reference.utf8.elementsEqual(testCase.reference.utf8), testCase.reference)
        }
    }

    func testTranscriptReferenceKeepsInformationSeparators() {
        // U+001C to U+001F are not in .whitespacesAndNewlines (Python's str.strip would remove them).
        let input = "\u{1C}line\u{1F}"
        XCTAssertTrue(ScoredPath.transcriptExcerpt.reference(for: input).utf8.elementsEqual(input.utf8))
    }

    func testOtherPathsUseTheInputUnchanged() {
        let input = "\u{2003} line \n"
        for path in [ScoredPath.text, .promptRedact, .screenToPrompt] {
            XCTAssertTrue(path.reference(for: input).utf8.elementsEqual(input.utf8))
        }
    }

    // MARK: - Collateral

    func testCollateralComparesScalarsWithoutTheNormalFormStep() {
        // Non-span text "café=" (5 scalars, é precomposed). An NFD output keeps c, a, f and = only.
        let decomposed = SpanScoring.collateral(item: "caf\u{E9}=QQQQ", spanRanges: [5..<9],
                                                output: "cafe\u{301}=[redacted]")
        XCTAssertEqual(decomposed.lost, 1)
        XCTAssertEqual(decomposed.total, 5)
        let precomposed = SpanScoring.collateral(item: "caf\u{E9}=QQQQ", spanRanges: [5..<9],
                                                 output: "caf\u{E9}=[redacted]")
        XCTAssertEqual(precomposed.lost, 0)
        XCTAssertEqual(precomposed.total, 5)
    }

    // MARK: - Statistics

    func testNearestRankIsExactForAnIntegralPercent() {
        // ceil(7 / 100 * 100) is 7; dividing first in floating point gives 7.000000000000001 and rank 8.
        XCTAssertEqual(Stats.nearestRankPercentile((1...100).map(Double.init), 7), 7)
        XCTAssertEqual(Stats.nearestRankPercentile([4, 2], 0), 2, "the rank is at least 1")
    }

    func testBonferroniZRisesWithTheNumberOfIntervals() {
        let values = [1, 2, 10, 71, 95, 140].map { Stats.bonferroniZ(intervals: $0) }
        XCTAssertEqual(values, values.sorted())
        // k = 1 is the plain 95 % two-sided quantile.
        XCTAssertEqual(values[0], 1.959964, accuracy: 1e-6)
    }

    // MARK: - Tally

    func testCellKeysCompareScalarsNotCanonicalEquivalence() {
        let kelvin = "TO\u{212A}-JWT"
        XCTAssertTrue(kelvin == "TOK-JWT", "Swift's String equality treats U+212A as K")
        XCTAssertNotEqual(CellKey(category: kelvin, row: nil), CellKey(category: "TOK-JWT", row: nil))
        XCTAssertEqual(CellKind(category: kelvin), .other)
        XCTAssertEqual(CellKind(category: "SRC-FIXTURE"), .ordinary)
        XCTAssertEqual(CellKind(category: "GAP-JWE"), .knownGap)
    }

    func testUnlistedCategoriesTakeTheKindTheirPrefixNames() {
        XCTAssertEqual(CellKind(category: "ORD-UNLISTED"), .ordinary)
        XCTAssertEqual(CellKind(category: "POL-UNLISTED"), .policy)
        XCTAssertEqual(CellKind(category: "OTHER"), .other)
        XCTAssertEqual(CellKind(category: "TOK-UNLISTED"), .other)
    }

    func testAnOtherTemplateFormsAnInternalSecretCell() throws {
        // Internal only: the protocol reports OTHER secrets by shape (held-out split, a later step), so no report
        // uses this pooled cell. It pins only that an OTHER template is scored as a secret cell.
        let span = ScoredSpan(category: "OTHER", kind: .secret, tagged: false, outcome: .masked, severity: nil)
        let item = ScoredItem(itemID: "OTHER/a#1", templateID: "OTHER/a", templateCategory: "OTHER", templateRow: nil,
                              unitKey: [1], altered: true, collateral: (0, 4), spans: [span])
        let cells = Tally.make([item])
        let cell = try XCTUnwrap(cells[CellKey(category: "OTHER", row: nil)]?.secret)
        XCTAssertEqual(cell.kind, .other)
        XCTAssertEqual(cell.units, 1)
        XCTAssertEqual(cell.unitsAllMasked, 1)
        XCTAssertEqual(cell.spanRecall, 1)
    }

    func testARowIsKeptOnlyForRowedCategories() {
        XCTAssertEqual(CellKey.of(category: "WEBHOOK-SLACK", templateRow: .bare).row, .bare)
        XCTAssertEqual(CellKey.of(category: "PEM-PRIVATE", templateRow: .assigned).row, .assigned)
        XCTAssertNil(CellKey.of(category: "PII-EMAIL", templateRow: .assigned).row)
        XCTAssertNil(CellKey.of(category: "GAP-TOK-SLACK-OTHER", templateRow: .bare).row)
    }

    // MARK: - Severity summaries, low n and an empty tally

    private func secretItem(template: Int, index: Int, outcome: SpanOutcome = .masked,
                            severity: Severity? = nil) -> ScoredItem {
        let span = ScoredSpan(category: "PII-EMAIL", kind: .secret, tagged: false, outcome: outcome, severity: severity)
        return ScoredItem(itemID: "PII-EMAIL/t\(template)#\(index)", templateID: "PII-EMAIL/t\(template)",
                          templateCategory: "PII-EMAIL", templateRow: nil, unitKey: [UInt32(template)], altered: false,
                          collateral: nil, spans: [span])
    }

    func testSeverityMediansAndMaximaOverSeveralSpans() throws {
        let severities = [Severity(longestRun: 4, coveredByRunsOf4: 4, length: 10),
                          Severity(longestRun: 6, coveredByRunsOf4: 6, length: 10),
                          Severity(longestRun: 5, coveredByRunsOf4: 8, length: 10),
                          Severity(longestRun: 8, coveredByRunsOf4: 8, length: 16)]
        let three = (0..<3).map {
            secretItem(template: 0, index: $0, outcome: .partlyExposed, severity: severities[$0])
        }
        let odd = try XCTUnwrap(Tally.make(three)[CellKey(category: "PII-EMAIL", row: nil)]?.secret)
        XCTAssertEqual(odd.spanRecall, 0)
        XCTAssertEqual(odd.partialExposure, 1)
        XCTAssertEqual(odd.severity?.longestRun.median, 5)
        XCTAssertEqual(odd.severity?.longestRun.max, 6)
        XCTAssertEqual(odd.severity?.coveredShare.median ?? -1, 0.6, accuracy: 1e-12)
        XCTAssertEqual(odd.severity?.coveredShare.max ?? -1, 0.8, accuracy: 1e-12)
        XCTAssertEqual(odd.severity?.longestShare.median ?? -1, 0.5, accuracy: 1e-12)
        XCTAssertEqual(odd.severity?.longestShare.max ?? -1, 0.6, accuracy: 1e-12)
        let four = (0..<4).map { secretItem(template: 0, index: $0, outcome: .partlyExposed, severity: severities[$0]) }
        let even = try XCTUnwrap(Tally.make(four)[CellKey(category: "PII-EMAIL", row: nil)]?.secret)
        XCTAssertEqual(even.severity?.longestRun.median, 5.5)
        XCTAssertEqual(even.severity?.longestRun.max, 8)
        XCTAssertEqual(even.severity?.coveredShare.median ?? -1, 0.55, accuracy: 1e-12)
        XCTAssertEqual(even.severity?.coveredShare.max ?? -1, 0.8, accuracy: 1e-12)
        XCTAssertEqual(even.severity?.longestShare.median ?? -1, 0.5, accuracy: 1e-12)
        XCTAssertEqual(even.severity?.longestShare.max ?? -1, 0.6, accuracy: 1e-12)
    }

    func testLowNBoundariesOfSecretOrdinaryAndPolicyCells() throws {
        let key = CellKey(category: "PII-EMAIL", row: nil)
        func secret(units: Int, spans: Int) throws -> SecretCell {
            let items = (0..<spans).map { secretItem(template: $0 % units, index: $0) }
            return try XCTUnwrap(Tally.make(items)[key]?.secret)
        }
        XCTAssertFalse(try secret(units: 5, spans: 30).isLowN, "30 spans in 5 templates")
        XCTAssertTrue(try secret(units: 5, spans: 29).isLowN, "29 spans")
        XCTAssertTrue(try secret(units: 4, spans: 30).isLowN, "4 templates")
        func ordinary(items count: Int) throws -> OrdinaryCell {
            let items = (0..<count).map {
                ScoredItem(itemID: "ORD-SQL/t#\($0)", templateID: "ORD-SQL/t", templateCategory: "ORD-SQL",
                           templateRow: nil, unitKey: [1], altered: false, collateral: nil, spans: [])
            }
            return try XCTUnwrap(Tally.make(items)[CellKey(category: "ORD-SQL", row: nil)]?.ordinary)
        }
        XCTAssertFalse(try ordinary(items: 30).isLowN, "30 items")
        XCTAssertTrue(try ordinary(items: 29).isLowN, "29 items")
        func policy(units: Int, spans: Int) throws -> PolicyCell {
            let items = (0..<spans).map { index -> ScoredItem in
                let span = ScoredSpan(category: "POL-EXAMPLE-EMAIL", kind: .policy, tagged: false, outcome: .exposed,
                                      severity: nil)
                return ScoredItem(itemID: "POL-EXAMPLE-EMAIL/t\(index % units)#\(index)",
                                  templateID: "POL-EXAMPLE-EMAIL/t\(index % units)",
                                  templateCategory: "POL-EXAMPLE-EMAIL", templateRow: nil,
                                  unitKey: [UInt32(index % units)], altered: false, collateral: nil, spans: [span])
            }
            return try XCTUnwrap(Tally.make(items)[CellKey(category: "POL-EXAMPLE-EMAIL", row: nil)]?.policy)
        }
        XCTAssertFalse(try policy(units: 5, spans: 30).isLowN, "30 policy spans in 5 templates")
        XCTAssertTrue(try policy(units: 5, spans: 29).isLowN, "29 policy spans")
        XCTAssertTrue(try policy(units: 4, spans: 30).isLowN, "4 templates")
    }

    func testCollateralInputClipsSpansToTheTrimmedItem() {
        // "  ab=QQ " trimmed is "ab=QQ" (scalars 2..<7). A span 1..<6 reaches into the leading trim, so it is
        // clipped to 2..<6 and shifted to 0..<4; a span 0..<2 lies wholly in the trim and is dropped.
        let input = ScoredPath.transcriptExcerpt.collateralInput(item: "  ab=QQ ", spanRanges: [1..<6, 0..<2])
        XCTAssertEqual(Array(input.item.unicodeScalars), Array("ab=QQ".unicodeScalars))
        XCTAssertEqual(input.spanRanges, [0..<4])
        let untouched = ScoredPath.text.collateralInput(item: "  ab=QQ ", spanRanges: [1..<6, 0..<2])
        XCTAssertEqual(untouched.spanRanges, [1..<6, 0..<2])
    }

    func testAnEmptyTallyHasNoCells() {
        XCTAssertTrue(Tally.make([]).isEmpty)
    }

    // MARK: - Card-like rows

    func testEveryCardRowWindowIsCounted() {
        // TEMPLATE_FORMAT.md, item check 4: "1111 2222 3333 4444" and "2222 3333 4444 5555" are both card rows,
        // since neither has a digit directly before or after it. The oracle agrees (ScoringCoreTests).
        let plain = CardLike.corpusShare([("ORD-CARD-ROW", "matrix 1111 2222 3333 4444 5555")])
        XCTAssertEqual(plain.cardLike, 0)
        XCTAssertEqual(plain.rows, 2)
        // A card-like second window is found, as item check 4 must find it.
        let second = CardLike.corpusShare([("POL-CARD-ROW-LIKE", "1111 4111 1111 1111 1111")])
        XCTAssertEqual(second.cardLike, 1)
        XCTAssertEqual(second.rows, 2)
    }

    func testCardRowsAreReadLineByLineAndOnlyInTheirCategories() {
        let share = CardLike.corpusShare([
            ("POL-CARD-ROW-LIKE", "4111 1111 1111 1111\n5500-0000-0000-0004"),
            ("PII-CARD-4X4", "4111 1111 1111 1111"),
            ("ORD-YEAR-ROW", "2021 2022 2023 2024"),
        ])
        XCTAssertEqual(share.cardLike, 2)
        XCTAssertEqual(share.rows, 2)
    }
}
