// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// The page a request comes from. Context attached on one page never travels with a
/// request from another page (DESK-6).
public enum RequestOrigin: String, Sendable, CaseIterable {
    case live
    case coding
    case mock
}

/// Context the user attached with the Live page's controls: OCR text from the selected
/// screen region, a reviewed image, the confirmed profile, transcript speech and the spoken
/// question the user reviewed.
public struct LiveAttachments: Sendable, Equatable {
    public var screen: String
    public var image: Data?
    public var profile: String
    public var transcript: String
    public var spokenQuestion: String

    public init(screen: String = "", image: Data? = nil, profile: String = "", transcript: String = "",
                spokenQuestion: String = "") {
        self.screen = screen
        self.image = image
        self.profile = profile
        self.transcript = transcript
        self.spokenQuestion = spokenQuestion
    }
}

/// A completed question and answer, and the page it came from. `id` matches the saved
/// entry, so that deleting the entry also removes the turn from later prompts.
public struct ConversationTurn: Sendable {
    public let id: UUID
    public let origin: RequestOrigin
    public let turn: InterviewTurn

    public init(id: UUID = UUID(), origin: RequestOrigin, turn: InterviewTurn) {
        self.id = id
        self.origin = origin
        self.turn = turn
    }
}

/// Builds the request for a question, deciding which context it may carry.
///
/// - Screen text, images and the profile are attached only to Live requests, because the
///   controls that attach them exist only on the Live page. Coding and Mock requests never
///   carry them, whatever those controls are set to.
/// - Earlier turns come only from the same page, so a coding answer does not feed into a
///   mock interview and the reverse.
///
/// Cloud requests are filtered again by the per-source cloud scope in `InferenceEngine`.
public enum RequestBuilder {
    /// Earlier turns from the same page passed to the prompt builder, which keeps the newest
    /// `InferenceConfiguration.historyTurns` of them (4 by default; this is the most).
    public static let historyLimit = 6

    /// The request for a rubric score of a practice answer (M5). It is built from the scoring
    /// request alone: it takes no conversation, so it can carry no earlier turn, and no attachment.
    /// Its mode is the practised track, and its question only marks it (`RubricPrompt.requestLabel`).
    public static func scoringRequest(_ scoring: RubricScoringRequest) -> InterviewRequest {
        InterviewRequest(question: RubricPrompt.requestLabel, mode: scoring.track, scoring: scoring)
    }

    public static func request(
        question: String,
        mode: InterviewMode,
        language: String,
        origin: RequestOrigin,
        conversation: [ConversationTurn],
        live: LiveAttachments
    ) -> InterviewRequest {
        let history = conversation
            .filter { $0.origin == origin }
            .suffix(historyLimit)
            .map(\.turn)
        guard origin == .live else {
            return InterviewRequest(question: question, mode: mode, language: language, history: Array(history))
        }
        // Attaching OCR text after capture has stopped leaves only line breaks (DESK-20).
        let hasScreenText = !live.screen.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return InterviewRequest(
            question: question,
            mode: mode,
            language: language,
            history: Array(history),
            resume: live.profile,
            screen: hasScreenText ? live.screen : "",
            image: live.image,
            transcript: live.transcript,
            spokenQuestion: live.spokenQuestion
        )
    }
}
