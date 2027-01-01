// Copyright (c) 2026 Vineet Bhatt
//
// CAP-13: a screen capture error refused for the screen recording permission shows a plain message that names the
// problem and points to the permissions guide, instead of ScreenCaptureKit's own description; every other error
// keeps its own description. Real for the wording: the errors are ScreenCaptureKit's own error values, built here.
// The controller test simulates the failure: a screen source is marked running through `@testable import` and
// `failScreen` is called directly, as the picker's and the stream's failure callbacks do. No picker, stream or
// screen is used, and which error macOS really gives when the permission is refused has not been seen.
import Foundation
import ScreenCaptureKit
import XCTest
@testable import NexusCapture

@MainActor
final class ScreenCaptureErrorTextTests: XCTestCase {
    private let declined = SCStreamError(.userDeclined)

    func testARefusedPermissionIsNamedInPlainWords() {
        XCTAssertTrue(ScreenCaptureErrorText.isPermissionDenial(declined))
        XCTAssertEqual(ScreenCaptureErrorText.status(for: declined), ScreenCaptureErrorText.permissionDenied)
        XCTAssertEqual(ScreenCaptureErrorText.status(for: declined, ended: true),
                       ScreenCaptureErrorText.endedByPermission)
        // The same error as Objective-C code reports it.
        let bridged = NSError(domain: SCStreamErrorDomain, code: -3801)
        XCTAssertEqual(ScreenCaptureErrorText.status(for: bridged), ScreenCaptureErrorText.permissionDenied)
        XCTAssertNotEqual(ScreenCaptureErrorText.permissionDenied, declined.localizedDescription,
                          "Control: the plain message differs from ScreenCaptureKit's own")
    }

    /// The message's words, as shown to the user (provisional, for the owner's approval).
    func testTheMessageNamesTheProblemAndTheGuide() {
        XCTAssertEqual(ScreenCaptureErrorText.permissionDenied,
                       "Screen recording is not allowed for NEXUS AI. To allow it, choose Show permissions guide in "
                           + "Privacy, then Open System Settings in its Screen recording row.")
        XCTAssertEqual(ScreenCaptureErrorText.endedByPermission,
                       "Screen capture ended. " + ScreenCaptureErrorText.permissionDenied)
    }

    /// Never hide an error: any other ScreenCaptureKit error, and an error of another kind with the same code, keep
    /// their own description, with the same start as before CAP-13 for a stream that stopped.
    func testEveryOtherErrorKeepsItsOwnDescription() {
        let others: [Error] = [
            SCStreamError(.failedToStart),
            SCStreamError(.userStopped),
            SCStreamError(.missingEntitlements),
            SCStreamError(.noCaptureSource),
            NSError(domain: NSOSStatusErrorDomain, code: -3801),
            CaptureFailure.message("The selected source has no visible area."),
        ]
        for error in others {
            XCTAssertFalse(ScreenCaptureErrorText.isPermissionDenial(error), "\(error)")
            XCTAssertEqual(ScreenCaptureErrorText.status(for: error), error.localizedDescription)
            XCTAssertEqual(ScreenCaptureErrorText.status(for: error, ended: true),
                           "Screen capture ended: " + error.localizedDescription)
        }
    }

    /// Regression (CAP-13): a failed screen start showed `error.localizedDescription`, so a refused permission read as
    /// ScreenCaptureKit's words. The controller's failure path now stops the source and shows the plain message.
    func testTheControllerStopsTheScreenAndShowsThePlainMessage() {
        let capture = CaptureController(authorization: .init(microphone: { false }, speech: { false }))
        capture.isScreenActive = true

        capture.failScreen(declined)

        XCTAssertFalse(capture.isScreenActive, "The screen source was not stopped")
        XCTAssertFalse(capture.isScreenPending)
        XCTAssertEqual(capture.status, ScreenCaptureErrorText.permissionDenied)
        XCTAssertFalse(capture.status.contains(declined.localizedDescription), "The raw error text is shown")

        capture.isScreenActive = true
        capture.failScreen(declined, ended: true)
        XCTAssertEqual(capture.status, ScreenCaptureErrorText.endedByPermission)

        let other = SCStreamError(.failedToStart)
        capture.failScreen(other)
        XCTAssertEqual(capture.status, other.localizedDescription, "Another error lost its own description")
    }
}
