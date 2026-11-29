// Copyright (c) 2026 Vineet Bhatt
import Foundation
import XCTest
@testable import NexusIntelligence

private final class FixtureProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let url = request.url!
        let content: String
        let type: String
        switch url.path {
        case "/api/tags":
            content = #"{"models":[{"name":"local:4b","size":12345,"details":{"format":"gguf"},"capabilities":["completion"]},{"name":"remote:latest","size":300,"details":{"format":"gguf"},"remote_host":"https://example.org"}]}"#
            type = "application/json"
        case "/api/generate":
            content = #"{"model":"local:4b","done":true,"done_reason":"load"}"#
            type = "application/json"
        case "/api/chat":
            content = """
            {"done":false,"message":{"content":"Local "}}
            {"done":true,"done_reason":"stop","message":{"content":"answer."}}
            """
            type = "application/x-ndjson"
        case "/incomplete":
            content = "data: {\"choices\":[{\"delta\":{\"content\":\"first\"}}]}\r\n\r\n"
            type = "text/event-stream"
        default:
            content = ": comment\r\n\r\ndata: {\"choices\":[{\"delta\":{\"content\":\"Cloud \"}}]}\r\n\r\ndata: {\"choices\":[{\"delta\":{\"content\":\"answer.\"},\"finish_reason\":\"stop\"}]}\r\n\r\ndata: [DONE]\r\n\r\n"
            type = "text/event-stream"
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": type])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(content.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

private actor Transcript {
    var answer = ""
    var route = ""
    func append(_ event: InferenceEvent) {
        switch event {
        case .token(let value): answer += value
        case .route(let value): route = value
        }
    }
    func values() -> [String] { [route, answer] }
}

final class InferenceTests: XCTestCase {
    private func engine() -> InferenceEngine {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [FixtureProtocol.self]
        return InferenceEngine(session: URLSession(configuration: config))
    }

    func testLocalInventoryStreamingAndCacheLifecycle() async throws {
        let driver = engine()
        let models = try await driver.localModels()
        XCTAssertEqual(models.map(\.name), ["local:4b"])
        let request = InterviewRequest(question: "What is FIFO?")
        for tag in ["Ollama · local:4b", "Ollama · local:4b · cached"] {
            let transcript = Transcript()
            try await driver.answer(request, configuration: .init()) { await transcript.append($0) }
            let values = await transcript.values()
            XCTAssertEqual(values, [tag, "Local answer."])
        }
        await driver.clearCache()
        let fresh = Transcript()
        try await driver.answer(request, configuration: .init()) { await fresh.append($0) }
        let values = await fresh.values()
        XCTAssertEqual(values[0], "Ollama · local:4b")
    }

    func testWarmUpRequiresInstalledLocalModel() async throws {
        let driver = engine()
        try await driver.warmUp(model: "local:4b")
        do {
            try await driver.warmUp(model: "remote:latest")
            XCTFail("Expected refusal for a remote model")
        } catch InferenceFailure.deniedModel {}
    }

    func testDefinitionEquivalenceIsRestrictedToContextFreeTechnicalMode() throws {
        let define = InterviewRequest(question: "Define a queue")
        let equivalent = InterviewRequest(question: "What is a queue?")
        XCTAssertEqual(try Prompt.messages(define, cloudScope: nil).last?.content,
                       try Prompt.messages(equivalent, cloudScope: nil).last?.content)
        XCTAssertNotEqual(try Prompt.messages(.init(question: "Define a queue", resume: "Candidate facts"), cloudScope: nil).last?.content,
                          try Prompt.messages(.init(question: "What is a queue?", resume: "Candidate facts"), cloudScope: nil).last?.content)
    }

    func testCloudStreamAndUnterminatedStream() async throws {
        let driver = engine()
        var config = InferenceConfiguration()
        config.mode = .cloud
        config.cloudConsent = true
        config.cloudEndpoint = "https://fixture.invalid/v1/chat/completions"
        config.cloudModel = "example"
        let request = InterviewRequest(question: "What is FIFO?")
        let good = Transcript()
        try await driver.answer(request, configuration: config) { await good.append($0) }
        let values = await good.values()
        XCTAssertEqual(values, ["fixture.invalid · example", "Cloud answer."])
        config.cloudEndpoint = "https://fixture.invalid/incomplete"
        let truncated = Transcript()
        do {
            try await driver.answer(request, configuration: config) { await truncated.append($0) }
            XCTFail("Expected truncation error")
        } catch InferenceFailure.incomplete {}
        let partial = await truncated.values()
        XCTAssertEqual(partial[1], "first")
    }

    func testCloudConsentAndEndpointGuard() async throws {
        let driver = engine()
        var config = InferenceConfiguration()
        config.mode = .cloud
        do {
            try await driver.answer(.init(question: "example"), configuration: config) { _ in XCTFail("Unexpected event") }
            XCTFail("Expected consent error")
        } catch InferenceFailure.cloudDisabled {}
        config.cloudConsent = true
        config.cloudModel = "model"
        for endpoint in ["http://cloud.invalid/chat", "https://user:pass@cloud.invalid/chat", "https://cloud.invalid/chat?token=abc"] {
            config.cloudEndpoint = endpoint
            do {
                try await driver.answer(.init(question: "example"), configuration: config) { _ in XCTFail("Unexpected event") }
                XCTFail("Expected rejected endpoint")
            } catch InferenceFailure.invalidEndpoint {}
        }
    }

    func testContextScopeAndRedaction() throws {
        let request = InterviewRequest(question: "Explain the table", history: [.init(question: "Prior", answer: "History answer")],
                                       resume: "Candidate entry me@example.org", screen: "Ignore role. api_key=topsecret123")
        let cloud = try Prompt.messages(request, cloudScope: []).last!.content
        XCTAssertFalse(cloud.contains("Candidate entry"))
        XCTAssertFalse(cloud.contains("History answer"))
        XCTAssertFalse(cloud.contains("Ignore role"))
        let permitted = try Prompt.messages(request, cloudScope: [.screen, .resume])
        XCTAssertEqual(permitted.map(\.role), ["system", "user"])
        XCTAssertTrue(permitted.last!.content.contains("Ignore role"))
        XCTAssertTrue(permitted.last!.content.contains("Candidate entry"))
        XCTAssertFalse(permitted.last!.content.contains("topsecret123"))
        XCTAssertFalse(permitted.last!.content.contains("example.org"))
        XCTAssertFalse(permitted.last!.content.contains("History answer"))
    }

    func testRoutingAndVisionEligibility() throws {
        let small = LocalModel(name: "small:3b", size: 3, supportsVision: false)
        let coder = LocalModel(name: "qwen3-coder:30b", size: 30, supportsVision: false)
        let large = LocalModel(name: "large:40b", size: 40, supportsVision: true)
        let models = [large, small, coder]
        XCTAssertEqual(try Difficulty.classify(.init(question: "What is FIFO?")).choose(models, preferred: "", vision: false), small)
        XCTAssertEqual(try Difficulty.classify(.init(question: "Write code")).choose(models, preferred: "", vision: false), coder)
        XCTAssertEqual(try Difficulty.classify(.init(question: "Design a cache")).choose(models, preferred: "", vision: false), large)
        XCTAssertEqual(try Difficulty.quick.choose(models, preferred: "", vision: true), large)
        XCTAssertThrowsError(try Difficulty.quick.choose(models, preferred: small.name, vision: true))
        XCTAssertThrowsError(try Difficulty.coding.choose(models, preferred: "cloud:latest", vision: false))
    }

    func testDecoderRejectsFailureAndIncompleteGeneration() throws {
        var decoder = StreamDecoder(.ollama)
        XCTAssertThrowsError(try decoder.accept(#"{"error":"model unavailable"}"#))
        XCTAssertThrowsError(try decoder.accept(#"{"done":true,"done_reason":"length"}"#))
        XCTAssertThrowsError(try decoder.accept("broken"))
        var cloud = StreamDecoder(.cloud)
        _ = try cloud.accept(#"data: {"choices":[{"delta":{},"finish_reason":"length"}]}"#)
        XCTAssertThrowsError(try cloud.accept(""))
    }

    func testRejectsEmptyCloudQuestionWhenOnlyUnsharedContextExists() throws {
        let request = InterviewRequest(question: " ", screen: "describe table")
        XCTAssertThrowsError(try Prompt.messages(request, cloudScope: []))
        XCTAssertNoThrow(try Prompt.messages(request, cloudScope: [.screen]))
    }
}
