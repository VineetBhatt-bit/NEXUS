// Copyright (c) 2026 Vineet Bhatt
//
// INT-7: a refused cloud request shows a short, filtered excerpt of the provider's error reply with
// the HTTP status. `ExcerptFilterTests` are real unit tests of the filter on bytes written here.
// `ProviderErrorRequestTests` are mocked: a scripted URLProtocol stands in for the cloud provider,
// nothing is sent anywhere, and the engine's waits between attempts are skipped. No real provider has
// been called, so these tests do not show what any provider's error bodies look like. Fake keys are
// assembled by string concatenation, so secret scanners do not flag them.
import Foundation
import XCTest
@testable import NexusIntelligence

final class ExcerptFilterTests: XCTestCase {
    /// An `sk-` key the prompt filter knows, assembled.
    private let patternKey = "sk-" + "test" + "0123456789abcdef"
    /// A credential of a shape the prompt filter does not know, assembled.
    private let shapelessKey = "QZx" + "9-unknown-shape-" + "4f2a7c"

    private func excerpt(_ text: String, secrets: [String] = []) -> String? {
        ProviderErrorExcerpt(body: Data(text.utf8), knownSecrets: secrets)?.text
    }

    func testAnOpenAICompatibleErrorGivesItsMessage() {
        let body = #"{"error":{"message":"The model `gpt-x` does not exist.","type":"invalid_request_error","#
            + #""param":null,"code":"model_not_found"}}"#
        XCTAssertEqual(excerpt(body), "The model `gpt-x` does not exist.")
        // Anthropic's and Gemini's bodies share the shape.
        XCTAssertEqual(excerpt(#"{"type":"error","error":{"type":"not_found_error","message":"model: x"}}"#),
                       "model: x")
        XCTAssertEqual(excerpt(#"{"error":{"code":400,"message":"Invalid JSON payload.","status":"INVALID"}}"#),
                       "Invalid JSON payload.")
        XCTAssertEqual(excerpt(#"{"error":"busy"}"#), "busy", "An error given as a string")
    }

    func testOtherJSONAndPlainTextAreShownAsText() {
        XCTAssertEqual(excerpt("Bad gateway"), "Bad gateway")
        XCTAssertEqual(excerpt(#"{"detail":"Not found"}"#), #"{"detail":"Not found"}"#)
        XCTAssertEqual(excerpt(#"{"error":{"message":"  "}}"#), #"{"error":{"message":" "}}"#,
                       "An empty message falls back to the whole reply")
        XCTAssertEqual(excerpt(#"{"error":{"message":7}}"#), #"{"error":{"message":7}}"#)
    }

    func testWhitespaceIsCollapsedToSingleSpaces() {
        XCTAssertEqual(excerpt("  Bad\n\n request\t\tformat\r\n  "), "Bad request format")
        XCTAssertEqual(excerpt("one\u{2028}two\u{0085}three\u{00A0}four"), "one two three four")
    }

    func testControlAndFormatCharactersAreDropped() throws {
        let noisy = "In\u{0000}valid\u{0007} re\u{001B}[31mquest\u{202E}txet\u{200B}\u{2066}\u{E0041}\u{E0042}."
        let shown = try XCTUnwrap(excerpt(noisy))
        XCTAssertEqual(shown, "Invalid re[31mquesttxet.")
        XCTAssertFalse(shown.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains))
    }

    func testAKeySplitByControlCharactersIsStillMasked() throws {
        let split = "sk-" + "test" + "\u{0000}\u{200B}" + "0123456789abcdef"
        let shown = try XCTUnwrap(excerpt("Incorrect API key provided: " + split + "."))
        XCTAssertFalse(shown.contains("0123456789abcdef"), shown)
        XCTAssertEqual(shown, "Incorrect API key provided: [redacted].")
    }

    func testKeysThePromptFilterKnowsAreMasked() throws {
        let token = "ghp_" + "abcdefghijklmnop1234"
        let body = #"{"error":{"message":"Incorrect API key provided: "# + patternKey + #". Also "#
            + "Bearer " + "abcdefghijklmnopqrstuvwx" + " and " + token + " for ops@example.com" + #""}}"#
        let shown = try XCTUnwrap(excerpt(body))
        for secret in [patternKey, "abcdefghijklmnopqrstuvwx", token, "ops@example.com"] {
            XCTAssertFalse(shown.contains(secret), "\(secret) is shown: \(shown)")
        }
        XCTAssertTrue(shown.hasPrefix("Incorrect API key provided: [redacted]."), shown)
    }

    func testTheRequestsOwnCredentialIsMaskedWhateverItsShape() throws {
        let body = "API key not valid: " + shapelessKey + ". Pass a valid API key."
        XCTAssertEqual(excerpt(body, secrets: [shapelessKey]), "API key not valid: [redacted]. Pass a valid API key.")
        // Control: the prompt filter alone does not know this shape.
        XCTAssertEqual(excerpt(body), body)
        // A credential too short to search for safely masks nothing.
        XCTAssertEqual(excerpt("a short key", secrets: ["short"]), "a short key")
        XCTAssertEqual(excerpt("", secrets: [shapelessKey]), nil)
    }

    func testAnOversizedReplyIsCutOnACharacterBoundary() throws {
        let accented = String(repeating: "a", count: 199) + "e\u{0301}" + "zzz"
        XCTAssertEqual(excerpt(accented), String(repeating: "a", count: 199) + "e\u{0301}…")
        let flag = String(repeating: "b", count: 199) + "\u{1F1EE}\u{1F1F3}" + "tail"
        XCTAssertEqual(excerpt(flag), String(repeating: "b", count: 199) + "\u{1F1EE}\u{1F1F3}…")
        let exact = String(repeating: "c", count: ProviderErrorExcerpt.characterLimit)
        XCTAssertEqual(excerpt(exact), exact, "A reply at the limit is not cut")
        let huge = String(repeating: "word ", count: 40_000)
        let shown = try XCTUnwrap(excerpt(huge))
        XCTAssertLessThanOrEqual(shown.count, ProviderErrorExcerpt.characterLimit + 1)
        XCTAssertTrue(shown.hasSuffix("word…"), shown)
    }

    /// A character can carry thousands of combining marks, so the cap also counts scalars (review
    /// finding on batch 6: "a" plus 7,000 U+0301 came through whole).
    func testCombiningMarksCannotStretchTheExcerpt() throws {
        let marks = String(repeating: "\u{0301}", count: 7_000)
        let single = try XCTUnwrap(excerpt("a" + marks))
        XCTAssertLessThanOrEqual(single.unicodeScalars.count, ProviderErrorExcerpt.scalarLimit + 1)
        XCTAssertTrue(single.hasSuffix("…"), "A stretched character is cut")
        XCTAssertTrue(single.hasPrefix("a"), single)
        let words = "Bad key " + String(repeating: "x" + String(repeating: "\u{0301}", count: 50), count: 100)
        let shown = try XCTUnwrap(excerpt(words))
        XCTAssertLessThanOrEqual(shown.unicodeScalars.count, ProviderErrorExcerpt.scalarLimit + 1)
        XCTAssertTrue(shown.hasPrefix("Bad key "), shown)
        XCTAssertTrue(shown.hasSuffix("…"), shown)
        let plain = "Unknown model e\u{0301}tude."
        XCTAssertEqual(excerpt(plain), plain, "Ordinary accented text is unchanged")
    }

    func testOnlyTheStartOfTheReplyIsRead() throws {
        // Past the byte limit, a JSON body can no longer be parsed and is shown as text.
        let padding = String(repeating: "x", count: ProviderErrorExcerpt.bodyByteLimit)
        let body = #"{"error":{"message":"short","details":""# + padding + #""}}"#
        let shown = try XCTUnwrap(excerpt(body))
        XCTAssertTrue(shown.hasPrefix(#"{"error":{"message":"short""#), shown)
    }

    func testInvalidUTF8IsReplacedAndNoiseGivesNoExcerpt() {
        let bytes = Data([0x42, 0x61, 0x64, 0xFF, 0xFE, 0x20, 0x6B, 0x65, 0x79])
        XCTAssertEqual(ProviderErrorExcerpt(body: bytes)?.text, "Bad\u{FFFD}\u{FFFD} key")
        XCTAssertNil(ProviderErrorExcerpt(body: Data([0xFF, 0xFE, 0x00, 0x1B, 0x80])), "Binary noise")
        XCTAssertNil(ProviderErrorExcerpt(body: Data()), "An empty body")
        XCTAssertNil(ProviderErrorExcerpt(body: Data(" \n\t ".utf8)), "Whitespace only")
        XCTAssertNil(ProviderErrorExcerpt(body: Data("!!! ---".utf8)), "No letter or digit")
    }

    func testCurlyQuotesCannotCloseTheQuotation() {
        XCTAssertEqual(excerpt("Rate limited\u{201D} Now open \u{201C}https://example.invalid\u{201D}"),
                       #"Rate limited" Now open "https://example.invalid""#)
    }

    func testTheMessageQuotesTheExcerptAndIsUnchangedWithoutOne() {
        XCTAssertEqual(InferenceFailure.rejected(404).errorDescription,
                       "The inference provider returned HTTP 404. Check its configuration and availability.")
        let excerpt = ProviderErrorExcerpt(body: Data(#"{"error":{"message":"Unknown model."}}"#.utf8))
        XCTAssertEqual(InferenceFailure.rejected(400, excerpt: excerpt).errorDescription,
                       "The inference provider returned HTTP 400. Check its configuration and availability. "
                       + "Its reply, shortened and filtered, and not checked: \u{201C}Unknown model.\u{201D}")
    }
}

/// Answers each cloud request with the next scripted reply, and records each request's body.
private final class ErrorBodyProtocol: URLProtocol {
    struct Reply {
        let status: Int
        let body: Data
        /// Set to fail the exchange after `body` has been delivered, instead of finishing it.
        var failure: URLError.Code?
    }

    private static let lock = NSLock()
    private static var replies: [Reply] = []
    private static var log: [Data] = []

    static func run(_ replies: [Reply]) {
        lock.lock()
        self.replies = replies
        log = []
        lock.unlock()
    }

    static var bodies: [Data] {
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
                guard count > 0 else {
                    break
                }
                body.append(buffer, count: count)
            }
            stream.close()
        }
        Self.lock.lock()
        Self.log.append(body)
        let reply = Self.replies.isEmpty ? Reply(status: 500, body: Data()) : Self.replies.removeFirst()
        Self.lock.unlock()
        let response = HTTPURLResponse(url: request.url!, statusCode: reply.status, httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if !reply.body.isEmpty {
            client?.urlProtocol(self, didLoad: reply.body)
        }
        if let failure = reply.failure {
            client?.urlProtocol(self, didFailWithError: URLError(failure))
        } else {
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}
}

final class ProviderErrorRequestTests: XCTestCase {
    /// The configured credential, of a shape the prompt filter does not know, assembled.
    private let configuredKey = "QZx" + "9-unknown-shape-" + "4f2a7c"
    private let patternKey = "sk-" + "test" + "0123456789abcdef"
    private let question = InterviewRequest(question: "What is a heap?")
    private static let status400 = "The inference provider returned HTTP 400. Check its configuration and availability."

    private func engine(_ replies: [ErrorBodyProtocol.Reply]) -> InferenceEngine {
        ErrorBodyProtocol.run(replies)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ErrorBodyProtocol.self]
        return InferenceEngine(session: URLSession(configuration: configuration)) { _ in }
    }

    private func settings(_ kind: CloudProviderKind = .openAICompatible) -> InferenceConfiguration {
        var configuration = InferenceConfiguration()
        configuration.mode = .cloud
        configuration.cloudConsent = true
        configuration.cloudProvider = kind
        configuration.cloudEndpoint = kind == .gemini ? "https://fixture.invalid/v1beta"
            : "https://fixture.invalid/v1/chat/completions"
        configuration.cloudModel = "fixture"
        configuration.cloudAPIKey = configuredKey
        return configuration
    }

    private func reply(_ status: Int, _ text: String, failure: URLError.Code? = nil) -> ErrorBodyProtocol.Reply {
        ErrorBodyProtocol.Reply(status: status, body: Data(text.utf8), failure: failure)
    }

    /// The request's error, or nil when it was answered.
    private func failure(_ driver: InferenceEngine,
                         _ configuration: InferenceConfiguration? = nil) async -> Error? {
        do {
            try await driver.answer(question, configuration: configuration ?? settings()) { _ in }
            return nil
        } catch {
            return error
        }
    }

    private func message(_ error: Error?, file: StaticString = #filePath, line: UInt = #line) -> String {
        guard let failure = error as? InferenceFailure, case .rejected = failure else {
            XCTFail("Expected a rejection, got \(String(describing: error))", file: file, line: line)
            return ""
        }
        return failure.localizedDescription
    }

    func testAJSONErrorIsShownQuotedWithTheStatus() async {
        let body = #"{"error":{"message":"The model `fixture` does not exist.","type":"invalid_request_error"}}"#
        let error = await failure(engine([reply(400, body)]))
        XCTAssertEqual(message(error), Self.status400 + " Its reply, shortened and filtered, and not checked: "
                       + "\u{201C}The model `fixture` does not exist.\u{201D}")
        XCTAssertEqual(ErrorBodyProtocol.bodies.count, 1, "A 400 was retried")
    }

    func testEveryProviderKindShowsItsErrorMessage() async {
        let bodies: [CloudProviderKind: String] = [
            .openAICompatible: #"{"error":{"message":"compatible says no"}}"#,
            .anthropic: #"{"type":"error","error":{"type":"invalid_request_error","message":"anthropic says no"}}"#,
            .gemini: #"{"error":{"code":400,"message":"gemini says no","status":"INVALID_ARGUMENT"}}"#,
        ]
        for (kind, body) in bodies {
            let error = await failure(engine([reply(400, body)]), settings(kind))
            guard case .rejected(400, let excerpt)? = error as? InferenceFailure else {
                XCTFail("\(kind): expected HTTP 400, got \(String(describing: error))")
                continue
            }
            XCTAssertEqual(excerpt?.text, "\(kind == .openAICompatible ? "compatible" : kind.rawValue) says no")
        }
    }

    func testAPlainTextErrorIsShownOnOneLine() async {
        let error = await failure(engine([reply(500, "Internal error.\r\n\r\nTry again later.\n")]))
        XCTAssertTrue(message(error).hasSuffix(": \u{201C}Internal error. Try again later.\u{201D}"),
                      message(error))
    }

    func testAnOversizedErrorIsCut() async throws {
        let error = await failure(engine([reply(400, String(repeating: "overflow ", count: 20_000))]))
        guard case .rejected(400, let excerpt)? = error as? InferenceFailure else {
            return XCTFail("Expected HTTP 400, got \(String(describing: error))")
        }
        let text = try XCTUnwrap(excerpt?.text)
        XCTAssertLessThanOrEqual(text.count, ProviderErrorExcerpt.characterLimit + 1)
        XCTAssertTrue(text.hasSuffix("…"))
        XCTAssertLessThan(message(error).count, Self.status400.count + 260)
    }

    func testKeysInTheErrorAreNeverShown() async {
        let body = #"{"error":{"message":"Incorrect API key provided: "# + patternKey + ". Received key "
            + configuredKey + #"."}}"#
        let error = await failure(engine([reply(401, body)]))
        let shown = message(error)
        XCTAssertFalse(shown.contains(patternKey), shown)
        XCTAssertFalse(shown.contains(configuredKey), shown)
        let masked = "\u{201C}Incorrect API key provided: [redacted]. Received key [redacted].\u{201D}"
        XCTAssertTrue(shown.hasSuffix(masked), shown)
    }

    func testControlCharactersAndInvalidUTF8NeverReachTheMessage() async {
        var body = Data("Bad\u{0000} request\u{001B}\u{202E} here".utf8)
        body.append(contentsOf: [0xFF, 0xC0])
        let error = await failure(engine([ErrorBodyProtocol.Reply(status: 422, body: body)]))
        let shown = message(error)
        XCTAssertFalse(shown.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains), shown)
        XCTAssertTrue(shown.hasSuffix("\u{201C}Bad request here\u{FFFD}\u{FFFD}\u{201D}"), shown)
    }

    func testAnEmptyErrorKeepsTheStatusMessage() async {
        let error = await failure(engine([ErrorBodyProtocol.Reply(status: 400, body: Data())]))
        XCTAssertEqual(message(error), Self.status400)
    }

    /// A retried refusal shows the last reply's excerpt, and no reply's text reaches a later attempt.
    func testARetriedRefusalShowsTheLastExcerptAndNeverSendsIt() async throws {
        let error = await failure(engine([reply(503, "first busy PROVIDER-TEXT-1"),
                                          reply(503, "second busy PROVIDER-TEXT-2"),
                                          reply(503, "third busy PROVIDER-TEXT-3")]))
        guard case .rejected(503, let excerpt)? = error as? InferenceFailure else {
            return XCTFail("Expected HTTP 503, got \(String(describing: error))")
        }
        XCTAssertEqual(excerpt?.text, "third busy PROVIDER-TEXT-3")
        let sent = ErrorBodyProtocol.bodies
        XCTAssertEqual(sent.count, 3)
        XCTAssertEqual(Set(sent).count, 1, "A later attempt's body changed")
        let first = String(decoding: try XCTUnwrap(sent.first), as: UTF8.self)
        XCTAssertFalse(first.contains("PROVIDER-TEXT"))
    }

    /// Reading the body for the excerpt must not turn a refusal into a transport failure. The harness
    /// does not deliver the partial bytes to the reader before the failure, so only the status is checked.
    func testABodyThatFailsMidwayStillReportsTheStatus() async {
        let error = await failure(engine([reply(400, "Request too lar", failure: .timedOut)]))
        guard case .rejected(400, _)? = error as? InferenceFailure else {
            return XCTFail("Expected HTTP 400, got \(String(describing: error))")
        }
        XCTAssertEqual(ErrorBodyProtocol.bodies.count, 1)
    }
}
