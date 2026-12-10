// Copyright (c) 2026 Vineet Bhatt
//
// Unit tests of small presentation rules in the studio: what the Live page's state pill says, how a
// capture button colours its label, what a long question's count says, and what an empty history
// says. Pure functions, no views or windows. Whether the result looks right on screen is checked
// with StudioScreenshotTests (opt-in) and by a person.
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

    /// Past 2,000 characters the count says "long" in words, so its orange is not the only cue.
    /// Digits are grouped as the Mac's region settings group them.
    func testALongQuestionsCountSaysSoInWords() {
        XCTAssertEqual(LivePanel.characterCountText(2000), 2000.formatted() + " chars")
        XCTAssertEqual(LivePanel.characterCountText(2001), 2001.formatted() + " chars · long")
        XCTAssertEqual(LivePanel.characterCountLabel(2000), 2000.formatted() + " characters")
        XCTAssertEqual(LivePanel.characterCountLabel(2001), 2001.formatted() + " characters, long")
    }

    /// With saving on, an empty history must not tell the user to turn saving on; and when saved
    /// answers cannot be read, it must not say there are none.
    func testAnEmptyHistorySaysWhyAndSendsTheUserToPrivacyOnlyWhenThatHelps() {
        XCTAssertEqual(LibraryPanel.emptyHistoryText(saving: true, unreadable: false), "No saved answers yet.")
        XCTAssertEqual(LibraryPanel.emptyHistoryText(saving: false, unreadable: false),
                       "Saved answers appear here when encrypted history is enabled in Privacy.")
        for saving in [true, false] {
            XCTAssertEqual(LibraryPanel.emptyHistoryText(saving: saving, unreadable: true),
                           "Saved answers cannot be read on this Mac. Privacy says why.")
        }
    }
}
