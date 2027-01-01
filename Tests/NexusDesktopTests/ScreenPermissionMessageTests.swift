// Copyright (c) 2026 Vineet Bhatt
//
// CAP-13: when macOS refuses screen recording, the Live page's capture status shows a plain message that points to
// the permissions guide, not ScreenCaptureKit's own words, and the names it uses are the app's own.
// Mocked: `WorkspaceTestCase` supplies a temporary vault, fake engine, runner, key store and `FakeCaptureService`,
// so nothing is captured. The failure is simulated: the workspace's real `CaptureController` is given a
// ScreenCaptureKit error value through its failure path (`failScreen`, as the picker's and the stream's callbacks
// call it). The pages are read from SwiftUI's accessibility tree, hosted offscreen; how the message looks, and
// which error macOS really gives, stay on-screen checks (docs/ON_SCREEN_CHECKS.md, Part 15).
import AppKit
import ScreenCaptureKit
import SwiftUI
import XCTest
@testable import NexusCapture
@testable import NexusDesktop

@MainActor
final class ScreenPermissionMessageTests: WorkspaceTestCase {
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

    /// Regression (CAP-13): the capture status showed ScreenCaptureKit's description of a refused permission. The Live
    /// page now shows the plain message, and not the raw text.
    func testTheLivePageShowsThePlainMessageForARefusedPermission() {
        let workspace = makeWorkspace()
        let declined = SCStreamError(.userDeclined)
        workspace.capture.failScreen(declined)

        let page = LivePanel(capture: workspace.capture).environmentObject(workspace).frame(width: 900)
        let window = AccessibilityTree.host(page, size: NSSize(width: 940, height: 2_400), in: self)
        let found = texts(in: window)

        XCTAssertTrue(found.contains("Capture controls"), "Control: the capture card was not read: \(found)")
        XCTAssertTrue(found.contains(ScreenCaptureErrorText.permissionDenied), "No plain message in \(found)")
        XCTAssertFalse(found.contains { $0.contains(declined.localizedDescription) }, "The raw error text is shown")
        XCTAssertEqual(captureService.starts, [], "Control: nothing was started")
    }

    /// The message points to the guide by the names the app shows: the Privacy page, its Show permissions guide
    /// button, and the guide's Screen recording row with its Open System Settings link. The Privacy page is read to
    /// check that the button is there.
    func testTheMessageUsesTheAppsOwnNames() {
        let message = ScreenCaptureErrorText.permissionDenied
        for name in [Page.privacy.rawValue, PermissionsGuideText.cardButton, PermissionsGuideText.openSettings,
                     PermissionsGuide.Item.screenRecording.rawValue] {
            XCTAssertTrue(message.contains(name), "The message does not name \u{201C}\(name)\u{201D}: \(message)")
        }

        let workspace = makeWorkspace()
        workspace.page = .privacy
        let window = AccessibilityTree.host(StudioWindow().environmentObject(workspace),
                                            size: NSSize(width: 1_180, height: 2_400), in: self)
        let labels = AccessibilityTree.controls(in: window).map(\.label)
        XCTAssertTrue(labels.contains(PermissionsGuideText.cardButton),
                      "Privacy has no \u{201C}\(PermissionsGuideText.cardButton)\u{201D} button: \(labels)")
    }
}
