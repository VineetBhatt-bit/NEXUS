// Copyright (c) 2026 Vineet Bhatt
//
// Session context: how many earlier turns a prompt carries (`InferenceConfiguration.historyTurns`).
// The prompt tests are not mocked: they build real prompts with `Prompt.build`, with no network or
// model. `testTheEngineSendsTheChosenNumberOfTurns` is mocked: a scripted URLProtocol stands in for
// Ollama and records what the engine would send.
import Foundation
import XCTest
@testable import NexusIntelligence

/// Ollama with one installed model. It answers every chat with "ok" and records each chat body.
private final class RecordingOllama: URLProtocol {
    private static let lock = NSLock()
    private static var bodies: [Data] = []

    static func reset() {
        lock.lock()
        bodies = []
        lock.unlock()
    }

    static var chats: [Data] {
        lock.lock()
        defer { lock.unlock() }
        return bodies
    }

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
        if !tags {
            Self.lock.lock()
            Self.bodies.append(Self.body(of: request))
            Self.lock.unlock()
        }
        let inventory = #"{"models":[{"name":"mini:1b","size":1,"details":{"format":"gguf"},"#
            + #""capabilities":["completion"]}]}"#
        let content = tags ? inventory : #"{"done":true,"done_reason":"stop","message":{"content":"ok"}}"#
        let type = tags ? "application/json" : "application/x-ndjson"
        guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                             headerFields: ["Content-Type": type]) else {
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(content.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private static func body(of request: URLRequest) -> Data {
        var body = request.httpBody ?? Data()
        guard let stream = request.httpBodyStream else {
            return body
        }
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
        return body
    }
}

final class SessionContextTests: XCTestCase {
    /// Six earlier turns, oldest first: as many as a request carries.
    private let turns = (1...6).map { InterviewTurn(question: "Earlier question \($0)?", answer: "Answer \($0).") }

    /// The earlier questions a prompt sent, oldest first, or nil when it sent no `priorTurns`.
    private func sentQuestions(_ built: Prompt.Built) throws -> [String]? {
        let content = try XCTUnwrap(built.messages.last?.content)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(content.utf8)) as? [String: Any])
        guard let prior = json["priorTurns"] as? [[String: String]] else {
            XCTAssertNil(json["priorTurns"], "priorTurns has an unexpected shape")
            return nil
        }
        return prior.compactMap { $0["question"] }
    }

    private func newest(_ count: Int) -> [String] {
        turns.suffix(count).map(\.question)
    }

    // MARK: The setting

    func testTheDefaultIsTheEarlierFourAndTheMostIsWhatARequestCarries() {
        XCTAssertEqual(InferenceConfiguration().historyTurns, 4)
        XCTAssertEqual(InferenceConfiguration.defaultHistoryTurns, 4)
        XCTAssertEqual(Prompt.turnLimit, 4, "A prompt built without the setting sends four, as before")
        XCTAssertEqual(InferenceConfiguration.maximumHistoryTurns, RequestBuilder.historyLimit)
        XCTAssertEqual(RequestBuilder.historyLimit, 6)
        XCTAssertEqual(InferenceConfiguration.historyTurnChoices, [0, 1, 2, 3, 4, 5, 6])
        XCTAssertTrue(InferenceConfiguration.historyTurnChoices.contains(InferenceConfiguration.defaultHistoryTurns))
    }

    func testAValueOutsideTheRangeIsClamped() {
        var configuration = InferenceConfiguration()
        for (value, limit) in [(-5, 0), (-1, 0), (0, 0), (3, 3), (6, 6), (7, 6), (Int.max, 6), (Int.min, 0)] {
            configuration.historyTurns = value
            XCTAssertEqual(configuration.historyTurnLimit, limit, "\(value)")
            XCTAssertEqual(InferenceConfiguration.clampedHistoryTurns(value), limit, "\(value)")
        }
    }

    // MARK: The prompt

    func testThePromptSendsTheNewestTurnsTheSettingAllows() throws {
        let request = InterviewRequest(question: "And the follow-up?", history: turns)
        for count in 1...6 {
            let built = try Prompt.build(request, cloudScope: nil, historyTurns: count)
            XCTAssertEqual(try sentQuestions(built), newest(count), "\(count)")
        }
        XCTAssertNil(try sentQuestions(Prompt.build(request, cloudScope: nil, historyTurns: 0)), "None")
        XCTAssertEqual(try sentQuestions(Prompt.build(request, cloudScope: nil)), newest(4),
                       "Without the setting, the earlier four")
        let byDefault = try Prompt.build(request, cloudScope: nil).messages
        let four = try Prompt.build(request, cloudScope: nil, historyTurns: 4).messages
        XCTAssertEqual(byDefault.map(\.content), four.map(\.content), "The default prompt is the prompt for four")
        XCTAssertEqual(byDefault.map(\.role), four.map(\.role))
    }

    func testAnOutOfRangeSettingNeverFailsTheRequest() throws {
        let request = InterviewRequest(question: "And the follow-up?", history: turns)
        XCTAssertNil(try sentQuestions(Prompt.build(request, cloudScope: nil, historyTurns: -1)))
        XCTAssertEqual(try sentQuestions(Prompt.build(request, cloudScope: nil, historyTurns: 99)), newest(6))
        // More turns than the request has sends what it has.
        let two = InterviewRequest(question: "And the follow-up?", history: Array(turns.prefix(2)))
        XCTAssertEqual(try sentQuestions(Prompt.build(two, cloudScope: nil, historyTurns: 6)),
                       ["Earlier question 1?", "Earlier question 2?"])
    }

    func testOnlyTheTurnsSentPassOnTheirSources() throws {
        // The oldest turn was derived from the profile. Only a prompt that sends it carries that source.
        var history = turns
        history[0].sources = [.resume]
        let request = InterviewRequest(question: "And the follow-up?", history: history)
        XCTAssertEqual(try Prompt.build(request, cloudScope: nil, historyTurns: 6).sources, [.resume])
        XCTAssertEqual(try Prompt.build(request, cloudScope: nil, historyTurns: 5).sources, [])
        XCTAssertEqual(try Prompt.build(request, cloudScope: nil, historyTurns: 0).sources, [])
    }

    func testACloudPromptWithholdsAndCountsOnlyWithinTheSetting() throws {
        // The two oldest turns were derived from the profile, which the cloud may not receive.
        var history = turns
        history[0].sources = [.resume]
        history[1].sources = [.resume]
        let request = InterviewRequest(question: "And the follow-up?", history: history)
        let scope: Set<ContextSource> = [.history]

        let four = try Prompt.build(request, cloudScope: scope, historyTurns: 4)
        XCTAssertEqual(try sentQuestions(four), newest(4))
        XCTAssertEqual(four.withheldTurns, 0, "The newest four may all be shared")

        let six = try Prompt.build(request, cloudScope: scope, historyTurns: 6)
        XCTAssertEqual(try sentQuestions(six), newest(4), "Never a turn the cloud may not receive")
        XCTAssertEqual(six.withheldTurns, 2)
        XCTAssertEqual(six.sources, [])

        let none = try Prompt.build(request, cloudScope: scope, historyTurns: 0)
        XCTAssertNil(try sentQuestions(none))
        XCTAssertEqual(none.withheldTurns, 0, "A turn that would not be sent anyway is not withheld")

        let unshared = try Prompt.build(request, cloudScope: [], historyTurns: 6)
        XCTAssertNil(try sentQuestions(unshared))
        XCTAssertEqual(unshared.withheldTurns, 6)
    }

    func testSixTurnsStillShrinkToFitASmallWindow() throws {
        let long = String(repeating: "Earlier detail about caches and queues. ", count: 60)
        let bulky = (1...6).map { InterviewTurn(question: "Earlier question \($0)? " + long, answer: long) }
        let request = InterviewRequest(question: "And the follow-up?", history: bulky)
        let model = LocalModel(name: "m", size: 1, supportsVision: false)
        let window = try LocalBudget(model: model, requestedContext: 2_048, requestedOutput: 1_024, image: false)
        let wide = try Prompt.build(request, cloudScope: nil, historyTurns: 6)
        XCTAssertEqual(try sentQuestions(wide)?.count, 6, "Control: with room, all six")
        let built = try Prompt.build(request, cloudScope: nil, tokenBudget: window.inputTokens, historyTurns: 6)
        let sent = try XCTUnwrap(sentQuestions(built))
        XCTAssertGreaterThanOrEqual(sent.count, 1)
        XCTAssertLessThan(sent.count, 6, "A small window sends fewer")
        let estimate = built.messages.reduce(0) { $0 + TokenEstimate.tokens(in: $1.content) }
        XCTAssertLessThanOrEqual(estimate, window.inputTokens)
    }

    // MARK: The engine (mocked network)

    func testTheEngineSendsTheChosenNumberOfTurns() async throws {
        RecordingOllama.reset()
        let session = URLSessionConfiguration.ephemeral
        session.protocolClasses = [RecordingOllama.self]
        let engine = InferenceEngine(session: URLSession(configuration: session))
        let request = InterviewRequest(question: "And the follow-up?", history: turns)
        for count in [0, 2, 4, 6] {
            var configuration = InferenceConfiguration()
            configuration.cacheEnabled = false
            configuration.historyTurns = count
            try await engine.answer(request, configuration: configuration) { _ in }
        }
        var configuration = InferenceConfiguration()
        configuration.cacheEnabled = false
        configuration.historyTurns = 40
        try await engine.answer(request, configuration: configuration) { _ in }

        var counts: [Int] = []
        for body in RecordingOllama.chats {
            let chat = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            let messages = try XCTUnwrap(chat["messages"] as? [[String: Any]])
            let user = try XCTUnwrap(messages.last?["content"] as? String)
            let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(user.utf8)) as? [String: Any])
            counts.append((payload["priorTurns"] as? [Any])?.count ?? 0)
        }
        XCTAssertEqual(counts, [0, 2, 4, 6, 6], "40 is clamped to the 6 a request carries")
    }
}
