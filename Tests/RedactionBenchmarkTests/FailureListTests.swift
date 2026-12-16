// Copyright (c) 2026 Vineet Bhatt
// Tests of the shapes and the failure list (harness step 5). Mocked: fake redactors, not the app's. The corpus is real
// (the real generator on HarnessTestSupport.swift's templates) and the scoring is the real code; only the redactors
// are fakes, so nothing here measures the app's redaction. The privacy test extends harness step 4's check
// (GateTests) to the failure list.

import Foundation
import XCTest

final class FailureListTests: XCTestCase {
    private typealias F = HarnessFixtures
    private typealias T = TemplateTestSupport

    // MARK: - Helpers

    /// The shapes of the spans of a hand-built item, read by the markup reader alone (no category rules).
    private func shapes(_ markup: String, file: StaticString = #filePath, line: UInt = #line) throws -> [String] {
        let reading = ItemMarkup.parse(markup)
        XCTAssertFalse(reading.hasInvalidPlaceholder, "a placeholder did not read", file: file, line: line)
        let item = try XCTUnwrap(reading.item, "the markup did not read", file: file, line: line)
        return item.spans.map(Shape.of)
    }

    private func lines(_ corpus: HarnessCorpus, _ path: HarnessPath, _ redactor: (String) -> String) -> [String] {
        FailureList.lines(Harness.score(corpus, path: path, redactor: redactor), templates: F.file.templates)
    }

    /// The report tests' edits, and the second fixture line altered.
    private var edits: [String: [FakeEdit]] {
        var edits = F.reportEdits
        edits["SRC-FIXTURE#2"] = [.append(" ")]
        return edits
    }

    // MARK: - Shapes

    func testAShapeWritesEachPlaceholderAsItsClassAndArguments() throws {
        XCTAssertEqual(try shapes("token ghp_⟦{ALNUM:36}⟧ leaked"), ["{ALNUM:36}"])
        XCTAssertEqual(try shapes("ssn ⟦{SSN}⟧ and ⟦{CARD:jcb:4-4-4-4:space2}⟧"),
                       ["{SSN}", "{CARD:jcb:4-4-4-4:space2}"])
        XCTAssertEqual(try shapes("call ⟦{PHONE:INTL}⟧ or ⟦{NUM:1-9999999}⟧"),
                       ["{PHONE:INTL}", "{NUM:1-9999999}"])
    }

    func testAShapeKeepsATagAndLiteralTextAndOnlyTheSpan() throws {
        XCTAssertEqual(try shapes("try ⟦{CAT:PII-EMAIL}{EMAIL:io}⟧:⟦{G:10-16}⟧ on staging"),
                       ["{CAT:PII-EMAIL}{EMAIL:io}", "{G:10-16}"])
        XCTAssertEqual(try shapes("key ⟦{B64:34}==⟧ end"), ["{B64:34}=="])
    }

    func testAShapeStaysOnOneLineWithTheTemplateFilesEscapes() throws {
        // A multi-line span: each line break is written \n, as the template file writes it.
        let pem = "-----BEGIN EC PRIVATE KEY-----\n⟦{B64:64}\n{B64:34}==⟧\n-----END EC PRIVATE KEY-----"
        XCTAssertEqual(try shapes(pem), ["{B64:64}\\n{B64:34}=="])
        // Literal braces stay doubled; a quote, a tab and a backslash are escaped.
        XCTAssertEqual(try shapes("x=⟦{{\"{HEX:8}\"\t}}\\⟧"), ["{{\\\"{HEX:8}\\\"\\t}}\\\\"])
        // A CHOICE keeps its argument as written, escapes and doubled braces included, then is escaped as a whole.
        XCTAssertEqual(try shapes("v=⟦{CHOICE:a\\|b|c\\\\d|e}}f}⟧"), ["{CHOICE:a\\\\|b|c\\\\\\\\d|e}}f}"])
        XCTAssertEqual(Shape.escaped("a\u{1}b\rc"), "a\\u0001b\\rc")
        for shape in try shapes("a ⟦{B64:8}\n{B64:8}\t{B64:8}⟧") {
            XCTAssertFalse(shape.unicodeScalars.contains { $0.value < 0x20 }, "a control character in a shape")
        }
    }

    func testEveryShapeOfTheDevelopmentTemplatesIsWrittenInItsTemplateLine() throws {
        // Template text only: the shipped templates are read, and nothing is generated.
        let text = try T.text("benchmarks/redaction/dev-templates.jsonl")
        let file = TemplateFile.read(Data(text.utf8), split: .development)
        XCTAssertEqual(file.errors.count, 0)
        let lines = text.components(separatedBy: "\n")
        var spans = 0
        for template in file.templates {
            let line = lines[template.line - 1]
            for shape in template.item.spans.map(Shape.of) {
                spans += 1
                XCTAssertTrue(line.contains(shape), "a shape of \(template.id) is not in its line")
            }
        }
        XCTAssertEqual(spans, 631)
        let ecKey = try XCTUnwrap(file.templates.first { $0.id == "PEM-PRIVATE/bare-ec-alone" })
        XCTAssertEqual(ecKey.item.spans.map(Shape.of), ["{B64:64}\\n{B64:64}\\n{B64:34}=="])
    }

    func testAShapeNeverHoldsADrawnValue() throws {
        let corpus = try F.corpus()
        var templateByID: [String: Template] = [:]
        for template in F.file.templates {
            templateByID[template.id] = template
        }
        var checked = 0
        for entry in corpus.items where !entry.corpusItem.spans.isEmpty {
            let item = entry.corpusItem
            let template = try XCTUnwrap(templateByID[entry.templateID])
            let shapes = template.item.spans.map(Shape.of)
            XCTAssertEqual(shapes.count, item.spans.count)
            let scalars = Array(item.text.unicodeScalars)
            for (index, span) in item.spans.enumerated() {
                let value = String(String.UnicodeScalarView(scalars[span.start..<span.end]))
                for shape in shapes where F.containsScalars(shape, value) {
                    XCTFail("a shape of \(entry.templateID) holds span \(index) of \(item.id)")
                }
                checked += 1
            }
        }
        XCTAssertEqual(checked, 48, "every span of the 8 templates with spans, 6 instances each")
        // The same failure list from another seed: the lines depend on the templates and outcomes, not on the values.
        let reseeded = CorpusGenerator.generate(
            F.file,
            split: .development,
            seed: F.seed + 1,
            development: [],
            fixture: FixtureFile(lines: F.fixtureLines, errors: [])
        )
        let other = HarnessCorpus(generated: reseeded, templates: F.file.templates, fixtureLines: F.fixtureLines)
        XCTAssertNotEqual(other.hash, corpus.hash, "control: the values differ")
        for path in HarnessPath.allCases {
            XCTAssertEqual(lines(other, path, F.identity), lines(corpus, path, F.identity))
            XCTAssertEqual(lines(other, path, F.maskEverything), lines(corpus, path, F.maskEverything))
        }
    }

    // MARK: - The failure list

    func testTheListNamesEachMissedSpanByCellTemplateAndShapeThenEachAlteredTemplate() throws {
        let corpus = try F.corpus()
        let targeted = F.targeted(corpus, edits)
        XCTAssertEqual(lines(corpus, .text, targeted), [
            "ASSIGN-ENV-STRONG - ASSIGN-ENV-STRONG/indented {G:12-20} 0/0/6",
            "GAP-ID-SSN - GAP-ID-SSN/sql {SSN} 1/0/5",
            "PII-EMAIL - CRED-EMAIL-PASSWORD/chat {CAT:PII-EMAIL}{EMAIL:io} 0/0/6",
            "TOK-GITHUB-CLASSIC bare TOK-GITHUB-CLASSIC/bare-log {ALNUM:36} 3/2/1",
            "ORD-ID ORD-ID/get-pk 1/6",
            "POL-CARD-ROW-LIKE POL-CARD-ROW-LIKE/table 6/6",
            "SRC-FIXTURE SRC-FIXTURE#2 1/1"
        ])
        // The transcript row compares with the trimmed input, so the indented ordinary template is altered there.
        XCTAssertEqual(lines(corpus, .transcriptExcerpt, targeted).suffix(4), [
            "ORD-ID ORD-ID/get-pk 1/6",
            "ORD-ID ORD-ID/indented 6/6",
            "POL-CARD-ROW-LIKE POL-CARD-ROW-LIKE/table 6/6",
            "SRC-FIXTURE SRC-FIXTURE#2 1/1"
        ])
    }

    func testTheIdentityListsEverySecretSpanAndMaskingEverythingEveryItem() throws {
        let corpus = try F.corpus()
        XCTAssertEqual(lines(corpus, .text, F.identity), [
            "ASSIGN-ENV-STRONG - ASSIGN-ENV-STRONG/indented {G:12-20} 0/0/6",
            "CRED-EMAIL-PASSWORD - CRED-EMAIL-PASSWORD/chat {G:10-16} 0/0/6",
            "GAP-ID-SSN - GAP-ID-SSN/sql {SSN} 0/0/6",
            "PII-EMAIL - CRED-EMAIL-PASSWORD/chat {CAT:PII-EMAIL}{EMAIL:io} 0/0/6",
            "TOK-GITHUB-CLASSIC bare TOK-GITHUB-CLASSIC/bare-log {ALNUM:36} 0/0/6",
            "TOK-GITHUB-CLASSIC assigned TOK-GITHUB-CLASSIC/assigned-env {ALNUM:36} 0/0/6"
        ])
        XCTAssertEqual(lines(corpus, .text, F.maskEverything), [
            "ORD-ID ORD-ID/get-pk 6/6",
            "ORD-ID ORD-ID/indented 6/6",
            "POL-CARD-ROW-LIKE POL-CARD-ROW-LIKE/table 6/6",
            "POL-EXAMPLE-PHONE POL-EXAMPLE-PHONE/docs 6/6",
            "SRC-FIXTURE SRC-FIXTURE#1 1/1",
            "SRC-FIXTURE SRC-FIXTURE#2 1/1"
        ])
    }

    func testEveryLineHasTheFieldsOfItsKind() throws {
        let corpus = try F.corpus()
        let targeted = F.targeted(corpus, edits)
        for path in HarnessPath.allCases {
            for redactor in [F.identity, F.maskEverything, targeted] {
                for line in lines(corpus, path, redactor) {
                    let fields = line.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
                    XCTAssertTrue(GateText.isRegisteredCategory(fields[0]), line)
                    let counts = try XCTUnwrap(fields.last).split(separator: "/").map { Int($0) }
                    if CellKind(category: fields[0]).isSecret {
                        XCTAssertGreaterThanOrEqual(fields.count, 5, line)
                        XCTAssertTrue(["-", "bare", "assigned"].contains(fields[1]), line)
                        XCTAssertTrue(GateText.isItemID(fields[2] + "#1"), line)
                        XCTAssertEqual(counts.count, 3, line)
                        XCTAssertGreaterThan((counts[1] ?? 0) + (counts[2] ?? 0), 0, "a listed span is not masked")
                    } else {
                        XCTAssertEqual(fields.count, 3, line)
                        let isItemID = GateText.isItemID(fields[1]) || GateText.isItemID(fields[1] + "#1")
                        XCTAssertTrue(isItemID, line)
                        XCTAssertEqual(counts.count, 2, line)
                        XCTAssertGreaterThan(counts[0] ?? 0, 0, "a listed template has an altered item")
                    }
                }
            }
        }
    }

    // MARK: - Privacy

    func testNoGeneratedTextAppearsInAFailureList() throws {
        // Harness step 4's check (GateTests), extended to the failure list.
        let corpus = try F.corpus()
        let targeted = F.targeted(corpus, edits)
        var documents: [String] = []
        var outputs: [String] = []
        for path in HarnessPath.allCases {
            for redactor in [F.identity, F.maskEverything, targeted] {
                documents.append(lines(corpus, path, redactor).joined(separator: "\n"))
            }
        }
        for entry in corpus.items {
            outputs.append(targeted(entry.corpusItem.text))
        }
        let forbidden = F.generatedTexts(corpus) + outputs
        let runs = F.spanRuns(corpus)
        XCTAssertGreaterThan(runs.count, 500)
        // Controls: the lists are not empty, and the search finds the runs in the item texts.
        XCTAssertTrue(documents.allSatisfy { !$0.isEmpty })
        let itemTexts = corpus.items.map(\.corpusItem.text).joined(separator: "\n")
        XCTAssertEqual(F.runsFound(in: itemTexts, runs), Array(runs.indices))
        for (documentIndex, document) in documents.enumerated() {
            for (textIndex, text) in forbidden.enumerated() where F.containsScalars(document, text) {
                // The message names indices only, never the text.
                XCTFail("failure list \(documentIndex) holds generated text \(textIndex)")
            }
            for runIndex in F.runsFound(in: document, runs) {
                XCTFail("failure list \(documentIndex) holds run \(runIndex) of a span")
            }
        }
    }
}
