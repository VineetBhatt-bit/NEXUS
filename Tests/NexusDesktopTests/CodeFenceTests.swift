// Copyright (c) 2026 Vineet Bhatt
//
// One rule for reading a code fence (desktopfixes review F4): the answer card's code blocks and the Coding
// page's "Copy generated code to editor" both use `CodeFence.parts(of:)`. A fence opened and closed on one
// line is a CommonMark inline code span: no language, all code. The pure tests are real. The card tests host
// `FormattedAnswer` offscreen and read SwiftUI's accessibility tree in process, as HistoryLimitTests does;
// how the card looks is not checked, and nothing reaches a model.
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

    /// The Coding page copies what the card shows for the same fence.
    func testTheCodingPageCopiesWhatTheCardShows() {
        for body in ["python print(1)", " print(1) ", "python\nprint(1)\n", "\nfirst()\nsecond()\n"] {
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
}
