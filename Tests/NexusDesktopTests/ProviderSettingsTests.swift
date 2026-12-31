// Copyright (c) 2026 Vineet Bhatt
//
// Tests for inference settings and the cloud provider through the `Workspace` facade.
// Mocked: `FakeEngine` supplies the model inventory and `FakeKeyStore` stands in for the
// Keychain (see TestDoubles.swift). Nothing is sent to a provider.
import Combine
import Foundation
import NexusIntelligence
import NexusStorage
import XCTest
@testable import NexusDesktop

@MainActor
final class ProviderSettingsTests: WorkspaceTestCase {
    private let endpointKey = ProviderSettings.Keys.endpoint
    private let cloudModelKey = ProviderSettings.Keys.cloudModel
    private let localModelKey = ProviderSettings.Keys.localModel
    private let validEndpoint = "https://api.example.com/v1/chat/completions"

    // MARK: Remembered settings

    func testSavedSettingsAreLoadedAndConsentStartsOff() {
        defaults.set(validEndpoint, forKey: endpointKey)
        defaults.set("example-model", forKey: cloudModelKey)
        defaults.set("qwen3-coder:30b", forKey: localModelKey)
        let workspace = makeWorkspace()
        XCTAssertEqual(workspace.config.cloudEndpoint, validEndpoint)
        XCTAssertEqual(workspace.config.cloudModel, "example-model")
        XCTAssertEqual(workspace.config.localModel, "qwen3-coder:30b")
        XCTAssertFalse(workspace.config.cloudConsent)
        XCTAssertTrue(workspace.config.cloudContext.isEmpty)
        XCTAssertEqual(workspace.config.mode, .local)
    }

    /// Every key this test's settings store holds.
    private func storedKeys() -> Set<String> {
        Set((defaults.persistentDomain(forName: suiteName) ?? [:]).keys)
    }

    func testLoadingSettingsWritesNothingToUserDefaults() {
        _ = makeWorkspace()
        XCTAssertEqual(storedKeys(), [])
    }

    func testOnlyTheChosenLocalModelIsRememberedAtOnce() {
        let workspace = makeWorkspace()
        workspace.config.mode = .cloud
        workspace.config.cloudEndpoint = validEndpoint
        workspace.config.cloudModel = "example-model"
        workspace.config.cloudConsent = true
        workspace.config.cloudContext = Set(ContextSource.allCases)
        XCTAssertEqual(storedKeys(), [], "A setting was saved without Save provider or the model picker")

        // The Models page's picker.
        workspace.config.localModel = "qwen3-coder:30b"
        XCTAssertEqual(defaults.string(forKey: localModelKey), "qwen3-coder:30b")
        XCTAssertEqual(storedKeys(), [localModelKey])

        // The next launch remembers the model, but not the route, consent or scope.
        let next = makeWorkspace()
        XCTAssertEqual(next.config.localModel, "qwen3-coder:30b")
        XCTAssertEqual(next.config.mode, .local, "The cloud route outlived the session")
        XCTAssertFalse(next.config.cloudConsent, "Cloud consent outlived the session")
        XCTAssertTrue(next.config.cloudContext.isEmpty, "The cloud context scope outlived the session")

        // "Automatic routing".
        workspace.config.localModel = ""
        XCTAssertEqual(defaults.string(forKey: localModelKey), "")
    }

    // MARK: Local context window (INFE-1)

    func testContextWindowAndAnswerLengthAreRememberedWhenChosen() {
        let workspace = makeWorkspace()
        XCTAssertEqual(workspace.config.localContextTokens, 16_384)
        XCTAssertEqual(workspace.config.localOutputTokens, 4_096)

        // The Models page's pickers.
        workspace.config.localContextTokens = 8_192
        XCTAssertEqual(storedKeys(), [ProviderSettings.Keys.localContext])
        workspace.config.localOutputTokens = 2_048
        XCTAssertEqual(storedKeys(), [ProviderSettings.Keys.localContext, ProviderSettings.Keys.localOutput])

        workspace.end()
        XCTAssertEqual(workspace.config.localContextTokens, 8_192, "Ending the session reset the window")
        let next = makeWorkspace()
        XCTAssertEqual(next.config.localContextTokens, 8_192)
        XCTAssertEqual(next.config.localOutputTokens, 2_048)
    }

    func testAStoredWindowThePageDoesNotOfferIsIgnored() {
        defaults.set(12_345, forKey: ProviderSettings.Keys.localContext)
        defaults.set(3_000, forKey: ProviderSettings.Keys.localOutput)
        let unoffered = makeWorkspace()
        XCTAssertEqual(unoffered.config.localContextTokens, 16_384)
        XCTAssertEqual(unoffered.config.localOutputTokens, 4_096)

        // Offered values stored with the wrong type.
        defaults.set("8192", forKey: ProviderSettings.Keys.localContext)
        defaults.set("2048", forKey: ProviderSettings.Keys.localOutput)
        let wrongType = makeWorkspace()
        XCTAssertEqual(wrongType.config.localContextTokens, 16_384)
        XCTAssertEqual(wrongType.config.localOutputTokens, 4_096)
    }

    // MARK: Saving the provider

    func testSaveProviderRejectsAnythingButAFullHTTPSEndpoint() async {
        let workspace = makeWorkspace()
        let rejected = [
            "",
            "not a url",
            "http://api.example.com/v1/chat/completions",
            "https://api.example.com",
            "https://api.example.com/",
            "https://user:" + "pass@api.example.com/v1/chat/completions",
            // A key pasted as the URL's user name, with no password.
            "https://" + "token@api.example.com/v1/chat/completions",
            "https://api.example.com/v1/chat/completions#top",
            "https:///v1/chat/completions",
        ]
        for endpoint in rejected {
            workspace.config.cloudEndpoint = endpoint
            workspace.message = ""
            await workspace.saveProvider(key: "fake-key", changeKey: true)
            XCTAssertEqual(workspace.message, "Enter the full HTTPS chat completions endpoint.", endpoint)
        }
        XCTAssertNil(defaults.object(forKey: endpointKey))
        XCTAssertNil(defaults.object(forKey: cloudModelKey))
        XCTAssertTrue(keyStore.saved.isEmpty, "A key was stored for a rejected endpoint")
    }

    func testSaveProviderSaysWhyAnEndpointWithAQueryStringIsRefused() async {
        // INT-13: refused on purpose, since a query string can carry a credential; the message says so.
        let workspace = makeWorkspace()
        let rejected = [
            "https://api.example.com/v1/chat/completions?key=" + "abc",
            "https://api.example.com/v1/chat/completions?api-version=2024-10-21",
            "https://api.example.com/v1/chat/completions?",
        ]
        for endpoint in rejected {
            workspace.config.cloudEndpoint = endpoint
            workspace.message = ""
            await workspace.saveProvider(key: "fake-key", changeKey: true)
            XCTAssertEqual(workspace.message, ProviderSettings.queryRefusal, endpoint)
        }
        XCTAssertTrue(ProviderSettings.queryRefusal.contains("because one can carry a credential"))
        XCTAssertTrue(ProviderSettings.queryRefusal.contains("API key field"))
        XCTAssertNil(defaults.object(forKey: endpointKey))
        XCTAssertNil(defaults.object(forKey: cloudModelKey))
        XCTAssertTrue(keyStore.saved.isEmpty, "A key was stored for a rejected endpoint")
    }

    func testSaveProviderRemembersTheEndpointAndChangesTheKeyOnlyWhenAsked() async {
        let workspace = makeWorkspace()
        workspace.config.cloudEndpoint = "  " + validEndpoint + " \n"
        workspace.config.cloudModel = "example-model"

        await workspace.saveProvider(key: "fake-key", changeKey: false)
        XCTAssertEqual(workspace.message, "Saved provider settings.")
        XCTAssertEqual(defaults.string(forKey: endpointKey), validEndpoint, "The endpoint was not trimmed")
        XCTAssertEqual(defaults.string(forKey: cloudModelKey), "example-model")
        XCTAssertTrue(keyStore.saved.isEmpty, "The key changed although the user did not ask")
        XCTAssertFalse(workspace.config.cloudConsent, "Saving a provider turned cloud processing on")

        await workspace.saveProvider(key: "fake-key", changeKey: true)
        XCTAssertEqual(keyStore.saved, [FakeKeyStore.Saved(key: "fake-key", endpoint: validEndpoint)])

        // An empty key with "Update Keychain credential" on removes the stored key.
        await workspace.saveProvider(key: "", changeKey: true)
        XCTAssertEqual(keyStore.saved.last, FakeKeyStore.Saved(key: "", endpoint: validEndpoint))
    }

    func testKeychainFailureIsReportedAndNothingIsSaved() async {
        let failure = StorageError.keychain(-25308)
        keyStore.failure = failure
        let workspace = makeWorkspace()
        workspace.config.cloudEndpoint = validEndpoint
        await workspace.saveProvider(key: "fake-key", changeKey: true)
        XCTAssertEqual(workspace.message, failure.localizedDescription)
        XCTAssertNil(defaults.object(forKey: endpointKey))
        XCTAssertNil(defaults.object(forKey: cloudModelKey))
    }

    // MARK: Model inventory

    func testInventoryStatusFollowsWhatOllamaReports() async {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        XCTAssertEqual(workspace.modelStatus, "Inventory has not been checked.")

        await workspace.refreshModels()
        XCTAssertEqual(workspace.modelStatus, "No compatible model in Ollama.")
        XCTAssertTrue(workspace.models.isEmpty)

        await engine.set(models: [FakeEngine.model("qwen3-coder:30b")])
        await workspace.refreshModels()
        XCTAssertEqual(workspace.modelStatus, "1 local model available")
        XCTAssertEqual(workspace.models.map(\.name), ["qwen3-coder:30b"])

        await engine.set(models: [FakeEngine.model("a"), FakeEngine.model("b")])
        await workspace.refreshModels()
        XCTAssertEqual(workspace.modelStatus, "2 local models available")

        await engine.set(inventoryFailure: InferenceFailure.noLocalModel)
        await workspace.refreshModels()
        XCTAssertEqual(workspace.modelStatus, "Ollama unavailable. Start Ollama and refresh.")
        XCTAssertTrue(workspace.models.isEmpty, "Models from an earlier check were still listed")
        XCTAssertFalse(workspace.loadingModels)
    }

    func testRefreshWhileOneRunsIsIgnored() async {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        // Both tasks run on the main actor in order: the first starts the refresh and
        // waits for Ollama, then the second finds it under way.
        let first = Task { await workspace.refreshModels() }
        let second = Task { await workspace.refreshModels() }
        await first.value
        await second.value
        let calls = await engine.inventoryCalls
        XCTAssertEqual(calls, 1, "A second inventory request started while one was running")
        XCTAssertFalse(workspace.loadingModels)
    }

    func testStartupReadsTheInventory() async {
        let engine = FakeEngine()
        await engine.set(models: [FakeEngine.model("qwen3-coder:30b")])
        let workspace = makeWorkspace(engine: engine)
        await workspace.bootstrap()
        XCTAssertEqual(workspace.modelStatus, "1 local model available")
    }

    // MARK: Session

    func testEndingTheSessionKeepsTheProviderButWithdrawsConsent() {
        let workspace = makeWorkspace()
        workspace.config.localModel = "qwen3-coder:30b"
        workspace.config.cloudEndpoint = validEndpoint
        workspace.config.cloudModel = "example-model"
        workspace.config.mode = .hybrid
        workspace.config.cloudConsent = true
        workspace.config.cloudContext = [.history]

        workspace.end()
        XCTAssertEqual(workspace.config.mode, .local)
        XCTAssertFalse(workspace.config.cloudConsent)
        XCTAssertTrue(workspace.config.cloudContext.isEmpty)
        XCTAssertEqual(workspace.config.localModel, "qwen3-coder:30b")
        XCTAssertEqual(workspace.config.cloudEndpoint, validEndpoint)
        XCTAssertEqual(workspace.config.cloudModel, "example-model")
    }

    // Views observe only `Workspace`, so the settings model's changes must reach it,
    // synchronously and before the change.
    func testProviderChangesReachTheViewsBeforeTheyHappen() async {
        let workspace = makeWorkspace()
        var localModels: [String] = []
        var loading: [Bool] = []
        let subscription = workspace.objectWillChange.sink { [unowned workspace] _ in
            localModels.append(workspace.config.localModel)
            loading.append(workspace.loadingModels)
        }
        defer { subscription.cancel() }

        workspace.config.localModel = "qwen3-coder:30b"
        XCTAssertEqual(localModels.last, "")

        let beforeSend = localModels.count
        workspace.provider.objectWillChange.send()
        XCTAssertEqual(localModels.count, beforeSend + 1)

        let beforeRefresh = loading.count
        await workspace.refreshModels()
        XCTAssertEqual(loading.dropFirst(beforeRefresh).first, false,
                       "The views were told only after the refresh started")
        XCTAssertGreaterThan(loading.count, beforeRefresh + 1, "The refresh's result did not notify the views")
    }
}
