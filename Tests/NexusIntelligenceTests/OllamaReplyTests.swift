// Copyright (c) 2026 Vineet Bhatt
//
// Reading Ollama's `/api/tags`, `/api/show` and `/api/generate` replies, as pure logic. Not mocked:
// no network, Ollama or fake is involved. The recorded replies come from Ollama 0.34.2 on the
// development Mac (2026-12-30); every other reply is hand-written and labelled so.
import Foundation
import XCTest
@testable import NexusIntelligence

/// Replies recorded from the real Ollama service.
enum RecordedOllama {
    /// `GET /api/tags`, verbatim.
    static let tags = #"{"models":[{"name":"qwen3-coder:30b","model":"qwen3-coder:30b","#
        + #""modified_at":"2026-10-08T22:04:57.573831493+05:30","size":18556700761,"#
        + #""digest":"06c1097efce0431c2045fe7b2e5108366e43bee1b4603a7aded8f21689e90bca","#
        + #""details":{"parent_model":"","format":"gguf","family":"qwen3moe","families":["qwen3moe"],"#
        + #""parameter_size":"30.5B","quantization_level":"Q4_K_M","context_length":262144,"#
        + #""embedding_length":2048},"capabilities":["completion","tools"]}]}"#

    /// `POST /api/show` for `qwen3-coder:30b`, trimmed: the `license` and `modelfile` texts (about
    /// 23 KB) are left out; everything else is verbatim, the empty tokenizer arrays included.
    static let show = #"{"parameters":"stop                           \"<|im_start|>\"\n"#
        + #"stop                           \"<|im_end|>\"\nstop                           \"<|endoftext|>\"\n"#
        + #"temperature                    0.7\ntop_k                          20\n"#
        + #"top_p                          0.8\nrepeat_penalty                 1.05","#
        + #""template":"{{ .Prompt }}","#
        + #""details":{"parent_model":"","format":"gguf","family":"qwen3moe","families":["qwen3moe"],"#
        + #""parameter_size":"30.5B","quantization_level":"Q4_K_M"},"#
        + #""model_info":{"general.architecture":"qwen3moe","general.basename":"Qwen3-Coder","#
        + #""general.file_type":15,"general.finetune":"Instruct","general.license":"apache-2.0","#
        + #""general.license.link":"https://huggingface.co/Qwen/Qwen3-Coder-30B-A3B-Instruct/blob/main/LICENSE","#
        + #""general.parameter_count":30532122624,"general.quantization_version":2,"#
        + #""general.size_label":"30B-A3B","general.tags":["text-generation"],"general.type":"model","#
        + #""qwen3moe.attention.head_count":32,"qwen3moe.attention.head_count_kv":4,"#
        + #""qwen3moe.attention.key_length":128,"qwen3moe.attention.layer_norm_rms_epsilon":1e-06,"#
        + #""qwen3moe.attention.value_length":128,"qwen3moe.block_count":48,"#
        + #""qwen3moe.context_length":262144,"qwen3moe.embedding_length":2048,"#
        + #""qwen3moe.expert_count":128,"qwen3moe.expert_feed_forward_length":768,"#
        + #""qwen3moe.expert_shared_feed_forward_length":0,"qwen3moe.expert_used_count":8,"#
        + #""qwen3moe.feed_forward_length":5472,"qwen3moe.rope.freq_base":10000000,"#
        + #""tokenizer.ggml.add_bos_token":false,"tokenizer.ggml.eos_token_id":151645,"#
        + #""tokenizer.ggml.merges":[],"tokenizer.ggml.model":"gpt2","#
        + #""tokenizer.ggml.padding_token_id":151643,"tokenizer.ggml.pre":"qwen2","#
        + #""tokenizer.ggml.token_type":[],"tokenizer.ggml.tokens":[]},"#
        + #""capabilities":["completion","tools"],"modified_at":"2026-10-08T22:04:57.573831493+05:30"}"#

    static let coderSize: Int64 = 18_556_700_761
}

final class OllamaReplyTests: XCTestCase {
    private func data(_ text: String) -> Data {
        Data(text.utf8)
    }

    private func show(_ text: String) throws -> ModelDetails {
        try ModelDetails(ollamaShow: data(text), fileSize: 7)
    }

    // MARK: /api/tags

    func testTheRecordedInventoryIsRead() throws {
        let models = try OllamaInventory.decode(data(RecordedOllama.tags))
        XCTAssertEqual(models.count, 1)
        let coder = try XCTUnwrap(models.first)
        XCTAssertEqual(coder.name, "qwen3-coder:30b")
        XCTAssertEqual(coder.size, RecordedOllama.coderSize)
        XCTAssertFalse(coder.supportsVision)
        XCTAssertEqual(coder.contextLength, 262_144)
        XCTAssertEqual(coder.parameterSize, "30.5B")
        XCTAssertEqual(coder.quantization, "Q4_K_M")
    }

    /// Hand-written. A label of an unexpected type or form is left out; it must not drop the model
    /// or fail the whole inventory, which would leave the app with no local model.
    func testInventoryLabelsThatAreNotPlainTextAreLeftOut() throws {
        let entries = [
            #"{"name":"a:1b","size":10,"details":{"format":"gguf","parameter_size":30,"quantization_level":"Q4_0"}}"#,
            #"{"name":"b:1b","size":10,"details":{"format":"gguf","parameter_size":"1B","#
                + #""quantization_level":"Q4\nK"}}"#,
            #"{"name":"c:1b","size":10,"details":{"format":"gguf","parameter_size":"","quantization_level":null}}"#,
            #"{"name":"d:1b","size":10,"details":{"format":"gguf","parameter_size":"  7B  ","#
                + #""quantization_level":"Q4_K_M_with_a_label_longer_than_thirty_two"}}"#,
            #"{"name":"e:1b","size":10,"details":{"format":"gguf","quantization_level":"Q8\u202E0"}}"#,
        ]
        let models = try OllamaInventory.decode(data(#"{"models":["# + entries.joined(separator: ",") + "]}"))
        XCTAssertEqual(models.map(\.name), ["a:1b", "b:1b", "c:1b", "d:1b", "e:1b"])
        XCTAssertEqual(models.map(\.parameterSize), [nil, "1B", nil, "7B", nil])
        XCTAssertEqual(models.map(\.quantization), ["Q4_0", nil, nil, nil, nil],
                       "A line break, an empty or overlong label and a bidirectional override are left out")
    }

    /// Hand-written. The inventory's existing rules are unchanged: a cloud, empty or format-less
    /// model is not a local chat model, and the list is sorted by name.
    func testTheInventoryStillLeavesOutModelsThatAreNotLocalChatModels() throws {
        let reply = #"{"models":["#
            + #"{"name":"z-local:1b","size":10,"details":{"format":"gguf"}},"#
            + #"{"name":"gpt-oss:120b-cloud","size":10,"details":{"format":"gguf"}},"#
            + #"{"name":"empty:1b","size":0,"details":{"format":"gguf"}},"#
            + #"{"name":"noformat:1b","size":10,"details":{}},"#
            + #"{"name":"embed:1b","size":10,"details":{"format":"gguf"},"capabilities":["embedding"]},"#
            + #"{"name":"a-local:1b","size":10,"details":{"format":"gguf"},"capabilities":["completion","vision"]}"#
            + #"]}"#
        let models = try OllamaInventory.decode(data(reply))
        XCTAssertEqual(models.map(\.name), ["a-local:1b", "z-local:1b"])
        XCTAssertEqual(models.map(\.supportsVision), [true, false])
        XCTAssertThrowsError(try OllamaInventory.decode(data("not json")))
    }

    /// Hand-written. Regression (models review, finding 4, pre-existing): a format or context length of an
    /// unexpected type in one model failed the whole `/api/tags` reply, so no local model was listed.
    func testOneModelsWrongTypedFormatOrContextLengthLeavesTheRestOfTheInventory() throws {
        let reply = #"{"models":["#
            + #"{"name":"a:1b","size":10,"details":{"format":"gguf","context_length":"4096"}},"#
            + #"{"name":"b:1b","size":10,"details":{"format":7}},"#
            + #"{"name":"c:1b","size":10,"details":{"format":"gguf","context_length":8192}}"#
            + #"]}"#
        let models = try OllamaInventory.decode(data(reply))
        XCTAssertEqual(models.map(\.name), ["a:1b", "c:1b"], "A model without a readable format was listed")
        XCTAssertEqual(models.map(\.contextLength), [nil, 8192])
    }

    // MARK: /api/show

    func testTheRecordedShowReplyIsRead() throws {
        let details = try ModelDetails(ollamaShow: data(RecordedOllama.show), fileSize: RecordedOllama.coderSize)
        XCTAssertEqual(details, ModelDetails(fileSize: RecordedOllama.coderSize, parameterSize: "30.5B",
                                             parameterCount: 30_532_122_624, quantization: "Q4_K_M",
                                             contextLength: 262_144, family: "qwen3moe",
                                             capabilities: ["completion", "tools"]))
    }

    /// Hand-written. A reply that describes nothing, or carries Ollama's error, is refused.
    func testShowRepliesThatDescribeNothingAreRefused() {
        for reply in ["{}", "[]", "not json", #"{"capabilities":["completion"]}"#, ""] {
            XCTAssertThrowsError(try show(reply), reply) {
                XCTAssertEqual($0 as? OllamaReplyFailure, .unreadable, reply)
            }
        }
        XCTAssertThrowsError(try show(#"{"error":"model 'gone:7b' not found"}"#)) {
            XCTAssertEqual($0 as? OllamaReplyFailure, .reported("model 'gone:7b' not found"))
        }
    }

    /// Hand-written. Each field is checked on its own; a bad one is left out and the rest is kept.
    func testShowFieldsAreCheckedOneByOne() throws {
        func info(_ fields: String) -> String {
            #"{"details":{"parameter_size":"8B"},"model_info":{"# + fields + "}}"
        }
        let arch = #""general.architecture":"llama","#
        XCTAssertEqual(try show(info(arch + #""llama.context_length":131072"#)).contextLength, 131_072)
        XCTAssertNil(try show(info(arch + #""llama.context_length":-1"#)).contextLength)
        XCTAssertNil(try show(info(arch + #""llama.context_length":0"#)).contextLength)
        XCTAssertNil(try show(info(arch + #""llama.context_length":"131072""#)).contextLength, "Text is not a count")
        XCTAssertNil(try show(info(arch + #""llama.context_length":true"#)).contextLength, "A Boolean is not a count")
        XCTAssertNil(try show(info(arch + #""llama.context_length":131072.5"#)).contextLength)
        XCTAssertNil(try show(info(arch + #""llama.context_length":2147483648"#)).contextLength, "Implausibly long")
        XCTAssertNil(try show(info(#""llama.context_length":131072"#)).contextLength, "No architecture")
        XCTAssertNil(try show(info(#""general.architecture":"lla\nma","lla\nma.context_length":4096"#)).contextLength)
        XCTAssertNil(try show(info(arch + #""qwen2.context_length":4096"#)).contextLength,
                     "Another architecture's length")

        XCTAssertEqual(try show(info(#""general.parameter_count":8030261248"#)).parameterCount, 8_030_261_248)
        XCTAssertNil(try show(info(#""general.parameter_count":0"#)).parameterCount)
        XCTAssertNil(try show(info(#""general.parameter_count":-8"#)).parameterCount)
        XCTAssertEqual(try show(info("")).parameterSize, "8B", "An empty model_info still has details")

        let many = (1...20).map { "\"c\($0)\"" }.joined(separator: ",")
        let capabilities = try show(#"{"details":{},"capabilities":["# + many + #","bad\u0007"]}"#).capabilities
        XCTAssertEqual(capabilities.count, ModelDetails.capabilityLimit)
        XCTAssertEqual(capabilities.first, "c1")
        XCTAssertFalse(capabilities.contains { $0.contains("bad") })
        XCTAssertEqual(try show(#"{"details":{"quantization_level":"Q4\u202EK"}}"#).quantization, nil)
    }

    /// Hand-written. Regression (models review, finding 1): one value of an unexpected type, a number for
    /// a label or a number among the capabilities, failed the whole reply, so the model was reported as
    /// not responding instead of having that one field left out.
    func testShowFieldsOfAnUnexpectedTypeAreLeftOutAlone() throws {
        let mixed = try show(#"{"details":{"parameter_size":30,"quantization_level":"Q4"},"#
                             + #""capabilities":["completion",1,null,{"a":1}]}"#)
        XCTAssertNil(mixed.parameterSize)
        XCTAssertEqual(mixed.quantization, "Q4")
        XCTAssertEqual(mixed.capabilities, ["completion"])

        let nulls = try show(#"{"details":{"family":null,"parameter_size":"8B"},"capabilities":"completion"}"#)
        XCTAssertNil(nulls.family)
        XCTAssertEqual(nulls.parameterSize, "8B")
        XCTAssertEqual(nulls.capabilities, [], "Capabilities that are not a list are left out")

        let info = try show(#"{"details":"8B","model_info":{"general.parameter_count":8030261248}}"#)
        XCTAssertEqual(info.parameterCount, 8_030_261_248, "Details that are not an object failed the reply")
        XCTAssertNil(info.parameterSize)

        // A section of the wrong type still counts as describing nothing, and an error is never ignored.
        XCTAssertThrowsError(try show(#"{"details":"8B","model_info":[1]}"#)) {
            XCTAssertEqual($0 as? OllamaReplyFailure, .unreadable)
        }
        XCTAssertThrowsError(try show(#"{"details":{},"error":7}"#)) {
            XCTAssertEqual($0 as? OllamaReplyFailure, .unreadable, "A malformed error was read as a success")
        }
    }

    // MARK: /api/generate

    /// Hand-written in the shape of Ollama's non-streaming `/api/generate` reply.
    func testOneTokenReplies() throws {
        let done = #"{"model":"m","response":"OK","done":true,"done_reason":"length","total_duration":2100000000}"#
        XCTAssertEqual(try XCTUnwrap(try OllamaGenerateReply.seconds(data(done))), 2.1, accuracy: 0.000_001)
        XCTAssertNil(try OllamaGenerateReply.seconds(data(#"{"done":true}"#)), "No duration given")
        XCTAssertNil(try OllamaGenerateReply.seconds(data(#"{"done":true,"total_duration":-5}"#)))
        XCTAssertThrowsError(try OllamaGenerateReply.seconds(data(#"{"done":false}"#))) {
            XCTAssertEqual($0 as? OllamaReplyFailure, .unfinished)
        }
        XCTAssertThrowsError(try OllamaGenerateReply.seconds(data(#"{"response":"OK"}"#))) {
            XCTAssertEqual($0 as? OllamaReplyFailure, .unfinished)
        }
        XCTAssertThrowsError(try OllamaGenerateReply.seconds(data(#"{"error":"out of memory","done":true}"#))) {
            XCTAssertEqual($0 as? OllamaReplyFailure, .reported("out of memory"))
        }
        XCTAssertThrowsError(try OllamaGenerateReply.seconds(data("{"))) {
            XCTAssertEqual($0 as? OllamaReplyFailure, .unreadable)
        }
    }

    /// Hand-written error bodies, the first in the form of Ollama's message for a model that needs
    /// more memory than is free.
    func testErrorRepliesKeepOllamasWords() {
        let memory = "model requires more system memory (19.1 GiB) than is available (12.3 GiB)"
        XCTAssertEqual(OllamaGenerateReply.failure(status: 500, body: data(#"{"error":""# + memory + #""}"#)),
                       .reported(memory))
        XCTAssertEqual(OllamaGenerateReply.failure(status: 404, body: data("404 page not found")), .notFound)
        XCTAssertEqual(OllamaGenerateReply.failure(status: 404, body: data(#"{"error":"model 'x' not found"}"#)),
                       .notFound, "Ollama's 404 for a missing model carries an error text")
        XCTAssertEqual(OllamaGenerateReply.failure(status: 500, body: data(#"{"error":" \n "}"#)), .status(500))
        XCTAssertEqual(OllamaGenerateReply.failure(status: 500, body: data(#"{"error":7}"#)), .status(500))
        XCTAssertEqual(OllamaGenerateReply.failure(status: 503, body: Data()), .status(503))
    }

    // MARK: Display text

    func testOllamasTextIsShownOnOneLineAndShort() {
        XCTAssertEqual(ModelText.message("line one\nline two\t\u{202E}reversed\u{0007}  end"),
                       "line one line two reversed end")
        XCTAssertEqual(ModelText.message("a\u{2028}b"), "a b", "A Unicode line separator is a line break")
        let long = String(repeating: "word ", count: 100)
        let cut = ModelText.message(long)
        XCTAssertEqual(cut.count, 200)
        XCTAssertTrue(cut.hasSuffix("…"))
        XCTAssertEqual(ModelText.message(String(repeating: "x", count: 200)).count, 200)
        XCTAssertFalse(ModelText.message(String(repeating: "x", count: 200)).hasSuffix("…"))

        XCTAssertEqual(ModelText.label(" Q4_K_M "), "Q4_K_M")
        XCTAssertNil(ModelText.label(nil))
        XCTAssertNil(ModelText.label("   "))
        XCTAssertNil(ModelText.label("Q4\u{200B}K"), "A zero-width space is a format character")
        XCTAssertEqual(ModelText.label(String(repeating: "x", count: 32)), String(repeating: "x", count: 32))
        XCTAssertNil(ModelText.label(String(repeating: "x", count: 33)))
    }
}
