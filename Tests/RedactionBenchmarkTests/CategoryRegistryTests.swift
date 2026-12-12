// Copyright (c) 2026 Vineet Bhatt
// Checks the generator's category and email-ending lists against PROTOCOL.md's Appendix A, and the
// template format's own examples against the reader, so the code and the documents cannot drift apart.

import XCTest

final class CategoryRegistryTests: XCTestCase {
    private func appendix() throws -> String {
        let protocolText = try TemplateTestSupport.text("benchmarks/redaction/PROTOCOL.md")
        let start = try XCTUnwrap(protocolText.range(of: "## Appendix A"))
        return String(protocolText[start.lowerBound...])
    }

    /// The IDs in the first column of the tables between two headings.
    private func ids(in appendix: String, from heading: String, to next: String) throws -> [String] {
        let start = try XCTUnwrap(appendix.range(of: heading))
        let end = try XCTUnwrap(appendix.range(of: next, range: start.upperBound..<appendix.endIndex))
        let section = appendix[start.upperBound..<end.lowerBound]
        let pattern = try NSRegularExpression(pattern: #"^\| ([A-Z][A-Z0-9-]+) \|"#, options: .anchorsMatchLines)
        let text = String(section)
        let matches = pattern.matches(in: text, range: NSRange(text.startIndex..., in: text))
        return matches.compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        }.filter { $0 != "ID" }
    }

    func testCategoryListsMatchAppendixA() throws {
        let text = try appendix()
        XCTAssertEqual(Categories.covered, try ids(in: text, from: "### Covered", to: "### Known gap"))
        XCTAssertEqual(Categories.knownGap, try ids(in: text, from: "### Known gap", to: "### Ordinary"))
        XCTAssertEqual(Categories.ordinary, try ids(in: text, from: "### Ordinary", to: "### Policy-dependent"))
        XCTAssertEqual(Categories.policy, try ids(in: text, from: "### Policy-dependent", to: "### Project source"))
        XCTAssertEqual(try ids(in: text, from: "### Project source", to: "### OTHER"), [Categories.projectSource])
    }

    func testCountsMatchAppendixASizeLine() throws {
        let text = try appendix()
        let start = try XCTUnwrap(text.range(of: "**Size.**"))
        let end = try XCTUnwrap(text.range(of: "\n", range: start.upperBound..<text.endIndex))
        let line = String(text[start.upperBound..<end.lowerBound])
        func count(before words: String) throws -> Int {
            let pattern = try NSRegularExpression(pattern: #"(\d+) "# + NSRegularExpression.escapedPattern(for: words))
            let whole = NSRange(line.startIndex..., in: line)
            let match = try XCTUnwrap(pattern.firstMatch(in: line, range: whole), words)
            return try XCTUnwrap(Range(match.range(at: 1), in: line).flatMap { Int(line[$0]) })
        }
        XCTAssertEqual(Categories.covered.count, try count(before: "covered categories"))
        let twoRows = Categories.covered.filter(Categories.hasTwoRows).count
        XCTAssertEqual(twoRows, try count(before: "of them with two rows"))
        XCTAssertEqual(Categories.knownGap.count, try count(before: "known gaps"))
        XCTAssertEqual(Categories.ordinary.count, try count(before: "ordinary categories"))
        XCTAssertEqual(Categories.policy.count, try count(before: "policy-dependent categories"))
        XCTAssertEqual(Categories.otherShapes.count, try count(before: "OTHER shapes"))
    }

    func testOtherShapesMatchAppendixA() throws {
        let text = try appendix()
        XCTAssertEqual(Categories.otherShapes, try ids(in: text, from: "### OTHER", to: "### Email endings"))
    }

    func testTwoRowsOnlyForCoveredTokenWebhookAndPemCategories() {
        XCTAssertTrue(Categories.hasTwoRows("TOK-JWT"))
        XCTAssertTrue(Categories.hasTwoRows("WEBHOOK-SLACK"))
        XCTAssertTrue(Categories.hasTwoRows("PEM-PRIVATE-CUT"))
        XCTAssertFalse(Categories.hasTwoRows("GAP-TOK-SLACK-OTHER"))
        XCTAssertFalse(Categories.hasTwoRows("GAP-PEM-PGP"))
        XCTAssertFalse(Categories.hasTwoRows("ASSIGN-ENV-STRONG"))
    }

    func testEmailEndingsMatchAppendixA() throws {
        let text = try appendix()
        let start = try XCTUnwrap(text.range(of: "**Email endings**"))
        let end = try XCTUnwrap(text.range(of: "- **Mixed case**", range: start.upperBound..<text.endIndex))
        let section = String(text[start.upperBound..<end.lowerBound])
        let split = try XCTUnwrap(section.range(of: "- **Gap**"))
        func ticked(_ part: Substring) throws -> [String] {
            let pattern = try NSRegularExpression(pattern: "`([^`]+)`")
            let string = String(part)
            return pattern.matches(in: string, range: NSRange(string.startIndex..., in: string)).compactMap { match in
                Range(match.range(at: 1), in: string).map { String(string[$0]) }
            }
        }
        XCTAssertEqual(EmailEndings.covered, try ticked(section[..<split.lowerBound]))
        XCTAssertEqual(EmailEndings.gap, try ticked(section[split.upperBound...]))
    }

    func testTemplateFormatExamplesReadCleanly() throws {
        let format = try TemplateTestSupport.text("benchmarks/redaction/TEMPLATE_FORMAT.md")
        let start = try XCTUnwrap(format.range(of: "```json\n"))
        let end = try XCTUnwrap(format.range(of: "```", range: start.upperBound..<format.endIndex))
        let lines = format[start.upperBound..<end.lowerBound].split(separator: "\n").map(String.init)
        XCTAssertEqual(lines.count, 17)
        let heldOut = assertClean(lines, split: .heldOut)
        XCTAssertEqual(heldOut.count, 17)
        // In the development file, the one OTHER example is the only error.
        let development = TemplateTestSupport.read(lines, split: .development)
        XCTAssertEqual(development.errors.map(\.rule), [.otherOutsideHeldOut])
    }
}
