// Copyright (c) 2026 Vineet Bhatt
//
// "Check connections" (connection health).
// - `ConnectionEvaluationTests` are real tests of pure logic.
// - `ConnectionHealthSourceTests` is a real source check: it reads the check's own files.
// - `ConnectionRefusedTests` is real: the app's own inventory code (`InferenceEngine`) reads a
//   free loopback port, so the refusal is the system's own.
// - `ConnectionHealthMockedTests` are mocked: fake probes stand in for Ollama, the Keychain and the
//   verifier. They test what the model calls and when, not a real service.
// - `ConnectionHealthWorkspaceTests` are mocked (`WorkspaceTestCase`: fake engine and key store).
// - `ConnectionHealthLiveTests` is opt-in (NEXUS_LIVE_CONNECTIONS=1): real Ollama inventory and
//   the real verifier check on this Mac. Its key store is a closure, so the Keychain is not read.
import AppKit
import Foundation
import SwiftUI
import XCTest
@testable import NexusDesktop
// For `LocalModel`'s internal initialiser.
@testable import NexusIntelligence
import NexusVerification

private func model(_ name: String) -> LocalModel {
    LocalModel(name: name, size: 1_000_000, supportsVision: false)
}

private let ready = VerifierAvailability.Status(state: .ready, reason: "Fixture verifier ready.")

private func configuration(port: Int = 11_434, preferred: String = "", endpoint: String = "",
                           cloudModel: String = "") -> InferenceConfiguration {
    var config = InferenceConfiguration()
    config.localEndpoint = OllamaEndpoint(port: port)!
    config.localModel = preferred
    config.cloudEndpoint = endpoint
    config.cloudModel = cloudModel
    return config
}

final class ConnectionEvaluationTests: XCTestCase {
    private let standard = OllamaEndpoint.standard

    func testOllamaIsOKWhenItListsModelsEvenNone() {
        let some = ConnectionEvaluation.ollama(.success([model("a"), model("b")]), endpoint: standard)
        XCTAssertEqual(some.state, .ok)
        XCTAssertEqual(some.reason, "Ollama answered on 127.0.0.1:11434 and lists 2 compatible local models.")
        let none = ConnectionEvaluation.ollama(.success([]), endpoint: OllamaEndpoint(port: 11_500)!)
        XCTAssertEqual(none.state, .ok)
        XCTAssertTrue(none.reason.contains("127.0.0.1:11500"))
        XCTAssertTrue(none.reason.contains("no compatible local chat model"))
    }

    func testOllamaFailuresAreUnreachableWithTheirReason() {
        let refused = ConnectionEvaluation.ollama(.failure(URLError(.cannotConnectToHost)), endpoint: standard)
        XCTAssertEqual(refused.state, .unreachable)
        XCTAssertTrue(refused.reason.hasPrefix("Nothing answered on 127.0.0.1:11434."), refused.reason)
        let slow = ConnectionEvaluation.unreachable(URLError(.timedOut), endpoint: standard)
        XCTAssertTrue(slow.contains("in time"))
        let http = ConnectionEvaluation.unreachable(InferenceFailure.rejected(404), endpoint: standard)
        XCTAssertTrue(http.contains("HTTP 404"))
        let decoding = DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "fixture"))
        XCTAssertTrue(ConnectionEvaluation.unreachable(decoding, endpoint: standard)
            .contains("not with Ollama's model list"))
        XCTAssertTrue(ConnectionEvaluation.unreachable(InferenceFailure.oversized, endpoint: standard)
            .contains("larger"))
    }

    func testThePreferredModelMustBeListedByItsExactName() {
        let listed = Result<[LocalModel], Error>.success([model("qwen3-coder:30b"), model("llama3:8b")])
        XCTAssertEqual(ConnectionEvaluation.preferredModel(listed, preferred: "qwen3-coder:30b"),
                       ConnectionLine(item: .preferredModel, state: .ok, reason: "qwen3-coder:30b is installed."))
        let absent = ConnectionEvaluation.preferredModel(listed, preferred: "qwen3-coder")
        XCTAssertEqual(absent.state, .missing)
        XCTAssertTrue(absent.reason.hasPrefix("qwen3-coder is not listed"))
    }

    func testAutomaticRoutingNeedsOneModel() {
        let routed = ConnectionEvaluation.preferredModel(.success([model("a")]), preferred: "")
        XCTAssertEqual(routed.state, .ok)
        XCTAssertEqual(routed.reason, "No preferred model is set: automatic routing uses the one listed model.")
        let two = ConnectionEvaluation.preferredModel(.success([model("a"), model("b")]), preferred: "")
        XCTAssertEqual(two.reason, "No preferred model is set: automatic routing chooses among the 2 listed models.")
        let empty = ConnectionEvaluation.preferredModel(.success([]), preferred: "")
        XCTAssertEqual(empty.state, .missing)
    }

    func testThePreferredModelIsNotCheckedWithoutOllama() {
        let line = ConnectionEvaluation.preferredModel(.failure(URLError(.cannotConnectToHost)), preferred: "a")
        XCTAssertEqual(line.state, .unreachable)
        XCTAssertTrue(line.reason.contains("Not checked"))
    }

    func testTheEndpointRulesMatchTheEnginesRefusals() {
        XCTAssertNil(ConnectionEvaluation.endpointProblem("https://api.example.com/v1/chat/completions"))
        XCTAssertNil(ConnectionEvaluation.endpointProblem("HTTPS://api.example.com/v1/chat"))
        let refused = ["http://api.example.com/v1/chat", "https:///v1/chat", "https://u:p@api.example.com/v1/chat",
                       "https://api.example.com/v1/chat?x=1", "https://api.example.com/v1/chat#x",
                       "https://api.example.com", "https://api.example.com/", "not a url",
                       " https://api.example.com/v1/chat"]
        for endpoint in refused {
            XCTAssertNotNil(ConnectionEvaluation.endpointProblem(endpoint), endpoint)
        }
    }

    func testTheModelIDMustBeNonBlankAndShort() {
        XCTAssertTrue(ConnectionEvaluation.modelUsable("gpt-test"))
        XCTAssertFalse(ConnectionEvaluation.modelUsable("   "))
        XCTAssertFalse(ConnectionEvaluation.modelUsable(String(repeating: "m", count: 257)))
        XCTAssertTrue(ConnectionEvaluation.modelUsable(String(repeating: "m", count: 256)))
    }

    func testTheCloudProviderLine() {
        let endpoint = "https://api.example.com/v1/chat/completions"
        let none = ConnectionEvaluation.cloudProvider(endpoint: "  ", model: "", key: .notChecked)
        XCTAssertEqual(none.state, .missing)
        XCTAssertTrue(none.reason.contains("optional"))
        let insecure = ConnectionEvaluation.cloudProvider(endpoint: "http://x.example/v1", model: "m", key: .present)
        XCTAssertEqual(insecure.state, .missing)
        XCTAssertTrue(insecure.reason.contains("HTTPS"))
        let noModel = ConnectionEvaluation.cloudProvider(endpoint: endpoint, model: " ", key: .present)
        XCTAssertEqual(noModel.state, .missing)
        let noKey = ConnectionEvaluation.cloudProvider(endpoint: endpoint, model: "m", key: .absent)
        XCTAssertEqual(noKey.state, .missing)
        XCTAssertTrue(noKey.reason.contains("API key"))
        let locked = ConnectionEvaluation.cloudProvider(endpoint: endpoint, model: "m", key: .unreadable)
        XCTAssertEqual(locked.state, .unreachable)
        let ok = ConnectionEvaluation.cloudProvider(endpoint: endpoint, model: "m", key: .present)
        XCTAssertEqual(ok.state, .ok)
        XCTAssertTrue(ok.reason.hasPrefix("api.example.com with model m"), ok.reason)
        XCTAssertTrue(ok.reason.contains("Not contacted"))
        XCTAssertFalse(ok.reason.contains("/v1/chat"), "The line shows only the host")
    }

    func testTheVerifierLineKeepsTheCheckStateAndReason() {
        let states: [(VerifierAvailability.State, ConnectionLine.State)] = [
            (.ready, .ok), (.missing, .missing), (.unreachable, .unreachable)
        ]
        for (verifier, line) in states {
            let status = VerifierAvailability.Status(state: verifier, reason: "Fixture \(verifier).")
            XCTAssertEqual(ConnectionEvaluation.verifier(status),
                           ConnectionLine(item: .verifier, state: line, reason: "Fixture \(verifier)."))
        }
    }

    func testTheLinesComeInTheCardsOrder() {
        let lines = ConnectionEvaluation.lines(inputs: ConnectionCheckInputs(configuration()),
                                               inventory: .success([model("a")]), key: .notChecked,
                                               verifier: ready)
        XCTAssertEqual(lines.map(\.item), ConnectionLine.Item.allCases)
    }
}

/// Real: the inventory code reads a free loopback port that nothing listens on, so the system
/// refuses the connection.
/// A source check, not a behaviour test (onboarding review, low): only the mocked
/// `FakeEngine.requests` count stood behind "the check never contacts a cloud provider". The check's
/// own files must not name an API that sends a request, comments included: the engine's `answer(`, a
/// URL session or request, a cloud provider type, or a raw connection. Its loopback inventory read
/// goes through `AnswerEngine.localModels(at:)`, which these files may name.
final class ConnectionHealthSourceTests: XCTestCase {
    private var repository: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    func testTheCheckSourcesNameNoAPIThatContactsACloudProvider() throws {
        let forbidden = ["answer(", "streamanswer", "urlsession", "urlrequest", "datatask", ".data(for",
                         ".bytes(for", ".upload(", ".download(", "nwconnection", "cfstream", "inferenceengine(",
                         "cloudproviders", "chatprovider", "anthropicprovider", "geminiprovider",
                         "openaicompatibleprovider", "cloudapikey"]
        let files = ["Sources/NexusDesktop/ConnectionHealth.swift",
                     "Sources/NexusDesktop/ConnectionHealthCard.swift",
                     "Sources/NexusVerification/VerifierAvailability.swift"]
        for file in files {
            let text = try String(contentsOf: repository.appendingPathComponent(file), encoding: .utf8).lowercased()
            XCTAssertTrue(text.contains("copyright (c) 2026 vineet bhatt"), "\(file) was not read")
            for name in forbidden {
                XCTAssertFalse(text.contains(name), "\(file) names \(name)")
            }
        }
        // Control: the scan sees an API the probes do use.
        let health = try String(contentsOf: repository.appendingPathComponent(files[0]), encoding: .utf8)
        XCTAssertTrue(health.contains("engine.localModels(at: endpoint)"))
    }
}

final class ConnectionRefusedTests: XCTestCase {
    /// A loopback port the system just gave this test and that is free again. A socket that is bound
    /// but not listening does not refuse on macOS (the connection waits until its timeout), so the
    /// socket is closed before the read. Another process taking the port in that moment is unlikely.
    private func freePort() throws -> Int {
        let descriptor = socket(AF_INET, SOCK_STREAM, 0)
        guard descriptor >= 0 else {
            throw POSIXError(.EIO)
        }
        defer {
            close(descriptor)
        }
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = 0
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let bound = withUnsafeMutablePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { raw in
                Darwin.bind(descriptor, raw, length) == 0 && getsockname(descriptor, raw, &length) == 0
            }
        }
        guard bound else {
            throw POSIXError(.EADDRINUSE)
        }
        return Int(UInt16(bigEndian: address.sin_port))
    }

    @MainActor
    func testAClosedPortIsReportedUnreachableThroughTheRealInventoryCode() async throws {
        let port = try freePort()
        // The system's ephemeral ports are above 1024, so the app accepts the port.
        _ = try XCTUnwrap(OllamaEndpoint(port: port))
        let engine = InferenceEngine()
        let probes = ConnectionProbes(inventory: { try await engine.localModels(at: $0) },
                                      hasAPIKey: { _ in false },
                                      verifier: { ready })
        let health = ConnectionHealth(probes: probes)
        let config = configuration(port: port, preferred: "fixture-model")
        await health.check(config)
        let lines = try XCTUnwrap(health.report(for: config)).lines
        XCTAssertEqual(lines[0].state, .unreachable)
        XCTAssertEqual(lines[0].reason, "Nothing answered on 127.0.0.1:\(port). Start Ollama, or set the port "
                       + "it listens on under Ollama connection in Models.")
        XCTAssertEqual(lines[1].state, .unreachable)
    }
}

/// Fake probes (mocked): they record each call, and the inventory can be held until released.
private actor ProbeLog {
    private(set) var inventoryEndpoints: [OllamaEndpoint] = []
    private(set) var verifierCalls = 0
    private var held: CheckedContinuation<Void, Never>?
    private var holdsNext = false
    private(set) var timedOut = false

    func holdNextInventory() {
        holdsNext = true
    }

    func inventory(_ endpoint: OllamaEndpoint) async {
        inventoryEndpoints.append(endpoint)
        guard holdsNext else {
            return
        }
        holdsNext = false
        await withCheckedContinuation { continuation in
            held = continuation
            Task {
                try? await Task.sleep(nanoseconds: gateDeadline)
                self.giveUp()
            }
        }
    }

    var isHolding: Bool {
        held != nil
    }

    func release() {
        held?.resume()
        held = nil
    }

    private func giveUp() {
        guard held != nil else {
            return
        }
        timedOut = true
        release()
    }

    func verifier() {
        verifierCalls += 1
    }
}

/// Records the endpoints whose key was asked for. Synchronous, as the Keychain call is.
private final class KeyReads: @unchecked Sendable {
    // `lock` guards `endpoints`.
    private let lock = NSLock()
    private var endpoints: [String] = []

    var all: [String] {
        lock.withLock { endpoints }
    }

    func record(_ endpoint: String) {
        lock.withLock { endpoints.append(endpoint) }
    }
}

@MainActor
final class ConnectionHealthMockedTests: XCTestCase {
    private func probes(_ log: ProbeLog, reads: KeyReads, models: [LocalModel] = [model("a")],
                        key: Bool = true) -> ConnectionProbes {
        ConnectionProbes(inventory: { endpoint in
            await log.inventory(endpoint)
            return models
        }, hasAPIKey: { endpoint in
            reads.record(endpoint)
            return key
        }, verifier: {
            await log.verifier()
            return ready
        })
    }

    func testNothingIsCheckedUntilAsked() async {
        let log = ProbeLog()
        let reads = KeyReads()
        let health = ConnectionHealth(probes: probes(log, reads: reads))
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertNil(health.report)
        XCTAssertFalse(health.checking)
        let endpoints = await log.inventoryEndpoints
        let verifierCalls = await log.verifierCalls
        XCTAssertEqual(endpoints, [])
        XCTAssertEqual(verifierCalls, 0)
        XCTAssertEqual(reads.all, [])
    }

    func testACheckAsksEachProbeOnceWithTheCurrentSettings() async throws {
        let log = ProbeLog()
        let reads = KeyReads()
        let health = ConnectionHealth(probes: probes(log, reads: reads))
        let endpoint = "https://api.example.com/v1/chat/completions"
        let config = configuration(port: 11_500, preferred: "a", endpoint: endpoint, cloudModel: "m")
        await health.check(config)
        let endpoints = await log.inventoryEndpoints
        let verifierCalls = await log.verifierCalls
        XCTAssertEqual(endpoints, [OllamaEndpoint(port: 11_500)!])
        XCTAssertEqual(verifierCalls, 1)
        XCTAssertEqual(reads.all, [endpoint])
        let report = try XCTUnwrap(health.report(for: config))
        XCTAssertEqual(report.lines.map(\.state), [.ok, .ok, .ok, .ok])
        XCTAssertFalse(health.checking)
    }

    /// The Keychain is read only for an endpoint and model a request could use.
    func testTheKeyIsNotReadForAnUnusableProvider() async throws {
        let log = ProbeLog()
        let reads = KeyReads()
        let health = ConnectionHealth(probes: probes(log, reads: reads))
        for (endpoint, cloudModel) in [("", "m"), ("http://api.example.com/v1/chat", "m"),
                                       ("https://api.example.com/v1/chat", "")] {
            let config = configuration(endpoint: endpoint, cloudModel: cloudModel)
            await health.check(config)
            XCTAssertEqual(try XCTUnwrap(health.report(for: config)).lines[2].state, .missing)
        }
        XCTAssertEqual(reads.all, [])
    }

    func testAnUnreadableKeychainIsUnreachable() async throws {
        let health = ConnectionHealth(probes: ConnectionProbes(inventory: { _ in [] }, hasAPIKey: { _ in
            throw URLError(.userAuthenticationRequired)
        }, verifier: { ready }))
        let config = configuration(endpoint: "https://api.example.com/v1/chat", cloudModel: "m")
        await health.check(config)
        XCTAssertEqual(try XCTUnwrap(health.report(for: config)).lines[2].state, .unreachable)
    }

    /// A report belongs to the settings it was made with: a new port, preferred model or provider
    /// hides it until the next check.
    func testAReportIsShownOnlyForTheSettingsItChecked() async {
        let log = ProbeLog()
        let health = ConnectionHealth(probes: probes(log, reads: KeyReads()))
        let checked = configuration(port: 11_434, preferred: "a")
        await health.check(checked)
        XCTAssertNotNil(health.report(for: checked))
        var consent = checked
        consent.cloudConsent = true
        consent.mode = .hybrid
        XCTAssertNotNil(health.report(for: consent), "Consent and route are not checked, so they do not hide it")
        XCTAssertNil(health.report(for: configuration(port: 11_435, preferred: "a")))
        XCTAssertNil(health.report(for: configuration(port: 11_434, preferred: "b")))
        XCTAssertNil(health.report(for: configuration(preferred: "a", endpoint: "https://x.example/v1")))
        XCTAssertNil(health.report(for: configuration(preferred: "a", cloudModel: "m")))
        XCTAssertNotNil(health.report)
    }

    func testASecondPressWhileCheckingDoesNothing() async throws {
        let log = ProbeLog()
        let reads = KeyReads()
        let health = ConnectionHealth(probes: probes(log, reads: reads))
        await log.holdNextInventory()
        let first = Task {
            await health.check(configuration())
        }
        for _ in 0..<200 {
            if await log.isHolding {
                break
            }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(health.checking)
        await health.check(configuration(port: 11_500))
        let endpoints = await log.inventoryEndpoints
        XCTAssertEqual(endpoints, [.standard], "A second check ran while the first was running")
        await log.release()
        await first.value
        XCTAssertFalse(health.checking)
        XCTAssertNotNil(health.report(for: configuration()))
        let timedOut = await log.timedOut
        XCTAssertFalse(timedOut)
    }

    /// Regression (onboarding review, low): a key saved or removed after a check left the old cloud line
    /// shown as current. `forget` drops the report, and the result of a check that was running.
    func testForgettingDropsTheReportAndARunningChecksResult() async throws {
        let log = ProbeLog()
        let health = ConnectionHealth(probes: probes(log, reads: KeyReads()))
        let config = configuration()
        await health.check(config)
        XCTAssertNotNil(health.report(for: config), "Control: a report is shown")
        health.forget()
        XCTAssertNil(health.report)

        await log.holdNextInventory()
        let running = Task {
            await health.check(config)
        }
        for _ in 0..<200 {
            if await log.isHolding {
                break
            }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(health.checking)
        health.forget()
        await log.release()
        await running.value
        XCTAssertFalse(health.checking)
        XCTAssertNil(health.report, "A check that started before the key changed was shown")
        let timedOut = await log.timedOut
        XCTAssertFalse(timedOut)
        await health.check(config)
        XCTAssertNotNil(health.report(for: config), "Control: the next check is shown")
    }
}

/// Mocked (`WorkspaceTestCase`: fake engine and key store): showing the card checks nothing, and
/// the production probes use only the engine's inventory and the key store.
@MainActor
final class ConnectionHealthWorkspaceTests: WorkspaceTestCase {
    func testShowingTheCardChecksNothing() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        var config = workspace.config
        config.cloudEndpoint = "https://api.example.com/v1/chat/completions"
        config.cloudModel = "m"
        workspace.config = config
        let host = NSHostingView(rootView: ConnectionHealthCard().environmentObject(workspace))
        host.frame = NSRect(x: 0, y: 0, width: 700, height: 400)
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(nanoseconds: 100_000_000)
        let calls = await engine.inventoryCalls
        XCTAssertEqual(calls, 0, "The card read the inventory by itself")
        XCTAssertEqual(keyStore.reads, [], "The card read the Keychain by itself")
        XCTAssertNil(workspace.connections.report)
    }

    /// The production probes read the inventory through the engine and the key through the key
    /// store, and never ask the engine for an answer, local or cloud. The verifier probe is a fixture,
    /// so the real VM is not reached.
    func testTheEngineProbesReadTheInventoryAndKeyAndSendNoQuestion() async throws {
        let engine = FakeEngine()
        await engine.set(models: [FakeEngine.model("a")])
        let workspace = makeWorkspace(engine: engine)
        let endpoint = "https://api.example.com/v1/chat/completions"
        var config = workspace.config
        config.cloudEndpoint = endpoint
        config.cloudModel = "m"
        config.mode = .cloud
        config.cloudConsent = true
        workspace.config = config
        try keyStore.saveAPIKey("fixture-" + "key", endpoint: endpoint)
        let health = ConnectionHealth(probes: ConnectionProbes(engine: engine, keys: keyStore, verifier: { ready }))
        await health.check(workspace.config)
        let lines = try XCTUnwrap(health.report(for: workspace.config)).lines
        XCTAssertEqual(lines.map(\.state), [.ok, .ok, .ok, .ok])
        let calls = await engine.inventoryCalls
        let requests = await engine.requests
        XCTAssertEqual(calls, 1)
        XCTAssertEqual(requests.count, 0, "The check sent a question")
        XCTAssertEqual(keyStore.reads, [endpoint])
        XCTAssertFalse(lines.contains { $0.reason.contains("fixture-") }, "A line shows the key")
    }

    /// Regression (onboarding review, low): the report's inputs hold the endpoint and model but not
    /// whether a key is saved, so saving or removing the key left "No API key is saved", or "OK", shown as
    /// current. The workspace's own `connections` is used: its verifier is the fixture
    /// (`makeWorkspace`'s `verifierCheck`), so the real VM is not reached.
    func testSavingOrRemovingTheKeyForgetsTheConnectionReport() async throws {
        let workspace = makeWorkspace(engine: FakeEngine())
        let endpoint = "https://api.example.com/v1/chat/completions"
        var config = workspace.config
        config.cloudEndpoint = endpoint
        config.cloudModel = "m"
        workspace.config = config
        func cloudLine() -> ConnectionLine? {
            workspace.connections.report(for: workspace.config)?.lines.first { $0.item == .cloudProvider }
        }
        await workspace.connections.check(workspace.config)
        XCTAssertEqual(cloudLine()?.reason, "No API key is saved in the Keychain for this endpoint.")
        XCTAssertEqual(workspace.connections.report?.lines.last?.reason, "Fixture verifier ready.",
                       "Control: the workspace's verifier is the fixture")

        await workspace.saveProvider(key: "fixture-" + "key", changeKey: true)
        XCTAssertEqual(workspace.message, "Saved provider settings.")
        XCTAssertNil(cloudLine(), "The report still says no key is saved")
        await workspace.connections.check(workspace.config)
        XCTAssertEqual(cloudLine()?.state, .ok)

        await workspace.saveProvider(key: "", changeKey: true)
        XCTAssertNil(cloudLine(), "The report still says a key is saved")
        await workspace.connections.check(workspace.config)
        XCTAssertEqual(cloudLine()?.state, .missing)

        // Control: saving the provider without touching the key keeps the report.
        await workspace.saveProvider(key: "", changeKey: false)
        XCTAssertEqual(cloudLine()?.state, .missing)
    }

    /// Regression (desktopfixes review F1, as STO-7): Save provider stores the key under the trimmed endpoint, and a
    /// cloud answer reads it with that endpoint, but the check read it with the endpoint as typed. With spaces or a
    /// line break around the endpoint it said "No API key is saved" while the answer found the key. Mocked: fake
    /// engine and key store, so neither a provider nor the Keychain is reached.
    func testTheCheckFindsTheKeyTheAnswerFindsForAnEndpointTypedWithSpaces() async throws {
        let endpoint = "https://api.example.com/v1/chat/completions"
        for typed in [endpoint + " ", "  " + endpoint + " \n"] {
            let engine = FakeEngine()
            keyStore = FakeKeyStore()
            let workspace = makeWorkspace(engine: engine)
            var config = workspace.config
            config.cloudEndpoint = typed
            config.cloudModel = "m"
            workspace.config = config
            await workspace.saveProvider(key: "fixture-" + "key", changeKey: true)
            XCTAssertEqual(keyStore.stored, [endpoint: "fixture-" + "key"],
                           "Control: Save provider stores the key under the trimmed endpoint")
            XCTAssertEqual(workspace.config.cloudEndpoint, typed, "Control: the field still holds what was typed")

            await workspace.connections.check(workspace.config)
            let line = try XCTUnwrap(workspace.connections.report(for: workspace.config)?.lines
                .first { $0.item == .cloudProvider })
            XCTAssertEqual(line.state, .ok, "\(typed.debugDescription): \(line.reason)")
            XCTAssertEqual(keyStore.reads, [endpoint], "The check read the key with the endpoint as saved")

            // A cloud answer reads the key with the same endpoint.
            config = workspace.config
            config.mode = .cloud
            config.cloudConsent = true
            workspace.config = config
            workspace.ask("What is a heap?", as: .technical, page: .coding)
            await finish(workspace)
            XCTAssertEqual(keyStore.reads, [endpoint, endpoint], "The check and the answer read different endpoints")
            let sent = await engine.configurations
            XCTAssertEqual(sent.map(\.cloudAPIKey), ["fixture-" + "key"], "Control: the answer found the key")
        }
    }

    /// "Delete everything" deletes every stored key, so it forgets the report too.
    func testDeleteEverythingForgetsTheConnectionReport() async throws {
        let workspace = makeWorkspace(engine: FakeEngine(), confirmDeleteEverything: { true })
        await workspace.connections.check(workspace.config)
        XCTAssertNotNil(workspace.connections.report(for: workspace.config), "Control: a report is shown")
        await workspace.requestDeleteEverything()?.value
        XCTAssertNil(workspace.connections.report)
    }
}

/// Opt-in (NEXUS_LIVE_CONNECTIONS=1): the real inventory read on 127.0.0.1:11434 (`GET /api/tags`,
/// which loads no model) and the real, read-only verifier check. It prints the lines and asserts
/// only that every line has a reason, since what is running on this Mac varies.
final class ConnectionHealthLiveTests: XCTestCase {
    @MainActor
    func testARealCheckOnThisMac() async throws {
        guard ProcessInfo.processInfo.environment["NEXUS_LIVE_CONNECTIONS"] == "1" else {
            throw XCTSkip("Opt in with NEXUS_LIVE_CONNECTIONS=1.")
        }
        let engine = InferenceEngine()
        let probes = ConnectionProbes(inventory: { try await engine.localModels(at: $0) },
                                      hasAPIKey: { _ in false },
                                      verifier: { await VerifierAvailability.check() })
        let health = ConnectionHealth(probes: probes)
        let config = InferenceConfiguration()
        await health.check(config)
        let lines = try XCTUnwrap(health.report(for: config)).lines
        for line in lines {
            print("[connection health] \(line.item.rawValue): \(line.state.rawValue). \(line.reason)")
            XCTAssertFalse(line.reason.isEmpty)
        }
    }
}
