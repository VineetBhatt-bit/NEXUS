// Copyright (c) 2026 Vineet Bhatt
//
// Pausing and resuming in the capture controller: a paused source keeps the transcript and says
// so, stop and stop-all end a pause, and a resume goes back through the start path.
// Unit tests of the real controller's state logic. No microphone, recognizer or screen source is
// used: a running source is simulated by setting `isMicrophoneActive` or `isScreenActive` through
// `@testable import`, speech is fed with `receive`, and the permission prompts are closures that
// answer at once (a test double for the system prompts). That pausing really stops the audio
// engine or the ScreenCaptureKit stream, and that a resumed screen stream reads the same source,
// with or without system audio, are not covered here: they need the hardware and the picker.
import XCTest
@testable import NexusCapture

@MainActor
final class CapturePauseTests: XCTestCase {
    private let microphone = TranscriptLine.microphone
    private let system = TranscriptLine.systemAudio

    /// A controller whose permission prompts answer "no" at once, so a start ends before it
    /// reaches the microphone, the recognizer or the picker.
    private func makeController() -> CaptureController {
        CaptureController(authorization: .init(microphone: { false }, speech: { false }))
    }

    private func update(_ id: UUID, _ text: String, final: Bool) -> TranscriptUpdate {
        TranscriptUpdate(segment: id, text: text, language: "English", final: final)
    }

    // MARK: Microphone

    func testPausingTheMicrophoneKeepsTheTranscriptAndSaysSo() {
        let capture = makeController()
        let said = UUID()
        let saying = UUID()
        capture.isMicrophoneActive = true
        capture.receive(update(said, "What is a heap?", final: true), source: microphone)
        capture.receive(update(saying, "I would use a", final: false), source: microphone)

        capture.pauseMicrophone()

        XCTAssertTrue(capture.isMicrophonePaused)
        XCTAssertFalse(capture.isMicrophoneActive)
        XCTAssertFalse(capture.isMicrophonePending, "A paused microphone must not read as a pending start")
        XCTAssertEqual(capture.status, "Microphone paused. The transcript is kept.")
        XCTAssertEqual(capture.lines.map(\.text), ["What is a heap?", "I would use a"])
        XCTAssertEqual(capture.lines.map(\.isFinal), [true, true], "The cut-off line must be finished")
        XCTAssertEqual(capture.transcript, "Microphone: What is a heap?\nMicrophone: I would use a")
        capture.receive(update(saying, "I would use a binary heap", final: true), source: microphone)
        XCTAssertEqual(capture.lines.last?.text, "I would use a", "A paused source's line changed")
    }

    func testOnlyARunningMicrophonePauses() {
        let capture = makeController()
        capture.pauseMicrophone()
        XCTAssertFalse(capture.isMicrophonePaused, "A microphone that was off was paused")
        XCTAssertEqual(capture.status, "Capture is off.")
    }

    func testStoppingAPausedMicrophoneEndsThePause() {
        let capture = makeController()
        capture.isMicrophoneActive = true
        capture.pauseMicrophone()
        capture.stopMicrophone()
        XCTAssertFalse(capture.isMicrophonePaused)
        XCTAssertEqual(capture.status, "Microphone capture stopped.")

        capture.isMicrophoneActive = true
        capture.pauseMicrophone()
        capture.stopAll()
        XCTAssertFalse(capture.isMicrophonePaused)
        XCTAssertEqual(capture.status, "Capture is off.")
    }

    /// A resume goes through the start path, permission checks included: refused here, so the
    /// microphone ends stopped with the reason, and the transcript stays.
    func testResumingTheMicrophoneGoesThroughTheStartPath() async {
        let capture = makeController()
        capture.isMicrophoneActive = true
        capture.receive(update(UUID(), "Explain quicksort", final: true), source: microphone)
        capture.pauseMicrophone()

        await capture.resumeMicrophone(locale: .english)

        XCTAssertFalse(capture.isMicrophonePaused)
        XCTAssertFalse(capture.isMicrophoneActive)
        XCTAssertFalse(capture.isMicrophonePending)
        XCTAssertEqual(capture.status, "Allow Microphone for NEXUS AI in System Settings → Privacy & Security.")
        XCTAssertEqual(capture.transcript, "Microphone: Explain quicksort")
    }

    func testResumingAMicrophoneThatIsNotPausedDoesNothing() async {
        var asked = 0
        let capture = CaptureController(authorization: .init(microphone: {
            asked += 1
            return false
        }, speech: { false }))
        await capture.resumeMicrophone()
        XCTAssertEqual(asked, 0, "A resume of a microphone that was off asked for the microphone")
        XCTAssertEqual(capture.status, "Capture is off.")
    }

    /// A start while paused replaces the pause at once, so the controller never reads as both. The
    /// microphone prompt is held open, so the state is read while the start waits.
    func testStartingThePausedMicrophoneEndsThePause() async {
        let asked = expectation(description: "Microphone authorization requested")
        var answer: CheckedContinuation<Bool, Never>?
        let capture = CaptureController(authorization: .init(microphone: {
            await withCheckedContinuation {
                answer = $0
                asked.fulfill()
            }
        }, speech: { false }))
        capture.isMicrophoneActive = true
        capture.pauseMicrophone()

        let start = Task { await capture.resumeMicrophone() }
        await fulfillment(of: [asked], timeout: 3)
        XCTAssertFalse(capture.isMicrophonePaused, "The microphone read as paused while it started")
        XCTAssertTrue(capture.isMicrophonePending)
        answer?.resume(returning: false)
        await start.value
        XCTAssertFalse(capture.isMicrophonePending)
        XCTAssertFalse(capture.isMicrophonePaused)
    }

    // MARK: Screen

    func testPausingTheScreenKeepsTheTranscriptAndClearsTheScreenText() {
        let capture = makeController()
        capture.isScreenActive = true
        capture.screenText = "def solve(numbers):"
        capture.frozenJPEG = Data([0xFF, 0xD8])
        capture.receive(update(UUID(), "How would you shard this", final: false), source: system)

        capture.pauseScreen()

        XCTAssertTrue(capture.isScreenPaused)
        XCTAssertFalse(capture.isScreenActive)
        XCTAssertFalse(capture.isScreenPending, "A paused source must not read as a pending start")
        XCTAssertFalse(capture.isSystemAudioActive)
        // Regression (capture review, finding 4): the status did not say that system-audio lines heard
        // before the pause stay in the transcript, which can still be attached.
        XCTAssertEqual(capture.status, "Screen analysis paused. The chosen source and the transcript, including "
                       + "system-audio lines, are kept.")
        // Nothing hidden can be attached: the screen text and the image show only while reading.
        XCTAssertEqual(capture.screenText, "")
        XCTAssertEqual(capture.screenSummary, "")
        XCTAssertNil(capture.frozenJPEG)
        XCTAssertEqual(capture.transcript, "System audio: How would you shard this")
        XCTAssertEqual(capture.lines.map(\.isFinal), [true])
    }

    func testOnlyARunningScreenPauses() {
        let capture = makeController()
        capture.pauseScreen()
        XCTAssertFalse(capture.isScreenPaused)
        XCTAssertEqual(capture.status, "Capture is off.")
    }

    func testStoppingAPausedScreenEndsThePause() {
        let capture = makeController()
        capture.isScreenActive = true
        capture.pauseScreen()
        capture.stopScreen()
        XCTAssertFalse(capture.isScreenPaused)
        XCTAssertEqual(capture.status, "Screen capture stopped.")

        capture.isScreenActive = true
        capture.pauseScreen()
        capture.stopAll()
        XCTAssertFalse(capture.isScreenPaused)
        XCTAssertFalse(capture.isScreenPending)
    }

    /// With no source kept, which a simulated running screen has, a resume asks the user to choose
    /// again instead of showing the picker itself.
    func testResumingWithoutAKeptSourceAsksToChooseAgain() async {
        let capture = makeController()
        capture.isScreenActive = true
        capture.pauseScreen()

        await capture.resumeScreen()

        XCTAssertFalse(capture.isScreenPaused)
        XCTAssertFalse(capture.isScreenActive)
        XCTAssertFalse(capture.isScreenPending)
        XCTAssertEqual(capture.status, "Choose the window, application, or display again.")
    }

    func testResumingAScreenThatIsNotPausedDoesNothing() async {
        var asked = 0
        let capture = CaptureController(authorization: .init(microphone: { false }, speech: {
            asked += 1
            return false
        }))
        await capture.resumeScreen(includeSystemAudio: true)
        XCTAssertEqual(asked, 0, "A resume of a screen that was off asked for speech recognition")
        XCTAssertFalse(capture.isScreenPending)
        XCTAssertEqual(capture.status, "Capture is off.")
    }

    /// Choosing a source while one is paused replaces the paused one at once. The speech prompt is
    /// held open, so the state is read while the new start waits, before the picker would show.
    func testChoosingAgainReplacesAPausedSource() async {
        let asked = expectation(description: "Speech authorization requested")
        var answer: CheckedContinuation<Bool, Never>?
        let capture = CaptureController(authorization: .init(microphone: { false }, speech: {
            await withCheckedContinuation {
                answer = $0
                asked.fulfill()
            }
        }))
        capture.isScreenActive = true
        capture.pauseScreen()

        let start = Task { await capture.chooseScreen(includeSystemAudio: true) }
        await fulfillment(of: [asked], timeout: 3)
        XCTAssertFalse(capture.isScreenPaused, "The paused source was kept beside a new start")
        XCTAssertTrue(capture.isScreenPending)
        answer?.resume(returning: false)
        await start.value
        XCTAssertFalse(capture.isScreenPending)
        XCTAssertFalse(capture.isScreenPaused)
    }

    func testPausingOneSourceLeavesTheOtherRunning() {
        let capture = makeController()
        capture.isMicrophoneActive = true
        capture.isScreenActive = true
        capture.pauseScreen()
        XCTAssertTrue(capture.isMicrophoneActive)
        XCTAssertFalse(capture.isMicrophonePaused)
        capture.pauseMicrophone()
        XCTAssertTrue(capture.isMicrophonePaused)
        XCTAssertTrue(capture.isScreenPaused)
    }
}
