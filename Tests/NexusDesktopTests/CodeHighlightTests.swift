// Copyright (c) 2026 Vineet Bhatt
//
// The code view's colouring: the coloured text is the code unchanged, each token's scalars carry its
// kind's colour and plain text none, the fence picks the language, the view's one-argument form
// still works, a huge block is left plain, and every token colour reads at 4.5:1 or more on the
// code well. Not mocked: these run the real `CodeHighlighter`, `CodeTokenizer` and `NexusTheme`
// colours. The contrast test computes WCAG ratios from the resolved colours; it does not render
// or look at the screen.
import AppKit
import NexusVerification
import SwiftUI
import XCTest
@testable import NexusDesktop

private typealias ForegroundColour = AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute

/// The colour of each scalar of `shown`, nil for plain text.
private func scalarColours(_ shown: AttributedString) -> [Color?] {
    var colours: [Color?] = []
    for run in shown.runs {
        let count = shown.unicodeScalars[run.range].count
        colours += Array(repeating: run[ForegroundColour.self], count: count)
    }
    return colours
}

/// The colour each scalar of `code` should have, from the tokenizer's tokens.
private func expectedColours(_ code: String, _ tokens: [CodeToken]) -> [Color?] {
    var colours = [Color?](repeating: nil, count: code.unicodeScalars.count)
    for token in tokens {
        for offset in token.range {
            colours[offset] = CodeHighlighter.colour(for: token.kind)
        }
    }
    return colours
}

final class CodeHighlightTests: XCTestCase {
    private let samples: [(String, String)] = [
        ("python", "def f(s: str) -> int:\n    return len(s)  # if é\n"),
        ("sql", "SELECT 'if' FROM t -- where\n"),
        ("c", "#include <stdio.h>\nint main(void) { return 0; }"),
        ("cpp", "auto s = R\"(if)\"; // 中文"),
        ("java", "public static void main(String[] a) { /* x */ }"),
        ("js", "const t = `a ${b} c`; // 👩‍💻"),
        ("ts", "let n: number = 1.5e3;"),
        ("rust", "fn f<'a>(x: &'a str) -> u8 { b'x' }"),
        ("go", "func f() string { return `raw` }"),
        ("swift", "let s = \"e\u{301}\" // unknown fence")
    ]

    func testColouringKeepsTheCodeAndColoursEachTokenByKind() {
        for (fence, code) in samples {
            let shown = CodeHighlighter.attributed(code, fence: fence)
            XCTAssertEqual(Array(String(shown.characters).unicodeScalars), Array(code.unicodeScalars), fence)
            let tokens = CodeTokenizer.tokens(in: code, language: CodeTokenizer.language(forFence: fence))
            XCTAssertFalse(tokens.isEmpty, fence)
            XCTAssertEqual(scalarColours(shown), expectedColours(code, tokens), fence)
        }
    }

    func testTheKindsHaveDistinctColours() {
        let kinds: [CodeTokenKind] = [.keyword, .type, .string, .comment, .number]
        for (index, kind) in kinds.enumerated() {
            for other in kinds[(index + 1)...] {
                XCTAssertNotEqual(CodeHighlighter.pair(for: kind).light, CodeHighlighter.pair(for: other).light)
                XCTAssertNotEqual(CodeHighlighter.pair(for: kind).dark, CodeHighlighter.pair(for: other).dark)
            }
        }
    }

    func testTheFencePicksTheLanguage() {
        let code = "x = 1  #if"
        let python = scalarColours(FormattedAnswer.highlight(code, language: "python"))
        XCTAssertEqual(python.last ?? nil, CodeHighlighter.colour(for: .comment))
        // Untagged code gets the cautious C-like reading, where "#" with no blank after it opens no comment.
        let untagged = scalarColours(FormattedAnswer.highlight(code))
        XCTAssertEqual(untagged.last ?? nil, CodeHighlighter.colour(for: .keyword))
    }

    func testTheViewsOneArgumentFormIsTheUntaggedReading() {
        let code = "func main() { let s = \"if\"; return 1 } // done"
        XCTAssertEqual(FormattedAnswer.highlight(code), CodeHighlighter.attributed(code, fence: nil))
    }

    func testABlockAtTheLimitIsShownPlain() {
        let line = "if x: return 1\n"
        let under = String(repeating: line, count: (CodeHighlighter.colouringLimit - 1) / line.utf8.count)
        XCTAssertLessThan(under.utf8.count, CodeHighlighter.colouringLimit)
        XCTAssertTrue(scalarColours(CodeHighlighter.attributed(under, fence: "python")).contains { $0 != nil })

        let over = under + String(repeating: "x", count: CodeHighlighter.colouringLimit - under.utf8.count)
        XCTAssertEqual(over.utf8.count, CodeHighlighter.colouringLimit)
        let shown = CodeHighlighter.attributed(over, fence: "python")
        XCTAssertEqual(String(shown.characters), over)
        XCTAssertTrue(scalarColours(shown).allSatisfy { $0 == nil })
    }

    /// Each token colour against the code well, as drawn on a card and on the page, in Light, Dark and
    /// both Increase Contrast appearances: at least 4.5:1, the WCAG AA level for body text.
    func testEveryTokenColourHasStandardContrastOnTheCodeWell() throws {
        let appearances: [NSAppearance.Name] = [.aqua, .darkAqua, .accessibilityHighContrastAqua,
                                                .accessibilityHighContrastDarkAqua]
        let kinds: [CodeTokenKind] = [.keyword, .type, .string, .comment, .number]
        for name in appearances {
            let appearance = try XCTUnwrap(NSAppearance(named: name))
            for base in [NexusTheme.surface, NexusTheme.canvas] {
                let well = try resolved(NexusTheme.well, in: appearance)
                let ground = try resolved(base, in: appearance)
                // The colours really were resolved for this appearance: a dark ground in Dark only.
                let dark = name == .darkAqua || name == .accessibilityHighContrastDarkAqua
                XCTAssertEqual(luminance(ground) < 0.2, dark, "\(name.rawValue)")
                let background = composite(well, over: ground)
                for kind in kinds {
                    let text = try resolved(CodeHighlighter.colour(for: kind), in: appearance)
                    let ratio = contrast(text, background)
                    XCTAssertGreaterThanOrEqual(ratio, 4.5, "\(kind) in \(name.rawValue): \(ratio):1")
                }
            }
        }
    }

    /// The colour's sRGB components and alpha as `appearance` draws it.
    private func resolved(_ colour: Color, in appearance: NSAppearance) throws -> [Double] {
        var components: [Double]?
        appearance.performAsCurrentDrawingAppearance {
            if let rgb = NSColor(colour).usingColorSpace(.sRGB) {
                components = [rgb.redComponent, rgb.greenComponent, rgb.blueComponent, rgb.alphaComponent]
                    .map(Double.init)
            }
        }
        return try XCTUnwrap(components, "\(colour) has no sRGB form")
    }

    /// `top`, with its alpha, over an opaque `bottom`.
    private func composite(_ top: [Double], over bottom: [Double]) -> [Double] {
        let alpha = top[3]
        return (0..<3).map { top[$0] * alpha + bottom[$0] * (1 - alpha) }
    }

    /// The WCAG 2.1 relative luminance of an sRGB colour with components from 0 to 1.
    private func luminance(_ rgb: [Double]) -> Double {
        let linear = rgb.prefix(3).map { value -> Double in
            value <= 0.040_45 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }

    /// The WCAG 2.1 contrast ratio of two sRGB colours with components from 0 to 1.
    private func contrast(_ first: [Double], _ second: [Double]) -> Double {
        let lighter = max(luminance(first), luminance(second))
        let darker = min(luminance(first), luminance(second))
        return (lighter + 0.05) / (darker + 0.05)
    }
}
