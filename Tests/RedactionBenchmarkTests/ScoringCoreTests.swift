// Copyright (c) 2026 Vineet Bhatt
// Tests of the redaction benchmark's scoring core (harness step 3). Every expected value in this file is transcribed
// from .claude/worktrees/m2-harness/step3/vectors-out.json, which an independent oracle,
// .claude/worktrees/m2-harness/step3/oracle/oracle.py, computed from PROTOCOL.md and TEMPLATE_FORMAT.md alone,
// without reading any Swift; the inputs are its vectors-in.json. The oracle rounds floats to 12 decimals. The code
// under test is the real scoring code, and nothing is mocked. No string here is a real or real-looking secret.
// Hand-derived cases, which are not the oracle's, are in ScoringCoreEdgeTests.swift.

import XCTest

/// Fails unless both are nil or both are numbers within `accuracy`.
func assertClose(_ actual: Double?, _ expected: Double?, accuracy: Double = 1e-12, _ message: String,
                 file: StaticString = #filePath, line: UInt = #line) {
    switch (actual, expected) {
    case (nil, nil):
        return
    case let (actual?, expected?):
        XCTAssertEqual(actual, expected, accuracy: accuracy, message, file: file, line: line)
    default:
        XCTFail("\(message): \(String(describing: actual)) is not \(String(describing: expected))",
                file: file, line: line)
    }
}

final class ScoringCoreTests: XCTestCase {
    // MARK: - Span outcome and severity (oracle group "outcome")

    private struct OutcomeVector {
        let id: String
        let span: String
        let output: String
        let multiLine: Bool
        let outcome: SpanOutcome
        let severity: Severity?
    }

    private static func severity(_ run: Int, _ covered: Int, _ length: Int) -> Severity {
        Severity(longestRun: run, coveredByRunsOf4: covered, length: length)
    }

    private static let outcomeVectors: [OutcomeVector] = [
        OutcomeVector(id: "O1", span: "abcdefgh", output: "x abcdefgh y", multiLine: false,
                      outcome: .exposed, severity: nil),
        OutcomeVector(id: "O2", span: "abcdefgh", output: "x [redacted] y", multiLine: false,
                      outcome: .masked, severity: nil),
        OutcomeVector(id: "O3", span: "abcdefgh", output: "x abcd[redacted] y", multiLine: false,
                      outcome: .partlyExposed, severity: severity(4, 4, 8)),
        OutcomeVector(id: "O4", span: "abcdefgh", output: "x abc[redacted]fgh", multiLine: false,
                      outcome: .masked, severity: nil),
        OutcomeVector(id: "O5", span: "abc", output: "zz abc zz", multiLine: false,
                      outcome: .exposed, severity: nil),
        OutcomeVector(id: "O6", span: "abc", output: "zz ab c", multiLine: false,
                      outcome: .masked, severity: nil),
        OutcomeVector(id: "O7", span: "abcd\nefgh", output: "abcd\nefgh", multiLine: true,
                      outcome: .exposed, severity: nil),
        OutcomeVector(id: "O8", span: "abcd\nefgh", output: "abcd [redacted]", multiLine: true,
                      outcome: .partlyExposed, severity: severity(4, 4, 8)),
        // The span is in NFD (e and U+0301) and the output in NFC (U+00E9).
        OutcomeVector(id: "O9", span: "cafe\u{301} latte", output: "my caf\u{E9} latte", multiLine: false,
                      outcome: .exposed, severity: nil),
        OutcomeVector(id: "O10", span: "redacted1", output: "[redacted]1", multiLine: false,
                      outcome: .masked, severity: nil),
        OutcomeVector(id: "O11", span: "ABCDEFGH", output: "abcdefgh", multiLine: false,
                      outcome: .masked, severity: nil),
        OutcomeVector(id: "O12", span: "abcdefghijkl", output: "abcd--ijkl--efg", multiLine: false,
                      outcome: .partlyExposed, severity: severity(4, 8, 12)),
        OutcomeVector(id: "O13", span: "abcdefghij", output: "qq abcdefg[redacted]", multiLine: false,
                      outcome: .partlyExposed, severity: severity(7, 7, 10)),
        OutcomeVector(id: "O14", span: "ab\ncdef", output: "ab cdef", multiLine: true,
                      outcome: .partlyExposed, severity: severity(4, 4, 6)),
        OutcomeVector(id: "O15", span: "wxyz", output: "wx\nyz", multiLine: true,
                      outcome: .exposed, severity: nil),
        OutcomeVector(id: "O16", span: "wxyz", output: "wx\nyz", multiLine: false,
                      outcome: .masked, severity: nil),
    ]

    func testSpanOutcomesAndSeveritiesMatchTheOracle() {
        for vector in Self.outcomeVectors {
            let outcome = SpanScoring.outcome(span: vector.span, output: vector.output, multiLine: vector.multiLine)
            XCTAssertEqual(outcome, vector.outcome, vector.id)
            let scored = SpanScoring.scored(span: vector.span, output: vector.output, multiLine: vector.multiLine)
            XCTAssertEqual(scored.outcome, vector.outcome, vector.id)
            XCTAssertEqual(scored.severity, vector.severity, vector.id)
            if let expected = vector.severity {
                let severity = SpanScoring.severity(span: vector.span, output: vector.output,
                                                    multiLine: vector.multiLine)
                XCTAssertEqual(severity, expected, vector.id)
            }
        }
    }

    // MARK: - Altered and reference text (oracle groups "altered" and "reference")

    func testAlteredComparesBytesAndMatchesTheOracle() {
        XCTAssertFalse(SpanScoring.isAltered(output: "same text", reference: "same text"), "A1")
        // An NFD output (e and U+0301) against an NFC reference (U+00E9).
        XCTAssertTrue(SpanScoring.isAltered(output: "cafe\u{301}", reference: "caf\u{E9}"), "A2")
        XCTAssertTrue(SpanScoring.isAltered(output: "a [redacted] b", reference: "a value b"), "A3")
        XCTAssertTrue(SpanScoring.isAltered(output: "x ", reference: "x"), "A4")
    }

    func testReferenceTextsMatchTheOracle() {
        let cases: [(id: String, path: ScoredPath, input: String, reference: String)] = [
            ("R1", .transcriptExcerpt, "  indented line\n", "indented line"),
            ("R2", .text, "  indented line\n", "  indented line\n"),
            ("R3", .promptRedact, "\tkeep me \n", "\tkeep me \n"),
            ("R4", .screenToPrompt, " x ", " x "),
            ("R5", .transcriptExcerpt, "\n\t both  \n", "both"),
        ]
        for testCase in cases {
            let reference = testCase.path.reference(for: testCase.input)
            XCTAssertTrue(reference.utf8.elementsEqual(testCase.reference.utf8), testCase.id)
        }
    }

    // MARK: - Collateral (oracle group "collateral")

    func testCollateralMatchesTheOracle() {
        let cases: [(id: String, item: String, spans: [Range<Int>], output: String, lost: Int, total: Int)] = [
            ("C1", "key=abcd1234 end", [4..<12], "key=[redacted] end", 0, 8),
            ("C2", "key=abcd1234 end", [4..<12], "[redacted]", 8, 8),
            ("C3", "a=XXXX b=YYYY c", [2..<6, 9..<13], "a=XXXX b=[redacted] c", 0, 7),
            ("C4", "XXXX", [0..<4], "anything", 0, 0),
            ("C5", "line one\nkey=QQQQ\nline three", [13..<17], "line one\n[redacted]\nline three", 4, 24),
        ]
        // C2 and C5: the mask's letters no longer count as kept text (owner decision, 2026-12-16).
        for testCase in cases {
            let result = SpanScoring.collateral(item: testCase.item, spanRanges: testCase.spans,
                                                output: testCase.output)
            XCTAssertEqual(result.lost, testCase.lost, testCase.id)
            XCTAssertEqual(result.total, testCase.total, testCase.id)
        }
    }

    // MARK: - Collateral per path (oracle group "collateralPath")

    func testCollateralOnEachPathMatchesTheOracle() {
        // On the TranscriptExcerpt.redacted row the item is trimmed first (owner decision, 2026-12-16).
        let cases: [(id: String, path: ScoredPath, item: String, spans: [Range<Int>], output: String, lost: Int,
                     total: Int)] = [
            ("CP1", .transcriptExcerpt, "  key=abcd1234 end\n", [6..<14], "key=[redacted] end", 0, 8),
            ("CP2", .text, "  key=abcd1234 end\n", [6..<14], "key=[redacted] end", 3, 11),
            ("CP3", .transcriptExcerpt, "\tsecret=QQQQ", [8..<12], "secret=[redacted]", 0, 7),
            ("CP4", .promptRedact, " a=QQQQ ", [3..<7], "a=[redacted]", 2, 4),
        ]
        for testCase in cases {
            let input = testCase.path.collateralInput(item: testCase.item, spanRanges: testCase.spans)
            let result = SpanScoring.collateral(item: input.item, spanRanges: input.spanRanges,
                                                output: testCase.output)
            XCTAssertEqual(result.lost, testCase.lost, testCase.id)
            XCTAssertEqual(result.total, testCase.total, testCase.id)
        }
    }

    // MARK: - Statistics (oracle groups "wilson", "bonferroni", "median" and "p90")

    func testWilsonIntervalsMatchTheOracle() {
        let cases: [(id: String, x: Int, n: Int, z: Double, low: Double, high: Double)] = [
            ("W1", 0, 10, 1.96, 0.0, 0.277540168767),
            ("W2", 10, 10, 1.96, 0.722459831233, 1.0),
            ("W3", 3, 7, 1.96, 0.158216922263, 0.749545769591),
            ("W4", 29, 30, 1.96, 0.83329248603, 0.994091562005),
            ("W5", 1, 1, 1.96, 0.206543291474, 1.0),
            ("W6", 5, 30, Stats.bonferroniZ(intervals: 71), 0.04224589152, 0.475571500252),
            ("W8", 95, 95, Stats.bonferroniZ(intervals: 95), 0.887684215011, 1.0),
        ]
        for testCase in cases {
            guard let interval = Stats.wilson(successes: testCase.x, trials: testCase.n, z: testCase.z) else {
                XCTFail("\(testCase.id) has no interval")
                continue
            }
            XCTAssertEqual(interval.low, testCase.low, accuracy: 1e-12, testCase.id)
            XCTAssertEqual(interval.high, testCase.high, accuracy: 1e-12, testCase.id)
        }
        XCTAssertNil(Stats.wilson(successes: 0, trials: 0), "W7")
        let defaultZ = Stats.wilson(successes: 3, trials: 7)
        assertClose(defaultZ?.low, 0.158216922263, "W3 with the default z")
        assertClose(defaultZ?.high, 0.749545769591, "W3 with the default z")
    }

    func testBonferroniZMatchesTheOracle() {
        let cases: [(k: Int, z: Double)] = [
            (1, 1.95996398454),
            (2, 2.241402727605),
            (10, 2.807033768344),
            (71, 3.387928829287),
            (95, 3.466992901219),
            (140, 3.569881420923),
        ]
        for testCase in cases {
            XCTAssertEqual(Stats.bonferroniZ(intervals: testCase.k), testCase.z, accuracy: 1e-12, "B\(testCase.k)")
        }
    }

    func testMediansMatchTheOracle() {
        XCTAssertNil(Stats.median([]), "M1")
        XCTAssertEqual(Stats.median([5]), 5.0, "M2")
        XCTAssertEqual(Stats.median([1, 3]), 2.0, "M3")
        XCTAssertEqual(Stats.median([3, 1, 2]), 2.0, "M4")
        XCTAssertEqual(Stats.median([1, 2, 3, 4]), 2.5, "M5")
        assertClose(Stats.median([0.5, 0.25, 1.0, 0.75]), 0.625, "M6")
    }

    func testNinetiethPercentilesMatchTheOracle() {
        XCTAssertNil(Stats.nearestRankPercentile([], 90), "P1")
        XCTAssertEqual(Stats.nearestRankPercentile([7], 90), 7, "P2")
        XCTAssertEqual(Stats.nearestRankPercentile((1...10).map(Double.init), 90), 9, "P3")
        XCTAssertEqual(Stats.nearestRankPercentile((1...11).map(Double.init), 90), 10, "P4")
        XCTAssertEqual(Stats.nearestRankPercentile([5, 1, 3], 90), 5, "P5")
        XCTAssertEqual(Stats.nearestRankPercentile((1...20).map(Double.init), 90), 18, "P6")
    }

    // MARK: - Tally (oracle group "tally")

    private static func unit(_ name: String) -> [UInt32] {
        name.unicodeScalars.map(\.value)
    }

    private static func span(_ category: String, _ outcome: SpanOutcome, kind: GeneratedSpan.Kind = .secret,
                             tagged: Bool = false, severity: Severity? = nil) -> ScoredSpan {
        ScoredSpan(category: category, kind: kind, tagged: tagged, outcome: outcome, severity: severity)
    }

    private static func item(_ id: String, row: TemplateRow?, unit unitName: String, altered: Bool,
                             collateral: (lost: Int, total: Int)?, spans: [ScoredSpan]) -> ScoredItem {
        let templateID = String(id.unicodeScalars.prefix { $0 != "#" })
        let category = String(templateID.unicodeScalars.prefix { $0 != "/" })
        return ScoredItem(itemID: id, templateID: templateID, templateCategory: category, templateRow: row,
                          unitKey: unit(unitName), altered: altered, collateral: collateral, spans: spans)
    }

    /// The oracle's tally input, in its order.
    private static let tallyItems: [ScoredItem] = [
        item("TOK-GITHUB-CLASSIC/a#1", row: .bare, unit: "u1", altered: true, collateral: (0, 10),
             spans: [span("TOK-GITHUB-CLASSIC", .masked)]),
        item("TOK-GITHUB-CLASSIC/a#2", row: .bare, unit: "u1", altered: true, collateral: (2, 10),
             spans: [span("TOK-GITHUB-CLASSIC", .partlyExposed, severity: severity(4, 4, 10))]),
        item("TOK-GITHUB-CLASSIC/b#1", row: .bare, unit: "u2", altered: false, collateral: (1, 20),
             spans: [span("TOK-GITHUB-CLASSIC", .masked), span("PII-EMAIL", .exposed, tagged: true)]),
        item("TOK-GITHUB-CLASSIC/c#1", row: .bare, unit: "u1", altered: false, collateral: (0, 5),
             spans: [span("TOK-GITHUB-CLASSIC", .masked)]),
        item("CRED-EMAIL-PASSWORD/a#1", row: nil, unit: "u4", altered: true, collateral: (0, 0),
             spans: [span("CRED-EMAIL-PASSWORD", .exposed), span("PII-EMAIL", .masked, tagged: true)]),
        item("PII-EMAIL/a#1", row: nil, unit: "u5", altered: true, collateral: (0, 12),
             spans: [span("PII-EMAIL", .masked)]),
        item("PII-EMAIL/a#2", row: nil, unit: "u5", altered: true, collateral: (0, 12),
             spans: [span("PII-EMAIL", .masked)]),
        item("ORD-SQL/a#1", row: nil, unit: "u6", altered: false, collateral: nil, spans: []),
        item("ORD-SQL/a#2", row: nil, unit: "u6", altered: true, collateral: nil, spans: []),
        item("ORD-SQL/b#1", row: nil, unit: "u7", altered: false, collateral: nil, spans: []),
        item("POL-EXAMPLE-PHONE/a#1", row: nil, unit: "u8", altered: false, collateral: nil,
             spans: [span("PII-PHONE-INTL", .exposed, kind: .policy, tagged: true)]),
        item("POL-EXAMPLE-PHONE/a#2", row: nil, unit: "u8", altered: true, collateral: nil,
             spans: [span("PII-PHONE-INTL", .masked, kind: .policy, tagged: true)]),
        item("SRC-FIXTURE#1", row: nil, unit: "", altered: false, collateral: nil, spans: []),
        item("SRC-FIXTURE#2", row: nil, unit: "", altered: true, collateral: nil, spans: []),
        item("TOK-GITHUB-CLASSIC/d#1", row: .assigned, unit: "u10", altered: true, collateral: (3, 30),
             spans: [span("TOK-GITHUB-CLASSIC", .partlyExposed, severity: severity(5, 5, 10))]),
        item("TOK-JWT/a#1", row: .assigned, unit: "u12", altered: true, collateral: (0, 8),
             spans: [span("TOK-JWT", .masked), span("TOK-BEARER", .exposed, tagged: true)]),
    ]

    /// The oracle's figures for a secret cell. Severity is (median, max) of longest run, covered share and longest
    /// share, in that order.
    private struct SecretExpectation {
        let kind: CellKind
        let counts: (masked: Int, partlyExposed: Int, exposed: Int)
        let units: Int
        let unitsAllMasked: Int
        let spanRecall: Double?
        let templateRecall: Double?
        let severity: [(median: Double, max: Double)]?
        let pooled: (lost: Int, total: Int)
        let medianShare: Double?
        let lowN: Bool
    }

    private func check(_ cells: [CellKey: Cell], _ category: String, _ row: TemplateRow?,
                       _ expected: SecretExpectation, file: StaticString = #filePath, line: UInt = #line) {
        let key = CellKey(category: category, row: row)
        let name = key.description
        guard let cell = cells[key]?.secret else {
            XCTFail("\(name) is not a secret cell", file: file, line: line)
            return
        }
        XCTAssertEqual(cell.kind, expected.kind, name, file: file, line: line)
        XCTAssertEqual(cell.spans.total, expected.counts.masked + expected.counts.partlyExposed
                       + expected.counts.exposed, name, file: file, line: line)
        XCTAssertEqual(cell.spans.masked, expected.counts.masked, name, file: file, line: line)
        XCTAssertEqual(cell.spans.partlyExposed, expected.counts.partlyExposed, name, file: file, line: line)
        XCTAssertEqual(cell.spans.exposed, expected.counts.exposed, name, file: file, line: line)
        XCTAssertEqual(cell.units, expected.units, name, file: file, line: line)
        XCTAssertEqual(cell.unitsAllMasked, expected.unitsAllMasked, name, file: file, line: line)
        assertClose(cell.spanRecall, expected.spanRecall, "\(name) span recall", file: file, line: line)
        assertClose(cell.templateRecall, expected.templateRecall, "\(name) template recall", file: file, line: line)
        if let severity = expected.severity {
            let summary = [cell.severity?.longestRun, cell.severity?.coveredShare, cell.severity?.longestShare]
            for (actual, wanted) in zip(summary, severity) {
                assertClose(actual?.median, wanted.median, "\(name) severity median", file: file, line: line)
                assertClose(actual?.max, wanted.max, "\(name) severity max", file: file, line: line)
            }
        } else {
            XCTAssertNil(cell.severity, name, file: file, line: line)
        }
        XCTAssertEqual(cell.collateralLost, expected.pooled.lost, name, file: file, line: line)
        XCTAssertEqual(cell.collateralTotal, expected.pooled.total, name, file: file, line: line)
        assertClose(cell.collateralMedianShare, expected.medianShare, "\(name) collateral median",
                    file: file, line: line)
        XCTAssertEqual(cell.isLowN, expected.lowN, name, file: file, line: line)
    }

    func testTallySecretCellsMatchTheOracle() {
        let cells = Tally.make(Self.tallyItems)
        check(cells, "TOK-GITHUB-CLASSIC", .bare, SecretExpectation(
            kind: .covered, counts: (3, 1, 0), units: 2, unitsAllMasked: 1, spanRecall: 0.75, templateRecall: 0.5,
            severity: [(4.0, 4.0), (0.4, 0.4), (0.4, 0.4)], pooled: (3, 45), medianShare: 0.025, lowN: true))
        check(cells, "TOK-GITHUB-CLASSIC", .assigned, SecretExpectation(
            kind: .covered, counts: (0, 1, 0), units: 1, unitsAllMasked: 0, spanRecall: 0.0, templateRecall: 0.0,
            severity: [(5.0, 5.0), (0.5, 0.5), (0.5, 0.5)], pooled: (3, 30), medianShare: 0.1, lowN: true))
        check(cells, "PII-EMAIL", nil, SecretExpectation(
            kind: .covered, counts: (3, 0, 1), units: 1, unitsAllMasked: 1, spanRecall: 0.75, templateRecall: 1.0,
            severity: nil, pooled: (0, 24), medianShare: 0.0, lowN: true))
        check(cells, "CRED-EMAIL-PASSWORD", nil, SecretExpectation(
            kind: .covered, counts: (0, 0, 1), units: 1, unitsAllMasked: 0, spanRecall: 0.0, templateRecall: 0.0,
            severity: nil, pooled: (0, 0), medianShare: nil, lowN: true))
        check(cells, "TOK-JWT", .assigned, SecretExpectation(
            kind: .covered, counts: (1, 0, 0), units: 1, unitsAllMasked: 1, spanRecall: 1.0, templateRecall: 1.0,
            severity: nil, pooled: (0, 8), medianShare: 0.0, lowN: true))
        // A tagged span adds no template to its category, so this cell has no units.
        check(cells, "TOK-BEARER", .assigned, SecretExpectation(
            kind: .covered, counts: (0, 0, 1), units: 0, unitsAllMasked: 0, spanRecall: 0.0, templateRecall: nil,
            severity: nil, pooled: (0, 0), medianShare: nil, lowN: true))
    }

    func testTallyOrdinaryAndPolicyCellsMatchTheOracle() throws {
        let cells = Tally.make(Self.tallyItems)
        XCTAssertEqual(cells.count, 9, "the oracle's cells, and no PII-PHONE-INTL cell from a policy span")

        let sql = try XCTUnwrap(cells[CellKey(category: "ORD-SQL", row: nil)]?.ordinary)
        XCTAssertEqual(cells[CellKey(category: "ORD-SQL", row: nil)]?.kind, .ordinary)
        XCTAssertEqual(sql.items, 3)
        XCTAssertEqual(sql.alteredItems, 1)
        assertClose(sql.alteredRate, 0.333333333333, "ORD-SQL altered rate")
        XCTAssertEqual(sql.units, 2)
        XCTAssertEqual(sql.unitsWithAltered, 1)
        XCTAssertTrue(sql.isLowN)

        let fixture = try XCTUnwrap(cells[CellKey(category: "SRC-FIXTURE", row: nil)]?.ordinary)
        XCTAssertEqual(fixture.items, 2)
        XCTAssertEqual(fixture.alteredItems, 1)
        assertClose(fixture.alteredRate, 0.5, "SRC-FIXTURE altered rate")
        XCTAssertNil(fixture.units, "no templates")
        XCTAssertNil(fixture.unitsWithAltered, "no templates")
        XCTAssertTrue(fixture.isLowN)

        let phone = try XCTUnwrap(cells[CellKey(category: "POL-EXAMPLE-PHONE", row: nil)]?.policy)
        XCTAssertEqual(cells[CellKey(category: "POL-EXAMPLE-PHONE", row: nil)]?.kind, .policy)
        XCTAssertEqual(phone.items, 2)
        XCTAssertEqual(phone.alteredItems, 1)
        assertClose(phone.alteredRate, 0.5, "POL-EXAMPLE-PHONE altered rate")
        XCTAssertEqual(phone.policySpans.total, 2)
        XCTAssertEqual(phone.policySpans, OutcomeCounts(masked: 1, partlyExposed: 0, exposed: 1))
        assertClose(phone.keptShare, 0.5, "POL-EXAMPLE-PHONE kept share")
        XCTAssertEqual(phone.units, 1)
        XCTAssertEqual(phone.unitsWithAltered, 1)
        XCTAssertEqual(phone.byTag, ["PII-PHONE-INTL": OutcomeCounts(masked: 1, partlyExposed: 0, exposed: 1)])
        XCTAssertTrue(phone.isLowN)
    }

    // MARK: - Card-like rows (oracle group "cards")

    func testCardLikeFiguresMatchTheOracle() {
        let items: [(category: String, text: String)] = [
            ("POL-CARD-ROW-LIKE", "row 4111 1111 1111 1111 end"),
            ("ORD-CARD-ROW", "a 1234 5678 9012 3456\nb 9999-0000-1111-2222"),
            ("ORD-CARD-ROW", "matrix 1111 2222 3333 4444 5555"),
            ("ORD-CARD-ROW", "pair 5500  0000  0000  0004 and 12345 6789 0123 4567"),
            ("PII-CARD-4X4", "4111 1111 1111 1111"),
        ]
        let share = CardLike.corpusShare(items)
        XCTAssertEqual(share.cardLike, 2)
        // Every window that is a card row counts, as TEMPLATE_FORMAT.md item check 4 defines one: in
        // "matrix 1111 2222 3333 4444 5555" both four-group windows are rows. The oracle first counted only
        // non-overlapping windows (5); review upheld the every-window reading, and the oracle was corrected.
        XCTAssertEqual(share.rows, 6)
        XCTAssertEqual(CardLike.exactShareCount(), 3_387, "3.387 % of random rows")
    }
}
