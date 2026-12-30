// Copyright (c) 2026 Vineet Bhatt
import Foundation
import NexusIntelligence

/// One reviewed practice answer.
struct MockReview: Identifiable {
    let id = UUID()
    let question: String
    let response: String
    let feedback: String
    /// How the review's request went, for the session report. Nil when it was not recorded.
    var run: RunRecord?
}

/// One practice answer scored against the rubric (M5): what was asked and answered, and the
/// decoded result. Provisional until the owner approves docs/RUBRIC.md.
///
/// The model's raw reply is not kept: it names levels for criteria whose quotes did not ground,
/// and any score the decoder refused, and the page shows no level without a grounded quote.
struct RubricReview: Identifiable {
    let id = UUID()
    let track: InterviewMode
    let question: String
    let response: String
    let result: RubricResult
    /// How the scoring request went, for the session report. Nil when it was not recorded.
    var run: RunRecord?
}

/// A practice question the model generated (question bank), as the Mock page shows and practises it.
struct GeneratedQuestion: Equatable {
    /// The question as `QuestionBank.extract` reduced it. Model output: untrusted, never checked.
    let text: String
    /// The track it was asked for.
    let track: InterviewMode
    /// What the request that generated it sent: the sources it was derived from (DATA-9).
    let sources: Set<ContextSource>
    /// How that request went. Nil when it was not recorded.
    let run: RunRecord?
}

/// The Mock studio's practice round: the track, the current question, the user's reply,
/// and the reviews and rubric scores collected this session.
@MainActor
final class MockInterview: ObservableObject {
    /// The practice track. Changing it clears the STAR outline, as moving to another question does: the
    /// outline belongs to the track and question it was written for, and on a track without the helper
    /// it would be session work the user cannot see.
    @Published var topic: InterviewMode = .technical {
        didSet {
            if topic != oldValue {
                star = StarStory()
                generated = nil
            }
        }
    }
    /// The current question's place in the track's questions. Moving to another question clears the
    /// STAR outline, which belongs to the question it was written for.
    @Published var index = 0 {
        didSet {
            if index != oldValue {
                star = StarStory()
                generated = nil
            }
        }
    }
    @Published var reply = ""
    /// The optional STAR outline on the behavioural tracks. It is sent only once `useStarStory` has put
    /// it into the reply.
    @Published var star = StarStory()
    @Published private(set) var reviews = [MockReview]()
    @Published private(set) var rubricReviews = [RubricReview]()
    /// A question the model generated for this track (question bank), shown in place of the track's fixed
    /// question until the user moves to another question or track. Nil while a fixed question shows.
    @Published private(set) var generated: GeneratedQuestion?
    /// Whether "New question" includes the job description. Off at the start of each session, like the
    /// Live page's switches.
    @Published var useJobDescription = false

    /// The current question for the chosen track: a generated one while it shows, else the track's fixed
    /// question. Fixed questions repeat after the last one.
    var question: String {
        if let generated, generated.track == topic {
            return generated.text
        }
        let questions = Self.questions(for: topic)
        return questions[index % questions.count]
    }

    /// What "Review my response" sends: the app's request, then the current question and reply.
    /// Kept here, not in the view, so the model it would use can be named (M3). A generated question is
    /// model output, so it never goes in the request: the request names its field, and `practice` carries it.
    var reviewPrompt: String {
        guard practice == nil else {
            return Self.generatedReviewRequest + "\nMy response: \(reply)"
        }
        return "Give feedback on my answer, suggest a clearer speaking point and ask a follow-up.\n"
            + "Interviewer: \(question)\nMy response: \(reply)"
    }

    /// Returns a closure that records a review of the current question and reply when the
    /// feedback arrives. Both are captured now, so editing the reply or moving to the next
    /// question while the feedback streams does not change what is recorded. `run` is read when the
    /// feedback arrives, and says how its request went.
    func reviewRecorder(run: @escaping @MainActor () -> RunRecord?) -> @MainActor (String) -> Void {
        let question = self.question
        let reply = self.reply
        return { [weak self] feedback in
            self?.reviews.append(MockReview(question: question, response: reply, feedback: feedback, run: run()))
        }
    }

    /// What "Score against the rubric" asks about: the current track, question and reply (M5).
    var scoringRequest: RubricScoringRequest {
        RubricScoringRequest(track: topic, question: question, answer: reply)
    }

    /// Returns a closure that decodes the model's reply against the rubric and records it (M5). The
    /// track, question and reply are captured now, as `reviewRecorder` captures them, so the quotes
    /// are checked against the answer that was sent, whatever is edited while the reply streams.
    /// `run` is read when the reply arrives, as `reviewRecorder` reads it.
    func rubricRecorder(run: @escaping @MainActor () -> RunRecord?) -> @MainActor (String) -> Void {
        let request = scoringRequest
        return { [weak self] output in
            let result = RubricDecoder.decode(output, for: request)
            let review = RubricReview(track: request.track, question: request.question, response: request.answer,
                                      result: result, run: run())
            self?.rubricReviews.append(review)
        }
    }

    /// Whether the current track offers the STAR helper: the tracks scored with the behavioural rubric,
    /// whose "star" criterion judges the situation, the candidate's own actions and the result.
    var offersStarHelper: Bool {
        RubricFamily(track: topic) == .behavioral
    }

    /// Whether putting the STAR outline into the reply would replace text the user typed there: the
    /// reply has text and is not already the assembled outline. The view asks before replacing it.
    var starWouldReplaceReply: Bool {
        StarStory.hasText(reply) && reply != star.assembled
    }

    /// Puts the STAR outline into the reply, in STAR order (`StarStory.assembled`). An empty outline
    /// changes nothing, so it never clears a typed reply. Text the user typed in the reply
    /// (`starWouldReplaceReply`) is replaced only when `replacingTypedText` says the user agreed to it;
    /// otherwise nothing changes. Review and rubric scoring then send the reply as they always do.
    func useStarStory(replacingTypedText: Bool = false) {
        let story = star.assembled
        guard !story.isEmpty else {
            return
        }
        guard replacingTypedText || !starWouldReplaceReply else {
            return
        }
        reply = story
    }

    /// End of session: clear the reply, the STAR outline, the reviews and the rubric scores, and start
    /// again from the first question. The chosen track is kept.
    func reset() {
        reply = ""
        star = StarStory()
        reviews = []
        rubricReviews = []
        index = 0
        generated = nil
        useJobDescription = false
    }

    static func questions(for topic: InterviewMode) -> [String] {
        switch topic {
        case .hr, .behavioral:
            return [
                "Tell me about a time you changed your mind after a disagreement.",
                "How did you handle a deadline that was at risk?",
                "Describe feedback that changed how you work.",
            ]
        case .systemDesign, .cloudComputing:
            return [
                "Design a notification service that can recover from a regional outage.",
                "How would you keep a read-heavy service consistent?",
                "How would you reduce the cost of a bursty workload?",
            ]
        case .machineLearning, .mlops, .research:
            return [
                "Your offline evaluation improved but production results fell. How would you investigate?",
                "Design an experiment that separates signal from data leakage.",
                "How would you monitor a model after launch?",
            ]
        case .cybersecurity:
            return [
                "How would you protect credentials in a desktop app?",
                "Walk through a threat model for a file import feature.",
                "How would you detect and contain a compromised service account?",
            ]
        case .algorithms:
            return [
                "Find the longest substring with no repeated characters. Explain your invariant.",
                "How would you detect a cycle in a directed graph?",
                "How would you merge overlapping intervals?",
            ]
        default:
            return [
                "How would you investigate a slow database query?",
                "Explain a concurrency bug and how you would test the fix.",
                "When would you choose a queue over a direct service call?",
            ]
        }
    }
}

// MARK: Generated question bank

extension MockInterview {
    /// What "Review my response" asks about a generated question. The question itself travels as untrusted
    /// evidence in the request's `practiceQuestion` field, never in the request.
    static let generatedReviewRequest = "Give feedback on my answer to the interviewer's question in "
        + "practiceQuestion, suggest a clearer speaking point and ask a follow-up."

    /// The label over the current question: "Generated question (not checked)" while a generated one shows,
    /// else its place in the track's fixed questions.
    var questionLabel: String {
        practice == nil ? "Prompt #\(index + 1)" : "Generated question (not checked)"
    }

    /// The generated question showing, as a review or rubric score carries it, or nil for a fixed question.
    var practice: PracticeQuestion? {
        guard let generated, generated.track == topic else {
            return nil
        }
        return PracticeQuestion(text: generated.text, sources: generated.sources)
    }

    /// What "New question" asks for: one question for the current track, with the job description only when
    /// `useJobDescription` is on.
    func questionBankRequest(jobDescription: String) -> QuestionBankRequest {
        QuestionBankRequest(track: topic, jobDescription: useJobDescription ? jobDescription : "")
    }

    /// Returns a closure that shows the question a model reply holds, for the track chosen now. A reply with
    /// no question, or one that arrives after the track changed, changes nothing. `held` is what the request
    /// carried, the sources used if the run was not recorded; `run` is read when the reply arrives.
    func questionRecorder(held: Set<ContextSource>,
                          run: @escaping @MainActor () -> RunRecord?) -> @MainActor (String) -> Void {
        let track = topic
        return { [weak self] reply in
            guard let self, self.topic == track, let text = QuestionBank.extract(reply) else {
                return
            }
            let record = run()
            self.generated = GeneratedQuestion(text: text, track: track, sources: record?.sources ?? held,
                                               run: record)
            // The STAR outline belongs to the question it was written for.
            self.star = StarStory()
        }
    }
}
