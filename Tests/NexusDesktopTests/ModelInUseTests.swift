// Copyright (c) 2026 Vineet Bhatt
//
// The model the sidebar and the Dashboard name (M3): the one the next request from the page would
// use, from the preferred setting and the engine's own routing, not the inventory's first model.
// Mocked: `FakeEngine` reports the inventory, and a temporary vault and a fake capture service
// stand in for the real ones. No Ollama, model or network is involved; `LocalRoutingTests` checks
// that the engine sends a request to the model `LocalRouting` names.
import AppKit
import Combine
import Foundation
import SwiftUI
import XCTest
@testable import NexusCapture
@testable import NexusDesktop
@testable import NexusIntelligence

@MainActor
final class ModelInUseTests: WorkspaceTestCase {
    // By name the largest comes first, so the inventory's first model is wrong for a quick question.
    private let large = LocalModel(name: "alpha-large:70b", size: 40_000_000_000, supportsVision: true)
    private let small = LocalModel(name: "mini:1b", size: 1_000_000_000, supportsVision: false)
    private let coder = LocalModel(name: "qwen3-coder:30b", size: 18_000_000_000, supportsVision: false)

    private func workspace(models: [LocalModel]) async -> Workspace {
        let engine = FakeEngine()
        await engine.set(models: models)
        let workspace = makeWorkspace(engine: engine)
        // Room for every model, so routing by difficulty is checked the same on any Mac. Memory-aware
        // selection is checked in ModelSelectionTests and ModelHealthTests.
        workspace.config.localMemory = MemoryBudget(physicalMemory: 1 << 40)
        await workspace.refreshModels()
        return workspace
    }

    private func routed(_ model: LocalModel) -> ModelInUse {
        .local(name: model.name, routed: true)
    }

    /// The regression test: the Dashboard and the sidebar named `models.first`.
    func testEachPageNamesTheModelRoutingPicksForItsNextRequest() async {
        let workspace = await workspace(models: [large, small, coder])
        XCTAssertEqual(workspace.models.first, large, "The setup no longer puts the largest model first")
        XCTAssertEqual(workspace.page, .dashboard)
        XCTAssertEqual(workspace.modelInUse, routed(small), "The Dashboard names a model a question would not use")

        workspace.page = .live
        workspace.question = "What is FIFO?"
        XCTAssertEqual(workspace.modelInUse, routed(small))
        workspace.question = "Design a cache for a read-heavy service."
        XCTAssertEqual(workspace.modelInUse, routed(large), "A deep question goes to the largest model")
        workspace.question = ""
        workspace.mode = .systemDesign
        XCTAssertEqual(workspace.modelInUse, routed(large), "A deep interview mode goes to the largest model")

        workspace.page = .coding
        XCTAssertEqual(workspace.modelInUse, routed(coder), "The Coding page always takes the coding route")

        // The Mock studio's whole review request is routed, the practice question included.
        workspace.page = .mock
        workspace.mockTopic = .technical
        workspace.candidate = "I would read the query plan."
        XCTAssertEqual(workspace.modelInUse, routed(small))
        workspace.mockTopic = .systemDesign
        XCTAssertTrue(workspace.mockQuestion.lowercased().hasPrefix("design a"))
        XCTAssertEqual(workspace.modelInUse, routed(large))
    }

    func testThePreferredModelIsNamedOnEveryPageAndRefusedWhenMissing() async {
        let workspace = await workspace(models: [large, small, coder])
        workspace.config.localModel = coder.name
        for page in [Page.dashboard, .live, .coding, .mock, .models] {
            workspace.page = page
            XCTAssertEqual(workspace.modelInUse, .local(name: coder.name, routed: false), "\(page)")
        }
        // The engine refuses a preferred model that is not installed; it never picks another.
        workspace.config.localModel = "removed:7b"
        XCTAssertEqual(workspace.modelInUse, .unavailable("Preferred model not installed"))
    }

    func testAnAttachedImageNeedsAModelThatReadsImages() async {
        let textOnly = await workspace(models: [small, coder])
        textOnly.capture.frozenJPEG = Data([0xFF, 0xD8, 0xFF])
        textOnly.useImage = true
        XCTAssertEqual(textOnly.modelInUse, .unavailable("No installed model reads images"))

        let workspace = await workspace(models: [large, small, coder])
        workspace.page = .live
        workspace.question = "What is FIFO?"
        workspace.capture.frozenJPEG = Data([0xFF, 0xD8, 0xFF])
        XCTAssertEqual(workspace.modelInUse, routed(small), "An image that is not attached was routed")
        workspace.useImage = true
        XCTAssertEqual(workspace.modelInUse, routed(large), "An attached image needs a vision model")
        // Remembered at once in this test's defaults, so set last.
        workspace.config.localModel = small.name
        XCTAssertEqual(workspace.modelInUse, .unavailable("Preferred model does not read images"))
    }

    /// Stopping screen capture drops the image without a change in the workspace, so the views
    /// are told, and the name no longer needs a vision model.
    func testDroppingTheImageRefreshesTheName() async {
        let workspace = await workspace(models: [large, small, coder])
        workspace.capture.frozenJPEG = Data([0xFF, 0xD8, 0xFF])
        workspace.useImage = true
        XCTAssertEqual(workspace.modelInUse, routed(large))
        var changes = 0
        let watch = workspace.objectWillChange.sink { _ in
            changes += 1
        }

        workspace.capture.frozenJPEG = nil
        XCTAssertEqual(changes, 1, "The views were not told that the image went away")
        XCTAssertEqual(workspace.modelInUse, routed(small))
        watch.cancel()
    }

    func testASpokenQuestionWaitingForItsAnswerIsRoutedInsteadOfTheTypedOne() async throws {
        let workspace = await workspace(models: [large, small, coder])
        workspace.page = .live
        workspace.authorized = true
        workspace.question = "What is FIFO?"
        let update = TranscriptUpdate(segment: UUID(), text: "How would you design a rate limiter?",
                                      language: "en-US", final: true)
        workspace.capture.receive(update, source: TranscriptLine.systemAudio)
        workspace.reviewSpokenQuestion()
        XCTAssertNotNil(workspace.spokenReview)
        XCTAssertEqual(workspace.modelInUse, routed(large), "⌘↩ would answer the spoken question")

        workspace.discardSpokenReview()
        XCTAssertEqual(workspace.modelInUse, routed(small))
    }

    func testWithoutAnInventoryTheReasonIsShown() async {
        XCTAssertEqual(makeWorkspace().modelInUse, .unavailable("Inventory has not been checked."))
        let empty = await workspace(models: [])
        XCTAssertEqual(empty.modelInUse, .unavailable("No compatible model in Ollama."))

        let engine = FakeEngine()
        await engine.set(inventoryFailure: URLError(.cannotConnectToHost))
        let offline = makeWorkspace(engine: engine)
        await offline.refreshModels()
        XCTAssertEqual(offline.modelInUse, .unavailable("Ollama unavailable. Start Ollama and refresh."))
    }

    func testCloudModeNamesTheProvidersModelOnlyWithConsent() async {
        let workspace = await workspace(models: [large, small, coder])
        workspace.config.mode = .cloud
        workspace.config.cloudModel = "example-model"
        XCTAssertEqual(workspace.modelInUse, .unavailable("Cloud processing is off"))
        workspace.config.cloudConsent = true
        XCTAssertEqual(workspace.modelInUse, .cloud(name: "example-model"))
        workspace.config.cloudModel = "  "
        XCTAssertEqual(workspace.modelInUse, .unavailable("No cloud model set"))

        // Hybrid tries the local model first; a fallback shows in the answer's route.
        workspace.config.mode = .hybrid
        XCTAssertEqual(workspace.modelInUse, routed(small))
    }

    func testTheSidebarAndTheDashboardSayHowTheModelWasChosen() {
        XCTAssertEqual(SidebarStatusBar.title(.local(name: "qwen3-coder:30b", routed: true)), "qwen3-coder")
        XCTAssertEqual(SidebarStatusBar.title(.local(name: "a-model-with-a-long-name:7b", routed: false)),
                       "a-model-with-a-lon…")
        XCTAssertEqual(SidebarStatusBar.title(.cloud(name: "example-model")), "Cloud · example-model")
        XCTAssertEqual(SidebarStatusBar.title(.unavailable("Preferred model not installed")),
                       "Preferred model not installed")
        XCTAssertEqual(SidebarStatusBar.title(.unavailable("")), "No model")

        XCTAssertEqual(Dashboard.inferenceValue(.local(name: "mini:1b", routed: true)),
                       "mini:1b · automatic routing")
        XCTAssertEqual(Dashboard.inferenceValue(.local(name: "mini:1b", routed: false)), "mini:1b")
        XCTAssertEqual(Dashboard.inferenceValue(.cloud(name: "example-model")), "example-model · cloud")
        XCTAssertEqual(Dashboard.inferenceValue(.unavailable("No compatible model in Ollama.")),
                       "No compatible model in Ollama.")
    }

    /// The views show `modelInUse`. Read from their accessibility tree, hosted offscreen in process
    /// as AnswerPanelTests does; how they look on screen is not checked here.
    func testTheDashboardAndTheSidebarShowTheRoutedModel() async {
        let workspace = await workspace(models: [large, small, coder])
        let dashboard = accessibleTexts(of: Dashboard().environmentObject(workspace))
        XCTAssertTrue(dashboard.contains { $0.contains("Inference") && $0.contains("mini:1b · automatic routing") },
                      "The Dashboard does not name the routed model: \(dashboard)")
        XCTAssertFalse(dashboard.contains { $0.contains(large.name) }, "The Dashboard names the first model")

        let sidebar = accessibleTexts(of: SidebarStatusBar(studio: workspace))
        XCTAssertTrue(sidebar.contains("mini"), "The sidebar does not name the routed model: \(sidebar)")
        XCTAssertFalse(sidebar.contains { $0.contains("alpha-large") }, "The sidebar names the first model")
    }

    /// Every label and text value in `view`'s accessibility tree, hosted offscreen.
    ///
    /// SwiftUI builds that tree only while an assistive app is connected. VoiceOver tells an app
    /// by setting the `AXEnhancedUserInterface` attribute on it, which is not public API. This sets
    /// it for the test process and clears it after the test.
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
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 900),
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

    /// The Mock studio's request moved from the view to the model unchanged, so it can be routed.
    func testTheMockReviewRequestIsUnchanged() {
        let workspace = makeWorkspace()
        workspace.mockTopic = .technical
        workspace.candidate = "I would read the query plan."
        XCTAssertEqual(workspace.mockReviewPrompt,
                       "Give feedback on my answer, suggest a clearer speaking point and ask a follow-up.\n"
                       + "Interviewer: How would you investigate a slow database query?\n"
                       + "My response: I would read the query plan.")
    }
}
