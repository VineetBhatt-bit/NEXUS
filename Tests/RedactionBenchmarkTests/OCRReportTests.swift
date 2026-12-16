// Copyright (c) 2026 Vineet Bhatt
// Tests of the OCR path's tally, report, failure list and the privacy check's OCR field rule (harness step 6, spec
// sections 4, 5 and 7). Mocked: the scored items are built by hand, or scored by the real OCRScoring from mocked
// Vision data (J and O written by the test or by HarnessFixtures' fake redactors), so nothing here measures Vision or
// the redaction. The corpus of the privacy test is real (the real generator on HarnessFixtures' templates), and one
// test runs the OCR rule's controls on the real development corpus. Fake token-like values are assembled by
// concatenation. Assertions and messages hold counts, IDs, shapes and indices only.

import Foundation
import XCTest

final class OCRReportTests: XCTestCase {
    private typealias F = HarnessFixtures

    private static let severity = Severity(longestRun: 4, coveredByRunsOf4: 4, length: 8)

    // MARK: - Hand-built scored items (mocked)

    private func span(
        _ category: String,
        _ tag: OCRTag,
        _ output: SpanOutcome,
        tagged: Bool = false,
        kind: GeneratedSpan.Kind = .secret,
        folded: SpanOutcome? = nil,
        severity: Severity? = nil
    ) -> OCRScoredSpan {
        let severity = output == .partlyExposed ? severity ?? Self.severity : nil
        let result = OCRSpanResult(tag: tag, output: output, severity: severity, folded: folded ?? output)
        return OCRScoredSpan(category: category, kind: kind, tagged: tagged, result: result)
    }

    private func item(
        _ index: Int,
        _ templateID: String,
        _ category: String,
        row: TemplateRow? = nil,
        unit: [UInt32],
        spans: [OCRScoredSpan] = [],
        altered: Bool = false,
        overRedacted: Bool = false,
        itemID: String? = nil,
        rates: (Double?, Double?) = (0, 0),
        layout: OCRLayout = OCRReportTests.inOrder,
        downscaled: Double? = nil
    ) -> OCRScoredItem {
        OCRScoredItem(
            index: index,
            itemID: itemID ?? "\(templateID)#\(index + 1)",
            templateID: templateID,
            templateCategory: category,
            templateRow: row,
            unitKey: unit,
            altered: altered,
            overRedacted: overRedacted,
            characterErrorRate: rates.0,
            characterErrorRateWithoutWhitespace: rates.1,
            layout: layout,
            downscaled: downscaled != nil,
            effectiveScale: downscaled ?? 1,
            spans: spans
        )
    }

    private static let inOrder = OCRLayout(rowReadAsSeveral: false, outOfOrder: false, noObservation: false)

    private func setup() throws -> OCRRunSetup {
        OCRRunSetup(macModel: "TestModel1,1", systemVersion: "test", corpusHash: "0123", revision: 3,
                    fonts: try OCRFonts.make())
    }

    private func secretCell(_ items: [OCRScoredItem], _ category: String) throws -> OCRSecretCell {
        let tally = OCRTally.make(items, harnessErrors: 0)
        return try XCTUnwrap(tally.cells[CellKey(category: category, row: nil)]?.secret, category)
    }

    private let assign = "ASSIGN-ENV-STRONG"

    // MARK: - Template units

    func testATemplateWithNoScoreableSpanIsLeftOutOfTemplateRecallAndCounted() throws {
        let items = [
            item(0, "ASSIGN-ENV-STRONG/one", assign, unit: [1], spans: [span(assign, .split, .exposed)]),
            item(1, "ASSIGN-ENV-STRONG/one", assign, unit: [1], spans: [span(assign, .misread, .masked)]),
            item(2, "ASSIGN-ENV-STRONG/two", assign, unit: [2], spans: [span(assign, .exact, .masked)]),
            item(3, "ASSIGN-ENV-STRONG/two", assign, unit: [2], spans: [span(assign, .spacingOnly, .masked)])
        ]
        let cell = try secretCell(items, assign)
        XCTAssertEqual(cell.tags, OCRTagCounts(exact: 1, split: 1, spacingOnly: 1, misread: 1, notRead: 0))
        XCTAssertEqual(cell.scored, OutcomeCounts(masked: 2, partlyExposed: 0, exposed: 0))
        XCTAssertEqual(cell.split, OutcomeCounts(masked: 0, partlyExposed: 0, exposed: 1))
        XCTAssertEqual(cell.misread, OutcomeCounts(masked: 1, partlyExposed: 0, exposed: 0))
        XCTAssertEqual(cell.scoredUnits, 1)
        XCTAssertEqual(cell.unitsAllMasked, 1)
        XCTAssertEqual(cell.unitsWithNoScoreableSpan, 1)
    }

    func testMergedUnitsCountOnceAndAreAllMaskedOnlyIfEveryScoredSpanIs() throws {
        let tagged = span("PII-EMAIL", .exact, .exposed, tagged: true)
        let items = [
            // Unit 5: one member masked, the other exposed in one item.
            item(0, "ASSIGN-ENV-STRONG/a", assign, unit: [5], spans: [span(assign, .exact, .masked)]),
            item(1, "ASSIGN-ENV-STRONG/b", assign, unit: [5], spans: [span(assign, .exact, .exposed)]),
            item(2, "ASSIGN-ENV-STRONG/b", assign, unit: [5], spans: [span(assign, .exact, .masked), tagged]),
            // Unit 6: all masked.
            item(3, "ASSIGN-ENV-STRONG/c", assign, unit: [6], spans: [span(assign, .exact, .masked)]),
            // Unit 7: one member's span is split and left out; the other's is masked.
            item(4, "ASSIGN-ENV-STRONG/d", assign, unit: [7], spans: [span(assign, .split, .exposed)]),
            item(5, "ASSIGN-ENV-STRONG/e", assign, unit: [7], spans: [span(assign, .exact, .masked)])
        ]
        let cell = try secretCell(items, assign)
        XCTAssertEqual(cell.scoredUnits, 3)
        XCTAssertEqual(cell.unitsAllMasked, 2)
        XCTAssertEqual(cell.unitsWithNoScoreableSpan, 0)
        // The tagged span counts in its own category and adds no template there.
        let email = try secretCell(items, "PII-EMAIL")
        XCTAssertEqual(email.spans, 1)
        XCTAssertEqual(email.scored.exposed, 1)
        XCTAssertEqual(email.scoredUnits + email.unitsWithNoScoreableSpan, 0)
        XCTAssertTrue(email.isLowN)
    }

    // MARK: - Low n (O2)

    private func units(_ count: Int, perUnit: Int, _ tag: (Int) -> OCRTag) -> [OCRScoredItem] {
        var items: [OCRScoredItem] = []
        for unit in 0..<count {
            for member in 0..<perUnit {
                let index = items.count
                items.append(item(index, "ASSIGN-ENV-STRONG/u\(unit)", assign, unit: [UInt32(unit)],
                                  spans: [span(assign, tag(index), .masked)]))
                _ = member
            }
        }
        return items
    }

    func testLowNIsJudgedOnScoredSpansAndScoredTemplates() throws {
        // 30 scored spans in 6 scored units: not low n.
        XCTAssertFalse(try secretCell(units(6, perUnit: 5) { _ in .exact }, assign).isLowN)
        // One of them split: 29 scored spans, low n, although there are 30 spans.
        let oneSplit = try secretCell(units(6, perUnit: 5) { $0 == 0 ? .split : .exact }, assign)
        XCTAssertEqual(oneSplit.spans, 30)
        XCTAssertEqual(oneSplit.scored.total, 29)
        XCTAssertTrue(oneSplit.isLowN)
        // 32 scored spans in 4 scored units, and a fifth unit with none scoreable: low n.
        var items = units(4, perUnit: 8) { _ in .exact }
        items += [item(32, "ASSIGN-ENV-STRONG/none", assign, unit: [99], spans: [span(assign, .notRead, .masked)])]
        let fourUnits = try secretCell(items, assign)
        XCTAssertEqual(fourUnits.scored.total, 32)
        XCTAssertEqual(fourUnits.scoredUnits, 4)
        XCTAssertEqual(fourUnits.unitsWithNoScoreableSpan, 1)
        XCTAssertTrue(fourUnits.isLowN)
    }

    func testPolicyLowNIsOnScoredPolicySpansAndOrdinaryOnItems() throws {
        let policy = "POL-EXAMPLE-PHONE"
        func policyItems(scored: Int) -> [OCRScoredItem] {
            (0..<31).map { index in
                let tag: OCRTag = index < scored ? .exact : .notRead
                return item(index, "\(policy)/u\(index % 5)", policy, unit: [UInt32(index % 5)],
                            spans: [span(policy, tag, .exposed, kind: .policy)])
            }
        }
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // O2 for policy cells: fewer than 30 scored policy spans, or fewer than 5 units with a scored policy span.
        let enough = try XCTUnwrap(OCRTally.make(policyItems(scored: 30), harnessErrors: 0)
            .cells[CellKey(category: policy, row: nil)]?.policy)
        XCTAssertEqual(enough.units, 5)
        XCTAssertEqual(enough.scoredUnits, 5)
        XCTAssertEqual(enough.tags.notRead, 1)
        XCTAssertEqual(enough.kept, 30)
        XCTAssertFalse(enough.isLowN)
        // The spans arm: 29 scored policy spans in 5 scored units.
        let short = try XCTUnwrap(OCRTally.make(policyItems(scored: 29), harnessErrors: 0)
            .cells[CellKey(category: policy, row: nil)]?.policy)
        XCTAssertEqual(short.scoredUnits, 5)
        XCTAssertTrue(short.isLowN)
        // The units arm: 32 scored policy spans, but in 4 of the 5 units; the fifth unit's spans were not read.
        let fourUnits = (0..<40).map { index in
            let tag: OCRTag = index % 5 == 4 ? .notRead : .exact
            return item(index, "\(policy)/u\(index % 5)", policy, unit: [UInt32(index % 5)],
                        spans: [span(policy, tag, .exposed, kind: .policy)])
        }
        let fewUnits = try XCTUnwrap(OCRTally.make(fourUnits, harnessErrors: 0)
            .cells[CellKey(category: policy, row: nil)]?.policy)
        XCTAssertEqual(fewUnits.scored.total, 32)
        XCTAssertEqual(fewUnits.units, 5)
        XCTAssertEqual(fewUnits.scoredUnits, 4)
        XCTAssertTrue(fewUnits.isLowN)
        // Pooled, the scored units are summed as template-renderings.
        let pooled = OCRTally.pooled([OCRTally.make(fourUnits, harnessErrors: 0),
                                      OCRTally.make(policyItems(scored: 30), harnessErrors: 0)])
        XCTAssertEqual(pooled[CellKey(category: policy, row: nil)]?.policy?.scoredUnits, 9)
        let ordinary = (0..<29).map { item($0, "ORD-ID/x", "ORD-ID", unit: [1]) }
        let few = try XCTUnwrap(OCRTally.make(ordinary, harnessErrors: 0).cells[CellKey(category: "ORD-ID", row: nil)])
        XCTAssertEqual(few.ordinary?.isLowN, true)
        let thirty = ordinary + [item(29, "ORD-ID/x", "ORD-ID", unit: [1])]
        let many = try XCTUnwrap(OCRTally.make(thirty, harnessErrors: 0).cells[CellKey(category: "ORD-ID", row: nil)])
        XCTAssertEqual(many.ordinary?.isLowN, false)
    }

    // MARK: - The report

    func testACellWithNothingScoredShowsNEqualsZero() throws {
        let items = [
            item(0, "ASSIGN-ENV-STRONG/one", assign, unit: [1], spans: [span(assign, .notRead, .masked)]),
            item(1, "ASSIGN-ENV-STRONG/one", assign, unit: [1], spans: [span(assign, .notRead, .masked)])
        ]
        let tally = OCRTally.make(items, harnessErrors: 0)
        let setting = OCRSetting.all[0]
        let report = OCRReport.markdown(setting: setting, tally: tally, setup: try setup())
        let row = try XCTUnwrap(report.components(separatedBy: "\n").first { $0.hasPrefix("| ASSIGN-ENV-STRONG |") })
        let fields = row.components(separatedBy: " | ")
        // Span recall and template recall, then the low-n mark.
        XCTAssertEqual(fields.filter { $0 == "n = 0" }.count, 2)
        XCTAssertTrue(row.hasSuffix("| low n |"))
        let expected = "| ASSIGN-ENV-STRONG | - | 2 | 0 | 0 | 0 | 0 | 2 | 0 | 0 | 0 | 0 | n = 0 | 0 | 1 | 0 | n = 0 |"
        XCTAssertTrue(row.hasPrefix(expected))
    }

    func testTheReportIsDeterministicAndKeepsTheSectionOrder() throws {
        let items = [
            item(0, "ASSIGN-ENV-STRONG/one", assign, unit: [1], spans: [span(assign, .exact, .partlyExposed)]),
            item(1, "GAP-ID-SSN/sql", "GAP-ID-SSN", unit: [2], spans: [span("GAP-ID-SSN", .misread, .exposed)]),
            item(2, "ORD-ID/x", "ORD-ID", unit: [3], altered: true, overRedacted: true),
            item(3, "SRC-FIXTURE", "SRC-FIXTURE", unit: [], itemID: "SRC-FIXTURE#1"),
            item(4, "POL-CARD-ROW-LIKE/t", "POL-CARD-ROW-LIKE", unit: [4],
                 spans: [span("POL-CARD-ROW-LIKE", .exact, .masked, kind: .policy)])
        ]
        let setup = try setup()
        let setting = OCRSetting.all[3]
        let forward = OCRReport.markdown(setting: setting, tally: OCRTally.make(items, harnessErrors: 1), setup: setup)
        let again = OCRReport.markdown(setting: setting, tally: OCRTally.make(items, harnessErrors: 1), setup: setup)
        let reversed = OCRReport.markdown(setting: setting, tally: OCRTally.make(items.reversed(), harnessErrors: 1),
                                          setup: setup)
        XCTAssertEqual(forward, again)
        XCTAssertEqual(forward, reversed)
        let headings = forward.components(separatedBy: "\n").filter { $0.hasPrefix("#") }
        XCTAssertEqual(headings, [
            "# Redaction benchmark run: the OCR path, setting `menlo-dark-2x`",
            "## Setting totals",
            "## Character error rate",
            "## Covered categories",
            "## Exposure severity",
            "## Recall by tag",
            "## Whitespace removed and confusables folded",
            "## Spans in downscaled images",
            "## Known-gap categories",
            "## Ordinary categories",
            "## Policy-dependent categories",
            "## Card-like rows",
            "## Notes"
        ])
        XCTAssertTrue(forward.contains("- Images: 6 (scored 5, harness errors 1)."))
        XCTAssertTrue(forward.contains("- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans tagged "
            + "exact or spacing-only; decision 3): 1/1, 100.0 % ["))
        XCTAssertFalse(forward.contains(SpanScoring.maskString), "the report never prints the mask string itself")
    }

    func testPooledCountsAreSumsOverTheSettingsWithNoInterval() throws {
        let first = [
            item(0, "ASSIGN-ENV-STRONG/one", assign, unit: [1], spans: [span(assign, .exact, .masked)]),
            item(1, "ORD-ID/x", "ORD-ID", unit: [2], altered: true),
            item(2, "SRC-FIXTURE", "SRC-FIXTURE", unit: [], itemID: "SRC-FIXTURE#1")
        ]
        let second = [
            item(0, "ASSIGN-ENV-STRONG/one", assign, unit: [1], spans: [span(assign, .split, .exposed)]),
            item(1, "ORD-ID/x", "ORD-ID", unit: [2], overRedacted: true),
            item(2, "SRC-FIXTURE", "SRC-FIXTURE", unit: [], altered: true, itemID: "SRC-FIXTURE#1")
        ]
        let tallies = [OCRTally.make(first, harnessErrors: 0), OCRTally.make(second, harnessErrors: 2)]
        let pooled = OCRTally.pooled(tallies)
        let secret = try XCTUnwrap(pooled[CellKey(category: assign, row: nil)]?.secret)
        XCTAssertEqual(secret.tags, OCRTagCounts(exact: 1, split: 1, spacingOnly: 0, misread: 0, notRead: 0))
        XCTAssertEqual(secret.scored, OutcomeCounts(masked: 1, partlyExposed: 0, exposed: 0))
        XCTAssertEqual(secret.split, OutcomeCounts(masked: 0, partlyExposed: 0, exposed: 1))
        XCTAssertEqual(secret.scoredUnits, 1)
        XCTAssertEqual(secret.unitsWithNoScoreableSpan, 1)
        let ordinary = try XCTUnwrap(pooled[CellKey(category: "ORD-ID", row: nil)]?.ordinary)
        XCTAssertEqual(ordinary, OCROrdinaryCell(items: 2, alteredItems: 1, units: 2, unitsWithAltered: 1,
                                                 overRedactedItems: 1))
        let fixture = try XCTUnwrap(pooled[CellKey(category: "SRC-FIXTURE", row: nil)]?.ordinary)
        XCTAssertEqual(fixture, OCROrdinaryCell(items: 2, alteredItems: 1, units: nil, unitsWithAltered: nil,
                                                overRedactedItems: 0))
        let settings = Array(OCRSetting.all.prefix(2))
        let markdown = OCRReport.pooledMarkdown(settings: settings, tallies: tallies, setup: try setup())
        XCTAssertFalse(markdown.contains("%"), "a pooled figure carries no percentage or interval")
        XCTAssertTrue(markdown.contains("- Images 8, harness errors 2, downscaled images 0."))
        let secretRow = "| ASSIGN-ENV-STRONG | - | 2 | 1 | 1 | 0 | 0 | 0 | 1 | 1 | 0 | 0 | 1 | 1 | 1 |"
        XCTAssertTrue(markdown.contains(secretRow))
        // Recall by tag, summed with no proportion: exact n and masked, spacing-only n and masked, split n and
        // outcomes, misread n and outcomes.
        let byTag = section("Recall by tag", of: markdown)
        XCTAssertEqual(byTag.filter { $0.hasPrefix("| ") }, [
            "| Category | Row | Exact n | Exact masked | Spacing-only n | Spacing-only masked | Split n | Split masked "
                + "/ partly / exposed | Misread n | Misread masked / partly / exposed |",
            "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |",
            "| ASSIGN-ENV-STRONG | - | 1 | 1 | 0 | 0 | 1 | 0 / 0 / 1 | 0 | 0 / 0 / 0 |"
        ])
        XCTAssertTrue(markdown.contains("| SRC-FIXTURE | 2 | 1 | 0 | no templates | - |"))
    }

    /// The lines of one "## " section of a Markdown document, its heading excluded.
    private func section(_ title: String, of markdown: String) -> [String] {
        let lines = markdown.components(separatedBy: "\n")
        guard let start = lines.firstIndex(of: "## " + title) else {
            return []
        }
        let rest = lines[(start + 1)...]
        let end = rest.firstIndex { $0.hasPrefix("#") } ?? lines.endIndex
        return Array(lines[(start + 1)..<end])
    }

    // MARK: - Figures with non-trivial values (mocked)

    /// One setting's hand-built items: an ASSIGN-ENV-STRONG cell with every tag, four partly exposed scored spans
    /// of different severities and a split one, four spans in downscaled images, folded outcomes that differ from
    /// the output outcomes; a CRED-EMAIL-PASSWORD item whose only span is tagged PII-EMAIL; an over-redacted policy
    /// item; and two ORD-ID and two SRC-FIXTURE items with layout flags and a rate left out without whitespace. The
    /// secret item 0 and the policy item are over-redacted too, and must not enter the over-redaction share.
    private func figureItems() -> [OCRScoredItem] {
        let strong = assign
        let email = "PII-EMAIL"
        let cred = "CRED-EMAIL-PASSWORD"
        let example = "POL-EXAMPLE-EMAIL"
        func severity(_ run: Int, _ covered: Int, _ length: Int) -> Severity {
            Severity(longestRun: run, coveredByRunsOf4: covered, length: length)
        }
        let several = OCRLayout(rowReadAsSeveral: true, outOfOrder: false, noObservation: false)
        let disordered = OCRLayout(rowReadAsSeveral: false, outOfOrder: true, noObservation: false)
        let both = OCRLayout(rowReadAsSeveral: true, outOfOrder: true, noObservation: false)
        let none = OCRLayout(rowReadAsSeveral: false, outOfOrder: false, noObservation: true)
        return [
            item(0, "\(strong)/a", strong, unit: [1],
                 spans: [span(strong, .exact, .partlyExposed, folded: .exposed, severity: severity(4, 4, 8))],
                 overRedacted: true, rates: (0.10, 0.05)),
            item(1, "\(strong)/a", strong, unit: [1],
                 spans: [span(strong, .exact, .partlyExposed, folded: .partlyExposed, severity: severity(6, 10, 11))],
                 rates: (0.30, 0.20), downscaled: 0.8),
            item(2, "\(strong)/b", strong, unit: [2],
                 spans: [span(strong, .spacingOnly, .partlyExposed, folded: .exposed, severity: severity(7, 13, 16))],
                 rates: (0.25, 0), downscaled: 0.5),
            item(3, "\(strong)/b", strong, unit: [2], spans: [span(strong, .exact, .masked)], rates: (0.05, 0.05),
                 downscaled: 0.6),
            item(4, "\(strong)/c", strong, unit: [3], spans: [span(strong, .exact, .exposed)], rates: (0, 0)),
            item(5, "\(strong)/c", strong, unit: [3],
                 spans: [span(strong, .split, .partlyExposed, folded: .exposed, severity: severity(4, 4, 10))],
                 rates: (0.45, 0.4), downscaled: 0.7),
            item(6, "\(strong)/c", strong, unit: [3], spans: [span(strong, .misread, .masked, folded: .partlyExposed)],
                 rates: (0.60, 0.5), layout: disordered),
            item(7, "\(strong)/d", strong, unit: [4], spans: [span(strong, .notRead, .masked, folded: .exposed)],
                 rates: (1, 1)),
            item(8, "\(strong)/d", strong, unit: [4], spans: [span(strong, .spacingOnly, .masked)], rates: (0.15, 0)),
            item(9, "\(strong)/e", strong, unit: [5],
                 spans: [span(strong, .exact, .partlyExposed, severity: severity(5, 8, 20))], rates: (0.20, 0.1)),
            item(10, "\(cred)/chat", cred, unit: [6],
                 spans: [span(email, .exact, .masked, tagged: true, folded: .exposed)], rates: (0.35, 0.3)),
            item(11, "\(example)/doc", example, unit: [10],
                 spans: [span(example, .exact, .exposed, kind: .policy)], overRedacted: true, rates: (0.9, 0.9)),
            item(12, "ORD-ID/x", "ORD-ID", unit: [20], overRedacted: true, rates: (0.2, 0.1), layout: several),
            item(13, "ORD-ID/y", "ORD-ID", unit: [21], rates: (0.4, nil), layout: both),
            item(14, "SRC-FIXTURE", "SRC-FIXTURE", unit: [], overRedacted: true, itemID: "SRC-FIXTURE#1",
                 rates: (0.05, 0), layout: none),
            item(15, "SRC-FIXTURE", "SRC-FIXTURE", unit: [], itemID: "SRC-FIXTURE#2", rates: (0.15, 0.12))
        ]
    }

    func testTheSettingTotalsHaveTheOraclesValues() throws {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        let totals = OCRTally.make(figureItems(), harnessErrors: 2).totals
        XCTAssertEqual(totals.images, 18)
        XCTAssertEqual(totals.scoredItems, 16)
        XCTAssertEqual(totals.downscaled, 4)
        XCTAssertEqual(totals.effectiveScales.min(), 0.5)
        XCTAssertEqual(try XCTUnwrap(Stats.median(totals.effectiveScales)), 0.65, accuracy: 1e-12)
        // Layout totals.
        XCTAssertEqual(totals.rowReadAsSeveral, 2)
        XCTAssertEqual(totals.outOfOrder, 2)
        XCTAssertEqual(totals.noObservation, 1)
        // The over-redaction share's denominator is the ORD-* and SRC-FIXTURE items only.
        XCTAssertEqual(totals.ordinaryItems, 4)
        XCTAssertEqual(totals.overRedactedOrdinary, 2)
        // CER groups: every item; the ordinary group holds the ORD-* and fixture items, no secret or policy item;
        // the fixture group holds the fixture's items alone.
        XCTAssertEqual(totals.everyItem.rates.count, 16)
        XCTAssertEqual(totals.ordinary.rates.sorted(), [0.05, 0.15, 0.2, 0.4])
        XCTAssertEqual(totals.fixture.rates.sorted(), [0.05, 0.15])
        let groups: [(OCRErrorRates, [Double], [Double], Int, Int)] = [
            (totals.everyItem, [0.225, 0.9], [0.1, 0.9], 15, 1),
            (totals.ordinary, [0.175, 0.4], [0.1, 0.12], 3, 1),
            (totals.fixture, [0.1, 0.15], [0.06, 0.12], 2, 0)
        ]
        for (index, group) in groups.enumerated() {
            let (rates, withSpaces, withoutSpaces, count, leftOut) = group
            XCTAssertEqual(try XCTUnwrap(Stats.median(rates.rates)), withSpaces[0], accuracy: 1e-12, "group \(index)")
            XCTAssertEqual(try XCTUnwrap(Stats.nearestRankPercentile(rates.rates, 90)), withSpaces[1],
                           accuracy: 1e-12, "group \(index)")
            XCTAssertEqual(try XCTUnwrap(Stats.median(rates.ratesWithoutWhitespace)), withoutSpaces[0],
                           accuracy: 1e-12, "group \(index)")
            XCTAssertEqual(try XCTUnwrap(Stats.nearestRankPercentile(rates.ratesWithoutWhitespace, 90)),
                           withoutSpaces[1], accuracy: 1e-12, "group \(index)")
            XCTAssertEqual(rates.ratesWithoutWhitespace.count, count, "group \(index)")
            XCTAssertEqual(rates.leftOut, leftOut, "group \(index)")
        }
    }

    func testTheSecretCellFiguresHaveTheOraclesValues() throws {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        let tally = OCRTally.make(figureItems(), harnessErrors: 2)
        let cell = try XCTUnwrap(tally.cells[CellKey(category: assign, row: nil)]?.secret)
        XCTAssertEqual(cell.tags, OCRTagCounts(exact: 5, split: 1, spacingOnly: 2, misread: 1, notRead: 1))
        XCTAssertEqual(cell.scored, OutcomeCounts(masked: 2, partlyExposed: 4, exposed: 1))
        XCTAssertEqual(cell.exact, OutcomeCounts(masked: 1, partlyExposed: 3, exposed: 1))
        XCTAssertEqual(cell.spacingOnly, OutcomeCounts(masked: 1, partlyExposed: 1, exposed: 0))
        XCTAssertEqual(cell.split, OutcomeCounts(masked: 0, partlyExposed: 1, exposed: 0))
        XCTAssertEqual(cell.misread, OutcomeCounts(masked: 1, partlyExposed: 0, exposed: 0))
        // Severity over the four scored partly exposed spans; the split one is left out.
        let severity = try XCTUnwrap(cell.severity)
        XCTAssertEqual(severity.longestRun.median, 5.5, accuracy: 1e-12)
        XCTAssertEqual(severity.longestRun.max, 7, accuracy: 1e-12)
        XCTAssertEqual(severity.coveredShare.median, 0.65625, accuracy: 1e-12)
        XCTAssertEqual(severity.coveredShare.max, 10.0 / 11.0, accuracy: 1e-12)
        XCTAssertEqual(severity.longestShare.median, 0.46875, accuracy: 1e-12)
        XCTAssertEqual(severity.longestShare.max, 6.0 / 11.0, accuracy: 1e-12)
        // Spans in downscaled images: 4, of which 3 scored and 1 of those masked.
        XCTAssertEqual(cell.downscaledSpans, 4)
        XCTAssertEqual(cell.downscaledScored, 3)
        XCTAssertEqual(cell.downscaledMasked, 1)
        // Folded outcomes over all 10 spans, and those exposed only after removing whitespace and folding.
        XCTAssertEqual(cell.folded, OutcomeCounts(masked: 2, partlyExposed: 3, exposed: 5))
        XCTAssertEqual(cell.exposedOnlyWhenFolded, 4)
        XCTAssertEqual(cell.scoredUnits, 5)
        XCTAssertEqual(cell.unitsAllMasked, 1)
        XCTAssertEqual(cell.unitsWithNoScoreableSpan, 0)
        // The tagged span counts in its own cell, per cell.
        let email = try XCTUnwrap(tally.cells[CellKey(category: "PII-EMAIL", row: nil)]?.secret)
        XCTAssertEqual(email.folded, OutcomeCounts(masked: 0, partlyExposed: 0, exposed: 1))
        XCTAssertEqual(email.exposedOnlyWhenFolded, 1)
        XCTAssertEqual(email.downscaledSpans, 0)
        let cred = try XCTUnwrap(tally.cells[CellKey(category: "CRED-EMAIL-PASSWORD", row: nil)]?.secret)
        XCTAssertEqual(cred.spans, 0)
        XCTAssertEqual(cred.unitsWithNoScoreableSpan, 1)
    }

    func testTheReportPrintsTheOraclesFigures() throws {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match), its figures
        // formatted as Report formats them.
        let tally = OCRTally.make(figureItems(), harnessErrors: 2)
        let report = OCRReport.markdown(setting: OCRSetting.all[0], tally: tally, setup: try setup())
        let expected = [
            "- Images: 18 (scored 16, harness errors 2).",
            "- Downscaled images: 4 (effective scale: minimum 0.500, median 0.650 px per pt).",
            "- Items with a source line read as more than one observation: 2.",
            "- Items with observations out of top-to-bottom, left-to-right order: 2.",
            "- Items with no observation: 1.",
            "Vision's joined text: 2/4, 50.0 % [15.0 %, 85.0 %].",
            "| Every rendered item | 16 | 22.5 % | 90.0 % | 15 | 10.0 % | 90.0 % | 1 |",
            "| Ordinary items (ORD-* and SRC-FIXTURE) | 4 | 17.5 % | 40.0 % | 3 | 10.0 % | 12.0 % | 1 |",
            "| SRC-FIXTURE | 2 | 10.0 % | 15.0 % | 2 | 6.0 % | 12.0 % | 0 |",
            "| ASSIGN-ENV-STRONG | - | 4 | 5.5, 7.0 | 65.6 %, 90.9 % | 46.9 %, 54.5 % |",
            "| ASSIGN-ENV-STRONG | - | 4 | 3 | 1 | 1/4, 25.0 % [4.6 %, 69.9 %] |"
        ]
        for line in expected {
            XCTAssertTrue(report.contains(line), line)
        }
        XCTAssertEqual(section("Whitespace removed and confusables folded", of: report).filter { $0.hasPrefix("| ") }, [
            "| Category | Row | Spans | Folded masked | Folded partly exposed | Folded exposed | Exposed only after "
                + "removing whitespace and folding |",
            "| --- | --- | --- | --- | --- | --- | --- |",
            "| ASSIGN-ENV-STRONG | - | 10 | 2 | 3 | 5 | 4 |",
            "| CRED-EMAIL-PASSWORD | - | 0 | 0 | 0 | 0 | 0 |",
            "| PII-EMAIL | - | 1 | 0 | 0 | 1 | 1 |"
        ])
        // Recall by tag: one line per secret row with any span (CRED-EMAIL-PASSWORD has none). Split and misread
        // recall are proportions with their interval, "n = 0" when there is none; exact and spacing-only are counts.
        XCTAssertEqual(section("Recall by tag", of: report).filter { $0.hasPrefix("| ") }, [
            "| Category | Row | Exact n | Exact masked | Spacing-only n | Spacing-only masked | Split n | Split masked "
                + "/ partly / exposed | Split recall [95 %] | Misread n | Misread masked / partly / exposed | Misread "
                + "recall [95 %] |",
            "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |",
            "| ASSIGN-ENV-STRONG | - | 5 | 1 | 2 | 1 | 1 | 0 / 1 / 0 | 0/1, 0.0 % [0.0 %, 79.3 %] | 1 | 1 / 0 / 0 | "
                + "1/1, 100.0 % [20.7 %, 100.0 %] |",
            "| PII-EMAIL | - | 1 | 1 | 0 | 0 | 0 | 0 / 0 / 0 | n = 0 | 0 | 0 / 0 / 0 | n = 0 |"
        ])
        let byTagNote = section("Recall by tag", of: report).joined(separator: " ")
        XCTAssertTrue(byTagNote.contains("decision 8a"))
        XCTAssertTrue(byTagNote.contains("Spans not read by OCR have no output outcome"))
        let foldedNote = section("Whitespace removed and confusables folded", of: report).joined(separator: " ")
        XCTAssertTrue(foldedNote.contains("it includes spans whose only difference from the output is whitespace"))
        XCTAssertTrue(foldedNote.contains("(O/0, l/1/I, S/5, B/8)"))
    }

    func testTheNotesStateTheLayoutSeverityAndNotReadRules() throws {
        let tally = OCRTally.make(figureItems(), harnessErrors: 0)
        let notes = section("Notes", of: OCRReport.markdown(setting: OCRSetting.all[0], tally: tally,
                                                           setup: try setup())).joined(separator: "\n")
        XCTAssertTrue(notes.contains("An observation whose middle lies on an edge two bands share, or at equal "
            + "distance from two bands, is assigned to the upper band."))
        XCTAssertTrue(notes.contains("A spacing-only span's severity is measured on its text with whitespace removed"))
        XCTAssertTrue(notes.contains("A span in which Vision broke every run of 4 scalars (for example by inserting "
            + "spaces) has a masked baseline and is counted as not read (PROTOCOL.md, \"Metrics\")"))
        XCTAssertTrue(notes.contains("it may then appear in the table of spans with whitespace removed and "
            + "confusables folded."))
        XCTAssertTrue(notes.contains("fewer than 5 templates with at least one such span (decision 9)"))
    }

    // MARK: - The failure list

    func testTheFailureListHasOneLinePerFailingTemplateSpanOrTemplate() throws {
        let token = "TOK-GITHUB-CLASSIC"
        let bare = "TOK-GITHUB-CLASSIC/bare-log"
        let chat = "CRED-EMAIL-PASSWORD/chat"
        let first = [
            item(0, bare, token, row: .bare, unit: [1], spans: [span(token, .exact, .exposed)]),
            item(1, bare, token, row: .bare, unit: [1], spans: [span(token, .exact, .masked)]),
            item(2, chat, "CRED-EMAIL-PASSWORD", unit: [2], spans: [
                span("PII-EMAIL", .exact, .exposed, tagged: true), span("CRED-EMAIL-PASSWORD", .exact, .masked)
            ]),
            item(3, "GAP-ID-SSN/sql", "GAP-ID-SSN", unit: [3], spans: [span("GAP-ID-SSN", .split, .masked)]),
            item(4, "ORD-ID/get-pk", "ORD-ID", unit: [4], altered: true),
            item(5, "ORD-ID/indented", "ORD-ID", unit: [5]),
            item(6, "SRC-FIXTURE", "SRC-FIXTURE", unit: [], itemID: "SRC-FIXTURE#1")
        ]
        let second = [
            item(0, bare, token, row: .bare, unit: [1], spans: [span(token, .split, .partlyExposed)]),
            item(1, bare, token, row: .bare, unit: [1], spans: [span(token, .exact, .masked)]),
            item(3, "GAP-ID-SSN/sql", "GAP-ID-SSN", unit: [3], spans: [span("GAP-ID-SSN", .exact, .masked)]),
            item(4, "ORD-ID/get-pk", "ORD-ID", unit: [4]),
            item(6, "SRC-FIXTURE", "SRC-FIXTURE", unit: [], altered: true, itemID: "SRC-FIXTURE#1")
        ]
        let lines = OCRReport.failureLines([first, second], templates: F.file.templates)
        XCTAssertEqual(lines, [
            "PII-EMAIL - CRED-EMAIL-PASSWORD/chat {CAT:PII-EMAIL}{EMAIL:io} 0/0/1|0|- 0/0/0|0|-",
            "TOK-GITHUB-CLASSIC bare TOK-GITHUB-CLASSIC/bare-log {ALNUM:36} 1/0/1|0|- 1/0/0|1|-",
            "ORD-ID - ORD-ID/get-pk - -/-/-|-|1 -/-/-|-|0",
            "SRC-FIXTURE - SRC-FIXTURE#1 - -/-/-|-|0 -/-/-|-|1"
        ])
        // Every line is one the privacy check reads with the OCR field rule.
        let split = OCRPrivacy.splitOCRLines(lines.joined(separator: "\n"), settings: 2)
        XCTAssertEqual(split.boundaries.count, lines.count)
    }

    // MARK: - Privacy

    /// The HarnessFixtures corpus scored with mocked Vision data: J is the item's text, as a perfect read, O is a
    /// fake redactor's output, and each source line is one observation in its row.
    private func mockedRun(_ corpus: HarnessCorpus, _ redactor: (String) -> String) -> [OCRScoredItem] {
        corpus.items.enumerated().map { index, entry in
            let text = entry.corpusItem.text
            let lines = text.components(separatedBy: "\n")
            let height = 1 / Double(lines.count)
            let bands = lines.indices.map { row in
                RowBand(yBottom: 1 - Double(row + 1) * height, yTop: 1 - Double(row) * height)
            }
            let observations = lines.indices.map { row in
                OCRObservation(text: lines[row], bounds: CGRect(x: 0.1, y: bands[row].yBottom + height / 4,
                                                                width: 0.5, height: height / 2))
            }
            return OCRScoring.score(entry, index: index, observations: observations, reference: text,
                                    output: redactor(text), bands: bands, downscaled: false, effectiveScale: 1)
        }
    }

    func testNoReportPooledBlockOrFailureListHoldsGeneratedText() throws {
        let corpus = try F.corpus()
        let targeted = F.targeted(corpus, F.reportEdits)
        let redactors = [F.identity, F.maskEverything, targeted]
        let runs = redactors.map { mockedRun(corpus, $0) }
        // A hand-made item with a fake token built by concatenation, scored as exposed.
        let body = String(repeating: "Zq7", count: 12)
        let tokenText = "token ghp_" + body + " leaked"
        let tokenSpan = GeneratedSpan(start: 10, end: 46, kind: .secret, category: "TOK-GITHUB-CLASSIC")
        let tokenItem = CorpusItem(id: "TOK-GITHUB-CLASSIC/bare-log#9", category: "TOK-GITHUB-CLASSIC", row: .bare,
                                   text: tokenText, spans: [tokenSpan])
        let tokenEntry = HarnessCorpus.Item(corpusItem: tokenItem, templateID: "TOK-GITHUB-CLASSIC/bare-log",
                                            unitKey: [42])
        let tokenScored = OCRScoring.score(tokenEntry, index: corpus.items.count, observations: [],
                                           reference: tokenText, output: tokenText,
                                           bands: [RowBand(yBottom: 0, yTop: 1)], downscaled: false, effectiveScale: 1)
        let settings = runs.map { $0 + [tokenScored] }
        let tallies = settings.map { OCRTally.make($0, harnessErrors: 0) }
        let setup = try setup()
        var documents: [String] = []
        for (setting, tally) in zip(OCRSetting.all, tallies) {
            documents.append(OCRReport.markdown(setting: setting, tally: tally, setup: setup))
        }
        documents.append(OCRReport.pooledMarkdown(settings: Array(OCRSetting.all.prefix(3)), tallies: tallies,
                                                  setup: setup))
        let failures = OCRReport.failureLines(settings, templates: F.file.templates)
        XCTAssertTrue(failures.contains { $0.hasPrefix("TOK-GITHUB-CLASSIC bare TOK-GITHUB-CLASSIC/bare-log ") },
                      "control: the exposed token's template is listed")
        documents.append(failures.joined(separator: "\n"))
        let outputs = redactors.flatMap { redactor in corpus.items.map { redactor($0.corpusItem.text) } }
        let forbidden = F.generatedTexts(corpus) + outputs + [tokenText, "ghp_" + body, body]
        var runsOfSpans = F.spanRuns(corpus)
        let tokenScalars = body.unicodeScalars.map(\.value)
        for start in 0...(tokenScalars.count - 8) {
            runsOfSpans.append(Array(tokenScalars[start..<start + 8]))
        }
        // Control: the search finds the runs in the item texts.
        let itemTexts = corpus.items.map(\.corpusItem.text).joined(separator: "\n") + "\n" + tokenText
        XCTAssertEqual(F.runsFound(in: itemTexts, runsOfSpans), Array(runsOfSpans.indices))
        for (documentIndex, document) in documents.enumerated() {
            for (textIndex, text) in forbidden.enumerated() where F.containsScalars(document, text) {
                XCTFail("document \(documentIndex) holds generated text \(textIndex)")
            }
            for runIndex in F.runsFound(in: document, runsOfSpans) {
                XCTFail("document \(documentIndex) holds run \(runIndex) of a span")
            }
        }
    }

    // MARK: - The OCR field rule

    private func controlItem(_ text: String) -> HarnessCorpus.Item {
        let item = CorpusItem(id: "OCR-CONTROL#1", category: "ORD-ID", row: nil, text: text, spans: [])
        return HarnessCorpus.Item(corpusItem: item, templateID: "OCR-CONTROL", unitKey: [])
    }

    private let bareID = "TOK-GITHUB-CLASSIC/bare-log"

    private func ocrLine(_ templateID: String, _ shape: String, row: String = "bare") -> String {
        "TOK-GITHUB-CLASSIC \(row) \(templateID) \(shape) " + OCRPrivacy.controlCounts(2)
    }

    func testTheOCRRuleKeepsAShapeFieldPublicAndFindsTheShapeElsewhere() throws {
        let templates = F.file.templates
        let template = try XCTUnwrap(templates.first { $0.id == bareID })
        let shape = Shape.of(template.item.spans[0])
        let item = controlItem(shape)
        let line = ocrLine(bareID, shape)
        let inField = OCRPrivacy.check(documents: [line], settings: 2, items: [item], templates: templates,
                                       outputs: [])
        XCTAssertEqual(inField.findings, [])
        XCTAssertEqual(inField.ocrLines, 1)
        XCTAssertGreaterThan(inField.printedFieldMatches, 0)
        let elsewhere = OCRPrivacy.check(documents: ["printed " + shape], settings: 2, items: [item],
                                         templates: templates, outputs: [])
        XCTAssertEqual(elsewhere.findings, ["document 0 holds the item text of corpus item 0"])
        // A shape the line's template does not have is not public.
        let wrong = OCRPrivacy.check(documents: [ocrLine("ORD-ID/get-pk", shape, row: "-")], settings: 2,
                                     items: [item], templates: templates, outputs: [])
        XCTAssertEqual(wrong.findings, ["document 0 holds the item text of corpus item 0"])
        // Control: the unchanged step-5 check alone cannot read the OCR line, so it finds the shape there.
        let plain = GeneratedTextCheck.run(documents: [line], items: [item], templates: templates, outputs: [])
        XCTAssertEqual(plain.findings, ["document 0 holds the item text of corpus item 0"])
    }

    func testTheOCRRuleFindsATextCrossingIntoTheCountsOrInsideThem() throws {
        let templates = F.file.templates
        let template = try XCTUnwrap(templates.first { $0.id == bareID })
        let shape = Shape.of(template.item.spans[0])
        let line = ocrLine(bareID, shape)
        let tail = String(String.UnicodeScalarView(shape.unicodeScalars.suffix(4)))
        let crossing = OCRPrivacy.check(documents: [line], settings: 2, items: [controlItem(tail + " 1/0/")],
                                        templates: templates, outputs: [])
        XCTAssertEqual(crossing.findings,
                       ["document 0 holds the item text of corpus item 0 across a failure line's shape and counts"])
        let inside = OCRPrivacy.check(documents: [line], settings: 2, items: [controlItem("0|0|- 1/0/0")],
                                      templates: templates, outputs: [])
        XCTAssertEqual(inside.findings, ["document 0 holds the item text of corpus item 0"])
        // An output, not only an item text, is found crossing.
        let output = OCRPrivacy.check(documents: [line], settings: 2, items: [controlItem("unrelated")],
                                      templates: templates, outputs: [[tail + " 1/0/0"]])
        XCTAssertEqual(output.findings, [
            "document 0 holds the output on path 0 of corpus item 0 across a failure line's shape and counts"
        ])
    }

    func testTheOCRRuleKeepsATemplateIDFieldPublicAndFindsAMadeUpOne() {
        let templates = F.file.templates
        let item = controlItem("CLASSIC/bare")
        let real = OCRPrivacy.check(documents: [ocrLine(bareID, "-")], settings: 2, items: [item],
                                    templates: templates, outputs: [])
        XCTAssertEqual(real.findings, [])
        XCTAssertGreaterThan(real.printedFieldMatches, 0)
        let madeUp = OCRPrivacy.check(documents: [ocrLine("TOK-GITHUB-CLASSIC/bare-made-up", "-")], settings: 2,
                                      items: [item], templates: templates, outputs: [])
        XCTAssertEqual(madeUp.findings, ["document 0 holds the item text of corpus item 0"])
    }

    func testOtherLinesPassThroughTheOCRRuleUnchanged() {
        let stepFive = "TOK-GITHUB-CLASSIC bare TOK-GITHUB-CLASSIC/bare-log {ALNUM:36} 0/0/6"
        let table = "| TOK-GITHUB-CLASSIC | bare | 6 | 1 | 0 |"
        for document in [stepFive, table, stepFive + "\n" + table, ""] {
            let split = OCRPrivacy.splitOCRLines(document, settings: 8)
            XCTAssertTrue(split.document == document, "a line changed")
            XCTAssertEqual(split.boundaries, [])
        }
        let ocr = "A - B - 1/0/0|0|- -/-/-|-|2"
        let split = OCRPrivacy.splitOCRLines("x\n" + ocr, settings: 2)
        XCTAssertTrue(split.document == "x\nA - B - 0/0/0\n 1/0/0|0|- -/-/-|-|2", "the OCR line is not split")
        XCTAssertEqual(split.boundaries, [9])
        // Too few count fields for the settings: not an OCR line.
        XCTAssertEqual(OCRPrivacy.splitOCRLines(ocr, settings: 3).boundaries, [])
    }

    func testACountFieldHasFiveWholeNumbersOrDashes() {
        for field in ["1/0/0|0|-", "-/-/-|-|2", "12/3/45|6|7"] {
            XCTAssertTrue(OCRPrivacy.isCountField(field), field)
        }
        for field in ["1/0/0", "1/0/0|0", "a/0/0|0|0", "1//0|0|0", "1/0/0|0|0|0", "1/0/0/0|0|0", ""] {
            XCTAssertFalse(OCRPrivacy.isCountField(field), field)
        }
    }

    func testTheOCRRulesControlsPassOnTheDevelopmentCorpus() throws {
        // Not mocked: the real development corpus and templates, as the full run uses them.
        let development = try DevelopmentCorpus.shared.get()
        let corpus = try XCTUnwrap(development.corpus, "the development corpus has errors")
        XCTAssertEqual(OCRPrivacy.controls(corpus: corpus, templates: development.templates), [])
    }
}
