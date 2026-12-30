// Copyright (c) 2026 Vineet Bhatt
//
// Pause and resume from the Live page.
// `CapturePauseWorkspaceTests` are mocked: `FakeCaptureService` stands in for `CaptureController`,
// so no microphone, speech recognizer or screen picker is used, and `WorkspaceTestCase` supplies
// a temporary vault, fake engine, fake runner and fake key store (see TestDoubles.swift). They
// check that the model pauses and resumes through the capture service, keeps the session, and
// refuses to resume without the session's consent (M3). That the real buttons behave so on screen
// is unverified here; the controller's own pause logic is covered in NexusCaptureTests.
// `CapturePauseItemTests` are real tests of the buttons' words: pure logic, nothing faked.
import XCTest
@testable import NexusDesktop

@MainActor
final class CapturePauseWorkspaceTests: WorkspaceTestCase {
    private let refusal = "Confirm that you have consent to capture this session."

    /// A workspace with consent, capturing the microphone and the screen.
    private func capturing() async -> Workspace {
        let workspace = makeWorkspace()
        workspace.authorized = true
        await workspace.startMicrophone()
        await workspace.chooseScreen()
        XCTAssertTrue(captureService.isMicrophoneActive)
        XCTAssertTrue(captureService.isScreenActive)
        return workspace
    }

    private var resumes: [FakeCaptureService.Call] {
        captureService.calls.filter {
            switch $0 {
            case .resumeMicrophone, .resumeScreen:
                return true
            default:
                return false
            }
        }
    }

    func testPausingAndResumingKeepsTheSession() async throws {
        let workspace = await capturing()
        workspace.question = "Unsent question"

        XCTAssertNil(workspace.togglePauseMicrophone(), "Pausing the microphone started something")
        XCTAssertNil(workspace.togglePauseScreen(), "Pausing the screen started something")
        XCTAssertEqual(Array(captureService.calls.suffix(2)), [.pauseMicrophone, .pauseScreen])
        XCTAssertTrue(captureService.isMicrophonePaused)
        XCTAssertTrue(captureService.isScreenPaused)
        XCTAssertFalse(captureService.inUse)
        // Nothing of the session is ended.
        XCTAssertTrue(workspace.authorized)
        XCTAssertEqual(workspace.question, "Unsent question")
        XCTAssertFalse(captureService.calls.contains(.stopAll))

        let micResume = try XCTUnwrap(workspace.togglePauseMicrophone(), "Resume mic did not resume")
        await micResume.value
        let screenResume = try XCTUnwrap(workspace.togglePauseScreen(), "Resume sharing did not resume")
        await screenResume.value
        XCTAssertEqual(resumes, [.resumeMicrophone(.automatic),
                                 .resumeScreen(includeSystemAudio: false, locale: .automatic)])
        XCTAssertTrue(captureService.isMicrophoneActive)
        XCTAssertTrue(captureService.isScreenActive)
        XCTAssertFalse(captureService.isMicrophonePaused)
        XCTAssertFalse(captureService.isScreenPaused)
        XCTAssertEqual(captureService.starts.count, 2, "A resume went through a new start")
        XCTAssertNotEqual(workspace.message, refusal)
    }

    /// A resume carries the Live page's speech language and system-audio switch as they are now.
    func testAResumeCarriesTheCurrentLiveSettings() async {
        let workspace = await capturing()
        workspace.togglePauseMicrophone()
        workspace.togglePauseScreen()
        workspace.speechLocale = .hindi
        workspace.includeSystemAudio = true

        await workspace.resumeMicrophone()
        await workspace.resumeScreen()

        XCTAssertEqual(resumes, [.resumeMicrophone(.hindi), .resumeScreen(includeSystemAudio: true, locale: .hindi)])
    }

    // MARK: Consent

    func testEveryResumeIsRefusedAfterConsentIsWithdrawn() async {
        let workspace = await capturing()
        workspace.togglePauseMicrophone()
        workspace.togglePauseScreen()

        workspace.authorized = false
        XCTAssertEqual(captureService.calls.last, .stopAll)
        XCTAssertFalse(captureService.isMicrophonePaused, "Withdrawing consent kept a paused microphone")
        XCTAssertFalse(captureService.isScreenPaused, "Withdrawing consent kept a paused screen")
        workspace.message = ""

        await workspace.resumeMicrophone()
        XCTAssertEqual(resumes, [], "resumeMicrophone reached the capture service")
        XCTAssertEqual(workspace.message, refusal)
        workspace.message = ""
        await workspace.resumeScreen()
        XCTAssertEqual(resumes, [], "resumeScreen reached the capture service")
        XCTAssertEqual(workspace.message, refusal)
        XCTAssertFalse(captureService.inUse)
    }

    /// The model refuses on its own, even while the service still reports a paused source.
    func testThePauseButtonsDoNotResumeWithoutConsent() async {
        let workspace = makeWorkspace()
        XCTAssertFalse(workspace.authorized)
        await captureService.startMicrophone(locale: .automatic)
        await captureService.chooseScreen(includeSystemAudio: false, locale: .automatic)
        captureService.pauseMicrophone()
        captureService.pauseScreen()
        XCTAssertTrue(captureService.isMicrophonePaused)
        XCTAssertTrue(captureService.isScreenPaused)

        await workspace.togglePauseMicrophone()?.value
        XCTAssertEqual(workspace.message, refusal)
        workspace.message = ""
        await workspace.togglePauseScreen()?.value
        XCTAssertEqual(workspace.message, refusal)

        XCTAssertEqual(resumes, [], "A pause button resumed without consent")
        XCTAssertTrue(captureService.isMicrophonePaused)
        XCTAssertTrue(captureService.isScreenPaused)
        XCTAssertFalse(captureService.inUse)
    }

    func testGrantingConsentAgainDoesNotResume() async {
        let workspace = await capturing()
        workspace.togglePauseMicrophone()
        workspace.authorized = false
        workspace.authorized = true
        XCTAssertEqual(resumes, [])
        XCTAssertFalse(captureService.inUse)
    }

    // MARK: Stopping

    /// While paused the main buttons read Stop, and stop: they do not start a new capture.
    func testTheMainButtonsStopAPausedSource() async {
        let workspace = await capturing()
        workspace.togglePauseMicrophone()
        workspace.togglePauseScreen()

        XCTAssertNil(workspace.toggleMicrophone(), "Stop mic started something while paused")
        XCTAssertNil(workspace.toggleScreen(), "Stop sharing started something while paused")
        XCTAssertEqual(Array(captureService.calls.suffix(2)), [.stopMicrophone, .stopScreen])
        XCTAssertFalse(captureService.isMicrophonePaused)
        XCTAssertFalse(captureService.isScreenPaused)
        XCTAssertEqual(captureService.starts.count, 2)
    }

    func testEndingTheSessionWhilePausedStopsEverything() async {
        let workspace = await capturing()
        workspace.togglePauseMicrophone()
        workspace.togglePauseScreen()
        workspace.end()
        XCTAssertFalse(captureService.isMicrophonePaused)
        XCTAssertFalse(captureService.isScreenPaused)
        XCTAssertFalse(workspace.authorized)
        await workspace.resumeMicrophone()
        XCTAssertEqual(resumes, [], "A resume after the session ended was not refused")
    }

    /// A request still waiting for a prompt or the picker is cancelled by Stop, not paused.
    func testAPendingStartIsNotPaused() async {
        let workspace = makeWorkspace()
        workspace.authorized = true
        captureService.holdsStarts = true
        await workspace.startMicrophone()
        await workspace.chooseScreen()

        XCTAssertNil(workspace.togglePauseMicrophone())
        XCTAssertNil(workspace.togglePauseScreen())

        XCTAssertFalse(captureService.isMicrophonePaused)
        XCTAssertFalse(captureService.isScreenPaused)
        XCTAssertTrue(captureService.isMicrophonePending)
        XCTAssertTrue(captureService.isScreenPending)
    }
}

final class CapturePauseItemTests: XCTestCase {
    func testOnlyRunningOrPausedSourcesGetAButton() {
        XCTAssertEqual(CapturePauseItem.items(microphoneActive: false, microphonePaused: false,
                                              screenActive: false, screenPaused: false), [])
        let running = CapturePauseItem.items(microphoneActive: true, microphonePaused: false,
                                             screenActive: true, screenPaused: false)
        XCTAssertEqual(running.map(\.title), ["Pause mic", "Pause sharing"])
        XCTAssertEqual(running.map(\.icon), ["pause.fill", "pause.fill"])
        XCTAssertEqual(running.map(\.paused), [false, false])
    }

    func testAPausedSourceOffersResumeAndSaysPaused() {
        let paused = CapturePauseItem.items(microphoneActive: false, microphonePaused: true,
                                            screenActive: false, screenPaused: true)
        XCTAssertEqual(paused.map(\.title), ["Resume mic", "Resume sharing"])
        XCTAssertEqual(paused.map(\.icon), ["play.fill", "play.fill"])
        XCTAssertEqual(paused.map(\.paused), [true, true])
        XCTAssertEqual(paused.map(\.pausedLabel), ["Microphone paused", "Screen analysis paused"])
    }

    func testEachSourceIsShownOnItsOwn() {
        let micOnly = CapturePauseItem.items(microphoneActive: false, microphonePaused: true,
                                             screenActive: false, screenPaused: false)
        XCTAssertEqual(micOnly.map(\.source), [.microphone])
        let screenOnly = CapturePauseItem.items(microphoneActive: false, microphonePaused: false,
                                                screenActive: true, screenPaused: false)
        XCTAssertEqual(screenOnly.map(\.source), [.screen])
        XCTAssertEqual(screenOnly.map(\.title), ["Pause sharing"])
    }

    /// A source reported both running and paused is shown as running.
    func testARunningSourceIsNeverShownAsPaused() {
        let both = CapturePauseItem.items(microphoneActive: true, microphonePaused: true,
                                          screenActive: true, screenPaused: true)
        XCTAssertEqual(both.map(\.paused), [false, false])
        XCTAssertEqual(both.map(\.title), ["Pause mic", "Pause sharing"])
    }
}
