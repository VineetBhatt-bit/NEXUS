// Copyright (c) 2026 Vineet Bhatt
// Default-suite tests of held-out mode (harness step 7, spec §5). Every test here is mocked or synthetic: git, today's
// date, the printer and the scorer are test doubles (the fake redactors are not the app's), and every file is in a
// temporary folder. No test reads or writes benchmarks/results/heldout-runs.md; each checks at its end that the file
// is unchanged (absent today), by existence and bytes. One exception to the doubles: the git runner's test runs real
// git, but only on temporary repositories it creates, never in the project's repository.
//
// The synthetic held-out file is written below. The real generator draws every secret-looking value at run time, and
// provider prefixes are assembled by concatenation. These templates are test data, not a held-out split.

import Foundation
import XCTest

final class HeldOutTests: XCTestCase {
    private typealias T = TemplateTestSupport

    // MARK: - Fixtures

    /// A synthetic held-out file. Its TOK-GITHUB-CLASSIC bare row has two templates and its assigned row one;
    /// GAP-ID-PAN has 2 templates and GAP-ID-SSN 10; one ORD-ID template is kept and one has a development
    /// template's skeleton; one OTHER shape starts with OTHER-AWS-SECRET-KEY and one with no listed ID.
    private enum Synthetic {
        static let seed: UInt64 = 7
        static let githubPrefix = "gh" + "p_"
        static let ssnWords = [
            "alpha", "bravo", "charlie", "delta", "echo", "foxtrot", "golf", "hotel", "india", "juliet"
        ]
        static let awsShape = "OTHER-AWS-SECRET-KEY: a 40-character secret access key in prose, outside any assignment"
        static let pinShape = "A six-digit vault pin in a chat line"

        static var lines: [String] {
            var lines = [
                T.line("TOK-GITHUB-CLASSIC", "token \(githubPrefix)⟦{ALNUM:36}⟧ leaked",
                       id: "TOK-GITHUB-CLASSIC/h-bare-a", row: "bare"),
                T.line("TOK-GITHUB-CLASSIC", "the old key \(githubPrefix)⟦{ALNUM:36}⟧ is revoked",
                       id: "TOK-GITHUB-CLASSIC/h-bare-b", row: "bare"),
                T.line("TOK-GITHUB-CLASSIC", "GH_DEPLOY_AUTH=\(githubPrefix)⟦{ALNUM:36}⟧",
                       id: "TOK-GITHUB-CLASSIC/h-assigned", row: "assigned"),
                T.line("GAP-ID-PAN", "pan on file: ⟦{PAN}⟧", id: "GAP-ID-PAN/h-file"),
                T.line("GAP-ID-PAN", "tax id ⟦{PAN}⟧ on the form", id: "GAP-ID-PAN/h-form")
            ]
            for word in ssnWords {
                lines.append(T.line("GAP-ID-SSN", "ssn \(word): ⟦{SSN}⟧", id: "GAP-ID-SSN/h-\(word)",
                                    extra: ", \"instances\": 1"))
            }
            lines += [
                T.line("ORD-ID", "order = Order.objects.get(pk={NUM:1-9999999})", id: "ORD-ID/h-get-pk"),
                T.line("ORD-ID", "unrelated  development {DIGITS:7}", id: "ORD-ID/h-overlap"),
                T.line("OTHER", "Found in the old deploy notes: ⟦{B64:40}⟧ (revoked on Monday).", id: "OTHER/h-aws",
                       source: nil, extra: shape(awsShape)),
                T.line("OTHER", "the vault pin is ⟦{DIGITS:6}⟧ until Friday", id: "OTHER/h-pin", source: nil,
                       extra: shape(pinShape))
            ]
            return lines
        }

        /// The development file: one template, whose skeleton ORD-ID/h-overlap shares.
        static let developmentLines = [
            T.line("ORD-ID", "unrelated development {DIGITS:5}", id: "ORD-ID/unrelated")
        ]

        /// A development split for the public documents: a covered row with one template, a known gap with 3, as the
        /// development split has for every gap, and the development file's ordinary template.
        static let publicDevelopmentLines = [
            T.line("TOK-GITHUB-CLASSIC", "DEV_RELAY_AUTH=\(githubPrefix)⟦{ALNUM:36}⟧",
                   id: "TOK-GITHUB-CLASSIC/dev-assigned", row: "assigned"),
            T.line("GAP-ID-SSN", "dev ssn one: ⟦{SSN}⟧", id: "GAP-ID-SSN/dev-one", extra: ", \"instances\": 1"),
            T.line("GAP-ID-SSN", "dev ssn two: ⟦{SSN}⟧", id: "GAP-ID-SSN/dev-two", extra: ", \"instances\": 1"),
            T.line("GAP-ID-SSN", "dev ssn three: ⟦{SSN}⟧", id: "GAP-ID-SSN/dev-three", extra: ", \"instances\": 1")
        ] + developmentLines

        /// The templates the fake redactor leaves exposed; it masks every span of every other item.
        static let exposed: Set<String> = ["TOK-GITHUB-CLASSIC/h-bare-b", "OTHER/h-pin"]

        static func shape(_ text: String) -> String {
            ", \"shape\": " + T.json(text)
        }
    }

    private static let commit = "0123456789abcdef0123456789abcdef01234567"
    private static let generatorCommit = "89abcdef0123456789abcdef0123456789abcdef"
    private static let otherHash = String(repeating: "5a", count: 32)
    private static let today = "2026-12-17"
    private static let allPathNames = "text, promptRedact, transcriptExcerpt, screenToPrompt"

    /// A synthetic setup in a temporary folder: a stand-in repository root holding the run log, the development
    /// templates beside it, and the held-out templates outside the root.
    private struct Setup {
        let root: URL
        let runLog: URL
        let development: URL
        let templatesPath: String
        let file: TemplateFile
        let generated: CorpusResult
    }

    /// Collects what a run prints.
    private final class Printer {
        var outputs: [String] = []
    }

    // MARK: - The real run log stays untouched

    private static var realRunLog: URL {
        TemplateTestSupport.repositoryRoot.appendingPathComponent(HeldOutLog.relativePath)
    }

    private var temporary: URL!
    private var realLogExisted = false
    private var realLogBytes: Data?

    override func setUpWithError() throws {
        try super.setUpWithError()
        realLogExisted = FileManager.default.fileExists(atPath: Self.realRunLog.path)
        realLogBytes = try? Data(contentsOf: Self.realRunLog)
        let name = "HeldOutTests-" + UUID().uuidString
        temporary = FileManager.default.temporaryDirectory.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        let exists = FileManager.default.fileExists(atPath: Self.realRunLog.path)
        XCTAssertEqual(exists, realLogExisted, "the real run log's existence changed")
        XCTAssertEqual(try? Data(contentsOf: Self.realRunLog), realLogBytes, "the real run log's bytes changed")
        if let temporary {
            try? FileManager.default.removeItem(at: temporary)
        }
        try super.tearDownWithError()
    }

    // MARK: - The run log (synthetic files)

    /// The run log's text, written here independently of HeldOutLog so that the test pins the format.
    private static func logLines(hash: String, seed: String = "7", skipped: String = "1", rows: [String]) -> [String] {
        [
            "# Held-out runs of the redaction benchmark",
            "",
            "## Corpus",
            "",
            "| Field | Value |",
            "|---|---|",
            "| Held-out corpus hash | \(hash) |",
            "| Seed | \(seed) |",
            "| Generator commit | \(generatorCommit) |",
            "| Templates skipped as overlapping the development split | \(skipped) |",
            "| Writer fixes before the hash | 0 |",
            "| Recorded | 2026-12-16 |",
            "",
            "## Runs",
            "",
            "| Run | Date | Commit | Working tree | Corpus hash | Label | Paths |",
            "|---|---|---|---|---|---|---|"
        ] + rows
    }

    private static func text(_ lines: [String]) -> String {
        lines.joined(separator: "\n") + "\n"
    }

    /// Run k's row, dated 2026-12-16 + k.
    private static func row(_ number: Int, _ label: String, paths: String = allPathNames, hash: String) -> String {
        precondition((1...9).contains(number), "the test rows are dated within December")
        let date = "2026-12-" + String(16 + number)
        return "| \(number) | \(date) | \(commit) | clean | \(hash) | \(label) | \(paths) |"
    }

    private static var twoRowLines: [String] {
        let rows = [row(1, "held-out", hash: otherHash), row(2, "re-used, run 2", paths: "text", hash: otherHash)]
        return logLines(hash: otherHash, rows: rows)
    }

    func testAValidRunLogParses() throws {
        let empty = try HeldOutLog.parse(Data(Self.text(Self.logLines(hash: Self.otherHash, rows: [])).utf8))
        let expectedCorpus = HeldOutLog.Corpus(
            hash: Self.otherHash,
            seed: 7,
            generatorCommit: Self.generatorCommit,
            skippedForOverlap: 1,
            writerFixes: 0,
            recorded: "2026-12-16"
        )
        XCTAssertEqual(empty.corpus, expectedCorpus)
        XCTAssertEqual(empty.runs, [])
        let log = try HeldOutLog.parse(Data(Self.text(Self.twoRowLines).utf8))
        XCTAssertEqual(log.corpus, expectedCorpus)
        let first = HeldOutLog.Run(number: 1, date: "2026-12-17", commit: Self.commit, corpusHash: Self.otherHash,
                                   paths: HarnessPath.allCases)
        let second = HeldOutLog.Run(number: 2, date: "2026-12-18", commit: Self.commit, corpusHash: Self.otherHash,
                                    paths: [.text])
        XCTAssertEqual(log.runs, [first, second])
        XCTAssertEqual(log.runs.map(\.label), ["held-out", "re-used, run 2"])
        // The largest UInt64 seed and a leap day parse.
        var edge = Self.logLines(hash: Self.otherHash, seed: "18446744073709551615", rows: [])
        edge[11] = "| Recorded | 2024-02-29 |"
        XCTAssertEqual(try HeldOutLog.parse(Data(Self.text(edge).utf8)).corpus.seed, UInt64.max)
    }

    func testEachMalformedFieldIsRefusedByItsLineNumberOnly() throws {
        let base = Self.twoRowLines
        let hash = Self.otherHash
        let rowEnd = " | \(Self.commit) | clean | \(hash) |"
        let zeros = String(repeating: "0", count: 64)
        // (line number, replacement text) for one line of the valid two-row log.
        let cases: [(Int, String)] = [
            (7, "| Held-out corpus hash | \(hash.uppercased()) |"),
            (7, "| Held-out corpus hash | \(hash.dropLast()) |"),
            (7, "| Seed | 7 |"),
            (8, "| Seed | 18446744073709551616 |"),
            (8, "| Seed | 007 |"),
            (8, "| Seed | +7 |"),
            (8, "| Seed | -1 |"),
            (9, "| Generator commit | \(Self.generatorCommit.dropLast()) |"),
            (9, "| Generator commit | \(Self.generatorCommit.uppercased()) |"),
            (10, "| Templates skipped as overlapping the development split | -1 |"),
            (10, "| Templates skipped as overlapping the development split | 01 |"),
            (11, "| Writer fixes before the hash |  |"),
            (11, "| Writer fixes before the hash | 1.0 |"),
            (12, "| Recorded | 2026-13-01 |"),
            (12, "| Recorded | 2025-02-29 |"),
            (12, "| Recorded | 2026-12-1 |"),
            (18, "| 2 | 2026-12-17" + rowEnd + " held-out | \(Self.allPathNames) |"),
            (19, "| 3 | 2026-12-18" + rowEnd + " re-used, run 3 | text |"),
            (18, "| 1 | 2026-12-17" + rowEnd + " re-used, run 1 | \(Self.allPathNames) |"),
            (19, "| 2 | 2026-12-18" + rowEnd + " held-out | text |"),
            (19, "| 2 | 2026-12-18" + rowEnd + " re-used run 2 | text |"),
            (19, "| 2 | 2026-12-18" + rowEnd + " Re-used, run 2 | text |"),
            (18, "| 1 | 2026-12-32" + rowEnd + " held-out | text |"),
            (18, "| 1 | 2026-12-17 | \(Self.commit.uppercased()) | clean | \(hash) | held-out | text |"),
            (18, "| 1 | 2026-12-17 | \(Self.commit) | dirty | \(hash) | held-out | text |"),
            (18, "| 1 | 2026-12-17 | \(Self.commit) | clean | \(zeros) | held-out | text |"),
            (18, "| 1 | 2026-12-17" + rowEnd + " held-out | ocr |"),
            (18, "| 1 | 2026-12-17" + rowEnd + " held-out | screenToPrompt, text |"),
            (18, "| 1 | 2026-12-17" + rowEnd + " held-out | text, text |"),
            (18, "| 1 | 2026-12-17" + rowEnd + " held-out | text,promptRedact |"),
            (18, "| 1 | 2026-12-17" + rowEnd + " held-out |  |"),
            (18, "|  1 | 2026-12-17" + rowEnd + " held-out | text |"),
            (14, "## Runs "),
            (1, "# Held-out runs of the redaction benchmark\r")
        ]
        for (line, replacement) in cases {
            var lines = base
            lines[line - 1] = replacement
            assertParseError(Self.text(lines), line: line)
        }
        // Text after the table, a blank line after it, or no final LF.
        assertParseError(Self.text(base + ["Notes."]), line: 20)
        assertParseError(Self.text(base + [""]), line: 20)
        assertParseError(base.joined(separator: "\n"), line: 19)
        // A missing corpus section, and an empty file.
        assertParseError(Self.text(Array(base[0...1]) + Array(base[12...])), line: 3)
        assertParseError("", line: 1)
    }

    func testTheNextEntryIsNumberedAfterTheLastRowAndLabelled() throws {
        let emptyText = Self.text(Self.logLines(hash: Self.otherHash, rows: []))
        let empty = try HeldOutLog.parse(Data(emptyText.utf8))
        let first = HeldOutLog.nextRun(after: empty, date: "2026-12-17", commit: Self.commit, paths: [.text])
        XCTAssertEqual(first.number, 1)
        XCTAssertEqual(first.label, "held-out")
        XCTAssertEqual(first.corpusHash, Self.otherHash)
        let oneRow = Self.row(1, "held-out", hash: Self.otherHash)
        let oneText = Self.text(Self.logLines(hash: Self.otherHash, rows: [oneRow]))
        let one = try HeldOutLog.parse(Data(oneText.utf8))
        let second = HeldOutLog.nextRun(after: one, date: "2026-12-18", commit: Self.commit, paths: [.text])
        XCTAssertEqual(second.number, 2)
        XCTAssertEqual(second.label, "re-used, run 2")
        XCTAssertEqual(HeldOutLog.label(run: 7), "re-used, run 7")
        XCTAssertEqual(HeldOutLog.row(second), Self.row(2, "re-used, run 2", paths: "text", hash: Self.otherHash))
    }

    func testTheAppendKeepsTheEarlierBytesAddsExactlyOneRowAndReadsItBack() throws {
        let url = temporary.appendingPathComponent("heldout-runs.md")
        let firstRow = Self.row(1, "held-out", hash: Self.otherHash)
        let before = Data(Self.text(Self.logLines(hash: Self.otherHash, rows: [firstRow])).utf8)
        try before.write(to: url)
        let log = try HeldOutLog.parse(before)
        let entry = HeldOutLog.nextRun(after: log, date: "2026-12-18", commit: Self.commit,
                                       paths: [.text, .screenToPrompt])
        let back = try HeldOutLog.append(entry, to: url, readBytes: before, readLog: log)
        let after = try Data(contentsOf: url)
        XCTAssertTrue(after.starts(with: before))
        let added = Self.row(2, "re-used, run 2", paths: "text, screenToPrompt", hash: Self.otherHash) + "\n"
        XCTAssertEqual(Data(after.dropFirst(before.count)), Data(added.utf8))
        XCTAssertEqual(back.runs.count, 2)
        XCTAssertEqual(back.runs.last, entry)
        XCTAssertEqual(try HeldOutLog.parse(after), back)
        // A file changed since it was read is not written.
        let changed = after + Data("x".utf8)
        try changed.write(to: url)
        XCTAssertThrowsError(try HeldOutLog.append(entry, to: url, readBytes: after, readLog: back)) { error in
            XCTAssertEqual(error as? HeldOutLog.AppendError, .changedSinceRead)
        }
        XCTAssertEqual(try Data(contentsOf: url), changed)
    }

    // MARK: - Claim status, OTHER and the opt-in switch

    func testTheClaimWordingIsTheProtocols() {
        XCTAssertEqual(
            HeldOutClaims.covered(templates: 5, allMasked: 4),
            "fails its documented claim: at least one of 5 templates missed; list it in docs/CAPTURE.md as a gap in "
                + "the same change as these results"
        )
        XCTAssertEqual(HeldOutClaims.covered(templates: 5, allMasked: 5), "no template missed in 5 templates")
        XCTAssertEqual(HeldOutClaims.covered(templates: 0, allMasked: 0), "n = 0")
        XCTAssertEqual(HeldOutClaims.knownGap(templates: 9, allMasked: 9), "no miss observed in 9 templates")
        XCTAssertEqual(
            HeldOutClaims.knownGap(templates: 10, allMasked: 10),
            "every one of 10 templates masked; closed only if this split was written after the fix (PROTOCOL.md, "
                + "\"Gap and claim status\")"
        )
        let open = HeldOutClaims.knownGap(templates: 12, allMasked: 10)
        XCTAssertEqual(open, "still open: 2 of 12 templates not all masked")
        let oneOpen = HeldOutClaims.knownGap(templates: 3, allMasked: 2)
        XCTAssertEqual(oneOpen, "still open: 1 of 3 templates not all masked")
        XCTAssertEqual(HeldOutClaims.knownGap(templates: 0, allMasked: 0), "n = 0")
        for n in 1..<HeldOutClaims.gapTemplatesNeeded {
            for allMasked in 0...n {
                XCTAssertFalse(HeldOutClaims.knownGap(templates: n, allMasked: allMasked).contains("closed"))
            }
        }
        let zSquared = 1.96 * 1.96
        for n in [1, 3, 9, 10, 30] {
            let upper = HeldOutClaims.missRateUpperLimit(templates: n, allMasked: n) ?? -1
            XCTAssertEqual(upper, zSquared / (Double(n) + zSquared), accuracy: 1e-12)
        }
        XCTAssertNil(HeldOutClaims.missRateUpperLimit(templates: 0, allMasked: 0))
        XCTAssertTrue(HeldOutClaims.reusedLine(run: 3).hasPrefix("Re-used runs do not count as held-out evidence"))
        // A re-used run's every claim status carries its label; run 1's does not.
        let status = "no template missed in 5 templates"
        XCTAssertEqual(HeldOutClaims.status(status, run: 1), status)
        XCTAssertEqual(HeldOutClaims.status(status, run: 2), "re-used run 2, not held-out evidence: " + status)
        XCTAssertEqual(HeldOutClaims.status("n = 0", run: 11), "re-used run 11, not held-out evidence: n = 0")
    }

    /// The covered claim is decided by counts; this shows that equals the protocol's "upper 95 % bound below 1" up to
    /// rounding: at k = n the bound rounds to just under 1 for some n, and at k < n it is far below 1.
    func testDecidingACoveredClaimByCountsAgreesWithTheUpperBound() throws {
        for n in 1...200 {
            let all = try XCTUnwrap(Stats.wilson(successes: n, trials: n))
            XCTAssertGreaterThan(all.high, 1 - 1e-12, "n = \(n)")
            let missed = try XCTUnwrap(Stats.wilson(successes: n - 1, trials: n))
            XCTAssertLessThan(missed.high, 1 - 1e-6, "n = \(n)")
        }
    }

    func testOtherIsGroupedByTheListedIDItsShapeStartsWith() {
        XCTAssertEqual(HeldOutOther.groups, Categories.otherShapes + ["OTHER (no listed ID)"])
        XCTAssertEqual(HeldOutOther.group(ofShape: Synthetic.awsShape), "OTHER-AWS-SECRET-KEY")
        XCTAssertEqual(HeldOutOther.group(ofShape: "OTHER-AWS-SECRET-KEY, a key in prose"), "OTHER-AWS-SECRET-KEY")
        XCTAssertEqual(HeldOutOther.group(ofShape: "OTHER-CARD-CVV next to a card"), "OTHER-CARD-CVV")
        XCTAssertEqual(HeldOutOther.group(ofShape: "OTHER-AWS-SECRET-KEYS in prose"), HeldOutOther.noListedID)
        XCTAssertEqual(HeldOutOther.group(ofShape: "other-card-cvv in lower case"), HeldOutOther.noListedID)
        XCTAssertEqual(HeldOutOther.group(ofShape: Synthetic.pinShape), HeldOutOther.noListedID)
        XCTAssertEqual(HeldOutOther.group(ofShape: nil), HeldOutOther.noListedID)
        XCTAssertEqual(HeldOutOther.noListedID, "OTHER (no listed ID)")
    }

    func testTheOptInRunSkipsWithoutItsVariable() throws {
        let variable = HeldOutRunTests.modeVariable
        XCTAssertEqual(variable, "NEXUS_BENCH_HELDOUT")
        let off: [[String: String]] = [
            [:], [variable: ""], [variable: "0"], [variable: "true"], [variable: " 1"], [variable: "1 "],
            [variable: "01"], [HeldOutRunTests.templatesVariable: "1"]
        ]
        for environment in off {
            XCTAssertFalse(HeldOutRunTests.isEnabled(environment))
            XCTAssertThrowsError(try HeldOutRunTests.requireEnabled(environment)) { error in
                XCTAssertTrue(error is XCTSkip)
            }
        }
        XCTAssertTrue(HeldOutRunTests.isEnabled([variable: "1"]))
        XCTAssertNoThrow(try HeldOutRunTests.requireEnabled([variable: "1"]))
    }

    // MARK: - The strict privacy check (synthetic split)

    func testThePrivacyCheckFindsEachForbiddenKind() throws {
        let setup = try makeSetup()
        let items = setup.generated.items
        let templates = setup.file.templates
        let aws = try XCTUnwrap(items.first { $0.id.hasPrefix("OTHER/h-aws#") })
        let scalars = Array(aws.text.unicodeScalars)
        let span = try XCTUnwrap(aws.spans.first)
        func text(_ range: Range<Int>) -> String {
            String(String.UnicodeScalarView(scalars[range]))
        }
        let output = "a fake output of 8 or more scalars"
        let documents = [
            "first line\n" + aws.text,
            "a\nb\n" + text(span.start..<span.end),
            "x " + text((span.start + 3)..<(span.start + 11)),
            "y\n" + output,
            "the ID OTHER/h-aws here",
            "z\n\n" + Synthetic.awsShape,
            "Found in the old deploy notes: ",
            "nothing held-out\n| OTHER-AWS-SECRET-KEY | 1 | 6 |"
        ]
        let result = HeldOutPrivacy.check(documents: documents, items: items, templates: templates,
                                          outputs: [[output]])
        // Exactly these, in document, line and kind order: the item text in document 0 holds its span, so a span
        // text, span runs and both literal pieces of its context are found there too, on the same line; nothing is
        // reported anywhere else, and document 7 (fixed words, an OTHER-* ID and numbers) has no finding.
        let expected: [HeldOutPrivacy.Finding] = [
            .init(document: 0, line: 1, kind: .itemText),
            .init(document: 0, line: 1, kind: .spanText),
            .init(document: 0, line: 1, kind: .spanRun),
            .init(document: 0, line: 1, kind: .literalPiece),
            .init(document: 1, line: 2, kind: .spanText),
            .init(document: 1, line: 2, kind: .spanRun),
            .init(document: 2, line: 0, kind: .spanRun),
            .init(document: 3, line: 1, kind: .output),
            .init(document: 4, line: 0, kind: .templateID),
            .init(document: 5, line: 2, kind: .shape),
            .init(document: 6, line: 0, kind: .literalPiece)
        ]
        XCTAssertEqual(result.findings, expected)
        let indices = [
            "document 0 line 1", "document 1 line 2", "document 2 line 0", "document 3 line 1", "document 4 line 0",
            "document 5 line 2", "document 6 line 0"
        ]
        XCTAssertEqual(result.indices, indices.joined(separator: "; "))
        // Texts under 8 scalars are counted, not checked: a 6-digit pin's value is one of them.
        XCTAssertGreaterThan(result.shorterThanLength, 0)
        // The control takes every kind it needs from the synthetic split and finds each.
        let control = HeldOutPrivacy.control(items: items, templates: templates)
        XCTAssertEqual(control.available, HeldOutPrivacy.Kind.controlled)
        XCTAssertEqual(control.found, HeldOutPrivacy.Kind.controlled)
        XCTAssertTrue(control.passes)
    }

    /// Synthetic items. The floor of 8 scalars for item and span texts, a deliberate departure from spec §4 (see
    /// HeldOutPrivacy.swift): a 7-scalar span text or item text in a document is counted, not a finding; an 8-scalar
    /// one is a finding. The summary prints the count of texts not searched.
    func testThePrivacyCheckSearchesItemAndSpanTextsFromEightScalars() {
        func item(_ id: String, _ text: String, span: Range<Int>?) -> CorpusItem {
            let spans = span.map { [GeneratedSpan(start: $0.lowerBound, end: $0.upperBound, kind: .secret,
                                                   category: "GAP-ID-SSN")] } ?? []
            return CorpusItem(id: id, category: "GAP-ID-SSN", row: nil, text: text, spans: spans)
        }
        let items = [
            item("FLOOR/seven-span#1", "code: 7654321 ok", span: 6..<13),
            item("FLOOR/eight-span#1", "code: 12345678 ok", span: 6..<14),
            item("FLOOR/seven-text#1", "abcdefg", span: nil),
            item("FLOOR/eight-text#1", "hijklmno", span: nil)
        ]
        let documents = [
            "seven\nthe values 7654321 and abcdefg",
            "eight\nthe value 12345678",
            "eight\nthe word hijklmno"
        ]
        let result = HeldOutPrivacy.check(documents: documents, items: items, templates: [], outputs: [])
        let expected: [HeldOutPrivacy.Finding] = [
            .init(document: 1, line: 1, kind: .spanText),
            .init(document: 1, line: 1, kind: .spanRun),
            .init(document: 2, line: 1, kind: .itemText)
        ]
        XCTAssertEqual(result.findings, expected)
        // The 7-scalar span text and the 7-scalar item text are counted, not searched.
        XCTAssertEqual(result.shorterThanLength, 2)
        XCTAssertEqual(result.checked[HeldOutPrivacy.Kind.itemText.rawValue], 3)
        XCTAssertEqual(result.checked[HeldOutPrivacy.Kind.spanText.rawValue], 1)
        XCTAssertEqual(result.checked[HeldOutPrivacy.Kind.spanRun.rawValue], 1)
        let control = HeldOutPrivacy.Control(available: [.itemText], found: [.itemText])
        let summary = HeldOutPrivacy.summary(result, control)
        XCTAssertTrue(summary.contains("; 2 texts shorter than 8 scalars counted, not checked; findings 3."), summary)
        XCTAssertEqual(HeldOutPrivacy.length, 8)
    }

    /// Synthetic; a regression test for the false findings that running the development templates as a held-out
    /// delivery showed (64 in 31 templates, most of them PHONE formats and CHOICE options such as PASSWORD). A
    /// placeholder argument other than a CHOICE option (a PHONE format or style, a length) is format vocabulary, and
    /// literal text or a CHOICE option inside a category ID or an OTHER-* ID is text the documents print whatever the
    /// templates hold: neither is a literal piece, so documents that print those IDs and words have no finding.
    /// Private literal prose and a private CHOICE option are still pieces and still found, and the control, whose
    /// first template now has no piece of 8 scalars, still finds every kind.
    func testFormatArgumentsAndTextInsidePrintedIDsAreNotLiteralPieces() throws {
        let one = ", \"instances\": 1"
        let lines = [
            T.line("PII-PHONE-NATIONAL-0", "ring ⟦{PHONE:NATIONAL-0:plain}⟧ now", id: "PII-PHONE-NATIONAL-0/h-ring",
                   extra: one),
            T.line("PII-PHONE-IN-PREFIXED", "the front desk number is ⟦{PHONE:IN-PREFIXED:91}⟧ today",
                   id: "PII-PHONE-IN-PREFIXED/h-desk", extra: one),
            T.line("GAP-ASSIGN-REFERENCE-LOOKALIKE", "vault_login = \"⟦{UPPER:3-6}PASSWORD{DIGITS0:2-4}⟧\"",
                   id: "GAP-ASSIGN-REFERENCE-LOOKALIKE/h-vault", extra: one),
            T.line("ORD-CRED-NULL", "{CHOICE:PASSWORD|EMAIL-PASSWORD|AWS-SECRET-KEY|RELAY_SECRET_HANDLE} = None  # "
                   + "{CHOICE:set in main()|filled in by the relay operator}", id: "ORD-CRED-NULL/h-relay", extra: one)
        ]
        let file = T.read(lines, split: .heldOut)
        XCTAssertEqual(file.errors, [])
        let pieces = file.templates.map { template in
            HeldOutPrivacy.literalPieces(template).map { piece in
                String(String.UnicodeScalarView(piece.compactMap { Unicode.Scalar($0) }))
            }
        }
        XCTAssertEqual(pieces, [
            ["ring ", " now"],
            ["the front desk number is ", " today"],
            ["vault_login = \"", "\""],
            ["RELAY_SECRET_HANDLE", " = None  # ", "set in main()", "filled in by the relay operator"]
        ])
        let documents = [
            "| Category | Row | Templates |\n| PII-PHONE-NATIONAL-0 | - | 1 |\n| PII-PHONE-IN-PREFIXED | - | 1 |\n"
                + "| GAP-ASSIGN-REFERENCE-LOOKALIKE | - | 1 |\n| CRED-EMAIL-PASSWORD | bare | 0 |\n"
                + "| OTHER-AWS-SECRET-KEY | 0 | 0 |",
            "format words: NATIONAL-0 plain IN-PREFIXED 91 3-6 2-4 PASSWORD EMAIL-PASSWORD AWS-SECRET-KEY",
            "prose\nthe front desk number is ",
            "an option\n\nRELAY_SECRET_HANDLE",
            "code\nvault_login = \"",
            "another option\nfilled in by the relay operator"
        ]
        let result = HeldOutPrivacy.check(documents: documents, items: [], templates: file.templates, outputs: [])
        let expected: [HeldOutPrivacy.Finding] = [
            .init(document: 2, line: 1, kind: .literalPiece),
            .init(document: 3, line: 2, kind: .literalPiece),
            .init(document: 4, line: 1, kind: .literalPiece),
            .init(document: 5, line: 1, kind: .literalPiece)
        ]
        XCTAssertEqual(result.findings, expected)
        // The control on a split whose first template's pieces are all shorter than 8 scalars.
        let split = T.read(lines + Synthetic.lines, split: .heldOut)
        XCTAssertEqual(split.errors, [])
        let generated = CorpusGenerator.generate(
            split,
            split: .heldOut,
            seed: Synthetic.seed,
            development: T.read(Synthetic.developmentLines).templates,
            fixture: .none
        )
        XCTAssertEqual(generated.errors, [])
        let control = HeldOutPrivacy.control(items: generated.items, templates: split.templates)
        XCTAssertEqual(control.available, HeldOutPrivacy.Kind.controlled)
        XCTAssertEqual(control.found, HeldOutPrivacy.Kind.controlled)
        XCTAssertTrue(control.passes)
    }

    // MARK: - The public documents (owner decision, 2026-12-18)

    /// Synthetic. A literal piece that a public document holds whole is public: counted, not searched. A piece that the
    /// public documents hold only in part, or not at all, is still found, and so are template IDs, shapes, item texts,
    /// span texts and runs and outputs, even where the public documents hold them too.
    func testOnlyLiteralPiecesThatThePublicDocumentsHoldArePublic() throws {
        let setup = try makeSetup()
        let items = setup.generated.items
        let templates = setup.file.templates
        let aws = try XCTUnwrap(items.first { $0.id.hasPrefix("OTHER/h-aws#") })
        let scalars = Array(aws.text.unicodeScalars)
        let span = try XCTUnwrap(aws.spans.first)
        func text(_ range: Range<Int>) -> String {
            String(String.UnicodeScalarView(scalars[range]))
        }
        let output = "a fake output of 8 or more scalars"
        let opening = "Found in the old deploy notes: "
        let closing = " (revoked on Monday)."
        XCTAssertEqual(HeldOutPrivacy.literalPieces(try XCTUnwrap(templates.first { $0.id == "OTHER/h-aws" })),
                       [opening, closing].map { $0.unicodeScalars.map(\.value) })
        // The documents of testThePrivacyCheckFindsEachForbiddenKind: document 0 holds the item text, and so both
        // pieces, and document 6 holds the opening piece alone.
        let documents = [
            "first line\n" + aws.text,
            "a\nb\n" + text(span.start..<span.end),
            "x " + text((span.start + 3)..<(span.start + 11)),
            "y\n" + output,
            "the ID OTHER/h-aws here",
            "z\n\n" + Synthetic.awsShape,
            opening,
            "nothing held-out\n| OTHER-AWS-SECRET-KEY | 1 | 6 |"
        ]
        func check(_ publicDocuments: [String]) -> HeldOutPrivacy.Result {
            HeldOutPrivacy.check(documents: documents, items: items, templates: templates, outputs: [[output]],
                                 publicText: HeldOutPrivacy.PublicText(documents: publicDocuments))
        }
        let strict: [HeldOutPrivacy.Finding] = [
            .init(document: 0, line: 1, kind: .itemText),
            .init(document: 0, line: 1, kind: .spanText),
            .init(document: 0, line: 1, kind: .spanRun),
            .init(document: 0, line: 1, kind: .literalPiece),
            .init(document: 1, line: 2, kind: .spanText),
            .init(document: 1, line: 2, kind: .spanRun),
            .init(document: 2, line: 0, kind: .spanRun),
            .init(document: 3, line: 1, kind: .output),
            .init(document: 4, line: 0, kind: .templateID),
            .init(document: 5, line: 2, kind: .shape),
            .init(document: 6, line: 0, kind: .literalPiece)
        ]
        let none = HeldOutPrivacy.check(documents: documents, items: items, templates: templates, outputs: [[output]])
        XCTAssertEqual(none.findings, strict)
        XCTAssertEqual(none.publicPieces, 0)
        XCTAssertEqual(check([]).findings, strict)
        // Each piece only in part, across two documents, or with other text inside it: still private.
        let parts = [
            "Found in the old deploy notes:", "old deploy notes: ", "Found in the old \ndeploy notes: ",
            "(revoked on Monday).", "Found in the old deploy", " notes: "
        ]
        XCTAssertEqual(check(parts).findings, strict)
        XCTAssertEqual(check(parts).publicPieces, 0)
        // The opening piece, whole inside other public text: public, so document 6 has no finding; the closing piece
        // is still found in document 0.
        let openingPublic = check(["Public wording.\nAs " + opening + "and more."])
        XCTAssertEqual(openingPublic.findings, strict.filter { $0.document != 6 })
        XCTAssertEqual(openingPublic.publicPieces, 1)
        // Public documents that hold the item text (so both pieces, its span text and its runs), the template ID, the
        // shape and the output: only the two literal pieces become public; everything else is still found.
        let everything = check([aws.text, "OTHER/h-aws", Synthetic.awsShape, output])
        XCTAssertEqual(everything.findings, strict.filter { $0.kind != .literalPiece })
        XCTAssertEqual(everything.publicPieces, 2)
        XCTAssertEqual(everything.checked, none.checked.enumerated().map { index, count in
            index == HeldOutPrivacy.Kind.literalPiece.rawValue ? count - 2 : count
        })
        XCTAssertEqual(everything.shorterThanLength, none.shorterThanLength)
        // The summary counts the public pieces.
        let control = HeldOutPrivacy.control(items: items, templates: templates)
        XCTAssertTrue(HeldOutPrivacy.summary(everything, control).contains("; 2 literal pieces found in the public "
            + "documents (laid out from the development split) counted, not checked; "))
        // Short pieces are never public: they are counted as shorter whatever the public documents hold.
        let shortPieces = HeldOutPrivacy.literalPieces(templates[0]).filter { $0.count < HeldOutPrivacy.length }
        XCTAssertFalse(shortPieces.isEmpty)
        let shortText = shortPieces.map { String(String.UnicodeScalarView($0.compactMap(Unicode.Scalar.init))) }
        XCTAssertEqual(check(shortText).shorterThanLength, none.shorterThanLength)
        XCTAssertEqual(check(shortText).publicPieces, 0)
    }

    /// Synthetic. The control takes a literal piece that the public documents do not hold, and runs the check with the
    /// same public text, so it still finds every kind; when every piece of 8 or more scalars is public, the split holds
    /// no private piece and the control says so.
    func testTheControlTakesALiteralPieceThatIsNotPublic() throws {
        let setup = try makeSetup()
        let items = setup.generated.items
        let templates = setup.file.templates
        let first = "token " + Synthetic.githubPrefix
        XCTAssertEqual(HeldOutPrivacy.literalPieces(templates[0]).first, first.unicodeScalars.map(\.value))
        let firstPublic = HeldOutPrivacy.PublicText(documents: ["public\n" + first])
        let control = HeldOutPrivacy.control(items: items, templates: templates, publicText: firstPublic)
        XCTAssertEqual(control.available, HeldOutPrivacy.Kind.controlled)
        XCTAssertEqual(control.found, HeldOutPrivacy.Kind.controlled)
        XCTAssertTrue(control.passes)
        let long = templates.flatMap(HeldOutPrivacy.literalPieces).filter { $0.count >= HeldOutPrivacy.length }
        let all = long.map { String(String.UnicodeScalarView($0.compactMap(Unicode.Scalar.init))) }
        let allPublic = HeldOutPrivacy.PublicText(documents: all)
        XCTAssertTrue(long.allSatisfy { allPublic.holds($0[...]) })
        XCTAssertTrue(templates.allSatisfy { template in
            let pieces = HeldOutPrivacy.privatePieces(template, publicText: allPublic)
            return pieces.allSatisfy { $0.count < HeldOutPrivacy.length }
        })
        let noPiece = HeldOutPrivacy.control(items: items, templates: templates, publicText: allPublic)
        XCTAssertEqual(noPiece.available, HeldOutPrivacy.Kind.controlled.filter { $0 != .literalPiece })
        XCTAssertEqual(noPiece.found, noPiece.available)
        XCTAssertTrue(noPiece.passes)
        let result = HeldOutPrivacy.check(documents: [], items: items, templates: templates, outputs: [],
                                          publicText: allPublic)
        XCTAssertEqual(result.publicPieces, long.count)
        let summary = HeldOutPrivacy.summary(result, noPiece)
        XCTAssertTrue(summary.hasSuffix("kinds the split does not hold: literal piece."), summary)
    }

    /// Mocked scorer, git and date; synthetic split. A template whose literal piece is the documents' own fixed wording
    /// makes held-out mode refuse before its entry when no public document holds the piece. When the public documents
    /// hold it, the dry check and the check after scoring both treat it as public, so the run prints (the check after
    /// scoring would otherwise fail the run after its entry). The public documents are asked for once, with the run's
    /// commit and date; when they cannot be laid out, the run refuses before its entry.
    func testHeldOutModeTreatsALiteralPieceThePublicDocumentsHoldAsPublic() throws {
        let piece = ": counts per category only"
        let wording = T.line("ORD-ID", "{DIGITS:7}" + piece, id: "ORD-ID/h-wording")
        let setup = try makeSetup(heldOutLines: Synthetic.lines + [wording])
        XCTAssertEqual(setup.generated.errors, [])
        let before = try Data(contentsOf: setup.runLog)
        let unrelated: (String, String) -> [String]? = { _, _ in ["public\ncounts per category", "only"] }
        for publicDocuments in [nil, unrelated] {
            let printer = Printer()
            let outcome = HeldOutRun.run(environment(setup, printer: printer, publicDocuments: publicDocuments))
            guard case .refused(let message) = outcome else {
                XCTFail("expected a refusal, got \(outcome)")
                continue
            }
            XCTAssertTrue(message.hasPrefix(HeldOutRun.refusalPrefix + "held-out text collides with the documents' "
                + "fixed text"), message)
            XCTAssertEqual(printer.outputs, [])
            XCTAssertEqual(try Data(contentsOf: setup.runLog), before)
        }
        let notLaidOut = HeldOutRun.run(environment(setup, printer: Printer(), publicDocuments: { _, _ in nil }))
        XCTAssertEqual(notLaidOut, .refused(HeldOutRun.refusalPrefix + "the public documents could not be laid out "
            + "from the development split"))
        XCTAssertEqual(try Data(contentsOf: setup.runLog), before)
        var asked: [[String]] = []
        let printer = Printer()
        let outcome = HeldOutRun.run(environment(setup, printer: printer, publicDocuments: { commit, date in
            asked.append([commit, date])
            return ["a public document\n- Wording" + piece + "."]
        }))
        XCTAssertEqual(outcome, .printed(run: 1))
        XCTAssertEqual(asked, [[Self.commit, Self.today]])
        XCTAssertEqual(try HeldOutLog.parse(Data(contentsOf: setup.runLog)).runs.count, 1)
        guard printer.outputs.count == 7 else {
            return XCTFail("expected 7 outputs, got \(printer.outputs.count)")
        }
        XCTAssertTrue(printer.outputs[0].contains("retired" + piece + "."), "the main document prints the piece")
        let summary = printer.outputs[5]
        XCTAssertTrue(summary.contains("; 1 literal pieces found in the public documents"), summary)
    }

    /// Synthetic development split in a temporary stand-in repository. The public documents are laid out from the
    /// development templates and the project-source fixture at their fixed places, with the development seed and
    /// hash, the commit and date given, no skip and no writer fix, as run 1 and as run 2, from the stand-in that
    /// leaves every item as it is and then from the one that masks every item whole: twenty documents. They take no
    /// held-out input, by construction: two held-out runs with different held-out files lay out the same documents
    /// through the real function, equal to those laid out before either file existed. A missing fixture, or a
    /// development file with an error, lays out nothing.
    func testThePublicDocumentsAreLaidOutFromTheDevelopmentSplitOnly() throws {
        let root = temporary.appendingPathComponent("public-root", isDirectory: true)
        let templatesURL = root.appendingPathComponent(HeldOutRunTests.developmentTemplatesPath)
        let fixtureURL = root.appendingPathComponent(Fixture.relativePath)
        try FileManager.default.createDirectory(at: templatesURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let developmentLines = Synthetic.developmentLines + [
            T.line("ORD-ID", "the public order = {DIGITS:6}", id: "ORD-ID/public-order")
        ]
        let templatesData = Data(Self.text(developmentLines).utf8)
        let fixtureData = Data("let total = items.count\n".utf8)
        try templatesData.write(to: templatesURL)
        try fixtureData.write(to: fixtureURL)
        let file = TemplateFile.read(templatesData, split: .development)
        let fixture = Fixture.read(fixtureData)
        XCTAssertEqual(file.errors, [])
        XCTAssertEqual(fixture.errors, [])
        let seed = CorpusGenerator.developmentSeed
        let generated = CorpusGenerator.generate(file, split: .development, seed: seed, development: [],
                                                 fixture: fixture)
        let hash = try XCTUnwrap(generated.hash)
        let laidOutFirst = HeldOutRun.publicDocuments(repositoryRoot: root, commit: Self.commit, date: Self.today)
        let documents = try XCTUnwrap(laidOutFirst)
        guard documents.count == 20 else {
            return XCTFail("expected 20 public documents, got \(documents.count)")
        }
        // Blocks of five: the unchanged stand-in's run 1 and run 2, then the masked stand-in's run 1 and run 2.
        let labels = ["held-out", "re-used, run 2", "held-out", "re-used, run 2"]
        for (index, label) in labels.enumerated() {
            let main = documents[index * 5]
            XCTAssertTrue(main.hasPrefix("BENCHMARK-HELDOUT-BEGIN run \(index % 2 + 1) (\(label))\n"))
            assertEveryHeadingCarries(" (" + label + ")", Array(documents[(index * 5)..<(index * 5 + 5)]))
            let lines = main.components(separatedBy: "\n")
            let header = [
                "- Date: \(Self.today). Commit: `\(Self.commit)`; working tree clean.",
                "- Held-out corpus hash asserted: `\(hash)`, the hash recorded in the run log.",
                "- Seed: \(seed). Generator commit recorded with the hash: `\(Self.commit)`. Recorded: \(Self.today).",
                "- Templates skipped as overlapping the development split: 0, as recorded. Writer fixes before the "
                    + "hash: 0."
            ]
            for line in header {
                XCTAssertTrue(lines.contains(line), line)
            }
            XCTAssertTrue(main.contains("project source (SRC-FIXTURE) 1"))
            for path in documents[(index * 5 + 1)..<(index * 5 + 5)] {
                XCTAssertTrue(path.contains(hash))
            }
        }
        for (run1, run2) in [(0, 5), (10, 15)] {
            XCTAssertTrue(documents[run2].contains(HeldOutClaims.reusedLine(run: 2)))
            XCTAssertFalse(documents[run1].contains(HeldOutClaims.reusedLine(run: 2)))
        }
        // The unchanged stand-in alters no ordinary item; the masked one alters every one.
        let ordinaryItems = generated.items.filter { $0.category == "ORD-ID" }.count
        XCTAssertGreaterThan(ordinaryItems, 0)
        for (offset, altered) in [(0, 0), (5, 0), (10, ordinaryItems), (15, ordinaryItems)] {
            let row = "| ORD-ID | \(ordinaryItems) | \(altered) | "
            XCTAssertTrue(documents[offset].components(separatedBy: "\n").contains { $0.hasPrefix(row) }, row)
        }
        // Two held-out runs with different held-out files ask the real function for the public documents.
        var laidOut: [[String]?] = []
        let publicDocuments: (String, String) -> [String]? = { commit, date in
            let made = HeldOutRun.publicDocuments(repositoryRoot: root, commit: commit, date: date)
            laidOut.append(made)
            return made
        }
        let first = try makeSetup()
        let another = T.line("ORD-ID", "another held-out order {DIGITS:7}", id: "ORD-ID/h-another")
        let second = try makeSetup(heldOutLines: Synthetic.lines + [another])
        XCTAssertNotEqual(try Data(contentsOf: URL(fileURLWithPath: first.templatesPath)),
                          try Data(contentsOf: URL(fileURLWithPath: second.templatesPath)))
        for setup in [first, second] {
            let outcome = HeldOutRun.run(environment(setup, printer: Printer(), publicDocuments: publicDocuments))
            XCTAssertEqual(outcome, .printed(run: 1))
        }
        XCTAssertEqual(laidOut, [documents, documents])
        XCTAssertEqual(HeldOutRun.publicDocuments(repositoryRoot: root, commit: Self.commit, date: Self.today),
                       documents)
        for document in documents {
            for template in first.file.templates + second.file.templates {
                XCTAssertFalse(HarnessFixtures.containsScalars(document, template.id))
                if let shape = template.shape {
                    XCTAssertFalse(HarnessFixtures.containsScalars(document, shape))
                }
            }
        }
        // A missing fixture, a development file with an error, or one with no template lays out nothing.
        try FileManager.default.removeItem(at: fixtureURL)
        XCTAssertNil(HeldOutRun.publicDocuments(repositoryRoot: root, commit: Self.commit, date: Self.today))
        try fixtureData.write(to: fixtureURL)
        try Data((Self.text(developmentLines) + "{\"id\": \"ORD-ID/open\"\n").utf8).write(to: templatesURL)
        XCTAssertNil(HeldOutRun.publicDocuments(repositoryRoot: root, commit: Self.commit, date: Self.today))
        try Data().write(to: templatesURL)
        XCTAssertNil(HeldOutRun.publicDocuments(repositoryRoot: root, commit: Self.commit, date: Self.today))
    }

    /// Mocked scorer, git and date; synthetic held-out and development splits, with the public documents laid out by
    /// the real function in a temporary stand-in repository. Some wording is printed only for masked templates, such as
    /// the claim lines "no template missed in N templates" and "every one of N templates masked; closed only if…".
    /// The dry check lays the documents out from the stand-in that masks every item as well as from the one that
    /// leaves every item as it is, so a literal piece equal to such wording is found before the entry is appended. With
    /// the unchanged stand-in alone it was found only after the entry, by the check after scoring, since the fake
    /// scorer masks those templates and the run prints the wording. A piece that the development split's masked
    /// layout also prints (its covered row has 1 template) is public, and the run prints; one that only a known gap of
    /// 10 or more templates prints, which the development split (3 per gap) never has, is not public, and the run
    /// refuses with nothing appended or printed.
    func testWordingThatOnlyMaskedTemplatesPrintIsCheckedBeforeTheEntry() throws {
        let claimed = " no template missed in 1 templates"
        let closed = "; closed only if this split was written after the fix"
        let claimedSetup = try makeSetup(heldOutLines: Synthetic.lines + [
            T.line("ORD-ID", "{DIGITS:7}" + claimed, id: "ORD-ID/h-claimed")
        ])
        let closedSetup = try makeSetup(heldOutLines: Synthetic.lines + [
            T.line("ORD-ID", "{DIGITS:7}" + closed, id: "ORD-ID/h-closed")
        ])
        let root = try makePublicRoot(Synthetic.publicDevelopmentLines)
        let publicDocuments: (String, String) -> [String]? = { commit, date in
            HeldOutRun.publicDocuments(repositoryRoot: root, commit: commit, date: date)
        }
        // The development split's masked layout, the second ten documents, prints the covered wording; its unchanged
        // layout does not, and neither prints the closing wording.
        let laidOut = try XCTUnwrap(publicDocuments(Self.commit, Self.today))
        guard laidOut.count == 20 else {
            return XCTFail("expected 20 public documents, got \(laidOut.count)")
        }
        XCTAssertFalse(laidOut[0..<10].contains { HarnessFixtures.containsScalars($0, claimed) })
        XCTAssertTrue(laidOut[10..<20].contains { HarnessFixtures.containsScalars($0, claimed) })
        XCTAssertFalse(laidOut.contains { HarnessFixtures.containsScalars($0, "closed only if") })
        // The held-out split's dry documents hold each piece in the masked half only, and the documents the run would
        // print after the fake scorer hold it too.
        for (setup, piece) in [(claimedSetup, claimed), (closedSetup, closed)] {
            XCTAssertEqual(setup.generated.errors, [])
            let log = try HeldOutLog.parse(Data(contentsOf: setup.runLog))
            let corpus = HarnessCorpus(generated: setup.generated, templates: setup.file.templates, fixtureLines: [])
            let dry = HeldOutRun.dryDocuments(corpus: corpus, log: log, date: Self.today, commit: Self.commit,
                                              templates: setup.file.templates)
            guard dry.count == 10 else {
                return XCTFail("expected 10 dry documents, got \(dry.count)")
            }
            XCTAssertFalse(dry[0..<5].contains { HarnessFixtures.containsScalars($0, piece) }, piece)
            XCTAssertTrue(dry[5..<10].contains { HarnessFixtures.containsScalars($0, piece) }, piece)
            let rows = corpus.items.map { (category: $0.corpusItem.category, text: $0.corpusItem.text) }
            let input = HeldOutReport.Input(
                run: HeldOutLog.nextRun(after: log, date: Self.today, commit: Self.commit, paths: HarnessPath.allCases),
                corpus: log.corpus,
                pathRuns: Self.fakeScore(corpus),
                templates: setup.file.templates,
                cardLike: (CardLike.corpusShare(rows), CardLike.exactShareCount())
            )
            XCTAssertTrue(HeldOutReport.documents(input).contains { HarnessFixtures.containsScalars($0, piece) }, piece)
        }
        // With no public document both refuse before the entry, and so does the closing wording with the public
        // documents; the colliding line is in the masked stand-in's main document, document 5.
        let refusals: [(String, Setup, ((String, String) -> [String]?)?)] = [
            ("covered wording, no public document", claimedSetup, nil),
            ("closing wording, no public document", closedSetup, nil),
            ("closing wording, the public documents", closedSetup, publicDocuments)
        ]
        for (name, setup, documents) in refusals {
            let before = try Data(contentsOf: setup.runLog)
            let printer = Printer()
            let outcome = HeldOutRun.run(environment(setup, printer: printer, publicDocuments: documents))
            guard case .refused(let message) = outcome else {
                XCTFail("\(name): expected a refusal, got \(outcome)")
                continue
            }
            XCTAssertTrue(message.hasPrefix(HeldOutRun.refusalPrefix + "held-out text collides with the documents' "
                + "fixed text"), name)
            XCTAssertTrue(message.contains("document 5 line "), name)
            XCTAssertFalse(message.contains("document 0 line "), name)
            XCTAssertEqual(printer.outputs, [], name)
            XCTAssertEqual(try Data(contentsOf: setup.runLog), before, name)
        }
        // With the public documents the covered wording is public: the run appends its entry and prints it.
        let printer = Printer()
        let outcome = HeldOutRun.run(environment(claimedSetup, printer: printer, publicDocuments: publicDocuments))
        XCTAssertEqual(outcome, .printed(run: 1))
        XCTAssertEqual(try HeldOutLog.parse(Data(contentsOf: claimedSetup.runLog)).runs.count, 1)
        guard printer.outputs.count == 7 else {
            return XCTFail("expected 7 outputs, got \(printer.outputs.count)")
        }
        XCTAssertTrue(printer.outputs[0].contains("| TOK-GITHUB-CLASSIC | assigned | 1 |" + claimed + " |"))
        let summary = printer.outputs[5]
        XCTAssertTrue(summary.contains("; 1 literal pieces found in the public documents"), summary)
    }

    // MARK: - A whole run on the synthetic split (mocked scorer, git and date)

    /// Mocked: the fake redactor and fake git. The claim wording for a covered row with a miss and one without, a
    /// known gap at n < 10 and at n ≥ 10 all masked, OTHER in its own table, then a re-used run.
    func testASyntheticRunAppendsItsEntryThenPrintsCountsPerCategoryOnly() throws {
        let setup = try makeSetup()
        XCTAssertEqual(setup.generated.report.skippedForOverlap, ["ORD-ID/h-overlap"])
        let printer = Printer()
        let outcome = HeldOutRun.run(environment(setup, printer: printer))
        XCTAssertEqual(outcome, .printed(run: 1))
        let log = try HeldOutLog.parse(Data(contentsOf: setup.runLog))
        let hash = try XCTUnwrap(setup.generated.hash)
        let entry = HeldOutLog.Run(number: 1, date: Self.today, commit: Self.commit, corpusHash: hash,
                                   paths: HarnessPath.allCases)
        XCTAssertEqual(log.runs, [entry])
        // The main document, one per path, the privacy summary and the end marker.
        XCTAssertEqual(printer.outputs.count, 7)
        let main = try XCTUnwrap(printer.outputs.first)
        let label = " (held-out)"
        XCTAssertTrue(main.hasPrefix("BENCHMARK-HELDOUT-BEGIN run 1 (held-out)\n"))
        XCTAssertEqual(printer.outputs.last, "BENCHMARK-HELDOUT-END run 1 (held-out)")
        XCTAssertTrue(printer.outputs[5].hasPrefix("Privacy check: 5 documents checked"))
        assertEveryHeadingCarries(label, Array(printer.outputs[0...4]))
        for (offset, path) in HarnessPath.allCases.enumerated() {
            let first = printer.outputs[offset + 1].components(separatedBy: "\n").first
            XCTAssertEqual(first, "# Redaction benchmark run: the \(path.name) path" + label)
        }
        let lines = main.components(separatedBy: "\n")
        // The header.
        let kinds = "- Items by kind: covered 18, known gap 22, ordinary 6, project source (SRC-FIXTURE) 0, "
            + "policy-dependent 0, other 12; 58 in all."
        let header = [
            "# Redaction benchmark, held-out split: run 1" + label,
            "- Date: 2026-12-17. Commit: `\(Self.commit)`; working tree clean.",
            "- Held-out corpus hash asserted: `\(entry.corpusHash)`, the hash recorded in the run log.",
            "- Seed: 7. Generator commit recorded with the hash: `\(Self.generatorCommit)`. Recorded: 2026-12-16.",
            "- Templates skipped as overlapping the development split: 1, as recorded. Writer fixes before the "
                + "hash: 0.",
            kinds
        ]
        for line in header {
            XCTAssertTrue(lines.contains(line), line)
        }
        XCTAssertTrue(main.contains("- Templates private until the split is retired: counts per category only."))
        XCTAssertTrue(main.contains("The OCR path on the held-out split is not run by this mode."))
        // Primary results come first, then the claims, then OTHER, then the descriptive reports.
        let headings = lines.filter { $0.hasPrefix("## ") }
        XCTAssertEqual(headings, [
            "## Primary results" + label, "## Claim status" + label, "## OTHER" + label,
            "## Descriptive results" + label
        ])
        let bare = "| TOK-GITHUB-CLASSIC | bare | 2 | 1 | " + Report.proportion(1, 2) + " | 12 | 6 / 0 / 6 | low n |"
        let ordinary = "| ORD-ID | 6 | 0 | " + Report.proportion(0, 6) + " | 1 | " + Report.proportion(0, 1)
            + " | low n |"
        let primary = section(lines, "## Primary results" + label)
        XCTAssertTrue(primary.contains(bare), bare)
        XCTAssertTrue(primary.contains(ordinary), ordinary)
        // The claim wording.
        let claims = section(lines, "## Claim status" + label)
        let miss = "| TOK-GITHUB-CLASSIC | bare | 2 | fails its documented claim: at least one of 2 templates missed; "
            + "list it in docs/CAPTURE.md as a gap in the same change as these results |"
        let noMiss = "| TOK-GITHUB-CLASSIC | assigned | 1 | no template missed in 1 templates |"
        let zSquared = 1.96 * 1.96
        let pan = "| GAP-ID-PAN | 2 | 0 | " + Report.percent(zSquared / (2 + zSquared))
            + " | no miss observed in 2 templates |"
        let ssn = "| GAP-ID-SSN | 10 | 0 | " + Report.percent(zSquared / (10 + zSquared)) + " | every one of 10 "
            + "templates masked; closed only if this split was written after the fix (PROTOCOL.md, \"Gap and claim "
            + "status\") |"
        for row in [miss, noMiss, pan, ssn] {
            XCTAssertTrue(claims.contains(row), row)
        }
        XCTAssertTrue(ssn.contains("| 27.8 % |"), "the protocol's about 28 % at n = 10")
        XCTAssertTrue(claims.contains("| TOK-OPENAI | bare | 0 | n = 0 |"))
        // OTHER: in its own table, by group, never in the primary results or the claims.
        let other = section(lines, "## OTHER" + label)
        XCTAssertTrue(other.contains(
            "OTHER is excluded from the covered-category claims (PROTOCOL.md, 'Categories'); shapes are printed only "
                + "after the split is retired."
        ))
        let otherRows = [
            "| OTHER-AWS-SECRET-KEY | 1 | 6 | 6 / 0 / 0 | " + Report.proportion(1, 1) + " |",
            "| OTHER (no listed ID) | 1 | 6 | 0 / 0 / 6 | " + Report.proportion(0, 1) + " |",
            "| OTHER-NAME-UNLISTED | 0 | 0 | 0 / 0 / 0 | n = 0 |"
        ]
        for row in otherRows {
            XCTAssertTrue(other.contains(row), row)
        }
        XCTAssertEqual(other.filter { $0.hasPrefix("| OTHER") }.count, HeldOutOther.groups.count)
        for line in primary + claims {
            XCTAssertFalse(line.hasPrefix("| OTHER |") || line.hasPrefix("| OTHER-") || line.hasPrefix("| OTHER ("),
                           line)
        }
        // No failure list, no template ID or shape, and "closed" only in the wording that limits it.
        for document in printer.outputs {
            for line in document.components(separatedBy: "\n") where line.hasPrefix("#") {
                XCTAssertFalse(line.lowercased().contains("failure"), line)
            }
            for template in setup.file.templates {
                XCTAssertFalse(HarnessFixtures.containsScalars(document, template.id))
                if let shape = template.shape {
                    XCTAssertFalse(HarnessFixtures.containsScalars(document, shape))
                }
            }
            let limited = "closed only if this split was written after the fix"
            let unlimited = document.replacingOccurrences(of: limited, with: "")
            XCTAssertFalse(unlimited.contains("closed"))
        }
        XCTAssertFalse(main.contains("Re-used runs do not count"))
        XCTAssertFalse(main.contains("not held-out evidence"))
        XCTAssertEqual(statusCells(claims).count, HeldOutReport.coveredKeys.count + Categories.knownGap.count)

        // A second run on the same split is re-used, and says so in its header, primary results and claims.
        let second = Printer()
        XCTAssertEqual(HeldOutRun.run(environment(setup, printer: second, today: "2026-12-18")), .printed(run: 2))
        let reusedLog = try HeldOutLog.parse(Data(contentsOf: setup.runLog))
        XCTAssertEqual(reusedLog.runs.map(\.label), ["held-out", "re-used, run 2"])
        let reused = try XCTUnwrap(second.outputs.first)
        let reusedLabel = " (re-used, run 2)"
        XCTAssertTrue(reused.hasPrefix("BENCHMARK-HELDOUT-BEGIN run 2 (re-used, run 2)\n"))
        assertEveryHeadingCarries(reusedLabel, Array(second.outputs[0...4]))
        let reusedLines = reused.components(separatedBy: "\n")
        let reusedLine = HeldOutClaims.reusedLine(run: 2)
        XCTAssertTrue(reusedLines.contains("- Label: re-used, run 2. " + reusedLine))
        XCTAssertTrue(section(reusedLines, "## Primary results" + reusedLabel).contains(reusedLine))
        let reusedClaims = section(reusedLines, "## Claim status" + reusedLabel)
        XCTAssertTrue(reusedClaims.contains(reusedLine))
        // Every claim-status line of the re-used run starts its status with the label, so none can be quoted
        // without it.
        let prefix = "re-used run 2, not held-out evidence: "
        let cells = statusCells(reusedClaims)
        XCTAssertEqual(cells.count, HeldOutReport.coveredKeys.count + Categories.knownGap.count)
        for cell in cells {
            XCTAssertTrue(cell.hasPrefix(prefix), cell)
        }
        let reusedMiss = "| TOK-GITHUB-CLASSIC | bare | 2 | " + prefix + "fails its documented claim: at least one "
            + "of 2 templates missed; list it in docs/CAPTURE.md as a gap in the same change as these results |"
        let reusedSSN = "| GAP-ID-SSN | 10 | 0 | " + Report.percent(zSquared / (10 + zSquared)) + " | " + prefix
            + "every one of 10 templates masked; closed only if this split was written after the fix (PROTOCOL.md, "
            + "\"Gap and claim status\") |"
        for row in [reusedMiss, reusedSSN, "| TOK-OPENAI | bare | 0 | " + prefix + "n = 0 |"] {
            XCTAssertTrue(reusedClaims.contains(row), row)
        }
    }

    // MARK: - The order of a run (mocked scorer, git and date)

    /// Mocked: a scorer that throws after the entry is appended. The entry stays; nothing is printed.
    func testAScorerThatThrowsAfterTheAppendLeavesTheEntryAndPrintsNothing() throws {
        struct ScorerDied: Error {}
        let setup = try makeSetup()
        let printer = Printer()
        let outcome = HeldOutRun.run(environment(setup, printer: printer, score: { _ in
            throw ScorerDied()
        }))
        guard case .failedAfterAppend(let message) = outcome else {
            return XCTFail("expected a failure after the append, got \(outcome)")
        }
        XCTAssertTrue(message.contains("the entry stays"))
        XCTAssertEqual(printer.outputs, [])
        let log = try HeldOutLog.parse(Data(contentsOf: setup.runLog))
        XCTAssertEqual(log.runs.count, 1)
        XCTAssertEqual(log.runs.first?.label, "held-out")
    }

    /// Mocked: a scorer whose output appears in a document. The check after scoring finds it, so nothing is printed;
    /// the entry stays, and the message names document and line indices only.
    func testHeldOutTextInTheDocumentsAfterScoringPrintsNothingAndKeepsTheEntry() throws {
        let setup = try makeSetup()
        let printer = Printer()
        let leaked = "## Primary results"
        let outcome = HeldOutRun.run(environment(setup, printer: printer, score: { corpus in
            let runs = Self.fakeScore(corpus)
            var outputs = runs[0].outputs
            outputs[0] = leaked
            return [HeldOutPathRun(path: runs[0].path, items: runs[0].items, outputs: outputs)] + runs.dropFirst()
        }))
        guard case .failedAfterAppend(let message) = outcome else {
            return XCTFail("expected a failure after the append, got \(outcome)")
        }
        XCTAssertTrue(message.contains("document 0 line "))
        XCTAssertFalse(message.contains(leaked))
        XCTAssertEqual(printer.outputs, [])
        XCTAssertEqual(try HeldOutLog.parse(Data(contentsOf: setup.runLog)).runs.count, 1)
    }

    /// Mocked: an append that throws each AppendError. An entry not written refuses, and so does a run log changed
    /// since it was read; an entry that does not read back fails after the append, with the message to check the run
    /// log by hand. In each, nothing is scored or printed.
    func testEachAppendErrorRefusesOrFailsAfterTheAppend() throws {
        final class Calls {
            var scored = 0
        }
        let notConfirmed = "held-out run 1 failed after its run-log entry was appended; the entry stays, because an "
            + "aborted run still counts: the run log does not read back with this run as its last row; check it by "
            + "hand before any other run"
        let cases: [(HeldOutLog.AppendError, HeldOutRun.Outcome)] = [
            (.notWritten, .refused(HeldOutRun.refusalPrefix + "the run log could not be written")),
            (.changedSinceRead, .refused(HeldOutRun.refusalPrefix + "the run log changed after it was read")),
            (.notConfirmed, .failedAfterAppend(notConfirmed))
        ]
        for (error, expected) in cases {
            let setup = try makeSetup()
            let before = try Data(contentsOf: setup.runLog)
            let printer = Printer()
            let calls = Calls()
            let failingAppend: HeldOutRun.Appender = { _, _, _, _ in
                throw error
            }
            let failing = environment(setup, printer: printer, append: failingAppend, score: { corpus in
                calls.scored += 1
                return Self.fakeScore(corpus)
            })
            let outcome = HeldOutRun.run(failing)
            XCTAssertEqual(outcome, expected, "\(error)")
            XCTAssertEqual(calls.scored, 0, "\(error)")
            XCTAssertEqual(printer.outputs, [], "\(error)")
            XCTAssertEqual(try Data(contentsOf: setup.runLog), before, "\(error): the fake append writes nothing")
        }
        XCTAssertTrue(notConfirmed.contains("check it by hand"))
    }

    /// The real append, not mocked: with the run log's folder and file read-only, the atomic write fails, the run
    /// refuses and the file is as it was.
    func testARunLogThatCannotBeWrittenRefuses() throws {
        let setup = try makeSetup()
        let folder = setup.runLog.deletingLastPathComponent()
        let before = try Data(contentsOf: setup.runLog)
        let manager = FileManager.default
        try manager.setAttributes([.posixPermissions: 0o444], ofItemAtPath: setup.runLog.path)
        try manager.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        defer {
            try? manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
            try? manager.setAttributes([.posixPermissions: 0o644], ofItemAtPath: setup.runLog.path)
        }
        let printer = Printer()
        let outcome = HeldOutRun.run(environment(setup, printer: printer))
        XCTAssertEqual(outcome, .refused(HeldOutRun.refusalPrefix + "the run log could not be written"))
        XCTAssertEqual(printer.outputs, [])
        XCTAssertEqual(try Data(contentsOf: setup.runLog), before)
    }

    /// Mocked: a scorer that returns the wrong paths, or the wrong number of items or outputs for a path. The run
    /// fails after the append: the entry stays and nothing is printed.
    func testAScorerWithTheWrongPathsOrCountsFailsAfterTheAppend() throws {
        func replacing(_ runs: [HeldOutPathRun], at index: Int, items: [ScoredItem]? = nil,
                       outputs: [String]? = nil) -> [HeldOutPathRun] {
            var runs = runs
            let old = runs[index]
            runs[index] = HeldOutPathRun(path: old.path, items: items ?? old.items, outputs: outputs ?? old.outputs)
            return runs
        }
        let cases: [(String, ([HeldOutPathRun]) -> [HeldOutPathRun])] = [
            ("the text path only", { Array($0.prefix(1)) }),
            ("a path missing", { Array($0.dropLast()) }),
            ("the paths reversed", { Array($0.reversed()) }),
            ("a path twice", { $0 + [$0[0]] }),
            ("an item missing", { replacing($0, at: 1, items: Array($0[1].items.dropLast())) }),
            ("an item extra", { replacing($0, at: 0, items: $0[0].items + [$0[0].items[0]]) }),
            ("an output missing", { replacing($0, at: 2, outputs: Array($0[2].outputs.dropLast())) }),
            ("an output extra", { replacing($0, at: 3, outputs: $0[3].outputs + ["extra"]) })
        ]
        let message = "held-out run 1 failed after its run-log entry was appended; the entry stays, because an "
            + "aborted run still counts: the scorer did not score every path the entry names"
        for (name, change) in cases {
            let setup = try makeSetup()
            let printer = Printer()
            let outcome = HeldOutRun.run(environment(setup, printer: printer, score: { corpus in
                change(Self.fakeScore(corpus))
            }))
            XCTAssertEqual(outcome, .failedAfterAppend(message), name)
            XCTAssertEqual(printer.outputs, [], name)
            let log = try HeldOutLog.parse(Data(contentsOf: setup.runLog))
            XCTAssertEqual(log.runs.map(\.label), ["held-out"], name)
        }
    }

    /// Mocked git and date. Each of these refuses before the append: nothing is appended or printed, and the message
    /// holds no template ID and no path.
    func testRefusalsBeforeTheAppendAppendNothing() throws {
        let generated = try makeSetup()
        let realHash = try XCTUnwrap(generated.generated.hash)
        var cases: [(String, Setup, (Setup, Printer) -> HeldOutRun.Environment)] = []
        let plain: (Setup, Printer) -> HeldOutRun.Environment = { self.environment($0, printer: $1) }
        cases.append(("hash mismatch", try makeSetup(recordedHash: Self.otherHash), plain))
        cases.append(("skip count", try makeSetup(recordedSkipped: "0"), plain))
        cases.append(("dirty tree", generated, { self.environment($0, printer: $1, status: "?? notes.txt\n") }))
        cases.append(("git fails", generated, { self.environment($0, printer: $1, status: nil) }))
        cases.append(("bad HEAD", generated, { self.environment($0, printer: $1, head: "HEAD\n") }))
        cases.append(("bad date", generated, { self.environment($0, printer: $1, today: "2026-12-1") }))
        let unset: String?? = .some(nil)
        cases.append(("no templates", generated, { self.environment($0, printer: $1, templatesPath: unset) }))
        let inside = generated.root.appendingPathComponent("heldout-templates.jsonl")
        try FileManager.default.copyItem(at: URL(fileURLWithPath: generated.templatesPath), to: inside)
        cases.append(("inside the root", generated, { self.environment($0, printer: $1, templatesPath: inside.path) }))
        // A templates file outside the root with a second hard link inside it.
        let linked = try makeSetup()
        let hardLink = linked.root.appendingPathComponent("linked-templates.jsonl")
        try FileManager.default.linkItem(at: URL(fileURLWithPath: linked.templatesPath), to: hardLink)
        cases.append(("hard link", linked, plain))
        let broken = T.line("OTHER", "key ⟦{B64:40}⟧", id: "OTHER/h-broken")
        cases.append(("file errors", try makeSetup(heldOutLines: Synthetic.lines + [broken]), plain))
        // An OTHER shape that is only its listed ID collides with the OTHER table, so the run would fail safe after
        // its entry; the check of the laid-out documents refuses it first.
        let bare = T.line("OTHER", "a cvv ⟦{DIGITS:3}⟧ by the card", id: "OTHER/h-cvv", source: nil,
                          extra: Synthetic.shape("OTHER-CARD-CVV"))
        cases.append(("shape collides", try makeSetup(heldOutLines: Synthetic.lines + [bare]), plain))
        for (name, setup, make) in cases {
            let before = try Data(contentsOf: setup.runLog)
            let printer = Printer()
            let outcome = HeldOutRun.run(make(setup, printer))
            guard case .refused(let message) = outcome else {
                XCTFail("\(name): expected a refusal, got \(outcome)")
                continue
            }
            XCTAssertTrue(message.hasPrefix(HeldOutRun.refusalPrefix), name)
            XCTAssertEqual(try Data(contentsOf: setup.runLog), before, name)
            XCTAssertEqual(printer.outputs, [], name)
            XCTAssertFalse(message.contains("/h-"), name)
            XCTAssertFalse(message.contains(temporary.lastPathComponent), name)
            XCTAssertFalse(message.contains(realHash), name)
        }
        // A malformed run log is refused by its line number only.
        try Data(Self.text(Self.logLines(hash: realHash, seed: "07", rows: [])).utf8).write(to: generated.runLog)
        let outcome = HeldOutRun.run(environment(generated, printer: Printer()))
        XCTAssertEqual(outcome, .refused(HeldOutRun.refusalPrefix + "the run log does not parse at line 8"))
    }

    func testTheTemplatesMustBeAnExistingFileOutsideTheRepository() throws {
        let root = temporary.appendingPathComponent("repo", isDirectory: true)
        let outside = temporary.appendingPathComponent("private", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        let insideFile = root.appendingPathComponent("heldout-templates.jsonl")
        let outsideFile = outside.appendingPathComponent("heldout-templates.jsonl")
        try Data("x\n".utf8).write(to: insideFile)
        try Data("x\n".utf8).write(to: outsideFile)
        let link = outside.appendingPathComponent("link.jsonl")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: insideFile)
        let linkedRoot = outside.appendingPathComponent("linked-repo")
        try FileManager.default.createSymbolicLink(at: linkedRoot, withDestinationURL: root)
        var refused: [String?] = [
            nil, "", "relative/heldout-templates.jsonl", outside.appendingPathComponent("missing.jsonl").path,
            outside.path, insideFile.path, link.path, linkedRoot.appendingPathComponent("heldout-templates.jsonl").path
        ]
        // On a case-insensitive volume, the root spelled in another case is still the root.
        let otherCase = temporary.path + "/REPO/heldout-templates.jsonl"
        if FileManager.default.fileExists(atPath: otherCase) {
            refused.append(otherCase)
        }
        for path in refused {
            guard case .failure(let refusal) = HeldOutRun.templatesLocation(path, root: root) else {
                XCTFail("not refused: \(path ?? "nil")")
                continue
            }
            XCTAssertFalse(refusal.message.contains(temporary.lastPathComponent))
        }
        let accepted = try HeldOutRun.templatesLocation(outsideFile.path, root: root).get()
        XCTAssertEqual(accepted.path, HeldOutRun.canonicalPath(outsideFile.path))
    }

    /// Temporary files: a templates file with a second hard link is refused, wherever that link lies, because a hard
    /// link inside the repository cannot be seen by resolving the path. With the link removed, it is accepted.
    func testATemplatesFileWithMoreThanOneHardLinkIsRefused() throws {
        let manager = FileManager.default
        let root = temporary.appendingPathComponent("repo", isDirectory: true)
        let outside = temporary.appendingPathComponent("private", isDirectory: true)
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        try manager.createDirectory(at: outside, withIntermediateDirectories: true)
        let file = outside.appendingPathComponent("heldout-templates.jsonl")
        try Data("x\n".utf8).write(to: file)
        XCTAssertEqual(HeldOutRun.linkCount(file.path), 1)
        let message = "NEXUS_BENCH_HELDOUT_TEMPLATES names a file with more than one hard link, and another link may "
            + "lie inside the repository; give a file with one link"
        for linkFolder in [root, outside] {
            let link = linkFolder.appendingPathComponent("second-link.jsonl")
            try manager.linkItem(at: file, to: link)
            XCTAssertEqual(HeldOutRun.linkCount(file.path), 2)
            XCTAssertEqual(HeldOutRun.templatesLocation(file.path, root: root), .failure(.init(message: message)))
            try manager.removeItem(at: link)
        }
        XCTAssertEqual(HeldOutRun.linkCount(file.path), 1)
        XCTAssertEqual(try HeldOutRun.templatesLocation(file.path, root: root).get().path,
                       HeldOutRun.canonicalPath(file.path))
        XCTAssertNil(HeldOutRun.linkCount(outside.appendingPathComponent("missing.jsonl").path))
    }

    /// Temporary files: the templates file must be a regular file (S_ISREG). A folder, a FIFO and a device are
    /// refused without being opened (reading a FIFO would block the run); a regular file is accepted.
    func testTheTemplatesMustBeARegularFile() throws {
        let root = temporary.appendingPathComponent("repo", isDirectory: true)
        let outside = temporary.appendingPathComponent("private", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        let fifo = outside.appendingPathComponent("fifo.jsonl")
        XCTAssertEqual(mkfifo(fifo.path, 0o600), 0)
        let message = "NEXUS_BENCH_HELDOUT_TEMPLATES does not name a regular file"
        for path in [outside.path, fifo.path, "/dev/null"] {
            XCTAssertEqual(HeldOutRun.templatesLocation(path, root: root), .failure(.init(message: message)), path)
        }
        let file = outside.appendingPathComponent("heldout-templates.jsonl")
        try Data("x\n".utf8).write(to: file)
        XCTAssertEqual(try HeldOutRun.templatesLocation(file.path, root: root).get().path,
                       HeldOutRun.canonicalPath(file.path))
    }

    /// Real git, not mocked, on temporary repositories this test creates; it never runs git in the project's
    /// repository. The opt-in run's git runner gives git only PATH and HOME, so an inherited GIT_DIR, GIT_WORK_TREE,
    /// GIT_INDEX_FILE or GIT_CONFIG_PARAMETERS pointing at a clean decoy repository cannot make a dirty tree look
    /// clean, and the status lists every untracked file.
    func testTheGitRunnerIgnoresInheritedGitVariables() throws {
        let manager = FileManager.default
        let home = temporary.appendingPathComponent("home", isDirectory: true)
        let target = temporary.appendingPathComponent("target", isDirectory: true)
        let decoy = temporary.appendingPathComponent("decoy", isDirectory: true)
        for folder in [home, target, decoy] {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        let path = ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin"
        let targetHead = try makeRepository(target, home: home, path: path, message: "target")
        let decoyHead = try makeRepository(decoy, home: home, path: path, message: "decoy")
        XCTAssertNotEqual(targetHead, decoyHead)
        let nested = target.appendingPathComponent("notes/deeper", isDirectory: true)
        try manager.createDirectory(at: nested, withIntermediateDirectories: true)
        try Data("x\n".utf8).write(to: nested.appendingPathComponent("a.txt"))
        let decoyGit = decoy.appendingPathComponent(".git")
        let inherited = [
            "PATH": path,
            "HOME": home.path,
            "GIT_DIR": decoyGit.path,
            "GIT_WORK_TREE": decoy.path,
            "GIT_INDEX_FILE": decoyGit.appendingPathComponent("index").path,
            "GIT_CONFIG_PARAMETERS": "'status.showuntrackedfiles'='no'",
            "NEXUS_UNRELATED": "1"
        ]
        XCTAssertEqual(HeldOutRunTests.gitEnvironment(inherited), ["PATH": path, "HOME": home.path])
        XCTAssertEqual(HeldOutRun.GitQuery.statusPorcelain.arguments,
                       ["-c", "status.showUntrackedFiles=all", "status", "--porcelain", "--untracked-files=all"])
        XCTAssertEqual(HeldOutRun.GitQuery.head.arguments, ["rev-parse", "HEAD"])
        let status = HeldOutRunTests.git(.statusPorcelain, root: target, inherited: inherited)
        XCTAssertEqual(status, "?? notes/deeper/a.txt\n")
        XCTAssertEqual(HeldOutRunTests.git(.head, root: target, inherited: inherited), targetHead + "\n")
        // The decoy is clean: had the inherited variables reached git, the dirty target would have looked clean.
        XCTAssertEqual(HeldOutRunTests.git(.statusPorcelain, root: decoy, inherited: inherited), "")
    }

    // MARK: - Helpers

    private struct GitFailed: Error {
        let arguments: [String]
    }

    /// Creates a git repository in the temporary `folder` with one empty commit, with `home` as HOME and no system
    /// configuration, and returns the commit.
    private func makeRepository(_ folder: URL, home: URL, path: String, message: String) throws -> String {
        func git(_ arguments: [String]) throws -> String {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
            process.arguments = ["-C", folder.path] + arguments
            process.environment = ["PATH": path, "HOME": home.path, "GIT_CONFIG_NOSYSTEM": "1"]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else {
                throw GitFailed(arguments: arguments)
            }
            return String(decoding: data, as: UTF8.self)
        }
        _ = try git(["init", "-q"])
        let identity = ["-c", "user.name=Test", "-c", "user.email=test@example.invalid", "-c", "commit.gpgsign=false"]
        _ = try git(identity + ["commit", "-q", "--allow-empty", "-m", message])
        let head = try git(["rev-parse", "HEAD"])
        return head.trimmingCharacters(in: .newlines)
    }

    /// Mocked: every path through the fake redactor, which masks every span except in `Synthetic.exposed`.
    private static func fakeScore(_ corpus: HarnessCorpus) -> [HeldOutPathRun] {
        let redactor = fakeRedactor(corpus)
        return HeldOutScoring.scoreAll(corpus) { _ in redactor }
    }

    /// Mocked, not the app's redaction: each item's output by its text, with every span masked, except the items of
    /// the exposed templates, which are left as they are.
    private static func fakeRedactor(_ corpus: HarnessCorpus) -> (String) -> String {
        var outputs: [ScalarString: String] = [:]
        for entry in corpus.items where !Synthetic.exposed.contains(entry.templateID) {
            let item = entry.corpusItem
            let edits = item.spans.indices.map { FakeEdit.mask(span: $0) }
            outputs[ScalarString(item.text)] = HarnessFixtures.output(item, edits)
        }
        return { text in outputs[ScalarString(text)] ?? text }
    }

    /// A temporary stand-in repository root holding `developmentLines` as its development templates and a one-line
    /// project-source fixture, at their fixed places, for `HeldOutRun.publicDocuments`.
    private func makePublicRoot(_ developmentLines: [String]) throws -> URL {
        let root = temporary.appendingPathComponent("public-root-" + UUID().uuidString, isDirectory: true)
        let templatesURL = root.appendingPathComponent(HeldOutRunTests.developmentTemplatesPath)
        let fixtureURL = root.appendingPathComponent(Fixture.relativePath)
        for folder in [templatesURL, fixtureURL].map({ $0.deletingLastPathComponent() }) {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try Data(Self.text(developmentLines).utf8).write(to: templatesURL)
        try Data("let total = items.count\n".utf8).write(to: fixtureURL)
        return root
    }

    private func makeSetup(
        heldOutLines: [String] = Synthetic.lines,
        recordedHash: String? = nil,
        recordedSkipped: String? = nil
    ) throws -> Setup {
        let folder = temporary.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let root = folder.appendingPathComponent("repo", isDirectory: true)
        let outside = folder.appendingPathComponent("private", isDirectory: true)
        let runLog = root.appendingPathComponent(HeldOutLog.relativePath)
        try FileManager.default.createDirectory(at: runLog.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        let developmentData = Data(Self.text(Synthetic.developmentLines).utf8)
        let development = root.appendingPathComponent("dev-templates.jsonl")
        try developmentData.write(to: development)
        let heldOutData = Data(Self.text(heldOutLines).utf8)
        let templates = outside.appendingPathComponent("heldout-templates.jsonl")
        try heldOutData.write(to: templates)
        let developmentFile = TemplateFile.read(developmentData, split: .development)
        XCTAssertEqual(developmentFile.errors, [])
        let file = TemplateFile.read(heldOutData, split: .heldOut)
        let generated = CorpusGenerator.generate(
            file,
            split: .heldOut,
            seed: Synthetic.seed,
            development: developmentFile.templates,
            fixture: .none
        )
        let hash = recordedHash ?? generated.hash ?? Self.otherHash
        let skipped = recordedSkipped ?? "\(generated.report.skippedForOverlap.count)"
        try Data(Self.text(Self.logLines(hash: hash, skipped: skipped, rows: [])).utf8).write(to: runLog)
        return Setup(
            root: root,
            runLog: runLog,
            development: development,
            templatesPath: templates.path,
            file: file,
            generated: generated
        )
    }

    private func environment(
        _ setup: Setup,
        printer: Printer,
        today: String = HeldOutTests.today,
        status: String? = "",
        head: String? = HeldOutTests.commit + "\n",
        /// nil uses the setup's file; `.some(nil)` leaves NEXUS_BENCH_HELDOUT_TEMPLATES unset.
        templatesPath: String?? = nil,
        /// nil uses `HeldOutLog.append`.
        append: HeldOutRun.Appender? = nil,
        score: @escaping (HarnessCorpus) throws -> [HeldOutPathRun] = HeldOutTests.fakeScore,
        /// nil keeps the environment's default, no public document.
        publicDocuments: ((String, String) -> [String]?)? = nil
    ) -> HeldOutRun.Environment {
        var made = HeldOutRun.Environment(
            repositoryRoot: setup.root,
            runLog: setup.runLog,
            developmentTemplates: setup.development,
            heldOutTemplatesPath: templatesPath ?? setup.templatesPath,
            git: { query in
                switch query {
                case .statusPorcelain:
                    return status
                case .head:
                    return head
                }
            },
            today: { today },
            score: score,
            output: { printer.outputs.append($0) }
        )
        if let append {
            made.append = append
        }
        if let publicDocuments {
            made.publicDocuments = publicDocuments
        }
        return made
    }

    /// The status cell, the last, of every data row of the claim tables in `lines`.
    private func statusCells(_ lines: [String]) -> [String] {
        let rows = lines.filter { line in
            line.hasPrefix("| ") && !line.hasPrefix("| Category |") && !line.hasPrefix("| --- |")
        }
        return rows.compactMap { row in
            guard row.hasSuffix(" |") else {
                return nil
            }
            return row.dropLast(2).components(separatedBy: " | ").last
        }
    }

    /// The lines from `heading` up to the next `## ` heading.
    private func section(_ lines: [String], _ heading: String) -> [String] {
        guard let start = lines.firstIndex(of: heading) else {
            XCTFail("no heading \(heading)")
            return []
        }
        let end = lines[(start + 1)...].firstIndex { $0.hasPrefix("## ") } ?? lines.endIndex
        return Array(lines[start..<end])
    }

    private func assertEveryHeadingCarries(_ label: String, _ documents: [String], line: UInt = #line) {
        for document in documents {
            for text in document.components(separatedBy: "\n") where text.hasPrefix("#") {
                XCTAssertTrue(text.hasSuffix(label), text, line: line)
            }
        }
    }

    private func assertParseError(_ text: String, line expected: Int, file: StaticString = #filePath,
                                  line: UInt = #line) {
        XCTAssertThrowsError(try HeldOutLog.parse(Data(text.utf8)), file: file, line: line) { error in
            XCTAssertEqual(error as? HeldOutLog.ParseError, HeldOutLog.ParseError(line: expected), file: file,
                           line: line)
            XCTAssertEqual("\(error)", "the run log does not parse at line \(expected)", file: file, line: line)
        }
    }
}
