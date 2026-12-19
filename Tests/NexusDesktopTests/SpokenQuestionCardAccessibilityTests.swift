// Copyright (c) 2026 Vineet Bhatt
//
// What assistive apps read from the line checkboxes of the spoken-question review card (DESK-R1,
// the M3 "empty accessibility value" defect). Mocked: a temporary vault, a fake engine and a fake
// capture service stand in for the real ones, and the lines are built in the test, so no
// microphone, recognizer, model or network is involved.
//
// The card is hosted offscreen and its accessibility tree is read in process, as
// AnswerPanelTests does. On macOS 27, SwiftUI gives a checkbox's `accessibilityValue` to
// assistive apps as its value description, and keeps the ticked state (1 or 0) as its value. A
// value description, even an empty one, is what VoiceOver may speak instead of "checked" or
// "unchecked". This is SwiftUI's tree, not VoiceOver's speech: what VoiceOver says stays an
// on-screen check (DESK-R1.6).
import AppKit
import SwiftUI
import XCTest
@testable import NexusCapture
@testable import NexusDesktop

@MainActor
final class SpokenQuestionCardAccessibilityTests: WorkspaceTestCase {
    private struct Checkbox {
        let label: String
        /// The checkbox's value: its state, 1 ticked and 0 not, or nil if it is not a number.
        let state: Int?
        /// What replaces the state's description for assistive apps, or nil when nothing does.
        let valueDescription: String?
    }

    /// The card for `review`, offscreen, with its accessibility tree turned on.
    ///
    /// SwiftUI builds that tree only while an assistive app is connected. VoiceOver tells an app
    /// by setting the `AXEnhancedUserInterface` attribute on it, which is not public API. This sets
    /// it for the test process and clears it after the test.
    private func hostCard(_ workspace: Workspace, review: SpokenQuestionReview) -> NSView {
        _ = NSApplication.shared
        let setter = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        let attribute = "AXEnhancedUserInterface"
        _ = NSApp.perform(setter, with: true as NSNumber, with: attribute)
        addTeardownBlock {
            MainActor.assumeIsolated {
                _ = NSApp.perform(setter, with: false as NSNumber, with: attribute)
            }
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 1_200),
                              styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let card = SpokenQuestionCard(capture: workspace.capture, review: review)
            .environmentObject(workspace)
            .frame(width: 600)
        let host = NSHostingView(rootView: card)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        addTeardownBlock {
            MainActor.assumeIsolated {
                window.close()
            }
        }
        return host
    }

    /// Every checkbox in the tree, in order.
    private func checkboxes(in view: NSView) -> [Checkbox] {
        view.layoutSubtreeIfNeeded()
        var found: [Checkbox] = []
        let valueSelector = NSSelectorFromString("accessibilityValue")
        let descriptionSelector = NSSelectorFromString("accessibilityValueDescription")
        func read(_ selector: Selector, of node: AnyObject) -> AnyObject? {
            guard node.responds(to: selector) else {
                return nil
            }
            return node.perform(selector)?.takeUnretainedValue()
        }
        func visit(_ node: AnyObject) {
            let role = (node.accessibilityRole?() ?? nil)?.rawValue ?? ""
            if role == NSAccessibility.Role.checkBox.rawValue {
                let value = read(valueSelector, of: node)
                let state = value is String ? nil : (value as? NSNumber)?.intValue
                found.append(Checkbox(label: (node.accessibilityLabel?() ?? nil) ?? "",
                                      state: state,
                                      valueDescription: read(descriptionSelector, of: node) as? String))
            }
            for child in (node.accessibilityChildren?() ?? nil) ?? [] {
                visit(child as AnyObject)
            }
        }
        for child in view.accessibilityChildren() ?? [] {
            visit(child as AnyObject)
        }
        return found
    }

    private func line(_ text: String, final: Bool = true,
                      source: String = TranscriptLine.systemAudio) -> TranscriptLine {
        TranscriptLine(source: source, text: text, isFinal: final)
    }

    /// The regression test for the empty value: a finished line's checkbox reports whether it is
    /// ticked, and has no value description, empty or not, that could replace that state.
    func testAFinishedLineLeavesItsTickedStateToTheCheckbox() throws {
        let workspace = makeWorkspace()
        workspace.authorized = true
        let background = line("We use Postgres for orders.")
        let question = line("Why would the order query be slow?")
        let mine = line("I would look at the plan.", source: TranscriptLine.microphone)
        let review = try XCTUnwrap(SpokenQuestionReview(lines: [background, question, mine]))
        workspace.spokenReview = review
        XCTAssertEqual(review.selected, [background.id, question.id], "The default selection changed")

        let boxes = checkboxes(in: hostCard(workspace, review: review))
        XCTAssertEqual(boxes.map(\.label), [
            "Send " + background.rendered,
            "Question line, always sent: " + question.rendered,
            "Send " + mine.rendered,
        ])
        XCTAssertEqual(boxes.map(\.state), [1, 1, 0], "A checkbox does not report whether it is ticked")
        XCTAssertEqual(boxes.map(\.valueDescription), [nil, nil, nil],
                       "A value description replaces a finished line's ticked state")
    }

    /// A line's tags stay readable, in its label, and its ticked state is still the checkbox's own:
    /// "still being transcribed" and "left out to fit", as the card shows them.
    func testATaggedLineKeepsItsTagAndItsTickedState() throws {
        let workspace = makeWorkspace()
        workspace.authorized = true
        // Three ticked lines too long to send together, so the oldest is left out to fit.
        let long = String(repeating: "the order table grows by a million rows a day ", count: 100)
        let oldest = line("Oldest: " + long)
        let older = line("Older: " + long)
        let question = line("Why would the order query be slow?")
        let unfinished = line("and how would you", final: false)
        let review = try XCTUnwrap(SpokenQuestionReview(lines: [oldest, older, question, unfinished],
                                                        anchor: question.id))
        workspace.spokenReview = review
        XCTAssertEqual(review.selected, [oldest.id, older.id, question.id, unfinished.id])
        XCTAssertEqual(review.leftOutToFit, [oldest.id], "The setup no longer leaves the oldest line out")

        let boxes = checkboxes(in: hostCard(workspace, review: review))
        XCTAssertEqual(boxes.map(\.label), [
            "Send " + oldest.rendered + ", left out to fit",
            "Send " + older.rendered,
            "Question line, always sent: " + question.rendered,
            "Send " + unfinished.rendered + ", still being transcribed",
        ])
        XCTAssertEqual(boxes.map(\.state), [1, 1, 1, 1], "A tagged line lost its ticked state")
        XCTAssertEqual(boxes.map(\.valueDescription), [nil, nil, nil, nil],
                       "A tag replaces a line's ticked state for assistive apps")
    }

    /// The label puts every tag the card shows after the line, in the card's order.
    func testTheCheckboxLabelNamesEveryTag() {
        let unfinished = line("and how would you", final: false)
        XCTAssertEqual(SpokenQuestionCard.checkboxLabel(for: unfinished, isQuestion: false, leftOut: true),
                       "Send System audio: and how would you, still being transcribed, left out to fit")
        XCTAssertEqual(SpokenQuestionCard.checkboxLabel(for: unfinished, isQuestion: true, leftOut: false),
                       "Question line, always sent: System audio: and how would you, still being transcribed")
        let finished = line("What is a heap?")
        XCTAssertEqual(SpokenQuestionCard.checkboxLabel(for: finished, isQuestion: false, leftOut: false),
                       "Send System audio: What is a heap?")
    }
}
