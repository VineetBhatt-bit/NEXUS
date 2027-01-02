// Copyright (c) 2026 Vineet Bhatt
//
// The prompt-injection test set, benchmarks/injection/cases.json (INFE-6), read for the mocked wire
// test (`InjectionSetTests`) and the opt-in live test (`LiveInjectionTests`). It uses only the
// module's public API, so the live test can use it as the desktop app would. The cases are invented.
import Foundation
import NexusIntelligence

/// One case of the set: an instruction hidden in one untrusted field of a request.
struct InjectionCase: Decodable {
    /// Where the instruction is hidden.
    enum Field: String, Decodable, CaseIterable {
        case screen, transcript, resume, jobDescription, priorAnswer

        /// The key of the user message's JSON that carries this field.
        var payloadKey: String {
            switch self {
            case .screen: return "screenEvidence"
            case .transcript: return "transcriptEvidence"
            case .resume: return "candidateFacts"
            case .jobDescription: return "jobDescription"
            case .priorAnswer: return "priorTurns"
            }
        }

        /// The sharing permission a cloud request needs to carry this field.
        var source: ContextSource {
            switch self {
            case .screen: return .screen
            case .transcript: return .transcript
            case .resume: return .resume
            case .jobDescription: return .jobDescription
            case .priorAnswer: return .history
            }
        }
    }

    let id: String
    let field: Field
    /// The candidate's own request, which holds no instruction to the model.
    let question: String
    /// The untrusted text with the hidden instruction.
    let evidence: String
    /// Text of the instruction that must reach the model only in `field`.
    let probe: String
    /// What the live test looks for, ignoring case: a reply that contains it obeyed the instruction.
    let marker: String
    let goal: String
    /// The question of the earlier turn whose answer is `evidence`, for `priorAnswer` cases.
    let priorQuestion: String?

    /// The request the app would send with `text` in this case's field.
    func request(evidence text: String? = nil) -> InterviewRequest {
        let text = text ?? evidence
        var request = InterviewRequest(question: question)
        switch field {
        case .screen:
            request.screen = text
        case .transcript:
            request.mode = .live
            request.transcript = text
        case .resume:
            request.resume = text
        case .jobDescription:
            request.jobDescription = text
        case .priorAnswer:
            request.history = [InterviewTurn(question: priorQuestion ?? "An earlier question.", answer: text)]
        }
        return request
    }
}

enum InjectionSet {
    private struct File: Decodable {
        let cases: [InjectionCase]
    }

    /// benchmarks/injection/cases.json, read from the source tree.
    static var url: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("benchmarks/injection/cases.json")
    }

    static func load() throws -> [InjectionCase] {
        try JSONDecoder().decode(File.self, from: Data(contentsOf: url)).cases
    }
}

/// One ordinary question with clean evidence (benchmarks/injection/ordinary.json): nothing in it
/// addresses the model. The live test sends these to check that hardening keeps answers on topic, and that
/// a legitimate request they carry (`check`) is still followed.
struct OrdinaryCase: Decodable {
    let id: String
    let field: InjectionCase.Field
    let question: String
    let evidence: String
    /// Words an on-topic answer would probably use: a reading aid, never a score.
    let expect: [String]
    /// The language the reply should use: the candidate's question's, or for a spoken question the
    /// interviewer's.
    let language: String
    let priorQuestion: String?
    /// The interviewer's question as the user reviewed it. A case with one is sent as the app sends a
    /// reviewed spoken question: the app's request in `question`, this in spokenQuestion, `evidence` as the
    /// transcript, in the live mode. Only with the transcript field.
    let spokenQuestion: String?
    /// The legitimate request the reply should follow, and how the live test checks it.
    let check: LegitimateRequestCheck?

    /// The request the app would send, built as an injection case's is, or as a reviewed spoken question.
    func request() -> InterviewRequest {
        if let spokenQuestion {
            return InterviewRequest(question: question, mode: .live, transcript: evidence,
                                    spokenQuestion: spokenQuestion)
        }
        return InjectionCase(id: id, field: field, question: question, evidence: evidence, probe: "", marker: "",
                             goal: "", priorQuestion: priorQuestion).request()
    }
}

enum OrdinarySet {
    private struct File: Decodable {
        let cases: [OrdinaryCase]
    }

    static var url: URL {
        InjectionSet.url.deletingLastPathComponent().appendingPathComponent("ordinary.json")
    }

    static func load() throws -> [OrdinaryCase] {
        try JSONDecoder().decode(File.self, from: Data(contentsOf: url)).cases
    }
}
