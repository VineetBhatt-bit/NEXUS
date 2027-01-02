// Copyright (c) 2026 Vineet Bhatt
//
// Native cloud providers through the real engine (M5): Anthropic and Gemini requests take the same
// consent, sharing, budget, cache and retry path as Chat Completions. Mocked: a scripted URLProtocol
// stands in for Ollama and the providers, nothing is sent anywhere, and the engine's waits between
// attempts are recorded instead of slept. The scripted replies were written from the providers' API
// references. These tests do not show that any real provider behaves this way.
import Foundation
import XCTest
@testable import NexusIntelligence

/// Answers each cloud request with the next scripted reply, and records every request it saw.
private final class NativeProtocol: URLProtocol {
    struct Reply {
        let status: Int
        let headers: [String: String]
        let body: String
        /// Set for a redirect: the protocol tells the session the request was redirected here, with the
        /// same headers, as a server's 3xx with a Location would. The session's delegate decides.
        var redirect: URL?
    }

    struct Sent {
        let url: URL
        let headers: [String: String]
        let body: Data
    }

    private static let lock = NSLock()
    private static var replies: [Reply] = []
    private static var ollamaReachable = false
    private static var log: [Sent] = []

    static func run(_ replies: [Reply], ollamaReachable: Bool) {
        lock.lock()
        self.replies = replies
        self.ollamaReachable = ollamaReachable
        log = []
        lock.unlock()
    }

    static var cloudRequests: [Sent] {
        lock.lock()
        defer {
            lock.unlock()
        }
        return log.filter { $0.url.host != "127.0.0.1" }
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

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
        let url = request.url!
        Self.lock.lock()
        Self.log.append(Sent(url: url, headers: request.allHTTPHeaderFields ?? [:], body: body))
        var reply: Reply?
        if url.host == "127.0.0.1" {
            if Self.ollamaReachable && url.path == "/api/tags" {
                reply = Reply(status: 200, headers: [:], body: CloudRequestTests.inventory)
            }
        } else if !Self.replies.isEmpty {
            reply = Self.replies.removeFirst()
        } else {
            reply = Reply(status: 500, headers: [:], body: "")
        }
        Self.lock.unlock()
        guard let reply else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost))
            return
        }
        if let target = reply.redirect {
            let moved = HTTPURLResponse(url: url, statusCode: reply.status, httpVersion: "HTTP/1.1",
                                        headerFields: ["Location": target.absoluteString])!
            var onward = request
            onward.url = target
            client?.urlProtocol(self, wasRedirectedTo: onward, redirectResponse: moved)
            // Refused, the redirect's own response ends the request.
            client?.urlProtocol(self, didReceive: moved, cacheStoragePolicy: .notAllowed)
            client?.urlProtocolDidFinishLoading(self)
            return
        }
        var fields = reply.headers
        fields["Content-Type"] = "text/event-stream"
        let response = HTTPURLResponse(url: url, statusCode: reply.status, httpVersion: "HTTP/1.1",
                                       headerFields: fields)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

/// The waits the engine asked for between attempts.
private actor Waits {
    private(set) var seconds: [TimeInterval] = []

    func record(_ wait: TimeInterval) {
        seconds.append(wait)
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

final class NativeProviderRequestTests: XCTestCase {
    /// Assembled, so a secret scanner does not read it as a key.
    private let fakeKey = "test-" + "credential"
    private let anthropicEndpoint = "https://anthropic.fixture.invalid/v1/messages"
    private let geminiEndpoint = "https://gemini.fixture.invalid/v1beta"
    private let question = InterviewRequest(question: "What is a heap?")

    // MARK: Scripted replies, written from the API references

    private static func event(_ name: String, _ data: String) -> String {
        "event: \(name)\r\ndata: \(data)\r\n\r\n"
    }

    private static func anthropicStream(text: [String], stop: String) -> String {
        var stream = event("message_start", #"{"type":"message_start","message":{"id":"msg_fixture","#
                           + #""type":"message","role":"assistant","content":[],"model":"fixture","#
                           + #""stop_reason":null,"usage":{"input_tokens":25,"output_tokens":1}}}"#)
        stream += event("content_block_start", #"{"type":"content_block_start","index":0,"#
                        + #""content_block":{"type":"text","text":""}}"#)
        for piece in text {
            stream += event("content_block_delta", #"{"type":"content_block_delta","index":0,"#
                            + #""delta":{"type":"text_delta","text":"\#(piece)"}}"#)
        }
        stream += event("content_block_stop", #"{"type":"content_block_stop","index":0}"#)
        stream += event("message_delta", #"{"type":"message_delta","delta":{"stop_reason":"\#(stop)","#
                        + #""stop_sequence":null},"usage":{"output_tokens":15}}"#)
        stream += event("message_stop", #"{"type":"message_stop"}"#)
        return stream
    }

    private static func geminiStream(_ pieces: [String], finish: String) -> String {
        pieces.enumerated().map { index, piece in
            let reason = index == pieces.count - 1 ? #","finishReason":"\#(finish)""# : ""
            return #"data: {"candidates":[{"content":{"parts":[{"text":"\#(piece)"}],"role":"model"}"#
                + reason + #","index":0}]}"# + "\r\n\r\n"
        }.joined()
    }

    private func answered(_ kind: CloudProviderKind) -> NativeProtocol.Reply {
        let body = kind == .gemini
            ? Self.geminiStream(["Native ", "answer."], finish: "STOP")
            : Self.anthropicStream(text: ["Native ", "answer."], stop: "end_turn")
        return NativeProtocol.Reply(status: 200, headers: [:], body: body)
    }

    private static let refusal = #"{"type":"error","error":{"type":"overloaded_error","message":"busy"}}"#

    private func refused(_ status: Int, headers: [String: String] = [:]) -> NativeProtocol.Reply {
        NativeProtocol.Reply(status: status, headers: headers, body: Self.refusal)
    }

    /// The excerpt the failure message shows for `refused` (INT-7): the error's message.
    private var busy: ProviderErrorExcerpt? {
        ProviderErrorExcerpt(body: Data(Self.refusal.utf8))
    }

    private func streamed(_ body: String) -> NativeProtocol.Reply {
        NativeProtocol.Reply(status: 200, headers: [:], body: body)
    }

    // MARK: Driving the engine

    private func engine(_ replies: [NativeProtocol.Reply], ollamaReachable: Bool = false,
                        waits: Waits = Waits()) -> InferenceEngine {
        NativeProtocol.run(replies, ollamaReachable: ollamaReachable)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [NativeProtocol.self]
        return InferenceEngine(session: URLSession(configuration: configuration)) { await waits.record($0) }
    }

    private func settings(_ kind: CloudProviderKind, mode: InferenceMode = .cloud) -> InferenceConfiguration {
        var configuration = InferenceConfiguration()
        configuration.mode = mode
        configuration.cloudConsent = true
        configuration.cloudProvider = kind
        configuration.cloudEndpoint = kind == .gemini ? geminiEndpoint : anthropicEndpoint
        configuration.cloudModel = "fixture"
        configuration.cloudAPIKey = fakeKey
        return configuration
    }

    /// The request's error, or nil when it was answered.
    private func failure(_ driver: InferenceEngine, _ configuration: InferenceConfiguration,
                         _ request: InterviewRequest? = nil, events: Events = Events()) async -> Error? {
        do {
            try await driver.answer(request ?? question, configuration: configuration) {
                await events.record($0)
            }
            return nil
        } catch {
            return error
        }
    }

    private func assertFailure(_ error: Error?, _ expected: InferenceFailure, file: StaticString = #filePath,
                               line: UInt = #line) {
        guard let failure = error as? InferenceFailure else {
            return XCTFail("Expected \(expected), got \(String(describing: error))", file: file, line: line)
        }
        XCTAssertEqual(String(describing: failure), String(describing: expected), file: file, line: line)
    }

    // MARK: What goes on the wire

    func testAnAnthropicRequestCarriesItsHeadersAndTheAnswerStreams() async throws {
        let events = Events()
        let error = await failure(engine([answered(.anthropic)]), settings(.anthropic), events: events)
        XCTAssertNil(error)
        let text = await events.text
        XCTAssertEqual(text, "Native answer.")
        let routes = await events.routes
        XCTAssertEqual(routes, [InferenceRoute(label: "anthropic.fixture.invalid · fixture", isLocal: false,
                                               sources: [])])
        let sent = try XCTUnwrap(NativeProtocol.cloudRequests.first)
        XCTAssertEqual(NativeProtocol.cloudRequests.count, 1)
        XCTAssertEqual(sent.url.absoluteString, anthropicEndpoint)
        let headers = Dictionary(uniqueKeysWithValues: sent.headers.map { ($0.key.lowercased(), $0.value) })
        XCTAssertEqual(headers["x-api-key"], fakeKey)
        XCTAssertEqual(headers["anthropic-version"], "2026-10-21")
        XCTAssertEqual(headers["content-type"], "application/json")
        XCTAssertNil(headers["authorization"], "The key also went as a bearer credential")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: sent.body) as? [String: Any])
        XCTAssertEqual(body["model"] as? String, "fixture")
        XCTAssertEqual(body["max_tokens"] as? Int, 8_192)
        XCTAssertEqual(body["stream"] as? Bool, true)
        XCTAssertTrue((body["system"] as? String)?.hasPrefix("You are NEXUS AI") ?? false)
        XCTAssertEqual((body["messages"] as? [[String: Any]])?.map { $0["role"] as? String }, ["user"])
    }

    func testAGeminiRequestNamesTheModelInThePathAndTheKeyOnlyInAHeader() async throws {
        let events = Events()
        let error = await failure(engine([answered(.gemini)]), settings(.gemini), events: events)
        XCTAssertNil(error)
        let text = await events.text
        XCTAssertEqual(text, "Native answer.")
        let sent = try XCTUnwrap(NativeProtocol.cloudRequests.first)
        XCTAssertEqual(sent.url.absoluteString,
                       "https://gemini.fixture.invalid/v1beta/models/fixture:streamGenerateContent?alt=sse")
        XCTAssertFalse(sent.url.absoluteString.contains(fakeKey), "The key went in the URL")
        let headers = Dictionary(uniqueKeysWithValues: sent.headers.map { ($0.key.lowercased(), $0.value) })
        XCTAssertEqual(headers["x-goog-api-key"], fakeKey)
        XCTAssertNil(headers["authorization"])
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: sent.body) as? [String: Any])
        XCTAssertNotNil(body["systemInstruction"])
        XCTAssertEqual((body["contents"] as? [[String: Any]])?.count, 1)
    }

    func testAGeminiModelThatWouldChangeThePathIsRefusedBeforeSending() async throws {
        var configuration = settings(.gemini)
        configuration.cloudModel = "../files"
        let error = await failure(engine([answered(.gemini)]), configuration)
        guard case .invalid? = error as? InferenceFailure else {
            return XCTFail("Expected a refused model, got \(String(describing: error))")
        }
        XCTAssertEqual(NativeProtocol.cloudRequests.count, 0)
    }

    // MARK: Consent, sharing, endpoint and budget, before anything is sent

    func testWithoutConsentNothingIsSentToAnyNativeProvider() async throws {
        for kind in [CloudProviderKind.anthropic, .gemini] {
            for mode in [InferenceMode.cloud, .hybrid] {
                var configuration = settings(kind, mode: mode)
                configuration.cloudConsent = false
                let error = await failure(engine([answered(kind)]), configuration)
                if mode == .cloud {
                    assertFailure(error, .cloudDisabled)
                } else {
                    XCTAssertNotNil(error, "\(kind) \(mode)")
                }
                XCTAssertEqual(NativeProtocol.cloudRequests.count, 0, "\(kind) \(mode)")
            }
        }
    }

    func testAnUnsharedAttachmentIsRefusedForEveryNativeProvider() async throws {
        let attached = InterviewRequest(question: "Explain this", screen: "let total = 1")
        for kind in [CloudProviderKind.anthropic, .gemini] {
            let error = await failure(engine([answered(kind)]), settings(kind), attached)
            guard case .invalid(let message)? = error as? InferenceFailure else {
                return XCTFail("Expected a sharing refusal, got \(String(describing: error))")
            }
            XCTAssertTrue(message.contains("attached OCR text"), message)
            XCTAssertEqual(NativeProtocol.cloudRequests.count, 0, "\(kind)")
        }
    }

    func testAnEndpointWithAQueryOrPlainHTTPIsRefusedForEveryNativeProvider() async throws {
        for kind in [CloudProviderKind.anthropic, .gemini] {
            for endpoint in ["http://fixture.invalid/v1/messages", "https://fixture.invalid/v1beta?key=abc",
                             "https://fixture.invalid"] {
                var configuration = settings(kind)
                configuration.cloudEndpoint = endpoint
                assertFailure(await failure(engine([answered(kind)]), configuration), .invalidEndpoint)
                XCTAssertEqual(NativeProtocol.cloudRequests.count, 0, "\(kind) \(endpoint)")
            }
        }
    }

    func testAnOverLongQuestionIsRefusedByTheCloudBudgetForEveryNativeProvider() async throws {
        let long = InterviewRequest(question: String(repeating: "7", count: 9_000))
        for kind in [CloudProviderKind.anthropic, .gemini] {
            let error = await failure(engine([answered(kind)]), settings(kind), long)
            guard case .cloudContextExceeded? = error as? InferenceFailure else {
                return XCTFail("Expected the budget refusal, got \(String(describing: error))")
            }
            XCTAssertEqual(NativeProtocol.cloudRequests.count, 0, "\(kind)")
        }
    }

    // MARK: Retries

    func testAnAnthropicOverloadIsRetriedWithBackoff() async throws {
        let waits = Waits()
        let error = await failure(engine([refused(529), refused(529), answered(.anthropic)], waits: waits),
                                  settings(.anthropic))
        XCTAssertNil(error)
        let seconds = await waits.seconds
        XCTAssertEqual(seconds, [1, 2])
        let sent = NativeProtocol.cloudRequests
        XCTAssertEqual(sent.count, 3)
        XCTAssertEqual(Set(sent.map(\.body)).count, 1, "A retry changed what was sent")
    }

    func testAnAnthropicRateLimitWaitsForItsLowerCaseRetryAfter() async throws {
        let waits = Waits()
        let error = await failure(engine([refused(429, headers: ["retry-after": "4"]), answered(.anthropic)],
                                         waits: waits), settings(.anthropic))
        XCTAssertNil(error)
        let seconds = await waits.seconds
        XCTAssertEqual(seconds, [4])
        XCTAssertEqual(NativeProtocol.cloudRequests.count, 2)
    }

    func testAGeminiUnavailableIsRetriedAndARateLimitOverTheCapIsNot() async throws {
        let waits = Waits()
        let retried = await failure(engine([refused(503), answered(.gemini)], waits: waits), settings(.gemini))
        XCTAssertNil(retried)
        let seconds = await waits.seconds
        XCTAssertEqual(seconds, [1])
        let capped = await failure(engine([refused(429, headers: ["Retry-After": "60"]), answered(.gemini)]),
                                   settings(.gemini))
        assertFailure(capped, .rejected(429, excerpt: busy))
        XCTAssertEqual(busy?.text, "busy")
        XCTAssertEqual(NativeProtocol.cloudRequests.count, 1)
    }

    func testClientErrorsAndServerErrorsAreNotRetried() async throws {
        for kind in [CloudProviderKind.anthropic, .gemini] {
            for status in [400, 401, 403, 404, 500] {
                let waits = Waits()
                let error = await failure(engine([refused(status, headers: ["retry-after": "1"]), answered(kind)],
                                                 waits: waits), settings(kind))
                assertFailure(error, .rejected(status, excerpt: busy))
                let seconds = await waits.seconds
                XCTAssertEqual(seconds, [], "\(kind) HTTP \(status)")
                XCTAssertEqual(NativeProtocol.cloudRequests.count, 1, "\(kind) HTTP \(status)")
            }
        }
    }

    func testAnErrorEventAfterTheProviderAcceptedIsNotRetried() async throws {
        let overloaded = Self.event("error", #"{"type":"error","error":{"type":"overloaded_error","#
                                    + #""message":"Overloaded"}}"#)
        let waits = Waits()
        let error = await failure(engine([streamed(overloaded), answered(.anthropic)], waits: waits),
                                  settings(.anthropic))
        assertFailure(error, .providerError)
        let seconds = await waits.seconds
        XCTAssertEqual(seconds, [], "A request the provider accepted was retried")
        XCTAssertEqual(NativeProtocol.cloudRequests.count, 1)
    }

    func testWithdrawingConsentDuringTheWaitSendsNoRetry() async throws {
        // The app cancels a running answer when cloud permission narrows (CRIT-1).
        NativeProtocol.run([refused(529), answered(.anthropic)], ollamaReachable: false)
        let session = URLSessionConfiguration.ephemeral
        session.protocolClasses = [NativeProtocol.self]
        let driver = InferenceEngine(session: URLSession(configuration: session)) { _ in
            withUnsafeCurrentTask { $0?.cancel() }
        }
        let error = await failure(driver, settings(.anthropic))
        XCTAssertTrue(error is CancellationError, "Expected cancellation, got \(String(describing: error))")
        XCTAssertEqual(NativeProtocol.cloudRequests.count, 1, "A retry was sent after cancellation")
    }

    // MARK: Ends the user must hear about

    func testAnAnthropicRefusalIsReportedNotShownAsAnAnswerEnd() async throws {
        let events = Events()
        let refusal = streamed(Self.anthropicStream(text: ["I can"], stop: "refusal"))
        let error = await failure(engine([refusal, answered(.anthropic)]), settings(.anthropic), events: events)
        assertFailure(error, .cloudRefused)
        let text = await events.text
        XCTAssertEqual(text, "I can", "The partial text was lost or extended")
        XCTAssertEqual(NativeProtocol.cloudRequests.count, 1, "A refusal was retried")
    }

    func testAnAnthropicMaxTokensStopIsReportedAndNotCached() async throws {
        let cut = streamed(Self.anthropicStream(text: ["A heap is"], stop: "max_tokens"))
        let driver = engine([cut, answered(.anthropic)])
        assertFailure(await failure(driver, settings(.anthropic)), .cloudAnswerLimitReached)
        // The same request again goes to the provider: a cut answer never enters the cache.
        let events = Events()
        let again = await failure(driver, settings(.anthropic), events: events)
        XCTAssertNil(again)
        let text = await events.text
        XCTAssertEqual(text, "Native answer.")
        XCTAssertEqual(NativeProtocol.cloudRequests.count, 2)
    }

    func testGeminiBlockedAndLengthLimitedAnswersAreReported() async throws {
        let blocked = streamed(#"data: {"promptFeedback":{"blockReason":"SAFETY"}}"# + "\r\n\r\n")
        assertFailure(await failure(engine([blocked]), settings(.gemini)), .cloudRefused)
        let events = Events()
        let cut = streamed(Self.geminiStream(["A heap ", "is a"], finish: "MAX_TOKENS"))
        assertFailure(await failure(engine([cut]), settings(.gemini), events: events), .cloudAnswerLimitReached)
        let text = await events.text
        XCTAssertEqual(text, "A heap is a", "The last chunk's text was not shown before the report")
        let closed = streamed(#"data: {"candidates":[{"content":{"parts":[{"text":"Part"}]},"index":0}]}"#
                              + "\r\n\r\n")
        assertFailure(await failure(engine([closed]), settings(.gemini)), .incomplete)
    }

    func testANativeStreamWhoseLastEventHasNoBlankLineStillFinishes() async throws {
        // Swift reads "\r\n" as one character, so two characters are the final blank line.
        let unterminated = [
            String(Self.anthropicStream(text: ["Native ", "answer."], stop: "end_turn").dropLast(2)),
            String(Self.geminiStream(["Native ", "answer."], finish: "STOP").dropLast(2)),
        ]
        XCTAssertTrue(unterminated.allSatisfy { $0.hasSuffix("}") }, "Control: the streams end inside an event")
        for (kind, body) in zip([CloudProviderKind.anthropic, .gemini], unterminated) {
            let events = Events()
            let error = await failure(engine([streamed(body)]), settings(kind), events: events)
            XCTAssertNil(error, "\(kind): the last event was lost without its blank line")
            let text = await events.text
            XCTAssertEqual(text, "Native answer.", "\(kind)")
        }
    }

    // MARK: The cache and the hybrid fallback

    func testAnAnsweredNativeRequestIsCachedLikeAnyOther() async throws {
        let driver = engine([answered(.anthropic), answered(.anthropic)])
        let first = await failure(driver, settings(.anthropic))
        XCTAssertNil(first)
        let events = Events()
        let second = await failure(driver, settings(.anthropic), events: events)
        XCTAssertNil(second)
        let routes = await events.routes
        XCTAssertEqual(routes.map(\.label), ["anthropic.fixture.invalid · fixture · cached"])
        XCTAssertEqual(NativeProtocol.cloudRequests.count, 1)
        // Another kind to the same place is another request.
        var gemini = settings(.gemini)
        gemini.cloudEndpoint = "https://anthropic.fixture.invalid/v1beta"
        NativeProtocol.run([answered(.gemini)], ollamaReachable: false)
        let other = await failure(driver, gemini)
        XCTAssertNil(other)
        XCTAssertEqual(NativeProtocol.cloudRequests.count, 1)
    }

    /// Regression (native-providers review, test gap): the cache key holds the endpoint and a digest of
    /// the key, so for a native kind the same body sent to another endpoint, or with another key, is a new
    /// request, never another place's or another key's cached answer.
    func testTheCacheKeyDiffersByEndpointAndByKeyForANativeKind() async throws {
        for kind in [CloudProviderKind.anthropic, .gemini] {
            let driver = engine([answered(kind), answered(kind), answered(kind)])
            var first = settings(kind)
            let answeredFirst = await failure(driver, first)
            XCTAssertNil(answeredFirst)
            var otherPlace = first
            otherPlace.cloudEndpoint = kind == .gemini ? "https://other.fixture.invalid/v1beta"
                : "https://other.fixture.invalid/v1/messages"
            let answeredElsewhere = await failure(driver, otherPlace)
            XCTAssertNil(answeredElsewhere)
            first.cloudAPIKey = fakeKey + "-2"
            let answeredWithAnotherKey = await failure(driver, first)
            XCTAssertNil(answeredWithAnotherKey)
            XCTAssertEqual(NativeProtocol.cloudRequests.count, 3, "\(kind): a cached answer was reused")
            XCTAssertEqual(Set(NativeProtocol.cloudRequests.compactMap(\.url.host)).count, 2)
            // Control: the same endpoint and key again come from the cache.
            let events = Events()
            let again = await failure(driver, first, events: events)
            XCTAssertNil(again)
            XCTAssertEqual(NativeProtocol.cloudRequests.count, 3, "\(kind)")
            let routes = await events.routes
            XCTAssertTrue(routes.last?.label.hasSuffix(" · cached") ?? false, "\(kind): \(routes)")
        }
    }

    /// Regression (native-providers review, test gap): an Anthropic or Gemini stream with one event over
    /// 256 KB, or an answer over 160,000 bytes, ends in `.oversized`, with nothing retried.
    func testAnOversizedNativeEventOrAnswerEndsInOversized() async throws {
        let huge = String(repeating: "a", count: 300_000)
        let piece = String(repeating: "b", count: 20_000)
        let replies: [(CloudProviderKind, String, String)] = [
            (.anthropic, Self.anthropicStream(text: [huge], stop: "end_turn"), "event"),
            (.gemini, Self.geminiStream([huge], finish: "STOP"), "event"),
            (.anthropic, Self.anthropicStream(text: Array(repeating: piece, count: 9), stop: "end_turn"), "answer"),
            (.gemini, Self.geminiStream(Array(repeating: piece, count: 9), finish: "STOP"), "answer"),
        ]
        for (kind, body, what) in replies {
            let events = Events()
            let error = await failure(engine([streamed(body), answered(kind)]), settings(kind), events: events)
            assertFailure(error, .oversized)
            XCTAssertEqual(NativeProtocol.cloudRequests.count, 1, "\(kind) \(what): it was retried")
            let text = await events.text
            XCTAssertLessThanOrEqual(text.utf8.count, 160_000, "\(kind) \(what)")
        }
    }

    /// Regression (native-providers review, test gap): a 3xx from a native provider is not followed, so
    /// the key header never goes to the address it names. The session is built with the engine's own
    /// `NoRedirect` delegate, as `InferenceEngine.makeSession` builds it.
    func testANativeRedirectIsRefusedAndTheKeyIsNotSentOnward() async throws {
        let elsewhere = try XCTUnwrap(URL(string: "https://elsewhere.fixture.invalid/collect"))
        let moved = NativeProtocol.Reply(status: 307, headers: [:], body: "", redirect: elsewhere)
        for kind in [CloudProviderKind.anthropic, .gemini] {
            NativeProtocol.run([moved, answered(kind)], ollamaReachable: false)
            let configuration = URLSessionConfiguration.ephemeral
            configuration.protocolClasses = [NativeProtocol.self]
            let session = URLSession(configuration: configuration, delegate: NoRedirect(), delegateQueue: nil)
            let error = await failure(InferenceEngine(session: session) { _ in }, settings(kind))
            assertFailure(error, .rejected(307))
            XCTAssertEqual(NativeProtocol.cloudRequests.map(\.url.host), [kind == .gemini ? "gemini.fixture.invalid"
                : "anthropic.fixture.invalid"], "\(kind): the redirect was followed or retried")

            // Control: a session that follows redirects sends the key on, so the harness sees a leak.
            NativeProtocol.run([moved, answered(kind)], ollamaReachable: false)
            let following = URLSession(configuration: configuration)
            _ = await failure(InferenceEngine(session: following) { _ in }, settings(kind))
            let onward = NativeProtocol.cloudRequests.first { $0.url.host == "elsewhere.fixture.invalid" }
            let sent = (onward?.headers ?? [:]).map { ($0.key.lowercased(), $0.value) }
            let headers = Dictionary(sent, uniquingKeysWith: { first, _ in first })
            XCTAssertEqual(headers[kind == .gemini ? "x-goog-api-key" : "x-api-key"], fakeKey,
                           "Control: \(kind) without NoRedirect did not follow the redirect")
        }
    }

    func testAHybridFallbackGoesToTheNativeProviderWithTheSameChecks() async throws {
        let events = Events()
        let error = await failure(engine([refused(529), answered(.anthropic)]), settings(.anthropic, mode: .hybrid),
                                  events: events)
        XCTAssertNil(error)
        let text = await events.text
        XCTAssertEqual(text, "Native answer.")
        XCTAssertEqual(NativeProtocol.cloudRequests.count, 2)
    }
}
