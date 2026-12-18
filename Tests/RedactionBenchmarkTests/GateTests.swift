// Copyright (c) 2026 Vineet Bhatt
// Tests of the regression gate's records, baseline file, approvals file, comparison and write mode, and of the
// privacy rule for everything the harness prints (harness step 4). Mocked: fake redactors, not the app's. The corpus
// is real (the real generator on HarnessTestSupport.swift's templates) and the scoring is the real code; only the
// redactors are fakes, so no outcome here says anything about the app's redaction.

import XCTest

final class GateTests: XCTestCase {
    private typealias F = HarnessFixtures

    /// A corpus hash that is not the test corpus's, for a new corpus version.
    private static let otherHash = String(repeating: "ab", count: 32)

    // MARK: - Helpers

    /// The gate records of the three gated paths, each scored with the redactor `redactor(path)` gives.
    private func run(
        _ corpus: HarnessCorpus,
        version: Int = 1,
        hash: String? = nil,
        _ redactor: (HarnessPath) -> (String) -> String
    ) -> GateBaseline {
        let scored = HarnessPath.gated.map { path in
            (path: path, items: Harness.score(corpus, path: path, redactor: redactor(path)))
        }
        return GateBaseline.make(corpusVersion: version, corpusHash: hash ?? corpus.hash, scored: scored)
    }

    /// The gated paths' records with one targeted fake redactor on every path.
    private func run(_ corpus: HarnessCorpus, _ edits: [String: [FakeEdit]]) -> GateBaseline {
        let redactor = F.targeted(corpus, edits)
        return run(corpus) { _ in redactor }
    }

    /// The baseline with each path's records changed, and optionally another corpus version and hash.
    private func editing(
        _ baseline: GateBaseline,
        version: Int? = nil,
        hash: String? = nil,
        _ change: (HarnessPath, inout [GateRecord]) -> Void
    ) -> GateBaseline {
        let paths = baseline.paths.map { pathRecords -> GateBaseline.PathRecords in
            var records = pathRecords.records
            change(pathRecords.path, &records)
            return GateBaseline.PathRecords(path: pathRecords.path, records: records)
        }
        return GateBaseline(
            protocolVersion: baseline.protocolVersion,
            corpusVersion: version ?? baseline.corpusVersion,
            corpusHash: hash ?? baseline.corpusHash,
            paths: paths
        )
    }

    private func failingLines(_ result: GateResult, _ path: HarnessPath) -> [String] {
        result.failing.filter { $0.path == path }.map(\.line)
    }

    private func lines(_ result: GateResult, _ verdict: GateEntry.Verdict, _ path: HarnessPath) -> [String] {
        result.entries(verdict).filter { $0.path == path }.map(\.line)
    }

    private func remove(_ records: inout [GateRecord], _ itemID: String, _ spanIndex: Int?) {
        records.removeAll { $0.itemID == itemID && $0.spanIndex == spanIndex }
    }

    private let tokenBare = "TOK-GITHUB-CLASSIC/bare-log"

    // MARK: - Records

    func testRecordsListEverySecretSpanOrdinaryItemPolicyItemAndPolicySpanInItemOrder() throws {
        let corpus = try F.corpus()
        let items = Harness.score(corpus, path: .text, redactor: F.targeted(corpus, F.reportEdits))
        let records = GateRecord.records(items)
        XCTAssertEqual(records.filter { $0.kind == .secretSpan }.count, 36)
        XCTAssertEqual(records.filter { $0.kind == .ordinaryItem }.count, 14)
        XCTAssertEqual(records.filter { $0.kind == .policyItem }.count, 12)
        XCTAssertEqual(records.filter { $0.kind == .policySpan }.count, 12)
        let lines = records.map(\.line)
        XCTAssertEqual(lines.first, "S \(tokenBare)#1 0 TOK-GITHUB-CLASSIC masked")
        XCTAssertTrue(lines.contains("S \(tokenBare)#4 0 TOK-GITHUB-CLASSIC partly"))
        XCTAssertTrue(lines.contains("S \(tokenBare)#5 0 TOK-GITHUB-CLASSIC partly"))
        XCTAssertTrue(lines.contains("S \(tokenBare)#6 0 TOK-GITHUB-CLASSIC exposed"))
        let email = try XCTUnwrap(lines.firstIndex(of: "S CRED-EMAIL-PASSWORD/chat#1 0 PII-EMAIL exposed"))
        XCTAssertEqual(lines[email + 1], "S CRED-EMAIL-PASSWORD/chat#1 1 CRED-EMAIL-PASSWORD masked")
        XCTAssertTrue(lines.contains("S GAP-ID-SSN/sql#1 0 GAP-ID-SSN masked"))
        XCTAssertTrue(lines.contains("O ORD-ID/get-pk#1 altered"))
        XCTAssertTrue(lines.contains("O ORD-ID/get-pk#2 kept"))
        let phone = try XCTUnwrap(lines.firstIndex(of: "P POL-EXAMPLE-PHONE/docs#1 kept"))
        XCTAssertEqual(lines[phone + 1], "Q POL-EXAMPLE-PHONE/docs#1 0 PII-PHONE-INTL exposed")
        let card = try XCTUnwrap(lines.firstIndex(of: "P POL-CARD-ROW-LIKE/table#1 altered"))
        XCTAssertEqual(lines[card + 1], "Q POL-CARD-ROW-LIKE/table#1 0 POL-CARD-ROW-LIKE masked")
        XCTAssertEqual(Array(lines.suffix(2)), ["O SRC-FIXTURE#1 kept", "O SRC-FIXTURE#2 kept"])
        // Item order of the corpus: each item's records are together, and the items come in corpus order.
        var order: [String] = []
        for record in records where order.last != record.itemID {
            order.append(record.itemID)
        }
        XCTAssertEqual(order, corpus.items.map(\.corpusItem.id))
    }

    // MARK: - The baseline file

    func testTheBaselineFileRoundTrips() throws {
        let corpus = try F.corpus()
        let targeted = F.targeted(corpus, F.reportEdits)
        let baseline = run(corpus) { path in path == .text ? targeted : F.identity }
        let text = GateBaseline.render(baseline)
        XCTAssertEqual(try GateBaseline.parse(text), baseline)
        XCTAssertEqual(GateBaseline.render(try GateBaseline.parse(text)), text)
        XCTAssertTrue(text.hasSuffix("\n"))
        XCTAssertFalse(text.unicodeScalars.contains("\r"))
        let lines = text.split(separator: "\n").map(String.init).filter { !$0.hasPrefix("#") }
        let protocolLine = "protocol \(GateBaseline.currentProtocol)"
        XCTAssertEqual(Array(lines.prefix(3)), [protocolLine, "corpus 1 \(corpus.hash)", "path text"])
        let pathLines = lines.filter { $0.hasPrefix("path ") }
        XCTAssertEqual(pathLines, ["path text", "path promptRedact", "path transcriptExcerpt"])
        XCTAssertEqual(lines.count, 2 + 3 + 3 * 74)
        // Without its final line break the file reads the same.
        XCTAssertEqual(try GateBaseline.parse(String(text.dropLast())), baseline)
        // `make` puts the paths in gated order whatever order it is given.
        let scored = HarnessPath.gated.reversed().map { path in
            (path: path, items: Harness.score(corpus, path: path, redactor: path == .text ? targeted : F.identity))
        }
        XCTAssertEqual(GateBaseline.make(corpusVersion: 1, corpusHash: corpus.hash, scored: scored), baseline)
    }

    private static let fileHash = String(repeating: "0", count: 62) + "ab"

    private static let validLines = [
        "# a comment",
        "protocol 1",
        "corpus 1 \(fileHash)",
        "path text",
        "S TOK-OPENAI/x#1 0 TOK-OPENAI masked",
        "O ORD-ID/y#1 kept",
        "path promptRedact",
        "P POL-EXAMPLE-PHONE/z#1 kept",
        "Q POL-EXAMPLE-PHONE/z#1 0 PII-PHONE-INTL exposed"
    ]

    func testParseReadsAValidFile() throws {
        let baseline = try GateBaseline.parse(Self.validLines.joined(separator: "\n") + "\n")
        XCTAssertEqual(baseline.protocolVersion, 1)
        XCTAssertEqual(baseline.corpusVersion, 1)
        XCTAssertEqual(baseline.corpusHash, Self.fileHash)
        XCTAssertEqual(baseline.paths.map(\.path), [.text, .promptRedact])
        XCTAssertEqual(baseline.paths[0].records.map(\.line),
                       ["S TOK-OPENAI/x#1 0 TOK-OPENAI masked", "O ORD-ID/y#1 kept"])
        XCTAssertEqual(baseline.paths[1].records.map(\.line), Array(Self.validLines.suffix(2)))
        XCTAssertEqual(baseline.paths[1].records[1].templateCategory, "POL-EXAMPLE-PHONE")
    }

    func testParseRejectsAMalformedLineByItsNumberOnly() {
        // (line number, replacement); every case is malformed on that line.
        let cases: [(line: Int, text: String)] = [
            (5, "S TOK-OPENAI/x#1 0 TOK-OPENAI kept"),
            (5, "S TOK-OPENAI/x#1 01 TOK-OPENAI masked"),
            (5, "S TOK-OPENAI/x#1 -1 TOK-OPENAI masked"),
            (5, "S TOK-OPENAI/x#1 0 tok-openai masked"),
            (5, "S TOK-OPENAI/x#1 0 TOK-OPENAI masked extra"),
            (5, "S TOK-OPENAI/x#1  0 TOK-OPENAI masked"),
            (5, "S TOK-OPENAI/x#0 0 TOK-OPENAI masked"),
            (5, "S TOK-OPENAI/x 0 TOK-OPENAI masked"),
            (5, "S TOK-OPENAI/x y#1 0 TOK-OPENAI masked"),
            (5, "S tok/x#1 0 TOK-OPENAI masked"),
            (5, "S TOK-OPENAI/x#1 0 TOK-OPENAI Masked"),
            (5, "X TOK-OPENAI/x#1 0 TOK-OPENAI masked"),
            (5, "S SRC-FIXTURE#1x 0 TOK-OPENAI masked"),
            // Categories that are not registered, in a span's field or an item ID's prefix.
            (5, "S TOK-A/x#1 0 TOK-OPENAI masked"),
            (5, "S TOK-OPENAI/x#1 0 TOK-A masked"),
            (5, "S TOK-OPENAI/x#1 0 OTHER-NAME-UNLISTED masked"),
            (5, "S TOK-OPENAI/x#1 0 TO\u{212A}-OPENAI masked"),
            (5, "S SRC-FIXTURE/x#1 0 TOK-OPENAI masked"),
            (6, "O ORD-MADE-UP/y#1 kept"),
            (6, "O ORD-ID/y#1 masked"),
            (6, "O ORD-ID/y#1 0 ORD-ID kept"),
            (6, "S TOK-OPENAI/x#1 0 TOK-OPENAI exposed"),
            (6, ""),
            (6, "O ORD-ID/y#1 kept\r"),
            (6, " O ORD-ID/y#1 kept"),
            (6, "O ORD-ID#1 kept"),
            (7, "path screenToPrompt"),
            (7, "path text"),
            (7, "path Text"),
            (7, "path"),
            (4, "S TOK-OPENAI/x#1 0 TOK-OPENAI masked"),
            (4, "path screenToPrompt"),
            (1, "# a comment\r"),
            (2, "protocol 0"),
            (2, "protocol x"),
            (2, "corpus 1 \(Self.fileHash)"),
            (3, "corpus 1 \(Self.fileHash.uppercased())"),
            (3, "corpus 0 \(Self.fileHash)"),
            (3, "corpus 1 abc"),
            (8, "protocol 1")
        ]
        for testCase in cases {
            var lines = Self.validLines
            lines[testCase.line - 1] = testCase.text
            let text = lines.joined(separator: "\n") + "\n"
            XCTAssertThrowsError(try GateBaseline.parse(text), "line \(testCase.line): \(testCase.text)") { error in
                XCTAssertEqual(error as? GateFileError, .malformedLine(testCase.line), testCase.text)
                XCTAssertEqual("\(error)", "line \(testCase.line) is malformed")
            }
        }
        // Paths out of their gated order.
        var swapped = Self.validLines
        swapped[3] = "path promptRedact"
        swapped[6] = "path text"
        XCTAssertThrowsError(try GateBaseline.parse(swapped.joined(separator: "\n"))) { error in
            XCTAssertEqual(error as? GateFileError, .malformedLine(7))
        }
        for text in ["", "# only a comment\n", "protocol 1\n"] {
            XCTAssertThrowsError(try GateBaseline.parse(text)) { error in
                XCTAssertEqual(error as? GateFileError, .missingHeader)
            }
        }
    }

    func testRecordsAcceptOnlyRegisteredCategories() throws {
        let lines = [
            "protocol 1",
            "corpus 1 \(Self.fileHash)",
            "path text",
            "S OTHER/held-out#1 0 OTHER exposed",
            "S CRED-EMAIL-PASSWORD/chat#1 0 PII-EMAIL exposed",
            "O SRC-FIXTURE#3 kept",
            "Q POL-CARD-ROW-LIKE/table#2 0 POL-CARD-ROW-LIKE masked"
        ]
        let baseline = try GateBaseline.parse(lines.joined(separator: "\n"))
        XCTAssertEqual(baseline.paths.first?.records.map(\.line), Array(lines.suffix(4)))
        for category in ["TOK-OPENAI", "GAP-ID-SSN", "ORD-ID", "POL-EXAMPLE-EMAIL", "OTHER", "SRC-FIXTURE"] {
            XCTAssertTrue(GateText.isRegisteredCategory(category), category)
        }
        for category in ["TOK-A", "OTHER-CARD-CVV", "tok-openai", "TO\u{212A}-OPENAI", "", "TOK-OPENAI "] {
            XCTAssertFalse(GateText.isRegisteredCategory(category), category)
        }
        XCTAssertTrue(GateText.isItemID("SRC-FIXTURE#1"))
        XCTAssertTrue(GateText.isItemID("OTHER/x#1"))
        XCTAssertFalse(GateText.isItemID("SRC-FIXTURE/x#1"))
        XCTAssertFalse(GateText.isItemID("TOK-A/x#1"))
        XCTAssertFalse(GateText.isItemID("OTHER-CARD-CVV/x#1"))
    }

    // MARK: - The approvals file

    func testApprovalsAreReadWithTheirTransitionsAndReasons() throws {
        let text = [
            "# approved by the owner",
            "",
            "2026-12-16 text TOK-OPENAI/x#1 0 masked->partly the owner accepts a partial mask for now",
            "2026-12-17 transcriptExcerpt ORD-ID/y#2 item kept->altered a trim change",
            "2026-12-18 promptRedact POL-EXAMPLE-PHONE/z#3 0 masked->removed template rewritten",
            "2026-12-18 text SRC-FIXTURE#2 item kept->removed fixture line dropped"
        ].joined(separator: "\n")
        let approvals = try GateApprovals.parse(text)
        XCTAssertEqual(approvals, [
            GateApproval(date: "2026-12-16", path: .text, itemID: "TOK-OPENAI/x#1", spanIndex: 0, from: .masked,
                         to: .partly, reason: "the owner accepts a partial mask for now"),
            GateApproval(date: "2026-12-17", path: .transcriptExcerpt, itemID: "ORD-ID/y#2", spanIndex: nil,
                         from: .kept, to: .altered, reason: "a trim change"),
            GateApproval(date: "2026-12-18", path: .promptRedact, itemID: "POL-EXAMPLE-PHONE/z#3", spanIndex: 0,
                         from: .masked, to: nil, reason: "template rewritten"),
            GateApproval(date: "2026-12-18", path: .text, itemID: "SRC-FIXTURE#2", spanIndex: nil, from: .kept,
                         to: nil, reason: "fixture line dropped")
        ])
        XCTAssertEqual(approvals.map(\.reference), [
            "text TOK-OPENAI/x#1 0 masked->partly",
            "transcriptExcerpt ORD-ID/y#2 item kept->altered",
            "promptRedact POL-EXAMPLE-PHONE/z#3 0 masked->removed",
            "text SRC-FIXTURE#2 item kept->removed"
        ])
    }

    func testApprovalsRejectALineWithoutAReasonOrWithABadField() {
        let id = "TOK-OPENAI/x#1"
        let bad = [
            "2026-12-16 text \(id) 0 masked->partly",
            "2026-12-16 text \(id) 0 masked->partly ",
            "2026-12-16 text \(id) 0 masked->partly    ",
            "2026-13-01 text \(id) 0 masked->partly reason",
            "2026-1-01 text \(id) 0 masked->partly reason",
            "2026-12-16 screenToPrompt \(id) 0 masked->partly reason",
            "2026-12-16 ocr \(id) 0 masked->partly reason",
            "2026-12-16 text TOK-OPENAI/x 0 masked->partly reason",
            "2026-12-16 text TOK-A/x#1 0 masked->partly reason",
            "2026-12-16 text SRC-FIXTURE/x#1 item kept->altered reason",
            "2026-12-16 text \(id) one masked->partly reason",
            "2026-12-16 text \(id) 0 masked->partly reason\r",
            "# a comment\r",
            "2026-12-16  text \(id) 0 masked->partly reason",
            // The transition: missing, malformed, from and to equal, or of the wrong kind for the position.
            "2026-12-16 text \(id) 0 the reason only",
            "2026-12-16 text \(id) 0 masked-partly reason",
            "2026-12-16 text \(id) 0 masked-> reason",
            "2026-12-16 text \(id) 0 ->partly reason",
            "2026-12-16 text \(id) 0 masked->masked reason",
            "2026-12-16 text \(id) 0 masked->partly->exposed reason",
            "2026-12-16 text \(id) 0 Masked->partly reason",
            "2026-12-16 text \(id) 0 masked\u{2192}partly reason",
            "2026-12-16 text \(id) 0 removed->masked reason",
            "2026-12-16 text \(id) 0 masked->kept reason",
            "2026-12-16 text \(id) 0 kept->altered reason",
            "2026-12-16 text ORD-ID/y#1 item masked->exposed reason",
            "2026-12-16 text ORD-ID/y#1 item kept->partly reason"
        ]
        for line in bad {
            XCTAssertThrowsError(try GateApprovals.parse("# approvals\n" + line + "\n"), line) { error in
                XCTAssertEqual(error as? GateFileError, .malformedLine(2), line)
            }
        }
    }

    // MARK: - The gate's rules

    func testASecretSpanThatGetsWorseFailsInEveryCategoryKnownGapsIncluded() throws {
        let corpus = try F.corpus()
        let before = run(corpus, [
            "\(tokenBare)#1": [.mask(span: 0)],
            "\(tokenBare)#2": [.keepFirstFour(span: 0)],
            "GAP-ID-SSN/sql#1": [.mask(span: 0)]
        ])
        let after = run(corpus, ["\(tokenBare)#1": [.keepFirstFour(span: 0)]])
        let result = Gate.compare(baseline: before, current: after, approvals: [])
        XCTAssertFalse(result.passes)
        XCTAssertEqual(result.errors, [])
        for path in HarnessPath.gated {
            XCTAssertEqual(failingLines(result, path), [
                "\(path.name) \(tokenBare)#1 0 TOK-GITHUB-CLASSIC masked -> partly",
                "\(path.name) \(tokenBare)#2 0 TOK-GITHUB-CLASSIC partly -> exposed",
                "\(path.name) GAP-ID-SSN/sql#1 0 GAP-ID-SSN masked -> exposed"
            ])
        }
        XCTAssertEqual(result.entries(.improvement).count, 0)
    }

    func testASecretSpanThatGetsBetterIsAnImprovementAndPasses() throws {
        let corpus = try F.corpus()
        let before = run(corpus, ["\(tokenBare)#2": [.keepFirstFour(span: 0)]])
        let after = run(corpus, [
            "\(tokenBare)#1": [.mask(span: 0)],
            "\(tokenBare)#2": [.mask(span: 0)],
            "GAP-ID-SSN/sql#1": [.keepFirstFour(span: 0)]
        ])
        let result = Gate.compare(baseline: before, current: after, approvals: [])
        XCTAssertTrue(result.passes)
        XCTAssertNil(result.failureMessage)
        XCTAssertEqual(lines(result, .improvement, .text), [
            "text \(tokenBare)#1 0 TOK-GITHUB-CLASSIC exposed -> masked",
            "text \(tokenBare)#2 0 TOK-GITHUB-CLASSIC partly -> masked",
            "text GAP-ID-SSN/sql#1 0 GAP-ID-SSN exposed -> partly"
        ])
        XCTAssertEqual(result.entries(.improvement).count, 9)
        XCTAssertTrue(result.summary.contains("Improvements (9): text \(tokenBare)#1 0, text \(tokenBare)#2 0, "))
    }

    func testAKeptOrdinaryItemThatIsAlteredFailsAndTheReverseImproves() throws {
        let corpus = try F.corpus()
        let kept = run(corpus, [:])
        let altered = run(corpus, ["ORD-ID/get-pk#2": [.append("x")], "SRC-FIXTURE#1": [.append("x")]])
        let worse = Gate.compare(baseline: kept, current: altered, approvals: [])
        XCTAssertFalse(worse.passes)
        for path in HarnessPath.gated {
            XCTAssertEqual(failingLines(worse, path), [
                "\(path.name) ORD-ID/get-pk#2 item ORD-ID kept -> altered",
                "\(path.name) SRC-FIXTURE#1 item SRC-FIXTURE kept -> altered"
            ])
        }
        let better = Gate.compare(baseline: altered, current: kept, approvals: [])
        XCTAssertTrue(better.passes)
        XCTAssertEqual(lines(better, .improvement, .promptRedact), [
            "promptRedact ORD-ID/get-pk#2 item ORD-ID altered -> kept",
            "promptRedact SRC-FIXTURE#1 item SRC-FIXTURE altered -> kept"
        ])
    }

    func testAPolicyExampleItemIsGatedOnTheTextPathOnly() throws {
        let corpus = try F.corpus()
        let kept = run(corpus, [:])
        let altered = run(corpus, ["POL-EXAMPLE-PHONE/docs#1": [.append(" x")]])
        let worse = Gate.compare(baseline: kept, current: altered, approvals: [])
        XCTAssertFalse(worse.passes)
        XCTAssertEqual(failingLines(worse, .text),
                       ["text POL-EXAMPLE-PHONE/docs#1 item POL-EXAMPLE-PHONE kept -> altered"])
        for path in [HarnessPath.promptRedact, .transcriptExcerpt] {
            XCTAssertEqual(failingLines(worse, path), [])
            XCTAssertEqual(lines(worse, .notGated, path),
                           ["\(path.name) POL-EXAMPLE-PHONE/docs#1 item POL-EXAMPLE-PHONE kept -> altered"])
        }
        let better = Gate.compare(baseline: altered, current: kept, approvals: [])
        XCTAssertTrue(better.passes)
        XCTAssertEqual(lines(better, .improvement, .text),
                       ["text POL-EXAMPLE-PHONE/docs#1 item POL-EXAMPLE-PHONE altered -> kept"])
    }

    func testAPolicyExampleSpanIsGatedOnThePromptPathsOnly() throws {
        let corpus = try F.corpus()
        let masking = F.targeted(corpus, ["POL-EXAMPLE-PHONE/docs#1": [.mask(span: 0)]])
        let masked = run(corpus) { _ in masking }
        let exposed = run(corpus, [:])
        let worse = Gate.compare(baseline: masked, current: exposed, approvals: [])
        XCTAssertFalse(worse.passes)
        for path in [HarnessPath.promptRedact, .transcriptExcerpt] {
            XCTAssertEqual(failingLines(worse, path),
                           ["\(path.name) POL-EXAMPLE-PHONE/docs#1 0 PII-PHONE-INTL masked -> exposed"])
        }
        // On the text path the span is not gated, and the item, now kept, improved.
        XCTAssertEqual(failingLines(worse, .text), [])
        XCTAssertEqual(lines(worse, .notGated, .text),
                       ["text POL-EXAMPLE-PHONE/docs#1 0 PII-PHONE-INTL masked -> exposed"])
        XCTAssertEqual(lines(worse, .improvement, .text),
                       ["text POL-EXAMPLE-PHONE/docs#1 item POL-EXAMPLE-PHONE altered -> kept"])
        // Masking it again on the prompt paths only is an improvement there and fails nothing.
        let promptMasked = run(corpus) { path in path == .text ? F.identity : masking }
        let better = Gate.compare(baseline: exposed, current: promptMasked, approvals: [])
        XCTAssertTrue(better.passes)
        XCTAssertEqual(lines(better, .improvement, .transcriptExcerpt),
                       ["transcriptExcerpt POL-EXAMPLE-PHONE/docs#1 0 PII-PHONE-INTL exposed -> masked"])
    }

    func testCardRowLikeRecordsAreComparedAndListedButNeverFail() throws {
        let corpus = try F.corpus()
        let exposed = run(corpus, [:])
        let masked = run(corpus, [
            "POL-CARD-ROW-LIKE/table#1": [.mask(span: 0)],
            "POL-CARD-ROW-LIKE/table#2": [.keepFirstFour(span: 0)]
        ])
        for (before, after) in [(exposed, masked), (masked, exposed)] {
            let result = Gate.compare(baseline: before, current: after, approvals: [])
            XCTAssertTrue(result.passes, result.failureMessage ?? "")
            XCTAssertEqual(result.entries(.notGated).count, 12)
            XCTAssertEqual(result.entries.count, 12)
            XCTAssertTrue(result.entries.allSatisfy { $0.itemID.hasPrefix("POL-CARD-ROW-LIKE/") })
        }
        let result = Gate.compare(baseline: masked, current: exposed, approvals: [])
        XCTAssertEqual(lines(result, .notGated, .promptRedact), [
            "promptRedact POL-CARD-ROW-LIKE/table#1 item POL-CARD-ROW-LIKE altered -> kept",
            "promptRedact POL-CARD-ROW-LIKE/table#1 0 POL-CARD-ROW-LIKE masked -> exposed",
            "promptRedact POL-CARD-ROW-LIKE/table#2 item POL-CARD-ROW-LIKE altered -> kept",
            "promptRedact POL-CARD-ROW-LIKE/table#2 0 POL-CARD-ROW-LIKE partly -> exposed"
        ])
        XCTAssertTrue(result.summary.contains("Changes not gated (12): text POL-CARD-ROW-LIKE/table#1 item, "))
    }

    func testOneRecordBetterAndAnotherWorseStillFailsOnTheWorseOne() throws {
        let corpus = try F.corpus()
        let before = run(corpus, ["\(tokenBare)#1": [.mask(span: 0)]])
        let after = run(corpus, ["\(tokenBare)#2": [.mask(span: 0)]])
        let result = Gate.compare(baseline: before, current: after, approvals: [])
        XCTAssertFalse(result.passes)
        // The bare row's masked count is 1 in both.
        XCTAssertEqual(failingLines(result, .text), ["text \(tokenBare)#1 0 TOK-GITHUB-CLASSIC masked -> exposed"])
        XCTAssertEqual(lines(result, .improvement, .text),
                       ["text \(tokenBare)#2 0 TOK-GITHUB-CLASSIC exposed -> masked"])
        XCTAssertEqual(result.failing.count, 3)
    }

    func testTheSameCorpusMustGiveTheSameRecords() throws {
        let corpus = try F.corpus()
        let before = run(corpus, [:])
        let after = editing(before) { path, records in
            switch path {
            case .text:
                self.remove(&records, "\(self.tokenBare)#1", 0)
            case .promptRedact:
                records.append(GateRecord(kind: .ordinaryItem, itemID: "ORD-ID/get-pk#7", spanIndex: nil,
                                          category: nil, state: .kept))
            default:
                let index = records.firstIndex { $0.itemID == "CRED-EMAIL-PASSWORD/chat#1" && $0.spanIndex == 0 }!
                records[index] = GateRecord(kind: .secretSpan, itemID: "CRED-EMAIL-PASSWORD/chat#1", spanIndex: 0,
                                            category: "PII-PHONE-INTL", state: .exposed)
            }
        }
        let approvals = try GateApprovals.parse(
            "2026-12-16 text \(tokenBare)#1 0 exposed->removed cannot excuse an ID error"
        )
        let result = Gate.compare(baseline: before, current: after, approvals: approvals)
        XCTAssertFalse(result.passes)
        XCTAssertEqual(result.entries, [], "the same corpus lists no added or removed record")
        XCTAssertEqual(result.unusedApprovals, approvals)
        XCTAssertEqual(result.errors, [
            "path text: the corpus hash is the same, but 1 records are in only one of the baseline and the run: "
                + "text \(tokenBare)#1 0",
            "path promptRedact: the corpus hash is the same, but 1 records are in only one of the baseline and the "
                + "run: promptRedact ORD-ID/get-pk#7 item",
            "path transcriptExcerpt: the corpus hash is the same, but 1 records changed category: "
                + "transcriptExcerpt CRED-EMAIL-PASSWORD/chat#1 0"
        ])
        let message = try XCTUnwrap(result.failureMessage)
        XCTAssertTrue(message.contains("Errors:\n" + result.errors.joined(separator: "\n")))
    }

    func testANewCorpusVersionComparesTheSharedIDsAndNeedsApprovalToRemoveAMaskedOrKeptRecord() throws {
        let corpus = try F.corpus()
        let before = run(corpus, F.reportEdits)
        let after = editing(before, version: 2, hash: Self.otherHash) { _, records in
            // Masked, exposed, kept, card-like and example-phone records leave; one record is added; one shared
            // record gets worse.
            self.remove(&records, "\(self.tokenBare)#1", 0)
            self.remove(&records, "\(self.tokenBare)#6", 0)
            self.remove(&records, "ORD-ID/get-pk#2", nil)
            self.remove(&records, "POL-CARD-ROW-LIKE/table#1", nil)
            self.remove(&records, "POL-CARD-ROW-LIKE/table#1", 0)
            self.remove(&records, "POL-EXAMPLE-PHONE/docs#1", nil)
            self.remove(&records, "POL-EXAMPLE-PHONE/docs#1", 0)
            let index = records.firstIndex { $0.itemID == "\(self.tokenBare)#2" }!
            records[index] = GateRecord(kind: .secretSpan, itemID: "\(self.tokenBare)#2", spanIndex: 0,
                                        category: "TOK-GITHUB-CLASSIC", state: .exposed)
            records.append(GateRecord(kind: .secretSpan, itemID: "\(self.tokenBare)#7", spanIndex: 0,
                                      category: "TOK-GITHUB-CLASSIC", state: .exposed))
        }
        let result = Gate.compare(baseline: before, current: after, approvals: [])
        XCTAssertFalse(result.passes)
        XCTAssertEqual(result.errors, [])
        XCTAssertEqual(failingLines(result, .text), [
            "text \(tokenBare)#2 0 TOK-GITHUB-CLASSIC masked -> exposed",
            "text \(tokenBare)#1 0 TOK-GITHUB-CLASSIC masked -> removed",
            "text ORD-ID/get-pk#2 item ORD-ID kept -> removed",
            "text POL-EXAMPLE-PHONE/docs#1 item POL-EXAMPLE-PHONE kept -> removed"
        ])
        XCTAssertEqual(failingLines(result, .promptRedact), [
            "promptRedact \(tokenBare)#2 0 TOK-GITHUB-CLASSIC masked -> exposed",
            "promptRedact \(tokenBare)#1 0 TOK-GITHUB-CLASSIC masked -> removed",
            "promptRedact ORD-ID/get-pk#2 item ORD-ID kept -> removed"
        ])
        XCTAssertEqual(lines(result, .removedListed, .text), [
            "text \(tokenBare)#6 0 TOK-GITHUB-CLASSIC exposed -> removed",
            "text POL-EXAMPLE-PHONE/docs#1 0 PII-PHONE-INTL exposed -> removed",
            "text POL-CARD-ROW-LIKE/table#1 item POL-CARD-ROW-LIKE altered -> removed",
            "text POL-CARD-ROW-LIKE/table#1 0 POL-CARD-ROW-LIKE masked -> removed"
        ])
        // On the prompt paths a policy item is not gated, so removing a kept one is listed only.
        XCTAssertTrue(lines(result, .removedListed, .promptRedact)
            .contains("promptRedact POL-EXAMPLE-PHONE/docs#1 item POL-EXAMPLE-PHONE kept -> removed"))
        XCTAssertEqual(lines(result, .added, .transcriptExcerpt),
                       ["transcriptExcerpt \(tokenBare)#7 0 TOK-GITHUB-CLASSIC none -> exposed"])
        XCTAssertTrue(result.summary.contains("New records (3): text \(tokenBare)#7 0, promptRedact \(tokenBare)#7 0, "
                                              + "transcriptExcerpt \(tokenBare)#7 0"))
        // With the owner's approvals for every failing record, the gate passes and lists them as approved.
        var approvalLines: [String] = []
        for path in HarnessPath.gated {
            approvalLines.append("2026-12-16 \(path.name) \(tokenBare)#1 0 masked->removed template rewritten")
            approvalLines.append("2026-12-16 \(path.name) \(tokenBare)#2 0 masked->exposed accepted for now")
            approvalLines.append("2026-12-16 \(path.name) ORD-ID/get-pk#2 item kept->removed template rewritten")
        }
        approvalLines.append("2026-12-16 text POL-EXAMPLE-PHONE/docs#1 item kept->removed template rewritten")
        let approvals = try GateApprovals.parse(approvalLines.joined(separator: "\n"))
        let approved = Gate.compare(baseline: before, current: after, approvals: approvals)
        XCTAssertTrue(approved.passes, approved.failureMessage ?? "")
        XCTAssertEqual(approved.entries(.removedApproved).count, 7)
        XCTAssertEqual(approved.entries(.approvedRegression).count, 3)
        XCTAssertEqual(approved.unusedApprovals, [])
    }

    func testANewCorpusVersionThatRemovesAMaskedPolicyExampleSpanFailsOnThePromptPathsOnly() throws {
        let corpus = try F.corpus()
        let phone = "POL-EXAMPLE-PHONE/docs#1"
        let before = run(corpus, [phone: [.mask(span: 0)], "\(tokenBare)#4": [.keepFirstFour(span: 0)]])
        let after = editing(before, version: 2, hash: Self.otherHash) { _, records in
            self.remove(&records, phone, nil)
            self.remove(&records, phone, 0)
            self.remove(&records, "\(self.tokenBare)#4", 0)
        }
        let result = Gate.compare(baseline: before, current: after, approvals: [])
        XCTAssertFalse(result.passes)
        XCTAssertEqual(result.errors, [])
        // On the text path a policy span is not gated, so its removal is listed only; the item was altered, and the
        // secret span partly exposed, so neither was masked or kept.
        XCTAssertEqual(failingLines(result, .text), [])
        XCTAssertEqual(lines(result, .removedListed, .text), [
            "text \(tokenBare)#4 0 TOK-GITHUB-CLASSIC partly -> removed",
            "text \(phone) item POL-EXAMPLE-PHONE altered -> removed",
            "text \(phone) 0 PII-PHONE-INTL masked -> removed"
        ])
        for path in [HarnessPath.promptRedact, .transcriptExcerpt] {
            XCTAssertEqual(failingLines(result, path), ["\(path.name) \(phone) 0 PII-PHONE-INTL masked -> removed"])
            XCTAssertEqual(lines(result, .removedListed, path), [
                "\(path.name) \(tokenBare)#4 0 TOK-GITHUB-CLASSIC partly -> removed",
                "\(path.name) \(phone) item POL-EXAMPLE-PHONE altered -> removed"
            ])
        }
        // A removal is approved only by `<from>->removed`, from the baseline's state.
        let promptPaths = [HarnessPath.promptRedact, .transcriptExcerpt]
        let wrong = try GateApprovals.parse(promptPaths.flatMap { path in
            [
                "2026-12-16 \(path.name) \(phone) 0 masked->exposed not a removal",
                "2026-12-16 \(path.name) \(phone) 0 partly->removed the wrong baseline state",
                "2026-12-16 \(path.name) \(phone) item kept->removed the item, not the span"
            ]
        }.joined(separator: "\n"))
        let refused = Gate.compare(baseline: before, current: after, approvals: wrong)
        XCTAssertEqual(refused.failing.count, 2)
        XCTAssertEqual(refused.unusedApprovals, wrong)
        let approvals = try GateApprovals.parse(promptPaths.map { path in
            "2026-12-16 \(path.name) \(phone) 0 masked->removed template rewritten"
        }.joined(separator: "\n"))
        let approved = Gate.compare(baseline: before, current: after, approvals: approvals)
        XCTAssertTrue(approved.passes, approved.failureMessage ?? "")
        XCTAssertEqual(approved.unusedApprovals, [])
        XCTAssertEqual(lines(approved, .removedApproved, .promptRedact),
                       ["promptRedact \(phone) 0 PII-PHONE-INTL masked -> removed"])
        XCTAssertEqual(lines(approved, .removedApproved, .transcriptExcerpt),
                       ["transcriptExcerpt \(phone) 0 PII-PHONE-INTL masked -> removed"])
        XCTAssertEqual(approved.entries(.removedListed).count, 7)
        XCTAssertTrue(approved.summary.contains("Approved removals (2): promptRedact \(phone) 0, transcriptExcerpt "
                                                + "\(phone) 0\n"))
    }

    func testTheCorpusVersionTheHashAndTheProtocolMustAgree() throws {
        let corpus = try F.corpus()
        let before = run(corpus, [:])
        let sameHashNewVersion = editing(before, version: 2) { _, _ in }
        let newHashSameVersion = editing(before, hash: Self.otherHash) { _, _ in }
        let current = GateBaseline.currentProtocol
        let newProtocol = GateBaseline(protocolVersion: current + 1, corpusVersion: 1, corpusHash: corpus.hash,
                                       paths: before.paths)
        XCTAssertEqual(Gate.compare(baseline: before, current: sameHashNewVersion, approvals: []).errors,
                       ["the corpus hash is the same, but the corpus version is 1 in the baseline and 2 in the run"])
        XCTAssertEqual(Gate.compare(baseline: before, current: newHashSameVersion, approvals: []).errors,
                       ["the corpus hash differs, but both name corpus version 1"])
        XCTAssertEqual(Gate.compare(baseline: before, current: newProtocol, approvals: []).errors,
                       ["the baseline is for protocol \(current), the run for protocol \(current + 1)"])
        XCTAssertTrue(Gate.compare(baseline: before, current: before, approvals: []).passes)
    }

    func testAMissingPathIsAnError() throws {
        let corpus = try F.corpus()
        let full = run(corpus, [:])
        let partial = GateBaseline(corpusVersion: 1, corpusHash: corpus.hash, paths: Array(full.paths.prefix(2)))
        let missingNow = Gate.compare(baseline: full, current: partial, approvals: [])
        XCTAssertFalse(missingNow.passes)
        XCTAssertEqual(missingNow.errors, ["path transcriptExcerpt is missing from the run"])
        let missingBefore = Gate.compare(baseline: partial, current: full, approvals: [])
        XCTAssertEqual(missingBefore.errors, ["path transcriptExcerpt is missing from the baseline"])
    }

    func testAnApprovedRegressionPassesAndIsListedAndOnlyTheNamedRecordIsApproved() throws {
        let corpus = try F.corpus()
        let before = run(corpus, ["\(tokenBare)#1": [.mask(span: 0)]])
        let after = run(corpus, ["ORD-ID/get-pk#1": [.append(" ")]])
        var approvalLines: [String] = []
        for path in HarnessPath.gated {
            approvalLines.append("2026-12-16 \(path.name) \(tokenBare)#1 0 masked->exposed the owner accepts it")
            approvalLines.append("2026-12-16 \(path.name) ORD-ID/get-pk#1 item kept->altered the owner accepts it")
        }
        let approvals = try GateApprovals.parse(approvalLines.joined(separator: "\n"))
        let result = Gate.compare(baseline: before, current: after, approvals: approvals)
        XCTAssertTrue(result.passes, result.failureMessage ?? "")
        XCTAssertEqual(lines(result, .approvedRegression, .text), [
            "text \(tokenBare)#1 0 TOK-GITHUB-CLASSIC masked -> exposed",
            "text ORD-ID/get-pk#1 item ORD-ID kept -> altered"
        ])
        XCTAssertTrue(result.summary.contains("Approved regressions (6): text \(tokenBare)#1 0, "))
        // An approval for another path, another span or the item does not cover the span on this path.
        let wrong = try GateApprovals.parse([
            "2026-12-16 promptRedact \(tokenBare)#1 0 masked->exposed other path",
            "2026-12-16 text \(tokenBare)#1 1 masked->exposed other span",
            "2026-12-16 text \(tokenBare)#1 item kept->altered the item, not the span",
            "2026-12-16 text \(tokenBare)#2 0 masked->exposed another item"
        ].joined(separator: "\n"))
        let unapproved = Gate.compare(baseline: before, current: after, approvals: wrong)
        XCTAssertEqual(failingLines(unapproved, .text), [
            "text \(tokenBare)#1 0 TOK-GITHUB-CLASSIC masked -> exposed",
            "text ORD-ID/get-pk#1 item ORD-ID kept -> altered"
        ])
        XCTAssertEqual(lines(unapproved, .approvedRegression, .promptRedact),
                       ["promptRedact \(tokenBare)#1 0 TOK-GITHUB-CLASSIC masked -> exposed"])
        // The other three match nothing, so they are listed as unused, never an error.
        XCTAssertEqual(unapproved.unusedApprovals, Array(wrong.dropFirst()))
        XCTAssertEqual(unapproved.errors, [])
    }

    func testAnApprovalCoversOnlyTheTransitionItNames() throws {
        let corpus = try F.corpus()
        let before = run(corpus, ["\(tokenBare)#1": [.mask(span: 0)]])
        let after = run(corpus, [:])
        // The span went from masked to exposed on every path.
        let wrongLines = HarnessPath.gated.flatMap { path in
            [
                "2026-12-16 \(path.name) \(tokenBare)#1 0 masked->partly the wrong current state",
                "2026-12-16 \(path.name) \(tokenBare)#1 0 partly->exposed the wrong baseline state",
                "2026-12-16 \(path.name) \(tokenBare)#1 0 masked->removed a removal, not a regression",
                "2026-12-16 \(path.name) \(tokenBare)#1 0 exposed->masked the reverse"
            ]
        }
        let wrong = try GateApprovals.parse(wrongLines.joined(separator: "\n"))
        let refused = Gate.compare(baseline: before, current: after, approvals: wrong)
        XCTAssertFalse(refused.passes)
        for path in HarnessPath.gated {
            XCTAssertEqual(failingLines(refused, path),
                           ["\(path.name) \(tokenBare)#1 0 TOK-GITHUB-CLASSIC masked -> exposed"])
        }
        XCTAssertEqual(refused.entries(.approvedRegression), [])
        XCTAssertEqual(refused.unusedApprovals, wrong)
        let right = try GateApprovals.parse(HarnessPath.gated.map { path in
            "2026-12-16 \(path.name) \(tokenBare)#1 0 masked->exposed the owner accepts it"
        }.joined(separator: "\n"))
        let approved = Gate.compare(baseline: before, current: after, approvals: wrong + right)
        XCTAssertTrue(approved.passes, approved.failureMessage ?? "")
        XCTAssertEqual(approved.entries(.approvedRegression).count, 3)
        XCTAssertEqual(approved.unusedApprovals, wrong)
    }

    func testAnApprovedRegressionDoesNotCoverALaterFurtherRegressionOfTheSameRecord() throws {
        let corpus = try F.corpus()
        let masked = run(corpus, ["\(tokenBare)#1": [.mask(span: 0)]])
        let partly = run(corpus, ["\(tokenBare)#1": [.keepFirstFour(span: 0)]])
        let exposed = run(corpus, [:])
        let approvals = try GateApprovals.parse(HarnessPath.gated.map { path in
            "2026-12-16 \(path.name) \(tokenBare)#1 0 masked->partly the owner accepts a partial mask"
        }.joined(separator: "\n"))
        // The approved step: write mode records the partly exposed state.
        let first = Gate.compare(baseline: masked, current: partly, approvals: approvals)
        XCTAssertTrue(first.passes, first.failureMessage ?? "")
        XCTAssertEqual(first.unusedApprovals, [])
        let written = try GateBaseline.parse(
            try Gate.updatedBaseline(baseline: masked, current: partly, approvals: approvals)
        )
        XCTAssertEqual(written, partly)
        // The same approval, still in the file, matches nothing against the new baseline, so a further regression
        // of the same span fails, and the approval is listed as unused.
        let second = Gate.compare(baseline: written, current: exposed, approvals: approvals)
        XCTAssertFalse(second.passes)
        for path in HarnessPath.gated {
            XCTAssertEqual(failingLines(second, path),
                           ["\(path.name) \(tokenBare)#1 0 TOK-GITHUB-CLASSIC partly -> exposed"])
        }
        XCTAssertEqual(second.unusedApprovals, approvals)
        let message = try XCTUnwrap(second.failureMessage)
        XCTAssertTrue(message.contains("unused approvals 3, errors 0."))
        XCTAssertTrue(message.hasSuffix("Unused approvals (3): text \(tokenBare)#1 0 masked->partly, promptRedact "
                                        + "\(tokenBare)#1 0 masked->partly, transcriptExcerpt \(tokenBare)#1 0 "
                                        + "masked->partly"))
        XCTAssertThrowsError(try Gate.updatedBaseline(baseline: written, current: exposed, approvals: approvals))
    }

    func testTheFailureMessageListsEachFailingRecordThenTheCounts() throws {
        let corpus = try F.corpus()
        let maskFirst = F.targeted(corpus, ["\(tokenBare)#1": [.mask(span: 0)]])
        let cutFirstMaskThird = F.targeted(corpus, [
            "\(tokenBare)#1": [.keepFirstFour(span: 0)],
            "\(tokenBare)#3": [.mask(span: 0)]
        ])
        let before = run(corpus) { path in path == .text ? maskFirst : F.identity }
        let after = run(corpus) { path in path == .text ? cutFirstMaskThird : F.identity }
        let result = Gate.compare(baseline: before, current: after, approvals: [])
        XCTAssertEqual(result.failureMessage, [
            "The redaction gate failed.",
            "path text: failing 1",
            "text \(tokenBare)#1 0 TOK-GITHUB-CLASSIC masked -> partly",
            "path promptRedact: failing 0",
            "path transcriptExcerpt: failing 0",
            "Counts: failing 1, approved regressions 0, approved removals 0, improvements 1, changes not gated 0, "
                + "new records 0, removed records listed 0, unused approvals 0, errors 0.",
            "Improvements (1): text \(tokenBare)#3 0"
        ].joined(separator: "\n"))
        // An approval that matches nothing is listed last, by path, ID, position and transition, never its reason.
        let unused = try GateApprovals.parse("2026-12-16 text \(tokenBare)#3 0 exposed->partly a reason")
        let withUnused = Gate.compare(baseline: before, current: after, approvals: unused)
        XCTAssertEqual(withUnused.failureMessage, [
            "The redaction gate failed.",
            "path text: failing 1",
            "text \(tokenBare)#1 0 TOK-GITHUB-CLASSIC masked -> partly",
            "path promptRedact: failing 0",
            "path transcriptExcerpt: failing 0",
            "Counts: failing 1, approved regressions 0, approved removals 0, improvements 1, changes not gated 0, "
                + "new records 0, removed records listed 0, unused approvals 1, errors 0.",
            "Improvements (1): text \(tokenBare)#3 0",
            "Unused approvals (1): text \(tokenBare)#3 0 exposed->partly"
        ].joined(separator: "\n"))
    }

    // MARK: - Write mode

    func testWriteModeRefusesAnUnapprovedRegressionAndWritesTheCurrentRecordsOtherwise() throws {
        let corpus = try F.corpus()
        let before = run(corpus, ["\(tokenBare)#1": [.mask(span: 0)]])
        let worse = run(corpus, [:])
        let compared = Gate.compare(baseline: before, current: worse, approvals: [])
        XCTAssertThrowsError(try Gate.updatedBaseline(baseline: before, current: worse, approvals: [])) { error in
            XCTAssertEqual((error as? GateFailure)?.message, compared.failureMessage)
            XCTAssertNotNil(compared.failureMessage)
        }
        let approvals = try GateApprovals.parse(HarnessPath.gated.map { path in
            "2026-12-16 \(path.name) \(tokenBare)#1 0 masked->exposed the owner accepts it"
        }.joined(separator: "\n"))
        let written = try Gate.updatedBaseline(baseline: before, current: worse, approvals: approvals)
        XCTAssertEqual(written, GateBaseline.render(worse))
        XCTAssertEqual(try GateBaseline.parse(written), worse)
        // An improvement alone needs no approval.
        let improved = try Gate.updatedBaseline(baseline: worse, current: before, approvals: [])
        XCTAssertEqual(improved, GateBaseline.render(before))
    }

    func testWriteModeRefusesAComparisonWhoseOnlyFailuresAreErrors() throws {
        let corpus = try F.corpus()
        let before = run(corpus, [:])
        let sameHashNewVersion = editing(before, version: 2) { _, _ in }
        let compared = Gate.compare(baseline: before, current: sameHashNewVersion, approvals: [])
        XCTAssertEqual(compared.entries, [], "no record changed")
        XCTAssertFalse(compared.passes)
        let write = { try Gate.updatedBaseline(baseline: before, current: sameHashNewVersion, approvals: []) }
        XCTAssertThrowsError(try write()) { error in
            let message = (error as? GateFailure)?.message ?? ""
            XCTAssertEqual(message, compared.failureMessage)
            XCTAssertTrue(message.contains("\nErrors:\nthe corpus hash is the same, but the corpus version is 1 in the "
                                           + "baseline and 2 in the run\n"))
            XCTAssertTrue(message.contains("Counts: failing 0, "))
        }
        let partial = GateBaseline(corpusVersion: 1, corpusHash: corpus.hash, paths: Array(before.paths.prefix(2)))
        XCTAssertThrowsError(try Gate.updatedBaseline(baseline: before, current: partial, approvals: [])) { error in
            XCTAssertTrue("\(error)".contains("\nErrors:\npath transcriptExcerpt is missing from the run\n"))
        }
    }

    func testWriteModeWritesANewCorpusVersionWithApprovedRemovalsAndNewRecords() throws {
        let corpus = try F.corpus()
        let before = run(corpus, F.reportEdits)
        let after = editing(before, version: 2, hash: Self.otherHash) { _, records in
            // A masked span and a kept item leave; a secret span and an ordinary item are added in item order.
            self.remove(&records, "\(self.tokenBare)#1", 0)
            self.remove(&records, "ORD-ID/get-pk#2", nil)
            let token = GateRecord(kind: .secretSpan, itemID: "\(self.tokenBare)#7", spanIndex: 0,
                                   category: "TOK-GITHUB-CLASSIC", state: .masked)
            let afterToken = (records.lastIndex { $0.itemID.hasPrefix(self.tokenBare + "#") } ?? -1) + 1
            records.insert(token, at: afterToken)
            let order = GateRecord(kind: .ordinaryItem, itemID: "ORD-ID/get-pk#7", spanIndex: nil, category: nil,
                                   state: .kept)
            let afterOrder = (records.lastIndex { $0.itemID.hasPrefix("ORD-ID/get-pk#") } ?? -1) + 1
            records.insert(order, at: afterOrder)
        }
        XCTAssertThrowsError(try Gate.updatedBaseline(baseline: before, current: after, approvals: []))
        let approvals = try GateApprovals.parse(HarnessPath.gated.flatMap { path in
            [
                "2026-12-16 \(path.name) \(tokenBare)#1 0 masked->removed template rewritten",
                "2026-12-16 \(path.name) ORD-ID/get-pk#2 item kept->removed template rewritten"
            ]
        }.joined(separator: "\n"))
        let compared = Gate.compare(baseline: before, current: after, approvals: approvals)
        XCTAssertEqual(compared.failing, [])
        XCTAssertEqual(compared.entries(.removedApproved).count, 6)
        XCTAssertEqual(compared.entries(.added).count, 6)
        let written = try Gate.updatedBaseline(baseline: before, current: after, approvals: approvals)
        XCTAssertEqual(written, GateBaseline.render(after))
        XCTAssertTrue(written.contains("\ncorpus 2 \(Self.otherHash)\n"))
        let parsed = try GateBaseline.parse(written)
        XCTAssertEqual(parsed, after)
        XCTAssertEqual(GateBaseline.render(parsed), written)
        // The written baseline against the same run finds nothing to list.
        let again = Gate.compare(baseline: parsed, current: after, approvals: [])
        XCTAssertTrue(again.passes, again.failureMessage ?? "")
        XCTAssertEqual(again.entries, [])
    }

    // MARK: - Privacy

    func testNoGeneratedTextAppearsInAReportARecordOrAMessage() throws {
        let corpus = try F.corpus()
        let targeted = F.targeted(corpus, F.reportEdits)
        let rows = corpus.items.map { (category: $0.corpusItem.category, text: $0.corpusItem.text) }
        let cardLike: Report.CardLikeFigures = (CardLike.corpusShare(rows), CardLike.exactShareCount())
        var documents: [String] = []
        for path in HarnessPath.allCases {
            for redactor in [F.identity, F.maskEverything, targeted] {
                let items = Harness.score(corpus, path: path, redactor: redactor)
                documents.append(Report.markdown(path: path, items: items, corpusHash: corpus.hash, cardLike: cardLike))
                documents.append(GateRecord.records(items).map(\.line).joined(separator: "\n"))
            }
        }
        let exposedRun = run(corpus, [:])
        let maskedRun = run(corpus) { _ in F.maskEverything }
        let targetedRun = run(corpus) { _ in targeted }
        documents += [exposedRun, maskedRun, targetedRun].map(GateBaseline.render)
        // A failing gate: regressions everywhere, then a new corpus version with removals and an addition, then the
        // same corpus with a record missing.
        documents.append(try XCTUnwrap(Gate.compare(baseline: maskedRun, current: exposedRun, approvals: [])
            .failureMessage))
        let newVersion = editing(targetedRun, version: 2, hash: Self.otherHash) { _, records in
            self.remove(&records, "\(self.tokenBare)#1", 0)
            self.remove(&records, "SRC-FIXTURE#2", nil)
            records.append(GateRecord(kind: .ordinaryItem, itemID: "ORD-ID/get-pk#9", spanIndex: nil, category: nil,
                                      state: .altered))
        }
        documents.append(try XCTUnwrap(Gate.compare(baseline: maskedRun, current: newVersion, approvals: [])
            .failureMessage))
        let missing = editing(exposedRun) { _, records in
            records.removeFirst()
        }
        documents.append(try XCTUnwrap(Gate.compare(baseline: exposedRun, current: missing, approvals: [])
            .failureMessage))
        // Approvals whose reasons are generated text: the gate never prints a reason.
        let texts = F.generatedTexts(corpus)
        let reasonLines = HarnessPath.gated.map { path in
            "2026-12-16 \(path.name) \(tokenBare)#1 0 masked->exposed "
                + texts[0].replacingOccurrences(of: "\n", with: " ")
        }
        let approvals = try GateApprovals.parse(reasonLines.joined(separator: "\n"))
        let before = run(corpus, ["\(tokenBare)#1": [.mask(span: 0)]])
        let approved = Gate.compare(baseline: before, current: exposedRun, approvals: approvals)
        XCTAssertTrue(approved.passes)
        documents.append(approved.summary)
        do {
            _ = try Gate.updatedBaseline(baseline: maskedRun, current: exposedRun, approvals: [])
            XCTFail("write mode should refuse")
        } catch {
            documents.append("\(error)")
        }
        // A removed policy span in a new corpus version with an approval that covers nothing, whose reason is a
        // span's text, and write mode refusing on errors only.
        let spanReason = try GateApprovals.parse(
            "2026-12-16 text \(tokenBare)#2 0 masked->partly " + texts[1].replacingOccurrences(of: "\n", with: " ")
        )
        let removedSpan = editing(maskedRun, version: 2, hash: Self.otherHash) { _, records in
            self.remove(&records, "POL-EXAMPLE-PHONE/docs#1", 0)
        }
        documents.append(try XCTUnwrap(Gate.compare(baseline: maskedRun, current: removedSpan, approvals: spanReason)
            .failureMessage))
        do {
            let sameHashNewVersion = editing(exposedRun, version: 2) { _, _ in }
            _ = try Gate.updatedBaseline(baseline: exposedRun, current: sameHashNewVersion, approvals: spanReason)
            XCTFail("write mode should refuse")
        } catch {
            documents.append("\(error)")
        }
        // A baseline or approvals line that holds generated text is reported by its number only.
        for text in texts.prefix(6) {
            let line = text.replacingOccurrences(of: "\n", with: " ")
            do {
                _ = try GateBaseline.parse(GateBaseline.render(exposedRun) + line + "\n")
                XCTFail("a line of text is not a record")
            } catch {
                documents.append("\(error)")
            }
            do {
                _ = try GateApprovals.parse(line)
                XCTFail("a line of text is not an approval")
            } catch {
                documents.append("\(error)")
            }
        }
        let outputs = corpus.items.map { targeted($0.corpusItem.text) }
        let forbidden = texts + outputs
        // Every run of k = min(8, |s|) scalars of every span s is forbidden too, so a document that holds part of a
        // value fails. Controls: there are runs to find, and the search finds every one in the item texts. Checked
        // on this corpus on 2026-12-16: at k = 4, three runs matched report text in every report; at k = 6 and 8,
        // none did, so k = 8 needs no change to the corpus.
        let runs = F.spanRuns(corpus)
        XCTAssertGreaterThan(runs.count, 500)
        let itemTexts = corpus.items.map(\.corpusItem.text).joined(separator: "\n")
        XCTAssertEqual(F.runsFound(in: itemTexts, runs), Array(runs.indices))
        XCTAssertGreaterThan(documents.count, 40)
        for (documentIndex, document) in documents.enumerated() {
            for (textIndex, text) in forbidden.enumerated() where F.containsScalars(document, text) {
                // The message names indices only, never the text.
                XCTFail("document \(documentIndex) holds generated text \(textIndex)")
            }
            for runIndex in F.runsFound(in: document, runs) {
                XCTFail("document \(documentIndex) holds run \(runIndex) of a span")
            }
        }
    }
}
