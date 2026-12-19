// Copyright (c) 2026 Vineet Bhatt
import Foundation
import NexusIntelligence

/// One reviewed practice answer.
struct MockReview: Identifiable {
    let id = UUID()
    let question: String
    let response: String
    let feedback: String
}

/// The Mock studio's practice round: the track, the current question, the user's reply,
/// and the reviews collected this session.
@MainActor
final class MockInterview: ObservableObject {
    @Published var topic: InterviewMode = .technical
    @Published var index = 0
    @Published var reply = ""
    @Published private(set) var reviews = [MockReview]()

    /// The current question for the chosen track. Questions repeat after the last one.
    var question: String {
        let questions = Self.questions(for: topic)
        return questions[index % questions.count]
    }

    /// What "Review my response" sends: the app's request, then the current question and reply.
    /// Kept here, not in the view, so the model it would use can be named (M3).
    var reviewPrompt: String {
        "Give feedback on my answer, suggest a clearer speaking point and ask a follow-up.\n"
            + "Interviewer: \(question)\nMy response: \(reply)"
    }

    /// Returns a closure that records a review of the current question and reply when the
    /// feedback arrives. Both are captured now, so editing the reply or moving to the next
    /// question while the feedback streams does not change what is recorded.
    func reviewRecorder() -> @MainActor (String) -> Void {
        let question = self.question
        let reply = self.reply
        return { [weak self] feedback in
            self?.reviews.append(MockReview(question: question, response: reply, feedback: feedback))
        }
    }

    /// End of session: clear the reply and the reviews, and start again from the first
    /// question. The chosen track is kept.
    func reset() {
        reply = ""
        reviews = []
        index = 0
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
