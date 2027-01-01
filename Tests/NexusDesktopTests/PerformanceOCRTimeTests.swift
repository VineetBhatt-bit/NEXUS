// Copyright (c) 2026 Vineet Bhatt
//
// DESK-12: the Performance page's "Last OCR pass" tile read the capture controller's OCR time through `Workspace`,
// which does not pass on the controller's changes, so the tile kept an old time until something else redrew the
// page. Mocked: `WorkspaceTestCase` supplies a temporary vault, fake engine, runner, key store and
// `FakeCaptureService`; the OCR time is set on the workspace's real `CaptureController` through `@testable import`,
// as a screen reading would set it, and nothing is captured. The real page is hosted in an offscreen window that is
// never shown and read through SwiftUI's accessibility tree after the window settles. How the tile looks, and
// whether it keeps up with a real screen share, stay on-screen checks (docs/ON_SCREEN_CHECKS.md, Part 15).
import AppKit
import Combine
import SwiftUI
import XCTest
@testable import NexusCapture
@testable import NexusDesktop

@MainActor
final class PerformanceOCRTimeTests: WorkspaceTestCase {
    /// Every label and string value in `window`'s accessibility tree, in order.
    private func texts(in window: NSWindow) -> [String] {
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

    /// The "Last OCR pass" tile's value. SwiftUI reads a tile as one element, "Last OCR pass, <value>".
    private func lastOCRPass(in window: NSWindow) -> String? {
        let prefix = "Last OCR pass, "
        return texts(in: window).first { $0.hasPrefix(prefix) }.map { String($0.dropFirst(prefix.count)) }
    }

    /// Regression (DESK-12): a new OCR time did not reach the open Performance page, because the page observed only
    /// the workspace, which sends no change for an OCR pass. The tile now observes the capture controller itself.
    func testTheOpenPerformancePageShowsEachNewOCRTime() {
        let workspace = makeWorkspace()
        let page = LibraryPanel(page: .performance).environmentObject(workspace).frame(width: 900)
        let window = AccessibilityTree.host(page, size: NSSize(width: 940, height: 900), in: self)
        XCTAssertEqual(lastOCRPass(in: window), LibraryPanel.noSamples, "Control: \(texts(in: window))")

        // The cause: the workspace passes on no change for an OCR pass, so the whole studio is not redrawn for each.
        var workspaceChanges = 0
        let watch = workspace.objectWillChange.sink { _ in
            workspaceChanges += 1
        }
        workspace.capture.lastOCRMilliseconds = 12.34
        AccessibilityTree.settle(window)
        XCTAssertEqual(workspaceChanges, 0, "Control: the workspace now passes on every OCR pass")
        XCTAssertEqual(lastOCRPass(in: window), "12.3 ms", "The open page kept an old OCR time")

        workspace.capture.lastOCRMilliseconds = 48.06
        AccessibilityTree.settle(window)
        XCTAssertEqual(lastOCRPass(in: window), "48.1 ms", "The open page kept an old OCR time")

        // Screen analysis stopping clears the time, and the page says so.
        workspace.capture.lastOCRMilliseconds = 0
        AccessibilityTree.settle(window)
        XCTAssertEqual(lastOCRPass(in: window), LibraryPanel.noSamples)
        watch.cancel()
    }
}
