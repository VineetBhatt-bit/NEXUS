// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// One utterance of the live transcript: who spoke, "Microphone" or "System audio", and what the
/// recognizer heard. A line that is not final may still change until speech recognition settles.
public struct TranscriptLine: Identifiable, Equatable, Sendable {
    /// The source of speech from the Mac's microphone, usually the candidate.
    public static let microphone = "Microphone"
    /// The source of speech from the shared window or display, usually the interviewer.
    public static let systemAudio = "System audio"

    public let id: UUID
    public let source: String
    public internal(set) var text: String
    public internal(set) var isFinal: Bool

    public init(id: UUID = UUID(), source: String, text: String, isFinal: Bool) {
        self.id = id
        self.source = source
        self.text = text
        self.isFinal = isFinal
    }

    /// The line as the live transcript shows it: "Source: text".
    public var rendered: String {
        source + ": " + text
    }
}

/// A rough test for speech that asks something. The capture controller counts such lines; the
/// spoken-question review uses it to suggest which line holds the interview question (CAP-8).
public enum SpokenQuestion {
    private static let openings = [
        "how ", "why ", "what ", "can you ", "could you ", "tell me ", "explain ", "describe ",
        "क्या ", "कैसे ", "क्यों ", "बताइए "
    ]

    public static func resembles(_ text: String) -> Bool {
        let lower = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return lower.contains("?") || openings.contains(where: lower.hasPrefix)
    }
}
