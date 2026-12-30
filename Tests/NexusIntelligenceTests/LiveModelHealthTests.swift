// Copyright (c) 2026 Vineet Bhatt
//
// Opt-in checks of the model health check against the real Ollama service on this Mac. Nothing here
// is mocked: it uses the production `OllamaModelCheck()` with its default loopback address, and only
// the module's public API (no @testable import), as the desktop app does.
//
//   NEXUS_LIVE_OLLAMA=1 bash scripts/swift.sh test --filter LiveModelHealthTests
//
// reads `/api/tags` and `/api/show` only, which loads no model. Pin a model with
// NEXUS_LIVE_OLLAMA_MODEL=<installed model name>; otherwise the first installed model is used.
//
// The full check, which loads the model with a one-token request, needs NEXUS_LIVE_OLLAMA_CHECK=1 as
// well. Loading `qwen3-coder:30b` (about 19 GB) swaps heavily on a 24 GB Mac; unload it afterwards
// as CLAUDE.md describes.
import Foundation
import NexusIntelligence
import XCTest

final class LiveModelHealthTests: XCTestCase {
    private func installedModel() async throws -> LocalModel {
        let environment = ProcessInfo.processInfo.environment
        try XCTSkipUnless(environment["NEXUS_LIVE_OLLAMA"] == "1",
                          "Opt in with NEXUS_LIVE_OLLAMA=1 and a running Ollama with an installed chat model.")
        let models = try await InferenceEngine().localModels()
        let pinned = environment["NEXUS_LIVE_OLLAMA_MODEL"] ?? ""
        let model = pinned.isEmpty ? models.first : models.first { $0.name == pinned }
        return try XCTUnwrap(model, "Ollama lists no eligible local chat model\(pinned.isEmpty ? "" : " " + pinned).")
    }

    func testTheRealShowReplyDescribesTheInstalledModel() async throws {
        let model = try await installedModel()
        let details = try await OllamaModelCheck().details(of: model.name)
        let count = details.parameterCount.map(String.init) ?? "-"
        let context = details.contextLength.map(String.init) ?? "-"
        print("Live /api/show for \(model.name): file size \(details.fileSize) bytes, "
              + "parameters \(details.parameterSize ?? "-") (\(count)), quantisation \(details.quantization ?? "-"), "
              + "context \(context), family \(details.family ?? "-"), capabilities \(details.capabilities)")
        XCTAssertEqual(details.fileSize, model.size)
        XCTAssertNotNil(details.parameterSize)
        XCTAssertNotNil(details.quantization)
        XCTAssertEqual(details.parameterSize, model.parameterSize, "/api/show and /api/tags disagree")
        XCTAssertEqual(details.quantization, model.quantization, "/api/show and /api/tags disagree")
        let length = try XCTUnwrap(details.contextLength, "/api/show gave no context length")
        XCTAssertGreaterThan(length, 0)
        if let listed = model.contextLength {
            XCTAssertEqual(length, listed, "/api/show and /api/tags disagree")
        }
        XCTAssertTrue(details.capabilities.contains("completion"))
        print("Fits this Mac with the provisional reserve: \(MemoryBudget.thisMac.fits(model)) "
              + "(limit \(MemoryBudget.thisMac.modelLimit) bytes)")
    }

    func testTheFullCheckLoadsTheModel() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NEXUS_LIVE_OLLAMA_CHECK"] == "1",
                          "The full check loads the model; opt in with NEXUS_LIVE_OLLAMA_CHECK=1 as well.")
        let model = try await installedModel()
        let health = await OllamaModelCheck().check(model: model.name,
                                                    contextTokens: InferenceConfiguration.defaultLocalContextTokens)
        print("Live check of \(model.name): \(health)")
        guard case .loadable = health else {
            return XCTFail("The installed model did not answer: \(health)")
        }
    }
}
