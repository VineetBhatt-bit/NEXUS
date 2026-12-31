// Copyright (c) 2026 Vineet Bhatt
//
// STO-7 (with DESK-11): a cloud answer reads its API key with the endpoint as Save provider stores it,
// trimmed, and is sent to that same endpoint. Mocked: a fake engine that records each request's settings,
// an in-memory API key store, a temporary vault and a private UserDefaults suite (see TestDoubles.swift).
// Nothing reaches a model, the network or the Keychain, so this checks what the app hands the engine,
// not what a provider receives.
import NexusIntelligence
import XCTest
@testable import NexusDesktop

@MainActor
final class CloudKeyEndpointTests: WorkspaceTestCase {
    private let endpoint = "https://api.example.com/v1/chat/completions"
    /// A fake key, assembled so secret scanners do not flag it.
    private let key = "fake-" + "key-" + "0123"

    /// A workspace whose endpoint field holds `typed`, saved with `key`, and then switched to Cloud with consent.
    private func savedAndConsented(_ typed: String, engine: FakeEngine) async -> Workspace {
        let workspace = makeWorkspace(engine: engine)
        var settings = workspace.config
        settings.cloudEndpoint = typed
        settings.cloudModel = "model"
        workspace.config = settings
        await workspace.saveProvider(key: key, changeKey: true)
        settings = workspace.config
        settings.mode = .cloud
        settings.cloudConsent = true
        workspace.config = settings
        return workspace
    }

    /// Regression (STO-7): the key was read with the endpoint as typed, spaces included, so the key Save
    /// provider had stored under the trimmed endpoint was not found and the request went without it.
    func testAKeySavedForAnEndpointTypedWithSpacesIsFoundAndSentThere() async throws {
        let engine = FakeEngine()
        let typed = "  " + endpoint + " \n"
        let workspace = await savedAndConsented(typed, engine: engine)
        XCTAssertEqual(keyStore.saved, [FakeKeyStore.Saved(key: key, endpoint: endpoint)],
                       "Control: Save provider stores the key under the trimmed endpoint")
        XCTAssertEqual(workspace.config.cloudEndpoint, typed, "Control: the field still holds what was typed")

        workspace.ask("What is a heap?", as: .technical, page: .coding)
        await finish(workspace)

        XCTAssertEqual(keyStore.reads, [endpoint], "The key was read with the endpoint as saved")
        let sent = await engine.configurations
        XCTAssertEqual(sent.map(\.cloudAPIKey), [key], "The saved key went with the request")
        XCTAssertEqual(sent.map(\.cloudEndpoint), [endpoint], "The request goes to the endpoint the key is for")
    }

    func testAnEndpointTypedWithoutSpacesIsUnchanged() async throws {
        let engine = FakeEngine()
        let workspace = await savedAndConsented(endpoint, engine: engine)
        workspace.ask("What is a heap?", as: .technical, page: .coding)
        await finish(workspace)
        XCTAssertEqual(keyStore.reads, [endpoint])
        let sent = await engine.configurations
        XCTAssertEqual(sent.map(\.cloudAPIKey), [key])
        XCTAssertEqual(sent.map(\.cloudEndpoint), [endpoint])
    }

    /// An endpoint typed after the save, and not saved, gets only a key saved for it: none here. The saved
    /// endpoint's key never goes to another endpoint.
    func testAnotherEndpointTypedAfterTheSaveGetsNoKey() async throws {
        let engine = FakeEngine()
        let workspace = await savedAndConsented(endpoint, engine: engine)
        let other = "https://other.example.com/v1/chat/completions"
        var settings = workspace.config
        settings.cloudEndpoint = " " + other
        workspace.config = settings
        XCTAssertTrue(workspace.config.cloudConsent, "Control: consent stays on when set directly")

        workspace.ask("What is a heap?", as: .technical, page: .coding)
        await finish(workspace)

        XCTAssertEqual(keyStore.reads, [other])
        let sent = await engine.configurations
        XCTAssertEqual(sent.map(\.cloudAPIKey), [""], "No other endpoint's key was sent")
        XCTAssertEqual(sent.map(\.cloudEndpoint), [other])
    }

    func testALocalAnswerReadsNoKeyAndKeepsTheEndpointAsTyped() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        let typed = " " + endpoint + " "
        workspace.config.cloudEndpoint = typed
        workspace.ask("What is a heap?", as: .technical, page: .coding)
        await finish(workspace)
        XCTAssertEqual(keyStore.reads, [], "A Local answer reads no key")
        let sent = await engine.configurations
        XCTAssertEqual(sent.map(\.cloudAPIKey), [""])
        XCTAssertEqual(sent.map(\.cloudEndpoint), [typed], "A Local answer's settings are passed on unchanged")
    }
}
