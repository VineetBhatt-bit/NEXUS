// Copyright (c) 2026 Vineet Bhatt
//
// The Ollama port setting: which ports are accepted, the URLs built from them, and that the engine
// and the model check send every local request to the chosen port of 127.0.0.1.
//
// - Not mocked: `OllamaEndpointValidationTests` checks the validation, URL building and the model
//   check's message with plain values. Nothing is sent.
// - Mocked: `OllamaEndpointRequestTests` uses a recording URLProtocol in place of Ollama, so no
//   service, model or network is involved. It shows where requests are addressed, not that a real
//   Ollama on another port answers them.
import Foundation
import XCTest
@testable import NexusIntelligence

final class OllamaEndpointValidationTests: XCTestCase {
    func testTheDefaultIsOllamasOwnPortOnTheLoopbackAddress() {
        XCTAssertEqual(OllamaEndpoint.defaultPort, 11_434)
        XCTAssertEqual(OllamaEndpoint.standard.port, 11_434)
        XCTAssertEqual(OllamaEndpoint.host, "127.0.0.1")
        XCTAssertEqual(OllamaEndpoint.standard.address, "127.0.0.1:11434")
        XCTAssertEqual(OllamaEndpoint.standard.base.absoluteString, "http://127.0.0.1:11434")
        XCTAssertEqual(InferenceConfiguration().localEndpoint, .standard)
    }

    func testOnlyPortsFrom1024To65535AreAccepted() {
        for port in [1_024, 1_025, 8_080, 11_434, 65_534, 65_535] {
            XCTAssertEqual(OllamaEndpoint(port: port)?.port, port, "\(port)")
        }
        for port in [Int.min, -1, 0, 1, 80, 443, 1_023, 65_536, 70_000, Int.max] {
            XCTAssertNil(OllamaEndpoint(port: port), "\(port)")
        }
    }

    func testTypedPortsAreDigitsOnly() {
        let accepted = ["11434": 11_434, "1024": 1_024, "65535": 65_535, " 8080 ": 8_080, "8080\n": 8_080,
                        "\t11500": 11_500, "01024": 1_024]
        for (text, port) in accepted {
            XCTAssertEqual(OllamaEndpoint(text: text)?.port, port, text.debugDescription)
        }
        let refused = ["", " ", "\n", "abc", "80", "1023", "65536", "99999", "100000", "011434", "+8080", "-8080",
                       "8080a", "a8080", "80 80", "8,080", "8.080", "8080.0", "1e4", "0x2caa", "11434/",
                       ":11434", "127.0.0.1:11434", "localhost", "example.com:11434",
                       "\u{0661}\u{0661}\u{0664}\u{0663}\u{0664}", // Arabic-Indic digits for 11434.
                       "\u{FF11}\u{FF11}\u{FF14}\u{FF13}\u{FF14}", // Full-width digits for 11434.
                       "1143\u{0034}\u{20E3}", "11434\u{200B}", "114\u{200B}34", "\u{00A0}11434", "11434\u{FEFF}"]
        for text in refused {
            XCTAssertNil(OllamaEndpoint(text: text), text.debugDescription)
        }
    }

    func testURLsAreBuiltOnTheLoopbackAddressAndTheChosenPort() throws {
        let endpoint = try XCTUnwrap(OllamaEndpoint(port: 11_500))
        XCTAssertEqual(endpoint.address, "127.0.0.1:11500")
        XCTAssertEqual(endpoint.base.absoluteString, "http://127.0.0.1:11500")
        for path in ["api/tags", "api/chat", "api/generate", "api/show"] {
            let url = endpoint.url(path)
            XCTAssertEqual(url.absoluteString, "http://127.0.0.1:11500/" + path)
            XCTAssertEqual(url.scheme, "http")
            XCTAssertEqual(url.host, "127.0.0.1")
            XCTAssertEqual(url.port, 11_500)
            XCTAssertNil(url.user)
            XCTAssertNil(url.query)
        }
        let highest = try XCTUnwrap(OllamaEndpoint(port: 65_535))
        XCTAssertEqual(highest.url("api/tags").absoluteString, "http://127.0.0.1:65535/api/tags")
        let lowest = try XCTUnwrap(OllamaEndpoint(port: 1_024))
        XCTAssertEqual(lowest.url("api/tags").absoluteString, "http://127.0.0.1:1024/api/tags")
    }

    func testEndpointsAreEqualByPort() throws {
        XCTAssertEqual(OllamaEndpoint(port: 11_434), .standard)
        XCTAssertEqual(OllamaEndpoint(text: "11434"), .standard)
        XCTAssertNotEqual(try XCTUnwrap(OllamaEndpoint(port: 11_435)), .standard)
    }

    func testTheModelChecksMessageNamesTheChosenAddress() throws {
        let endpoint = try XCTUnwrap(OllamaEndpoint(port: 11_500))
        XCTAssertEqual(OllamaModelCheck.reason(URLError(.cannotConnectToHost), endpoint: endpoint),
                       "Ollama is not running at 127.0.0.1:11500.")
        XCTAssertEqual(OllamaModelCheck.reason(URLError(.cannotConnectToHost)),
                       "Ollama is not running at 127.0.0.1:11434.")
    }
}

/// Records every request and answers as a small Ollama would, per test: each session carries its own
/// token, so tests cannot see each other's requests. A session made `offline` refuses every
/// connection, as when nothing listens on the port.
private final class RecordingOllama: URLProtocol {
    private struct Script {
        let offline: Bool
        var urls: [URL] = []
    }

    // `lock` guards `scripts`.
    private static let lock = NSLock()
    private static var scripts: [String: Script] = [:]

    static let tags = #"{"models":[{"name":"local:4b","size":12345,"details":{"format":"gguf"},"#
        + #""capabilities":["completion"]}]}"#
    private static let replies = [
        "/api/tags": tags,
        "/api/chat": #"{"done":true,"done_reason":"stop","message":{"content":"Local answer."}}"#,
        "/api/generate": #"{"model":"local:4b","response":"OK","done":true,"done_reason":"load"}"#,
        "/api/show": #"{"details":{"parameter_size":"4B","quantization_level":"Q4_K_M"}}"#,
    ]

    static func session(offline: Bool = false) -> (URLSession, String) {
        let token = UUID().uuidString
        lock.withLock {
            scripts[token] = Script(offline: offline)
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RecordingOllama.self]
        configuration.httpAdditionalHeaders = ["X-Test-Script": token]
        return (URLSession(configuration: configuration), token)
    }

    static func urls(_ token: String) -> [URL] {
        lock.withLock {
            scripts[token]?.urls ?? []
        }
    }

    static func forget(_ token: String) {
        lock.withLock {
            scripts[token] = nil
        }
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let url = request.url, let token = request.value(forHTTPHeaderField: "X-Test-Script") else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let offline: Bool = Self.lock.withLock {
            Self.scripts[token]?.urls.append(url)
            return Self.scripts[token]?.offline ?? true
        }
        guard !offline, let body = Self.replies[url.path],
              let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                             headerFields: ["Content-Type": "application/json"]) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

/// Collects the route labels and the answer text.
private actor Events {
    private(set) var labels: [String] = []
    private(set) var text = ""

    func append(_ event: InferenceEvent) {
        switch event {
        case .route(let route):
            labels.append(route.label)
        case .token(let token):
            text += token
        }
    }
}

final class OllamaEndpointRequestTests: XCTestCase {
    private let chosen = OllamaEndpoint(port: 11_500)!

    /// Every recorded request went to 127.0.0.1 on `port`, over plain HTTP to the loopback address.
    private func assertAll(_ urls: [URL], goTo port: Int, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(urls.isEmpty, "Nothing was sent", file: file, line: line)
        for url in urls {
            XCTAssertEqual(url.scheme, "http", url.absoluteString, file: file, line: line)
            XCTAssertEqual(url.host, "127.0.0.1", url.absoluteString, file: file, line: line)
            XCTAssertEqual(url.port, port, url.absoluteString, file: file, line: line)
        }
    }

    func testTheInventoryIsReadFromTheChosenPort() async throws {
        let (session, token) = RecordingOllama.session()
        defer {
            RecordingOllama.forget(token)
        }
        let engine = InferenceEngine(session: session)

        let models = try await engine.localModels(at: chosen)
        XCTAssertEqual(models.map(\.name), ["local:4b"])
        let urls = RecordingOllama.urls(token)
        XCTAssertEqual(urls.map(\.path), ["/api/tags"])
        assertAll(urls, goTo: 11_500)

        // Without a port, the default one: the live tests and the benchmark use it.
        _ = try await engine.localModels()
        assertAll(Array(RecordingOllama.urls(token).dropFirst()), goTo: 11_434)
    }

    func testALocalAnswerGoesToTheConfiguredPort() async throws {
        let (session, token) = RecordingOllama.session()
        defer {
            RecordingOllama.forget(token)
        }
        let engine = InferenceEngine(session: session)
        var configuration = InferenceConfiguration()
        configuration.localEndpoint = chosen
        let events = Events()

        try await engine.answer(InterviewRequest(question: "What is FIFO?"), configuration: configuration) {
            await events.append($0)
        }
        let labels = await events.labels
        let text = await events.text
        XCTAssertEqual(labels, ["Ollama · local:4b"])
        XCTAssertEqual(text, "Local answer.")
        let urls = RecordingOllama.urls(token)
        XCTAssertEqual(urls.map(\.path), ["/api/tags", "/api/chat"])
        assertAll(urls, goTo: 11_500)
    }

    func testAHybridRequestsLocalStepGoesToTheConfiguredPort() async throws {
        let (session, token) = RecordingOllama.session()
        defer {
            RecordingOllama.forget(token)
        }
        let engine = InferenceEngine(session: session)
        var configuration = InferenceConfiguration()
        configuration.mode = .hybrid
        configuration.localEndpoint = chosen
        let events = Events()

        try await engine.answer(InterviewRequest(question: "What is FIFO?"), configuration: configuration) {
            await events.append($0)
        }
        let labels = await events.labels
        XCTAssertEqual(labels, ["Ollama · local:4b"])
        let urls = RecordingOllama.urls(token)
        XCTAssertEqual(urls.map(\.path), ["/api/tags", "/api/chat"])
        assertAll(urls, goTo: 11_500)
    }

    func testTheDefaultConfigurationStillUsesPort11434() async throws {
        let (session, token) = RecordingOllama.session()
        defer {
            RecordingOllama.forget(token)
        }
        let engine = InferenceEngine(session: session)
        try await engine.answer(InterviewRequest(question: "What is FIFO?"), configuration: .init()) { _ in }
        assertAll(RecordingOllama.urls(token), goTo: 11_434)
    }

    /// The answer cache's key includes the endpoint, so an answer from one port is never replayed as
    /// the answer of the service on another.
    func testAnAnswerCachedFromOnePortIsNotReusedForAnother() async throws {
        let (session, token) = RecordingOllama.session()
        defer {
            RecordingOllama.forget(token)
        }
        let engine = InferenceEngine(session: session)
        let request = InterviewRequest(question: "What is FIFO?")
        var configuration = InferenceConfiguration()
        let events = Events()

        try await engine.answer(request, configuration: configuration) { await events.append($0) }
        configuration.localEndpoint = chosen
        try await engine.answer(request, configuration: configuration) { await events.append($0) }
        try await engine.answer(request, configuration: configuration) { await events.append($0) }

        let labels = await events.labels
        XCTAssertEqual(labels, ["Ollama · local:4b", "Ollama · local:4b", "Ollama · local:4b · cached"])
        let chats = RecordingOllama.urls(token).filter { $0.path == "/api/chat" }
        XCTAssertEqual(chats.map(\.port), [11_434, 11_500])
    }

    func testWarmUpLoadsTheModelOnTheChosenPort() async throws {
        let (session, token) = RecordingOllama.session()
        defer {
            RecordingOllama.forget(token)
        }
        let engine = InferenceEngine(session: session)
        try await engine.warmUp(model: "local:4b", at: chosen)
        let urls = RecordingOllama.urls(token)
        XCTAssertEqual(urls.map(\.path), ["/api/tags", "/api/generate"])
        assertAll(urls, goTo: 11_500)
    }

    func testTheModelCheckAsksTheChosenPort() async throws {
        let (session, token) = RecordingOllama.session()
        defer {
            RecordingOllama.forget(token)
        }
        let check = OllamaModelCheck(session: session)

        let health = await check.check(model: "local:4b", contextTokens: 8_192, endpoint: chosen)
        XCTAssertEqual(health, .loadable(ModelDetails(fileSize: 12_345, parameterSize: "4B",
                                                      quantization: "Q4_K_M"), seconds: nil))
        let urls = RecordingOllama.urls(token)
        XCTAssertEqual(urls.map(\.path), ["/api/tags", "/api/show", "/api/generate"])
        assertAll(urls, goTo: 11_500)

        // A check made for one port does not keep it: the port-less call asks the default port.
        _ = await check.check(model: "local:4b", contextTokens: 8_192)
        assertAll(Array(RecordingOllama.urls(token).dropFirst(3)), goTo: 11_434)
    }

    func testWhenNothingListensTheModelCheckNamesTheChosenAddress() async {
        let (session, token) = RecordingOllama.session(offline: true)
        defer {
            RecordingOllama.forget(token)
        }
        let health = await OllamaModelCheck(session: session).check(model: "local:4b", contextTokens: 8_192,
                                                                    endpoint: chosen)
        XCTAssertEqual(health, .notResponding("Ollama is not running at 127.0.0.1:11500."))
        assertAll(RecordingOllama.urls(token), goTo: 11_500)
    }
}
