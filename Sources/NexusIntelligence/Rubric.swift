// Copyright (c) 2026 Vineet Bhatt
import Foundation

// The practice-answer rubric (M5), as data. It mirrors docs/RUBRIC.md exactly: ids, names,
// what each criterion judges, and every level's id, words and description. A test fails when
// the two disagree (RubricTests).
//
// Provisional: docs/RUBRIC.md is "Draft, version 0", written by Claude Code (Claude Opus 5.5)
// on 2026-12-20 and pending the owner's approval. The owner may approve or rewrite it; change
// both files together. A scored run is valid only for the `Rubric.version` recorded with it: any
// change after approval raises the version and needs a new run (docs/RUBRIC.md, decision 1).

/// One level of a criterion, from the weakest to the strongest. Users see only `name`, never a
/// number (provisional until the owner decides whether numbers are shown).
public struct RubricLevel: Sendable, Equatable, Hashable {
    /// What the model writes in its reply: lowercase ASCII letters and hyphens.
    public let id: String
    /// The words the Mock page shows.
    public let name: String
    /// What the level means for this criterion. The model reads it in the system prompt.
    public let description: String

    public init(_ id: String, _ name: String, _ description: String) {
        self.id = id
        self.name = name
        self.description = description
    }
}

/// One thing the rubric judges, with its levels from the weakest to the strongest.
public struct RubricCriterion: Sendable, Equatable, Hashable, Identifiable {
    /// Short, unique within its family: lowercase ASCII letters and hyphens.
    public let id: String
    public let name: String
    /// What the criterion judges, as a sentence starting with "Whether".
    public let judges: String
    public let levels: [RubricLevel]

    public init(id: String, name: String, judges: String, levels: [RubricLevel]) {
        self.id = id
        self.name = name
        self.judges = judges
        self.levels = levels
    }
}

/// The six groups of tracks that share the Mock studio's questions (`MockInterview.questions(for:)`),
/// each with its own criteria.
public enum RubricFamily: String, CaseIterable, Sendable {
    case behavioral
    case systemDesign = "system-design"
    case machineLearning = "machine-learning"
    case security
    case algorithms
    case technical

    /// The family of a track. It groups the tracks as `MockInterview.questions(for:)` does: the
    /// tracks it does not name, Mock interview and Authorized live assistance included, use the
    /// technical questions and so the technical criteria.
    public init(track: InterviewMode) {
        switch track {
        case .hr, .behavioral:
            self = .behavioral
        case .systemDesign, .cloudComputing:
            self = .systemDesign
        case .machineLearning, .mlops, .research:
            self = .machineLearning
        case .cybersecurity:
            self = .security
        case .algorithms:
            self = .algorithms
        case .technical, .mock, .live:
            self = .technical
        }
    }

    public var name: String {
        switch self {
        case .behavioral:
            return "Behavioral"
        case .systemDesign:
            return "System design"
        case .machineLearning:
            return "Machine learning"
        case .security:
            return "Security"
        case .algorithms:
            return "Algorithms"
        case .technical:
            return "Technical"
        }
    }

    /// The Mock studio's tracks in this family, in `InterviewMode`'s order.
    public var tracks: [InterviewMode] {
        InterviewMode.allCases.filter { $0 != .mock && $0 != .live && RubricFamily(track: $0) == self }
    }

    public var criteria: [RubricCriterion] {
        Rubric.criteria(for: self)
    }
}

/// The rubric's criteria for each family.
public enum Rubric {
    /// docs/RUBRIC.md's version. "0" is the draft awaiting the owner's approval.
    public static let version = "0"

    public static func criteria(for track: InterviewMode) -> [RubricCriterion] {
        criteria(for: RubricFamily(track: track))
    }

    public static func criteria(for family: RubricFamily) -> [RubricCriterion] {
        switch family {
        case .behavioral:
            return behavioral
        case .systemDesign:
            return systemDesign
        case .machineLearning:
            return machineLearning
        case .security:
            return security
        case .algorithms:
            return algorithms
        case .technical:
            return technical
        }
    }

    static let behavioral = [
        RubricCriterion(
            id: "relevance",
            name: "Answers the question",
            judges: "Whether the story shows what the question asks about, such as a change of mind, a deadline "
                + "at risk or feedback that changed how the candidate works.",
            levels: [
                RubricLevel("off-question", "Off the question",
                            "The story is about something else, or shows the opposite of what the question "
                                + "asks about."),
                RubricLevel("partly", "Partly on the question",
                            "The story touches what the question asks about, but the key moment is vague or "
                                + "only implied."),
                RubricLevel("on-question", "On the question",
                            "The story clearly shows what the question asks about."),
            ]
        ),
        RubricCriterion(
            id: "star",
            name: "Situation, action and result",
            judges: "Whether the story gives the situation, the candidate's own actions and the result, in an "
                + "order a listener can follow.",
            levels: [
                RubricLevel("no-story", "No story",
                            "No specific situation: the answer speaks in generalities."),
                RubricLevel("fragment", "Fragmentary",
                            "Only one of the situation, the candidate's own actions and the result is clear."),
                RubricLevel("partial", "Partly complete",
                            "Two of the situation, the candidate's own actions and the result are clear; the third "
                                + "is missing or vague."),
                RubricLevel("complete", "Complete",
                            "The situation, the candidate's own actions and a concrete result are all clear."),
            ]
        ),
        RubricCriterion(
            id: "judgement",
            name: "Ownership and judgement",
            judges: "Whether the candidate owns their part and shows sound judgement with others, such as raising "
                + "a risk early or acting on feedback, rather than hiding problems or blaming others.",
            levels: [
                RubricLevel("concerning", "Concerning",
                            "The account's main explanation or lesson hides a problem from others or puts the fault "
                                + "on them, or presents poor judgement as a strength."),
                RubricLevel("mixed", "Mixed",
                            "The candidate owns the main part of the story, but a side remark or one step shows "
                                + "avoidable risk or deflection that is left unexamined."),
                RubricLevel("sound", "Sound",
                            "The candidate owns their part, keeps the people affected informed, and acts sensibly."),
            ]
        ),
        RubricCriterion(
            id: "reflection",
            name: "Reflection",
            judges: "Whether the candidate says what they learned or now do differently because of this experience.",
            levels: [
                RubricLevel("none", "None",
                            "No lesson or change is mentioned."),
                RubricLevel("generic", "Generic",
                            "A lesson is mentioned, but it would fit any story."),
                RubricLevel("specific", "Specific",
                            "A concrete lesson tied to this story, and how the candidate applies it now."),
            ]
        ),
    ]

    static let systemDesign = [
        RubricCriterion(
            id: "requirements",
            name: "Requirements and assumptions",
            judges: "Whether the answer states what the system must do, at what scale, and the assumptions the "
                + "design depends on.",
            levels: [
                RubricLevel("absent", "Absent",
                            "No requirements, scale or assumptions are stated."),
                RubricLevel("partial", "Partial",
                            "Some are stated, but a key one, such as scale or the failure being designed for, "
                                + "is missing."),
                RubricLevel("clear", "Clear",
                            "The requirements, the scale and the assumptions the design depends on are stated."),
            ]
        ),
        RubricCriterion(
            id: "design",
            name: "Components and data flow",
            judges: "Whether the components, their responsibilities and the way data moves between them fit "
                + "together into a design.",
            levels: [
                RubricLevel("unclear", "Unclear",
                            "No recognisable design, or parts that do not connect."),
                RubricLevel("outline", "Outline",
                            "The main components are named, but how data moves between them is vague."),
                RubricLevel("coherent", "Coherent",
                            "The components, their responsibilities and the data flow fit together."),
            ]
        ),
        RubricCriterion(
            id: "soundness",
            name: "Technical soundness",
            judges: "Whether the design achieves what the answer claims for it, such as consistency, recovery or "
                + "lower cost.",
            levels: [
                RubricLevel("flawed", "Flawed",
                            "The answer states a central claim or step that is wrong: the design, as described, "
                                + "would not deliver a property the answer claims for it, such as durability, "
                                + "consistency or lower cost."),
                RubricLevel("questionable", "Questionable",
                            "No step the answer states is wrong and the main case works, but a secondary claim is "
                                + "overstated or the answer is silent about an important case."),
                RubricLevel("sound", "Sound",
                            "The claims follow from the design, and its limits are acknowledged."),
            ]
        ),
        RubricCriterion(
            id: "tradeoffs",
            name: "Trade-offs and failure modes",
            judges: "Whether the answer weighs alternatives and says how failures are detected and handled.",
            levels: [
                RubricLevel("absent", "Absent",
                            "No trade-offs or failure modes are discussed."),
                RubricLevel("named", "Named",
                            "Trade-offs or failures are named, but their consequences are not weighed."),
                RubricLevel("weighed", "Weighed",
                            "Trade-offs are weighed with their consequences, and failures are detected and "
                                + "handled."),
            ]
        ),
    ]

    static let machineLearning = [
        RubricCriterion(
            id: "method",
            name: "Plan of investigation",
            judges: "Whether the answer sets out concrete steps, in a sensible order, that would find the cause "
                + "or answer the question.",
            levels: [
                RubricLevel("unclear", "Unclear",
                            "No plan, or steps that would not answer the question."),
                RubricLevel("partial", "Partial",
                            "Some useful steps, but the order is unclear or an obvious step is missing."),
                RubricLevel("systematic", "Systematic",
                            "Concrete steps in a sensible order, each with what it would show."),
            ]
        ),
        RubricCriterion(
            id: "validity",
            name: "Evaluation validity",
            judges: "Whether the evaluation uses only information that would exist when the model is used, and "
                + "whether its data splits and labels match how the model is used.",
            levels: [
                RubricLevel("flawed", "Flawed",
                            "The answer proposes a step that would let the evaluation use information the model "
                                + "will not have when it is used, or that would not work when the model is used."),
                RubricLevel("gaps", "Gaps",
                            "No step the answer proposes is flawed, but it is silent about a validity risk such as "
                                + "leakage, drift or delayed labels."),
                RubricLevel("sound", "Sound",
                            "The evaluation would give trustworthy evidence, and the main validity risks are "
                                + "addressed."),
            ]
        ),
        RubricCriterion(
            id: "claims",
            name: "Claims and evidence",
            judges: "Whether the answer's conclusions match its evidence, with assumptions and uncertainty named.",
            levels: [
                RubricLevel("overclaims", "Overclaims",
                            "States a central conclusion that is stronger than the evidence given for it."),
                RubricLevel("mixed", "Mixed",
                            "The central conclusions are supported, but a secondary claim is stronger than its "
                                + "evidence."),
                RubricLevel("calibrated", "Calibrated",
                            "Claims match the evidence, and assumptions and uncertainty are named."),
            ]
        ),
        RubricCriterion(
            id: "decisions",
            name: "Metrics and decisions",
            judges: "Whether the answer says what is measured, what each result would mean, and what would be "
                + "done next.",
            levels: [
                RubricLevel("absent", "Absent",
                            "Neither a metric nor a decision is named."),
                RubricLevel("partial", "Partial",
                            "A metric or a decision is named, but results are not tied to what would be done next."),
                RubricLevel("clear", "Clear",
                            "It states what is measured, what each result would mean, and the next step."),
            ]
        ),
    ]

    static let security = [
        RubricCriterion(
            id: "threats",
            name: "Assets and threats",
            judges: "Whether the answer names what is being protected, from whom, and how it could be attacked.",
            levels: [
                RubricLevel("absent", "Absent",
                            "No assets or threats are identified."),
                RubricLevel("partial", "Partial",
                            "Some threats are named, but an obvious one, or what is being protected, is missing."),
                RubricLevel("clear", "Clear",
                            "The assets, the attackers and the main ways in are identified."),
            ]
        ),
        RubricCriterion(
            id: "controls",
            name: "Soundness of the controls",
            judges: "Whether the protections the answer proposes actually stop the threats it names.",
            levels: [
                RubricLevel("unsafe", "Unsafe",
                            "Relies on a control that does not stop the threat it is meant to stop, or claims more "
                                + "protection than its controls give."),
                RubricLevel("incomplete", "Incomplete",
                            "The controls are sound and not presented as complete, but the answer is silent about "
                                + "an important path that stays open."),
                RubricLevel("sound", "Sound",
                            "The controls address the threats named, and their limits are stated."),
            ]
        ),
        RubricCriterion(
            id: "response",
            name: "Detection and response",
            judges: "Whether the answer says how misuse would be noticed, contained and recovered from.",
            levels: [
                RubricLevel("absent", "Absent",
                            "Nothing about noticing or responding to misuse."),
                RubricLevel("partial", "Partial",
                            "Detection or response is mentioned, but not both, or without concrete steps."),
                RubricLevel("covered", "Covered",
                            "Concrete ways to detect misuse, contain it and recover."),
            ]
        ),
        RubricCriterion(
            id: "priorities",
            name: "Priorities",
            judges: "Whether the answer deals with the most serious risks first and says why they matter most.",
            levels: [
                RubricLevel("unordered", "Unordered",
                            "Risks are listed without regard to severity, or a minor one leads."),
                RubricLevel("partial", "Partly ordered",
                            "Some sense of priority, without saying why."),
                RubricLevel("prioritised", "Prioritised",
                            "The most serious risks come first, with the reason."),
            ]
        ),
    ]

    static let algorithms = [
        RubricCriterion(
            id: "approach",
            name: "Approach and invariant",
            judges: "Whether the answer names an approach that fits the problem and states the invariant or key "
                + "idea that makes it work.",
            levels: [
                RubricLevel("unclear", "Unclear",
                            "No clear approach, or one that does not fit the problem."),
                RubricLevel("named", "Named",
                            "A fitting approach is named, but the invariant or key idea is not stated."),
                RubricLevel("explained", "Explained",
                            "A fitting approach, with the invariant or key idea stated and used."),
            ]
        ),
        RubricCriterion(
            id: "correctness",
            name: "Correctness",
            judges: "Whether the algorithm as described gives the right answer on every valid input.",
            levels: [
                RubricLevel("wrong", "Wrong",
                            "The algorithm as described gives a wrong answer on some valid input."),
                RubricLevel("unproven", "Unproven",
                            "It appears correct, but a step that correctness depends on is left vague."),
                RubricLevel("correct", "Correct",
                            "Correct on every valid input, with the reason it is correct."),
            ]
        ),
        RubricCriterion(
            id: "complexity",
            name: "Complexity",
            judges: "Whether the answer gives the time and space costs and the reason for them.",
            levels: [
                RubricLevel("missing", "Missing or wrong",
                            "No time or space cost is given, or a cost given is wrong."),
                RubricLevel("stated", "Stated",
                            "Correct costs without a reason, or only one of time and space."),
                RubricLevel("justified", "Justified",
                            "Correct time and space costs, with the reason."),
            ]
        ),
        RubricCriterion(
            id: "testing",
            name: "Examples and edge cases",
            judges: "Whether the answer names the edge cases that could break it and checks them, with an example "
                + "where one helps.",
            levels: [
                RubricLevel("none", "None",
                            "No example or edge case."),
                RubricLevel("some", "Some",
                            "An example or an edge case, but the cases that could break the approach are missing or "
                                + "not checked."),
                RubricLevel("thorough", "Thorough",
                            "The cases that could break the approach are named and checked, with an example worked "
                                + "through where one helps."),
            ]
        ),
    ]

    static let technical = [
        RubricCriterion(
            id: "accuracy",
            name: "Technical accuracy",
            judges: "Whether the facts and claims in the answer are true.",
            levels: [
                RubricLevel("wrong", "Wrong",
                            "A central claim is false."),
                RubricLevel("mostly", "Mostly accurate",
                            "The central claims are true, but a secondary claim is overstated or imprecise."),
                RubricLevel("accurate", "Accurate",
                            "The claims are true, with their conditions stated where they matter."),
            ]
        ),
        RubricCriterion(
            id: "mechanism",
            name: "Explains the mechanism",
            judges: "Whether the answer explains why things happen, not only what to do.",
            levels: [
                RubricLevel("absent", "Absent",
                            "Steps or terms only, with no explanation of why."),
                RubricLevel("partial", "Partial",
                            "Some explanation, but a key cause or link is missing."),
                RubricLevel("clear", "Clear",
                            "The cause and effect behind the answer are explained."),
            ]
        ),
        RubricCriterion(
            id: "method",
            name: "Practical method",
            judges: "Whether the answer gives concrete steps to investigate, decide or verify, such as "
                + "measurements to take or tests to run.",
            levels: [
                RubricLevel("vague", "Vague",
                            "General advice with no concrete step."),
                RubricLevel("partial", "Partial",
                            "Some concrete steps, but none that would confirm the result."),
                RubricLevel("concrete", "Concrete",
                            "Concrete steps, including how to confirm that the result is right."),
            ]
        ),
        RubricCriterion(
            id: "clarity",
            name: "Clarity",
            judges: "Whether a listener could follow the answer: it leads with the point and keeps a clear order.",
            levels: [
                RubricLevel("hard", "Hard to follow",
                            "The point is buried, or the order jumps around."),
                RubricLevel("uneven", "Uneven",
                            "Mostly clear, with a part that is hard to follow."),
                RubricLevel("clear", "Clear",
                            "Leads with the point and keeps a clear order."),
            ]
        ),
    ]
}
