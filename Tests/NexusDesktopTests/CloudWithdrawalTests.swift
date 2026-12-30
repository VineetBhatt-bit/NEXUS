// Copyright (c) 2026 Vineet Bhatt
//
// Stopping a running answer when cloud permission narrows (CRIT-1). Mocked: a held fake engine,
// a temporary vault, an in-memory API key store and a private UserDefaults suite (see
// TestDoubles.swift). Nothing reaches a model, the network or the Keychain.
import Foundation
import NexusIntelligence
import XCTest
@testable import NexusDesktop

@MainActor
final class CloudWithdrawalTests: WorkspaceTestCase {
    private let endpoint = "https://api.example.com/v1/chat/completions"
    private let cloudRoute = "api.example.com · model"
    /// The local model's label. A cloud endpoint whose host is "Ollama" reads the same (CRIT-2).
    private let localLabel = "Ollama · model"

    private func stopped(_ reason: String) -> String {
        "Stopped the answer because " + reason + ". Anything already sent to the cloud provider cannot be recalled. "
            + "The text shown may be partial."
    }

    /// A workspace answering a question on `mode`, with cloud consent and two shared sources,
    /// and the run it started, held by `engine`.
    private func answering(_ mode: InferenceMode, engine: any AnswerEngine, page: Page = .live,
                           held: HeldEngine? = nil) async throws -> (Workspace, Task<Void, Never>?) {
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        var settings = workspace.config
        settings.mode = mode
        settings.cloudEndpoint = endpoint
        settings.cloudModel = "model"
        settings.cloudConsent = true
        settings.cloudContext = [.history, .screen]
        workspace.config = settings
        workspace.ask("What is a heap?", as: .technical, page: page)
        if let held {
            try await waitUntil { await held.isHolding(0) }
        }
        return (workspace, workspace.answers.runInProgress)
    }

    private func change(_ workspace: Workspace, _ edit: (inout InferenceConfiguration) -> Void) {
        var settings = workspace.config
        edit(&settings)
        workspace.config = settings
    }

    func testEachNarrowingStopsACloudAnswerAndSaysWhy() async throws {
        let cases: [(String, (inout InferenceConfiguration) -> Void)] = [
            ("inference was switched to Local", { $0.mode = .local }),
            ("cloud processing was turned off", { $0.cloudConsent = false }),
            ("the cloud endpoint changed", { $0.cloudEndpoint = "https://other.example.com/v1/chat/completions" }),
            ("a cloud sharing switch was turned off", { $0.cloudContext = [.history] }),
        ]
        for (reason, narrow) in cases {
            let engine = makeHeldEngine(route: cloudRoute)
            let (workspace, run) = try await answering(.cloud, engine: engine, held: engine)
            change(workspace, narrow)
            XCTAssertFalse(workspace.busy, reason)
            XCTAssertEqual(workspace.message, stopped(reason))
            await engine.release(0)
            await run?.value
            XCTAssertTrue(workspace.answers.current.isEmpty, reason + ": a stopped answer is not recorded")
            XCTAssertEqual(workspace.message, stopped(reason), reason + ": nothing reports over the reason")
        }
        XCTAssertEqual(keyStore.reads, Array(repeating: endpoint, count: cases.count),
                       "The key came from the test's store, not the Keychain")
    }

    /// Regression (native-providers review, low): only the endpoint was compared, so a provider kind set
    /// by any path that keeps consent on, here by direct assignment, did not stop a running answer.
    func testAChangedProviderKindStopsACloudAnswerEvenWithConsentOn() async throws {
        let engine = makeHeldEngine(route: cloudRoute)
        let (workspace, run) = try await answering(.cloud, engine: engine, held: engine)
        XCTAssertEqual(workspace.config.cloudProvider, .openAICompatible, "Control: the starting kind")
        workspace.config.cloudProvider = .gemini
        XCTAssertTrue(workspace.config.cloudConsent, "Control: consent is still on")
        XCTAssertEqual(workspace.config.cloudEndpoint, endpoint, "Control: the endpoint is unchanged")
        XCTAssertFalse(workspace.busy, "A new provider kind did not stop the answer")
        XCTAssertEqual(workspace.message, stopped("the cloud provider changed"))
        await engine.release(0)
        await run?.value
        XCTAssertTrue(workspace.answers.current.isEmpty, "A stopped answer is not recorded")
    }

    func testAChangedModelOrWiderSharingDoesNotStopIt() async throws {
        let engine = makeHeldEngine(route: cloudRoute)
        let (workspace, run) = try await answering(.cloud, engine: engine, held: engine)
        change(workspace) { $0.cloudModel = "another-model" }
        change(workspace) { $0.cloudContext = [.history, .screen, .image] }
        change(workspace) { $0.mode = .hybrid }
        XCTAssertTrue(workspace.busy, "None of these narrows what the running answer may send")
        await engine.release(0)
        await run?.value
        XCTAssertEqual(workspace.answers.current.map(\.answer), ["partial rest"])
        XCTAssertEqual(workspace.message, "Generated response")
    }

    func testAHybridAnswerStopsOnlyWhileItCouldStillReachTheCloud() async throws {
        // Still trying the local model: a fallback to the cloud is possible, so it stops.
        let waiting = makeHeldEngine(route: localLabel, local: true, streamsBeforeHold: false)
        let (first, firstRun) = try await answering(.hybrid, engine: waiting, held: waiting)
        change(first) { $0.cloudConsent = false }
        XCTAssertFalse(first.busy)
        XCTAssertEqual(first.message, stopped("cloud processing was turned off"))
        await waiting.release(0)
        await firstRun?.value

        // Already fallen back: it is streaming from the cloud, so it stops.
        let fallen = makeHeldEngine(route: cloudRoute)
        let (second, secondRun) = try await answering(.hybrid, engine: fallen, held: fallen)
        change(second) { $0.cloudContext = [] }
        XCTAssertFalse(second.busy)
        await fallen.release(0)
        await secondRun?.value

        // Streaming from the local model: it can no longer fall back, so it finishes.
        let streaming = makeHeldEngine(route: localLabel, local: true)
        let (third, thirdRun) = try await answering(.hybrid, engine: streaming, held: streaming)
        change(third) { $0.cloudConsent = false }
        XCTAssertTrue(third.busy, "A local answer that cannot fall back is not stopped")
        await streaming.release(0)
        await thirdRun?.value
        XCTAssertEqual(third.answers.current.map(\.answer), ["partial rest"])
    }

    func testACloudRouteLabelledLikeTheLocalModelStillStops() async throws {
        // A cloud endpoint whose host is "Ollama" gets the local model's label. Its first token must
        // not mark the answer local, or withdrawing consent would no longer stop it (CRIT-2).
        let lookalike = makeHeldEngine(route: localLabel, local: false)
        let (workspace, run) = try await answering(.hybrid, engine: lookalike, held: lookalike)
        XCTAssertEqual(workspace.answers.answer, "partial", "The first token has arrived")
        change(workspace) { $0.cloudConsent = false }
        XCTAssertFalse(workspace.busy, "A cloud answer is stopped whatever its label reads")
        XCTAssertEqual(workspace.message, stopped("cloud processing was turned off"))
        await lookalike.release(0)
        await run?.value
        XCTAssertTrue(workspace.answers.current.isEmpty)
    }

    func testAnAnswerThatCannotReachTheCloudIsNeverStopped() async throws {
        // A Local answer, held before its first token so nothing else marks it local.
        let engine = makeHeldEngine(route: localLabel, local: true, streamsBeforeHold: false)
        let (workspace, run) = try await answering(.local, engine: engine, held: engine)
        change(workspace) { $0.cloudConsent = false }
        change(workspace) { $0.cloudEndpoint = "https://other.example.com/v1/chat/completions" }
        change(workspace) { $0.cloudContext = [] }
        workspace.authorized = false
        XCTAssertTrue(workspace.busy)
        await engine.release(0)
        await run?.value
        XCTAssertEqual(workspace.answers.current.map(\.answer), [" rest"])
        XCTAssertEqual(keyStore.reads, [], "A local answer reads no key")

        // A Hybrid answer started without cloud consent cannot fall back either.
        let hybrid = makeHeldEngine(route: localLabel, local: true, streamsBeforeHold: false)
        let other = makeWorkspace(engine: hybrid)
        other.authorized = true
        change(other) {
            $0.mode = .hybrid
            $0.cloudEndpoint = self.endpoint
            $0.cloudContext = [.history]
        }
        other.ask("What is a heap?", as: .technical, page: .live)
        let otherRun = other.answers.runInProgress
        try await waitUntil { await hybrid.isHolding(0) }
        change(other) { $0.mode = .local }
        change(other) { $0.cloudContext = [] }
        other.authorized = false
        XCTAssertTrue(other.busy)
        await hybrid.release(0)
        await otherRun?.value
        XCTAssertEqual(other.answers.current.count, 1)
    }

    func testWithdrawingLiveConsentStopsOnlyALiveAnswerThatCouldReachTheCloud() async throws {
        let live = makeHeldEngine(route: cloudRoute)
        let (workspace, run) = try await answering(.cloud, engine: live, held: live)
        workspace.authorized = false
        XCTAssertFalse(workspace.busy)
        XCTAssertEqual(workspace.message, stopped("live assistance is no longer authorized"))
        await live.release(0)
        await run?.value

        // Live consent covers the Live page, so a Coding-page answer goes on.
        let coding = makeHeldEngine(route: cloudRoute)
        let (other, otherRun) = try await answering(.cloud, engine: coding, page: .coding, held: coding)
        other.authorized = false
        XCTAssertTrue(other.busy)
        await coding.release(0)
        await otherRun?.value
        XCTAssertEqual(other.answers.current.count, 1)
    }

    func testACompletedAnswerIsNotStoppedWhileItIsSaved() async throws {
        let gate = StoreGate()
        service.storeGate = gate
        await gate.hold(.save, .before)
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.consentToSave = true
        workspace.authorized = true
        change(workspace) {
            $0.mode = .cloud
            $0.cloudEndpoint = self.endpoint
            $0.cloudModel = "model"
            $0.cloudConsent = true
        }
        workspace.ask("What is a heap?", as: .technical, page: .live)
        let run = workspace.answers.runInProgress
        try await waitUntil { await gate.isHolding }

        change(workspace) { $0.cloudConsent = false }
        XCTAssertTrue(workspace.busy, "The answer is complete; only its save is running")
        await gate.release()
        await run?.value
        XCTAssertEqual(workspace.answers.current.count, 1)
        XCTAssertEqual(workspace.history.count, 1, "The complete answer was saved")
        XCTAssertEqual(workspace.message, "Generated response")
    }
}
