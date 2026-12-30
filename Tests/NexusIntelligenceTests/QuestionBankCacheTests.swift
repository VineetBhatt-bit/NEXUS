// Copyright (c) 2026 Vineet Bhatt
//
// "New question" and the answer cache (question bank). Mocked: a scripted URLProtocol stands in for Ollama
// and the cloud provider, nothing is sent anywhere, and no Keychain or preference is touched. Every "model
// reply" is fixed text written by the test, so these tests show which requests reach the model, not what
// any real model generates.
import Foundation
import XCTest
@testable import NexusIntelligence

/// Answers every request with the current reply and records each request's path.
private final class QuestionNetworkProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var paths: [String] = []
    private static var hosts: [String] = []
    private static var replyNumber = 0

    static func reset() {
        lock.lock()
        paths = []
        hosts = []
        replyNumber = 0
        lock.unlock()
    }

    static var requests: [(host: String, path: String)] {
        lock.lock()
        defer { lock.unlock() }
        return zip(hosts, paths).map { (host: $0, path: $1) }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lock.lock()
        let host = request.url?.host ?? ""
        let path = request.url?.path ?? ""
        Self.hosts.append(host)
        Self.paths.append(path)
        Self.replyNumber += 1
        let number = Self.replyNumber
        Self.lock.unlock()
        let body: String
        let type: String
        if host != "127.0.0.1" {
            let chunk = #"{"choices":[{"delta":{"content":"Cloud question \#(number)?"},"finish_reason":"stop"}]}"#
            body = "data: " + chunk + "\r\n\r\ndata: [DONE]\r\n\r\n"
            type = "text/event-stream"
        } else if path == "/api/tags" {
            body = #"{"models":[{"name":"local:4b","size":12345,"details":{"format":"gguf"},"#
                + #""capabilities":["completion"]}]}"#
            type = "application/json"
        } else {
            body = #"{"done":true,"done_reason":"stop","message":{"content":"Local question \#(number)?"}}"# + "\n"
            type = "application/x-ndjson"
        }
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": type])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

final class QuestionBankCacheTests: XCTestCase {
    private func engine() -> InferenceEngine {
        QuestionNetworkProtocol.reset()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [QuestionNetworkProtocol.self]
        return InferenceEngine(session: URLSession(configuration: configuration))
    }

    private func answer(_ request: InterviewRequest, _ driver: InferenceEngine,
                        _ configuration: InferenceConfiguration) async throws -> (text: String, route: String) {
        let box = Box()
        try await driver.answer(request, configuration: configuration) { event in
            await box.record(event)
        }
        let text = await box.text
        let route = await box.route
        return (text, route)
    }

    private actor Box {
        var text = ""
        var route = ""

        func record(_ event: InferenceEvent) {
            switch event {
            case .token(let value):
                text += value
            case .route(let value):
                route = value.label
            }
        }
    }

    /// Regression (job-context review, medium): two presses of "New question" for the same track sent the
    /// same body, so with the answer cache on, the default, the second press got the first question back
    /// from the cache. A question request now always reaches the model.
    func testEveryNewQuestionReachesTheModelWithTheCacheOn() async throws {
        let driver = engine()
        var local = InferenceConfiguration()
        local.mode = .local
        XCTAssertTrue(local.cacheEnabled, "Control: the cache is on by default")
        let bank = QuestionBankRequest(track: .systemDesign, jobDescription: "Backend engineer, Go and Postgres.")
        let request = RequestBuilder.questionRequest(bank)
        XCTAssertFalse(InferenceEngine.usesCache(request, local))
        let first = try await answer(request, driver, local)
        let second = try await answer(RequestBuilder.questionRequest(bank), driver, local)
        XCTAssertEqual(QuestionNetworkProtocol.requests.filter { $0.path == "/api/chat" }.count, 2,
                       "The second question came from the cache")
        XCTAssertNotEqual(first.text, second.text)
        XCTAssertFalse(second.route.hasSuffix(" · cached"), second.route)

        // Control: the same engine still answers a repeated ordinary request from its cache.
        let plain = InterviewRequest(question: "What is a heap?")
        XCTAssertTrue(InferenceEngine.usesCache(plain, local))
        _ = try await answer(plain, driver, local)
        let again = try await answer(plain, driver, local)
        XCTAssertTrue(again.route.hasSuffix(" · cached"), again.route)
        XCTAssertEqual(QuestionNetworkProtocol.requests.filter { $0.path == "/api/chat" }.count, 3)
    }

    /// The same on the cloud path, which has its own call to the provider.
    func testEveryNewQuestionReachesTheCloudProviderWithTheCacheOn() async throws {
        let driver = engine()
        var cloud = InferenceConfiguration()
        cloud.mode = .cloud
        cloud.cloudConsent = true
        cloud.cloudModel = "fixture"
        cloud.cloudEndpoint = "https://fixture.invalid/v1/chat/completions"
        let request = RequestBuilder.questionRequest(QuestionBankRequest(track: .technical))
        let first = try await answer(request, driver, cloud)
        let second = try await answer(request, driver, cloud)
        XCTAssertEqual(QuestionNetworkProtocol.requests.filter { $0.host == "fixture.invalid" }.count, 2,
                       "The second question came from the cache")
        XCTAssertNotEqual(first.text, second.text)
    }
}
