// Copyright (c) 2026 Vineet Bhatt
//
// The labels two release criteria ask the app to show (DEVELOPMENT_ROADMAP.md, "Release criteria"):
// cloud labelled experimental (9) and the build saying what it is (16).
//
// Mocked: a temporary vault, a fake engine and fake services stand in for the real ones, and no
// cloud provider, Ollama or network is involved. The settings pages are hosted offscreen and
// SwiftUI's accessibility tree is read in process, as SpokenQuestionCardAccessibilityTests does.
// This is SwiftUI's tree, not VoiceOver's speech, and how the labels look is not checked: both
// stay on-screen checks, as does a look at About in a built bundle.
import AppKit
import SwiftUI
import XCTest
@testable import NexusDesktop
import NexusIntelligence

@MainActor
extension WorkspaceTestCase {
    /// Every label and string value in `view`'s accessibility tree, in order, hosted offscreen at
    /// the width a card gets in the narrowest studio window (StudioRenderTests).
    ///
    /// SwiftUI builds that tree only while an assistive app is connected. VoiceOver tells an app
    /// by setting the `AXEnhancedUserInterface` attribute on it, which is not public API. This sets
    /// it for the test process and clears it after the test.
    fileprivate func settingsTexts<Content: View>(of view: Content) -> [String] {
        _ = NSApplication.shared
        let setter = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        let attribute = "AXEnhancedUserInterface"
        _ = NSApp.perform(setter, with: true as NSNumber, with: attribute)
        addTeardownBlock {
            MainActor.assumeIsolated {
                _ = NSApp.perform(setter, with: false as NSNumber, with: attribute)
            }
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 1_600),
                              styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: view.frame(width: 476))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        addTeardownBlock {
            MainActor.assumeIsolated {
                window.close()
            }
        }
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
        for child in host.accessibilityChildren() ?? [] {
            visit(child as AnyObject)
        }
        return found
    }
}

/// Release criterion 9: no real cloud provider has ever been called, so the app labels cloud
/// experimental where a provider is set up and where cloud is allowed.
@MainActor
final class ExperimentalCloudLabelTests: WorkspaceTestCase {
    /// The label's words. Provisional: the owner may change them, and this test with them.
    private let notice = "Experimental: tested with mocks only, never with a real provider."
    private let endpoint = "https://api.example.test/v1/chat/completions"

    func testTheNoticeHasTheProvisionalWording() {
        XCTAssertEqual(ExperimentalCloudNotice.text, notice)
    }

    /// API configuration on the local route: the Cloud provider card carries the label, between its
    /// heading and the Inference permissions card, which shows no cloud control on this route.
    func testTheCloudProviderCardSaysCloudIsExperimental() throws {
        let workspace = makeWorkspace()
        XCTAssertEqual(workspace.config.mode, .local, "Control: a new workspace starts on the local route")

        let texts = settingsTexts(of: SettingsPanel(page: .api).environmentObject(workspace))
        let all = texts.joined(separator: "\n")
        XCTAssertEqual(texts.filter { $0 == notice }.count, 1,
                       "The Cloud provider card does not say cloud is experimental:\n\(all)")
        let card = try XCTUnwrap(texts.firstIndex(of: "Cloud provider"), "No Cloud provider card:\n\(all)")
        let permissions = try XCTUnwrap(texts.firstIndex(of: "Inference permissions"),
                                        "No Inference permissions card:\n\(all)")
        let label = try XCTUnwrap(texts.firstIndex(of: notice))
        XCTAssertTrue(card < label && label < permissions, "The label is outside the Cloud provider card:\n\(all)")
    }

    /// On the hybrid and cloud routes, on both pages that show the cloud consent controls, the
    /// label is read inside Inference permissions, before the consent checkbox.
    func testTheCloudConsentControlsSayCloudIsExperimental() throws {
        let consent = "Allow sending my question to api.example.test this session"
        for page in [Page.privacy, .api] {
            for mode in [InferenceMode.hybrid, .cloud] {
                let workspace = makeWorkspace()
                var settings = workspace.config
                settings.mode = mode
                settings.cloudEndpoint = endpoint
                workspace.config = settings

                let texts = settingsTexts(of: SettingsPanel(page: page).environmentObject(workspace))
                let all = texts.joined(separator: "\n")
                let context = "\(page.rawValue), \(mode.rawValue) route"
                let permissions = try XCTUnwrap(texts.firstIndex(of: "Inference permissions"),
                                                "No Inference permissions card (\(context)):\n\(all)")
                let toggle = try XCTUnwrap(texts.firstIndex(of: consent),
                                           "No cloud consent checkbox (\(context)):\n\(all)")
                let label = texts.indices.last { texts[$0] == notice }
                XCTAssertNotNil(label, "The cloud consent controls do not say cloud is experimental (\(context))")
                if let label {
                    XCTAssertTrue(permissions < label && label < toggle,
                                  "The label is not read before the consent checkbox (\(context)):\n\(all)")
                }
            }
        }
    }
}

/// Release criterion 16: About shows the version and build number from the app bundle's Info.plist,
/// and a pre-release keeps the "Development version" and "Development build" labels.
@MainActor
final class AboutBuildIdentityTests: WorkspaceTestCase {
    private func info(version: String?, build: String?,
                      identifier: String = BuildIdentity.appBundleIdentifier) -> [String: Any] {
        var info: [String: Any] = ["CFBundleIdentifier": identifier]
        info["CFBundleShortVersionString"] = version
        info["CFBundleVersion"] = build
        return info
    }

    private var repositoryRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    // MARK: The page

    /// A version the code could not have written: About must show the bundle's, not "1.0.0".
    func testAboutShowsTheBundlesVersionAndBuildNumberAndKeepsTheDevelopmentLabels() {
        let workspace = makeWorkspace()
        let build = BuildIdentity(infoDictionary: info(version: "9.8.7", build: "42"))
        let texts = settingsTexts(of: SettingsPanel(page: .about, build: build).environmentObject(workspace))
        let all = texts.joined(separator: "\n")
        XCTAssertTrue(all.contains("9.8.7 (42)"), "About does not show the bundle's version:\n\(all)")
        XCTAssertFalse(all.contains("1.0.0"), "About shows a version written in code:\n\(all)")
        XCTAssertTrue(all.contains("Development version"),
                      "About lost the \u{201C}Development version\u{201D} label:\n\(all)")
        XCTAssertTrue(texts.contains { $0.hasPrefix("Development build. ") },
                      "About lost the \u{201C}Development build\u{201D} label:\n\(all)")
    }

    /// With no identity passed, About reads the main bundle. Under `swift test` that is the xctest
    /// tool, so About says the version is unknown instead of showing Xcode's.
    func testAboutReadsTheMainBundleByDefault() {
        let workspace = makeWorkspace()
        let texts = settingsTexts(of: SettingsPanel(page: .about).environmentObject(workspace))
        let all = texts.joined(separator: "\n")
        let expected = BuildIdentity(infoDictionary: Bundle.main.infoDictionary).versionText
        XCTAssertTrue(all.contains(expected), "About does not show the main bundle's version, \(expected):\n\(all)")
        if Bundle.main.bundleIdentifier != BuildIdentity.appBundleIdentifier {
            XCTAssertEqual(expected, BuildIdentity.unknownVersion)
            XCTAssertFalse(all.contains("1.0.0"), "About shows a version written in code:\n\(all)")
        }
    }

    // MARK: Reading the Info.plist

    func testCurrentIsReadFromTheMainBundle() {
        XCTAssertEqual(BuildIdentity.current, BuildIdentity(infoDictionary: Bundle.main.infoDictionary))
    }

    /// The bundle's Info.plist is packaging/Info.plist, so its version is what a built app shows.
    /// The expected text is built from the file, so changing the version does not break this test.
    func testTheAppBundlesInfoPlistGivesItsVersionAndBuildNumber() throws {
        let url = repositoryRoot.appendingPathComponent("packaging/Info.plist")
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        let info = try XCTUnwrap(plist as? [String: Any])
        XCTAssertEqual(info["CFBundleIdentifier"] as? String, BuildIdentity.appBundleIdentifier,
                       "packaging/Info.plist's bundle identifier changed, so About would read no version")
        let version = try XCTUnwrap(info["CFBundleShortVersionString"] as? String)
        let build = try XCTUnwrap(info["CFBundleVersion"] as? String)
        XCTAssertEqual(BuildIdentity(infoDictionary: info).versionText, "\(version) (\(build))")
    }

    func testOnlyTheAppsOwnInfoPlistIsRead() {
        XCTAssertEqual(BuildIdentity(infoDictionary: nil).versionText, BuildIdentity.unknownVersion)
        XCTAssertEqual(BuildIdentity(infoDictionary: [:]).versionText, BuildIdentity.unknownVersion)
        // The xctest tool's embedded Info.plist, which is the main bundle under `swift test`.
        let xctest = info(version: "27.3", build: "25517", identifier: "com.apple.dt.xctest.tool")
        XCTAssertEqual(BuildIdentity(infoDictionary: xctest).versionText, BuildIdentity.unknownVersion)
        let unnamed: [String: Any] = ["CFBundleShortVersionString": "2.0.0", "CFBundleVersion": "7"]
        XCTAssertEqual(BuildIdentity(infoDictionary: unnamed).versionText, BuildIdentity.unknownVersion)
    }

    func testAMissingOrEmptyFieldIsLeftOut() {
        XCTAssertEqual(BuildIdentity(infoDictionary: info(version: "2.0.0", build: nil)).versionText, "2.0.0")
        XCTAssertEqual(BuildIdentity(infoDictionary: info(version: "2.0.0", build: " ")).versionText, "2.0.0")
        XCTAssertEqual(BuildIdentity(infoDictionary: info(version: nil, build: "7")).versionText,
                       BuildIdentity.unknownVersion)
        XCTAssertEqual(BuildIdentity(infoDictionary: info(version: "", build: "7")).versionText,
                       BuildIdentity.unknownVersion)
        XCTAssertEqual(BuildIdentity(infoDictionary: info(version: " 2.0.0\n", build: "7")).versionText, "2.0.0 (7)")
        var numeric = info(version: "2.0.0", build: nil)
        numeric["CFBundleVersion"] = 7
        XCTAssertEqual(BuildIdentity(infoDictionary: numeric).versionText, "2.0.0",
                       "A build number that is not a string was shown")
    }
}
