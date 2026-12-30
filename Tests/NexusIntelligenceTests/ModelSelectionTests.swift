// Copyright (c) 2026 Vineet Bhatt
//
// Memory-aware model selection, as pure logic: `MemoryBudget` and `LocalRouting` with explicit
// memory sizes. Not mocked: no network, Ollama, model or fake is involved, and no test depends on
// this Mac's memory except `testTheDefaultBudgetIsThisMacsMemory`, which reads it.
import Foundation
import XCTest
@testable import NexusIntelligence

final class ModelSelectionTests: XCTestCase {
    private let gib: UInt64 = 1 << 30

    /// The size Ollama 0.34.2 listed for `qwen3-coder:30b` on the development Mac (2026-12-30).
    private let recordedCoderSize: Int64 = 18_556_700_761

    private func model(_ name: String, gigabytes: Double, vision: Bool = false) -> LocalModel {
        LocalModel(name: name, size: Int64(gigabytes * 1_000_000_000), supportsVision: vision)
    }

    private func budget(gib count: UInt64, reserve: Int = 25) -> MemoryBudget {
        MemoryBudget(physicalMemory: count * gib, reservePercent: reserve)
    }

    private func route(_ question: String, mode: InterviewMode = .technical, image: Data? = nil,
                       _ models: [LocalModel], preferred: String = "",
                       memory: MemoryBudget) throws -> String {
        let request = InterviewRequest(question: question, mode: mode, image: image)
        return try LocalRouting.model(for: request, in: models, preferred: preferred, memory: memory).name
    }

    // MARK: The budget

    func testTheBudgetKeepsItsReserveFree() {
        XCTAssertEqual(budget(gib: 24).modelLimit, Int64(18 * gib), "75 % of 24 GiB is 18 GiB")
        XCTAssertEqual(budget(gib: 16, reserve: 50).modelLimit, Int64(8 * gib))
        // Exact without floating point: 75 % of 1,001 bytes is 750.75, rounded down.
        XCTAssertEqual(MemoryBudget(physicalMemory: 1_001).modelLimit, 750)
        XCTAssertEqual(MemoryBudget(physicalMemory: 1_000, reservePercent: 0).modelLimit, 1_000)
        // A reserve outside 0–99 % is clamped.
        XCTAssertEqual(MemoryBudget(physicalMemory: 1_000, reservePercent: -5).reservePercent, 0)
        XCTAssertEqual(MemoryBudget(physicalMemory: 1_000, reservePercent: 150).modelLimit, 10)
        // The largest memory cannot overflow the limit.
        XCTAssertEqual(MemoryBudget(physicalMemory: .max, reservePercent: 0).modelLimit, .max)
        XCTAssertGreaterThan(MemoryBudget(physicalMemory: .max).modelLimit, 0)

        let limit = budget(gib: 24)
        XCTAssertTrue(limit.fits(LocalModel(name: "edge", size: limit.modelLimit, supportsVision: false)),
                      "A model exactly at the limit fits")
        XCTAssertFalse(limit.fits(LocalModel(name: "over", size: limit.modelLimit + 1, supportsVision: false)))
    }

    /// The development Mac's own numbers: 24 GiB of memory, and the inventory's size for
    /// `qwen3-coder:30b`. It fits with the provisional 25 % reserve, by about 0.77 GB, and would not
    /// with 30 %.
    func testTheRecordedCoderFitsTheDevelopmentMacOnlyJust() {
        let coder = LocalModel(name: "qwen3-coder:30b", size: recordedCoderSize, supportsVision: false)
        XCTAssertTrue(budget(gib: 24).fits(coder))
        XCTAssertEqual(budget(gib: 24).modelLimit - recordedCoderSize, 770_652_071)
        XCTAssertFalse(budget(gib: 24, reserve: 30).fits(coder))
        XCTAssertFalse(budget(gib: 16).fits(coder))
    }

    func testTheDefaultBudgetIsThisMacsMemory() {
        let memory = InferenceConfiguration().localMemory
        XCTAssertEqual(memory, MemoryBudget(physicalMemory: ProcessInfo.processInfo.physicalMemory))
        XCTAssertEqual(memory.reservePercent, 25)
        XCTAssertEqual(MemoryBudget.thisMac, memory)
    }

    // MARK: Routing without a preferred model

    func testADeepQuestionTakesTheLargestModelThatFits() throws {
        let models = [model("mini:1b", gigabytes: 1), model("mid:14b", gigabytes: 9),
                      model("large:70b", gigabytes: 40, vision: true)]
        XCTAssertEqual(try route("Design a cache", models, memory: budget(gib: 24)), "mid:14b",
                       "40 GB does not fit in 18 GiB, so the largest model that does is used")
        XCTAssertEqual(try route("Design a cache", models, memory: budget(gib: 64)), "large:70b",
                       "With room for every model the largest is used, as before")
        XCTAssertEqual(try route("Q", mode: .systemDesign, models, memory: budget(gib: 24)), "mid:14b")
    }

    func testAQuickQuestionStillTakesTheSmallestModel() throws {
        let models = [model("mini:1b", gigabytes: 1), model("mid:14b", gigabytes: 9),
                      model("large:70b", gigabytes: 40)]
        XCTAssertEqual(try route("What is FIFO?", models, memory: budget(gib: 24)), "mini:1b")
        XCTAssertEqual(try route("What is FIFO?", models, memory: budget(gib: 64)), "mini:1b")
    }

    func testCodeTakesQwen3CoderOnlyWhenItFits() throws {
        let models = [model("mini:1b", gigabytes: 1), model("deepseek-coder:6.7b", gigabytes: 3.8),
                      LocalModel(name: "qwen3-coder:30b", size: recordedCoderSize, supportsVision: false),
                      model("large:70b", gigabytes: 40)]
        XCTAssertEqual(try route("Write code to reverse a list", models, memory: budget(gib: 24)),
                       "qwen3-coder:30b")
        XCTAssertEqual(try route("Two sum", mode: .algorithms, models, memory: budget(gib: 16)),
                       "deepseek-coder:6.7b", "On a 16 GiB Mac the largest coding model that fits is used")
    }

    func testCodeWithoutAFittingCodingModelTakesTheLargestModelThatFits() throws {
        let models = [model("mini:1b", gigabytes: 1), model("llama3.1:8b", gigabytes: 4.9),
                      LocalModel(name: "qwen3-coder:30b", size: recordedCoderSize, supportsVision: false)]
        XCTAssertEqual(try route("Two sum", mode: .algorithms, models, memory: budget(gib: 16)), "llama3.1:8b")
    }

    func testWhenNoModelFitsTheSmallestIsUsed() throws {
        let models = [model("big:32b", gigabytes: 20), model("bigger:70b", gigabytes: 40),
                      model("huge-coder:480b", gigabytes: 250)]
        let memory = budget(gib: 8)
        XCTAssertEqual(try route("Design a cache", models, memory: memory), "big:32b")
        XCTAssertEqual(try route("Two sum", mode: .algorithms, models, memory: memory), "big:32b",
                       "A coding model that does not fit is not used while a smaller model exists")
        XCTAssertEqual(try route("What is FIFO?", models, memory: memory), "big:32b")
    }

    func testAnImageTakesTheLargestVisionModelThatFits() throws {
        let image = Data([0xFF, 0xD8, 0xFF])
        let models = [model("mini:1b", gigabytes: 1), model("llava:7b", gigabytes: 4.7, vision: true),
                      model("large-vision:90b", gigabytes: 55, vision: true)]
        XCTAssertEqual(try route("Design a cache", image: image, models, memory: budget(gib: 24)), "llava:7b")
        XCTAssertEqual(try route("Design a cache", image: image, models, memory: budget(gib: 96)),
                       "large-vision:90b")
        // The only vision model does not fit: it is still the only one that reads images.
        let onlyLarge = [model("mini:1b", gigabytes: 1), model("large-vision:90b", gigabytes: 55, vision: true)]
        XCTAssertEqual(try route("What is FIFO?", image: image, onlyLarge, memory: budget(gib: 24)),
                       "large-vision:90b")
    }

    // MARK: A preferred model

    func testAPreferredModelIsUsedWhetherOrNotItFits() throws {
        let models = [model("mini:1b", gigabytes: 1), model("large:70b", gigabytes: 40)]
        let memory = budget(gib: 8)
        for question in ["What is FIFO?", "Design a cache", "Write code to reverse a list"] {
            XCTAssertEqual(try route(question, models, preferred: "large:70b", memory: memory), "large:70b")
        }
        XCTAssertThrowsError(try route("Q", models, preferred: "gone:7b", memory: budget(gib: 512))) {
            guard case InferenceFailure.deniedModel = $0 else {
                return XCTFail("A missing preferred model was not refused: \($0)")
            }
        }
    }

    func testTheErrorsAreUnchanged() {
        XCTAssertThrowsError(try route("Q", [], memory: budget(gib: 24))) {
            guard case InferenceFailure.noLocalModel = $0 else {
                return XCTFail("No model was not refused: \($0)")
            }
        }
        let image = Data([0xFF, 0xD8, 0xFF])
        XCTAssertThrowsError(try route("Q", image: image, [model("mini:1b", gigabytes: 1)], memory: budget(gib: 24))) {
            guard case InferenceFailure.noVisionModel = $0 else {
                return XCTFail("No vision model was not refused: \($0)")
            }
        }
    }
}
