// Copyright (c) 2026 Vineet Bhatt
//
// The screen-analysis rate setting: what a stored value means, that a choice is remembered, and
// that it reaches the capture controller and the stream configuration it builds.
// `CaptureSettingsTests` are real tests: real UserDefaults kept in a temporary folder and a real
// `CaptureController`, with no fake. No stream is started, so whether ScreenCaptureKit honours the
// interval on a real source is unverified here.
// `CaptureSettingsWorkspaceTests` are mocked: `WorkspaceTestCase` supplies `FakeCaptureService`,
// a fake engine, runner and key store, and a temporary vault (see TestDoubles.swift).
import CoreMedia
import Foundation
import XCTest
@testable import NexusCapture
@testable import NexusDesktop

@MainActor
final class CaptureSettingsTests: XCTestCase {
    private var directory: URL!
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,
                                                                                 isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // A suite name that is a path keeps the plist in the test's folder.
        suiteName = directory.appendingPathComponent("defaults").path
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: directory)
    }

    private func makeSettings(apply: @escaping @MainActor (ScreenAnalysisRate) -> Void = { _ in }) -> CaptureSettings {
        CaptureSettings(defaults: defaults, apply: apply)
    }

    func testNothingStoredGivesTheStandardRate() {
        XCTAssertNil(defaults.object(forKey: CaptureSettings.Keys.screenAnalysisRate))
        XCTAssertEqual(makeSettings().screenAnalysisRate, .twoPerSecond)
        XCTAssertNil(defaults.object(forKey: CaptureSettings.Keys.screenAnalysisRate),
                     "Reading the default wrote it back")
    }

    func testAStoredNumberIsClampedToAnOfferedRate() {
        let cases: [(Any, ScreenAnalysisRate)] = [
            (0.5, .onePerTwoSeconds),
            (1, .onePerSecond),
            (2.0, .twoPerSecond),
            (30, .twoPerSecond),
            (0.05, .onePerTwoSeconds),
            (-1, .onePerTwoSeconds),
            (1.4, .onePerSecond),
        ]
        for (stored, expected) in cases {
            defaults.set(stored, forKey: CaptureSettings.Keys.screenAnalysisRate)
            XCTAssertEqual(makeSettings().screenAnalysisRate, expected, "\(stored)")
        }
    }

    func testAStoredValueThatIsNotANumberGivesTheStandardRate() {
        for stored: Any in ["fast", true, false, Data([1]), ["rate": 1]] {
            defaults.set(stored, forKey: CaptureSettings.Keys.screenAnalysisRate)
            XCTAssertEqual(makeSettings().screenAnalysisRate, .standard, "\(stored)")
        }
        XCTAssertEqual(CaptureSettings.rate(stored: nil), .standard)
        XCTAssertEqual(CaptureSettings.rate(stored: Double.nan), .standard)
    }

    func testAChoiceIsRememberedAcrossLaunches() {
        let settings = makeSettings()
        settings.screenAnalysisRate = .onePerSecond
        XCTAssertEqual(defaults.double(forKey: CaptureSettings.Keys.screenAnalysisRate), 1)
        XCTAssertEqual(makeSettings().screenAnalysisRate, .onePerSecond)

        settings.screenAnalysisRate = .onePerTwoSeconds
        XCTAssertEqual(defaults.double(forKey: CaptureSettings.Keys.screenAnalysisRate), 0.5)
        XCTAssertEqual(makeSettings().screenAnalysisRate, .onePerTwoSeconds)
    }

    /// The stored rate reaches a real controller at once and on every change, and the controller
    /// builds its ScreenCaptureKit configuration with it.
    func testTheRateReachesTheControllerAndItsStreamConfiguration() throws {
        defaults.set(1, forKey: CaptureSettings.Keys.screenAnalysisRate)
        let capture = CaptureController()
        let settings = makeSettings { capture.screenAnalysisRate = $0 }
        XCTAssertEqual(capture.screenAnalysisRate, .onePerSecond, "The stored rate was not applied at once")
        let size = CGSize(width: 1280, height: 800)
        let first = try XCTUnwrap(capture.streamConfiguration(contentSize: size, pointPixelScale: 2,
                                                               capturesAudio: false))
        XCTAssertEqual(first.minimumFrameInterval, CMTime(value: 1, timescale: 1))

        settings.screenAnalysisRate = .onePerTwoSeconds
        XCTAssertEqual(capture.screenAnalysisRate, .onePerTwoSeconds)
        let second = try XCTUnwrap(capture.streamConfiguration(contentSize: size, pointPixelScale: 2,
                                                                capturesAudio: false))
        XCTAssertEqual(second.minimumFrameInterval, CMTime(value: 2, timescale: 1))
    }

    func testEachRateHasASettingsLabel() {
        XCTAssertEqual(ScreenAnalysisRate.allCases.map(\.settingsLabel),
                       ["Every 2 seconds", "Every second", "Twice a second (default)"])
    }
}

@MainActor
final class CaptureSettingsWorkspaceTests: WorkspaceTestCase {
    func testTheWorkspaceGivesTheStoredRateToTheCaptureService() {
        defaults.set(0.5, forKey: CaptureSettings.Keys.screenAnalysisRate)
        let workspace = makeWorkspace()
        XCTAssertEqual(captureService.screenAnalysisRate, .onePerTwoSeconds)

        workspace.captureSettings.screenAnalysisRate = .onePerSecond
        XCTAssertEqual(captureService.screenAnalysisRate, .onePerSecond)
        XCTAssertEqual(defaults.double(forKey: CaptureSettings.Keys.screenAnalysisRate), 1)
    }

    /// Ending the session keeps the rate: it is a preference, not session data.
    func testEndingTheSessionKeepsTheRate() {
        let workspace = makeWorkspace()
        workspace.captureSettings.screenAnalysisRate = .onePerSecond
        workspace.end()
        XCTAssertEqual(workspace.captureSettings.screenAnalysisRate, .onePerSecond)
        XCTAssertEqual(captureService.screenAnalysisRate, .onePerSecond)
    }

    /// Without an injected service, the studio's own controller, the one the views observe, gets
    /// the rate. Nothing is started.
    func testTheStudiosOwnControllerGetsTheRate() {
        defaults.set(1, forKey: CaptureSettings.Keys.screenAnalysisRate)
        let workspace = Workspace(engine: FakeEngine(), vaultService: service, codeRunner: runner,
                                  keyStore: keyStore, defaults: defaults, confirmExit: { exit in
                                      XCTFail("Unexpected end-of-session question: \(exit)")
                                      return false
                                  })
        XCTAssertEqual(workspace.capture.screenAnalysisRate, .onePerSecond)
        workspace.captureSettings.screenAnalysisRate = .twoPerSecond
        XCTAssertEqual(workspace.capture.screenAnalysisRate, .twoPerSecond)
    }
}
