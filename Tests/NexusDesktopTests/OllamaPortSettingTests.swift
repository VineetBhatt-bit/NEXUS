// Copyright (c) 2026 Vineet Bhatt
//
// The Ollama port setting in Settings › Models: validation, storage, and that the inventory, the
// questions and "Check model" all use the chosen port.
//
// - Not mocked: `OllamaPortText` is pure and is tested with plain values.
// - Mocked: everything that goes through `Workspace`. `PortRecordingEngine` and
//   `PortRecordingModelCheck` (below) stand in for `InferenceEngine` and `OllamaModelCheck` and
//   record the endpoint they are asked to use; settings are in a temporary UserDefaults suite. No
//   Ollama or network is involved. `OllamaEndpointRequestTests` checks where the real engine and
//   model check address their requests, against a recording URLProtocol.
// "Delete everything" resetting the port is tested in DeleteEverythingTests.
import Foundation
import NexusIntelligence
import XCTest
@testable import NexusDesktop

/// Test doubles written before the port setting read no port, so they answer as their port-less
/// methods do. Only the test target sees these defaults: the app's engine and model check implement
/// the port variants themselves, or the app does not compile.
extension AnswerEngine {
    func localModels(at endpoint: OllamaEndpoint) async throws -> [LocalModel] {
        try await localModels()
    }
}

extension ModelChecking {
    func check(model name: String, contextTokens: Int, endpoint: OllamaEndpoint) async -> ModelHealth {
        await check(model: name, contextTokens: contextTokens)
    }
}

/// An engine that records the endpoint of every inventory read and the configuration of every
/// question. It can hold the next inventory read until the test releases it; a held read gives up by
/// itself after `gateDeadline`, so a test that never releases it fails instead of hanging. Each port
/// can list its own models or fail on its own, as two services would; a read answers as its port did
/// when the read began.
actor PortRecordingEngine: AnswerEngine {
    private(set) var inventoryEndpoints: [OllamaEndpoint] = []
    /// Inventory reads that named no port. The app must always name one.
    private(set) var portlessInventoryReads = 0
    private(set) var configurations: [InferenceConfiguration] = []
    private(set) var timedOut = false
    private var models: [LocalModel] = []
    private var modelsByEndpoint: [OllamaEndpoint: [LocalModel]] = [:]
    private var inventoryFailure: Error?
    private var failuresByEndpoint: [OllamaEndpoint: Error] = [:]
    private var holdsNextInventory = false
    private var held: CheckedContinuation<Void, Never>?

    var isHoldingInventory: Bool {
        held != nil
    }

    func set(models: [LocalModel]) {
        self.models = models
    }

    func set(models: [LocalModel], at endpoint: OllamaEndpoint) {
        modelsByEndpoint[endpoint] = models
    }

    func set(inventoryFailure: Error?) {
        self.inventoryFailure = inventoryFailure
    }

    func set(inventoryFailure: Error, at endpoint: OllamaEndpoint) {
        failuresByEndpoint[endpoint] = inventoryFailure
    }

    func holdNextInventory() {
        holdsNextInventory = true
    }

    func release() {
        held?.resume()
        held = nil
    }

    func answer(_ request: InterviewRequest, configuration: InferenceConfiguration,
                onEvent: @escaping InferenceEngine.EventHandler) async throws {
        configurations.append(configuration)
        let route = InferenceRoute(label: "Ollama · port:1b", isLocal: true, sources: request.derivedSources)
        await onEvent(.route(route))
        await onEvent(.token("A queue is first in, first out."))
    }

    func clearCache() async {}

    func localModels() async throws -> [LocalModel] {
        portlessInventoryReads += 1
        return models
    }

    func localModels(at endpoint: OllamaEndpoint) async throws -> [LocalModel] {
        inventoryEndpoints.append(endpoint)
        let found = modelsByEndpoint[endpoint] ?? models
        let failure = failuresByEndpoint[endpoint] ?? inventoryFailure
        if holdsNextInventory {
            holdsNextInventory = false
            await withCheckedContinuation { continuation in
                held = continuation
                Task {
                    try? await Task.sleep(nanoseconds: gateDeadline)
                    self.giveUp()
                }
            }
        }
        if let failure {
            throw failure
        }
        return found
    }

    private func giveUp() {
        guard let held else {
            return
        }
        timedOut = true
        self.held = nil
        held.resume()
    }
}

/// A model check that records the endpoint of every check and finds every model loadable. It can hold
/// the next check until the test releases it; a held check gives up by itself after `gateDeadline`.
actor PortRecordingModelCheck: ModelChecking {
    private(set) var endpoints: [OllamaEndpoint] = []
    /// Checks that named no port. The app must always name one.
    private(set) var portlessChecks = 0
    private(set) var timedOut = false
    private var holdsNextCheck = false
    private var held: CheckedContinuation<Void, Never>?

    var isHoldingCheck: Bool {
        held != nil
    }

    func holdNextCheck() {
        holdsNextCheck = true
    }

    func release() {
        held?.resume()
        held = nil
    }

    func check(model name: String, contextTokens: Int) async -> ModelHealth {
        portlessChecks += 1
        return .notInstalled
    }

    func check(model name: String, contextTokens: Int, endpoint: OllamaEndpoint) async -> ModelHealth {
        endpoints.append(endpoint)
        if holdsNextCheck {
            holdsNextCheck = false
            await withCheckedContinuation { continuation in
                held = continuation
                Task {
                    try? await Task.sleep(nanoseconds: gateDeadline)
                    self.giveUp()
                }
            }
        }
        return .loadable(ModelDetails(fileSize: 1_000_000), seconds: 0.5)
    }

    private func giveUp() {
        guard let held else {
            return
        }
        timedOut = true
        self.held = nil
        held.resume()
    }
}

@MainActor
final class OllamaPortSettingTests: WorkspaceTestCase {
    private let portKey = ProviderSettings.Keys.ollamaPort
    private let chosen = OllamaEndpoint(port: 11_500)!
    private let model = FakeEngine.model("port:1b")

    private func makeWorkspace(engine: PortRecordingEngine,
                               check: PortRecordingModelCheck = PortRecordingModelCheck()) -> Workspace {
        Workspace(engine: engine, vaultService: service, codeRunner: runner, keyStore: keyStore, modelCheck: check,
                  captureService: captureService, defaults: defaults,
                  confirmExit: { exit in
                      XCTFail("Unexpected end-of-session question: \(exit)")
                      return false
                  },
                  confirmDeleteEverything: {
                      XCTFail("Unexpected Delete everything question")
                      return false
                  })
    }

    // MARK: Words (not mocked)

    func testTheSettingsWordsNameTheRangeAndOnlyThisMac() {
        XCTAssertNil(OllamaPortText.problem("11434"))
        XCTAssertNil(OllamaPortText.problem(" 8080 "))
        for text in ["", "80", "1023", "65536", "abc", "localhost:11434", "192.168.1.5"] {
            XCTAssertEqual(OllamaPortText.problem(text), "Enter a port from 1024 to 65535.", text)
        }
        XCTAssertTrue(OllamaPortText.note.contains("connects only to Ollama on this Mac, at 127.0.0.1."))
        XCTAssertTrue(OllamaPortText.note.contains("another computer cannot be reached"))
        XCTAssertEqual(OllamaPortText.current(.standard), "Requests go to 127.0.0.1:11434 (Ollama's default).")
        XCTAssertEqual(OllamaPortText.current(chosen), "Requests go to 127.0.0.1:11500.")
    }

    // MARK: Storage (mocked)

    func testTheDefaultIs11434AndNothingIsStored() async {
        let engine = PortRecordingEngine()
        let workspace = makeWorkspace(engine: engine)
        XCTAssertEqual(workspace.config.localEndpoint, .standard)
        XCTAssertNil(defaults.object(forKey: portKey))

        await workspace.refreshModels()
        let endpoints = await engine.inventoryEndpoints
        let portless = await engine.portlessInventoryReads
        XCTAssertEqual(endpoints, [.standard])
        XCTAssertEqual(portless, 0)
        XCTAssertNil(defaults.object(forKey: portKey), "Reading the inventory stored a port")
    }

    func testAUsedPortIsRememberedAndItsInventoryRead() async {
        let engine = PortRecordingEngine()
        await engine.set(models: [model])
        let workspace = makeWorkspace(engine: engine)

        let used = await workspace.useOllamaPort(" 11500 ")
        XCTAssertTrue(used)
        XCTAssertEqual(workspace.config.localEndpoint, chosen)
        XCTAssertEqual(defaults.object(forKey: portKey) as? Int, 11_500)
        let endpoints = await engine.inventoryEndpoints
        let portless = await engine.portlessInventoryReads
        XCTAssertEqual(endpoints, [chosen], "The inventory was not read from the new port")
        XCTAssertEqual(portless, 0)
        XCTAssertEqual(workspace.models.map(\.name), ["port:1b"])
        XCTAssertEqual(workspace.modelStatus, "1 local model available")

        // The next launch uses it.
        let next = makeWorkspace(engine: PortRecordingEngine())
        XCTAssertEqual(next.config.localEndpoint, chosen)
    }

    func testAPortThatIsNotAllowedChangesNothing() async {
        let engine = PortRecordingEngine()
        let workspace = makeWorkspace(engine: engine)
        for text in ["", "80", "1023", "65536", "abc", "-11500", "127.0.0.1:11500", "example.com"] {
            let used = await workspace.useOllamaPort(text)
            XCTAssertFalse(used, text)
        }
        XCTAssertEqual(workspace.config.localEndpoint, .standard)
        XCTAssertNil(defaults.object(forKey: portKey))
        XCTAssertEqual(workspace.modelStatus, "Inventory has not been checked.")
        let endpoints = await engine.inventoryEndpoints
        XCTAssertEqual(endpoints, [], "A refused port started a refresh")

        // The port already in use is accepted without reading the inventory again.
        let same = await workspace.useOllamaPort("11434")
        XCTAssertTrue(same)
        let after = await engine.inventoryEndpoints
        XCTAssertEqual(after, [])
    }

    func testAStoredPortOutsideTheRangeIsIgnored() {
        let refused: [Any] = [80, 1_023, 65_536, -1, "11500", 11_500.5]
        for stored in refused {
            defaults.set(stored, forKey: portKey)
            XCTAssertEqual(makeWorkspace(engine: PortRecordingEngine()).config.localEndpoint, .standard, "\(stored)")
        }
        defaults.set(11_500, forKey: portKey)
        XCTAssertEqual(makeWorkspace(engine: PortRecordingEngine()).config.localEndpoint, chosen)
    }

    func testEndingTheSessionKeepsThePort() async {
        let workspace = makeWorkspace(engine: PortRecordingEngine())
        await workspace.useOllamaPort("11500")
        workspace.provider.endSession()
        XCTAssertEqual(workspace.config.localEndpoint, chosen)
        XCTAssertEqual(defaults.object(forKey: portKey) as? Int, 11_500)
    }

    // MARK: Where requests go (mocked)

    func testAQuestionCarriesTheChosenPort() async {
        let engine = PortRecordingEngine()
        let workspace = makeWorkspace(engine: engine)
        await workspace.useOllamaPort("11500")

        workspace.ask("What is a queue?", as: .technical, page: .coding)
        await finish(workspace)
        let configurations = await engine.configurations
        XCTAssertEqual(configurations.map(\.localEndpoint), [chosen])
    }

    func testCheckModelAsksTheChosenPort() async {
        let engine = PortRecordingEngine()
        let check = PortRecordingModelCheck()
        let workspace = makeWorkspace(engine: engine, check: check)
        workspace.config.localModel = "port:1b"
        await workspace.useOllamaPort("11500")

        await workspace.checkModel()
        let endpoints = await check.endpoints
        let portless = await check.portlessChecks
        XCTAssertEqual(endpoints, [chosen])
        XCTAssertEqual(portless, 0)
        XCTAssertEqual(workspace.modelHealth?.isLoadable, true)
    }

    // MARK: A changed port (mocked)

    func testChangingThePortForgetsTheOldInventoryAndCheck() async {
        let engine = PortRecordingEngine()
        await engine.set(models: [model])
        let workspace = makeWorkspace(engine: engine)
        workspace.config.localModel = "port:1b"
        await workspace.refreshModels()
        await workspace.checkModel()
        XCTAssertEqual(workspace.models.map(\.name), ["port:1b"])
        XCTAssertNotNil(workspace.modelHealth)

        workspace.config.localEndpoint = chosen
        XCTAssertEqual(workspace.models, [], "The old service's models were still listed")
        XCTAssertEqual(workspace.modelStatus, ProviderSettings.portChangedStatus)
        XCTAssertNil(workspace.modelHealth, "The old service's check result was still shown")
        XCTAssertEqual(defaults.object(forKey: portKey) as? Int, 11_500)

        // Other settings leave the inventory alone.
        await workspace.refreshModels()
        workspace.config.localContextTokens = 8_192
        XCTAssertEqual(workspace.models.map(\.name), ["port:1b"])
    }

    func testAnInventoryReadFromTheOldPortIsDiscardedAndTheNewPortRead() async throws {
        let engine = PortRecordingEngine()
        await engine.set(models: [FakeEngine.model("old:7b")], at: .standard)
        await engine.set(models: [model], at: chosen)
        await engine.holdNextInventory()
        let workspace = makeWorkspace(engine: engine)

        let refresh = Task {
            await workspace.refreshModels()
        }
        try await waitUntil {
            await engine.isHoldingInventory
        }
        workspace.config.localEndpoint = chosen
        await engine.release()
        await refresh.value

        XCTAssertEqual(workspace.models.map(\.name), ["port:1b"], "The old port's inventory was listed for the new one")
        XCTAssertEqual(workspace.modelStatus, "1 local model available")
        let endpoints = await engine.inventoryEndpoints
        XCTAssertEqual(endpoints, [.standard, chosen], "The new port's inventory was not read")
        XCTAssertFalse(workspace.loadingModels)
        let timedOut = await engine.timedOut
        XCTAssertFalse(timedOut)
    }

    func testAFailedReadFromTheOldPortIsDiscarded() async throws {
        let engine = PortRecordingEngine()
        await engine.set(models: [model])
        await engine.set(inventoryFailure: URLError(.cannotConnectToHost), at: .standard)
        await engine.holdNextInventory()
        let workspace = makeWorkspace(engine: engine)

        let refresh = Task {
            await workspace.refreshModels()
        }
        try await waitUntil {
            await engine.isHoldingInventory
        }
        workspace.config.localEndpoint = chosen
        await engine.release()
        await refresh.value

        XCTAssertEqual(workspace.modelStatus, "1 local model available",
                       "The old port's failure was reported for the new one")
        XCTAssertEqual(workspace.models.map(\.name), ["port:1b"])
        let timedOut = await engine.timedOut
        XCTAssertFalse(timedOut)
    }

    /// Review fix (2026-12-30): `useOllamaPort` while a read of the old port ran returned at once, the
    /// old read was then discarded, and the new port's inventory was never read.
    func testAPortUsedWhileAReadRunsIsReadWhenThatReadEnds() async throws {
        let engine = PortRecordingEngine()
        await engine.set(models: [FakeEngine.model("old:7b")], at: .standard)
        await engine.set(models: [model], at: chosen)
        await engine.holdNextInventory()
        let workspace = makeWorkspace(engine: engine)

        let refresh = Task {
            await workspace.refreshModels()
        }
        try await waitUntil {
            await engine.isHoldingInventory
        }
        let used = await workspace.useOllamaPort("11500")
        XCTAssertTrue(used)
        await engine.release()
        await refresh.value

        let endpoints = await engine.inventoryEndpoints
        XCTAssertEqual(endpoints, [.standard, chosen], "The new port's inventory was never read")
        XCTAssertEqual(workspace.models.map(\.name), ["port:1b"])
        XCTAssertEqual(workspace.modelStatus, "1 local model available")
        XCTAssertFalse(workspace.loadingModels)
        let timedOut = await engine.timedOut
        XCTAssertFalse(timedOut)
    }

    func testACheckRunningOnTheOldPortIsDiscarded() async throws {
        let check = PortRecordingModelCheck()
        await check.holdNextCheck()
        let workspace = makeWorkspace(engine: PortRecordingEngine(), check: check)
        workspace.config.localModel = "port:1b"

        let running = Task {
            await workspace.checkModel()
        }
        try await waitUntil {
            await check.isHoldingCheck
        }
        workspace.config.localEndpoint = chosen
        await check.release()
        await running.value

        XCTAssertNil(workspace.modelHealth, "The old port's check result was shown for the new one")
        let endpoints = await check.endpoints
        XCTAssertEqual(endpoints, [.standard])
        let timedOut = await check.timedOut
        XCTAssertFalse(timedOut)
    }
}
