// Copyright (c) 2026 Vineet Bhatt
import Foundation

// Pure readers of Ollama's JSON replies: no network. The text they return is shown to the user
// and never becomes an instruction, a prompt, a command or a process argument.

/// Ollama's model inventory (`GET /api/tags`).
enum OllamaInventory {
    private struct Reply: Decodable {
        let models: [ModelRecord]
    }

    /// The local chat models in a `/api/tags` reply, sorted by name. Cloud, remote, empty and
    /// completion-less models are left out (see `ModelRecord.localChat`).
    static func decode(_ data: Data) throws -> [LocalModel] {
        let models = try JSONDecoder().decode(Reply.self, from: data).models
        return models.compactMap(\.localChat).sorted { $0.name < $1.name }
    }
}

/// Why a reply from Ollama could not be used.
enum OllamaReplyFailure: Error, Equatable {
    /// The reply is not the JSON Ollama sends.
    case unreadable
    /// Ollama reported an error; the text is cleaned for display (`ModelText.message`).
    case reported(String)
    /// HTTP 404: Ollama has no model by that name, whatever the body says.
    case notFound
    /// An HTTP status outside 200–299, other than 404, with no readable error text.
    case status(Int)
    /// A one-token request ended without Ollama saying it was done.
    case unfinished
}

/// What Ollama's `POST /api/show` says about an installed model (model health check).
public struct ModelDetails: Sendable, Equatable {
    /// The weights' size in bytes, from the inventory: what memory-aware selection compares.
    public var fileSize: Int64
    /// The parameter count as Ollama labels it, such as "30.5B".
    public var parameterSize: String?
    /// The exact parameter count, from `general.parameter_count`.
    public var parameterCount: Int64?
    /// The quantisation, such as "Q4_K_M".
    public var quantization: String?
    /// The longest context the model was trained for, from `<architecture>.context_length`.
    public var contextLength: Int?
    /// The model family, such as "qwen3moe".
    public var family: String?
    /// What Ollama says the model can do, such as "completion" and "vision".
    public var capabilities: [String]

    public init(fileSize: Int64, parameterSize: String? = nil, parameterCount: Int64? = nil,
                quantization: String? = nil, contextLength: Int? = nil, family: String? = nil,
                capabilities: [String] = []) {
        self.fileSize = fileSize
        self.parameterSize = parameterSize
        self.parameterCount = parameterCount
        self.quantization = quantization
        self.contextLength = contextLength
        self.family = family
        self.capabilities = capabilities
    }

    /// The most capabilities kept from a reply.
    static let capabilityLimit = 16
    /// The largest context length accepted; anything larger is left out as implausible.
    static let contextLimit = 1 << 30

    /// The reply, read leniently: a label, capability or section of an unexpected type is left out
    /// rather than failing the whole reply. Only `error` is strict, so that a malformed error is never
    /// read as a success.
    private struct Reply: Decodable {
        struct Details: Decodable {
            var family: String?
            var parameter_size: String?
            var quantization_level: String?

            private enum CodingKeys: String, CodingKey {
                case family, parameter_size, quantization_level
            }

            init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                family = Reply.text(container, .family)
                parameter_size = Reply.text(container, .parameter_size)
                quantization_level = Reply.text(container, .quantization_level)
            }
        }

        var details: Details?
        var model_info: [String: InfoValue]?
        var capabilities: [String]?
        var error: String?

        private enum CodingKeys: String, CodingKey {
            case details, model_info, capabilities, error
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            details = (try? container.decodeIfPresent(Details.self, forKey: .details)) ?? nil
            model_info = (try? container.decodeIfPresent([String: InfoValue].self, forKey: .model_info)) ?? nil
            let listed = (try? container.decodeIfPresent([InfoValue].self, forKey: .capabilities)) ?? nil
            capabilities = listed.map { $0.compactMap(\.text) }
            error = try container.decodeIfPresent(String.self, forKey: .error)
        }

        /// The text at `key`, or nil when it is missing or not text.
        static func text<Key: CodingKey>(_ container: KeyedDecodingContainer<Key>, _ key: Key) -> String? {
            ((try? container.decodeIfPresent(InfoValue.self, forKey: key)) ?? nil)?.text
        }
    }

    /// One `model_info` value. Only whole numbers and text are read; anything else, such as a
    /// fraction, an array or a Boolean, is kept as `other` so that it cannot fail the reply.
    private enum InfoValue: Decodable {
        case integer(Int64)
        case text(String)
        case other

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let value = try? container.decode(Int64.self) {
                self = .integer(value)
            } else if let value = try? container.decode(String.self) {
                self = .text(value)
            } else {
                self = .other
            }
        }

        var integer: Int64? {
            if case .integer(let value) = self {
                return value
            }
            return nil
        }

        var text: String? {
            if case .text(let value) = self {
                return value
            }
            return nil
        }
    }

    /// Reads a `/api/show` reply for a model of `fileSize` bytes.
    ///
    /// Each field is checked on its own: a label that is empty, too long or holds control
    /// characters, and a count that is not positive, is left out. The reply is refused only when it
    /// is not a JSON object, carries Ollama's `error`, or describes nothing at all.
    ///
    /// - Throws: `OllamaReplyFailure.unreadable` or `.reported`.
    public init(ollamaShow data: Data, fileSize: Int64) throws {
        let reply: Reply
        do {
            reply = try JSONDecoder().decode(Reply.self, from: data)
        } catch {
            throw OllamaReplyFailure.unreadable
        }
        if let error = reply.error {
            throw OllamaReplyFailure.reported(ModelText.message(error))
        }
        guard reply.details != nil || reply.model_info != nil else {
            throw OllamaReplyFailure.unreadable
        }
        let info = reply.model_info ?? [:]
        var context: Int?
        if let architecture = ModelText.label(info["general.architecture"]?.text, limit: 64),
           let value = info[architecture + ".context_length"]?.integer, value > 0, value <= Self.contextLimit {
            context = Int(value)
        }
        let count = info["general.parameter_count"]?.integer
        let capabilities = (reply.capabilities ?? []).compactMap { ModelText.label($0) }
        self.init(fileSize: fileSize,
                  parameterSize: ModelText.label(reply.details?.parameter_size),
                  parameterCount: count.flatMap { $0 > 0 ? $0 : nil },
                  quantization: ModelText.label(reply.details?.quantization_level),
                  contextLength: context,
                  family: ModelText.label(reply.details?.family),
                  capabilities: Array(capabilities.prefix(Self.capabilityLimit)))
    }
}

/// Ollama's non-streaming `POST /api/generate` reply to the health check's one-token request.
enum OllamaGenerateReply {
    private struct Reply: Decodable {
        var done: Bool?
        var error: String?
        var total_duration: Int64?
    }

    /// How long Ollama says the request took, in seconds, or nil when it did not say.
    ///
    /// - Throws: `OllamaReplyFailure.unreadable`, `.reported` or `.unfinished`.
    static func seconds(_ data: Data) throws -> Double? {
        let reply: Reply
        do {
            reply = try JSONDecoder().decode(Reply.self, from: data)
        } catch {
            throw OllamaReplyFailure.unreadable
        }
        if let error = reply.error {
            throw OllamaReplyFailure.reported(ModelText.message(error))
        }
        guard reply.done == true else {
            throw OllamaReplyFailure.unfinished
        }
        guard let nanoseconds = reply.total_duration, nanoseconds >= 0 else {
            return nil
        }
        return Double(nanoseconds) / 1_000_000_000
    }

    /// The failure an HTTP error reply stands for: `notFound` for 404, which Ollama sends for a model
    /// it does not have; else Ollama's own error text when the body has one, such as "model requires
    /// more system memory …"; else the status.
    static func failure(status: Int, body: Data) -> OllamaReplyFailure {
        struct ErrorReply: Decodable {
            var error: String
        }
        guard status != 404 else {
            return .notFound
        }
        guard let reply = try? JSONDecoder().decode(ErrorReply.self, from: body) else {
            return .status(status)
        }
        let text = ModelText.message(reply.error)
        return text.isEmpty ? .status(status) : .reported(text)
    }
}

/// Text from Ollama prepared for display. It is shown, never followed.
enum ModelText {
    /// A short label such as "Q4_K_M", trimmed, or nil when it is missing, empty, longer than
    /// `limit` characters, or holds a control or format character (Unicode Cc and Cf).
    static func label(_ text: String?, limit: Int = 32) -> String? {
        guard let text else {
            return nil
        }
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.count <= limit,
              !trimmed.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else {
            return nil
        }
        return trimmed
    }

    /// An error message on one line: control and format characters (Unicode Cc and Cf) and line
    /// breaks become spaces, runs of white space become one space, and the text is cut to `limit`
    /// characters with an ellipsis.
    static func message(_ text: String, limit: Int = 200) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            let blank = CharacterSet.controlCharacters.contains(scalar)
                || CharacterSet.whitespacesAndNewlines.contains(scalar)
            scalars.append(blank ? " " : scalar)
        }
        let words = String(scalars).split(separator: " ", omittingEmptySubsequences: true)
        let line = words.joined(separator: " ")
        guard line.count > limit else {
            return line
        }
        return String(line.prefix(limit - 1)) + "…"
    }
}
