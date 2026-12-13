// Copyright (c) 2026 Vineet Bhatt
// Helpers for the template reader's tests: building template lines and finding the repository's files.

import Foundation
import XCTest

enum TemplateTestSupport {
    /// The repository root, found from this file's path.
    static var repositoryRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    static func text(_ relativePath: String) throws -> String {
        try String(contentsOf: repositoryRoot.appendingPathComponent(relativePath), encoding: .utf8)
    }

    /// A JSON string literal for `value`, with the escapes RFC 8259 requires.
    static func json(_ value: String) -> String {
        var result = "\""
        for scalar in value.unicodeScalars {
            switch scalar {
            case "\"":
                result += "\\\""
            case "\\":
                result += "\\\\"
            case "\n":
                result += "\\n"
            case "\t":
                result += "\\t"
            case "\r":
                result += "\\r"
            default:
                if scalar.value < 0x20 {
                    result += String(format: "\\u%04x", scalar.value)
                } else {
                    result.unicodeScalars.append(scalar)
                }
            }
        }
        return result + "\""
    }

    /// One template line. `extra` is appended inside the object, for example `, "instances": 3`.
    static func line(
        _ category: String,
        _ item: String,
        id: String? = nil,
        row: String? = nil,
        source: String? = "No public format",
        extra: String = ""
    ) -> String {
        var fields = [
            "\"id\": \(json(id ?? category + "/x"))",
            "\"category\": \(json(category))"
        ]
        if let row {
            fields.append("\"row\": \(json(row))")
        }
        fields.append("\"item\": \(json(item))")
        if let source {
            fields.append("\"source\": \(json(source))")
        }
        return "{" + fields.joined(separator: ", ") + extra + "}"
    }

    /// Development templates for held-out runs whose overlap is not under test. Their skeleton matches no other
    /// template in the tests.
    static var unrelatedDevelopment: [Template] {
        read([line("ORD-ID", "unrelated development {DIGITS:5}", id: "ORD-ID/unrelated")]).templates
    }

    static func read(_ lines: [String], split: TemplateSplit = .development) -> TemplateFile {
        TemplateFile.read(Data(lines.joined(separator: "\n").utf8), split: split)
    }
}

extension XCTestCase {
    /// Asserts that the lines give exactly one error, of this rule.
    func assertOnlyError(
        _ rule: TemplateRule,
        _ lines: [String],
        split: TemplateSplit = .development,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let result = TemplateTestSupport.read(lines, split: split)
        let message = result.errors.map(\.description).joined(separator: "\n")
        XCTAssertEqual(result.errors.map(\.rule), [rule], message, file: file, line: line)
    }

    /// Asserts that the lines read with no error, and returns the templates.
    @discardableResult
    func assertClean(
        _ lines: [String],
        split: TemplateSplit = .development,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> [Template] {
        let result = TemplateTestSupport.read(lines, split: split)
        let message = result.errors.map(\.description).joined(separator: "\n")
        XCTAssertEqual(result.errors, [], message, file: file, line: line)
        return result.templates
    }
}
