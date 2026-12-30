// Copyright (c) 2026 Vineet Bhatt
//
// Permissions onboarding: how the system's status values map to the guide's states. Real tests
// of pure logic: no permission is read, requested or changed, and nothing is captured.
import AVFoundation
import Speech
import XCTest
@testable import NexusCapture

final class CapturePermissionStatusTests: XCTestCase {
    func testTheMicrophoneStatusesMapOneToOne() {
        XCTAssertEqual(CapturePermissionStates.access(AVAuthorizationStatus.authorized), .allowed)
        XCTAssertEqual(CapturePermissionStates.access(AVAuthorizationStatus.notDetermined), .notYetAsked)
        XCTAssertEqual(CapturePermissionStates.access(AVAuthorizationStatus.denied), .denied)
        XCTAssertEqual(CapturePermissionStates.access(AVAuthorizationStatus.restricted), .restricted)
    }

    func testTheSpeechStatusesMapOneToOne() {
        XCTAssertEqual(CapturePermissionStates.access(SFSpeechRecognizerAuthorizationStatus.authorized), .allowed)
        XCTAssertEqual(CapturePermissionStates.access(SFSpeechRecognizerAuthorizationStatus.notDetermined),
                       .notYetAsked)
        XCTAssertEqual(CapturePermissionStates.access(SFSpeechRecognizerAuthorizationStatus.denied), .denied)
        XCTAssertEqual(CapturePermissionStates.access(SFSpeechRecognizerAuthorizationStatus.restricted), .restricted)
    }

    /// The preflight call only says whether every screen may be recorded. False is not "denied":
    /// the system picker can still share one source.
    func testScreenPreflightIsAllowedOrNotGrantedNeverDenied() {
        XCTAssertEqual(CapturePermissionStates.screenAccess(preflight: true), .allowed)
        XCTAssertEqual(CapturePermissionStates.screenAccess(preflight: false), .notGranted)
    }

    /// A status the app does not know yet reads as unknown, never as allowed.
    func testAnUnknownFutureStatusIsUnknown() throws {
        let future = try XCTUnwrap(AVAuthorizationStatus(rawValue: 99))
        XCTAssertEqual(CapturePermissionStates.access(future), .unknown)
        let futureSpeech = try XCTUnwrap(SFSpeechRecognizerAuthorizationStatus(rawValue: 99))
        XCTAssertEqual(CapturePermissionStates.access(futureSpeech), .unknown)
    }
}
