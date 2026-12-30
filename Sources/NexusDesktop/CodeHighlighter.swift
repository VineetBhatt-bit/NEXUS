// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI

/// A colour as sRGB components from 0 to 1.
struct CodeRGB: Equatable, Sendable {
    let red: Double
    let green: Double
    let blue: Double
}

/// One token colour in Light and in Dark.
struct CodeColourPair: Equatable, Sendable {
    let light: CodeRGB
    let dark: CodeRGB
}

/// Colours the code in an answer's code blocks from `CodeTokenizer`'s tokens.
///
/// Each colour has at least 4.5:1 contrast with the code well in Light and in Dark, Increase
/// Contrast included (CodeHighlightTests computes it). Plain text keeps the view's own colour.
enum CodeHighlighter {
    /// Code of this many UTF-8 bytes or more is shown uncoloured, as before, so a huge answer cannot
    /// slow the view while it streams.
    static let colouringLimit = 50_000

    /// `code` with its tokens coloured, for a block whose fence names `fence` (such as "python"),
    /// or nil when it names none.
    static func attributed(_ code: String, fence: String?) -> AttributedString {
        guard code.utf8.count < colouringLimit else {
            return AttributedString(code)
        }
        let language = CodeTokenizer.language(forFence: fence)
        return attributed(code, tokens: CodeTokenizer.tokens(in: code, language: language))
    }

    /// `code` with each token's scalars coloured. The text itself is unchanged.
    static func attributed(_ code: String, tokens: [CodeToken]) -> AttributedString {
        let scalars = code.unicodeScalars
        var result = AttributedString()
        var cursor = scalars.startIndex
        var offset = 0
        for token in tokens {
            guard token.range.lowerBound >= offset,
                  let start = scalars.index(cursor, offsetBy: token.range.lowerBound - offset,
                                            limitedBy: scalars.endIndex),
                  let end = scalars.index(start, offsetBy: token.range.count, limitedBy: scalars.endIndex)
            else {
                continue
            }
            if cursor < start {
                result.append(AttributedString(String(String.UnicodeScalarView(scalars[cursor..<start]))))
            }
            var piece = AttributedString(String(String.UnicodeScalarView(scalars[start..<end])))
            piece.foregroundColor = colour(for: token.kind)
            result.append(piece)
            cursor = end
            offset = token.range.upperBound
        }
        if cursor < scalars.endIndex {
            result.append(AttributedString(String(String.UnicodeScalarView(scalars[cursor...]))))
        }
        return result
    }

    static func colour(for kind: CodeTokenKind) -> Color {
        switch kind {
        case .keyword:
            return keywordColour
        case .type:
            return typeColour
        case .string:
            return stringColour
        case .comment:
            return commentColour
        case .number:
            return numberColour
        }
    }

    static func pair(for kind: CodeTokenKind) -> CodeColourPair {
        switch kind {
        case .keyword:
            return CodeColourPair(light: CodeRGB(red: 0.60, green: 0.13, blue: 0.55),
                                  dark: CodeRGB(red: 1.00, green: 0.55, blue: 0.78))
        case .type:
            return CodeColourPair(light: CodeRGB(red: 0.05, green: 0.36, blue: 0.50),
                                  dark: CodeRGB(red: 0.40, green: 0.82, blue: 0.95))
        case .string:
            return CodeColourPair(light: CodeRGB(red: 0.70, green: 0.14, blue: 0.10),
                                  dark: CodeRGB(red: 1.00, green: 0.58, blue: 0.50))
        case .comment:
            return CodeColourPair(light: CodeRGB(red: 0.33, green: 0.37, blue: 0.41),
                                  dark: CodeRGB(red: 0.64, green: 0.69, blue: 0.74))
        case .number:
            return CodeColourPair(light: CodeRGB(red: 0.16, green: 0.10, blue: 0.75),
                                  dark: CodeRGB(red: 0.85, green: 0.78, blue: 0.45))
        }
    }

    // Built once, so every run of a kind carries the same colour value.
    private static let keywordColour = adaptive(pair(for: .keyword))
    private static let typeColour = adaptive(pair(for: .type))
    private static let stringColour = adaptive(pair(for: .string))
    private static let commentColour = adaptive(pair(for: .comment))
    private static let numberColour = adaptive(pair(for: .number))

    private static func adaptive(_ pair: CodeColourPair) -> Color {
        func nsColor(_ rgb: CodeRGB) -> NSColor {
            NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        }
        let light = nsColor(pair.light)
        let dark = nsColor(pair.dark)
        return Color(nsColor: NSColor(name: nil) { appearance in
            let names: [NSAppearance.Name] = [.aqua, .darkAqua]
            return appearance.bestMatch(from: names) == .darkAqua ? dark : light
        })
    }
}
