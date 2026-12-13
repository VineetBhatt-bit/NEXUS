// Copyright (c) 2026 Vineet Bhatt
// Reads the project-source fixture (TEMPLATE_FORMAT.md, "Corpus hash", The project-source fixture):
// benchmarks/redaction/source-fixture.txt, one ordinary SRC-FIXTURE item per line, kept exactly as written.

import Foundation

/// The fixture's clean lines, and every error found. A fixture with an error makes no corpus.
struct FixtureFile: Equatable {
    let lines: [String]
    let errors: [TemplateError]

    /// No fixture: for the held-out split, and for tests of the development split that need none.
    static let none = FixtureFile(lines: [], errors: [])
}

enum Fixture {
    static let relativePath = "benchmarks/redaction/source-fixture.txt"

    static func read(_ data: Data) -> FixtureFile {
        var bytes = [UInt8](data)
        var errors: [TemplateError] = []
        func fail(_ line: Int, _ rule: TemplateRule, _ detail: String) {
            errors.append(TemplateError(line: line, templateID: "SRC-FIXTURE#\(line)", rule: rule, detail: detail))
        }
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) {
            fail(1, .byteOrderMark, "the fixture starts with a byte-order mark")
            bytes.removeFirst(3)
        }
        var pieces = bytes.split(separator: 0x0A, omittingEmptySubsequences: false).map(Array.init)
        if pieces.last?.isEmpty == true {
            pieces.removeLast()
        }
        var lines: [String] = []
        for (offset, piece) in pieces.enumerated() {
            let number = offset + 1
            let text = String(decoding: piece, as: UTF8.self)
            guard Array(text.utf8) == piece else {
                fail(number, .invalidUTF8, "the line is not valid UTF-8")
                continue
            }
            // A blank line is empty or holds only spaces and tabs, as in the template file.
            if piece.allSatisfy({ $0 == 0x20 || $0 == 0x09 }) {
                fail(number, .blankLine, "a blank line; every fixture line is an item")
                continue
            }
            var lineIsClean = true
            // The fixture has no markup, so a span bracket is forbidden there too.
            let forbidden = ItemMarkup.forbiddenScalars + [ItemMarkup.spanOpen, ItemMarkup.spanClose]
            for scalar in text.unicodeScalars where forbidden.contains(scalar) {
                let value = String(scalar.value, radix: 16, uppercase: true)
                fail(number, scalar == "\r" ? .carriageReturn : .forbiddenCharacter, "U+\(value) is not allowed")
                lineIsClean = false
            }
            if Array(text.precomposedStringWithCanonicalMapping.unicodeScalars) != Array(text.unicodeScalars) {
                fail(number, .forbiddenCharacter, "the line is not in NFC form")
                lineIsClean = false
            }
            if lineIsClean {
                lines.append(text)
            }
        }
        return FixtureFile(lines: lines, errors: errors)
    }
}
