// Copyright (c) 2026 Vineet Bhatt
//
// "Check model" (model health check) and the Dashboard's memory warning.
//
// - Not mocked: `ModelCheckTarget` and `ModelCheckText` are pure and are tested with plain values.
// - Mocked: everything that goes through `Workspace`. `FakeModelCheck` (below) stands in for
//   `OllamaModelCheck`, `FakeEngine` reports the inventory, and a temporary vault and a fake capture
//   service stand in for the real ones. No Ollama, model or network is involved;
//   `ModelHealthCheckTests` checks `OllamaModelCheck` itself against a scripted URLProtocol.
import AppKit
import Foundation
import SwiftUI
import XCTest
@testable import NexusDesktop
@testable import NexusIntelligence

/// A model check that records what it is asked and answers with a scripted finding. It can hold
/// each check until the test releases it; a held check gives up by itself after `gateDeadline`, so
/// a test that never releases one, or starts more than one, fails instead of hanging.
actor FakeModelCheck: ModelChecking {
    struct Call: Equatable {
        let model: String
        let contextTokens: Int
    }

    private(set) var calls: [Call] = []
    private(set) var gaveUp = false
    private var result: ModelHealth = .notInstalled
    private var holds = false
    private var held: [UUID: CheckedContinuation<Void, Never>] = [:]

    func set(result: ModelHealth) {
        self.result = result
    }

    func set(holds: Bool) {
        self.holds = holds
    }

    func check(model name: String, contextTokens: Int) async -> ModelHealth {
        calls.append(Call(model: name, contextTokens: contextTokens))
        if holds {
            let id = UUID()
            await withCheckedContinuation { continuation in
                held[id] = continuation
                // The task runs on this actor, so `giveUp` is called directly.
                Task {
                    try? await Task.sleep(nanoseconds: gateDeadline)
                    self.giveUp(id)
                }
            }
        }
        return result
    }

    /// Let every held check finish.
    func release() {
        for continuation in held.values {
            continuation.resume()
        }
        held.removeAll()
    }

    private func giveUp(_ id: UUID) {
        guard let continuation = held.removeValue(forKey: id) else {
            return
        }
        gaveUp = true
        continuation.resume()
    }
}

@MainActor
final class ModelHealthTests: WorkspaceTestCase {
    private let gib: UInt64 = 1 << 30
    // By name the largest comes first, as in ModelInUseTests.
    private let large = LocalModel(name: "alpha-large:70b", size: 40_000_000_000, supportsVision: true)
    private let small = LocalModel(name: "mini:1b", size: 1_000_000_000, supportsVision: false)
    private let coder = LocalModel(name: "qwen3-coder:30b", size: 18_556_700_761, supportsVision: false,
                                   contextLength: 262_144, parameterSize: "30.5B", quantization: "Q4_K_M")
    private let details = ModelDetails(fileSize: 18_556_700_761, parameterSize: "30.5B",
                                       parameterCount: 30_532_122_624, quantization: "Q4_K_M",
                                       contextLength: 262_144, family: "qwen3moe",
                                       capabilities: ["completion", "tools"])

    private func budget(gib count: UInt64) -> MemoryBudget {
        MemoryBudget(physicalMemory: count * gib)
    }

    /// A workspace with `models` installed, `check` as its model check and `memory` as its budget,
    /// so that no result depends on this Mac's memory.
    private func workspace(models: [LocalModel], check: FakeModelCheck, memory: MemoryBudget,
                           engine: FakeEngine = FakeEngine()) async -> Workspace {
        await engine.set(models: models)
        let workspace = Workspace(engine: engine, vaultService: service, codeRunner: runner, keyStore: keyStore,
                                  modelCheck: check, captureService: captureService, defaults: defaults,
                                  confirmExit: { exit in
                                      XCTFail("Unexpected end-of-session question: \(exit)")
                                      return false
                                  },
                                  confirmDeleteEverything: {
                                      XCTFail("Unexpected Delete everything question")
                                      return false
                                  })
        workspace.config.localMemory = memory
        await workspace.refreshModels()
        return workspace
    }

    // MARK: Pure logic (not mocked)

    func testTheCheckTargetsThePreferredModelElseTheRoutedLocalModel() {
        XCTAssertEqual(ModelCheckTarget.name(preferred: "pref:7b", inUse: .local(name: "pref:7b", routed: false)),
                       "pref:7b")
        XCTAssertEqual(ModelCheckTarget.name(preferred: "pref:7b", inUse: .cloud(name: "example-model")), "pref:7b",
                       "The preferred model is checked in Cloud mode too")
        let missing = ModelInUse.unavailable("Preferred model not installed")
        XCTAssertEqual(ModelCheckTarget.name(preferred: "gone:7b", inUse: missing), "gone:7b",
                       "A missing preferred model is checked, so the check can say so")
        XCTAssertEqual(ModelCheckTarget.name(preferred: "", inUse: .local(name: "mini:1b", routed: true)), "mini:1b")
        XCTAssertNil(ModelCheckTarget.name(preferred: "", inUse: .cloud(name: "example-model")))
        XCTAssertNil(ModelCheckTarget.name(preferred: "", inUse: .unavailable("Inventory has not been checked.")))
    }

    func testTheWordsForEachFinding() {
        let name = coder.name
        let loadable = ModelHealthReport(model: name, health: .loadable(details, seconds: 2.25))
        XCTAssertEqual(ModelCheckText.summary(loadable),
                       "\(name) is installed and answered a one-token request in \(ModelCheckText.seconds(2.25)).")
        XCTAssertEqual(ModelCheckText.seconds(2.25), 2.25.formatted(.number.precision(.fractionLength(1))) + " s")
        XCTAssertEqual(ModelCheckText.summary(ModelHealthReport(model: name, health: .loadable(details, seconds: nil))),
                       "\(name) is installed and answered a one-token request.")
        let failed = ModelHealthReport(model: name, health: .installed(details, problem: "Out of memory."))
        XCTAssertEqual(ModelCheckText.summary(failed), "\(name) is installed but did not answer. Out of memory.")
        XCTAssertEqual(ModelCheckText.summary(ModelHealthReport(model: "gone:7b", health: .notInstalled)),
                       "gone:7b is not an installed local chat model in Ollama. Refresh the inventory, "
                           + "or pull the model in Ollama.")
        XCTAssertEqual(ModelCheckText.summary(ModelHealthReport(model: name, health: .notResponding("Not running."))),
                       "\(name) could not be checked. Not running.")

        XCTAssertEqual(ModelCheckText.facts(details),
                       "30.5B parameters · Q4_K_M · \(262_144.formatted())-token context · "
                       + ModelCheckText.memory(details.fileSize))
        XCTAssertEqual(ModelCheckText.facts(ModelDetails(fileSize: 2_048)), ModelCheckText.memory(2_048))
        XCTAssertEqual(ModelCheckText.inventoryLabels(coder), "30.5B · Q4_K_M")
        XCTAssertNil(ModelCheckText.inventoryLabels(small))
        XCTAssertTrue(ModelCheckText.target(name).contains(name))
        XCTAssertTrue(ModelCheckText.target(nil).hasPrefix("Choose a preferred model"))

        XCTAssertEqual(loadable.details, details)
        XCTAssertTrue(loadable.isLoadable)
        XCTAssertNil(ModelHealthReport(model: name, health: .notInstalled).details)
        XCTAssertFalse(ModelHealthReport(model: name, health: .installed(details, problem: "")).isLoadable)
    }

    /// One unit throughout, the one macOS uses for memory, so that 75 % of 24 GB reads as 18 GB.
    func testTheMemoryWarningNamesTheModelAndTheLimitInOneUnit() {
        let warning = ModelCheckText.memoryWarning(model: large, memory: budget(gib: 24))
        XCTAssertEqual(warning, "\(large.name) takes about \(ModelCheckText.memory(large.size)) of memory, more than "
                       + "the \(ModelCheckText.memory(Int64(18 * gib))) this Mac leaves for a model "
                       + "(\(ModelCheckText.memory(Int64(24 * gib))) with 25 % kept free). "
                       + "It may swap or fail to load.")
        XCTAssertEqual(ModelCheckText.memory(Int64(24 * gib)),
                       ByteCountFormatter.string(fromByteCount: Int64(24 * gib), countStyle: .memory))
    }

    // MARK: Through the workspace (mocked)

    func testNothingIsCheckedUntilTheButtonIsPressed() async {
        let check = FakeModelCheck()
        let workspace = await workspace(models: [large, small, coder], check: check, memory: budget(gib: 64))
        await workspace.bootstrap()
        await workspace.refreshModels()
        _ = accessibleTexts(of: SettingsPanel(page: .models).environmentObject(workspace))
        _ = accessibleTexts(of: Dashboard().environmentObject(workspace))
        try? await Task.sleep(nanoseconds: 100_000_000)
        let calls = await check.calls
        XCTAssertEqual(calls, [], "A model was checked without the button")
        XCTAssertNil(workspace.modelHealth)
        XCTAssertFalse(workspace.checkingModel)
    }

    func testThePreferredModelIsCheckedWithTheWindowRequestsUse() async {
        let check = FakeModelCheck()
        await check.set(result: .loadable(details, seconds: 1.5))
        let workspace = await workspace(models: [large, small, coder], check: check, memory: budget(gib: 64))
        workspace.config.localModel = coder.name
        workspace.config.localContextTokens = 8_192
        XCTAssertEqual(workspace.modelToCheck, coder.name)

        await workspace.checkModel()
        let calls = await check.calls
        XCTAssertEqual(calls, [FakeModelCheck.Call(model: coder.name, contextTokens: 8_192)])
        XCTAssertEqual(workspace.modelHealth,
                       ModelHealthReport(model: coder.name, health: .loadable(details, seconds: 1.5)))
        XCTAssertFalse(workspace.checkingModel)
    }

    func testWithAutomaticRoutingTheModelTheDashboardNamesIsChecked() async {
        let check = FakeModelCheck()
        let workspace = await workspace(models: [large, small, coder], check: check, memory: budget(gib: 64))
        workspace.page = .live
        workspace.question = "Design a cache for a read-heavy service."
        XCTAssertEqual(workspace.modelInUse, .local(name: large.name, routed: true))
        await workspace.checkModel()
        workspace.question = "What is FIFO?"
        await workspace.checkModel()
        let calls = await check.calls
        XCTAssertEqual(calls.map(\.model), [large.name, small.name])
        XCTAssertEqual(workspace.modelHealth, ModelHealthReport(model: small.name, health: .notInstalled))
    }

    func testWithoutALocalModelToCheckNothingIsChecked() async {
        let check = FakeModelCheck()
        let workspace = await workspace(models: [small], check: check, memory: budget(gib: 64))
        workspace.config.mode = .cloud
        workspace.config.cloudModel = "example-model"
        workspace.config.cloudConsent = true
        XCTAssertNil(workspace.modelToCheck)
        await workspace.checkModel()

        let empty = await self.workspace(models: [], check: check, memory: budget(gib: 64))
        XCTAssertNil(empty.modelToCheck)
        await empty.checkModel()
        let calls = await check.calls
        XCTAssertEqual(calls, [])
        XCTAssertNil(workspace.modelHealth)
    }

    func testOnlyOneCheckRunsAtATime() async throws {
        let check = FakeModelCheck()
        await check.set(holds: true)
        await check.set(result: .notResponding("Not running."))
        let workspace = await workspace(models: [small], check: check, memory: budget(gib: 64))
        let first = Task {
            await workspace.checkModel()
        }
        for _ in 0..<500 where await check.calls.isEmpty {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(workspace.checkingModel)
        await workspace.checkModel()
        var calls = await check.calls
        XCTAssertEqual(calls.count, 1, "A second check started while one ran")

        await check.release()
        await first.value
        XCTAssertFalse(workspace.checkingModel)
        XCTAssertEqual(workspace.modelHealth,
                       ModelHealthReport(model: small.name, health: .notResponding("Not running.")))
        calls = await check.calls
        XCTAssertEqual(calls.count, 1)
        let gaveUp = await check.gaveUp
        XCTAssertFalse(gaveUp, "The held check had to give up by itself")
    }

    // Regression (models review, finding 2): the last result survived the end of the session and
    // "Delete everything", and a check still running when they happened wrote its result afterwards.
    func testEndingTheSessionOrResettingForgetsTheResultAndACheckStillRunning() async throws {
        let check = FakeModelCheck()
        await check.set(result: .notResponding("Not running."))
        let workspace = await workspace(models: [small], check: check, memory: budget(gib: 64))
        await workspace.checkModel()
        XCTAssertNotNil(workspace.modelHealth)
        workspace.end()
        XCTAssertNil(workspace.modelHealth, "Ending the session kept the last check")

        await workspace.checkModel()
        XCTAssertNotNil(workspace.modelHealth)
        workspace.provider.resetToDefaults()
        XCTAssertNil(workspace.modelHealth, "Resetting the settings kept the last check")

        // A check that is running when the session ends reports nothing afterwards.
        await check.set(holds: true)
        let running = Task {
            await workspace.checkModel()
        }
        for _ in 0..<500 where await check.calls.count < 3 {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(workspace.checkingModel)
        workspace.end()
        await check.release()
        await running.value
        XCTAssertNil(workspace.modelHealth, "A check that was running when the session ended wrote its result")
        XCTAssertFalse(workspace.checkingModel)
        let gaveUp = await check.gaveUp
        XCTAssertFalse(gaveUp, "The held check had to give up by itself")

        // A check started afterwards reports as before.
        await check.set(holds: false)
        await workspace.checkModel()
        XCTAssertEqual(workspace.modelHealth,
                       ModelHealthReport(model: small.name, health: .notResponding("Not running.")))
    }

    func testTheDashboardWarnsOnlyWhenTheChosenLocalModelDoesNotFit() async {
        let check = FakeModelCheck()
        // 32 GiB keeps 24 GiB for a model: the 40 GB model does not fit, the others do.
        let memory = budget(gib: 32)
        let workspace = await workspace(models: [large, small], check: check, memory: memory)
        workspace.page = .live
        workspace.question = "Design a cache for a read-heavy service."
        XCTAssertEqual(workspace.modelInUse, .local(name: small.name, routed: true),
                       "Routing took the largest model that fits")
        XCTAssertNil(workspace.memoryWarning)

        workspace.config.localModel = large.name
        XCTAssertEqual(workspace.modelInUse, .local(name: large.name, routed: false))
        XCTAssertEqual(workspace.memoryWarning, ModelCheckText.memoryWarning(model: large, memory: memory),
                       "A preferred model that does not fit is used, with a warning")

        workspace.config.mode = .cloud
        workspace.config.cloudModel = "example-model"
        workspace.config.cloudConsent = true
        XCTAssertNil(workspace.memoryWarning, "A cloud request takes no memory on this Mac")
        workspace.config.mode = .hybrid
        XCTAssertNotNil(workspace.memoryWarning, "Hybrid tries the local model first")

        workspace.config.localMemory = budget(gib: 64)
        XCTAssertNil(workspace.memoryWarning)

        // The preferred model is remembered in this test's defaults, which the next workspace reads.
        workspace.config.localModel = ""
        let onlyLarge = await self.workspace(models: [large], check: check, memory: memory)
        XCTAssertEqual(onlyLarge.modelInUse, .local(name: large.name, routed: true),
                       "No model fits; the smallest is used")
        XCTAssertEqual(onlyLarge.memoryWarning, ModelCheckText.memoryWarning(model: large, memory: memory))
    }

    /// The engine routes with the memory the app named the model with, so the two agree (M3).
    func testTheEngineGetsTheMemoryTheModelWasNamedWith() async throws {
        let engine = FakeEngine()
        let memory = budget(gib: 32)
        let workspace = await workspace(models: [large, small], check: FakeModelCheck(), memory: memory,
                                        engine: engine)
        workspace.ask("Design a cache for a read-heavy service.", as: .technical, page: .live)
        await finish(workspace)
        let configurations = await engine.configurations
        let sent = try XCTUnwrap(configurations.last)
        XCTAssertEqual(sent.localMemory, memory)
        XCTAssertEqual(try LocalRouting.model(for: InterviewRequest(question: "Design a cache"), in: [large, small],
                                              preferred: "", memory: sent.localMemory), small)
    }

    /// The views show the warning, the finding and the inventory's labels. Read from their
    /// accessibility tree, hosted offscreen in process; how they look on screen is not checked here.
    func testTheViewsShowTheWarningTheFindingAndTheLabels() async {
        let check = FakeModelCheck()
        await check.set(result: .installed(details, problem: "Ollama reported: out of memory"))
        let memory = budget(gib: 32)
        let workspace = await workspace(models: [large, coder], check: check, memory: memory)
        workspace.config.localModel = large.name
        let warning = ModelCheckText.memoryWarning(model: large, memory: memory)
        let dashboard = accessibleTexts(of: Dashboard().environmentObject(workspace))
        XCTAssertTrue(dashboard.contains(warning), "The Dashboard does not show the warning: \(dashboard)")

        workspace.config.localModel = coder.name
        let quiet = accessibleTexts(of: Dashboard().environmentObject(workspace))
        XCTAssertFalse(quiet.contains { $0.contains("It may swap") }, "A model that fits was warned about")

        await workspace.checkModel()
        let models = accessibleTexts(of: SettingsPanel(page: .models).environmentObject(workspace))
        let report = ModelHealthReport(model: coder.name,
                                       health: .installed(details, problem: "Ollama reported: out of memory"))
        XCTAssertTrue(models.contains { $0.contains(ModelCheckText.summary(report)) },
                      "The Models page does not show the finding: \(models)")
        XCTAssertTrue(models.contains { $0.contains(ModelCheckText.facts(details)) })
        XCTAssertTrue(models.contains { $0.contains("Check model") })
        XCTAssertTrue(models.contains { $0.contains(coder.name) && $0.contains("30.5B · Q4_K_M") },
                      "The inventory row does not show the labels")
        XCTAssertTrue(models.contains { $0.contains(large.name) && $0.contains("Exceeds memory") },
                      "The inventory row does not mark the model that does not fit")
        XCTAssertFalse(models.contains { $0.contains(coder.name) && $0.contains("Exceeds memory") })
    }

    // MARK: Helpers

    /// Every label and text value in `view`'s accessibility tree, hosted offscreen, as
    /// ModelInUseTests reads it (see there for why `AXEnhancedUserInterface` is set).
    private func accessibleTexts<Content: View>(of view: Content) -> [String] {
        _ = NSApplication.shared
        let setter = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        let attribute = "AXEnhancedUserInterface"
        _ = NSApp.perform(setter, with: true as NSNumber, with: attribute)
        addTeardownBlock {
            MainActor.assumeIsolated {
                _ = NSApp.perform(setter, with: false as NSNumber, with: attribute)
            }
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 1_600),
                              styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: view.frame(width: 860))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        addTeardownBlock {
            MainActor.assumeIsolated {
                window.close()
            }
        }
        var texts: [String] = []
        let valueSelector = NSSelectorFromString("accessibilityValue")
        func visit(_ node: AnyObject) {
            if let label = node.accessibilityLabel?() ?? nil, !label.isEmpty {
                texts.append(label)
            }
            if node.responds(to: valueSelector),
               let value = node.perform(valueSelector)?.takeUnretainedValue() as? String, !value.isEmpty {
                texts.append(value)
            }
            for child in (node.accessibilityChildren?() ?? nil) ?? [] {
                visit(child as AnyObject)
            }
        }
        for child in host.accessibilityChildren() ?? [] {
            visit(child as AnyObject)
        }
        return texts
    }
}
