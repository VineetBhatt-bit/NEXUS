// Copyright (c) 2026 Vineet Bhatt
//
// Opt-in end-to-end test against the real Ollama service on this Mac.
// Unlike InferenceTests, nothing here is mocked: it uses the production
// InferenceEngine() with its default loopback address, and only the module's
// public API (no @testable import), exactly as the desktop app does.
//
// Run with:
//   NEXUS_LIVE_OLLAMA=1 ./scripts/swift.sh test --filter LiveOllamaTests
// Optionally pin a model with NEXUS_LIVE_OLLAMA_MODEL=<installed model name>;
// otherwise the engine's own routing picks one.
//
// Timings printed by this test are single observations, not benchmarks.
import Foundation
import NexusIntelligence
import XCTest

private actor StreamRecorder {
    private let start: TimeInterval
    private(set) var route = ""
    private(set) var text = ""
    private(set) var fragments = 0
    private(set) var firstTextSeconds: TimeInterval?

    init(start: TimeInterval) {
        self.start = start
    }

    func record(_ event: InferenceEvent, at time: TimeInterval) {
        switch event {
        case .route(let value):
            route = value.label
        case .token(let value):
            fragments += 1
            text += value
            let hasText = !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if firstTextSeconds == nil && hasText {
                firstTextSeconds = time - start
            }
        }
    }
}

final class LiveOllamaTests: XCTestCase {
    func testStreamsARealLocalAnswer() async throws {
        let environment = ProcessInfo.processInfo.environment
        try XCTSkipUnless(
            environment["NEXUS_LIVE_OLLAMA"] == "1",
            "Opt in with NEXUS_LIVE_OLLAMA=1 and a running Ollama that has an installed chat model."
        )

        let engine = InferenceEngine()
        let models = try await engine.localModels()
        XCTAssertFalse(models.isEmpty, "Ollama reported no eligible local chat model.")

        var configuration = InferenceConfiguration()
        configuration.mode = .local
        configuration.cacheEnabled = false
        configuration.localModel = environment["NEXUS_LIVE_OLLAMA_MODEL"] ?? ""

        let request = InterviewRequest(
            question: "In two sentences: what is the time complexity of binary search on a sorted array, and why?",
            mode: .technical
        )

        let start = ProcessInfo.processInfo.systemUptime
        let recorder = StreamRecorder(start: start)
        try await engine.answer(request, configuration: configuration) { event in
            await recorder.record(event, at: ProcessInfo.processInfo.systemUptime)
        }
        let totalSeconds = ProcessInfo.processInfo.systemUptime - start

        let route = await recorder.route
        let text = await recorder.text
        let fragments = await recorder.fragments
        let firstText = await recorder.firstTextSeconds

        XCTAssertTrue(route.hasPrefix("Ollama · "), "Expected a local Ollama route, got \(route)")
        XCTAssertGreaterThan(fragments, 1, "Expected the answer to stream in several fragments.")
        XCTAssertFalse(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        XCTAssertTrue(
            text.lowercased().contains("log"),
            "A correct answer should mention logarithmic time; got: \(text)"
        )

        let installed = models.map(\.name).joined(separator: ", ")
        let firstTextLabel = firstText.map { String(format: "%.2f s", $0) } ?? "none"
        print("[live-ollama] installed eligible models: \(installed)")
        print("[live-ollama] route: \(route)")
        print("[live-ollama] first text after: \(firstTextLabel)")
        print("[live-ollama] total time: \(String(format: "%.2f s", totalSeconds))")
        print("[live-ollama] fragments: \(fragments), characters: \(text.count)")
        print("[live-ollama] answer: \(text)")
    }
}
