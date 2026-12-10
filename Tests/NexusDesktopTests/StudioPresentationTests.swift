// Copyright (c) 2026 Vineet Bhatt
//
// Unit tests of small presentation rules in the studio: what the Live page's state pill says, and how
// a capture button colours its label. Pure functions, no views or windows. Whether the result looks
// right on screen is checked with StudioScreenshotTests (opt-in) and by a person.
import XCTest
@testable import NexusDesktop

final class StudioPresentationTests: XCTestCase {
    func testTheLiveStatePillNamesCaptureWhileAnAnswerIsGenerated() {
        XCTAssertEqual(LivePanel.liveStateLabel(generating: true, microphone: true, screen: false, authorized: true),
                       "Generating · Listening", "A red capture dot appeared beside words that did not say so")
        XCTAssertEqual(LivePanel.liveStateLabel(generating: true, microphone: true, screen: true, authorized: true),
                       "Generating · Listening + OCR")
        XCTAssertEqual(LivePanel.liveStateLabel(generating: true, microphone: false, screen: true, authorized: true),
                       "Generating · Screen active")
        XCTAssertEqual(LivePanel.liveStateLabel(generating: true, microphone: false, screen: false, authorized: true),
                       "Generating")
    }

    func testTheLiveStatePillWithoutAnAnswer() {
        XCTAssertEqual(LivePanel.liveStateLabel(generating: false, microphone: true, screen: false, authorized: true),
                       "Listening")
        XCTAssertEqual(LivePanel.liveStateLabel(generating: false, microphone: true, screen: true, authorized: true),
                       "Listening + OCR")
        XCTAssertEqual(LivePanel.liveStateLabel(generating: false, microphone: false, screen: true, authorized: true),
                       "Screen active")
        XCTAssertEqual(LivePanel.liveStateLabel(generating: false, microphone: false, screen: false, authorized: true),
                       "Ready")
        XCTAssertEqual(LivePanel.liveStateLabel(generating: false, microphone: false, screen: false, authorized: false),
                       "Consent needed")
    }

    /// A disabled capture button must read as unavailable even while its capture is active.
    func testACaptureButtonLooksUnavailableWhenDisabled() {
        XCTAssertEqual(CaptureButton.tone(enabled: false, active: false), .unavailable)
        XCTAssertEqual(CaptureButton.tone(enabled: false, active: true), .unavailable)
        XCTAssertEqual(CaptureButton.tone(enabled: true, active: true), .capturing)
        XCTAssertEqual(CaptureButton.tone(enabled: true, active: false), .ready)
    }
}
