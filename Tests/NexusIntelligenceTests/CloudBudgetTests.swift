// Copyright (c) 2026 Vineet Bhatt
//
// The cloud prompt budget (INFE-1 for cloud requests). Pure unit tests of the budget, the prompt
// builder and the refusal message: no network, no fake and no stub. The engine's use of them is
// tested, mocked, in CloudRequestTests.
import Foundation
import XCTest
@testable import NexusIntelligence

final class CloudBudgetTests: XCTestCase {
    func testTheBudgetReservesTheTemplateAndAnImage() throws {
        XCTAssertEqual(try CloudBudget(promptTokens: 8_192, image: false).inputTokens, 8_064)
        XCTAssertEqual(try CloudBudget(promptTokens: 8_192, image: true).inputTokens, 7_040)
        XCTAssertEqual(try CloudBudget(promptTokens: 4_096, image: true).inputTokens, 2_944)
        XCTAssertEqual(try CloudBudget(promptTokens: 1_048_576, image: false).inputTokens, 1_048_448)
    }

    func testABudgetOutsideTheRangeIsRefused() {
        for tokens in [Int.min, -1, 0, 1_024, 4_095, 1_048_577, Int.max] {
            XCTAssertThrowsError(try CloudBudget(promptTokens: tokens, image: false), "\(tokens)") { error in
                guard case InferenceFailure.invalid(let message) = error else {
                    return XCTFail("Unexpected error \(error)")
                }
                XCTAssertEqual(message,
                               "Choose a cloud prompt budget of 4,096–1,048,576 tokens under API configuration.")
            }
        }
    }

    func testTheDefaultIsTheSmallestBudgetOffered() throws {
        let choices = InferenceConfiguration.cloudPromptChoices
        XCTAssertEqual(InferenceConfiguration.defaultCloudPromptTokens, 8_192)
        XCTAssertEqual(InferenceConfiguration().cloudPromptTokens, InferenceConfiguration.defaultCloudPromptTokens)
        XCTAssertEqual(choices.first, InferenceConfiguration.defaultCloudPromptTokens)
        XCTAssertEqual(choices, choices.sorted())
        for tokens in choices {
            XCTAssertNoThrow(try CloudBudget(promptTokens: tokens, image: true), "\(tokens)")
        }
    }

    func testAPromptWithinTheBudgetIsExactlyThePromptWithoutOne() throws {
        let request = InterviewRequest(question: "Explain the trace.", history: [.init(question: "Q", answer: "A")],
                                       resume: "Profile facts", screen: String(repeating: "let x = 1\n", count: 300),
                                       transcript: "System audio: What is a heap?")
        let scope: Set<ContextSource> = [.history, .resume, .screen, .transcript]
        let budget = try CloudBudget(promptTokens: InferenceConfiguration.defaultCloudPromptTokens, image: false)
        let fitted = try Prompt.build(request, cloudScope: scope, tokenBudget: budget.inputTokens)
        let unlimited = try Prompt.build(request, cloudScope: scope)
        XCTAssertEqual(fitted.messages.map(\.content), unlimited.messages.map(\.content))
        XCTAssertFalse(fitted.transcriptShortened)
        XCTAssertEqual(fitted.sources, unlimited.sources)
    }

    func testAttachmentsShrinkToTheBudgetButTheQuestionNeverDoes() throws {
        let question = "Compare the two traces."
        let bulky = String(repeating: "{x: [1, 2, 3]};\n", count: 700)
        let request = InterviewRequest(question: question, history: [.init(question: "Q", answer: bulky)],
                                       resume: bulky, screen: bulky, transcript: bulky)
        let scope: Set<ContextSource> = [.history, .resume, .screen, .transcript]
        let budget = try CloudBudget(promptTokens: InferenceConfiguration.defaultCloudPromptTokens, image: false)
        let built = try Prompt.build(request, cloudScope: scope, tokenBudget: budget.inputTokens)
        let tokens = built.messages.reduce(0) { $0 + TokenEstimate.tokens(in: $1.content) }
        XCTAssertLessThanOrEqual(tokens, budget.inputTokens)
        let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(built.messages[1].content.utf8))
                                    as? [String: Any])
        XCTAssertEqual(payload["question"] as? String, question)
        XCTAssertEqual((payload["screenEvidence"] as? String)?.contains("omitted"), true)

        let long = InterviewRequest(question: String(repeating: "7", count: budget.inputTokens))
        XCTAssertThrowsError(try Prompt.build(long, cloudScope: [], tokenBudget: budget.inputTokens)) { error in
            guard case InferenceFailure.contextExceeded(let needed, let available) = error else {
                return XCTFail("Unexpected error \(error)")
            }
            XCTAssertGreaterThan(needed, budget.inputTokens)
            XCTAssertEqual(available, budget.inputTokens)
        }
    }

    func testTheRefusalSaysNothingWasSentAndWhereTheBudgetIsSet() {
        let failure = InferenceFailure.cloudContextExceeded(needed: 9_321, available: 8_064)
        XCTAssertEqual(failure.errorDescription,
                       "This request needs about 9,321 tokens, but the cloud prompt budget has room for 8,064. "
                       + "Nothing was sent. Shorten the question or attachments, or choose a larger prompt budget "
                       + "under API configuration.")
    }
}
