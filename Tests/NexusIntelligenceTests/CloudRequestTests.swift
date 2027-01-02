// Copyright (c) 2026 Vineet Bhatt
//
// Cloud requests through the real engine: retries with backoff (INT-8) and the cloud prompt
// budget (INFE-1). Mocked: a scripted URLProtocol stands in for Ollama and the cloud provider,
// nothing is sent anywhere, and the engine's waits between attempts are recorded instead of slept.
// These tests do not show that any real provider behaves this way.
import Foundation
import XCTest
@testable import NexusIntelligence

/// Answers each cloud request with the next scripted reply, and records every request.
private final class RetryProtocol: URLProtocol {
    enum Reply {
        case status(Int, headers: [String: String], body: String)
        case fail(URLError.Code)
        /// HTTP 200 with the start of a stream, then, once the test has seen its token, a lost connection.
        case streamThenFail(String, URLError.Code)
        /// HTTP 200, then a failure before any of the stream arrives.
        case acceptedThenFail(URLError.Code)
    }

    struct Sent {
        let host: String
        let path: String
        let body: Data
        let authorization: String?
    }

    private static let lock = NSLock()
    private static var replies: [Reply] = []
    private static var ollamaReachable = false
    private static var log: [Sent] = []
    /// Signalled by the test when the engine has passed on a token.
    private static var tokenSeen = DispatchSemaphore(value: 0)

    static func run(_ replies: [Reply], ollamaReachable: Bool = false) {
        lock.lock()
        self.replies = replies
        self.ollamaReachable = ollamaReachable
        log = []
        tokenSeen = DispatchSemaphore(value: 0)
        lock.unlock()
    }

    static func sawToken() {
        lock.lock()
        let seen = tokenSeen
        lock.unlock()
        seen.signal()
    }

    static var cloudRequests: [Sent] {
        lock.lock()
        defer { lock.unlock() }
        return log.filter { $0.host != "127.0.0.1" }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var body = request.httpBody ?? Data()
        if let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                guard count > 0 else {
                    break
                }
                body.append(buffer, count: count)
            }
            stream.close()
        }
        let host = request.url?.host ?? ""
        Self.lock.lock()
        Self.log.append(Sent(host: host, path: request.url?.path ?? "", body: body,
                             authorization: request.value(forHTTPHeaderField: "Authorization")))
        let reply: Reply
        if host == "127.0.0.1" {
            if Self.ollamaReachable && request.url?.path == "/api/tags" {
                reply = .status(200, headers: [:], body: CloudRequestTests.inventory)
            } else {
                reply = .fail(.cannotConnectToHost)
            }
        } else if Self.replies.isEmpty {
            reply = .status(500, headers: [:], body: "")
        } else {
            reply = Self.replies.removeFirst()
        }
        Self.lock.unlock()
        switch reply {
        case .fail(let code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        case .status(let status, let headers, let text):
            respond(status: status, headers: headers)
            client?.urlProtocol(self, didLoad: Data(text.utf8))
            client?.urlProtocolDidFinishLoading(self)
        case .streamThenFail(let text, let code):
            respond(status: 200, headers: [:])
            client?.urlProtocol(self, didLoad: Data(text.utf8))
            // Fail only after the token reached the test, so the failure comes after the first token
            // rather than racing it. The wait gives up after 5 s, and the test then fails.
            Self.lock.lock()
            let seen = Self.tokenSeen
            Self.lock.unlock()
            DispatchQueue.global().async { [self] in
                _ = seen.wait(timeout: .now() + 5)
                client?.urlProtocol(self, didFailWithError: URLError(code))
            }
        case .acceptedThenFail(let code):
            respond(status: 200, headers: [:])
            client?.urlProtocol(self, didFailWithError: URLError(code))
        }
    }

    private func respond(status: Int, headers: [String: String]) {
        var fields = headers
        fields["Content-Type"] = "text/event-stream"
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1",
                                       headerFields: fields)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    }

    override func stopLoading() {}
}

/// The waits the engine asked for between attempts.
private actor Waits {
    private(set) var seconds: [TimeInterval] = []
    private(set) var started = false

    func record(_ wait: TimeInterval) {
        seconds.append(wait)
        started = true
    }
}

private actor Events {
    var text = ""
    var routes: [InferenceRoute] = []

    func record(_ event: InferenceEvent) {
        switch event {
        case .token(let value):
            text += value
        case .route(let route):
            routes.append(route)
        }
    }
}

final class CloudRequestTests: XCTestCase {
    static let inventory = #"{"models":[{"name":"local:4b","size":12345,"details":{"format":"gguf"},"#
        + #""capabilities":["completion"]}]}"#
    private static let answer = "data: {\"choices\":[{\"delta\":{\"content\":\"Cloud answer.\"},"
        + "\"finish_reason\":\"stop\"}]}\r\n\r\ndata: [DONE]\r\n\r\n"
    private static let label = "fixture.invalid · fixture"
    /// Assembled, so a secret scanner does not read it as a key.
    private let fakeKey = "test-" + "credential"

    private func answered() -> RetryProtocol.Reply {
        .status(200, headers: [:], body: Self.answer)
    }

    private func refused(_ status: Int, retryAfter: String? = nil) -> RetryProtocol.Reply {
        .status(status, headers: retryAfter.map { ["Retry-After": $0] } ?? [:], body: #"{"error":"busy"}"#)
    }

    private func engine(_ replies: [RetryProtocol.Reply], ollamaReachable: Bool = false,
                        waits: Waits = Waits()) -> InferenceEngine {
        engine(replies, ollamaReachable: ollamaReachable) { await waits.record($0) }
    }

    private func engine(_ replies: [RetryProtocol.Reply], ollamaReachable: Bool = false,
                        pause: @escaping InferenceEngine.Pause) -> InferenceEngine {
        RetryProtocol.run(replies, ollamaReachable: ollamaReachable)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RetryProtocol.self]
        return InferenceEngine(session: URLSession(configuration: configuration), pause: pause)
    }

    private func cloud(_ mode: InferenceMode = .cloud) -> InferenceConfiguration {
        var configuration = InferenceConfiguration()
        configuration.mode = mode
        configuration.cloudConsent = true
        configuration.cloudEndpoint = "https://fixture.invalid/v1/chat/completions"
        configuration.cloudModel = "fixture"
        configuration.cloudAPIKey = fakeKey
        return configuration
    }

    private let question = InterviewRequest(question: "What is a heap?")

    /// The request's error, or nil when it was answered.
    private func failure(_ driver: InferenceEngine, _ request: InterviewRequest? = nil,
                         _ configuration: InferenceConfiguration? = nil, events: Events = Events()) async -> Error? {
        do {
            try await driver.answer(request ?? question, configuration: configuration ?? cloud()) {
                await events.record($0)
            }
            return nil
        } catch {
            return error
        }
    }

    private func assertRejected(_ error: Error?, _ status: Int, file: StaticString = #filePath, line: UInt = #line) {
        guard case .rejected(let code, _)? = error as? InferenceFailure else {
            return XCTFail("Expected HTTP \(status), got \(String(describing: error))", file: file, line: line)
        }
        XCTAssertEqual(code, status, file: file, line: line)
    }

    // MARK: Retries (INT-8)

    func testATransientRefusalIsRetriedWithBackoffUntilAnswered() async throws {
        let waits = Waits()
        let driver = engine([refused(503), refused(502), answered()], waits: waits)
        let events = Events()
        let error = await failure(driver, events: events)
        XCTAssertNil(error)
        let text = await events.text
        XCTAssertEqual(text, "Cloud answer.")
        let seconds = await waits.seconds
        XCTAssertEqual(seconds, [1, 2])
        let sent = RetryProtocol.cloudRequests
        XCTAssertEqual(sent.count, 3)
        XCTAssertEqual(Set(sent.map(\.body)).count, 1, "A retry changed what was sent")
        XCTAssertEqual(sent.map(\.authorization), Array(repeating: "Bearer " + fakeKey, count: 3))
        let routes = await events.routes
        XCTAssertEqual(routes, Array(repeating: InferenceRoute(label: Self.label, isLocal: false, sources: []),
                                     count: 3))
    }

    func testA429WaitsAsLongAsItsRetryAfterAsks() async throws {
        let waits = Waits()
        let driver = engine([refused(429, retryAfter: "4"), answered()], waits: waits)
        let error = await failure(driver)
        XCTAssertNil(error)
        let seconds = await waits.seconds
        XCTAssertEqual(seconds, [4])
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 2)
    }

    func testA429AskingForLongerThanTheCapIsNotRetried() async throws {
        let waits = Waits()
        let driver = engine([refused(429, retryAfter: "60"), answered()], waits: waits)
        assertRejected(await failure(driver), 429)
        let seconds = await waits.seconds
        XCTAssertEqual(seconds, [])
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 1)
    }

    func testALostConnectionBeforeAnyTextIsRetried() async throws {
        let waits = Waits()
        let driver = engine([.fail(.networkConnectionLost), answered()], waits: waits)
        let error = await failure(driver)
        XCTAssertNil(error)
        let seconds = await waits.seconds
        XCTAssertEqual(seconds, [1])
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 2)
    }

    func testOtherRefusalsAndNetworkErrorsAreNotRetried() async throws {
        for status in [400, 401, 403, 404, 408, 409, 413, 422, 500, 501] {
            let waits = Waits()
            let driver = engine([refused(status, retryAfter: "1"), answered()], waits: waits)
            assertRejected(await failure(driver), status)
            let seconds = await waits.seconds
            XCTAssertEqual(seconds, [], "HTTP \(status)")
            XCTAssertEqual(RetryProtocol.cloudRequests.count, 1, "HTTP \(status)")
        }
        for code in [URLError.Code.timedOut, .cannotConnectToHost, .secureConnectionFailed] {
            let driver = engine([.fail(code), answered()])
            let error = await failure(driver)
            XCTAssertEqual((error as? URLError)?.code, code)
            XCTAssertEqual(RetryProtocol.cloudRequests.count, 1, "\(code)")
        }
    }

    func testTheAttemptsAreBounded() async throws {
        let waits = Waits()
        let driver = engine([refused(503), refused(503), refused(504), answered()], waits: waits)
        assertRejected(await failure(driver), 504)
        let seconds = await waits.seconds
        XCTAssertEqual(seconds, [1, 2])
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 3)
    }

    func testNothingIsRetriedAfterTheFirstToken() async throws {
        let start = "data: {\"choices\":[{\"delta\":{\"content\":\"first\"}}]}\r\n\r\n"
        let waits = Waits()
        let driver = engine([.streamThenFail(start, .networkConnectionLost), answered()], waits: waits)
        let events = Events()
        var error: Error?
        do {
            try await driver.answer(question, configuration: cloud()) { event in
                await events.record(event)
                if case .token = event {
                    RetryProtocol.sawToken()
                }
            }
        } catch let failure {
            error = failure
        }
        XCTAssertEqual((error as? URLError)?.code, .networkConnectionLost)
        let text = await events.text
        XCTAssertEqual(text, "first", "The partial answer was lost or extended")
        let seconds = await waits.seconds
        XCTAssertEqual(seconds, [])
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 1)
    }

    // Regression (providers review, finding 3): a connection lost after the provider's 200 response
    // was retried, so a request the provider had accepted, and may bill, was sent again.
    func testALostConnectionAfterTheProviderAcceptedTheRequestIsNotRetried() async throws {
        let waits = Waits()
        let driver = engine([.acceptedThenFail(.networkConnectionLost), answered()], waits: waits)
        let events = Events()
        let error = await failure(driver, events: events)
        XCTAssertEqual((error as? URLError)?.code, .networkConnectionLost)
        let seconds = await waits.seconds
        XCTAssertEqual(seconds, [], "A request the provider accepted was retried")
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 1)
        let text = await events.text
        XCTAssertEqual(text, "")
    }

    func testCancellingDuringTheWaitSendsNoRetry() async throws {
        // The app cancels a running answer when cloud permission narrows (CRIT-1).
        let waits = Waits()
        let driver = engine([refused(503), answered()]) { seconds in
            await waits.record(seconds)
            try await Task.sleep(nanoseconds: 10_000_000_000)
        }
        let request = question
        let settings = cloud()
        let run = Task {
            try await driver.answer(request, configuration: settings) { _ in }
        }
        var started = false
        for _ in 0..<500 {
            started = await waits.started
            if started {
                break
            }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(started, "The engine never waited")
        run.cancel()
        let result = await run.result
        guard case .failure(let error) = result, error is CancellationError else {
            return XCTFail("Expected cancellation, got \(result)")
        }
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 1, "A retry was sent after cancellation")
    }

    func testACancellationTheWaitMissedStopsTheRetryBeforeItIsSent() async throws {
        let driver = engine([refused(503), answered()]) { _ in
            // The wait ends normally, but the task was cancelled while it ran.
            withUnsafeCurrentTask { $0?.cancel() }
        }
        let error = await failure(driver)
        XCTAssertTrue(error is CancellationError, "Expected cancellation, got \(String(describing: error))")
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 1, "A retry was sent after cancellation")
    }

    func testAHybridFallbackIsRetriedToo() async throws {
        let waits = Waits()
        let driver = engine([refused(503), answered()], waits: waits)
        let events = Events()
        let error = await failure(driver, question, cloud(.hybrid), events: events)
        XCTAssertNil(error)
        let text = await events.text
        XCTAssertEqual(text, "Cloud answer.")
        let seconds = await waits.seconds
        XCTAssertEqual(seconds, [1])
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 2)
    }

    // MARK: The cloud prompt budget (INFE-1)

    /// A question of about 9,000 estimated tokens: one per digit.
    private let longQuestion = InterviewRequest(question: String(repeating: "7", count: 9_000))

    private func assertOverBudget(_ error: Error?, available: Int, file: StaticString = #filePath,
                                  line: UInt = #line) {
        guard case .cloudContextExceeded(let needed, let room)? = error as? InferenceFailure else {
            return XCTFail("Expected the cloud budget refusal, got \(String(describing: error))", file: file,
                           line: line)
        }
        XCTAssertGreaterThan(needed, 9_000, file: file, line: line)
        XCTAssertEqual(room, available, file: file, line: line)
    }

    func testAnOverLongCloudQuestionIsRefusedBeforeAnythingIsSent() async throws {
        let driver = engine([answered()])
        let error = await failure(driver, longQuestion)
        assertOverBudget(error, available: 8_192 - 128)
        XCTAssertEqual(error?.localizedDescription.contains("cloud prompt budget"), true)
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 0, "An over-long prompt was sent")

        // A shared image takes its reserve from the budget.
        var withImage = cloud()
        withImage.cloudContext = [.image]
        var pictured = longQuestion
        pictured.image = Data([0xff, 0xd8, 0xff, 0x00])
        assertOverBudget(await failure(engine([answered()]), pictured, withImage), available: 8_192 - 128 - 1_024)
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 0)
    }

    func testALargerBudgetSendsTheSameQuestion() async throws {
        var larger = cloud()
        larger.cloudPromptTokens = 16_384
        let error = await failure(engine([answered()]), longQuestion, larger)
        XCTAssertNil(error)
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 1)
    }

    func testABudgetOutsideTheEnginesRangeIsRefusedBeforeSending() async throws {
        var tiny = cloud()
        tiny.cloudPromptTokens = 1_000
        let error = await failure(engine([answered()]), question, tiny)
        guard case .invalid(let message)? = error as? InferenceFailure else {
            return XCTFail("Expected a refused budget, got \(String(describing: error))")
        }
        XCTAssertTrue(message.contains("cloud prompt budget"))
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 0)
    }

    func testTheBudgetShortensTheTranscriptAndTheRouteSaysSo() async throws {
        var shared = cloud()
        shared.cloudContext = [.transcript]
        // The smallest budget the engine accepts, so a transcript within the 8,000-byte excerpt
        // must be shortened to fit: about 6,000 bytes of digits and symbols, one token each.
        shared.cloudPromptTokens = 4_096
        let lines = (0..<100).map { "System audio: \($0 * 1_000_003) + [\($0)] = {\($0 % 7)}; 0x\($0)FF;+-*/=" }
        let ask = "Answer the spoken question."
        let long = InterviewRequest(question: ask, transcript: lines.joined(separator: "\n"))
        let short = InterviewRequest(question: ask, transcript: "System audio: What is a heap?")
        for (request, expected) in [(long, Self.label + " · transcript shortened"), (short, Self.label)] {
            let events = Events()
            let error = await failure(engine([answered()]), request, shared, events: events)
            XCTAssertNil(error)
            let routes = await events.routes
            XCTAssertEqual(routes.map(\.label), [expected])
            let sent = try XCTUnwrap(RetryProtocol.cloudRequests.first)
            let body = try XCTUnwrap(JSONSerialization.jsonObject(with: sent.body) as? [String: Any])
            let messages = try XCTUnwrap(body["messages"] as? [[String: Any]])
            let tokens = messages.reduce(0) { $0 + TokenEstimate.tokens(in: $1["content"] as? String ?? "") }
            XCTAssertLessThanOrEqual(tokens, 4_096 - 128)
        }
    }

    func testAHybridFallbackOverTheCloudBudgetIsRefusedToo() async throws {
        var hybrid = cloud(.hybrid)
        hybrid.localContextTokens = 4_096
        hybrid.localOutputTokens = 2_048
        let driver = engine([answered()], ollamaReachable: true)
        assertOverBudget(await failure(driver, longQuestion, hybrid), available: 8_192 - 128)
        XCTAssertEqual(RetryProtocol.cloudRequests.count, 0)
    }
}
