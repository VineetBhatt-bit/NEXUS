// Copyright (c) 2026 Vineet Bhatt
//
// VER-12: "Copy generated code to editor" on the Coding page takes the code of the answer's first
// fence. `CodingSession.generatedCode(in:)` is a pure function and is tested on its own; the last test
// runs it on an answer from a fake engine (mocked: FakeEngine, a temporary vault and a fake runner, see
// TestDoubles.swift). Nothing reaches a model or a container.
import XCTest
@testable import NexusDesktop

@MainActor
final class GeneratedCodeTests: WorkspaceTestCase {
    /// Three backticks, written out so no Markdown tool reads this file's strings as a fence.
    private let fence = "\u{60}\u{60}\u{60}"

    /// Regression (VER-12): the old split dropped the empty language line and then kept only what followed
    /// the first line break, so an untagged fence holding `line1` and `line2` gave only `line2`.
    func testAnUntaggedMultiLineFenceKeepsItsFirstLine() {
        let answer = "Here is the code.\n" + fence + "\nline1\nline2\n" + fence + "\nDone."
        XCTAssertEqual(CodingSession.generatedCode(in: answer), "line1\nline2\n")
    }

    func testATaggedMultiLineFenceDropsOnlyItsLanguageLine() {
        let answer = fence + "python\ndef f():\n    return 1\n" + fence
        XCTAssertEqual(CodingSession.generatedCode(in: answer), "def f():\n    return 1\n")
    }

    func testSingleLineFences() {
        XCTAssertEqual(CodingSession.generatedCode(in: fence + "swift\nprint(1)\n" + fence), "print(1)\n",
                       "Tagged, one line of code")
        XCTAssertEqual(CodingSession.generatedCode(in: fence + "\nprint(1)\n" + fence), "print(1)\n",
                       "Untagged, one line of code")
        XCTAssertEqual(CodingSession.generatedCode(in: "Use " + fence + "print(1)" + fence + "."), "print(1)",
                       "A fence on one line holds only code")
    }

    /// The rule chosen for desktopfixes review F4: a fence on one line is a CommonMark inline code span, all of it
    /// code, so a first word that looks like a language name is copied too, as the answer card shows it.
    func testATaggedLookingOneLineFenceIsCopiedWhole() {
        XCTAssertEqual(CodingSession.generatedCode(in: fence + "python print(1)" + fence), "python print(1)")
        XCTAssertEqual(CodingSession.generatedCode(in: fence + " print(1) " + fence), "print(1)",
                       "One space at each end is dropped, as in a code span")
        XCTAssertNil(CodingSession.generatedCode(in: fence + "   " + fence), "Only spaces offer no code")
    }

    func testAnAnswerWithoutACompleteFenceOffersNoCode() {
        XCTAssertNil(CodingSession.generatedCode(in: ""))
        XCTAssertNil(CodingSession.generatedCode(in: "Use a heap: push each item, then pop the smallest."))
        XCTAssertNil(CodingSession.generatedCode(in: "Streaming:\n" + fence + "python\nprint(1)\n"),
                     "An unclosed fence, as while the answer streams")
    }

    func testAFenceWithOnlyBlankLinesOffersNoCode() {
        // The old split copied the language name itself from a tagged empty fence.
        XCTAssertNil(CodingSession.generatedCode(in: fence + "python\n" + fence))
        XCTAssertNil(CodingSession.generatedCode(in: fence + "\n\n  \n" + fence))
    }

    func testOnlyTheFirstFenceIsTakenAndIndentationIsKept() {
        let answer = "First:\n" + fence + "\n  indented()\nnext()\n" + fence + "\nThen:\n" + fence
            + "python\nother()\n" + fence
        XCTAssertEqual(CodingSession.generatedCode(in: answer), "  indented()\nnext()\n")
    }

    func testWindowsLineBreaksEndTheLanguageLineToo() {
        let answer = fence + "\r\nline1\r\nline2\r\n" + fence
        XCTAssertEqual(CodingSession.generatedCode(in: answer), "line1\r\nline2\r\n")
    }

    /// Mocked flow: the fake engine's answer reaches the Coding page, whose button would copy both lines.
    func testACodingAnswerWithAnUntaggedFenceGivesItsWholeCode() async throws {
        let engine = FakeEngine()
        await engine.set(reply: "Try this:\n" + fence + "\nfirst = 1\nsecond = 2\n" + fence)
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("Add two numbers", as: .algorithms, page: .coding)
        await finish(workspace)
        XCTAssertEqual(workspace.runKind, .coding)
        XCTAssertEqual(CodingSession.generatedCode(in: workspace.answer), "first = 1\nsecond = 2\n")
    }
}
