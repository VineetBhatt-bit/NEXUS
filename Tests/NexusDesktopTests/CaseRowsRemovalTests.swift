// Copyright (c) 2026 Vineet Bhatt
//
// DESK-9: the Coding page drew its test cases with `ForEach($studio.caseRows)`, whose row bindings SwiftUI makes by
// position. Text that reached a row's box after that row was removed, or after a row above it was, went to a
// position that no longer existed (a crash: "Index out of range") or that now held another row, whose text it
// replaced. The boxes are now bound by each row's id (`CodingPanel.caseField`).
// These tests host the real Coding page in an offscreen window that is never shown. They add and remove rows
// through the page's own buttons and through the model, and deliver text to a row's real text view
// (`NSTextView.insertText`) while or after its row is removed. Mocked: `WorkspaceTestCase` supplies a temporary
// vault, fake engine, runner, key store and `FakeCaptureService`; nothing is run. The boxes are read through
// SwiftUI's accessibility tree. What this cannot show: whether real clicks and key presses in a shown window, or
// text input that arrives later (dictation, an input method, a correction), ever reach a removed row's box; the
// text is delivered to the text view directly (docs/ON_SCREEN_CHECKS.md, Part 15).
import AppKit
import SwiftUI
import XCTest
@testable import NexusDesktop

@MainActor
final class CaseRowsRemovalTests: WorkspaceTestCase {
    /// The Coding page in an offscreen window that can hold keyboard focus, with SwiftUI's accessibility tree on.
    private func host(_ workspace: Workspace) -> NSWindow {
        AccessibilityTree.turnOn(for: self)
        let page = ScrollView {
            CodingPanel()
                .frame(width: 900)
        }
        .environmentObject(workspace)
        let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 940, height: 2_400),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: page)
        AccessibilityTree.settle(window)
        addTeardownBlock {
            MainActor.assumeIsolated {
                window.close()
            }
        }
        return window
    }

    /// The test-case boxes the page shows, in order, as (name, text). Each row is drawn twice inside `ViewThatFits`,
    /// but only the layout that fits is in the tree.
    private func boxes(in window: NSWindow) -> [(name: String, text: String)] {
        var found: [(String, String)] = []
        let valueSelector = NSSelectorFromString("accessibilityValue")
        func visit(_ node: AnyObject) {
            if let name = node.accessibilityLabel?() ?? nil, name.contains(", test case ") {
                var text = ""
                if node.responds(to: valueSelector) {
                    text = node.perform(valueSelector)?.takeUnretainedValue() as? String ?? ""
                }
                if !name.hasPrefix("Remove") {
                    found.append((name, text))
                }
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

    /// What the page should show for the model's rows: two named boxes per row, numbered from 1.
    private func expectedBoxes(_ rows: [CaseRow]) -> [String] {
        rows.enumerated().flatMap { offset, row in
            ["Standard input, test case \(offset + 1): \(row.input)",
             "Expected output, test case \(offset + 1): \(row.expected)"]
        }
    }

    private func assertInStep(_ workspace: Workspace, _ window: NSWindow, _ context: String,
                              file: StaticString = #filePath, line: UInt = #line) {
        let shown = boxes(in: window).map { "\($0.name): \($0.text)" }
        XCTAssertEqual(shown, expectedBoxes(workspace.caseRows), context, file: file, line: line)
    }

    private func textView(in view: NSView, holding text: String) -> NSTextView? {
        if let found = view as? NSTextView, found.string == text {
            return found
        }
        for child in view.subviews {
            if let found = textView(in: child, holding: text) {
                return found
            }
        }
        return nil
    }

    private func rows(_ count: Int) -> [CaseRow] {
        (1...count).map { CaseRow(input: "in-\($0)", expected: "out-\($0)") }
    }

    /// Rows added and removed with the page's own buttons, the last, the first and a middle one, stay in step with
    /// the model: each box shows its own row's text under its own number.
    func testTheButtonsAddAndRemoveRowsInStep() {
        let workspace = makeWorkspace()
        workspace.draftCode = "print(1)"
        let window = host(workspace)
        assertInStep(workspace, window, "Control: one empty row")
        for _ in 0..<7 {
            XCTAssertTrue(AccessibilityTree.press("Add test case", in: window), "No Add test case button")
        }
        XCTAssertEqual(workspace.caseRows.count, 8)
        for index in workspace.caseRows.indices {
            workspace.caseRows[index].input = "in-\(index + 1)"
            workspace.caseRows[index].expected = "out-\(index + 1)"
        }
        AccessibilityTree.settle(window)
        assertInStep(workspace, window, "Eight rows")

        for number in [8, 1, 3, 5, 1] {
            XCTAssertTrue(AccessibilityTree.press("Remove test case \(number)", in: window),
                          "No Remove test case \(number) button")
            assertInStep(workspace, window, "After removing test case \(number)")
        }
        XCTAssertEqual(workspace.caseRows.map(\.input), ["in-3", "in-5", "in-6"])
    }

    /// Many quick changes to the model, several in one run-loop turn before the page redraws: adding, removing the
    /// last, the first or a middle row, and editing. After each burst the page is in step with the model.
    func testQuickBurstsOfChangesKeepThePageInStep() {
        let workspace = makeWorkspace()
        workspace.caseRows = rows(4)
        let window = host(workspace)
        assertInStep(workspace, window, "Control: four rows")
        var seed: UInt64 = 0x5EED_0009
        func next(_ bound: Int) -> Int {
            // A fixed sequence (a linear congruential generator), so a failure can be repeated.
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((seed >> 33) % UInt64(bound))
        }
        var label = 100
        for burst in 0..<60 {
            for _ in 0..<(1 + next(5)) {
                label += 1
                switch next(5) {
                case 0 where workspace.caseRows.count < 8:
                    workspace.caseRows.append(CaseRow(input: "in-\(label)", expected: "out-\(label)"))
                case 1 where workspace.caseRows.count > 1:
                    workspace.caseRows.removeLast()
                case 2 where workspace.caseRows.count > 1:
                    workspace.caseRows.removeFirst()
                case 3 where workspace.caseRows.count > 1:
                    workspace.caseRows.remove(at: next(workspace.caseRows.count))
                default:
                    let index = next(workspace.caseRows.count)
                    workspace.caseRows[index].input = "edit-\(label)"
                }
            }
            AccessibilityTree.settle(window)
            assertInStep(workspace, window, "After burst \(burst)")
        }
    }

    /// The Coding page with three rows, "in-1" to "in-3", and keyboard focus in the Standard input box holding `text`,
    /// with the insertion point at its end.
    private func focusedPage(_ workspace: Workspace, box text: String) throws -> (NSWindow, NSTextView) {
        workspace.caseRows = rows(3)
        let window = host(workspace)
        assertInStep(workspace, window, "Control: three rows")
        let box = try XCTUnwrap(textView(in: window.contentView!, holding: text), "No text view holding \(text)")
        XCTAssertTrue(window.makeFirstResponder(box), "Control: the box took keyboard focus")
        box.setSelectedRange(NSRange(location: text.count, length: 0))
        return (window, box)
    }

    private func type(_ text: String, into box: NSTextView) {
        box.insertText(text, replacementRange: box.selectedRange())
    }

    /// Control: text typed into a row's box reaches that row.
    func testTextTypedIntoARowsBoxReachesThatRow() throws {
        let workspace = makeWorkspace()
        let (window, box) = try focusedPage(workspace, box: "in-3")
        type("a", into: box)
        AccessibilityTree.settle(window)
        XCTAssertEqual(workspace.caseRows.map(\.input), ["in-1", "in-2", "in-3a"])
        assertInStep(workspace, window, "After typing")
    }

    /// Regression (DESK-9): the last row is removed and text reaches its box in the same run-loop turn, before the
    /// page redraws. Its binding pointed at the third position of two: the test process crashed with "Index out of
    /// range". The text is now dropped.
    func testTextForTheLastRowRemovedInTheSameTurnIsDropped() throws {
        let workspace = makeWorkspace()
        let (window, box) = try focusedPage(workspace, box: "in-3")
        workspace.caseRows.removeLast()
        type("b", into: box)
        AccessibilityTree.settle(window)
        XCTAssertEqual(workspace.caseRows.map(\.input), ["in-1", "in-2"])
        XCTAssertEqual(workspace.caseRows.map(\.expected), ["out-1", "out-2"])
        assertInStep(workspace, window, "After removing the focused last row")
    }

    /// Regression (DESK-9): the focused last row is removed with its own button and the page redraws; text then
    /// reaches the removed box's text view, which is out of the window. It crashed the same way; it is now dropped.
    func testTextForTheLastRowAfterItsButtonRemovedItIsDropped() throws {
        let workspace = makeWorkspace()
        let (window, box) = try focusedPage(workspace, box: "in-3")
        XCTAssertTrue(AccessibilityTree.press("Remove test case 3", in: window), "No Remove test case 3 button")
        XCTAssertNil(box.window, "Control: the removed row's box left the window")
        type("c", into: box)
        AccessibilityTree.settle(window)
        XCTAssertEqual(workspace.caseRows.map(\.input), ["in-1", "in-2"])
        assertInStep(workspace, window, "After removing the focused last row with its button")
    }

    /// Regression (DESK-9): the focused middle row is removed with its own button, and text then reaches its removed
    /// box. Its binding pointed at the second position, which now held the third row: that row's input was
    /// replaced by the removed row's text ("in-2x"). It is now dropped, and the third row keeps its text.
    func testTextForARemovedMiddleRowDoesNotReplaceTheRowAfterIt() throws {
        let workspace = makeWorkspace()
        let (window, box) = try focusedPage(workspace, box: "in-2")
        XCTAssertTrue(AccessibilityTree.press("Remove test case 2", in: window), "No Remove test case 2 button")
        type("x", into: box)
        AccessibilityTree.settle(window)
        XCTAssertEqual(workspace.caseRows.map(\.input), ["in-1", "in-3"], "Text replaced another row's")
        assertInStep(workspace, window, "After removing the focused middle row")
    }

    /// Regression (DESK-9): a row above the focused one is removed and text reaches the focused box in the same turn.
    /// Its binding still pointed at the third position, of two: a crash. The text now reaches its own row.
    func testTextForARowBelowARemovedOneReachesThatRow() throws {
        let workspace = makeWorkspace()
        let (window, box) = try focusedPage(workspace, box: "in-3")
        workspace.caseRows.remove(at: 1)
        type("b", into: box)
        AccessibilityTree.settle(window)
        XCTAssertEqual(workspace.caseRows.map(\.input), ["in-1", "in-3b"])
        assertInStep(workspace, window, "After removing the row above the focused one")
    }
}
