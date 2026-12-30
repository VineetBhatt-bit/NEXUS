// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// A request for one new practice question for a Mock studio track (the generated question bank).
public struct QuestionBankRequest: Sendable, Equatable {
    /// The Mock studio's track. Its name, an app constant, is the only text of the request besides the app's.
    public var track: InterviewMode
    /// The job description, when the user chose to include it, else empty. Untrusted evidence.
    public var jobDescription: String

    public init(track: InterviewMode, jobDescription: String = "") {
        self.track = track
        self.jobDescription = jobDescription
    }
}

/// A practice question the model generated, as a later request carries it: a review of an answer to it,
/// or a rubric score of that answer.
public struct PracticeQuestion: Sendable, Equatable {
    /// The question as `QuestionBank.extract` reduced it. Model output: untrusted, never checked.
    public let text: String
    /// What the request that generated it sent: the sources it was derived from (DATA-9).
    public let sources: Set<ContextSource>

    public init(text: String, sources: Set<ContextSource>) {
        self.text = text
        self.sources = sources
    }
}

/// The generated question bank: "New question" on the Mock page asks the model for one practice question
/// for the chosen track, with the job description when the user includes it.
///
/// The request goes the way every answer goes, with the session's cloud consent and the sharing switches.
/// The reply is model output. It is reduced to one plain line by `extract` and shown as a generated,
/// unchecked question; it never becomes an instruction. A later request carries it in its own field
/// (`InterviewRequest.practiceQuestion`) or as a rubric score's question, both untrusted data.
public enum QuestionBank {
    /// What the request is called in the app's own records, such as the session's request count.
    public static let requestLabel = "New practice question"
    /// The longest question kept, in characters. A longer one is cut at a word and ends with "…".
    public static let characterLimit = 300

    /// The app's own request. It names the track, an app constant, and holds no user or model text: the job
    /// description travels as evidence in its own field.
    public static func prompt(for track: InterviewMode, usesJobDescription: Bool) -> String {
        let basis = usesJobDescription ? "Base it on the role described in jobDescription. " : ""
        return "Ask me one new practice interview question for the \(track.rawValue) track. " + basis
            + "Reply with the question alone, on one line, with no answer, heading, numbering or other text."
    }

    /// The one question a model reply holds, or nil when it holds none.
    ///
    /// The reply is untrusted. A leading `<think>` block is dropped. Then the first line that still has
    /// text after cleaning is kept: control characters become spaces, format characters (such as bidi
    /// controls and zero-width spaces) are removed, white space is collapsed, and a leading heading, list
    /// or numbering mark, a "Question:" label, and wrapping emphasis or quotes are taken off. Lines are
    /// split at every line break Unicode defines, so a lone carriage return or U+2028 cannot hide a second
    /// line. The result is at most `characterLimit` characters.
    public static func extract(_ reply: String) -> String? {
        let lines = withoutThinking(reply).components(separatedBy: .newlines)
        for line in lines {
            let text = cleaned(line)
            if !text.isEmpty {
                return capped(text)
            }
        }
        return nil
    }

    /// `reply` without a leading `<think>…</think>` block. An unclosed block leaves nothing.
    static func withoutThinking(_ reply: String) -> String {
        let start = reply.drop { $0.isWhitespace }
        guard start.hasPrefix("<think>") else {
            return reply
        }
        guard let end = start.range(of: "</think>") else {
            return ""
        }
        return String(start[end.upperBound...])
    }

    /// One line as plain text with its marks taken off, or "" when nothing is left.
    static func cleaned(_ line: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in line.unicodeScalars {
            switch scalar.properties.generalCategory {
            case .control:
                scalars.append(" ")
            case .format:
                continue
            default:
                scalars.append(scalar)
            }
        }
        var text = collapsed(String(scalars))
        // Marks can nest, as in "1. **Question:** …", so they come off until none is left.
        for _ in 0..<8 {
            let next = collapsed(withoutOneMark(text))
            if next == text {
                break
            }
            text = next
        }
        return text
    }

    /// Runs of white space as one space, and none at either end.
    private static func collapsed(_ text: String) -> String {
        text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// The pairs that may wrap the whole line: emphasis, code and quotation marks.
    private static let wrappers: [(String, String)] = [
        ("**", "**"), ("__", "__"), ("*", "*"), ("_", "_"), ("`", "`"),
        ("\"", "\""), ("\u{201C}", "\u{201D}"), ("'", "'"), ("\u{2018}", "\u{2019}"), ("\u{00AB}", "\u{00BB}"),
    ]

    /// `text` with one leading mark or label, or one wrapping pair, taken off.
    private static func withoutOneMark(_ text: String) -> String {
        for (open, close) in wrappers where text.count > open.count + close.count
            && text.hasPrefix(open) && text.hasSuffix(close) {
            return String(text.dropFirst(open.count).dropLast(close.count))
        }
        // A heading, bullet or number, such as "## ", "- ", "1. " or "2) ". "2.5 million" keeps its number.
        let mark = #/^(?:[#]{1,6}|[-*•+]|\d{1,3}[.)])\s+/#
        if let match = text.prefixMatch(of: mark) {
            return String(text[match.range.upperBound...])
        }
        // A label, plain or emphasised: "Question:", "Q:", "Question 3:", "**Question:**".
        let label = #/^(?:\*\*|__)?(?i:question|q)(?:\s*[#]?\d{1,3})?\s*[:：]\s*(?:\*\*|__)?/#
        if let match = text.prefixMatch(of: label) {
            return String(text[match.range.upperBound...])
        }
        return text
    }

    /// `text` within `characterLimit` characters: cut at the last space in the final stretch when there is
    /// one, and ended with "…" when anything was cut.
    private static func capped(_ text: String) -> String {
        guard text.count > characterLimit else {
            return text
        }
        let kept = text.prefix(characterLimit - 1)
        let tail = kept.suffix(60)
        let cut = tail.lastIndex(of: " ").map { kept[..<$0] } ?? kept
        return cut.trimmingCharacters(in: .whitespaces) + "…"
    }
}

public extension RequestBuilder {
    /// The request for one new practice question (question bank). It is built from the question bank request
    /// alone: it takes no conversation, so it carries no earlier turn, and no attachment but the job
    /// description the user included, cut to `JobDescription.characterLimit`. Its mode is the Mock studio's
    /// interviewer, whose instructions ask one question without its answer.
    static func questionRequest(_ bank: QuestionBankRequest) -> InterviewRequest {
        let job = JobDescription.prepared(bank.jobDescription)
        let prompt = QuestionBank.prompt(for: bank.track, usesJobDescription: !job.isEmpty)
        var request = InterviewRequest(question: prompt, mode: .mock)
        request.jobDescription = job
        // Each press asks for a new question, so the reply never comes from the answer cache.
        request.freshReply = true
        return request
    }

    /// `request(question:mode:language:origin:conversation:live:)`, and on a Mock request the generated
    /// practice question it reviews, as untrusted evidence with the sources it was derived from. Requests
    /// from other pages never carry one (DESK-6).
    static func request(
        question: String,
        mode: InterviewMode,
        language: String,
        origin: RequestOrigin,
        conversation: [ConversationTurn],
        live: LiveAttachments,
        practice: PracticeQuestion?
    ) -> InterviewRequest {
        var built = request(question: question, mode: mode, language: language, origin: origin,
                            conversation: conversation, live: live)
        if origin == .mock, let practice {
            built.practiceQuestion = practice.text
            built.practiceQuestionSources = practice.sources
        }
        return built
    }

    /// `scoringRequest(_:)` for an answer to a generated practice question: the scoring request already holds
    /// the question as data, so this adds only the sources it was derived from (DATA-9).
    static func scoringRequest(_ scoring: RubricScoringRequest, practice: PracticeQuestion?) -> InterviewRequest {
        var built = scoringRequest(scoring)
        built.practiceQuestionSources = practice?.sources ?? []
        return built
    }
}
