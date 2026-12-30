// Copyright (c) 2026 Vineet Bhatt
//
// Consent before capture, enforced in the model (M3): every start is refused without the
// session's consent, and withdrawing it stops capture on any page.
// Mocked: `FakeCaptureService` stands in for `CaptureController`, so no microphone, speech
// recognizer or screen picker is used, and `WorkspaceTestCase` supplies a temporary vault,
// fake engine, fake runner and fake key store (see TestDoubles.swift). These are not
// end-to-end checks: that the real buttons and switch behave so on screen is unverified here.
// That `CaptureController.stopAll()` abandons a start still waiting for a prompt is covered
// in NexusCaptureTests.
import Foundation
import XCTest
@testable import NexusDesktop

@MainActor
final class CaptureConsentTests: WorkspaceTestCase {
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

    // MARK: Starting

    func testEveryStartIsRefusedWithoutConsent() async {
        let workspace = makeWorkspace()
        XCTAssertFalse(workspace.authorized, "A new session must start without consent")

        await workspace.startMicrophone()
        XCTAssertEqual(captureService.calls, [], "startMicrophone reached the capture service")
        XCTAssertEqual(workspace.message, refusal)

        workspace.message = ""
        await workspace.chooseScreen()
        XCTAssertEqual(captureService.calls, [], "chooseScreen reached the capture service")
        XCTAssertEqual(workspace.message, refusal)

        workspace.message = ""
        await workspace.toggleMicrophone()?.value
        XCTAssertEqual(captureService.calls, [], "The microphone button reached the capture service")
        XCTAssertEqual(workspace.message, refusal)

        workspace.message = ""
        await workspace.toggleScreen()?.value
        XCTAssertEqual(captureService.calls, [], "The screen button reached the capture service")
        XCTAssertEqual(workspace.message, refusal)
        XCTAssertFalse(captureService.inUse)
    }

    func testEveryStartIsRefusedAfterConsentIsWithdrawn() async {
        let workspace = makeWorkspace()
        workspace.authorized = true
        workspace.authorized = false
        let before = captureService.calls

        await workspace.startMicrophone()
        await workspace.chooseScreen()
        await workspace.toggleMicrophone()?.value
        await workspace.toggleScreen()?.value

        XCTAssertEqual(captureService.calls, before)
        XCTAssertEqual(captureService.starts, [])
        XCTAssertFalse(captureService.inUse)
        XCTAssertEqual(workspace.message, refusal)
    }

    func testStartsGoAheadWithConsentAndCarryTheLiveSettings() async {
        let workspace = makeWorkspace()
        workspace.authorized = true
        workspace.speechLocale = .hindi
        workspace.includeSystemAudio = true

        await workspace.startMicrophone()
        await workspace.chooseScreen()

        XCTAssertEqual(captureService.calls, [
            .startMicrophone(.hindi),
            .chooseScreen(includeSystemAudio: true, locale: .hindi),
        ])
        XCTAssertTrue(captureService.isMicrophoneActive)
        XCTAssertTrue(captureService.isScreenActive)
        XCTAssertNotEqual(workspace.message, refusal)
    }

    /// The buttons start with consent, stop what runs, and cancel a request still waiting.
    func testTheButtonsStartStopAndCancel() async throws {
        let workspace = makeWorkspace()
        workspace.authorized = true

        let micStart = try XCTUnwrap(workspace.toggleMicrophone(), "The microphone button did not start")
        await micStart.value
        let screenStart = try XCTUnwrap(workspace.toggleScreen(), "The screen button did not start")
        await screenStart.value
        XCTAssertTrue(captureService.isMicrophoneActive)
        XCTAssertTrue(captureService.isScreenActive)

        XCTAssertNil(workspace.toggleMicrophone(), "Pressing Stop mic started something")
        XCTAssertNil(workspace.toggleScreen(), "Pressing Stop sharing started something")
        XCTAssertEqual(Array(captureService.calls.suffix(2)), [.stopMicrophone, .stopScreen])
        XCTAssertFalse(captureService.inUse)

        captureService.holdsStarts = true
        await workspace.toggleMicrophone()?.value
        await workspace.toggleScreen()?.value
        XCTAssertTrue(captureService.isMicrophonePending)
        XCTAssertTrue(captureService.isScreenPending)
        XCTAssertNil(workspace.toggleMicrophone(), "Cancel mic request started something")
        XCTAssertNil(workspace.toggleScreen(), "Cancel sharing request started something")
        XCTAssertFalse(captureService.inUse)
        XCTAssertEqual(captureService.starts.count, 4)
    }

    // MARK: Withdrawing consent

    func testWithdrawingConsentStopsTheMicrophoneAndTheScreen() async {
        let workspace = await capturing()
        workspace.authorized = false
        XCTAssertEqual(captureService.calls.last, .stopAll)
        XCTAssertFalse(captureService.isMicrophoneActive)
        XCTAssertFalse(captureService.isScreenActive)
    }

    /// The Live page, which holds the switch, need not be on screen.
    func testWithdrawingConsentOnAnyOtherPageStopsCapture() async {
        for page in Page.allCases where page != .live {
            captureService = FakeCaptureService()
            let workspace = await capturing()
            workspace.page = page
            workspace.authorized = false
            XCTAssertFalse(captureService.inUse, "Capture kept running when consent was withdrawn on \(page)")
            XCTAssertEqual(captureService.calls.last, .stopAll, "\(page)")
        }
    }

    /// A start still waiting for a permission prompt or the picker is withdrawn too.
    func testWithdrawingConsentStopsARequestStillWaiting() async {
        let workspace = makeWorkspace()
        workspace.authorized = true
        captureService.holdsStarts = true
        await workspace.startMicrophone()
        await workspace.chooseScreen()
        XCTAssertTrue(captureService.isMicrophonePending)
        XCTAssertTrue(captureService.isScreenPending)

        workspace.page = .coding
        workspace.authorized = false
        captureService.finishPendingStarts()

        XCTAssertFalse(captureService.inUse)
        XCTAssertEqual(captureService.calls.last, .stopAll)
    }

    func testGrantingConsentAgainDoesNotRestartCapture() async {
        let workspace = await capturing()
        workspace.authorized = false
        let afterWithdrawal = captureService.calls

        workspace.authorized = true

        XCTAssertEqual(captureService.calls, afterWithdrawal, "Granting consent again called the capture service")
        XCTAssertEqual(captureService.starts.count, 2)
        XCTAssertFalse(captureService.inUse)
    }

    func testEndingTheSessionStopsCaptureAndWithdrawsConsent() async {
        let workspace = await capturing()
        workspace.end()
        XCTAssertFalse(captureService.inUse)
        XCTAssertFalse(workspace.authorized)
        await workspace.startMicrophone()
        XCTAssertEqual(captureService.starts.count, 2, "A start after the session ended was not refused")
    }

    // MARK: Wiring

    /// Without an injected service the workspace stops its own controller, the one the views
    /// observe. The real controller is used here, but only stopped: nothing is started.
    func testTheStudiosOwnControllerIsTheDefault() {
        let workspace = Workspace(engine: FakeEngine(), vaultService: service, codeRunner: runner,
                                  keyStore: keyStore, defaults: defaults, confirmExit: { exit in
                                      XCTFail("Unexpected end-of-session question: \(exit)")
                                      return false
                                  })
        XCTAssertEqual(workspace.capture.status, "Capture is off.")
        workspace.stopMicrophone()
        XCTAssertEqual(workspace.capture.status, "Microphone capture stopped.")
        workspace.stopScreen()
        XCTAssertEqual(workspace.capture.status, "Screen capture stopped.")

        let injected = makeWorkspace()
        injected.stopMicrophone()
        injected.stopScreen()
        XCTAssertEqual(captureService.calls, [.stopMicrophone, .stopScreen])
        XCTAssertEqual(injected.capture.status, "Capture is off.", "The injected service was bypassed")
    }
}

/// A source check, not a behaviour test: it reads the files under Sources/NexusDesktop and runs
/// no app code. It fails if a file starts or resumes capture on the controller directly, past the
/// model's consent check (M3). It matches text only, so another name for the controller would escape it.
final class CaptureConsentSourceTests: XCTestCase {
    static let forbidden = [
        "capture.startMicrophone(",
        "capture.chooseScreen(",
        "capture.resumeMicrophone(",
        "capture.resumeScreen(",
    ]

    static func violations(in text: String) -> [String] {
        forbidden.filter { text.contains($0) }
    }

    private var desktopSources: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/NexusDesktop")
    }

    func testOnlyTheModelStartsCapture() throws {
        let files = try FileManager.default.contentsOfDirectory(at: desktopSources, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" }
        let names = Set(files.map(\.lastPathComponent))
        // Guard against a vacuous pass: the scan must reach the model and the Live page.
        XCTAssertTrue(names.contains("Workspace.swift"))
        XCTAssertTrue(names.contains("SessionViews.swift"))
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            let name = file.lastPathComponent
            XCTAssertEqual(Self.violations(in: text), [], "\(name) starts capture past the consent check")
        }
    }

    func testTheCheckCatchesADirectStartAndIgnoresTheModel() {
        let caught = [
            "Task { await capture.startMicrophone(locale: studio.speechLocale) }",
            "await studio.capture.chooseScreen(includeSystemAudio: studio.includeSystemAudio,",
            "await self.capture.startMicrophone()",
            "Task { await capture.resumeMicrophone(locale: studio.speechLocale) }",
            "await studio.capture.resumeScreen(includeSystemAudio: true, locale: .automatic)",
        ]
        for line in caught {
            XCTAssertFalse(Self.violations(in: line).isEmpty, "Missed: \(line)")
        }
        let ordinary = [
            "await captureService.startMicrophone(locale: speechLocale)",
            "await captureService.chooseScreen(includeSystemAudio: includeSystemAudio, locale: speechLocale)",
            "studio.toggleMicrophone()",
            "capture.stopMicrophone()",
            "await captureService.resumeMicrophone(locale: speechLocale)",
            "studio.togglePauseScreen()",
            "capture.pauseScreen()",
        ]
        for line in ordinary {
            XCTAssertEqual(Self.violations(in: line), [], "Flagged: \(line)")
        }
    }
}
