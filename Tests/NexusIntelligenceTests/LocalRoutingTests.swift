// Copyright (c) 2026 Vineet Bhatt
//
// `LocalRouting` is the one routing call (M3): the app names the model it returns, and the engine
// sends a local request to that model. Mocked: a scripted URLProtocol stands in for Ollama, with
// three installed models whose order by name differs from their order by size.
import Foundation
import XCTest
@testable import NexusIntelligence

private final class ThreeModelProtocol: URLProtocol {
    static let inventory = #"{"models":["#
        + #"{"name":"alpha-large:70b","size":40,"details":{"format":"gguf"},"capabilities":["completion","vision"]},"#
        + #"{"name":"mini:1b","size":1,"details":{"format":"gguf"},"capabilities":["completion"]},"#
        + #"{"name":"qwen3-coder:30b","size":30,"details":{"format":"gguf"},"capabilities":["completion"]}"#
        + #"]}"#

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let url = request.url else {
            return
        }
        let tags = url.path == "/api/tags"
        let content = tags ? Self.inventory : #"{"done":true,"done_reason":"stop","message":{"content":"ok"}}"#
        let type = tags ? "application/json" : "application/x-ndjson"
        let headers = ["Content-Type": type]
        guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                             headerFields: headers) else {
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(content.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private actor Routes {
    private(set) var labels: [String] = []

    func append(_ event: InferenceEvent) {
        if case .route(let route) = event {
            labels.append(route.label)
        }
    }
}

final class LocalRoutingTests: XCTestCase {
    private let large = LocalModel(name: "alpha-large:70b", size: 40, supportsVision: true)
    private let small = LocalModel(name: "mini:1b", size: 1, supportsVision: false)
    private let coder = LocalModel(name: "qwen3-coder:30b", size: 30, supportsVision: false)

    func testRoutingPicksBySizeDifficultyImageAndPreference() throws {
        let models = [large, small, coder]
        let image = Data([0xFF, 0xD8, 0xFF])
        XCTAssertEqual(try LocalRouting.model(for: .init(question: "What is FIFO?"), in: models,
                                              preferred: ""), small)
        XCTAssertEqual(try LocalRouting.model(for: .init(question: "Write code to reverse a list"), in: models,
                                              preferred: ""), coder)
        XCTAssertEqual(try LocalRouting.model(for: .init(question: "Design a cache"), in: models,
                                              preferred: ""), large)
        XCTAssertEqual(try LocalRouting.model(for: .init(question: "What is FIFO?", image: image), in: models,
                                              preferred: ""), large, "An image needs a vision model")
        XCTAssertEqual(try LocalRouting.model(for: .init(question: "Design a cache"), in: models,
                                              preferred: small.name), small, "The preferred model is used")

        XCTAssertThrowsError(try LocalRouting.model(for: .init(question: "q"), in: models, preferred: "gone:7b")) {
            guard case InferenceFailure.deniedModel = $0 else {
                return XCTFail("A missing preferred model was not refused: \($0)")
            }
        }
        XCTAssertThrowsError(try LocalRouting.model(for: .init(question: "q", image: image), in: models,
                                                    preferred: small.name)) {
            guard case InferenceFailure.noVisionModel = $0 else {
                return XCTFail("A preferred model without vision took an image: \($0)")
            }
        }
        XCTAssertThrowsError(try LocalRouting.model(for: .init(question: "q"), in: [], preferred: "")) {
            guard case InferenceFailure.noLocalModel = $0 else {
                return XCTFail("No model was not refused: \($0)")
            }
        }
    }

    /// The engine answers each request with the model `LocalRouting` names for it.
    func testTheEngineSendsEachRequestToTheModelLocalRoutingNames() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ThreeModelProtocol.self]
        let engine = InferenceEngine(session: URLSession(configuration: configuration))
        let models = try await engine.localModels()
        XCTAssertEqual(models.map(\.name), [large.name, small.name, coder.name])

        let requests = [
            InterviewRequest(question: "What is FIFO?"),
            InterviewRequest(question: "Write code to reverse a list"),
            InterviewRequest(question: "Design a cache"),
            InterviewRequest(question: "Two sum", mode: .algorithms),
        ]
        var named: [String] = []
        for request in requests {
            named.append(try LocalRouting.model(for: request, in: models, preferred: "").name)
        }
        XCTAssertEqual(named, [small.name, coder.name, large.name, coder.name])

        let routes = Routes()
        for request in requests {
            try await engine.answer(request, configuration: InferenceConfiguration()) { await routes.append($0) }
        }
        let labels = await routes.labels
        XCTAssertEqual(labels, named.map { "Ollama · " + $0 })
    }
}
