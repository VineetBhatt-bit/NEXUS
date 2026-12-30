// Copyright (c) 2026 Vineet Bhatt
//
// Permissions onboarding. Real tests: the guide's rows are pure logic over fixed states, the
// usage strings are compared with packaging/Info.plist, the first-launch gate uses real
// preferences in a temporary suite, and the source check reads files. No permission is read,
// requested or changed, and nothing is captured or shown.
import Foundation
import XCTest
import NexusCapture
@testable import NexusDesktop

final class PermissionsGuideTests: XCTestCase {
    private func states(microphone: PermissionAccess = .allowed, speech: PermissionAccess = .allowed,
                        screen: PermissionAccess = .allowed) -> CapturePermissionStates {
        CapturePermissionStates(microphone: microphone, speechRecognition: speech, screenRecording: screen)
    }

    private var repository: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    func testThereIsOneRowPerPermissionInOrder() {
        let rows = PermissionsGuide.rows(states())
        XCTAssertEqual(rows.map(\.item), [.microphone, .speechRecognition, .screenRecording, .systemAudio])
        XCTAssertTrue(rows.allSatisfy { $0.status == "Allowed" && $0.tone == .allowed })
    }

    func testEachRowShowsItsOwnState() {
        let rows = PermissionsGuide.rows(states(microphone: .denied, speech: .notYetAsked, screen: .notGranted))
        XCTAssertEqual(rows[0].status, "Denied")
        XCTAssertEqual(rows[0].tone, .blocked)
        XCTAssertEqual(rows[1].status, "Not asked yet")
        XCTAssertEqual(rows[1].tone, .pending)
        XCTAssertEqual(rows[2].status, "Not allowed for all screens")
        XCTAssertEqual(rows[2].tone, .pending)
        XCTAssertTrue(rows[2].detail?.contains("system picker") == true)
    }

    /// System audio comes with the picked screen source and is transcribed by speech recognition.
    func testSystemAudioFollowsScreenRecordingUnlessSpeechIsBlocked() {
        XCTAssertEqual(PermissionsGuide.access(.systemAudio, in: states(screen: .notGranted)), .notGranted)
        XCTAssertEqual(PermissionsGuide.access(.systemAudio, in: states(screen: .allowed)), .allowed)
        XCTAssertEqual(PermissionsGuide.access(.systemAudio, in: states(speech: .notYetAsked, screen: .allowed)),
                       .allowed)
        for blocked in [PermissionAccess.denied, .restricted] {
            let audio = PermissionsGuide.rows(states(speech: blocked, screen: .allowed))[3]
            XCTAssertEqual(audio.tone, .blocked)
            XCTAssertTrue(audio.detail?.contains("speech recognition") == true, audio.detail ?? "")
        }
    }

    func testUnknownAndRestrictedNeverReadAsAllowed() {
        XCTAssertEqual(PermissionsGuide.tone(.unknown), .pending)
        XCTAssertEqual(PermissionsGuide.status(.unknown), "Unknown")
        XCTAssertEqual(PermissionsGuide.tone(.restricted), .blocked)
        XCTAssertNotNil(PermissionsGuide.detail(.microphone, access: .restricted, states: states()))
    }

    func testEachRowOpensItsPrivacyPane() {
        let panes = PermissionsGuide.Item.allCases.map { PermissionsGuide.settingsURL($0).absoluteString }
        let prefix = "x-apple.systempreferences:com.apple.preference.security?Privacy_"
        XCTAssertEqual(panes, [prefix + "Microphone", prefix + "SpeechRecognition", prefix + "ScreenCapture",
                               prefix + "ScreenCapture"])
    }

    /// The guide says why in the same words macOS shows in its prompt, from the bundle's Info.plist.
    func testTheReasonsAreTheBundleUsageStrings() throws {
        let url = repository.appendingPathComponent("packaging/Info.plist")
        let data = try Data(contentsOf: url)
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        for item in PermissionsGuide.Item.allCases {
            let key = PermissionsGuide.usageKey(item)
            let usage = try XCTUnwrap(plist[key] as? String, "packaging/Info.plist has no \(key)")
            XCTAssertEqual(PermissionsGuide.why(item), usage, item.rawValue)
        }
    }

    /// A source check, not a behaviour test: the guide's files must not name an API that asks for a
    /// permission or starts capture, comments included.
    func testTheGuideSourcesNeverRequestAPermissionOrStartCapture() throws {
        let forbidden = ["requestaccess", "requestauthorization", "cgrequestscreencaptureaccess",
                         "sccontentsharingpicker", "scshareablecontent", "scstream", "avcapturesession",
                         "avaudioengine", "startcapture", "capturecontroller", "captureservice"]
        let files = ["Sources/NexusCapture/CapturePermissionStatus.swift",
                     "Sources/NexusDesktop/PermissionsGuide.swift",
                     "Sources/NexusDesktop/PermissionsGuideView.swift",
                     "Sources/NexusDesktop/PermissionsOnboarding.swift"]
        for file in files {
            let text = try String(contentsOf: repository.appendingPathComponent(file), encoding: .utf8).lowercased()
            XCTAssertTrue(text.contains("copyright (c) 2026 vineet bhatt"), "\(file) was not read")
            for name in forbidden {
                XCTAssertFalse(text.contains(name), "\(file) names \(name)")
            }
        }
    }
}

/// The first-launch gate, with real preferences in a temporary suite.
@MainActor
final class PermissionsOnboardingTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        // A suite name that is a path keeps the plist out of the shared test domain.
        suiteName = folder.appendingPathComponent("defaults").path
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testTheGuideIsPresentedAtTheFirstLaunchOnly() {
        let first = PermissionsOnboarding(defaults: defaults)
        XCTAssertFalse(first.presented)
        XCTAssertFalse(first.wasShown)
        first.presentIfFirstLaunch()
        XCTAssertTrue(first.presented)
        XCTAssertTrue(defaults.bool(forKey: PermissionsOnboarding.shownKey))

        // Closing it and launching again does not bring it back.
        first.presented = false
        first.presentIfFirstLaunch()
        XCTAssertFalse(first.presented)
        let second = PermissionsOnboarding(defaults: defaults)
        second.presentIfFirstLaunch()
        XCTAssertFalse(second.presented)
    }

    func testAMacThatAlreadySawItIsNotShownItAgain() {
        defaults.set(true, forKey: PermissionsOnboarding.shownKey)
        let onboarding = PermissionsOnboarding(defaults: defaults)
        onboarding.presentIfFirstLaunch()
        XCTAssertFalse(onboarding.presented)
    }
}
