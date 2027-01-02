// Copyright (c) 2026 Vineet Bhatt
//
// The native cloud providers (M5): Anthropic's Messages API, Google's Gemini API, and Groq as an
// OpenAI-compatible preset. Pure unit tests: each builds a provider, or a configuration, and reads what
// it writes. No network, no fake and no stub is used. The expected bodies and headers were written from
// the providers' API references, not captured from the services, which this project has never called.
import CryptoKit
import Foundation
import XCTest
@testable import NexusIntelligence

final class NativeProviderTests: XCTestCase {
    private let messages = [Prompt.Message(role: "system", content: "S"), Prompt.Message(role: "user", content: "U")]
    /// A JPEG marker and one more byte: "/9j/AA==" in base64, which JSON writes as "\/9j\/AA==".
    private let jpeg = Data([0xff, 0xd8, 0xff, 0x00])
    /// Assembled, so a secret scanner does not read it as a key.
    private let fakeKey = "test-" + "credential"
    private let anthropicURL = URL(string: "https://api.anthropic.com/v1/messages")!
    private let geminiBase = URL(string: "https://generativelanguage.googleapis.com/v1beta")!

    private func anthropic(key: String = "") -> AnthropicMessagesProvider {
        AnthropicMessagesProvider(endpoint: anthropicURL, model: "m", apiKey: key)
    }

    private func gemini(key: String = "", model: String = "m") throws -> GeminiProvider {
        try GeminiProvider(base: geminiBase, model: model, apiKey: key)
    }

    private func text(_ data: Data) -> String {
        String(decoding: data, as: UTF8.self)
    }

    private func response(_ status: Int, headers: [String: String] = [:]) -> HTTPURLResponse {
        HTTPURLResponse(url: anthropicURL, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
    }

    private func assertInvalid(_ expression: @autoclosure () throws -> Any, _ expected: String,
                               file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try expression(), file: file, line: line) { error in
            guard case InferenceFailure.invalid(let message) = error else {
                return XCTFail("Unexpected error \(error)", file: file, line: line)
            }
            XCTAssertEqual(message, expected, file: file, line: line)
        }
    }

    // MARK: Anthropic bodies

    func testTheAnthropicBodyPutsTheInstructionsInSystemAndSendsNoSamplingSettings() throws {
        let plain = try anthropic().body(messages: messages, image: nil)
        XCTAssertEqual(text(plain), #"{"max_tokens":8192,"messages":[{"content":"U","role":"user"}],"model":"m","#
                       + #""stream":true,"system":"S"}"#)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: plain) as? [String: Any])
        for refused in ["temperature", "top_p", "top_k"] {
            XCTAssertNil(object[refused], refused)
        }
    }

    func testTheAnthropicImageIsABase64BlockBeforeTheText() throws {
        let withImage = try anthropic().body(messages: messages, image: jpeg)
        XCTAssertEqual(text(withImage), #"{"max_tokens":8192,"messages":[{"content":[{"source":{"data":"\/9j\/AA==","#
                       + #""media_type":"image\/jpeg","type":"base64"},"type":"image"},{"text":"U","type":"text"}],"#
                       + #""role":"user"}],"model":"m","stream":true,"system":"S"}"#)
    }

    func testTheAnthropicBodyCarriesTheAppsRealPromptUnchanged() throws {
        let built = try Prompt.build(InterviewRequest(question: "What is a heap?"), cloudScope: [])
        let body = try anthropic().body(messages: built.messages, image: nil)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(object["system"] as? String, built.messages[0].content)
        let turns = try XCTUnwrap(object["messages"] as? [[String: Any]])
        XCTAssertEqual(turns.count, 1, "The system prompt became a turn")
        XCTAssertEqual(turns[0]["role"] as? String, "user")
        XCTAssertEqual(turns[0]["content"] as? String, built.messages[1].content)
    }

    func testAnEarlierExchangeKeepsItsRolesAndTheUserSpeaksLast() throws {
        let conversation = messages + [Prompt.Message(role: "assistant", content: "A"),
                                       Prompt.Message(role: "user", content: "V")]
        let body = try anthropic().body(messages: conversation, image: nil)
        XCTAssertEqual(text(body), #"{"max_tokens":8192,"messages":[{"content":"U","role":"user"},"#
                       + #"{"content":"A","role":"assistant"},{"content":"V","role":"user"}],"model":"m","#
                       + #""stream":true,"system":"S"}"#)
    }

    func testNoNativeBodyEndsWithAnAssistantTurnOrCarriesAnotherRole() throws {
        let prefill = messages + [Prompt.Message(role: "assistant", content: "Sure,")]
        let tool = messages + [Prompt.Message(role: "tool", content: "T"), Prompt.Message(role: "user", content: "V")]
        let onlySystem = [Prompt.Message(role: "system", content: "S")]
        for provider in [anthropic() as any ChatProvider, try gemini()] {
            assertInvalid(try provider.body(messages: prefill, image: nil),
                          "A cloud request must end with the user's turn.")
            assertInvalid(try provider.body(messages: onlySystem, image: nil),
                          "A cloud request must end with the user's turn.")
            assertInvalid(try provider.body(messages: tool, image: nil),
                          "A cloud request may carry only user and assistant turns.")
        }
    }

    func testOnlyAReviewedJPEGOfAtMostThreeMegabytesIsAttachedNatively() throws {
        let png = Data([0x89, 0x50, 0x4e, 0x47])
        for provider in [anthropic() as any ChatProvider, try gemini()] {
            assertInvalid(try provider.body(messages: messages, image: png),
                          "Attach a reviewed JPEG image of 3 MB or less.")
        }
    }

    // MARK: Gemini bodies

    func testTheGeminiBodyUsesSystemInstructionContentsAndTheAnswerLimit() throws {
        let plain = try gemini().body(messages: messages, image: nil)
        XCTAssertEqual(text(plain), #"{"contents":[{"parts":[{"text":"U"}],"role":"user"}],"#
                       + #""generationConfig":{"maxOutputTokens":8192},"systemInstruction":{"parts":[{"text":"S"}]}}"#)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: plain) as? [String: Any])
        XCTAssertNil(object["model"], "The model belongs in the URL")
    }

    func testTheGeminiImageIsInlineDataBeforeTheTextAndAnAnswerIsTheModelsTurn() throws {
        let withImage = try gemini().body(messages: messages, image: jpeg)
        XCTAssertEqual(text(withImage), #"{"contents":[{"parts":[{"inlineData":{"data":"\/9j\/AA==","#
                       + #""mimeType":"image\/jpeg"}},{"text":"U"}],"role":"user"}],"#
                       + #""generationConfig":{"maxOutputTokens":8192},"systemInstruction":{"parts":[{"text":"S"}]}}"#)
        let conversation = messages + [Prompt.Message(role: "assistant", content: "A"),
                                       Prompt.Message(role: "user", content: "V")]
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: try gemini().body(messages: conversation,
                                                                                         image: nil)) as? [String: Any])
        let roles = try XCTUnwrap(object["contents"] as? [[String: Any]]).map { $0["role"] as? String }
        XCTAssertEqual(roles, ["user", "model", "user"])
    }

    // MARK: Requests

    func testTheAnthropicRequestCarriesTheKeyAndVersionHeadersOnly() {
        let body = Data("{}".utf8)
        let keyed = anthropic(key: fakeKey).request(body: body)
        XCTAssertEqual(keyed.url, anthropicURL)
        XCTAssertEqual(keyed.httpMethod, "POST")
        XCTAssertEqual(keyed.value(forHTTPHeaderField: "content-type"), "application/json")
        XCTAssertEqual(keyed.value(forHTTPHeaderField: "x-api-key"), fakeKey)
        XCTAssertEqual(keyed.value(forHTTPHeaderField: "anthropic-version"), "2026-10-21")
        XCTAssertNil(keyed.value(forHTTPHeaderField: "Authorization"), "The key also went as a bearer credential")
        XCTAssertEqual(Set((keyed.allHTTPHeaderFields ?? [:]).keys.map { $0.lowercased() }),
                       ["content-type", "x-api-key", "anthropic-version"])
        XCTAssertEqual(keyed.httpBody, body)
        XCTAssertNil(anthropic().request(body: body).value(forHTTPHeaderField: "x-api-key"))
    }

    func testTheGeminiRequestPutsTheModelInThePathAndTheKeyOnlyInAHeader() throws {
        let body = Data("{}".utf8)
        let keyed = try gemini(key: fakeKey).request(body: body)
        XCTAssertEqual(keyed.url?.absoluteString,
                       "https://generativelanguage.googleapis.com/v1beta/models/m:streamGenerateContent?alt=sse")
        XCTAssertFalse(keyed.url?.absoluteString.contains(fakeKey) ?? true, "The key went in the URL")
        XCTAssertEqual(keyed.httpMethod, "POST")
        XCTAssertEqual(keyed.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(keyed.value(forHTTPHeaderField: "x-goog-api-key"), fakeKey)
        XCTAssertNil(keyed.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(keyed.httpBody, body)
        XCTAssertNil(try gemini().request(body: body).value(forHTTPHeaderField: "x-goog-api-key"))
    }

    func testAGeminiModelIDIsOnePathSegment() throws {
        XCTAssertEqual(try gemini(model: " models/gemini-x.y_z-1 ").endpoint.path,
                       "/v1beta/models/gemini-x.y_z-1:streamGenerateContent")
        XCTAssertEqual(try gemini(model: "gemini-x").model, "gemini-x")
        let refused = "A Gemini model ID may contain only letters, digits, \".\", \"-\" and \"_\", such as the ID "
            + "in Google's model list."
        for model in ["", "..", "a/b", "../files", "a?alt=json", "a#b", "a:generateContent", "a b", "é", "a%2F"] {
            assertInvalid(try gemini(model: model), refused)
        }
        // A trailing slash on the base is not doubled.
        let slashed = try GeminiProvider(base: URL(string: "https://gateway.example/v1beta/")!, model: "m", apiKey: "")
        XCTAssertEqual(slashed.endpoint.absoluteString,
                       "https://gateway.example/v1beta/models/m:streamGenerateContent?alt=sse")
    }

    func testTheGeminiEndpointMustBeTheBaseURLNotAMethodURL() {
        let expected = "Enter the Gemini API's base URL, such as https://generativelanguage.googleapis.com/v1beta, "
            + "and the model name separately in Model ID."
        for pasted in ["https://generativelanguage.googleapis.com/v1beta/models/m:streamGenerateContent",
                       "https://generativelanguage.googleapis.com/v1beta/models"] {
            assertInvalid(try GeminiProvider(base: URL(string: pasted)!, model: "m", apiKey: ""), expected)
        }
    }

    func testNativeProvidersAreCloudRoutesWithTheirOwnWires() throws {
        XCTAssertFalse(anthropic().isLocal)
        XCTAssertEqual(anthropic().wire, .anthropic)
        XCTAssertFalse(try gemini().isLocal)
        XCTAssertEqual(try gemini().wire, .gemini)
        for wire in [WireProtocol.cloud, .anthropic, .gemini] {
            XCTAssertTrue(wire.isEventStream, "\(wire)")
        }
        XCTAssertFalse(WireProtocol.ollama.isEventStream)
    }

    func testTheCacheSeesADigestOfTheNativeCredential() throws {
        let digest = Data(SHA256.hash(data: Data(fakeKey.utf8)))
        XCTAssertEqual(anthropic(key: fakeKey).credentialDigest, digest)
        XCTAssertEqual(try gemini(key: fakeKey).credentialDigest, digest)
        XCTAssertNotEqual(anthropic(key: fakeKey + "2").credentialDigest, digest)
    }

    // MARK: Refusals

    func testNativeProvidersReportTheStatusAndRetryAfterAndAnExcerptOfTheBody() throws {
        for provider in [anthropic(key: fakeKey) as any ChatProvider, try gemini(key: fakeKey)] {
            for status in [400, 401, 403, 429, 500, 529] {
                XCTAssertEqual(provider.refusalBodyLimit(status: status), ProviderErrorExcerpt.bodyByteLimit)
            }
            // INT-7: the reply's error message, with the request's own credential masked.
            let echoed = Data(#"{"error":{"message":"Bad key "#.utf8) + Data(fakeKey.utf8) + Data(#""}}"#.utf8)
            let refused = provider.failure(for: response(400), body: echoed) as? ProviderRejection
            XCTAssertEqual(refused?.excerpt?.text, "Bad key [redacted]")
            // Anthropic writes the header in lower case; HTTP header names are case-insensitive.
            let limited = provider.failure(for: response(429, headers: ["retry-after": "7"]), body: Data())
            XCTAssertEqual(limited as? ProviderRejection, ProviderRejection(status: 429, retryAfter: 7))
            let overloaded = provider.failure(for: response(529), body: Data())
            XCTAssertEqual(overloaded as? ProviderRejection, ProviderRejection(status: 529, retryAfter: nil))
        }
    }

    func testAnOverloadedProviderIsRetriedLikeAnyOtherTransientRefusal() {
        XCTAssertEqual(RetryPolicy.verdict(for: ProviderRejection(status: 529, retryAfter: nil)),
                       .retry(retryAfter: nil))
        for status in [400, 401, 403, 500] {
            XCTAssertEqual(RetryPolicy.verdict(for: ProviderRejection(status: status, retryAfter: nil)), .stop,
                           "\(status)")
        }
    }

    // MARK: The kind, its presets and the factory

    func testTheFactoryMakesTheProviderForEachKind() throws {
        let url = URL(string: "https://api.example.com/v1/x")!
        XCTAssertTrue(try CloudProviders.make(.openAICompatible, endpoint: url, model: "m", apiKey: "")
                      is OpenAICompatibleProvider)
        XCTAssertTrue(try CloudProviders.make(.anthropic, endpoint: url, model: "m", apiKey: "")
                      is AnthropicMessagesProvider)
        let native = try CloudProviders.make(.gemini, endpoint: url, model: "m", apiKey: "")
        XCTAssertTrue(native is GeminiProvider)
        XCTAssertEqual(native.endpoint.absoluteString,
                       "https://api.example.com/v1/x/models/m:streamGenerateContent?alt=sse")
        XCTAssertEqual(InferenceConfiguration().cloudProvider, .openAICompatible, "The default changed")
    }

    func testTheKindsStoredNamesAndPresetsAreStable() {
        // Stored in UserDefaults by Save provider: a renamed case would forget the user's choice.
        XCTAssertEqual(CloudProviderKind.allCases.map(\.rawValue), ["openAICompatible", "anthropic", "gemini"])
        XCTAssertEqual(CloudProviderPreset.groq.endpoint, "https://api.groq.com/openai/v1/chat/completions")
        XCTAssertEqual(CloudProviderPreset.groq.kind, .openAICompatible, "Groq needs no wire of its own")
        XCTAssertEqual(CloudProviderPreset.anthropic.endpoint, "https://api.anthropic.com/v1/messages")
        XCTAssertEqual(CloudProviderPreset.gemini.endpoint, "https://generativelanguage.googleapis.com/v1beta")
        XCTAssertEqual(CloudProviderKind.anthropic.modelPlaceholder, "Model ID, such as claude-opus-5-6")
    }

    func testPickingAKindFillsOnlyAnEmptyOrPresetEndpoint() {
        let anthropicEndpoint = CloudProviderPreset.anthropic.endpoint
        let geminiEndpoint = CloudProviderPreset.gemini.endpoint
        let groqEndpoint = CloudProviderPreset.groq.endpoint
        XCTAssertEqual(CloudProviderKind.anthropic.endpoint(replacing: ""), anthropicEndpoint)
        XCTAssertEqual(CloudProviderKind.gemini.endpoint(replacing: "  "), geminiEndpoint)
        XCTAssertEqual(CloudProviderKind.openAICompatible.endpoint(replacing: ""), "")
        // Another kind's preset is replaced, so a request never goes to a service in the wrong format.
        XCTAssertEqual(CloudProviderKind.gemini.endpoint(replacing: anthropicEndpoint), geminiEndpoint)
        XCTAssertEqual(CloudProviderKind.anthropic.endpoint(replacing: groqEndpoint), anthropicEndpoint)
        XCTAssertEqual(CloudProviderKind.openAICompatible.endpoint(replacing: geminiEndpoint), "")
        // The kind's own preset and the user's own endpoint are kept.
        XCTAssertEqual(CloudProviderKind.openAICompatible.endpoint(replacing: groqEndpoint), groqEndpoint)
        let gateway = "https://gateway.example/v1/messages"
        XCTAssertEqual(CloudProviderKind.anthropic.endpoint(replacing: gateway), gateway)
    }

    private func consenting() -> InferenceConfiguration {
        var configuration = InferenceConfiguration()
        configuration.mode = .cloud
        configuration.cloudEndpoint = "https://api.example.com/v1/chat/completions"
        configuration.cloudModel = "m"
        configuration.cloudConsent = true
        configuration.cloudContext = Set(ContextSource.allCases)
        return configuration
    }

    func testChoosingAnotherKindWithdrawsConsentAndSharing() {
        var configuration = consenting()
        configuration.chooseCloudProvider(.anthropic)
        XCTAssertEqual(configuration.cloudProvider, .anthropic)
        XCTAssertFalse(configuration.cloudConsent)
        XCTAssertEqual(configuration.cloudContext, [])
        XCTAssertEqual(configuration.cloudEndpoint, "https://api.example.com/v1/chat/completions",
                       "The user's own endpoint was overwritten")
        XCTAssertEqual(configuration.cloudModel, "m")
        XCTAssertEqual(configuration.mode, .cloud)

        // Picking the kind already chosen changes nothing.
        var same = consenting()
        same.chooseCloudProvider(.openAICompatible)
        XCTAssertTrue(same.cloudConsent)
        XCTAssertEqual(same.cloudContext, Set(ContextSource.allCases))
    }

    func testTheGroqPresetIsOpenAICompatibleAndWithdrawsConsent() {
        var configuration = consenting()
        configuration.cloudProvider = .gemini
        configuration.apply(.groq)
        XCTAssertEqual(configuration.cloudProvider, .openAICompatible)
        XCTAssertEqual(configuration.cloudEndpoint, "https://api.groq.com/openai/v1/chat/completions")
        XCTAssertFalse(configuration.cloudConsent)
        XCTAssertEqual(configuration.cloudContext, [])

        // Applying the preset already in place changes nothing.
        var applied = consenting()
        applied.cloudEndpoint = CloudProviderPreset.groq.endpoint
        applied.apply(.groq)
        XCTAssertTrue(applied.cloudConsent)
    }

    func testTheNewFailuresSayWhatHappenedPlainly() {
        let limit = InferenceFailure.cloudAnswerLimitReached.localizedDescription
        XCTAssertTrue(limit.contains("length limit of 8,192 tokens"), limit)
        XCTAssertTrue(limit.contains("partial"), limit)
        let refused = InferenceFailure.cloudRefused.localizedDescription
        XCTAssertTrue(refused.contains("declined to answer"), refused)
        XCTAssertTrue(refused.contains("partial"), refused)
    }
}
