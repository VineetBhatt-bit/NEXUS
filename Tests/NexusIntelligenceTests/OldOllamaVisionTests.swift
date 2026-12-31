// Copyright (c) 2026 Vineet Bhatt
//
// An Ollama that lists no model capabilities (INT-15). Unit tests: a hand-written `/api/tags` reply
// is decoded and routed, so no Ollama is involved. The reply's shape is that of Ollama's documented
// inventory; whether a given older Ollama release sends exactly this has not been checked.
import XCTest
@testable import NexusIntelligence

final class OldOllamaVisionTests: XCTestCase {
    /// An inventory entry with a format and a size but no `capabilities` field.
    private let inventory = #"{"models":[{"name":"llava:7b","size":4733363377,"details":{"format":"gguf"}}]}"#

    func testAModelWithoutReportedCapabilitiesAnswersTextButIsNeverGivenAnImage() throws {
        let models = try OllamaInventory.decode(Data(inventory.utf8))
        XCTAssertEqual(models.map(\.name), ["llava:7b"], "Text requests can still use it")
        XCTAssertEqual(models.map(\.supportsVision), [false], "The behaviour is kept: no reported vision, no image")
        let text = try LocalRouting.model(for: .init(question: "What is FIFO?"), in: models, preferred: "")
        XCTAssertEqual(text.name, "llava:7b")

        let image = InterviewRequest(question: "Describe this.", image: Data([0xFF, 0xD8, 0xFF]))
        for preferred in ["", "llava:7b"] {
            XCTAssertThrowsError(try LocalRouting.model(for: image, in: models, preferred: preferred)) {
                guard case InferenceFailure.noVisionModel = $0 else {
                    return XCTFail("An image went to a model with no reported vision: \($0)")
                }
            }
        }
    }

    func testTheRefusalSaysWhyAnImageCannotBeSent() {
        let message = InferenceFailure.noVisionModel.errorDescription ?? ""
        XCTAssertTrue(message.contains("only when Ollama's model list reports its vision capability"), message)
        XCTAssertTrue(message.contains("older Ollama versions report no capabilities"), message)
        XCTAssertTrue(message.contains("update Ollama"), message)
        XCTAssertTrue(message.contains("use the OCR text without the image"), message)
    }
}
