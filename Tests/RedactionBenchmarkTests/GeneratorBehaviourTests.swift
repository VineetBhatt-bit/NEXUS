// Copyright (c) 2026 Vineet Bhatt
// Tests of the item builder, the attempt loop, the reports, the overlap skip, the skeleton, the fixture reader and
// the corpus hash, at the points TEMPLATE_FORMAT.md fixes. The pinned hashes and items were computed by an
// independent Python implementation of "Generation" and "Corpus hash". No real secret appears here.

import Foundation
import XCTest

final class GeneratorBehaviourTests: XCTestCase {
    private typealias T = TemplateTestSupport

    private func template(_ line: String, split: TemplateSplit = .development) throws -> Template {
        let file = T.read([line], split: split)
        XCTAssertEqual(file.errors, [], file.errors.map(\.description).joined(separator: "\n"))
        return try XCTUnwrap(file.templates.first)
    }

    private func build(_ line: String, state: UInt64 = 1) throws -> GeneratedItem {
        var stream = DrawStream(state: state)
        return try ItemBuilder.build(try template(line), stream: &stream)
    }

    private func generate(_ lines: [String], split: TemplateSplit = .development, seed: UInt64 = 5,
                          development: [Template]? = nil, fixture: [String] = []) -> CorpusResult {
        let file = T.read(lines, split: split)
        XCTAssertEqual(file.errors, [], file.errors.map(\.description).joined(separator: "\n"))
        // A held-out run always needs development templates; these overlap none of the tests' templates.
        return CorpusGenerator.generate(
            file,
            split: split,
            seed: seed,
            development: development ?? T.unrelatedDevelopment,
            fixture: FixtureFile(lines: fixture, errors: [])
        )
    }

    private func scalars(_ item: GeneratedItem, _ range: Range<Int>) -> String {
        String(String.UnicodeScalarView(item.scalars[range]))
    }

    // MARK: - The item builder (T18, T19)

    func testTokenValuesAreRecordedForJwtAndJweOnly() throws {
        let lines = [
            T.line("GAP-JWT-UNSECURED", "tok ⟦{JWT:unsecured}⟧"),
            T.line("GAP-JWE", "tok ⟦{JWE}⟧"),
            T.line("TOK-JWT", "tok ⟦{JWT}⟧", row: "bare")
        ]
        for line in lines {
            let item = try build(line)
            let span = try XCTUnwrap(item.spans.first)
            XCTAssertEqual(item.tokenValues, [span.start..<span.end], line)
        }
        XCTAssertEqual(try build(T.line("TOK-GITHUB-CLASSIC", "token ghp_⟦{ALNUM:36}⟧", row: "bare")).tokenValues, [])
    }

    func testSpanKindAndCategoryComeFromTheTemplateAndTheTag() throws {
        let policy = try build(T.line("POL-EXAMPLE-PHONE", "Example 1: ⟦{CAT:PII-PHONE-NANP}{PHONE:NANP:dash}⟧"))
        XCTAssertEqual(policy.spans.map(\.kind), [.policy])
        XCTAssertEqual(policy.spans.map(\.category), ["PII-PHONE-NANP"])
        let login = try build(T.line("CRED-EMAIL-PASSWORD", "login ⟦{CAT:PII-EMAIL}{EMAIL:example.com}⟧:⟦{G:10}⟧"))
        XCTAssertEqual(login.spans.map(\.kind), [.secret, .secret])
        XCTAssertEqual(login.spans.map(\.category), ["PII-EMAIL", "CRED-EMAIL-PASSWORD"])
        // Markers and tags are removed; the tag draws nothing.
        XCTAssertFalse(login.text.unicodeScalars.contains("\u{27E6}"))
        XCTAssertFalse(login.text.contains("{CAT"))
        XCTAssertTrue(login.text.hasPrefix("login "))
        XCTAssertEqual(login.spans[0].start, 6)
        // EMAIL gives local@label.ending.
        let address = scalars(login, login.spans[0].start..<login.spans[0].end)
        XCTAssertTrue(address.hasSuffix(".example.com") && address.unicodeScalars.contains("@"), login.text)
        XCTAssertEqual(login.scalars[login.spans[0].end], ":")
        XCTAssertEqual(login.spans[1].start, login.spans[0].end + 1)
        XCTAssertEqual(login.spans[1].end - login.spans[1].start, 10)
        XCTAssertEqual(login.spans[1].end, login.scalars.count)
    }

    func testSpansAreScalarOffsetsAfterEarlierSpansAndNonAsciiText() throws {
        let item = try build(T.line("ASSIGN-ENV-STRONG", "café ⟦pw-{DIGITS:4}⟧ ✓ ⟦{G:8}⟧ 😀"))
        // "café " is 5 scalars, "pw-" and 4 digits are 7, " ✓ " is 3 and the emoji is 1.
        XCTAssertEqual(item.spans.map(\.start), [5, 15])
        XCTAssertEqual(item.spans.map(\.end), [12, 23])
        XCTAssertEqual(item.scalars.count, 25)
        XCTAssertTrue(item.text(of: item.spans[0]).hasPrefix("pw-"))
        XCTAssertEqual(scalars(item, 12..<15), " ✓ ")
        XCTAssertEqual(scalars(item, 23..<item.scalars.count), " 😀")
    }

    func testPhoneHeadsAreWrittenBeforeTheSpan() throws {
        let cases: [(line: String, before: String)] = [
            (T.line("PII-PHONE-INTL", "Call ⟦{PHONE:INTL}⟧ now"), "Call +"),
            (T.line("PII-PHONE-INTL-00", "Call ⟦{PHONE:INTL-00}⟧ now"), "Call 00"),
            (T.line("PII-PHONE-IN-PREFIXED", "Call ⟦{PHONE:IN-PREFIXED:plus91}⟧ now"), "Call +"),
            (T.line("PII-PHONE-IN-PREFIXED", "Call ⟦{PHONE:IN-PREFIXED:91}⟧ now"), "Call "),
            (T.line("PII-PHONE-NATIONAL-0", "Call ⟦{PHONE:NATIONAL-0:paren}⟧ now"), "Call ("),
            (T.line("PII-PHONE-LABEL-EN", "Phone: ⟦{PHONE:LABEL:plus}⟧ now"), "Phone: +"),
            (T.line("GAP-PHONE-NANP-SPACED", "Call ⟦{PHONE:NANP-SPACED:paren}⟧ now"), "Call ("),
            (T.line("GAP-PHONE-INTL-DOTS", "Call ⟦{PHONE:INTL-DOTS}⟧ now"), "Call +"),
            (T.line("PII-PHONE-FR", "Call ⟦{PHONE:FR}⟧ now"), "Call "),
            (T.line("PII-PHONE-IN-BARE10", "Call ⟦{PHONE:IN-BARE10}⟧ now"), "Call ")
        ]
        for (line, before) in cases {
            for state: UInt64 in [1, 2, 3] {
                let item = try build(line, state: state)
                let span = try XCTUnwrap(item.spans.first)
                XCTAssertEqual(scalars(item, 0..<span.start), before, line)
                XCTAssertTrue(ItemChecks.isDigit(item.scalars[span.start]), item.text)
                XCTAssertTrue(ItemChecks.isDigit(item.scalars[span.end - 1]), item.text)
                XCTAssertEqual(scalars(item, span.end..<item.scalars.count), " now", line)
            }
        }
        // A head after an earlier span, in a policy template.
        let two = try build(T.line(
            "POL-EXAMPLE-PHONE",
            "Example: ⟦{CAT:PII-PHONE-INTL}{PHONE:INTL}⟧ or ⟦{CAT:PII-PHONE-NANP}{PHONE:NANP:paren}⟧"
        ))
        XCTAssertEqual(two.spans.count, 2)
        XCTAssertEqual(scalars(two, 0..<two.spans[0].start), "Example: +")
        XCTAssertEqual(scalars(two, two.spans[0].end..<two.spans[1].start), " or (")
        XCTAssertEqual(two.spans.map(\.category), ["PII-PHONE-INTL", "PII-PHONE-NANP"])
    }

    // MARK: - Errors stop the corpus (T3, T25)

    func testAFileWithErrorsMakesNothing() throws {
        let file = T.read([T.line("ORD-ID", "id {DIGITS:5}", id: "ORD-ID/a"), T.line("ORD-NOPE", "id 1")])
        XCTAssertFalse(file.errors.isEmpty)
        let fixture = FixtureFile(lines: ["let x = 1"], errors: [])
        let result = CorpusGenerator.generate(file, split: .development, seed: 5, development: [], fixture: fixture)
        XCTAssertEqual(result.errors, file.errors)
        XCTAssertEqual(result.items, [])
        XCTAssertNil(result.hash)
        XCTAssertEqual(result.report, CorpusReport())
    }

    func testAnItemCheckErrorInOneTemplateKeepsNoItemsAndNamesItsTemplate() throws {
        let result = generate([
            T.line("ORD-ID", "id {DIGITS:5}", id: "ORD-ID/a"),
            T.line("ASSIGN-ENV-STRONG", "abcd=⟦abcd{G:8}⟧", id: "ASSIGN-ENV-STRONG/x"),
            T.line("ORD-CONSTANT", "value {DIGITS:5}", id: "ORD-CONSTANT/a")
        ])
        XCTAssertEqual(result.items, [])
        XCTAssertNil(result.hash)
        XCTAssertEqual(result.errors.map(\.templateID), Array(repeating: "ASSIGN-ENV-STRONG/x", count: 6))
        XCTAssertEqual(result.errors.map(\.line), Array(repeating: 2, count: 6))
        XCTAssertEqual(result.errors.first?.detail.hasPrefix("item 1 "), true)
        XCTAssertEqual(result.errors.last?.detail.hasPrefix("item 6 "), true)
    }

    func testAFixtureWithErrorsMakesNothing() throws {
        let file = T.read([T.line("ORD-ID", "id {DIGITS:5}", id: "ORD-ID/a")])
        let fixture = Fixture.read(Data("let a = 1\n\n".utf8))
        XCTAssertEqual(fixture.errors.map(\.rule), [.blankLine])
        let result = CorpusGenerator.generate(file, split: .development, seed: 5, development: [], fixture: fixture)
        XCTAssertEqual(result.errors, fixture.errors)
        XCTAssertEqual(result.items, [])
        XCTAssertNil(result.hash)
    }

    func testTheHeldOutSplitNeedsTheDevelopmentTemplates() throws {
        let file = T.read([T.line("ORD-ID", "id {DIGITS:5}", id: "ORD-ID/a")], split: .heldOut)
        let result = CorpusGenerator.generate(file, split: .heldOut, seed: 5, development: [], fixture: .none)
        XCTAssertEqual(result.errors.map(\.rule), [.argument])
        XCTAssertTrue(result.errors.first?.detail.contains("development") ?? false)
        XCTAssertNil(result.hash)
        // The development split ignores the list.
        let development = T.read([T.line("ORD-ID", "id {DIGITS:5}", id: "ORD-ID/a")])
        XCTAssertNotNil(CorpusGenerator.generate(development, split: .development, seed: 5, development: [],
                                                 fixture: .none).hash)
    }

    func testADrawFailureIsAnErrorOfItsTemplateAndStopsItsItems() throws {
        // Built past the reader, which refuses both placeholders, so the attempt loop's own guard is reached.
        func unreadable(_ id: String, line: Int, _ valueClass: ValueClass) -> Template {
            let placeholder = Placeholder(className: "X", arguments: [], valueClass: valueClass)
            let item = ParsedItem(parts: [.context(.text("value ")), .context(.value(placeholder))])
            return Template(line: line, id: id, category: "ORD-ID", row: nil, item: item, instances: 6, source: nil,
                            shape: nil, note: nil)
        }
        let file = TemplateFile(templates: [
            try template(T.line("ORD-ID", "id {DIGITS:5}", id: "ORD-ID/a")),
            unreadable("ORD-ID/iban", line: 2, .iban(country: "ZZ", separator: .space)),
            unreadable("ORD-ID/invalid", line: 3, .invalid)
        ], errors: [])
        let result = CorpusGenerator.generate(file, split: .development, seed: 5, development: [], fixture: .none)
        // One error each: a template's remaining items are not attempted after a draw fails.
        XCTAssertEqual(result.errors.map(\.templateID), ["ORD-ID/iban", "ORD-ID/invalid"])
        XCTAssertEqual(result.errors.map(\.line), [2, 3])
        XCTAssertEqual(result.errors.map(\.rule), [.argument, .argument])
        XCTAssertTrue(result.errors.first?.detail.contains("IBAN:ZZ") ?? false)
        XCTAssertEqual(result.items, [])
        XCTAssertNil(result.hash)
    }

    func testTheHeldOutSplitTakesNoFixture() throws {
        let line = T.line("ORD-ID", "id {DIGITS:5}", id: "ORD-ID/a")
        let result = generate([line], split: .heldOut, fixture: ["let x = 1"])
        XCTAssertEqual(result.errors.map(\.rule), [.argument])
        XCTAssertNil(result.errors.first?.templateID)
        XCTAssertNil(result.hash)
        XCTAssertNotNil(generate([line], split: .heldOut).hash)
    }

    // MARK: - Redraws (T20, T26)

    func testAGeneratedCorpusMatchesAnIndependentComputation() throws {
        // Python: SplitMix64 from SHA-256 of "nexus-redaction-v1|development|2|<id>|<k>", rejection-sampled
        // ranges, CHOICE as one draw below the option count, LOWER:6 as a length draw and then 6 letters.
        let result = generate([
            T.line("ORD-ID", "id {CHOICE:a|b|c|d}", id: "ORD-ID/r", extra: ", \"instances\": 3"),
            T.line("ORD-CONSTANT", "  name = {LOWER:6}", id: "ORD-CONSTANT/l", extra: ", \"instances\": 2")
        ], seed: 2)
        XCTAssertEqual(result.errors, [])
        XCTAssertEqual(result.items.map(\.text), ["id d", "id c", "id b", "  name = owhyxd", "  name = vtxanb"])
        XCTAssertEqual(result.items.map(\.id), ["ORD-ID/r#1", "ORD-ID/r#2", "ORD-ID/r#3", "ORD-CONSTANT/l#1",
                                                "ORD-CONSTANT/l#2"])
        XCTAssertEqual(result.hash, "1d685448012bb77827cab1dc418af6e180a0964ecc0a76b9c30c6b049904d0c5")
        // Three repeats were drawn again from the continued stream; each is counted, and none is an error.
        let byTemplate = try XCTUnwrap(result.report.failedAttempts(template: "ORD-ID/r"))
        XCTAssertEqual(byTemplate.counts, [0, 0, 0, 0, 0, 0, 3])
        XCTAssertEqual(result.report.failedAttempts(category: "ORD-ID")?.counts, byTemplate.counts)
        XCTAssertNil(result.report.failedAttempts(template: "ORD-CONSTANT/l"))
        XCTAssertEqual(result.report.failedAttemptsByTemplate.map(\.key), ["ORD-ID/r"])
    }

    func testSeveralPlaceholdersInOneItemAreDrawnLeftToRight() throws {
        // Python: CHOICE as one draw below 2; LOWER:3 as a length draw and 3 letters; DIGITS0:2 as a length draw
        // and 2 digits, the first from 0 to 9.
        let line = T.line("ORD-CONSTANT", "  {CHOICE:get|set}_{LOWER:3}({DIGITS0:2})", id: "ORD-CONSTANT/m",
                          extra: ", \"instances\": 3")
        let result = generate([line], seed: 7, fixture: ["let a = 1"])
        XCTAssertEqual(result.errors, [])
        XCTAssertEqual(result.items.map(\.text), ["  get_yan(51)", "  get_ubb(70)", "  get_umm(66)"])
        XCTAssertEqual(result.hash, "cb22c7bc36e0c48f6cec7ca3606806aee566237496d3a01a91d69029f7800189")
    }

    func testARepeatThatAlsoFailsACheckIsCountedUnderTheCheck() throws {
        // The second item's text equals the first's, and its span holds a token marker in a context value. Checks 1
        // to 6 run before the repeat check, so every attempt counts under check 3.
        let result = generate([
            T.line("TOK-GITHUB-CLASSIC", "x ⟦ghp_abc⟧", id: "TOK-GITHUB-CLASSIC/a", row: "bare"),
            T.line("ASSIGN-ENV-STRONG", "x ⟦ghp_abc⟧", id: "ASSIGN-ENV-STRONG/a")
        ])
        XCTAssertEqual(result.errors.map(\.templateID), ["ASSIGN-ENV-STRONG/a"])
        XCTAssertEqual(result.report.failedAttempts(template: "ASSIGN-ENV-STRONG/a")?.counts, [0, 0, 20, 0, 0, 0, 0])
        XCTAssertNil(result.report.failedAttempts(template: "TOK-GITHUB-CLASSIC/a"))
    }

    // MARK: - Targets and other reports (T1, T23)

    private func emailLines(_ count: Int, instances: [Int]? = nil) -> [String] {
        let contexts = ["mail ", "write to ", "ping ", "reply to ", "send it to ", "notify "]
        return (0..<count).map { index in
            let extra = instances.map { ", \"instances\": \($0[index])" } ?? ""
            let item = contexts[index] + "⟦{EMAIL:example.com}⟧ today"
            return T.line("PII-EMAIL", item, id: "PII-EMAIL/\(index)", extra: extra)
        }
    }

    private func target(_ report: CorpusReport, _ category: String, _ row: TemplateRow? = nil) throws
        -> CorpusReport.Target {
        try XCTUnwrap(report.targets.first { $0.category == category && $0.row == row }, category)
    }

    func testCoveredTargetsAtTheirThresholds() throws {
        let five = try target(generate(emailLines(5)).report, "PII-EMAIL")
        XCTAssertEqual([five.templates, five.spans, five.items], [5, 30, 30])
        XCTAssertTrue(five.meetsTarget)
        let four = try target(generate(emailLines(4, instances: [6, 6, 6, 12])).report, "PII-EMAIL")
        XCTAssertEqual([four.templates, four.spans], [4, 30])
        XCTAssertFalse(four.meetsTarget)
        let fewSpans = try target(generate(emailLines(5, instances: [6, 6, 6, 3, 3])).report, "PII-EMAIL")
        XCTAssertEqual([fewSpans.templates, fewSpans.spans], [5, 24])
        XCTAssertFalse(fewSpans.meetsTarget)
        // Equal skeletons count once, while all their spans count.
        let twin = T.line("PII-EMAIL", "mail  ⟦{EMAIL:example.com}⟧   today", id: "PII-EMAIL/twin")
        let withTwin = try target(generate(emailLines(5) + [twin]).report, "PII-EMAIL")
        XCTAssertEqual([withTwin.templates, withTwin.spans], [5, 36])
    }

    func testKnownGapAndOrdinaryTargetsAtTheirThresholds() throws {
        let gaps = [
            T.line("GAP-ASSIGN-SHORT-NUMERIC", "pin = \"⟦{DIGITS:4}⟧\"", id: "GAP-ASSIGN-SHORT-NUMERIC/a"),
            T.line("GAP-ASSIGN-SHORT-NUMERIC", "otp: \"⟦{DIGITS:6}⟧\"", id: "GAP-ASSIGN-SHORT-NUMERIC/b"),
            T.line("GAP-ASSIGN-SHORT-NUMERIC", "code=\"⟦{DIGITS:5}⟧\"", id: "GAP-ASSIGN-SHORT-NUMERIC/c")
        ]
        XCTAssertTrue(try target(generate(gaps).report, "GAP-ASSIGN-SHORT-NUMERIC").meetsTarget)
        XCTAssertFalse(try target(generate(Array(gaps.prefix(2))).report, "GAP-ASSIGN-SHORT-NUMERIC").meetsTarget)
        func ordinary(_ count: Int) throws -> CorpusReport.Target {
            let line = T.line("ORD-ID", "id {DIGITS:6}", id: "ORD-ID/a", extra: ", \"instances\": \(count)")
            return try target(generate([line]).report, "ORD-ID")
        }
        XCTAssertTrue(try ordinary(30).meetsTarget)
        XCTAssertEqual(try ordinary(29).items, 29)
        XCTAssertFalse(try ordinary(29).meetsTarget)
    }

    func testEveryCategoryAndRowHasATarget() throws {
        let report = generate([
            T.line("TOK-GITHUB-CLASSIC", "token ghp_⟦{ALNUM:36}⟧ leaked", id: "TOK-GITHUB-CLASSIC/a", row: "bare"),
            T.line("TOK-GITHUB-CLASSIC", "GITHUB_TOKEN=ghp_⟦{ALNUM:36}⟧", id: "TOK-GITHUB-CLASSIC/b", row: "assigned")
        ]).report
        let all = Categories.covered + Categories.knownGap + Categories.ordinary + Categories.policy
        let expected = all.reduce(0) { $0 + (Categories.hasTwoRows($1) ? 2 : 1) }
        XCTAssertEqual(report.targets.count, expected)
        XCTAssertNil(report.targets.first { $0.category == Categories.other })
        let bare = try target(report, "TOK-GITHUB-CLASSIC", .bare)
        let assigned = try target(report, "TOK-GITHUB-CLASSIC", .assigned)
        XCTAssertEqual([bare.templates, bare.spans, assigned.templates, assigned.spans], [1, 6, 1, 6])
        for (category, row) in [("PII-IBAN", nil), ("GAP-JWE", nil), ("ORD-SUDOERS", nil),
                                ("TOK-OPENAI", TemplateRow.bare)] as [(String, TemplateRow?)] {
            let absent = try target(report, category, row)
            XCTAssertEqual([absent.templates, absent.spans, absent.items], [0, 0, 0], category)
            XCTAssertFalse(absent.meetsTarget, category)
        }
    }

    func testEmailSharesAndNorthAmericanCounts() throws {
        // One template in five must write its ending in upper case: (templates + 4) / 5.
        let shares: [(templates: Int, upper: Int, meets: Bool)] = [
            (5, 1, true), (5, 0, false), (6, 1, false), (6, 2, true), (10, 2, true), (0, 0, true)
        ]
        for share in shares {
            let value = CorpusReport.EmailShare(category: "PII-EMAIL", templates: share.templates,
                                                upperCase: share.upper)
            XCTAssertEqual(value.meetsShare, share.meets, "\(share)")
        }
        let report = generate([
            T.line("GAP-EMAIL-MIXED-CASE", "mail ⟦{EMAIL:example.Com}⟧ today", id: "GAP-EMAIL-MIXED-CASE/a"),
            T.line("CRED-EMAIL-PASSWORD", "login ⟦{CAT:PII-EMAIL}{EMAIL:CO.UK}⟧:⟦{G:10}⟧", id: "CRED-EMAIL-PASSWORD/a"),
            T.line("GAP-PHONE-NANP-BARE", "Call ⟦{PHONE:NANP-BARE}⟧ now", id: "GAP-PHONE-NANP-BARE/a"),
            T.line("GAP-PHONE-NANP-SPACED", "Call ⟦{PHONE:NANP-SPACED}⟧ now", id: "GAP-PHONE-NANP-SPACED/a"),
            T.line("PII-PHONE-INTL", "Call ⟦{PHONE:INTL}⟧ now", id: "PII-PHONE-INTL/a"),
            T.line("POL-EXAMPLE-PHONE",
                   "Example: ⟦{CAT:PII-PHONE-NANP}{PHONE:NANP}⟧ or ⟦{CAT:PII-PHONE-NANP}{PHONE:NANP}⟧",
                   id: "POL-EXAMPLE-PHONE/a", extra: ", \"instances\": 5")
        ]).report
        XCTAssertEqual(report.emailShares, [CorpusReport.EmailShare(category: "PII-EMAIL", templates: 1, upperCase: 1)])
        // Six items each of NANP-BARE and NANP-SPACED, and five items of two NANP numbers; never INTL.
        XCTAssertEqual(report.fictionalNorthAmerican, 3 + 3 + 2 * 3)
        XCTAssertEqual(report.generatedNorthAmerican, 3 + 3 + 2 * 2)
    }

    func testIndentationAndOrdinaryCounts() throws {
        let lines = [
            T.line("ORD-CONSTANT", "\tvalue {DIGITS:5}", id: "ORD-CONSTANT/a"),
            T.line("ORD-ID", "id {DIGITS:5}", id: "ORD-ID/a")
        ]
        let report = generate(lines).report
        XCTAssertFalse(report.unindentedOrdinaryCategories.contains("ORD-CONSTANT"))
        XCTAssertTrue(report.unindentedOrdinaryCategories.contains("ORD-ID"))
        XCTAssertEqual(report.ordinaryItems, 12)
        // Project-source lines are not counted toward the 1,000 ordinary items (PROTOCOL.md, Appendix A).
        XCTAssertEqual(generate(lines, fixture: ["let a = 1", "let b = 2"]).report.ordinaryItems, 12)
    }

    // MARK: - Overlap with development (T21)

    func testTheOverlapSkipAppliesOnlyToTheHeldOutSplitAndOnlyToEqualSkeletons() throws {
        let development = T.read([T.line("ORD-ID", "id {DIGITS:5}", id: "ORD-ID/dev")]).templates
        let same = T.line("ORD-ID", "  id   {DIGITS:7}", id: "ORD-ID/same")
        let otherCategory = T.line("ORD-CONSTANT", "id {DIGITS:5}", id: "ORD-CONSTANT/same-text")
        let other = T.line("ORD-ID", "ticket {DIGITS:5}", id: "ORD-ID/other")
        let developmentRun = generate([same, other], development: development)
        XCTAssertEqual(developmentRun.report.skippedForOverlap, [])
        XCTAssertEqual(developmentRun.items.count, 12)
        let heldOut = generate([same, otherCategory, other], split: .heldOut, development: development)
        XCTAssertEqual(heldOut.report.skippedForOverlap, ["ORD-ID/same"])
        XCTAssertFalse(heldOut.items.contains { $0.id.hasPrefix("ORD-ID/same#") })
        XCTAssertTrue(heldOut.items.contains { $0.id.hasPrefix("ORD-CONSTANT/same-text#") })
        // The hash covers the remaining templates only, and a skipped template counts toward no target.
        let without = generate([otherCategory, other], split: .heldOut, development: development)
        XCTAssertEqual(heldOut.hash, without.hash)
        XCTAssertNotNil(heldOut.hash)
        XCTAssertEqual(try target(heldOut.report, "ORD-ID").items, 6)
        XCTAssertEqual(try target(heldOut.report, "ORD-ID").templates, 1)
    }

    // MARK: - Skeleton (T22)

    func testTheSkeletonKeepsMarkersTagsCategoryAndRow() throws {
        func text(_ line: String) throws -> String {
            Skeleton.text(of: try template(line))
        }
        XCTAssertEqual(try text(T.line("ASSIGN-ENV-STRONG", "export A=⟦{G:8}⟧")),
                       "ASSIGN-ENV-STRONG\u{1}\u{1}exportA=⟦{G}⟧")
        XCTAssertEqual(try text(T.line("POL-EXAMPLE-PHONE", "Example: ⟦{CAT:PII-PHONE-NANP}{PHONE:NANP}⟧")),
                       "POL-EXAMPLE-PHONE\u{1}\u{1}Example:⟦{CAT:PII-PHONE-NANP}{PHONE}⟧")
        XCTAssertEqual(try text(T.line("TOK-GITHUB-CLASSIC", "t ghp_⟦{ALNUM:36}⟧", row: "assigned")),
                       "TOK-GITHUB-CLASSIC\u{1}assigned\u{1}tghp_⟦{ALNUM}⟧")
        func key(_ line: String) throws -> [UInt32] {
            Skeleton.key(of: try template(line))
        }
        XCTAssertEqual(try key(T.line("ORD-ID", "a\nb {DIGITS:5}")), try key(T.line("ORD-ID", "ab {DIGITS:5}")))
        XCTAssertEqual(try key(T.line("ORD-ID", "id {CHOICE:5|6}")), try key(T.line("ORD-ID", "id {CHOICE:7|8}")))
        XCTAssertNotEqual(try key(T.line("ORD-ID", "id {{DIGITS}}")), try key(T.line("ORD-ID", "id {DIGITS:5}")))
        XCTAssertNotEqual(try key(T.line("ORD-ID", "id {DIGITS:5}")), try key(T.line("ORD-CONSTANT", "id {DIGITS:5}")))
        let nanp = T.line("POL-EXAMPLE-PHONE", "Example: ⟦{CAT:PII-PHONE-NANP}{PHONE:NANP}⟧")
        let intl = T.line("POL-EXAMPLE-PHONE", "Example: ⟦{CAT:PII-PHONE-INTL}{PHONE:INTL}⟧")
        XCTAssertNotEqual(try key(nanp), try key(intl))
        let bare = T.line("TOK-GITHUB-CLASSIC", "t ghp_⟦{ALNUM:36}⟧", row: "bare")
        let assigned = T.line("TOK-GITHUB-CLASSIC", "t ghp_⟦{ALNUM:36}⟧", row: "assigned")
        XCTAssertNotEqual(try key(bare), try key(assigned))
    }

    // MARK: - The fixture (T24)

    func testTheFixtureReaderAtItsEdges() {
        let blanks = Fixture.read(Data("a\n\nb\n\n".utf8))
        XCTAssertEqual(blanks.lines, ["a", "b"])
        XCTAssertEqual(blanks.errors.map(\.rule), [.blankLine, .blankLine])
        XCTAssertEqual(blanks.errors.map(\.line), [2, 4])
        XCTAssertEqual(blanks.errors.map(\.templateID), ["SRC-FIXTURE#2", "SRC-FIXTURE#4"])
        let empty = Fixture.read(Data())
        XCTAssertEqual(empty.lines, [])
        XCTAssertEqual(empty.errors, [])
        XCTAssertEqual(Fixture.read(Data("  \n".utf8)).errors.map(\.rule), [.blankLine])
        XCTAssertEqual(Fixture.read(Data(" \t\nx\n".utf8)).lines, ["x"])
        // Lines are kept exactly as written; the LF after the last line may be left out.
        XCTAssertEqual(Fixture.read(Data("\treturn a  \n  }".utf8)).lines, ["\treturn a  ", "  }"])
        for bad in ["a\u{0}b", "a\u{FEFF}b", "a\u{2028}b", "a\u{0B}b", "a\u{85}b", "a \u{27E6}b", "a\u{27E7}"] {
            let result = Fixture.read(Data(bad.utf8))
            XCTAssertEqual(result.errors.map(\.rule), [.forbiddenCharacter], bad.debugDescription)
            XCTAssertEqual(result.lines, [], bad.debugDescription)
        }
        let decomposed = Fixture.read(Data("cafe\u{301}".utf8))
        XCTAssertEqual(decomposed.errors.map(\.rule), [.forbiddenCharacter])
        XCTAssertTrue(decomposed.errors.first?.detail.contains("NFC") ?? false)
        let twoBad = Fixture.read(Data("ok\na\u{0}\n\nfine\n".utf8))
        XCTAssertEqual(twoBad.errors.map(\.line), [2, 3])
        XCTAssertEqual(twoBad.lines, ["ok", "fine"])
        let withMark = Fixture.read(Data([0xEF, 0xBB, 0xBF] + Array("a\nb\n".utf8)))
        XCTAssertEqual(withMark.errors.map(\.rule), [.byteOrderMark])
        XCTAssertEqual(withMark.lines, ["a", "b"])
    }

    // MARK: - The corpus hash (T2)

    func testTheCorpusHashOverNonAsciiTextRowsPolicySpansAndSeveralFixtureLines() {
        // Python: offsets are scalar offsets (the emoji is one scalar), and every str's length is in UTF-8 bytes.
        let items = [
            CorpusItem(
                id: "TOK-GITHUB-CLASSIC/u#1",
                category: "TOK-GITHUB-CLASSIC",
                row: .assigned,
                text: "caf\u{E9} \u{1F600} k9Xq",
                spans: [GeneratedSpan(start: 7, end: 11, kind: .secret, category: "TOK-GITHUB-CLASSIC")]
            ),
            CorpusItem(
                id: "POL-EXAMPLE-EMAIL/p#2",
                category: "POL-EXAMPLE-EMAIL",
                row: nil,
                text: "Example: a@b.io, c@d.io",
                spans: [
                    GeneratedSpan(start: 9, end: 15, kind: .policy, category: "POL-EXAMPLE-EMAIL"),
                    GeneratedSpan(start: 17, end: 23, kind: .policy, category: "POL-EXAMPLE-EMAIL")
                ]
            )
        ]
        let fixture = ["\tlet caf\u{E9} = \"\u{2713}\"", "x"]
        let hash = CorpusGenerator.corpusHash(items: items, split: .development, seed: .max, fixtureLines: fixture)
        XCTAssertEqual(hash, "b71cd2bab0aab4d05a7e480a929bc75325ae2ec30b7f4390fc45a4a4f9b09d56")
    }
}
