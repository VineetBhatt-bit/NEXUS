// Copyright (c) 2026 Vineet Bhatt
//
// What the Live page's pause controls and the Settings card show, read from SwiftUI's
// accessibility tree with the views hosted offscreen, as ReleaseLabelTests does.
// Mocked: `WorkspaceTestCase` supplies a temporary vault, fake engine, runner, key store and
// `FakeCaptureService`. The pause controls observe a real `CaptureController` whose running source
// is simulated (set through `@testable import`) and then paused for real; nothing is captured.
// This is SwiftUI's tree, not VoiceOver's speech, and how the controls look is not checked: both
// stay on-screen checks (docs/CAPTURE.md, interactive validation 7 and 8).
import AppKit
import SwiftUI
import XCTest
@testable import NexusCapture
@testable import NexusDesktop

@MainActor
final class CapturePauseRenderTests: WorkspaceTestCase {
    /// Every label and string value in `view`'s accessibility tree, in order. SwiftUI builds the
    /// tree only while an assistive app is connected, which the `AXEnhancedUserInterface`
    /// attribute tells it; this sets it for the test process and clears it after the test.
    private func texts<Content: View>(of view: Content) -> [String] {
        _ = NSApplication.shared
        let setter = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        let attribute = "AXEnhancedUserInterface"
        _ = NSApp.perform(setter, with: true as NSNumber, with: attribute)
        addTeardownBlock {
            MainActor.assumeIsolated {
                _ = NSApp.perform(setter, with: false as NSNumber, with: attribute)
            }
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 1_600),
                              styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: view.frame(width: 476))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        addTeardownBlock {
            MainActor.assumeIsolated {
                window.close()
            }
        }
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
        for child in host.accessibilityChildren() ?? [] {
            visit(child as AnyObject)
        }
        return found
    }

    func testNothingRunningShowsNoPauseControl() {
        let workspace = makeWorkspace()
        let capture = CaptureController()
        let found = texts(of: CapturePauseControls(capture: capture).environmentObject(workspace))
        XCTAssertEqual(found.filter { $0.contains("Pause") || $0.contains("Resume") || $0.contains("paused") }, [],
                       "\(found)")
    }

    func testAPausedSourceShowsPausedBesideItsResumeButton() throws {
        let workspace = makeWorkspace()
        let capture = CaptureController()
        capture.isMicrophoneActive = true
        capture.isScreenActive = true
        capture.pauseMicrophone()
        XCTAssertTrue(capture.isMicrophonePaused, "Control: the microphone did not pause")

        let found = texts(of: CapturePauseControls(capture: capture).environmentObject(workspace))
        let all = found.joined(separator: "\n")
        let resume = try XCTUnwrap(found.firstIndex(of: "Resume mic"), "No Resume mic button:\n\(all)")
        let paused = try XCTUnwrap(found.firstIndex(of: "Microphone paused"), "No paused label:\n\(all)")
        XCTAssertLessThan(resume, paused, "The paused label is not beside its button:\n\(all)")
        XCTAssertTrue(found.contains("Pause sharing"), "The running screen has no Pause button:\n\(all)")
        XCTAssertFalse(found.contains("Screen analysis paused"), "A running screen was shown as paused:\n\(all)")
    }

    func testThePrivacyPageOffersTheScreenAnalysisRate() throws {
        let workspace = makeWorkspace()
        let found = texts(of: SettingsPanel(page: .privacy).environmentObject(workspace))
        let all = found.joined(separator: "\n")
        let card = try XCTUnwrap(found.firstIndex(of: "Screen analysis"), "No Screen analysis card:\n\(all)")
        let picker = try XCTUnwrap(found.firstIndex(of: "Read the shared screen"), "No rate menu:\n\(all)")
        XCTAssertLessThan(card, picker, "The rate menu is outside its card:\n\(all)")
        XCTAssertTrue(found.contains("Twice a second (default)"), "The default rate is not shown:\n\(all)")
    }
}
