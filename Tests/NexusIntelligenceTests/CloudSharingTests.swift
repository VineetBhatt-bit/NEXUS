// Copyright (c) 2026 Vineet Bhatt
//
// Cloud sharing tests (DATA-6, DATA-7). Mocked: a scripted URLProtocol stands in for Ollama
// and the cloud provider, and nothing is sent anywhere.
import Foundation
import XCTest
@testable import NexusIntelligence

/// Answers each request from the current test's script and counts requests per host.
private final class SharingProtocol: URLProtocol {
    enum Reply {
        case ok(type: String, body: String)
        case unreachable
    }

    private static let lock = NSLock()
    private static var script: (URLRequest) -> Reply = { _ in .unreachable }
    private static var hosts: [String] = []

    static func run(_ script: @escaping (URLRequest) -> Reply) {
        lock.lock()
        self.script = script
        hosts = []
        lock.unlock()
    }

    static var requestedHosts: [String] {
        lock.lock()
        defer { lock.unlock() }
        return hosts
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lock.lock()
        Self.hosts.append(request.url?.host ?? "")
        let reply = Self.script(request)
        Self.lock.unlock()
        switch reply {
        case .unreachable:
            client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost))
        case .ok(let type, let body):
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                                           headerFields: ["Content-Type": type])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}
}

private actor Tokens {
    var text = ""
    func record(_ event: InferenceEvent) {
        if case .token(let value) = event {
            text += value
        }
    }
}

final class CloudSharingTests: XCTestCase {
    private static let cloudStream = "data: {\"choices\":[{\"delta\":{\"content\":\"Cloud answer.\"},"
        + "\"finish_reason\":\"stop\"}]}\r\n\r\ndata: [DONE]\r\n\r\n"
    private static let inventory = #"{"models":[{"name":"local:4b","size":12345,"details":{"format":"gguf"},"#
        + #""capabilities":["completion"]}]}"#
    private static let advice = "Allow sharing under Inference permissions, remove the attachment, "
        + "or use local inference."

    /// The cloud provider answers. Ollama answers its inventory, or is unreachable.
    private func engine(ollamaReachable: Bool = false) -> InferenceEngine {
        SharingProtocol.run { request in
            guard request.url?.host == "127.0.0.1" else {
                return .ok(type: "text/event-stream", body: Self.cloudStream)
            }
            guard ollamaReachable, request.url?.path == "/api/tags" else { return .unreachable }
            return .ok(type: "application/json", body: Self.inventory)
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SharingProtocol.self]
        return InferenceEngine(session: URLSession(configuration: configuration))
    }

    private func configuration(_ mode: InferenceMode, sharing: Set<ContextSource>) -> InferenceConfiguration {
        var configuration = InferenceConfiguration()
        configuration.mode = mode
        configuration.cloudConsent = true
        configuration.cloudModel = "fixture"
        configuration.cloudEndpoint = "https://fixture.invalid/v1/chat/completions"
        configuration.cloudContext = sharing
        return configuration
    }

    private var cloudRequests: Int {
        SharingProtocol.requestedHosts.filter { $0 != "127.0.0.1" }.count
    }

    private func attached(_ source: ContextSource) -> InterviewRequest {
        let question = "Answer using the attachment."
        switch source {
        case .screen: return InterviewRequest(question: question, screen: "Problem statement")
        case .image: return InterviewRequest(question: question, image: Data([0xff, 0xd8, 0xff, 0x00]))
        case .resume: return InterviewRequest(question: question, resume: "Profile facts")
        case .transcript: return InterviewRequest(question: question, transcript: "System audio: What is a heap?")
        case .history: return InterviewRequest(question: question)
        }
    }

    // MARK: DATA-6

    func testPlainCloudRefusesEachUnsharedAttachmentByItsSwitchName() async throws {
        let attachments: [ContextSource] = [.screen, .image, .resume, .transcript]
        for source in attachments {
            let everythingElse = configuration(.cloud, sharing: Set(ContextSource.allCases).subtracting([source]))
            do {
                try await engine().answer(attached(source), configuration: everythingElse) { _ in }
                XCTFail("\(source) reached the cloud without its sharing permission")
            } catch InferenceFailure.invalid(let message) {
                let expected = "Cloud inference needs permission to send the \(source.sharingLabel). " + Self.advice
                XCTAssertEqual(message, expected)
            }
            XCTAssertEqual(cloudRequests, 0, "\(source) reached the cloud without its sharing permission")

            let answer = Tokens()
            try await engine().answer(attached(source), configuration: configuration(.cloud, sharing: [source])) {
                await answer.record($0)
            }
            let text = await answer.text
            XCTAssertEqual(text, "Cloud answer.", "\(source) was refused although sharing was allowed")
        }
    }

    func testPlainCloudRefusesAnUnsharedSpokenQuestion() async throws {
        let spoken = InterviewRequest(question: "Answer the spoken question.", spokenQuestion: "What is a heap?")
        let withoutTranscript = configuration(.cloud, sharing: Set(ContextSource.allCases).subtracting([.transcript]))
        do {
            try await engine().answer(spoken, configuration: withoutTranscript) { _ in }
            XCTFail("A spoken question reached the cloud without transcript sharing")
        } catch InferenceFailure.invalid(let message) {
            let expected = "Cloud inference needs permission to send the reviewed transcript. " + Self.advice
            XCTAssertEqual(message, expected)
        }
        XCTAssertEqual(cloudRequests, 0)
        let answer = Tokens()
        try await engine().answer(spoken, configuration: configuration(.cloud, sharing: [.transcript])) {
            await answer.record($0)
        }
        let text = await answer.text
        XCTAssertEqual(text, "Cloud answer.")
    }

    func testHybridFallbackRefusesAnUnsharedSpokenQuestion() async {
        let spoken = InterviewRequest(question: "Answer the spoken question.", spokenQuestion: "What is a heap?")
        let withoutTranscript = configuration(.hybrid, sharing: Set(ContextSource.allCases).subtracting([.transcript]))
        do {
            try await engine(ollamaReachable: false).answer(spoken, configuration: withoutTranscript) { _ in }
            XCTFail("A spoken question reached the cloud on the fallback without transcript sharing")
        } catch InferenceFailure.invalid(let message) {
            XCTAssertTrue(message.contains("reviewed transcript"), message)
        } catch {
            XCTFail("Expected a sharing refusal, got \(error)")
        }
        XCTAssertEqual(cloudRequests, 0)
    }

    func testTheRefusalNamesEveryMissingSwitch() async {
        let request = InterviewRequest(question: "Use both.", resume: "Profile facts", screen: "Problem statement")
        do {
            try await engine().answer(request, configuration: configuration(.cloud, sharing: [])) { _ in }
            XCTFail("Unshared attachments reached the cloud")
        } catch InferenceFailure.invalid(let message) {
            let expected = "Cloud inference needs permission to send the attached OCR text, confirmed profile. "
                + Self.advice
            XCTAssertEqual(message, expected)
        } catch {
            XCTFail("Expected the missing sharing permission, got \(error)")
        }
        XCTAssertEqual(cloudRequests, 0)
    }

    // MARK: Hybrid fallback (INFE-1)

    func testHybridFallbackSaysWhyLocalInferenceWasNotUsed() async {
        let screen = attached(.screen)
        let unshared = configuration(.hybrid, sharing: [])
        do {
            try await engine(ollamaReachable: false).answer(screen, configuration: unshared) { _ in }
            XCTFail("Unshared screen text reached the cloud")
        } catch InferenceFailure.invalid(let message) {
            let expected = "Local inference is unavailable. The cloud fallback needs permission to send the "
                + "attached OCR text. " + Self.advice
            XCTAssertEqual(message, expected)
        } catch {
            XCTFail("Expected the missing sharing permission, got \(error)")
        }
        XCTAssertEqual(cloudRequests, 0)

        // The app's own estimate finds the request too large for the local window.
        var small = configuration(.hybrid, sharing: [])
        small.localContextTokens = 4_096
        small.localOutputTokens = 1_024
        let digits = String(repeating: "1234567890", count: 400)
        let large = InterviewRequest(question: digits, screen: "Problem statement")
        do {
            try await engine(ollamaReachable: true).answer(large, configuration: small) { _ in }
            XCTFail("Unshared screen text reached the cloud")
        } catch InferenceFailure.invalid(let message) {
            XCTAssertTrue(message.hasPrefix("This request is too large for the local context window. "
                                            + "The cloud fallback needs permission"), message)
        } catch {
            XCTFail("Expected the missing sharing permission, got \(error)")
        }
        XCTAssertEqual(cloudRequests, 0)
    }

    // MARK: DATA-7

    func testAnAnswerRecordsEverySourceItWasDerivedFrom() {
        let typed = InterviewTurn(question: "What is a queue?", answer: "A FIFO list.", sources: [])
        let fromScreen = InterviewTurn(question: "Solve it.", answer: "Use a heap.", sources: [.screen])
        let request = InterviewRequest(question: "Shorter, please.", history: [typed, fromScreen],
                                       image: Data([0x01]), transcript: "Microphone: yes")
        XCTAssertEqual(request.attachmentSources, [.image, .transcript])
        XCTAssertEqual(request.derivedSources, [.image, .transcript, .screen])
        XCTAssertEqual(attached(.resume).attachmentSources, [.resume])
        XCTAssertEqual(attached(.screen).attachmentSources, [.screen])
    }

    func testCloudPromptsLeaveOutTurnsDerivedFromUnsharedSources() throws {
        let typed = InterviewTurn(question: "What is a queue?", answer: "TYPED-ANSWER", sources: [])
        let spoken = InterviewTurn(question: "Answer the spoken question.", answer: "SPOKEN-ANSWER",
                                   sources: [.transcript])
        let request = InterviewRequest(question: "Shorter, please.", history: [typed, spoken])
        func sent(_ scope: Set<ContextSource>?) throws -> String {
            try Prompt.messages(request, cloudScope: scope)[1].content
        }

        let historyOnly = try sent([.history])
        XCTAssertTrue(historyOnly.contains("TYPED-ANSWER"))
        XCTAssertFalse(historyOnly.contains("SPOKEN-ANSWER"),
                       "A transcript-derived turn was sent without transcript sharing")

        let withTranscript = try sent([.history, .transcript])
        XCTAssertTrue(withTranscript.contains("TYPED-ANSWER"))
        XCTAssertTrue(withTranscript.contains("SPOKEN-ANSWER"))

        let noHistory = try sent([.transcript])
        XCTAssertFalse(noHistory.contains("TYPED-ANSWER"))
        XCTAssertFalse(noHistory.contains("SPOKEN-ANSWER"))

        // Local requests keep every turn.
        let local = try sent(nil)
        XCTAssertTrue(local.contains("TYPED-ANSWER"))
        XCTAssertTrue(local.contains("SPOKEN-ANSWER"))
    }
}
