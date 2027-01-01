// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// How the app reads one Markdown code fence. The answer card's code blocks (`FormattedAnswer`) and the
/// Coding page's "Copy generated code to editor" (`CodingSession.generatedCode(in:)`) both use it, so the
/// code that button copies is the code the card shows, and what the block's own Copy button copies (VER-12).
enum CodeFence {
    /// Three backticks, the marker that opens and closes a fence.
    static let marker = "\u{60}\u{60}\u{60}"

    /// The language and the code of `body`, the text between an opening and a closing marker.
    ///
    /// - With a line break, the fence is a code block. Its opening line is the info string: as in CommonMark,
    ///   its first word names the language and the rest is not used (CARD-LABEL), and a blank opening line
    ///   names none. The code is everything after that line's break, as it came. A break that ends the text
    ///   counts too, an LF, a CR or a CRLF alike, as CommonMark reads an opening line followed by the closing
    ///   marker: an empty block, so a tagged empty fence offers no code (VER-12). The same reading makes one
    ///   line of code before a final break the info string of an empty block (FENCE-CR, kept).
    /// - With none, the fence opened and closed on one line. CommonMark reads that as an inline code span,
    ///   not a code block, because an opening line's info string may not contain a backtick. A code span
    ///   has no language, so all of its text is code: a first word that looks like a language name, as in
    ///   three backticks, `python print(1)`, three backticks, is kept. As in a code span, one space is
    ///   removed from each end when the text both starts and ends with a space and is not only spaces.
    static func parts(of body: String) -> (language: String?, code: String) {
        guard let lineEnd = body.firstIndex(where: \.isNewline) else {
            return (nil, spanContent(body))
        }
        let language = body[..<lineEnd].split(whereSeparator: \.isWhitespace).first.map(String.init)
        return (language, String(body[body.index(after: lineEnd)...]))
    }

    /// A one-line fence's text as a CommonMark code span's content.
    private static func spanContent(_ text: String) -> String {
        guard text.hasPrefix(" "), text.hasSuffix(" "), text.contains(where: { $0 != " " }) else {
            return text
        }
        return String(text.dropFirst().dropLast())
    }
}
