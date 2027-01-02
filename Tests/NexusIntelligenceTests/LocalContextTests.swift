// Copyright (c) 2026 Vineet Bhatt
//
// Local context window tests (INFE-1). Mocked: a scripted URLProtocol stands in for Ollama
// and the cloud provider, and nothing is sent anywhere. The token counts in `fixtures` were
// recorded from qwen3-coder:30b (Q4_K_M) through Ollama 0.34.2 on 2026-11-30, with the
// chat template's tokens removed. This test does not contact Ollama.
import Foundation
import XCTest
@testable import NexusIntelligence

/// Answers each request from the current test's script and records what was sent.
private final class ScriptedProtocol: URLProtocol {
    struct Reply {
        let status: Int
        let type: String
        let body: String
        /// When set, the request fails with this error instead of answering.
        var failure: URLError.Code? = nil
    }

    private static let lock = NSLock()
    private static var script: (URLRequest) -> Reply = { _ in Reply(status: 500, type: "text/plain", body: "") }
    private static var log: [(host: String, path: String, body: Data)] = []

    static func run(_ script: @escaping (URLRequest) -> Reply) {
        lock.lock()
        self.script = script
        log = []
        lock.unlock()
    }

    static var requests: [(host: String, path: String, body: Data)] {
        lock.lock()
        defer { lock.unlock() }
        return log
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
                guard count > 0 else { break }
                body.append(buffer, count: count)
            }
            stream.close()
        }
        Self.lock.lock()
        Self.log.append((host: request.url?.host ?? "", path: request.url?.path ?? "", body: body))
        let reply = Self.script(request)
        Self.lock.unlock()
        if let failure = reply.failure {
            client?.urlProtocol(self, didFailWithError: URLError(failure))
            return
        }
        let response = HTTPURLResponse(url: request.url!, statusCode: reply.status, httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": reply.type])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private actor Answer {
    var text = ""
    var route = ""
    func record(_ event: InferenceEvent) {
        switch event {
        case .token(let value): text += value
        case .route(let value): route = value.label
        }
    }
}

final class LocalContextTests: XCTestCase {
    private struct Fixture {
        let name: String
        let bytes: Int
        let tokens: Int
        let text: String
    }

    private static let fixtures = [
        Fixture(name: "prose", bytes: 278, tokens: 53,
                text: "Given an array of meeting time intervals, return the minimum number of conference ro"
                + "oms required. Two meetings that touch at a boundary do not overlap. Explain the appr"
                + "oach, then state the time and space complexity, and list the edge cases an interview"
                + "er is likely to ask about."),
        Fixture(name: "code", bytes: 315, tokens: 78,
                text: "def min_rooms(intervals):\n    if not intervals:\n        return 0\n    intervals.so"
                + "rt(key=lambda pair: pair[0])\n    rooms = []\n    for start, end in intervals:\n    "
                + "    if rooms and rooms[0] <= start:\n            heapq.heapreplace(rooms, end)\n    "
                + "    else:\n            heapq.heappush(rooms, end)\n    return len(rooms)\n"),
        Fixture(name: "numbers", bytes: 104, tokens: 83,
                text: "Input: nums = [2, 7, 11, 15, 1048576, 31337, 65535, 9001, 42, 0, -17, 3.14159], targ"
                + "et = 1000003, k = 37"),
        Fixture(name: "hindi", bytes: 217, tokens: 76,
                text: "आपको बैठकों के समय अंतराल की एक सूची दी गई है। कम से कम कितने कमरों की आवश्यकता होगी"
                + "?"),
        Fixture(name: "chinese", bytes: 114, tokens: 21,
                text: "给定一个会议时间区间数组，返回所需的最少会议室数量。请说明时间和空间复杂度。"),
        Fixture(name: "symbols", bytes: 116, tokens: 45,
                text: "template<typename T> auto f(T&& x) -> decltype(x->g()) { return (*p)[i] <<= ~m & 0xF"
                + "F | n ^ 3; } // a != b && c >= d"),
        Fixture(name: "escaped", bytes: 73, tokens: 25,
                text: "{\"question\":\"path = \\\"C:\\\\Users\\\\dev\\\\main.py\\\"\\nprint(\\\"done\\\")\\"
                + "t# tab\"}"),
        // Measured as 482 tokens with a one-letter system prompt; 14 of those are the chat
        // template and that prompt.
        Fixture(name: "camelCase", bytes: 2_889, tokens: 468,
                text: String(repeating: "let fetchUserProfileWithIdentifier = try await profileRepository"
                             + ".loadCachedUserProfile(forAccountIdentifier: accountID, includeDeactivatedAccounts: "
                             + "false)\nfunc applicationDidFinishLaunchingWithOptions(_ application: UIApplication) "
                             + "-> Bool { NSLayoutConstraint.activateConstraintsForHorizontalSizeClass(traitCollection"
                             + ") }\n", count: 9)),
    ]

    /// Ollama 0.34.2's exact reply to a 2,028-token prompt in a 1,024-token window with
    /// `truncate: false`.
    private static let refusalBody = #"{"error":"{\"error\":{\"code\":400,\"message\":\"request (2028 tokens) "#
        + #"exceeds the available context size (1024 tokens), try increasing it\",\"type\":"#
        + #"\"exceed_context_size_error\",\"n_prompt_tokens\":2028,\"n_ctx\":1024}}"}"#

    private static let inventory = #"{"models":[{"name":"local:4b","size":12345,"details":{"format":"gguf"},"#
        + #""capabilities":["completion"]}]}"#
    private static let localStream = #"{"done":true,"done_reason":"stop","message":{"content":"Local answer."}}"#
    private static let cloudStream = "data: {\"choices\":[{\"delta\":{\"content\":\"Cloud answer.\"},"
        + "\"finish_reason\":\"stop\"}]}\r\n\r\ndata: [DONE]\r\n\r\n"

    /// Ollama on loopback answers `chat` for `/api/chat`; the cloud provider answers normally.
    private func engine(chat: ScriptedProtocol.Reply) -> InferenceEngine {
        engine(chats: [chat])
    }

    /// The nth chat request gets the nth reply, and later ones the last.
    private func engine(chats: [ScriptedProtocol.Reply]) -> InferenceEngine {
        var chatCount = 0
        ScriptedProtocol.run { request in
            switch (request.url?.host, request.url?.path) {
            case ("127.0.0.1", "/api/tags"):
                return .init(status: 200, type: "application/json", body: Self.inventory)
            case ("127.0.0.1", "/api/chat"):
                chatCount += 1
                return chats[min(chatCount, chats.count) - 1]
            case ("127.0.0.1", "/api/generate"):
                return .init(status: 200, type: "application/json", body: #"{"done":true,"done_reason":"load"}"#)
            default:
                return .init(status: 200, type: "text/event-stream", body: Self.cloudStream)
            }
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ScriptedProtocol.self]
        return InferenceEngine(session: URLSession(configuration: configuration))
    }

    private let heap = InterviewRequest(question: "What is a heap?")
    private let defaults = InferenceConfiguration()

    private var refusal: ScriptedProtocol.Reply {
        .init(status: 400, type: "application/json", body: Self.refusalBody)
    }

    private var cloudRequests: Int {
        ScriptedProtocol.requests.filter { $0.host != "127.0.0.1" }.count
    }

    private func hybrid() -> InferenceConfiguration {
        var configuration = InferenceConfiguration()
        configuration.mode = .hybrid
        configuration.cloudConsent = true
        configuration.cloudModel = "fixture"
        configuration.cloudEndpoint = "https://fixture.invalid/v1/chat/completions"
        return configuration
    }

    private func englishProblem(bytes: Int) -> String {
        let sentence = "Given an array of meeting intervals, return the minimum number of rooms so that no two "
            + "meetings overlap, and explain the approach. "
        return String(String(repeating: sentence, count: bytes / sentence.utf8.count + 1).prefix(bytes))
    }

    // MARK: Estimate

    func testEstimateCoversMeasuredCountsAndIsFarLessStrictThanBytes() throws {
        for fixture in Self.fixtures {
            XCTAssertEqual(fixture.text.utf8.count, fixture.bytes, "\(fixture.name) is not the text that was measured")
            let estimate = TokenEstimate.tokens(in: fixture.text)
            XCTAssertGreaterThanOrEqual(estimate, fixture.tokens, "\(fixture.name) is under-counted")
            XCTAssertLessThanOrEqual(estimate, fixture.bytes, "\(fixture.name) is stricter than one token per byte")
        }
        // INFE-1: English and code must not be counted at one token per byte.
        for fixture in Self.fixtures where ["prose", "code"].contains(fixture.name) {
            XCTAssertLessThanOrEqual(TokenEstimate.tokens(in: fixture.text) * 2, fixture.bytes, fixture.name)
        }
        let camelCase = try XCTUnwrap(Self.fixtures.first { $0.name == "camelCase" })
        XCTAssertLessThanOrEqual(TokenEstimate.tokens(in: camelCase.text) * 3, camelCase.bytes * 2,
                                 "camelCase code is counted almost one token per byte")
    }

    func testEstimateRules() {
        XCTAssertEqual(TokenEstimate.tokens(in: ""), 0)
        XCTAssertEqual(TokenEstimate.tokens(in: "1048576"), 7, "Each digit is a token")
        XCTAssertEqual(TokenEstimate.tokens(in: "the queue"), 3, "A space joins the next word")
        XCTAssertEqual(TokenEstimate.tokens(in: "fetchUserProfile"), 7, "camelCase is counted word by word")
        XCTAssertEqual(TokenEstimate.tokens(in: "HTTPServer"), 4, "An acronym before a word is its own word")
        XCTAssertEqual(TokenEstimate.tokens(in: "aBcDeF"), 6, "Mixed case with short words costs one per letter")
        XCTAssertEqual(TokenEstimate.tokens(in: "HTTP"), 2, "A short acronym is word-like")
        XCTAssertEqual(TokenEstimate.tokens(in: String(repeating: "a", count: 17)), 17, "A long run is not word-like")
        XCTAssertEqual(TokenEstimate.tokens(in: "हि"), 6, "Non-ASCII costs its UTF-8 length")
        XCTAssertEqual(TokenEstimate.tokens(in: "        x"), 3, "Indentation costs one token per four spaces")
        XCTAssertEqual(TokenEstimate.tokens(in: "a = 1"), 5, "Spaces before a symbol or digit cost a token")
        XCTAssertEqual(TokenEstimate.tokens(in: "a\n\tb"), 4)
    }

    // MARK: Budget

    func testDefaultWindowAcceptsOrdinaryQuestions() throws {
        let configuration = InferenceConfiguration()
        XCTAssertEqual(configuration.localContextTokens, 16_384)
        XCTAssertEqual(configuration.localOutputTokens, 4_096)
        let model = LocalModel(name: "m", size: 1, supportsVision: false)
        let budget = try LocalBudget(model: model, requestedContext: configuration.localContextTokens,
                                     requestedOutput: configuration.localOutputTokens, image: false)
        XCTAssertEqual(budget.inputTokens, 16_384 - 4_096 - 128)
        // The 2,070-byte problem INFE-1 rejected, even in Codex's 4,096-token window, and a
        // 12 KB problem in the default window.
        let smallWindow = try LocalBudget(model: model, requestedContext: 4_096, requestedOutput: 1_024, image: false)
        for (bytes, window) in [(2_070, smallWindow), (2_070, budget), (12_000, budget)] {
            let request = InterviewRequest(question: englishProblem(bytes: bytes), mode: .algorithms)
            XCTAssertNoThrow(try Prompt.messages(request, cloudScope: nil, tokenBudget: window.inputTokens),
                             "A \(bytes)-byte problem was rejected in a \(window.context)-token window")
        }
    }

    func testOversizedQuestionReportsItsSizeAndTheRoomLeft() throws {
        let model = LocalModel(name: "m", size: 1, supportsVision: false)
        let budget = try LocalBudget(model: model, requestedContext: 4_096, requestedOutput: 1_024, image: false)
        let digits = String(repeating: "1234567890", count: 400)
        let request = InterviewRequest(question: digits)
        XCTAssertThrowsError(try Prompt.messages(request, cloudScope: nil, tokenBudget: budget.inputTokens)) { error in
            guard case InferenceFailure.contextExceeded(let needed, let available) = error else {
                return XCTFail("Expected contextExceeded, got \(error)")
            }
            XCTAssertEqual(available, budget.inputTokens)
            XCTAssertGreaterThan(needed, 4_000)
            let message = error.localizedDescription
            XCTAssertTrue(message.contains(needed.formatted()) && message.contains(available.formatted()), message)
            XCTAssertTrue(message.contains("in Models"), message)
        }
    }

    // MARK: Ollama

    func testLocalRequestAsksOllamaToRefuseRatherThanTruncate() async throws {
        let driver = engine(chat: .init(status: 200, type: "application/x-ndjson", body: Self.localStream))
        let answer = Answer()
        try await driver.answer(heap, configuration: defaults) {
            await answer.record($0)
        }
        let text = await answer.text
        XCTAssertEqual(text, "Local answer.")
        let chat = try XCTUnwrap(ScriptedProtocol.requests.first { $0.path == "/api/chat" })
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: chat.body) as? [String: Any])
        XCTAssertEqual(body["truncate"] as? Bool, false, "Ollama may silently drop the system instructions")
        XCTAssertEqual(body["shift"] as? Bool, false, "Ollama may discard the start of the context mid-answer")
        let options = try XCTUnwrap(body["options"] as? [String: Any])
        XCTAssertEqual(options["num_ctx"] as? Int, 16_384)
        XCTAssertEqual(options["num_predict"] as? Int, 4_096)
    }

    func testAShortenedTranscriptIsNamedInTheRouteLabel() async throws {
        var small = defaults
        small.localContextTokens = 4_096
        small.localOutputTokens = 2_048
        // Under 8,000 bytes, so the shortening is the window's doing, not the excerpt's.
        let lines = (0..<120).map { "System audio: line \($0) talks about queues, stacks and hash maps." }
        let ask = "Answer the spoken question."
        let long = InterviewRequest(question: ask, transcript: lines.joined(separator: "\n"))
        let short = InterviewRequest(question: ask, transcript: "System audio: What is a heap?")
        let cases = [(long, "Ollama · local:4b · transcript shortened"), (short, "Ollama · local:4b")]
        for (request, expected) in cases {
            let driver = engine(chat: .init(status: 200, type: "application/x-ndjson", body: Self.localStream))
            let answer = Answer()
            try await driver.answer(request, configuration: small) {
                await answer.record($0)
            }
            let route = await answer.route
            XCTAssertEqual(route, expected)
        }
    }

    func testARetriedLocalRequestKeepsTheShortenedTranscriptLabel() async throws {
        var small = defaults
        small.localContextTokens = 4_096
        small.localOutputTokens = 2_048
        let lines = (0..<120).map { "System audio: line \($0) talks about queues, stacks and hash maps." }
        let request = InterviewRequest(question: "Answer the spoken question.",
                                       transcript: lines.joined(separator: "\n"))
        let lost = ScriptedProtocol.Reply(status: 200, type: "text/plain", body: "", failure: .networkConnectionLost)
        let answered = ScriptedProtocol.Reply(status: 200, type: "application/x-ndjson", body: Self.localStream)
        let driver = engine(chats: [lost, answered])
        let answer = Answer()
        try await driver.answer(request, configuration: small) {
            await answer.record($0)
        }
        XCTAssertEqual(ScriptedProtocol.requests.filter { $0.path == "/api/chat" }.count, 2, "Control: one retry")
        let text = await answer.text
        XCTAssertEqual(text, "Local answer.")
        let route = await answer.route
        XCTAssertEqual(route, "Ollama · local:4b · transcript shortened")
    }

    func testACloudRequestCarriesTheSpokenQuestionInItsOwnField() async throws {
        var cloud = hybrid()
        cloud.mode = .cloud
        cloud.cloudContext = [.transcript]
        let spoken = InterviewRequest(question: "Answer the spoken question.", spokenQuestion: "What is a heap?")
        let driver = engine(chat: .init(status: 200, type: "application/x-ndjson", body: Self.localStream))
        try await driver.answer(spoken, configuration: cloud) { _ in }
        let sent = ScriptedProtocol.requests.filter { $0.host != "127.0.0.1" }
        XCTAssertEqual(sent.count, 1)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(sent.first).body) as? [String: Any])
        let messages = try XCTUnwrap(body["messages"] as? [[String: Any]])
        let user = try XCTUnwrap(messages.last?["content"] as? String)
        let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(user.utf8)) as? [String: Any])
        XCTAssertEqual(payload["question"] as? String, "Answer the spoken question.")
        XCTAssertEqual(payload["spokenQuestion"] as? String, "What is a heap?")
    }

    func testWarmUpUsesTheSameWindowAsLaterRequests() async throws {
        let driver = engine(chat: .init(status: 200, type: "application/x-ndjson", body: Self.localStream))
        try await driver.warmUp(model: "local:4b")
        let load = try XCTUnwrap(ScriptedProtocol.requests.first { $0.path == "/api/generate" })
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: load.body) as? [String: Any])
        let options = try XCTUnwrap(body["options"] as? [String: Any])
        XCTAssertEqual(options["num_ctx"] as? Int, defaults.localContextTokens,
                       "A different window makes Ollama reload the model for the first question")
    }

    func testOllamaRefusalIsReportedWithItsCounts() async {
        let driver = engine(chat: refusal)
        do {
            try await driver.answer(heap, configuration: defaults) { _ in }
            XCTFail("Expected the refusal")
        } catch InferenceFailure.contextRefused(let promptTokens, let window) {
            XCTAssertEqual(promptTokens, 2_028)
            XCTAssertEqual(window, 1_024)
            let message = InferenceFailure.contextRefused(promptTokens: promptTokens, window: window).localizedDescription
            XCTAssertTrue(message.contains(2_028.formatted()) && message.contains(1_024.formatted()), message)
            XCTAssertFalse(message.contains("answer length"), "A shorter answer cannot fit a prompt longer than the window")
        } catch {
            XCTFail("Expected contextRefused, got \(error)")
        }
        XCTAssertEqual(cloudRequests, 0, "Local mode reached the cloud")
    }

    func testAnAnswerThatHitsTheLimitSaysSo() async {
        let stream = #"{"done":false,"message":{"content":"Partial "}}"# + "\n"
            + #"{"done":true,"done_reason":"length","message":{"content":""}}"#
        let driver = engine(chat: .init(status: 200, type: "application/x-ndjson", body: stream))
        do {
            try await driver.answer(heap, configuration: hybrid()) { _ in }
            XCTFail("Expected the length limit")
        } catch InferenceFailure.answerLimitReached {
            XCTAssertTrue(InferenceFailure.answerLimitReached.localizedDescription.contains("in Models"))
        } catch {
            XCTFail("Expected answerLimitReached, got \(error)")
        }
        XCTAssertEqual(cloudRequests, 0, "A partly streamed local answer moved to the cloud")
    }

    func testLocalRequestsMayRunLongEnoughForTheLongestAnswer() {
        let longest = Double(InferenceConfiguration.localOutputChoices.max() ?? 0)
        let local = InferenceEngine.makeSession(local: true).configuration
        XCTAssertGreaterThanOrEqual(local.timeoutIntervalForResource, longest / 10 + 60,
                                    "An answer the Models page offers would time out at 10 tokens per second")
        XCTAssertEqual(local.timeoutIntervalForRequest, 45, "A stalled local request must still end")
        XCTAssertEqual(InferenceEngine.makeSession(local: false).configuration.timeoutIntervalForResource, 150)
    }

    func testAWindowWithNoRoomForInputIsRefusedClearly() throws {
        let record = #"{"name":"small-vision","size":5,"details":{"format":"gguf","context_length":2048},"#
            + #""capabilities":["completion","vision"]}"#
        let model = try XCTUnwrap(JSONDecoder().decode(ModelRecord.self, from: Data(record.utf8)).localChat)
        XCTAssertNoThrow(try LocalBudget(model: model, requestedContext: 16_384, requestedOutput: 4_096, image: false))
        XCTAssertThrowsError(try LocalBudget(model: model, requestedContext: 16_384, requestedOutput: 4_096,
                                             image: true)) { error in
            guard case InferenceFailure.invalid(let message) = error else {
                return XCTFail("Expected invalid, got \(error)")
            }
            XCTAssertTrue(message.contains("at most \(2_048.formatted())"), message)
            XCTAssertTrue(message.contains("remove the image"), message)
            XCTAssertNil(message.range(of: #"-\d"#, options: .regularExpression), "A negative room was shown: \(message)")
        }
    }

    func testOtherBadRequestsStayRejected() async {
        XCTAssertNil(ContextRefusal(ollamaBody: Data(#"{"error":"model 'x' not found"}"#.utf8)), "Another 400")
        let otherType = #"{"error":{"type":"other","n_prompt_tokens":5,"n_ctx":4}}"#
        XCTAssertNil(ContextRefusal(ollamaBody: Data(otherType.utf8)))
        let plainObject = #"{"error":{"type":"exceed_context_size_error","n_prompt_tokens":2028,"n_ctx":1024}}"#
        XCTAssertEqual(ContextRefusal(ollamaBody: Data(Self.refusalBody.utf8)),
                       ContextRefusal(ollamaBody: Data(plainObject.utf8)))
        XCTAssertNotNil(ContextRefusal(ollamaBody: Data(plainObject.utf8)))
        let notFound = #"{"error":"model 'x' not found"}"#
        let driver = engine(chat: .init(status: 400, type: "application/json", body: notFound))
        do {
            try await driver.answer(heap, configuration: defaults) { _ in }
            XCTFail("Expected HTTP 400")
        } catch InferenceFailure.rejected(let status, let excerpt) {
            XCTAssertEqual(status, 400)
            XCTAssertNil(excerpt, "Ollama's other 400s gained an excerpt (INT-7 leaves them unchanged)")
        } catch {
            XCTFail("Expected rejected(400), got \(error)")
        }
    }

    // MARK: Hybrid

    func testHybridSendsARequestThatDoesNotFitLocallyToTheCloud() async throws {
        let driver = engine(chat: refusal)
        let answer = Answer()
        try await driver.answer(heap, configuration: hybrid()) {
            await answer.record($0)
        }
        let text = await answer.text
        let route = await answer.route
        XCTAssertEqual(text, "Cloud answer.")
        XCTAssertEqual(route, "fixture.invalid · fixture")

        // The app's own estimate rejects it before Ollama is asked.
        var small = hybrid()
        small.localContextTokens = 4_096
        small.localOutputTokens = 1_024
        let estimated = Answer()
        try await engine(chat: .init(status: 200, type: "application/x-ndjson", body: Self.localStream))
            .answer(InterviewRequest(question: String(repeating: "1234567890", count: 400)), configuration: small) {
                await estimated.record($0)
            }
        let fallbackText = await estimated.text
        XCTAssertEqual(fallbackText, "Cloud answer.")
        XCTAssertFalse(ScriptedProtocol.requests.contains { $0.path == "/api/chat" }, "Ollama was asked anyway")
    }

    func testHybridFallbackStillNeedsConsentAndSharingScope() async {
        let screen = InterviewRequest(question: "Solve the problem on screen.", screen: "Problem statement")
        do {
            try await engine(chat: refusal).answer(screen, configuration: hybrid()) { _ in }
            XCTFail("Expected the missing sharing scope")
        } catch InferenceFailure.invalid(let message) {
            XCTAssertTrue(message.contains("attached OCR text"), message)
            XCTAssertTrue(message.hasPrefix("This request is too large for the local context window."), message)
        } catch {
            XCTFail("Expected the missing scope, got \(error)")
        }
        XCTAssertEqual(cloudRequests, 0, "Unscoped evidence reached the cloud")

        var withoutConsent = hybrid()
        withoutConsent.cloudConsent = false
        do {
            try await engine(chat: refusal).answer(heap, configuration: withoutConsent) { _ in }
            XCTFail("Expected the local refusal")
        } catch InferenceFailure.contextRefused {
        } catch {
            XCTFail("Expected contextRefused, got \(error)")
        }
        XCTAssertEqual(cloudRequests, 0, "The request reached the cloud without consent")
    }
}
