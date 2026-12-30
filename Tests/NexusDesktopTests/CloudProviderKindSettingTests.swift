// Copyright (c) 2026 Vineet Bhatt
//
// The cloud provider's kind on API configuration (M5, native providers): remembered by Save provider,
// loaded at launch, and withdrawing consent when it changes. Mocked: a fake or held engine, a temporary
// vault, an in-memory API key store and a private UserDefaults suite (see TestDoubles.swift). Nothing
// reaches a model, the network or the Keychain.
import Foundation
import NexusIntelligence
import XCTest
@testable import NexusDesktop

@MainActor
final class CloudProviderKindSettingTests: WorkspaceTestCase {
    private let kindKey = ProviderSettings.Keys.cloudProvider
    private let endpointKey = ProviderSettings.Keys.endpoint

    func testTheKindIsRememberedOnlyBySaveProviderAndLoadedAtLaunch() async {
        let workspace = makeWorkspace()
        XCTAssertEqual(workspace.config.cloudProvider, .openAICompatible, "Control: the default kind")
        workspace.config.chooseCloudProvider(.anthropic)
        XCTAssertEqual(workspace.config.cloudEndpoint, "https://api.anthropic.com/v1/messages")
        workspace.config.cloudModel = "fixture-model"
        XCTAssertNil(defaults.object(forKey: kindKey), "The kind was saved without Save provider")

        await workspace.saveProvider(key: "", changeKey: false)
        XCTAssertEqual(workspace.message, "Saved provider settings.")
        XCTAssertEqual(defaults.string(forKey: kindKey), "anthropic")
        XCTAssertEqual(defaults.string(forKey: endpointKey), "https://api.anthropic.com/v1/messages")

        let next = makeWorkspace()
        XCTAssertEqual(next.config.cloudProvider, .anthropic)
        XCTAssertEqual(next.config.cloudEndpoint, "https://api.anthropic.com/v1/messages")
        XCTAssertFalse(next.config.cloudConsent, "Consent is never remembered")
    }

    func testAnUnknownStoredKindKeepsTheDefault() {
        defaults.set("a-kind-from-a-later-version", forKey: kindKey)
        XCTAssertEqual(makeWorkspace().config.cloudProvider, .openAICompatible)
        defaults.set("gemini", forKey: kindKey)
        XCTAssertEqual(makeWorkspace().config.cloudProvider, .gemini)
    }

    func testTheGroqPresetIsSavedAsAnOpenAICompatibleEndpointWithItsOwnKey() async {
        let workspace = makeWorkspace()
        workspace.config.chooseCloudProvider(.gemini)
        workspace.config.apply(.groq)
        XCTAssertEqual(workspace.config.cloudProvider, .openAICompatible)
        await workspace.saveProvider(key: "fake-key", changeKey: true)
        XCTAssertEqual(defaults.string(forKey: kindKey), "openAICompatible")
        XCTAssertEqual(defaults.string(forKey: endpointKey), "https://api.groq.com/openai/v1/chat/completions")
        // Keys stay per endpoint, as before.
        let groq = "https://api.groq.com/openai/v1/chat/completions"
        XCTAssertEqual(keyStore.saved, [FakeKeyStore.Saved(key: "fake-key", endpoint: groq)])
    }

    func testARefusedEndpointIsNamedForTheKind() async {
        let workspace = makeWorkspace()
        let expected: [(CloudProviderKind, String)] = [
            (.openAICompatible, "Enter the full HTTPS chat completions endpoint."),
            (.anthropic, "Enter the full HTTPS Messages endpoint."),
            (.gemini, "Enter the full HTTPS Gemini API base URL."),
        ]
        for (kind, message) in expected {
            workspace.config.cloudProvider = kind
            workspace.config.cloudEndpoint = "http://api.example.com/v1"
            await workspace.saveProvider(key: "fake-key", changeKey: true)
            XCTAssertEqual(workspace.message, message)
        }
        XCTAssertNil(defaults.object(forKey: kindKey))
        XCTAssertTrue(keyStore.saved.isEmpty, "A key was stored for a refused endpoint")
    }

    func testChoosingAnotherKindWithdrawsConsentAndStopsARunningCloudAnswer() async throws {
        let engine = makeHeldEngine(route: "api.example.com · model")
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        var settings = workspace.config
        settings.mode = .cloud
        settings.cloudEndpoint = "https://api.example.com/v1/chat/completions"
        settings.cloudModel = "model"
        settings.cloudConsent = true
        settings.cloudContext = [.history, .screen]
        workspace.config = settings
        workspace.ask("What is a heap?", as: .technical, page: .live)
        try await waitUntil { await engine.isHolding(0) }
        let run = workspace.answers.runInProgress

        workspace.config.chooseCloudProvider(.anthropic)
        XCTAssertFalse(workspace.config.cloudConsent)
        XCTAssertEqual(workspace.config.cloudContext, [])
        XCTAssertFalse(workspace.busy, "An answer kept running after the provider changed")
        XCTAssertEqual(workspace.message, "Stopped the answer because cloud processing was turned off. Anything "
                       + "already sent to the cloud provider cannot be recalled. The text shown may be partial.")
        await engine.release(0)
        await run?.value
        XCTAssertTrue(workspace.answers.current.isEmpty, "A stopped answer was recorded")
    }
}
