// Copyright (c) 2026 Vineet Bhatt
//
// The cloud provider's kind on API configuration (M5, native providers): remembered by Save provider,
// loaded at launch, and withdrawing consent when it changes. Mocked: a fake or held engine, a temporary
// vault, an in-memory API key store and a private UserDefaults suite (see TestDoubles.swift). Nothing
// reaches a model, the network or the Keychain.
import Foundation
// For `CloudProviders.make`, the provider's own refusal.
@testable import NexusIntelligence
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

    /// Regression (native-providers review, low): Save provider accepted a Gemini base URL that the provider
    /// refuses at the first request, a path with ":" or a "models" segment, and said "Saved". Both now ask
    /// one check (`CloudProviderKind.endpointProblem`), so the refusal comes at save, with the same words.
    func testAGeminiBaseURLTheProviderRefusesIsNotSaved() async throws {
        let workspace = makeWorkspace()
        workspace.config.chooseCloudProvider(.gemini)
        workspace.config.cloudModel = "gemini-fixture"
        let refused = ["https://generativelanguage.googleapis.com/v1beta/models/gemini-fixture",
                       "https://generativelanguage.googleapis.com/v1beta/models",
                       "https://generativelanguage.googleapis.com/v1beta/x:streamGenerateContent"]
        for endpoint in refused {
            workspace.config.cloudEndpoint = endpoint
            let url = try XCTUnwrap(URL(string: endpoint))
            let message = try XCTUnwrap(CloudProviderKind.gemini.endpointProblem(url), endpoint)
            XCTAssertThrowsError(try CloudProviders.make(.gemini, endpoint: url, model: "gemini-fixture", apiKey: ""),
                                 "Control: the provider refuses \(endpoint)") { error in
                guard case .invalid(let text)? = error as? InferenceFailure else {
                    return XCTFail("Not the base URL refusal: \(error)")
                }
                XCTAssertEqual(text, message)
            }
            await workspace.saveProvider(key: "fake-key", changeKey: true)
            XCTAssertEqual(workspace.message, message, endpoint)
        }
        XCTAssertNil(defaults.object(forKey: endpointKey), "A refused base URL was saved")
        XCTAssertTrue(keyStore.saved.isEmpty, "A key was stored for a refused base URL")

        // Control: the documented base URL is saved, and other kinds keep their paths.
        workspace.config.cloudEndpoint = "https://generativelanguage.googleapis.com/v1beta"
        await workspace.saveProvider(key: "", changeKey: false)
        XCTAssertEqual(workspace.message, "Saved provider settings.")
        let messages = try XCTUnwrap(URL(string: "https://example.com/v1/models/x:chat"))
        XCTAssertNil(CloudProviderKind.anthropic.endpointProblem(messages))
        XCTAssertNil(CloudProviderKind.openAICompatible.endpointProblem(messages))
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
