// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// Job-description context: a job posting the user pastes, an optional context source beside the profile.
///
/// The text is untrusted. It is cut to `characterLimit` before it is used or saved, sent only as evidence
/// in the user message's `jobDescription` field (never in the question or the system prompt), masked by
/// the prompt's redaction like the profile, clipped like the profile when a prompt must shrink, and needs
/// its own cloud sharing permission (`ContextSource.jobDescription`).
public enum JobDescription {
    /// The most characters used or saved. Provisional: most postings are 2,000 to 6,000 characters.
    public static let characterLimit = 8_000
    /// The most UTF-8 bytes used or saved, which bounds text whose characters are unusually long.
    public static let byteLimit = 32_000
    /// The most bytes of it a prompt carries before it must shrink, as the profile's 8,000. It counts bytes,
    /// so a posting of `characterLimit` characters in accented or non-Latin text is clipped in the prompt; the
    /// Knowledge page says so (`JobDescriptionText`).
    public static let promptByteLimit = 8_000

    /// `raw` without surrounding white space, cut at a character boundary to at most `characterLimit`
    /// characters and `byteLimit` bytes. What the app attaches and saves.
    public static func prepared(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        var end = trimmed.startIndex
        var characters = 0
        var bytes = 0
        for index in trimmed.indices {
            let size = trimmed[index].utf8.count
            guard characters < characterLimit, bytes + size <= byteLimit else {
                break
            }
            characters += 1
            bytes += size
            end = trimmed.index(after: index)
        }
        return String(trimmed[..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Whether `prepared` leaves out part of `raw`, so the page can say that only the start is used.
    public static func isShortened(_ raw: String) -> Bool {
        prepared(raw) != raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The job description a prompt carries: none when a cloud prompt may not share it, else the request's
    /// text without surrounding white space. A cloud request is refused before this when it may not
    /// (`InferenceEngine.permitCloud`), so leaving it out here is a second line of defence, as for the profile.
    static func selected(_ request: InterviewRequest, cloudScope: Set<ContextSource>?) -> String {
        guard cloudScope?.contains(.jobDescription) ?? true else {
            return ""
        }
        return request.jobDescription.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension Prompt {
    /// Refuses a cloud prompt that carries a generated practice question derived from a source it may not
    /// share (DATA-9). The question cannot be left out the way an attachment is, because it is what the
    /// request is about. A cloud request is refused before this (`InferenceEngine.permitCloud`).
    static func checkPracticeQuestionScope(_ request: InterviewRequest, cloudScope: Set<ContextSource>?) throws {
        guard let cloudScope else {
            return
        }
        let missing = request.practiceQuestionSources.subtracting(cloudScope)
        guard missing.isEmpty else {
            let names = missing.map(\.sharingLabel).sorted().joined(separator: ", ")
            throw InferenceFailure.invalid("This generated question was derived from the \(names). "
                + "Allow sharing it or use local inference.")
        }
    }
}
