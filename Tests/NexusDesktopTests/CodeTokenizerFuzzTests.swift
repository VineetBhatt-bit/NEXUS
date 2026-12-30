// Copyright (c) 2026 Vineet Bhatt
//
// A model's code is untrusted, so the code view's tokenizer must survive any text: random code-like
// text and random Unicode in every grammar (fuzz-style, from fixed seeds so a failure can be rebuilt),
// and inputs built to make a scanner that re-reads its text slow. Not mocked: every test runs the
// real `CodeTokenizer` and `CodeHighlighter`, with no test double, view, model or container.
import NexusVerification
import XCTest
@testable import NexusDesktop

/// SplitMix64, a small deterministic generator, so a failing case can be rebuilt from its seed.
private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }
}

/// The nine verifier languages and the untagged reading.
private let everyGrammar: [CodingLanguage?] = CodingLanguage.allCases.map { Optional($0) } + [nil]

/// Pieces that open, close or escape something in at least one grammar, mixed with ordinary text,
/// line breaks and Unicode that is not one scalar per character.
private let fragments: [String] = [
    "\"", "'", "`", "/", "*", "#", "\\", "\n", "\r\n", "\r", " ", "\t", "${", "{", "}", "(", ")",
    "[", "]", "<", ">", "-", "--", "/*", "*/", "//", "\"\"\"", "'''", "r#", "##", "R\"", "u8", "b", "r",
    "br", "f", "L", "0x", "1", "9", ".", "e", "p", "+", "_", "$", "if", "return", "SELECT", "int",
    "String", "x", "abc", "é", "e\u{301}", "中文", "👩‍💻", "\u{2028}", "\u{0}", "\u{FEFF}", "'a",
    "#include <", "/[", "R\"x(", ")x\""
]

private func randomCode(_ generator: inout SeededGenerator) -> String {
    let pieces = Int.random(in: 0...120, using: &generator)
    var code = ""
    for _ in 0..<pieces {
        code += fragments.randomElement(using: &generator) ?? ""
    }
    return code
}

/// Any scalar at all, surrogates excluded (they are not scalars), weighted towards ASCII.
private func randomScalars(_ generator: inout SeededGenerator) -> String {
    let length = Int.random(in: 0...200, using: &generator)
    var view = String.UnicodeScalarView()
    while view.count < length {
        let wide = Bool.random(using: &generator)
        let value = wide ? UInt32.random(in: 0...0x10_FFFF, using: &generator)
            : UInt32.random(in: 0...0x7F, using: &generator)
        if let scalar = Unicode.Scalar(value) {
            view.append(scalar)
        }
    }
    return String(view)
}

/// Whether `scalar` may be part of a name: letters, digits, "_", any non-ASCII scalar, and "$" in the
/// languages that allow it in names (JavaScript, TypeScript, Java and the untagged reading).
private func isWordScalar(_ scalar: Unicode.Scalar, _ language: CodingLanguage?) -> Bool {
    let dollarNames = language == .javascript || language == .typescript || language == .java || language == nil
    return scalar.properties.isAlphabetic || ("0"..."9").contains(scalar) || scalar == "_" || !scalar.isASCII
        || (scalar == "$" && dollarNames)
}

/// What every token list must satisfy, whatever the input: tokens are non-empty, in order, never
/// overlap and stay inside the code; each kind starts as that kind can start; a keyword or a type
/// is a whole word; and the coloured text is the code, scalar for scalar.
private func assertInvariants(_ code: String, _ language: CodingLanguage?, _ label: String,
                              file: StaticString = #filePath, line: UInt = #line) {
    let scalars = Array(code.unicodeScalars)
    let tokens = CodeTokenizer.tokens(in: code, language: language)
    let name = "\(language?.displayName ?? "untagged"), \(label), \(code.debugDescription)"
    var previousEnd = 0
    for token in tokens {
        let range = token.range
        guard !range.isEmpty, range.lowerBound >= previousEnd, range.upperBound <= scalars.count else {
            XCTFail("\(name): bad range \(range) after \(previousEnd)", file: file, line: line)
            return
        }
        previousEnd = range.upperBound
        let text = String(String.UnicodeScalarView(scalars[range]))
        XCTAssertTrue(startsAsItsKind(token.kind, text, language), "\(name): \(token.kind) \(text.debugDescription)",
                      file: file, line: line)
        if token.kind == .keyword || token.kind == .type {
            let before = range.lowerBound > 0 ? scalars[range.lowerBound - 1] : " "
            let after = range.upperBound < scalars.count ? scalars[range.upperBound] : " "
            let directive = token.kind == .keyword && text.hasPrefix("#")
            XCTAssertTrue(directive || !isWordScalar(before, language), "\(name): \(text) starts mid-word",
                          file: file, line: line)
            XCTAssertFalse(isWordScalar(after, language), "\(name): \(text) ends mid-word", file: file, line: line)
        }
    }
    let shown = CodeHighlighter.attributed(code, tokens: tokens)
    XCTAssertEqual(Array(String(shown.characters).unicodeScalars), scalars, name, file: file, line: line)
}

private func startsAsItsKind(_ kind: CodeTokenKind, _ text: String, _ language: CodingLanguage?) -> Bool {
    let scalars = Array(text.unicodeScalars)
    guard let first = scalars.first else {
        return false
    }
    let asciiWord = scalars.allSatisfy { $0.isASCII && isWordScalar($0, language) }
    switch kind {
    case .comment:
        switch language {
        case .python:
            return text.hasPrefix("#")
        case .sql:
            return text.hasPrefix("--") || text.hasPrefix("/*")
        case nil:
            // The untagged reading also takes "# " for a comment.
            return text.hasPrefix("#") || text.hasPrefix("//") || text.hasPrefix("/*")
        default:
            return text.hasPrefix("//") || text.hasPrefix("/*")
        }
    case .string:
        // A quote, a JavaScript template's "}" or regular expression's "/", a C header's "<", or a
        // prefix of at most three letters (rb, u8R) and then a quote or a Rust raw string's "#".
        if "\"'`}/<".unicodeScalars.contains(first) {
            return true
        }
        let opener = scalars.prefix(5).firstIndex { "\"'#".unicodeScalars.contains($0) }
        return opener.map { $0 >= 1 && $0 <= 3 } ?? false
    case .number:
        return ("0"..."9").contains(first) || (first == "." && scalars.count > 1)
    case .keyword:
        return asciiWord || (first == "#" && (language == .c || language == .cpp))
    case .type:
        return asciiWord
    }
}

final class CodeTokenizerFuzzTests: XCTestCase {
    func testRandomCodeLikeTextKeepsTheInvariantsInEveryGrammar() {
        var generator = SeededGenerator(state: 20_261_230)
        for round in 0..<500 {
            let code = randomCode(&generator)
            for language in everyGrammar {
                assertInvariants(code, language, "round \(round)")
            }
        }
    }

    func testRandomUnicodeKeepsTheInvariantsInEveryGrammar() {
        var generator = SeededGenerator(state: 7_919)
        for round in 0..<300 {
            let code = randomScalars(&generator)
            for language in everyGrammar {
                assertInvariants(code, language, "round \(round)")
            }
        }
    }

    /// Every prefix of a real program, as a streaming answer shows it: each may stop inside a string,
    /// a comment, an escape or a raw string's delimiter.
    func testEveryPrefixOfAStreamingAnswerKeepsTheInvariants() {
        let samples: [(CodingLanguage, String)] = [
            (.python, "def f(s):\n    \"\"\"Doc \\\"x\\\".\"\"\"\n    return rb'\\x00' + f\"{s}\"  # end\n"),
            (.sql, "SELECT 'it''s', \"order\" FROM t -- c\n/* b */ WHERE x = 1.5e3;"),
            (.c, "#include <stdio.h>\nint main(void) { char c = '\\''; /* x */ return 0x1F; }"),
            (.cpp, "auto s = R\"delim(a )\" b)delim\"; auto n = 1'000; // done"),
            (.java, "String q = \"\"\"\n  SELECT \"if\"\n  \"\"\"; long n = 1_000L;"),
            (.javascript, "const t = `a ${b.map(x => `#${x}`)} c`; const r = /[/]x/g; // r"),
            (.typescript, "type T = { a: string }; let n: bigint = 10n; /* c */"),
            (.rust, "let r = r##\"a \"# b\"##; let c = b'\\''; fn f<'a>() {} /* a /* b */ */"),
            (.go, "q := `raw\nfor`; r := '\\''; x := 1.5e-3 // c")
        ]
        for (language, program) in samples {
            let scalars = Array(program.unicodeScalars)
            for end in 0...scalars.count {
                let prefix = String(String.UnicodeScalarView(scalars[0..<end]))
                assertInvariants(prefix, language, "prefix \(end)")
            }
        }
    }

    /// Inputs that make a scanner which re-reads its text take time in the square of the length:
    /// a regular expression that never closes, unclosed raw strings and comments, runs of hashes,
    /// deep template nesting, endless escapes. Each must take at most `allowance` times as long as
    /// ordinary code of the same length, plus a fixed margin for timer noise.
    ///
    /// A timing check on this Mac, not a proof: the bound is loose on purpose (the linear scan measured
    /// at most about 2.5 times ordinary code), while a quadratic scan of this length takes far longer
    /// (with the one-failed-attempt-per-line rule removed, a line of "/[" took 16 to 25 s against a
    /// bound of about 0.7 s, debug build, 2026-12-30).
    func testHostileInputsTakeTimeInProportionToTheirLength() {
        let length = 40_000
        let allowance = 40.0
        let margin = 0.25
        let hostile: [(CodingLanguage?, String, String)] = [
            (.javascript, "", "/["),
            (.typescript, "x = ", "(/["),
            (.javascript, "", "`${"),
            (.javascript, "`", "\\`"),
            (.javascript, "", "'\\"),
            (.cpp, "", "R\""),
            (.cpp, "R\"abcdefghijklmnop(", ")abcdefghijklmno\""),
            (.cpp, "", "u8R\"x"),
            (.c, "", "#include <"),
            (.c, "", "1'"),
            (.rust, "r", "#"),
            (.rust, "r#####\"", "\"####"),
            (.rust, "", "/*"),
            (.rust, "", "'a"),
            (.rust, "", "br#"),
            (.python, "'''", "\"\"\\"),
            (.python, "", "rb'"),
            (.sql, "'", "''"),
            (.sql, "", "\""),
            (.java, "\"\"\"", "\"\"\\"),
            (.go, "", "'\\"),
            (nil, "", "\"\\")
        ]
        var ordinaryTimes: [String: Double] = [:]
        for (language, prefix, unit) in hostile {
            let name = language?.displayName ?? "untagged"
            let ordinary: Double
            if let known = ordinaryTimes[name] {
                ordinary = known
            } else {
                ordinary = fastest(of: repeated("value = compute(alpha, 42) + beta\n", to: length), language)
                ordinaryTimes[name] = ordinary
            }
            let code = prefix + repeated(unit, to: length - prefix.unicodeScalars.count)
            let bound = allowance * ordinary + margin
            let seconds = fastest(of: code, language, stoppingUnder: bound)
            XCTAssertLessThan(seconds, bound, "\(name), \(prefix.debugDescription) + \(unit.debugDescription)…: "
                              + "\(seconds) s against \(ordinary) s for ordinary code")
        }
    }

    func testAHugeWordAndAHugeLineStayCheap() {
        let word = String(repeating: "a", count: 100_000)
        let line = String(repeating: "x ", count: 50_000)
        for language in everyGrammar {
            XCTAssertEqual(CodeTokenizer.tokens(in: word, language: language), [])
            XCTAssertEqual(CodeTokenizer.tokens(in: line, language: language), [])
        }
    }

    private func repeated(_ unit: String, to length: Int) -> String {
        let count = max(0, length / max(1, unit.unicodeScalars.count))
        return String(repeating: unit, count: count)
    }

    /// The fastest of up to three runs, in seconds, so one slow moment of the machine does not count.
    /// It stops at the first run under `bound`.
    private func fastest(of code: String, _ language: CodingLanguage?, stoppingUnder bound: Double = 0) -> Double {
        let clock = ContinuousClock()
        var best = Double.infinity
        for _ in 0..<3 {
            let elapsed = clock.measure {
                _ = CodeTokenizer.tokens(in: code, language: language)
            }
            let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
            best = min(best, seconds)
            if best < bound {
                break
            }
        }
        return best
    }
}
