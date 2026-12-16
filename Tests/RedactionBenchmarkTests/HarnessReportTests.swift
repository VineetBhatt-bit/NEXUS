// Copyright (c) 2026 Vineet Bhatt
// Tests of the harness's scoring of one path and of its run report (harness step 4). Mocked: fake redactors, not the
// app's. The corpus is real (the real generator on the test templates of HarnessTestSupport.swift) and the scoring
// core is the real step-3 code; only the redactors are fakes, so nothing here measures the app's redaction. The
// expected percentages and Wilson intervals were computed by hand and checked in Python, not by the Swift code.

import XCTest

final class HarnessReportTests: XCTestCase {
    private typealias F = HarnessFixtures

    private func item(_ corpus: HarnessCorpus, _ id: String) throws -> CorpusItem {
        try XCTUnwrap(corpus.items.first { $0.corpusItem.id == id }?.corpusItem, id)
    }

    private func scored(_ items: [ScoredItem], _ id: String) throws -> ScoredItem {
        try XCTUnwrap(items.first { $0.itemID == id }, id)
    }

    private func spanText(_ item: CorpusItem, _ index: Int) -> String {
        let span = item.spans[index]
        let scalars = Array(item.text.unicodeScalars)
        return String(String.UnicodeScalarView(scalars[span.start..<span.end]))
    }

    // MARK: - The corpus

    func testTheCorpusHoldsTheGeneratedItemsThenTheFixtureLines() throws {
        let corpus = try F.corpus()
        XCTAssertEqual(corpus.items.count, 9 * 6 + 2)
        XCTAssertEqual(corpus.hash, F.generated.hash)
        // Compared without XCTAssertEqual, whose failure message would print the generated items.
        XCTAssertTrue(corpus.items.prefix(54).map(\.corpusItem) == F.generated.items, "the generated items, in order")
        let fixture = corpus.items.suffix(2)
        XCTAssertEqual(fixture.map(\.corpusItem.id), ["SRC-FIXTURE#1", "SRC-FIXTURE#2"])
        XCTAssertTrue(fixture.map(\.corpusItem.text) == F.fixtureLines, "the fixture lines, in order")
        for entry in fixture {
            XCTAssertEqual(entry.corpusItem.category, "SRC-FIXTURE")
            XCTAssertNil(entry.corpusItem.row)
            XCTAssertEqual(entry.corpusItem.spans, [])
            XCTAssertEqual(entry.templateID, "SRC-FIXTURE")
            XCTAssertEqual(entry.unitKey, [])
        }
        let first = try XCTUnwrap(corpus.items.first)
        XCTAssertEqual(first.templateID, "TOK-GITHUB-CLASSIC/bare-log")
        let template = try XCTUnwrap(F.file.templates.first { $0.id == "TOK-GITHUB-CLASSIC/bare-log" })
        XCTAssertEqual(first.unitKey, Skeleton.key(of: template))
        XCTAssertEqual(HarnessCorpus.templateID(of: "ORD-ID/a/b#12"), "ORD-ID/a/b")
        XCTAssertEqual(HarnessCorpus.templateID(of: "SRC-FIXTURE#3"), "SRC-FIXTURE")
    }

    // MARK: - Scoring one path

    func testTheIdentityExposesEverySpanAndKeepsEveryItem() throws {
        let corpus = try F.corpus()
        let items = Harness.score(corpus, path: .text, redactor: F.identity)
        XCTAssertEqual(items.map(\.itemID), corpus.items.map(\.corpusItem.id))
        for item in items {
            XCTAssertFalse(item.altered, item.itemID)
            XCTAssertTrue(item.spans.allSatisfy { $0.outcome == .exposed && $0.severity == nil }, item.itemID)
            if CellKind(category: item.templateCategory).isSecret {
                XCTAssertEqual(item.collateral?.lost, 0, item.itemID)
            } else {
                XCTAssertNil(item.collateral, item.itemID)
            }
        }
        let token = try scored(items, "TOK-GITHUB-CLASSIC/bare-log#1")
        XCTAssertEqual(token.templateID, "TOK-GITHUB-CLASSIC/bare-log")
        XCTAssertEqual(token.templateCategory, "TOK-GITHUB-CLASSIC")
        XCTAssertEqual(token.templateRow, .bare)
        XCTAssertEqual(token.collateral?.total, "token ghp_ leaked".unicodeScalars.count)
    }

    func testMaskingEverythingMasksEverySpanAndAltersEveryItem() throws {
        let corpus = try F.corpus()
        for path in HarnessPath.allCases {
            let items = Harness.score(corpus, path: path, redactor: F.maskEverything)
            for item in items {
                XCTAssertTrue(item.altered, "\(path.name) \(item.itemID)")
                XCTAssertTrue(item.spans.allSatisfy { $0.outcome == .masked }, "\(path.name) \(item.itemID)")
                if let collateral = item.collateral {
                    XCTAssertEqual(collateral.lost, collateral.total, "\(path.name) \(item.itemID)")
                    XCTAssertGreaterThan(collateral.total, 0, "\(path.name) \(item.itemID)")
                }
            }
        }
    }

    func testATaggedSpanIsOneWhoseCategoryDiffersFromItsTemplates() throws {
        let corpus = try F.corpus()
        let items = Harness.score(corpus, path: .text, redactor: F.identity)
        let login = try scored(items, "CRED-EMAIL-PASSWORD/chat#1")
        XCTAssertEqual(login.spans.map(\.category), ["PII-EMAIL", "CRED-EMAIL-PASSWORD"])
        XCTAssertEqual(login.spans.map(\.tagged), [true, false])
        XCTAssertEqual(login.spans.map(\.kind), [.secret, .secret])
        let phone = try scored(items, "POL-EXAMPLE-PHONE/docs#1")
        XCTAssertEqual(phone.spans.map(\.category), ["PII-PHONE-INTL"])
        XCTAssertEqual(phone.spans.map(\.tagged), [true])
        XCTAssertEqual(phone.spans.map(\.kind), [.policy])
        let card = try scored(items, "POL-CARD-ROW-LIKE/table#1")
        XCTAssertEqual(card.spans.map(\.category), ["POL-CARD-ROW-LIKE"])
        XCTAssertEqual(card.spans.map(\.tagged), [false])
        XCTAssertEqual(card.spans.map(\.kind), [.policy])
    }

    func testOutcomesAndSeverityComeFromTheScoringCore() throws {
        let corpus = try F.corpus()
        let redactor = F.targeted(corpus, F.reportEdits)
        let items = Harness.score(corpus, path: .text, redactor: redactor)
        XCTAssertEqual(try scored(items, "TOK-GITHUB-CLASSIC/bare-log#1").spans.map(\.outcome), [.masked])
        XCTAssertEqual(try scored(items, "TOK-GITHUB-CLASSIC/bare-log#6").spans.map(\.outcome), [.exposed])
        let ends = try scored(items, "TOK-GITHUB-CLASSIC/bare-log#5")
        XCTAssertEqual(ends.spans.map(\.outcome), [.partlyExposed])
        XCTAssertEqual(ends.spans.first?.severity, Severity(longestRun: 6, coveredByRunsOf4: 10, length: 36))
        let cut = try scored(items, "TOK-GITHUB-CLASSIC/bare-log#4")
        XCTAssertEqual(cut.spans.map(\.outcome), [.partlyExposed])
        XCTAssertEqual(cut.spans.first?.severity, Severity(longestRun: 4, coveredByRunsOf4: 4, length: 36))
        // The same span and output given to the scoring core directly.
        let source = try item(corpus, "TOK-GITHUB-CLASSIC/bare-log#4")
        let output = redactor(source.text)
        let direct = SpanScoring.scored(span: spanText(source, 0), output: output, multiLine: false)
        XCTAssertEqual(direct.outcome, .partlyExposed)
        XCTAssertEqual(direct.severity, cut.spans.first?.severity)
        let login = try scored(items, "CRED-EMAIL-PASSWORD/chat#2")
        XCTAssertEqual(login.spans.map(\.outcome), [.exposed, .masked])
    }

    func testAMultiLineItemIsScoredWithItsLineBreaksRemoved() throws {
        let corpus = try F.corpus()
        let edits: [String: [FakeEdit]] = [
            "POL-CARD-ROW-LIKE/table#1": [.breakLine(span: 0)],
            "TOK-GITHUB-CLASSIC/bare-log#1": [.breakLine(span: 0)]
        ]
        let items = Harness.score(corpus, path: .text, redactor: F.targeted(corpus, edits))
        // The card item has two lines, so a line break inside its span is removed before matching.
        XCTAssertTrue(try item(corpus, "POL-CARD-ROW-LIKE/table#1").text.unicodeScalars.contains("\n"))
        XCTAssertEqual(try scored(items, "POL-CARD-ROW-LIKE/table#1").spans.map(\.outcome), [.exposed])
        XCTAssertTrue(try scored(items, "POL-CARD-ROW-LIKE/table#1").altered)
        // The token item has one line, so the break splits its span into two runs of 18.
        let token = try scored(items, "TOK-GITHUB-CLASSIC/bare-log#1")
        XCTAssertEqual(token.spans.map(\.outcome), [.partlyExposed])
        XCTAssertEqual(token.spans.first?.severity?.longestRun, 18)
    }

    func testTheTranscriptPathComparesWithTheTrimmedInput() throws {
        let corpus = try F.corpus()
        let id = "ORD-ID/indented#1"
        let trimming = F.targeted(corpus, [id: [.trim]])
        let identityText = Harness.score(corpus, path: .text, redactor: F.identity)
        let identityTranscript = Harness.score(corpus, path: .transcriptExcerpt, redactor: F.identity)
        let trimmedText = Harness.score(corpus, path: .text, redactor: trimming)
        let trimmedTranscript = Harness.score(corpus, path: .transcriptExcerpt, redactor: trimming)
        let trimmedPrompt = Harness.score(corpus, path: .promptRedact, redactor: trimming)
        XCTAssertFalse(try scored(identityText, id).altered)
        XCTAssertTrue(try scored(identityTranscript, id).altered, "the untrimmed output differs from the reference")
        XCTAssertTrue(try scored(trimmedText, id).altered)
        XCTAssertFalse(try scored(trimmedTranscript, id).altered, "a trim alone is never an alteration")
        XCTAssertTrue(try scored(trimmedPrompt, id).altered)
    }

    func testCollateralIsMeasuredOnEachPathsInput() throws {
        let corpus = try F.corpus()
        let id = "ASSIGN-ENV-STRONG/indented#1"
        let source = try item(corpus, id)
        let redactor = F.targeted(corpus, [id: [.mask(span: 0), .trim]])
        let nonSpan = "  export DB_PASSWORD=".unicodeScalars.count
        // The output keeps all the non-span text but the two leading spaces.
        let expected: [(path: HarnessPath, lost: Int, total: Int)] = [
            (.text, 2, nonSpan),
            (.promptRedact, 2, nonSpan),
            (.screenToPrompt, 2, nonSpan),
            (.transcriptExcerpt, 0, nonSpan - 2)
        ]
        for testCase in expected {
            let items = Harness.score(corpus, path: testCase.path, redactor: redactor)
            let collateral = try XCTUnwrap(try scored(items, id).collateral, testCase.path.name)
            XCTAssertEqual(collateral.lost, testCase.lost, testCase.path.name)
            XCTAssertEqual(collateral.total, testCase.total, testCase.path.name)
            let ranges = source.spans.map { $0.start..<$0.end }
            let input = testCase.path.collateralInput(item: source.text, spanRanges: ranges)
            let direct = SpanScoring.collateral(item: input.item, spanRanges: input.spanRanges,
                                                output: redactor(source.text))
            XCTAssertEqual(direct.lost, collateral.lost, testCase.path.name)
            XCTAssertEqual(direct.total, collateral.total, testCase.path.name)
            XCTAssertNil(try scored(items, "ORD-ID/indented#1").collateral, testCase.path.name)
            XCTAssertNil(try scored(items, "POL-EXAMPLE-PHONE/docs#1").collateral, testCase.path.name)
        }
    }

    // MARK: - The report

    private func textReport(cardLike: Report.CardLikeFigures? = nil) throws -> String {
        let corpus = try F.corpus()
        let items = Harness.score(corpus, path: .text, redactor: F.targeted(corpus, F.reportEdits))
        return Report.markdown(path: .text, items: items, corpusHash: corpus.hash, cardLike: cardLike)
    }

    private func assertContains(
        _ report: String,
        _ line: String,
        file: StaticString = #filePath,
        line number: UInt = #line
    ) {
        let lines = report.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        XCTAssertTrue(lines.contains(line), "missing: \(line)", file: file, line: number)
    }

    /// The fields of the one table row that starts with `start`, such as "| PII-IBAN | - |", without the outer bars.
    private func fields(
        _ report: String,
        _ start: String,
        file: StaticString = #filePath,
        line number: UInt = #line
    ) throws -> [String] {
        let lines = report.split(separator: "\n").map(String.init).filter { $0.hasPrefix(start) }
        XCTAssertEqual(lines.count, 1, start, file: file, line: number)
        let line = try XCTUnwrap(lines.first, start, file: file, line: number)
        let inner = String(line.dropFirst(2).dropLast(2))
        return inner.components(separatedBy: " | ")
    }

    func testTheHeaderNamesThePathTheHashAndTheItemCounts() throws {
        let corpus = try F.corpus()
        let report = try textReport()
        let items = Harness.score(corpus, path: .text, redactor: F.identity)
        let counts = ItemKindCounts(items)
        XCTAssertEqual(counts.covered, 24)
        XCTAssertEqual(counts.knownGap, 6)
        XCTAssertEqual(counts.ordinary, 12)
        XCTAssertEqual(counts.projectSource, 2)
        XCTAssertEqual(counts.policy, 12)
        XCTAssertEqual(counts.other, 0)
        XCTAssertEqual(counts.total, 56)
        XCTAssertTrue(report.hasPrefix("# Redaction benchmark run: the text path\n"))
        assertContains(report, "- Path: `text`, scoring `ScreenPrivacy.redact`.")
        assertContains(report, "- Corpus hash asserted: `\(corpus.hash)`.")
        assertContains(report, "- Items by kind: covered 24, known gap 6, ordinary 12, project source (SRC-FIXTURE) 2, "
                       + "policy-dependent 12, other 0; 56 in all.")
    }

    func testTheHeaderSaysWhichFiguresCarryNoIntervalAndWhy() throws {
        let corpus = try F.corpus()
        let rows = corpus.items.map { (category: $0.corpusItem.category, text: $0.corpusItem.text) }
        let report = try textReport(cardLike: (CardLike.corpusShare(rows), CardLike.exactShareCount()))
        assertContains(report, "- A proportion is given as its counts, a percentage with one decimal, and its 95 % "
                       + "Wilson score interval (z = 1.96) in brackets. A cell with n = 0 shows \"n = 0\" and no "
                       + "proportion.")
        assertContains(report, "- Three figures are given as counts and a percentage only, with no interval: the "
                       + "pooled collateral share, because it is counted over characters, which are not independent; "
                       + "the corpus card-like share, because the templates written set it; and the exact card-like "
                       + "share of random rows, because it is exact. Every other proportion keeps its Wilson "
                       + "interval.")
        assertContains(report, "- Medians and maxima (exposure severity, the collateral median) summarise values per "
                       + "span or per item; they are not proportions and have no interval.")
        // The header comes before the first section, and the three figures it names are printed without brackets.
        let header = try XCTUnwrap(report.range(of: "- Three figures are given"))
        let firstSection = try XCTUnwrap(report.range(of: "\n## "))
        XCTAssertLessThan(header.lowerBound, firstSection.lowerBound)
        let bare = try fields(report, "| TOK-GITHUB-CLASSIC | bare |")
        XCTAssertEqual(bare[14], "0/102, 0.0 %", "the pooled collateral share")
        XCTAssertTrue(report.contains("counted per line: \(CardLike.corpusShare(rows).cardLike)/"))
        let lines = report.split(separator: "\n").map(String.init)
        let corpusShare = try XCTUnwrap(lines.first { $0.hasPrefix("- Card-like share of the card rows") })
        let exact = try XCTUnwrap(lines.first { $0.hasPrefix("- Exact card-like share") })
        let maskedRate = try XCTUnwrap(lines.first { $0.hasPrefix("- Masked rate within card-like rows") })
        XCTAssertFalse(corpusShare.contains("["))
        XCTAssertFalse(exact.contains("["))
        XCTAssertTrue(maskedRate.contains("["), "every other proportion keeps its interval")
    }

    func testTheSecretSectionsGiveCountsRecallExposureSeverityAndCollateral() throws {
        let report = try textReport()
        let masked6 = "6/6, 100.0 % [61.0 %, 100.0 %]"
        let none6 = "0/6, 0.0 % [0.0 %, 39.0 %]"
        let one1 = "1/1, 100.0 % [20.7 %, 100.0 %]"
        let zero1 = "0/1, 0.0 % [0.0 %, 79.3 %]"
        // Bare row: 3 masked; 2 partly exposed, one with a run of 4 and 4 of 36 scalars covered, one with runs of 6
        // and 4, so 10 covered; 1 exposed. Severity medians and maxima: runs 5 and 6, covered 7/36 and 10/36,
        // longest share 5/36 and 6/36. 17 non-span scalars per item, all kept.
        assertContains(report, "| TOK-GITHUB-CLASSIC | bare | 6 | 1 | 3 | 2 | 1 | 3/6, 50.0 % [18.8 %, 81.2 %] | "
                       + "\(zero1) | 2/6, 33.3 % [9.7 %, 70.0 %] | 1/6, 16.7 % [3.0 %, 56.4 %] | 5.0, 6.0 | "
                       + "19.4 %, 27.8 % | 13.9 %, 16.7 % | 0/102, 0.0 % | 0.0 % | low n |")
        assertContains(report, "| TOK-GITHUB-CLASSIC | assigned | 6 | 1 | 6 | 0 | 0 | \(masked6) | \(one1) | "
                       + "\(none6) | \(none6) | - | - | - | 0/120, 0.0 % | 0.0 % | low n |")
        // The password spans are masked; the tagged email spans count under PII-EMAIL, which has no template.
        let credPrefix = "| CRED-EMAIL-PASSWORD | - | 6 | 1 | 6 | 0 | 0 | \(masked6) | \(one1) | \(none6) | \(none6) "
            + "| - | - | - | 0/"
        XCTAssertTrue(report.contains(credPrefix), "CRED-EMAIL-PASSWORD row")
        assertContains(report, "| PII-EMAIL | - | 6 | 0 | 0 | 0 | 6 | \(none6) | n = 0 | \(none6) | \(masked6) | - | "
                       + "- | - | - | - | low n |")
        assertContains(report, "| ASSIGN-ENV-STRONG | - | 6 | 1 | 0 | 0 | 6 | \(none6) | \(zero1) | \(none6) | "
                       + "\(masked6) | - | - | - | 0/126, 0.0 % | 0.0 % | low n |")
        let gapPrefix = "| GAP-ID-SSN | - | 6 | 1 | 1 | 0 | 5 | 1/6, 16.7 % [3.0 %, 56.4 %] | \(zero1) | "
            + "\(none6) | 5/6, 83.3 % [43.6 %, 97.0 %] | - | - | - | 0/"
        XCTAssertTrue(report.contains(gapPrefix), "GAP-ID-SSN row")
        // The known gap is in its own section, after the covered ones; a policy span makes no secret cell.
        let covered = try XCTUnwrap(report.range(of: "## Covered categories"))
        let knownGap = try XCTUnwrap(report.range(of: "## Known-gap categories"))
        let gapRow = try XCTUnwrap(report.range(of: "| GAP-ID-SSN |"))
        XCTAssertLessThan(covered.lowerBound, knownGap.lowerBound)
        XCTAssertLessThan(knownGap.lowerBound, gapRow.lowerBound)
        XCTAssertFalse(report.contains("| PII-PHONE-INTL |"))
    }

    func testTheOrdinaryAndPolicySectionsGiveRatesAndPolicySpans() throws {
        let report = try textReport()
        assertContains(report, "| ORD-ID | 12 | 2 | 1 | 1/12, 8.3 % [1.5 %, 35.4 %] | 1/2, 50.0 % [9.5 %, 90.5 %] | "
                       + "low n |")
        assertContains(report, "| SRC-FIXTURE | 2 | no templates | 0 | 0/2, 0.0 % [0.0 %, 65.8 %] | - | low n |")
        // POL-CARD-ROW-LIKE has no kept share: its masked rate is a card-like figure.
        assertContains(report, "| POL-CARD-ROW-LIKE | 6 | 6 | 6/6, 100.0 % [61.0 %, 100.0 %] | 6 / 0 / 0 | - | "
                       + "low n |")
        assertContains(report, "| POL-EXAMPLE-PHONE | 6 | 0 | 0/6, 0.0 % [0.0 %, 39.0 %] | 0 / 0 / 6 | "
                       + "6/6, 100.0 % [61.0 %, 100.0 %] | low n |")
        assertContains(report, "| Category | Items | Altered | Altered rate | "
                       + "Policy spans (masked / partly / exposed) | Kept share | Low n |")
        assertContains(report, "The kept share is given for POL-EXAMPLE-* rows only: their policy spans left exposed "
                       + "over all their policy spans. POL-CARD-ROW-LIKE shows \"-\" there; its masked rate is given "
                       + "with the card-like figures.")
        XCTAssertFalse(report.contains("masked by design"))
    }

    func testOnlyPolicyExampleRowsAreLabelledMaskedByDesignOnThePromptAndScreenToPromptPaths() throws {
        let corpus = try F.corpus()
        let redactor = F.targeted(corpus, F.reportEdits)
        for path in [HarnessPath.promptRedact, .transcriptExcerpt, .screenToPrompt] {
            let items = Harness.score(corpus, path: path, redactor: redactor)
            let report = Report.markdown(path: path, items: items, corpusHash: corpus.hash, cardLike: nil)
            assertContains(report, "- Path: `\(path.name)`, scoring `\(path.functionName)`.")
            // The column headers carry no label; the label is the example rows' own.
            assertContains(report, "| Category | Label | Items | Altered | Altered rate | "
                           + "Policy spans (masked / partly / exposed) | Kept share | Low n |")
            assertContains(report, "On this path the POL-EXAMPLE-* rows are labelled \"masked by design\": their "
                           + "altered rate, their policy-span outcomes and their kept share count as neither recall "
                           + "nor error. POL-CARD-ROW-LIKE rows carry no such label.")
            assertContains(report, "| POL-EXAMPLE-PHONE | masked by design | 6 | 0 | 0/6, 0.0 % [0.0 %, 39.0 %] | "
                           + "0 / 0 / 6 | 6/6, 100.0 % [61.0 %, 100.0 %] | low n |")
            assertContains(report, "| POL-CARD-ROW-LIKE |  | 6 | 6 | 6/6, 100.0 % [61.0 %, 100.0 %] | 6 / 0 / 0 | - "
                           + "| low n |")
            // The label appears in the example row and the note only.
            let labelled = report.split(separator: "\n").filter { $0.contains("masked by design") }
            XCTAssertEqual(labelled.count, 2, path.name)
            XCTAssertTrue(labelled[0].hasPrefix("On this path"), path.name)
            XCTAssertTrue(labelled[1].hasPrefix("| POL-EXAMPLE-PHONE |"), path.name)
        }
    }

    func testCardRowLikeHasNoKeptShareAndNoLabelOnTheTextAndPromptPaths() throws {
        let corpus = try F.corpus()
        let edits = F.all("POL-CARD-ROW-LIKE/table", [.keepFirstFour(span: 0)])
        let redactor = F.targeted(corpus, edits)
        // Every card row is cut after its first 4 scalars, so its span is partly exposed and its item altered.
        let expected: [(path: HarnessPath, row: String)] = [
            (.text, "| POL-CARD-ROW-LIKE | 6 | 6 | 6/6, 100.0 % [61.0 %, 100.0 %] | 0 / 6 / 0 | - | low n |"),
            (.promptRedact, "| POL-CARD-ROW-LIKE |  | 6 | 6 | 6/6, 100.0 % [61.0 %, 100.0 %] | 0 / 6 / 0 | - | "
                + "low n |"),
            (.transcriptExcerpt, "| POL-CARD-ROW-LIKE |  | 6 | 6 | 6/6, 100.0 % [61.0 %, 100.0 %] | 0 / 6 / 0 | - "
                + "| low n |"),
            (.screenToPrompt, "| POL-CARD-ROW-LIKE |  | 6 | 6 | 6/6, 100.0 % [61.0 %, 100.0 %] | 0 / 6 / 0 | - | "
                + "low n |")
        ]
        for testCase in expected {
            let items = Harness.score(corpus, path: testCase.path, redactor: redactor)
            let report = Report.markdown(path: testCase.path, items: items, corpusHash: corpus.hash, cardLike: nil)
            assertContains(report, testCase.row)
            // The example row keeps its kept share on every path.
            let phone = try fields(report, "| POL-EXAMPLE-PHONE |")
            XCTAssertEqual(phone[phone.count - 2], "6/6, 100.0 % [61.0 %, 100.0 %]", testCase.path.name)
        }
    }

    func testTheCardLikeSectionCarriesItsLabelAndFigures() throws {
        let corpus = try F.corpus()
        let rows = corpus.items.map { (category: $0.corpusItem.category, text: $0.corpusItem.text) }
        let share = CardLike.corpusShare(rows)
        XCTAssertGreaterThan(share.rows, 0)
        let report = try textReport(cardLike: (share, CardLike.exactShareCount()))
        let percent = Report.percent(Double(share.cardLike) / Double(share.rows))
        let corpusShare = "\(share.cardLike)/\(share.rows), " + percent
        assertContains(report, "- Card-like share of the card rows of the POL-CARD-ROW-LIKE and ORD-CARD-ROW items, "
                       + "counted per line: \(corpusShare) (set by the templates written; not comparable with 3 %).")
        assertContains(report, "- Exact card-like share of rows of four random groups from 0000 to 9999: "
                       + "3387/100000, 3.4 % (the figure compared with docs/CAPTURE.md's about 3 %).")
        assertContains(report, "- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans): "
                       + "6/6, 100.0 % [61.0 %, 100.0 %].")
        XCTAssertFalse(try textReport().contains("## Card-like rows"), "no section without the figures")
    }

    func testACellWithNoCountPrintsNEqualsZero() {
        let emptySecret = SecretCell(
            kind: .covered,
            spans: OutcomeCounts(),
            units: 0,
            unitsAllMasked: 0,
            severity: nil,
            collateralLost: 0,
            collateralTotal: 0,
            collateralMedianShare: nil
        )
        let emptyOrdinary = OrdinaryCell(items: 0, alteredItems: 0, units: 0, unitsWithAltered: 0)
        let emptyPolicy = PolicyCell(
            items: 0,
            alteredItems: 0,
            units: 0,
            unitsWithAltered: 0,
            policySpans: OutcomeCounts(),
            byTag: [:]
        )
        let cells: [CellKey: Cell] = [
            CellKey(category: "PII-UAN", row: nil): .secret(emptySecret),
            CellKey(category: "ORD-DECIMAL", row: nil): .ordinary(emptyOrdinary),
            CellKey(category: "POL-EXAMPLE-EMAIL", row: nil): .policy(emptyPolicy),
            CellKey(category: "POL-CARD-ROW-LIKE", row: nil): .policy(emptyPolicy)
        ]
        let report = Report.markdown(path: .text, cells: cells, itemCounts: ItemKindCounts([]),
                                     corpusHash: String(repeating: "0", count: 64), cardLike: ((0, 0), 0))
        assertContains(report, "| PII-UAN | - | 0 | 0 | 0 | 0 | 0 | n = 0 | n = 0 | n = 0 | n = 0 | - | - | - | - | - "
                       + "| low n |")
        assertContains(report, "| ORD-DECIMAL | 0 | 0 | 0 | n = 0 | n = 0 | low n |")
        assertContains(report, "| POL-EXAMPLE-EMAIL | 0 | 0 | n = 0 | 0 / 0 / 0 | n = 0 | low n |")
        assertContains(report, "| POL-CARD-ROW-LIKE | 0 | 0 | n = 0 | 0 / 0 / 0 | - | low n |")
        XCTAssertTrue(report.contains("counted per line: n = 0 ("))
        XCTAssertTrue(report.contains("0/100000, 0.0 %"))
        assertContains(report, "- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans): n = 0.")
        // Sections without cells say so.
        XCTAssertTrue(report.contains("## Known-gap categories\n\nNone.\n"))
    }

    func testCellsWithEnoughSpansItemsAndTemplatesAreNotLowN() throws {
        func secret(spans: OutcomeCounts, units: Int, unitsAllMasked: Int, severity: SeveritySummary?) -> Cell {
            .secret(SecretCell(
                kind: .covered,
                spans: spans,
                units: units,
                unitsAllMasked: unitsAllMasked,
                severity: severity,
                collateralLost: 3,
                collateralTotal: 300,
                collateralMedianShare: 0.01
            ))
        }
        func policy(items: Int, spans: OutcomeCounts, units: Int) -> Cell {
            .policy(PolicyCell(
                items: items,
                alteredItems: 0,
                units: units,
                unitsWithAltered: 0,
                policySpans: spans,
                byTag: [:]
            ))
        }
        let severity = SeveritySummary([Severity(longestRun: 4, coveredByRunsOf4: 4, length: 20)])
        let mixed = OutcomeCounts(masked: 28, partlyExposed: 1, exposed: 1)
        // Low n is fewer than 30 spans or 5 templates for a secret or policy cell, and fewer than 30 items for an
        // ordinary one: each cell below is either at both limits or one short of one.
        let cells: [CellKey: Cell] = [
            CellKey(category: "PII-IBAN", row: nil): secret(spans: mixed, units: 5, unitsAllMasked: 4,
                                                            severity: severity),
            CellKey(category: "PII-UAN", row: nil): secret(spans: OutcomeCounts(masked: 29), units: 5,
                                                           unitsAllMasked: 5, severity: nil),
            CellKey(category: "PII-AADHAAR", row: nil): secret(spans: OutcomeCounts(masked: 30), units: 4,
                                                               unitsAllMasked: 4, severity: nil),
            CellKey(category: "ORD-DECIMAL", row: nil): .ordinary(OrdinaryCell(items: 30, alteredItems: 3, units: 5,
                                                                               unitsWithAltered: 2)),
            CellKey(category: "ORD-CONSTANT", row: nil): .ordinary(OrdinaryCell(items: 30, alteredItems: 0, units: 1,
                                                                                unitsWithAltered: 0)),
            CellKey(category: "ORD-TIMESTAMP", row: nil): .ordinary(OrdinaryCell(items: 29, alteredItems: 0, units: 9,
                                                                                 unitsWithAltered: 0)),
            CellKey(category: "SRC-FIXTURE", row: nil): .ordinary(OrdinaryCell(items: 30, alteredItems: 0, units: nil,
                                                                               unitsWithAltered: nil)),
            CellKey(category: "POL-EXAMPLE-EMAIL", row: nil): policy(items: 30,
                                                                     spans: OutcomeCounts(masked: 3, exposed: 27),
                                                                     units: 5),
            CellKey(category: "POL-EXAMPLE-PHONE", row: nil): policy(items: 30, spans: OutcomeCounts(exposed: 30),
                                                                     units: 4),
            CellKey(category: "POL-CARD-ROW-LIKE", row: nil): policy(items: 29, spans: OutcomeCounts(masked: 29),
                                                                     units: 5)
        ]
        let hash = String(repeating: "0", count: 64)
        let text = Report.markdown(path: .text, cells: cells, itemCounts: ItemKindCounts([]), corpusHash: hash,
                                   cardLike: nil)
        assertContains(text, "| PII-IBAN | - | 30 | 5 | 28 | 1 | 1 | 28/30, 93.3 % [78.7 %, 98.2 %] | "
                       + "4/5, 80.0 % [37.6 %, 96.4 %] | 1/30, 3.3 % [0.6 %, 16.7 %] | 1/30, 3.3 % [0.6 %, 16.7 %] | "
                       + "4.0, 4.0 | 20.0 %, 20.0 % | 20.0 %, 20.0 % | 3/300, 1.0 % | 1.0 % |  |")
        assertContains(text, "| ORD-DECIMAL | 30 | 5 | 3 | 3/30, 10.0 % [3.5 %, 25.6 %] | "
                       + "2/5, 40.0 % [11.8 %, 76.9 %] |  |")
        assertContains(text, "| SRC-FIXTURE | 30 | no templates | 0 | 0/30, 0.0 % [0.0 %, 11.4 %] | - |  |")
        assertContains(text, "| POL-EXAMPLE-EMAIL | 30 | 0 | 0/30, 0.0 % [0.0 %, 11.4 %] | 3 / 0 / 27 | "
                       + "27/30, 90.0 % [74.4 %, 96.5 %] |  |")
        let expected: [(start: String, lowN: String)] = [
            ("| PII-IBAN |", ""),
            ("| PII-UAN |", "low n"),
            ("| PII-AADHAAR |", "low n"),
            ("| ORD-DECIMAL |", ""),
            ("| ORD-CONSTANT |", ""),
            ("| ORD-TIMESTAMP |", "low n"),
            ("| SRC-FIXTURE |", ""),
            ("| POL-EXAMPLE-EMAIL |", ""),
            ("| POL-EXAMPLE-PHONE |", "low n"),
            ("| POL-CARD-ROW-LIKE |", "low n")
        ]
        // The low-n field is the last one on every path, the prompt path's label column included.
        let prompt = Report.markdown(path: .promptRedact, cells: cells, itemCounts: ItemKindCounts([]),
                                     corpusHash: hash, cardLike: nil)
        for report in [text, prompt] {
            for testCase in expected {
                let row = try fields(report, testCase.start)
                XCTAssertEqual(row.last, testCase.lowN, testCase.start)
            }
        }
        XCTAssertEqual(try fields(prompt, "| POL-EXAMPLE-EMAIL |").count, 8)
        XCTAssertEqual(try fields(text, "| POL-EXAMPLE-EMAIL |").count, 7)
    }

    func testTheReportIsDeterministicAndSortedByCategoryScalarsThenRow() throws {
        let corpus = try F.corpus()
        let items = Harness.score(corpus, path: .text, redactor: F.targeted(corpus, F.reportEdits))
        let cells = Tally.make(items)
        let first = Report.markdown(path: .text, cells: cells, itemCounts: ItemKindCounts(items),
                                    corpusHash: corpus.hash, cardLike: nil)
        // The same cells inserted in the opposite order.
        var reversed: [CellKey: Cell] = [:]
        for key in Report.sorted(Array(cells.keys)).reversed() {
            reversed[key] = cells[key]
        }
        let second = Report.markdown(path: .text, cells: reversed, itemCounts: ItemKindCounts(items),
                                     corpusHash: corpus.hash, cardLike: nil)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first, try textReport())
        let order = [
            "| ASSIGN-ENV-STRONG |", "| CRED-EMAIL-PASSWORD |", "| PII-EMAIL |", "| TOK-GITHUB-CLASSIC | bare |",
            "| TOK-GITHUB-CLASSIC | assigned |", "| GAP-ID-SSN |", "| ORD-ID |", "| SRC-FIXTURE |",
            "| POL-CARD-ROW-LIKE |", "| POL-EXAMPLE-PHONE |"
        ]
        let positions = try order.map { try XCTUnwrap(first.range(of: $0)?.lowerBound, $0) }
        XCTAssertEqual(positions, positions.sorted())
        let keys = Report.sorted([
            CellKey(category: "TOK-GITLAB", row: .assigned),
            CellKey(category: "TOK-GITLAB", row: nil),
            CellKey(category: "TOK-GITHUB-FINE", row: .assigned),
            CellKey(category: "TOK-GITLAB", row: .bare)
        ])
        XCTAssertEqual(keys.map(\.description),
                       ["TOK-GITHUB-FINE|assigned", "TOK-GITLAB|", "TOK-GITLAB|bare", "TOK-GITLAB|assigned"])
    }

    func testOtherCellsAreNotReportedHere() {
        let span = ScoredSpan(category: "OTHER", kind: .secret, tagged: false, outcome: .exposed, severity: nil)
        let item = ScoredItem(itemID: "OTHER/x#1", templateID: "OTHER/x", templateCategory: "OTHER", templateRow: nil,
                              unitKey: [1], altered: false, collateral: (0, 4), spans: [span])
        let report = Report.markdown(path: .text, items: [item], corpusHash: String(repeating: "a", count: 64),
                                     cardLike: nil)
        XCTAssertFalse(report.contains("| OTHER |"))
        XCTAssertTrue(report.contains("other 1; 1 in all."))
    }
}
