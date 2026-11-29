// Copyright (c) 2026 Vineet Bhatt
import Foundation

enum WireProtocol { case ollama, cloud }

struct StreamRecord {
    let text: String
    let finished: Bool
}

struct StreamDecoder {
    let format: WireProtocol
    private var eventData: [String] = []
    private var eventSize = 0

    init(_ format: WireProtocol) { self.format = format }

    mutating func accept(_ line: String) throws -> StreamRecord? {
        switch format {
        case .ollama:
            guard !line.isEmpty else { return nil }
            return try parse(line)
        case .cloud:
            if line.isEmpty {
                guard !eventData.isEmpty else { return nil }
                let data = eventData.joined(separator: "\n")
                eventData.removeAll(keepingCapacity: true)
                eventSize = 0
                return try parse(data)
            }
            if line.hasPrefix("data:") {
                var value = line.dropFirst(5)
                if value.first == " " { value = value.dropFirst() }
                eventSize += value.utf8.count + 1
                guard eventSize <= 262_144 else { throw InferenceFailure.oversized }
                eventData.append(String(value))
            }
            return nil
        }
    }

    private func parse(_ data: String) throws -> StreamRecord {
        if format == .cloud && data.trimmingCharacters(in: .whitespaces) == "[DONE]" {
            return StreamRecord(text: "", finished: true)
        }
        guard let object = try? JSONSerialization.jsonObject(with: Data(data.utf8)) as? [String: Any] else {
            throw InferenceFailure.invalidStream
        }
        if object["error"] != nil { throw InferenceFailure.providerError }
        if format == .ollama {
            guard let done = object["done"] as? Bool else { throw InferenceFailure.invalidStream }
            if done, let reason = object["done_reason"] as? String, reason != "stop" { throw InferenceFailure.incomplete }
            let message = object["message"] as? [String: Any]
            return StreamRecord(text: message?["content"] as? String ?? "", finished: done)
        }
        guard let choices = object["choices"] as? [[String: Any]] else { throw InferenceFailure.invalidStream }
        if let reason = choices.first?["finish_reason"] as? String, reason != "stop" { throw InferenceFailure.incomplete }
        let delta = choices.first?["delta"] as? [String: Any]
        return StreamRecord(text: delta?["content"] as? String ?? delta?["refusal"] as? String ?? "", finished: false)
    }
}

/// Consume one bounded line at a time. The caller's awaited token handler provides backpressure.
func receiveLines(_ bytes: URLSession.AsyncBytes, limit: Int,
                  consume: (String) async throws -> Bool) async throws -> Bool {
    var line = Data()
    var total = 0
    for try await byte in bytes {
        total += 1
        guard total <= limit else { throw InferenceFailure.oversized }
        if byte == 10 {
            if line.last == 13 { line.removeLast() }
            guard let text = String(data: line, encoding: .utf8) else { throw InferenceFailure.invalidStream }
            if try await consume(text) { return true }
            line.removeAll(keepingCapacity: true)
        } else {
            guard line.count < 262_144 else { throw InferenceFailure.oversized }
            line.append(byte)
        }
    }
    if !line.isEmpty {
        if line.last == 13 { line.removeLast() }
        guard let text = String(data: line, encoding: .utf8) else { throw InferenceFailure.invalidStream }
        if try await consume(text) { return true }
    }
    return false
}

final class NoRedirect: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
