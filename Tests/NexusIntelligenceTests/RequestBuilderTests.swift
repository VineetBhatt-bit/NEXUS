// Copyright (c) 2026 Vineet Bhatt
//
// DESK-6: context attached on one page must not travel with requests from another.
// These are pure unit tests: no network, no mocks.
import Foundation
import XCTest
@testable import NexusIntelligence

final class RequestBuilderTests: XCTestCase {
    private let screen = "SCREEN-MARKER: error: unexpected indent"
    private let profile = "PROFILE-MARKER: five years of Swift"
    private let image = Data([0xff, 0xd8, 0xff, 0xe0])

    private var attachments: LiveAttachments {
        LiveAttachments(screen: screen, image: image, profile: profile)
    }

    private func turn(_ origin: RequestOrigin, _ label: String) -> ConversationTurn {
        ConversationTurn(origin: origin, turn: InterviewTurn(question: "\(label) question", answer: "\(label) answer"))
    }

    private func build(_ origin: RequestOrigin, conversation: [ConversationTurn] = [],
                       live: LiveAttachments? = nil) -> InterviewRequest {
        RequestBuilder.request(question: "Explain the bug", mode: .technical, language: "Python",
                               origin: origin, conversation: conversation, live: live ?? attachments)
    }

    /// The user-message JSON that the prompt builder would send for `request`.
    private func promptPayload(_ request: InterviewRequest) throws -> String {
        try XCTUnwrap(Prompt.messages(request, cloudScope: nil).last?.content)
    }

    func testCodingAndMockRequestsCarryNoLiveAttachments() throws {
        for origin in [RequestOrigin.coding, .mock] {
            let request = build(origin)
            XCTAssertEqual(request.screen, "", "\(origin) request carried screen text")
            XCTAssertNil(request.image, "\(origin) request carried an image")
            XCTAssertEqual(request.resume, "", "\(origin) request carried the profile")

            let payload = try promptPayload(request)
            XCTAssertFalse(payload.contains("SCREEN-MARKER"), "Screen text reached the \(origin) prompt")
            XCTAssertFalse(payload.contains("PROFILE-MARKER"), "The profile reached the \(origin) prompt")
        }
    }

    func testLiveRequestCarriesWhatWasAttached() throws {
        let request = build(.live)
        XCTAssertEqual(request.screen, screen)
        XCTAssertEqual(request.image, image)
        XCTAssertEqual(request.resume, profile)
        let payload = try promptPayload(request)
        XCTAssertTrue(payload.contains("SCREEN-MARKER"))
        XCTAssertTrue(payload.contains("PROFILE-MARKER"))
    }

    func testSpokenQuestionTravelsOnlyWithLiveRequests() {
        let spoken = LiveAttachments(transcript: "System audio: What is a heap?", spokenQuestion: "What is a heap?")
        XCTAssertEqual(build(.live, live: spoken).spokenQuestion, "What is a heap?")
        for origin in RequestOrigin.allCases.filter({ $0 != .live }) {
            XCTAssertEqual(build(origin, live: spoken).spokenQuestion, "", "\(origin) carried a spoken question")
            XCTAssertEqual(build(origin, live: spoken).transcript, "", "\(origin) carried the transcript")
        }
    }

    func testLiveRequestWithoutAttachmentsCarriesNone() {
        let request = build(.live, live: LiveAttachments())
        XCTAssertEqual(request.screen, "")
        XCTAssertNil(request.image)
        XCTAssertEqual(request.resume, "")
    }

    func testHistoryIsScopedToThePage() throws {
        let conversation = [
            turn(.live, "live-1"), turn(.coding, "coding-1"), turn(.mock, "mock-1"),
            turn(.coding, "coding-2"), turn(.live, "live-2"),
        ]
        XCTAssertEqual(build(.coding, conversation: conversation).history.map(\.question),
                       ["coding-1 question", "coding-2 question"])
        XCTAssertEqual(build(.mock, conversation: conversation).history.map(\.question), ["mock-1 question"])
        XCTAssertEqual(build(.live, conversation: conversation).history.map(\.question),
                       ["live-1 question", "live-2 question"])

        let payload = try promptPayload(build(.mock, conversation: conversation))
        XCTAssertFalse(payload.contains("coding-1"), "A coding turn reached the mock prompt")
        XCTAssertFalse(payload.contains("live-1"), "A live turn reached the mock prompt")
    }

    func testHistoryKeepsTheMostRecentTurnsOfThePage() {
        var conversation: [ConversationTurn] = []
        for index in 1...10 {
            conversation.append(turn(.coding, "coding-\(index)"))
            conversation.append(turn(.live, "live-\(index)"))
        }
        let questions = build(.coding, conversation: conversation).history.map(\.question)
        XCTAssertEqual(questions.count, RequestBuilder.historyLimit)
        XCTAssertEqual(questions.last, "coding-10 question")
        XCTAssertTrue(questions.allSatisfy { $0.hasPrefix("coding-") })
    }

    // DESK-20: attaching OCR after capture stopped used to send a bare line break.
    func testWhitespaceOnlyScreenTextIsDropped() {
        let request = build(.live, live: LiveAttachments(screen: " \n\t", image: nil, profile: ""))
        XCTAssertEqual(request.screen, "")
    }
}
