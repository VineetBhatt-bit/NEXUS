// Copyright (c) 2026 Vineet Bhatt
//
// The model health check's requests and findings, and the engine's memory-aware route.
// Mocked: a scripted URLProtocol stands in for Ollama, so no service, model or network is involved.
// The inventory and `/api/show` replies it serves are the ones recorded from Ollama 0.34.2
// (`RecordedOllama`); the `/api/generate` replies and error bodies are hand-written.
import Foundation
import XCTest
@testable import NexusIntelligence

/// One scripted reply: a status and body, or a transport error.
private enum Scripted {
    case reply(Int, String)
    case failure(URLError.Code)
}

/// A request the stub received.
private struct Received {
    let method: String
    let url: URL
    let body: [String: Any]?
}

/// Serves each test's script, found by the `X-Test-Script` header its session adds, so tests cannot
/// see each other's requests.
private final class ScriptedOllama: URLProtocol {
    private struct Script {
        var replies: [String: Scripted]
        var received: [Received] = []
    }

    // `lock` guards `scripts`.
    private static let lock = NSLock()
    private static var scripts: [String: Script] = [:]

    static func session(_ replies: [String: Scripted]) -> (URLSession, String) {
        let token = UUID().uuidString
        lock.withLock {
            scripts[token] = Script(replies: replies)
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ScriptedOllama.self]
        configuration.httpAdditionalHeaders = ["X-Test-Script": token]
        return (URLSession(configuration: configuration), token)
    }

    static func received(_ token: String) -> [Received] {
        lock.withLock {
            scripts[token]?.received ?? []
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

    private static func body(of request: URLRequest) -> [String: Any]? {
        var data = request.httpBody
        if data == nil, let stream = request.httpBodyStream {
            var collected = Data()
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 4_096)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                guard count > 0 else {
                    break
                }
                collected.append(buffer, count: count)
            }
            stream.close()
            data = collected
        }
        guard let data, !data.isEmpty else {
            return nil
        }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    override func startLoading() {
        guard let url = request.url, let token = request.value(forHTTPHeaderField: "X-Test-Script") else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let received = Received(method: request.httpMethod ?? "GET", url: url, body: Self.body(of: request))
        let scripted: Scripted? = Self.lock.withLock {
            Self.scripts[token]?.received.append(received)
            return Self.scripts[token]?.replies[url.path]
        }
        switch scripted ?? .reply(404, "404 page not found") {
        case .failure(let code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        case .reply(let status, let text):
            let headers = ["Content-Type": "application/json"]
            guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1",
                                                 headerFields: headers) else {
                return
            }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(text.utf8))
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}
}

final class ModelHealthCheckTests: XCTestCase {
    private let coder = "qwen3-coder:30b"
    private let answered = #"{"model":"qwen3-coder:30b","response":"OK","done":true,"done_reason":"length","#
        + #""total_duration":1500000000,"load_duration":1200000000}"#

    /// The details the recorded `/api/show` reply gives.
    private var recordedDetails: ModelDetails {
        ModelDetails(fileSize: RecordedOllama.coderSize, parameterSize: "30.5B", parameterCount: 30_532_122_624,
                     quantization: "Q4_K_M", contextLength: 262_144, family: "qwen3moe",
                     capabilities: ["completion", "tools"])
    }

    /// Run a check of `model` against `replies`, and return its finding and the requests made.
    private func check(_ replies: [String: Scripted], model: String? = nil,
                       contextTokens: Int = 16_384) async -> (ModelHealth, [Received]) {
        let (session, token) = ScriptedOllama.session(replies)
        defer {
            ScriptedOllama.forget(token)
        }
        let health = await OllamaModelCheck(session: session).check(model: model ?? coder,
                                                                    contextTokens: contextTokens)
        return (health, ScriptedOllama.received(token))
    }

    private var recorded: [String: Scripted] {
        ["/api/tags": .reply(200, RecordedOllama.tags), "/api/show": .reply(200, RecordedOllama.show)]
    }

    private func with(_ path: String, _ reply: Scripted) -> [String: Scripted] {
        var replies = recorded
        replies[path] = reply
        return replies
    }

    // MARK: Findings

    func testAModelThatAnswersIsLoadable() async throws {
        let (health, received) = await check(with("/api/generate", .reply(200, answered)))
        XCTAssertEqual(health, .loadable(recordedDetails, seconds: 1.5))

        XCTAssertEqual(received.map(\.method), ["GET", "POST", "POST"])
        XCTAssertEqual(received.map(\.url.path), ["/api/tags", "/api/show", "/api/generate"])
        XCTAssertTrue(received.allSatisfy { $0.url.host == "127.0.0.1" && $0.url.port == 11434 },
                      "Only the local service may be contacted")
        XCTAssertEqual(received[1].body as? [String: String], ["model": coder])

        // The one-token request: the app's own prompt, never the user's text, and the window a
        // request would use, so the model it loads stays loaded for the next question.
        let generate = try XCTUnwrap(received[2].body)
        XCTAssertEqual(Set(generate.keys), ["model", "prompt", "stream", "keep_alive", "options"])
        XCTAssertEqual(generate["model"] as? String, coder)
        XCTAssertEqual(generate["prompt"] as? String, OllamaModelCheck.probePrompt)
        XCTAssertEqual(generate["stream"] as? Bool, false)
        XCTAssertEqual(generate["keep_alive"] as? String, "5m")
        XCTAssertEqual(generate["options"] as? [String: Int], ["num_predict": 1, "num_ctx": 16_384])
    }

    /// Hand-written inventory: a model whose own context is shorter than the window asked for.
    func testTheWindowIsCappedByTheModelsOwnContext() async throws {
        let tags = #"{"models":[{"name":"short:3b","size":2000000000,"#
            + #""details":{"format":"gguf","context_length":8192},"capabilities":["completion"]}]}"#
        let show = #"{"details":{"parameter_size":"3B","quantization_level":"Q8_0"}}"#
        let replies: [String: Scripted] = ["/api/tags": .reply(200, tags), "/api/show": .reply(200, show),
                                           "/api/generate": .reply(200, #"{"done":true}"#)]
        let (health, received) = await check(replies, model: "short:3b", contextTokens: 32_768)
        let details = ModelDetails(fileSize: 2_000_000_000, parameterSize: "3B", quantization: "Q8_0")
        XCTAssertEqual(health, .loadable(details, seconds: nil))
        let options = try XCTUnwrap(received.last?.body?["options"] as? [String: Int])
        XCTAssertEqual(options, ["num_predict": 1, "num_ctx": 8_192])
    }

    func testAModelTheInventoryDoesNotListIsNotInstalled() async {
        let (health, received) = await check(with("/api/generate", .reply(200, answered)), model: "gone:7b")
        XCTAssertEqual(health, .notInstalled)
        XCTAssertEqual(received.map(\.url.path), ["/api/tags"], "Nothing was asked about a missing model")
    }

    func testAStoppedOllamaIsNotResponding() async {
        let (health, received) = await check(["/api/tags": .failure(.cannotConnectToHost)])
        XCTAssertEqual(health, .notResponding("Ollama is not running at 127.0.0.1:11434."))
        XCTAssertEqual(received.count, 1)

        let (slow, _) = await check(["/api/tags": .failure(.timedOut)])
        XCTAssertEqual(slow, .notResponding("Ollama did not answer in time."))
        let (broken, _) = await check(["/api/tags": .reply(500, "")])
        XCTAssertEqual(broken, .notResponding("Ollama returned HTTP 500."))
        let (garbled, _) = await check(["/api/tags": .reply(200, "<html>")])
        XCTAssertEqual(garbled, .notResponding("Ollama's reply could not be read."))
        let (missing, _) = await check(["/api/tags": .reply(404, "404 page not found")])
        XCTAssertEqual(missing, .notResponding("Ollama returned HTTP 404."), "Not a missing model")
    }

    func testAModelThatCannotLoadIsInstalledWithOllamasReason() async {
        let memory = "model requires more system memory (19.1 GiB) than is available (12.3 GiB)"
        let (health, _) = await check(with("/api/generate", .reply(500, #"{"error":""# + memory + #""}"#)))
        XCTAssertEqual(health, .installed(recordedDetails, problem: "Ollama reported: " + memory))

        let (unfinished, _) = await check(with("/api/generate", .reply(200, #"{"done":false}"#)))
        XCTAssertEqual(unfinished, .installed(recordedDetails, problem: "Ollama stopped before the request was done."))
        let (slow, _) = await check(with("/api/generate", .failure(.timedOut)))
        XCTAssertEqual(slow, .installed(recordedDetails, problem: "Ollama did not answer in time."))
        let (status, _) = await check(with("/api/generate", .reply(502, "Bad Gateway")))
        XCTAssertEqual(status, .installed(recordedDetails, problem: "Ollama returned HTTP 502."))
        let (removed, _) = await check(with("/api/generate", .reply(404, #"{"error":"model not found"}"#)))
        XCTAssertEqual(removed, .notInstalled, "Removed after it was described")
    }

    /// Hand-written inventory: a model whose context is shorter than any window the app offers.
    func testAModelWithTooSmallAContextIsInstalledWithTheAppsReason() async {
        let tags = #"{"models":[{"name":"tiny:1b","size":10,"details":{"format":"gguf","context_length":512}}]}"#
        let replies: [String: Scripted] = ["/api/tags": .reply(200, tags),
                                           "/api/show": .reply(200, #"{"details":{}}"#),
                                           "/api/generate": .reply(200, #"{"done":true}"#)]
        let (health, received) = await check(replies, model: "tiny:1b")
        let reason = InferenceFailure.invalid("This model reports too small a context window for interview prompts.")
        XCTAssertEqual(health, .installed(ModelDetails(fileSize: 10), problem: reason.localizedDescription))
        XCTAssertEqual(received.map(\.url.path), ["/api/tags", "/api/show"], "The model was loaded anyway")
    }

    func testWhenTheModelCannotBeDescribedNothingIsLoaded() async {
        let (missing, received) = await check(with("/api/show", .reply(404, #"{"error":"model not found"}"#)))
        XCTAssertEqual(missing, .notInstalled, "Removed after the inventory was read")
        XCTAssertEqual(received.map(\.url.path), ["/api/tags", "/api/show"])

        let (broken, _) = await check(with("/api/show", .reply(500, "")))
        XCTAssertEqual(broken, .notResponding("Ollama returned HTTP 500."))
        let (garbled, _) = await check(with("/api/show", .reply(200, "{}")))
        XCTAssertEqual(garbled, .notResponding("Ollama's reply could not be read."))
        let (reported, _) = await check(with("/api/show", .reply(500, #"{"error":"llama runner\nexited"}"#)))
        XCTAssertEqual(reported, .notResponding("Ollama reported: llama runner exited"))
    }

    // MARK: Details only

    func testDetailsDescribeAnInstalledModelWithoutLoadingIt() async throws {
        let (session, token) = ScriptedOllama.session(with("/api/generate", .reply(200, answered)))
        defer {
            ScriptedOllama.forget(token)
        }
        let check = OllamaModelCheck(session: session)
        let details = try await check.details(of: coder)
        XCTAssertEqual(details, recordedDetails)
        do {
            _ = try await check.details(of: "gone:7b")
            XCTFail("A model the inventory does not list was described")
        } catch InferenceFailure.noLocalModel {
            // Expected.
        }
        XCTAssertFalse(ScriptedOllama.received(token).contains { $0.url.path == "/api/generate" })
    }

    func testReasonsForOtherFailures() {
        XCTAssertEqual(OllamaModelCheck.reason(URLError(.cancelled)), "The check was cancelled.")
        XCTAssertEqual(OllamaModelCheck.reason(URLError(.badServerResponse)),
                       "The connection to Ollama failed (\(URLError.Code.badServerResponse.rawValue)).")
        XCTAssertEqual(OllamaModelCheck.reason(InferenceFailure.oversized), "Ollama's reply could not be read.")
        XCTAssertEqual(OllamaModelCheck.reason(OllamaReplyFailure.notFound), "Ollama does not have the model.")
        XCTAssertEqual(OllamaModelCheck.reason(CocoaError(.fileNoSuchFile)), "The check failed.")
    }
}

/// The engine sends a local request to the model `LocalRouting` names with the configuration's
/// memory, so the app and the engine agree on a memory-aware choice (M3). Mocked: the same scripted
/// URLProtocol serves a hand-written inventory with realistic sizes.
final class MemoryAwareEngineRoutingTests: XCTestCase {
    private actor Labels {
        private(set) var values: [String] = []

        func append(_ event: InferenceEvent) {
            if case .route(let route) = event {
                values.append(route.label)
            }
        }
    }

    func testTheEngineRoutesADeepQuestionToTheLargestModelThatFits() async throws {
        let tags = #"{"models":["#
            + #"{"name":"large:70b","size":40000000000,"details":{"format":"gguf"},"capabilities":["completion"]},"#
            + #"{"name":"mid:14b","size":9000000000,"details":{"format":"gguf"},"capabilities":["completion"]},"#
            + #"{"name":"mini:1b","size":1000000000,"details":{"format":"gguf"},"capabilities":["completion"]}"#
            + #"]}"#
        let chat = #"{"done":true,"done_reason":"stop","message":{"content":"ok"}}"#
        let (session, token) = ScriptedOllama.session(["/api/tags": .reply(200, tags), "/api/chat": .reply(200, chat)])
        defer {
            ScriptedOllama.forget(token)
        }
        let engine = InferenceEngine(session: session)
        let request = InterviewRequest(question: "Design a cache")
        var configuration = InferenceConfiguration()
        configuration.cacheEnabled = false

        let labels = Labels()
        for gib in [24, 64] as [UInt64] {
            configuration.localMemory = MemoryBudget(physicalMemory: gib << 30)
            let models = try await engine.localModels()
            let named = try LocalRouting.model(for: request, in: models, preferred: "",
                                               memory: configuration.localMemory)
            try await engine.answer(request, configuration: configuration) { await labels.append($0) }
            let last = await labels.values.last
            XCTAssertEqual(last, "Ollama · " + named.name, "\(gib) GiB")
        }
        let values = await labels.values
        XCTAssertEqual(values, ["Ollama · mid:14b", "Ollama · large:70b"])
    }
}
