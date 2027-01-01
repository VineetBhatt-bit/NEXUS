// Copyright (c) 2026 Vineet Bhatt
//
// One rule for reading a code fence (desktopfixes review F4): the answer card's code blocks and the Coding
// page's "Copy generated code to editor" both use `CodeFence.parts(of:)`. A fence opened and closed on one
// line is a CommonMark inline code span: no language, all code. A line break that ends the text makes a block
// (FENCE-CR, kept), and a block's language is the first word of its opening line (CARD-LABEL). The pure tests
// are real. The card tests host `FormattedAnswer` offscreen and read SwiftUI's accessibility tree in process, as
// HistoryLimitTests does; how the card looks is not checked, and nothing reaches a model.
import AppKit
import SwiftUI
import XCTest
@testable import NexusDesktop

@MainActor
final class CodeFenceTests: XCTestCase {
    /// Three backticks, written out so no Markdown tool reads this file's strings as a fence.
    private let fence = "\u{60}\u{60}\u{60}"

    func testABlockNamesItsLanguageOnTheOpeningLine() {
        let tagged = CodeFence.parts(of: "python\ndef f():\n    return 1\n")
        XCTAssertEqual(tagged.language, "python")
        XCTAssertEqual(tagged.code, "def f():\n    return 1\n")
        let spaced = CodeFence.parts(of: " swift \nprint(1)\n")
        XCTAssertEqual(spaced.language, "swift", "Spaces around the language are not part of it")
        let untagged = CodeFence.parts(of: "\nline1\nline2\n")
        XCTAssertNil(untagged.language, "An untagged block has no language, not its first line of code")
        XCTAssertEqual(untagged.code, "line1\nline2\n")
        let windows = CodeFence.parts(of: "\r\nline1\r\nline2\r\n")
        XCTAssertNil(windows.language)
        XCTAssertEqual(windows.code, "line1\r\nline2\r\n", "A CRLF line break ends the opening line too")
    }

    /// The rule chosen for review F4: CommonMark reads a fence on one line as an inline code span, whose text is
    /// all code, so a first word that looks like a language name is kept.
    func testAOneLineFenceIsACodeSpanWithNoLanguage() {
        let span = CodeFence.parts(of: "python print(1)")
        XCTAssertNil(span.language)
        XCTAssertEqual(span.code, "python print(1)")
        XCTAssertEqual(CodeFence.parts(of: "print(1)").code, "print(1)")
    }

    func testACodeSpanLosesOneSpaceAtEachEndAsInCommonMark() {
        XCTAssertEqual(CodeFence.parts(of: " print(1) ").code, "print(1)")
        XCTAssertEqual(CodeFence.parts(of: "  a  ").code, " a ", "Only one space at each end")
        XCTAssertEqual(CodeFence.parts(of: " a").code, " a", "Only when both ends have one")
        XCTAssertEqual(CodeFence.parts(of: "a ").code, "a ")
        XCTAssertEqual(CodeFence.parts(of: "   ").code, "   ", "Only spaces are kept as they are")
    }

    /// FENCE-CR, confirmed and kept: a fence whose only line break ends its text is a block with no code, whether
    /// the break is an LF, a CR or a CRLF, as CommonMark reads an opening line followed by the closing marker. So a
    /// line of code before a final CR is the block's info string, as "python" is: the card shows an empty block
    /// and "Copy generated code to editor" offers nothing. Reading a final break as part of a one-line fence
    /// instead would copy "python" from a tagged empty fence, the bug VER-12 fixed (GeneratedCodeTests).
    func testAFinalLineBreakMakesABlockWhateverItsKind() {
        for ending in ["\n", "\r", "\r\n"] {
            let tagged = CodeFence.parts(of: "python" + ending)
            XCTAssertEqual(tagged.language, "python", ending.debugDescription)
            XCTAssertEqual(tagged.code, "", ending.debugDescription)
            XCTAssertNil(CodingSession.generatedCode(in: fence + "python" + ending + fence), ending.debugDescription)
            let code = CodeFence.parts(of: "print(1)" + ending)
            XCTAssertEqual(code.language, "print(1)", "The line is the info string: \(ending.debugDescription)")
            XCTAssertEqual(code.code, "", ending.debugDescription)
        }
        let span = CodeFence.parts(of: "print(1)")
        XCTAssertNil(span.language, "Control: with no line break it is a code span")
        XCTAssertEqual(span.code, "print(1)")
    }

    /// Regression (CARD-LABEL): the language was the whole opening line, so an info string with more than the
    /// language, such as "python title=x", was the card's label and its Copy button's name. As in CommonMark, the
    /// first word of the info string is the language. The code is unchanged.
    func testTheFirstWordOfTheInfoStringIsTheLanguage() {
        let titled = CodeFence.parts(of: "python title=x\nprint(1)\n")
        XCTAssertEqual(titled.language, "python")
        XCTAssertEqual(titled.code, "print(1)\n")
        XCTAssertEqual(CodeFence.parts(of: " js\t{.numberLines}\nx\n").language, "js", "A tab ends the word too")
        XCTAssertEqual(CodeFence.parts(of: "swift\nx\n").language, "swift", "Control: one word is kept whole")
    }

    /// The Coding page copies what the card shows for the same fence.
    func testTheCodingPageCopiesWhatTheCardShows() {
        for body in ["python print(1)", " print(1) ", "python\nprint(1)\n", "\nfirst()\nsecond()\n",
                     "python title=x\nprint(1)\n"] {
            XCTAssertEqual(CodingSession.generatedCode(in: "Try " + fence + body + fence),
                           CodeFence.parts(of: body).code, body.debugDescription)
        }
    }

    /// Every label and string value in the card's accessibility tree.
    private func texts(of answer: String) -> [String] {
        let view = FormattedAnswer(text: answer).frame(width: 600)
        let window = AccessibilityTree.host(view, size: NSSize(width: 640, height: 600), in: self)
        var found: [String] = []
        let valueSelector = NSSelectorFromString("accessibilityValue")
        func visit(_ node: AnyObject) {
            if let label = node.accessibilityLabel?() ?? nil, !label.isEmpty {
                found.append(label)
            }
            if node.responds(to: valueSelector),
               let value = node.perform(valueSelector)?.takeUnretainedValue() as? String, !value.isEmpty {
                found.append(value)
            }
            for child in (node.accessibilityChildren?() ?? nil) ?? [] {
                visit(child as AnyObject)
            }
        }
        for child in window.contentView?.accessibilityChildren() ?? [] {
            visit(child as AnyObject)
        }
        return found
    }

    /// Regression (review F4, consistency): the card named an untagged block after its first line of code, and a
    /// one-line fence after all of its text, so their Copy buttons read "Copy line1 code" and "Copy python print(1)
    /// code". Both have no language now, as the copy to the editor assumes.
    func testTheCardNamesNoLanguageForAnUntaggedBlockOrAOneLineFence() {
        let untagged = texts(of: "Here:\n" + fence + "\nline1\nline2\n" + fence)
        XCTAssertTrue(untagged.contains("Copy code"), "\(untagged)")
        XCTAssertFalse(untagged.contains { $0.hasPrefix("Copy line1") }, "\(untagged)")
        XCTAssertTrue(untagged.contains { $0.contains("line1") && $0.contains("line2") }, "Control: the code shows")

        let span = texts(of: "Run " + fence + "python print(1)" + fence + " to check.")
        XCTAssertTrue(span.contains("Copy code"), "\(span)")
        XCTAssertFalse(span.contains { $0.hasPrefix("Copy python") }, "\(span)")
        XCTAssertTrue(span.contains("python print(1)"), "The code span's text is shown whole: \(span)")

        let tagged = texts(of: fence + "python\nprint(1)\n" + fence)
        XCTAssertTrue(tagged.contains("Copy python code"), "Control: a tagged block names its language: \(tagged)")
    }

    /// Regression (CARD-LABEL): the card's label and its Copy button named the whole opening line, "python
    /// title=x". They name the first word only, and the card shows the code the Coding page copies.
    func testTheCardNamesOnlyTheFirstWordOfTheInfoString() {
        let card = texts(of: fence + "python title=x\nprint(1)\n" + fence)
        XCTAssertTrue(card.contains("Copy python code"), "\(card)")
        XCTAssertTrue(card.contains("python"), "The label names the language: \(card)")
        XCTAssertFalse(card.contains { $0.contains("title=x") }, "\(card)")
        XCTAssertTrue(card.contains("print(1)"), "Control: the code shows: \(card)")
    }
}
