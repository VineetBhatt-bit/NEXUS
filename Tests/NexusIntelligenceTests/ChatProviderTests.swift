// Copyright (c) 2026 Vineet Bhatt
//
// The two chat providers (M5, provider abstraction). Pure unit tests: each builds a provider and
// reads what it writes. No network, no fake and no stub is used.
import CryptoKit
import Foundation
import XCTest
@testable import NexusIntelligence

final class ChatProviderTests: XCTestCase {
    private let messages = [Prompt.Message(role: "system", content: "S"), Prompt.Message(role: "user", content: "U")]
    /// A JPEG marker and one more byte: "/9j/AA==" in base64, which JSON writes as "\/9j\/AA==".
    private let jpeg = Data([0xff, 0xd8, 0xff, 0x00])
    /// Assembled, so a secret scanner does not read it as a key.
    private let fakeKey = "test-" + "credential"

    private func ollama() throws -> OllamaChatProvider {
        let model = LocalModel(name: "m", size: 1, supportsVision: true)
        let budget = try LocalBudget(model: model, requestedContext: 4_096, requestedOutput: 1_024, image: false)
        return OllamaChatProvider(endpoint: URL(string: "http://127.0.0.1:11434/api/chat")!, model: "m",
                                  budget: budget)
    }

    private func cloud(key: String = "") -> OpenAICompatibleProvider {
        OpenAICompatibleProvider(endpoint: URL(string: "https://api.example.com/v1/chat/completions")!,
                                 model: "m", apiKey: key)
    }

    private func text(_ data: Data) -> String {
        String(decoding: data, as: UTF8.self)
    }

    private func response(_ status: Int, headers: [String: String] = [:]) -> HTTPURLResponse {
        HTTPURLResponse(url: URL(string: "https://api.example.com/v1/chat/completions")!, statusCode: status,
                        httpVersion: "HTTP/1.1", headerFields: headers)!
    }

    // MARK: Bodies, byte for byte as the engine wrote them before the providers existed

    func testTheOllamaBodyKeepsTheWindowAndRefusesToTruncate() throws {
        let plain = try ollama().body(messages: messages, image: nil)
        XCTAssertEqual(text(plain), #"{"keep_alive":"5m","messages":[{"content":"S","role":"system"},"#
                       + #"{"content":"U","role":"user"}],"model":"m","options":{"num_ctx":4096,"num_predict":1024},"#
                       + #""shift":false,"stream":true,"truncate":false}"#)
        let withImage = try ollama().body(messages: messages, image: jpeg)
        XCTAssertEqual(text(withImage), #"{"keep_alive":"5m","messages":[{"content":"S","role":"system"},"#
                       + #"{"content":"U","images":["\/9j\/AA=="],"role":"user"}],"model":"m","#
                       + #""options":{"num_ctx":4096,"num_predict":1024},"shift":false,"stream":true,"#
                       + #""truncate":false}"#)
    }

    func testTheCloudBodyIsAChatCompletionsRequestWithNoLocalOptions() throws {
        let plain = try cloud().body(messages: messages, image: nil)
        XCTAssertEqual(text(plain), #"{"messages":[{"content":"S","role":"system"},{"content":"U","role":"user"}],"#
                       + #""model":"m","stream":true}"#)
        let withImage = try cloud().body(messages: messages, image: jpeg)
        XCTAssertEqual(text(withImage), #"{"messages":[{"content":"S","role":"system"},{"content":[{"text":"U","#
                       + #""type":"text"},{"image_url":{"url":"data:image\/jpeg;base64,\/9j\/AA=="},"#
                       + #""type":"image_url"}],"role":"user"}],"model":"m","stream":true}"#)
    }

    func testOnlyAReviewedJPEGOfAtMostThreeMegabytesIsAttached() throws {
        let png = Data([0x89, 0x50, 0x4e, 0x47])
        var oversized = Data([0xff, 0xd8, 0xff])
        oversized.append(Data(count: 3_000_000 - 2))
        var largest = Data([0xff, 0xd8, 0xff])
        largest.append(Data(count: 3_000_000 - 3))
        for image in [png, oversized] {
            for provider in [try ollama() as any ChatProvider, cloud()] {
                XCTAssertThrowsError(try provider.body(messages: messages, image: image)) { error in
                    guard case InferenceFailure.invalid(let message) = error else {
                        return XCTFail("Unexpected error \(error)")
                    }
                    XCTAssertEqual(message, "Attach a reviewed JPEG image of 3 MB or less.")
                }
            }
        }
        XCTAssertNoThrow(try ollama().body(messages: messages, image: largest))
        XCTAssertNoThrow(try cloud().body(messages: messages, image: largest))
    }

    // MARK: Requests

    func testTheOllamaRequestCarriesNoCredential() throws {
        let provider = try ollama()
        let body = Data("{}".utf8)
        let request = provider.request(body: body)
        XCTAssertEqual(request.url, provider.endpoint)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/x-ndjson")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(request.httpBody, body)
    }

    func testTheCloudRequestSendsTheKeyOnlyAsABearerCredential() {
        let body = Data("{}".utf8)
        let keyed = cloud(key: fakeKey).request(body: body)
        XCTAssertEqual(keyed.url?.absoluteString, "https://api.example.com/v1/chat/completions")
        XCTAssertEqual(keyed.httpMethod, "POST")
        XCTAssertEqual(keyed.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(keyed.value(forHTTPHeaderField: "Accept"), "text/event-stream")
        XCTAssertEqual(keyed.value(forHTTPHeaderField: "Authorization"), "Bearer " + fakeKey)
        XCTAssertEqual(keyed.httpBody, body)
        XCTAssertNil(cloud().request(body: body).value(forHTTPHeaderField: "Authorization"))
    }

    func testOnlyTheOllamaProtocolIsLocalWhateverTheHost() throws {
        XCTAssertTrue(try ollama().isLocal)
        XCTAssertEqual(try ollama().wire, .ollama)
        // A cloud endpoint on a loopback address is still a cloud route (CRIT-2).
        let loopback = OpenAICompatibleProvider(endpoint: URL(string: "https://127.0.0.1/v1/chat/completions")!,
                                                model: "m", apiKey: "")
        XCTAssertFalse(loopback.isLocal)
        XCTAssertEqual(loopback.wire, .cloud)
    }

    func testTheCacheSeesADigestOfTheCredentialNeverTheCredential() throws {
        let keyed = cloud(key: fakeKey).credentialDigest
        XCTAssertEqual(keyed, Data(SHA256.hash(data: Data(fakeKey.utf8))))
        XCTAssertNil(keyed.range(of: Data(fakeKey.utf8)))
        XCTAssertNotEqual(keyed, cloud(key: fakeKey + "2").credentialDigest)
        XCTAssertEqual(try ollama().credentialDigest, cloud().credentialDigest, "Both digest empty text")
    }

    // MARK: Refusals

    func testOllamaExplainsOnlyAnHTTP400InItsBody() throws {
        let provider = try ollama()
        XCTAssertEqual(provider.refusalBodyLimit(status: 400), 16_384)
        for status in [401, 404, 429, 500, 503] {
            XCTAssertEqual(provider.refusalBodyLimit(status: status), 0)
        }
        let refusal = #"{"error":"{\"error\":{\"code\":400,\"type\":\"exceed_context_size_error\","#
            + #"\"n_prompt_tokens\":2028,\"n_ctx\":1024}}"}"#
        guard case InferenceFailure.contextRefused(2_028, 1_024) = provider.failure(for: response(400),
                                                                                   body: Data(refusal.utf8)) else {
            return XCTFail("A context refusal was not read")
        }
        // Ollama's other refusals stay unchanged by INT-7: the status alone, with no excerpt.
        guard case InferenceFailure.rejected(400, nil) = provider.failure(for: response(400),
                                                                          body: Data(#"{"error":"bad"}"#.utf8)) else {
            return XCTFail("Another 400 was not reported by its status")
        }
        guard case InferenceFailure.rejected(503, nil) = provider.failure(for: response(503), body: Data()) else {
            return XCTFail("A 503 was not reported by its status")
        }
    }

    func testTheCloudProviderReportsTheStatusAndRetryAfterAndAnExcerptOfTheBody() {
        let provider = cloud(key: fakeKey)
        for status in [400, 429, 500, 503] {
            XCTAssertEqual(provider.refusalBodyLimit(status: status), ProviderErrorExcerpt.bodyByteLimit)
        }
        let limited = provider.failure(for: response(429, headers: ["Retry-After": "7"]), body: Data())
        XCTAssertEqual(limited as? ProviderRejection, ProviderRejection(status: 429, retryAfter: 7))
        let unavailable = provider.failure(for: response(503), body: Data())
        XCTAssertEqual(unavailable as? ProviderRejection, ProviderRejection(status: 503, retryAfter: nil))
        // INT-7: the reply's message, with the request's own credential masked wherever it appears.
        let echoed = Data(#"{"error":{"message":"Key "#.utf8) + Data(fakeKey.utf8) + Data(#" is not valid."}}"#.utf8)
        let refused = provider.failure(for: response(401), body: echoed) as? ProviderRejection
        XCTAssertEqual(refused?.excerpt?.text, "Key [redacted] is not valid.")
        XCTAssertEqual(refused?.status, 401)
    }
}
