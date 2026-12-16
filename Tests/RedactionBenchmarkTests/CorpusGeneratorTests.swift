// Copyright (c) 2026 Vineet Bhatt
// Unit tests of corpus generation on small synthetic template files: the attempt loop, determinism, reports,
// the held-out overlap skip, the fixture reader and the corpus hash. No real secret appears here.

import Foundation
import XCTest

final class CorpusGeneratorTests: XCTestCase {
    private typealias T = TemplateTestSupport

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

    private let mixed = [
        T.line("ASSIGN-ENV-STRONG", "export DB_PASSWORD=⟦{G:12-20}⟧", id: "ASSIGN-ENV-STRONG/a"),
        T.line("PII-PHONE-NANP", "Call me on ⟦{PHONE:NANP}⟧ today.", id: "PII-PHONE-NANP/a"),
        T.line("ORD-TIMESTAMP", "at 2026-03-14T09:{NUM:0-59:2}Z", id: "ORD-TIMESTAMP/a"),
        T.line("TOK-GITHUB-CLASSIC", "token ghp_⟦{ALNUM:36}⟧ leaked", id: "TOK-GITHUB-CLASSIC/a", row: "bare")
    ]

    func testGenerationIsDeterministicAndMakesEveryItem() throws {
        let first = generate(mixed)
        let second = generate(mixed)
        XCTAssertEqual(first.errors, [])
        XCTAssertEqual(first.items.count, 24)
        XCTAssertEqual(first.items, second.items)
        XCTAssertEqual(first.hash, second.hash)
        XCTAssertNotNil(first.hash)
        XCTAssertEqual(first.items.first?.id, "ASSIGN-ENV-STRONG/a#1")
        XCTAssertEqual(first.items.last?.id, "TOK-GITHUB-CLASSIC/a#6")
        XCTAssertNotEqual(generate(mixed, seed: 6).hash, first.hash)
        XCTAssertNotEqual(generate(mixed, split: .heldOut).hash, first.hash)
    }

    func testOneTemplateNeverChangesAnothersItems() throws {
        let alone = generate([mixed[3]])
        let withOthers = generate(mixed)
        let mine = withOthers.items.filter { $0.id.hasPrefix("TOK-GITHUB-CLASSIC/a#") }
        XCTAssertEqual(alone.items, mine)
    }

    func testStoredItemsPutPhoneHeadsBeforeTheSpan() throws {
        let result = generate([T.line("PII-PHONE-NANP", "Call ⟦{PHONE:NANP:paren}⟧ now", id: "PII-PHONE-NANP/p")])
        for item in result.items {
            let span = try XCTUnwrap(item.spans.first)
            let scalars = Array(item.text.unicodeScalars)
            XCTAssertEqual(scalars[span.start - 1], "(", item.text)
            XCTAssertTrue(("2"..."9").contains(scalars[span.start]), item.text)
            XCTAssertEqual(span.end, scalars.count - 4, item.text)
        }
    }

    func testAnItemThatFailsTwentyAttemptsIsAnErrorAndNoHashIsMade() throws {
        // The literal "abcd" in the span collides with the context on every attempt.
        let result = generate([T.line("ASSIGN-ENV-STRONG", "abcd=⟦abcd{G:8}⟧", id: "ASSIGN-ENV-STRONG/x")])
        XCTAssertEqual(result.errors.map(\.rule), Array(repeating: .itemCheck, count: 6))
        XCTAssertNil(result.hash)
        XCTAssertEqual(result.items, [], "a corpus with an error is not kept")
        let byTemplate = try XCTUnwrap(result.report.failedAttempts(template: "ASSIGN-ENV-STRONG/x"))
        XCTAssertEqual(byTemplate.count(.fourCharacter), 120)
        XCTAssertEqual(byTemplate.counts.reduce(0, +), 120)
        XCTAssertEqual(result.report.failedAttempts(category: "ASSIGN-ENV-STRONG")?.count(.fourCharacter), 120)
        XCTAssertTrue(result.errors.first?.detail.contains("four-character") ?? false)
    }

    func testRepeatedItemsAreDrawnAgainAndFailWhenTheyCannotDiffer() throws {
        let twoOptions = generate([T.line("ORD-ID", "id {CHOICE:a|b}", extra: ", \"instances\": 3")])
        XCTAssertEqual(twoOptions.errors.map(\.rule), [.itemCheck])
        XCTAssertEqual(twoOptions.errors.first?.templateID, "ORD-ID/x")
        XCTAssertTrue(twoOptions.errors.first?.detail.hasPrefix("item 3 ") ?? false, twoOptions.errors.description)
        XCTAssertEqual(twoOptions.items, [])
        // Item 3 fails all 20 attempts on the repeat check; items 1 and 2 may also redraw once or more.
        let repeats = twoOptions.report.failedAttempts(template: "ORD-ID/x")?.count(.noRepeat) ?? 0
        XCTAssertGreaterThanOrEqual(repeats, 20)
        let twins = generate([T.line("ORD-ID", "id 42", id: "ORD-ID/a"), T.line("ORD-ID", "id 42", id: "ORD-ID/b")])
        XCTAssertEqual(twins.errors.map(\.templateID), ["ORD-ID/b"])
    }

    func testAnUnknownIbanCountryStopsGeneration() throws {
        // ZZ is in no IBAN table.
        let file = T.read([T.line("PII-IBAN", "wire to ⟦{IBAN:ZZ}⟧ today", id: "PII-IBAN/x")])
        XCTAssertEqual(file.errors.map(\.rule), [.argument])
        let result = CorpusGenerator.generate(file, split: .development, seed: 5, development: [], fixture: .none)
        XCTAssertEqual(result.errors, file.errors)
        XCTAssertEqual(result.items, [])
        XCTAssertNil(result.hash)
    }

    func testATableCountryGeneratesTheWholeIbanAsItsSpan() throws {
        // PII-IBAN's span is the whole IBAN, including its spaces (PROTOCOL.md, Appendix A). A German IBAN has 22
        // characters, written in groups of 4, 4, 4, 4, 4 and 2.
        let result = generate([T.line("PII-IBAN", "wire to ⟦{IBAN:DE}⟧ today", id: "PII-IBAN/de")])
        XCTAssertEqual(result.errors, [])
        XCTAssertEqual(result.items.count, 6)
        for item in result.items {
            let span = try XCTUnwrap(item.spans.first)
            let scalars = Array(item.text.unicodeScalars)
            let value = String(String.UnicodeScalarView(scalars[span.start..<span.end]))
            XCTAssertEqual(span.start, "wire to ".unicodeScalars.count, item.text)
            XCTAssertEqual(span.end, scalars.count - " today".unicodeScalars.count, item.text)
            XCTAssertTrue(value.hasPrefix("DE"), item.text)
            let groups = value.split(separator: " ", omittingEmptySubsequences: false).map(\.count)
            XCTAssertEqual(groups, [4, 4, 4, 4, 4, 2], item.text)
        }
    }

    func testHeldOutTemplatesThatOverlapTheDevelopmentFileAreSkipped() throws {
        let development = T.read([T.line("ORD-ID", "id {DIGITS:5}", id: "ORD-ID/dev")]).templates
        let heldOut = [
            T.line("ORD-ID", "  id   {DIGITS:7}", id: "ORD-ID/same"),
            T.line("ORD-ID", "ticket {DIGITS:5}", id: "ORD-ID/other")
        ]
        let result = generate(heldOut, split: .heldOut, development: development)
        XCTAssertEqual(result.report.skippedForOverlap, ["ORD-ID/same"])
        XCTAssertTrue(result.items.allSatisfy { $0.id.hasPrefix("ORD-ID/other#") })
    }

    func testReports() throws {
        let lines = [
            T.line("PII-EMAIL", "mail ⟦{EMAIL:example.com}⟧ today", id: "PII-EMAIL/a"),
            T.line("PII-EMAIL", "mail   ⟦{EMAIL:io}⟧ today", id: "PII-EMAIL/b"),
            T.line("PII-EMAIL", "write ⟦{EMAIL:CO.UK}⟧ now", id: "PII-EMAIL/c"),
            T.line("ORD-ID", "  id {DIGITS:5}", id: "ORD-ID/a"),
            T.line("ORD-CONSTANT", "value {DIGITS:5}", id: "ORD-CONSTANT/a"),
            T.line("PII-PHONE-NANP", "Call ⟦{PHONE:NANP}⟧ now", id: "PII-PHONE-NANP/a", extra: ", \"instances\": 5")
        ]
        let report = generate(lines).report
        let email = try XCTUnwrap(report.targets.first { $0.category == "PII-EMAIL" })
        XCTAssertEqual(email.templates, 2)
        XCTAssertEqual(email.spans, 18)
        XCTAssertFalse(email.meetsTarget)
        XCTAssertEqual(report.duplicateSkeletons, [["PII-EMAIL/a", "PII-EMAIL/b"]])
        XCTAssertEqual(report.emailShares, [CorpusReport.EmailShare(category: "PII-EMAIL", templates: 3, upperCase: 1)])
        XCTAssertEqual(report.ordinaryItems, 12)
        // Every ordinary category of Appendix A without an indented item, absent ones included.
        XCTAssertEqual(report.unindentedOrdinaryCategories, Categories.ordinary.filter { $0 != "ORD-ID" })
        XCTAssertEqual(report.fictionalNorthAmerican, 3)
        XCTAssertEqual(report.generatedNorthAmerican, 2)
    }

    func testTheCorpusHashMatchesAnIndependentComputation() throws {
        // Both hashes computed in Python from TEMPLATE_FORMAT.md's byte stream.
        let items = [
            CorpusItem(id: "ORD-ID/a#1", category: "ORD-ID", row: nil, text: "id 42", spans: []),
            CorpusItem(
                id: "ASSIGN-ENV-STRONG/b#1",
                category: "ASSIGN-ENV-STRONG",
                row: nil,
                text: "export A=kX7mQ2pL9vR4",
                spans: [GeneratedSpan(start: 9, end: 21, kind: .secret, category: "ASSIGN-ENV-STRONG")]
            )
        ]
        let hash = CorpusGenerator.corpusHash(items: items, split: .development, seed: 5, fixtureLines: ["let x = 1"])
        XCTAssertEqual(hash, "821bc040b4a871ced580d6f05b9b23f0caa3a316998d2bff93c587faf7ccb151")
        let empty = CorpusGenerator.corpusHash(items: [], split: .heldOut, seed: 5, fixtureLines: [])
        XCTAssertEqual(empty, "d2a02daa3a0dd2d6bc2c70c16415a07800e3c7f418b0bf81447c2d58f27d7980")
        let generated = generate([
            T.line("ORD-ID", "id 42", id: "ORD-ID/a"),
            T.line("ASSIGN-ENV-STRONG", "export A=⟦kX7mQ2pL9vR4⟧", id: "ASSIGN-ENV-STRONG/b")
        ], fixture: ["let x = 1"])
        XCTAssertEqual(generated.hash, hash)
    }

    func testTheSkeletonDropsValuesAndWhitespaceOnly() throws {
        let templates = T.read([
            T.line("ORD-ID", "id {DIGITS:5}", id: "ORD-ID/a"),
            T.line("ORD-ID", "  id\t{DIGITS:9}", id: "ORD-ID/b"),
            T.line("ORD-ID", "Id {DIGITS:5}", id: "ORD-ID/c"),
            T.line("ORD-ID", "id {DIGITS0:5}", id: "ORD-ID/d"),
            T.line("ORD-ID", "id {{5}}", id: "ORD-ID/e"),
            T.line("ORD-ID", "id {CHOICE:5|6}", id: "ORD-ID/f")
        ]).templates
        let keys = templates.map(Skeleton.key)
        XCTAssertEqual(keys[0], keys[1])
        XCTAssertEqual(Set(keys).count, 5)
        XCTAssertEqual(Skeleton.text(of: templates[4]), "ORD-ID\u{1}\u{1}id{{5}}")
    }

    func testTheFixtureReader() {
        let good = Fixture.read(Data("let a = 1\n    return a\n".utf8))
        XCTAssertEqual(good.lines, ["let a = 1", "    return a"])
        XCTAssertEqual(good.errors, [])
        XCTAssertEqual(Fixture.read(Data("a\n\nb".utf8)).errors.map(\.rule), [.blankLine])
        XCTAssertEqual(Fixture.read(Data("a\r\nb".utf8)).errors.map(\.rule), [.carriageReturn])
        XCTAssertEqual(Fixture.read(Data([0xEF, 0xBB, 0xBF] + Array("a".utf8))).errors.map(\.rule), [.byteOrderMark])
        XCTAssertEqual(Fixture.read(Data([0x61, 0xFF])).errors.map(\.rule), [.invalidUTF8])
        XCTAssertEqual(Fixture.read(Data("cafe\u{301}".utf8)).errors.map(\.rule), [.forbiddenCharacter])
        XCTAssertEqual(Fixture.read(Data("a\n\n".utf8)).errors.first?.templateID, "SRC-FIXTURE#2")
    }
}
