// Copyright (c) 2026 Vineet Bhatt
//
// The Mock page's STAR helper through the `Workspace` facade: the outline reaches a review or a rubric
// score only through the reply, ending the session clears it, and an outline counts as session work.
// Mocked: a fake engine, a temporary vault, a fake runner, a fake key store and a fake capture service
// (see TestDoubles.swift). Every model reply is the fake engine's fixed text, so these tests show what
// the app sends and records, not how any model reviews or scores a story.
import Foundation
import NexusIntelligence
import XCTest
@testable import NexusDesktop

@MainActor
final class StarHelperWorkspaceTests: WorkspaceTestCase {
    private let outline = StarStory(
        situation: "Our release was at risk two weeks before launch.",
        task: "I had to keep the date without cutting the tests.",
        action: "I split the work, raised the risk with my lead and asked for help early.",
        result: "We shipped on time, and I now raise schedule risks at the first stand-up."
    )

    func testAReviewSendsTheOutlineOnlyOnceItIsInTheReply() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.mockTopic = .behavioral
        workspace.mock.star = outline

        // Not yet in the reply: the outline is not sent.
        workspace.ask(workspace.mockReviewPrompt, as: .mock, page: .mock)
        await finish(workspace)
        var sent = await engine.requests
        XCTAssertEqual(sent.count, 1)
        XCTAssertFalse(sent[0].question.contains(outline.situation), "The outline was sent before it was used")

        workspace.mock.useStarStory()
        XCTAssertEqual(workspace.candidate, outline.assembled)
        workspace.ask(workspace.mockReviewPrompt, as: .mock, page: .mock)
        await finish(workspace)
        sent = await engine.requests
        XCTAssertEqual(sent.count, 2)
        XCTAssertEqual(sent[1].mode, .mock)
        XCTAssertTrue(sent[1].question.hasSuffix("My response: " + outline.assembled),
                      "The review did not send the assembled outline as the reply")
        XCTAssertEqual(workspace.mockReviews.last?.response, outline.assembled)
        XCTAssertEqual(workspace.mockReviews.last?.question, MockInterview.questions(for: .behavioral)[0])
    }

    func testRubricScoringScoresTheReplyMadeFromTheOutline() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.mockTopic = .behavioral

        // An outline alone, with an empty reply, is not scored.
        workspace.mock.star = outline
        workspace.scoreMockAnswer()
        await finish(workspace)
        var sent = await engine.requests
        XCTAssertTrue(sent.isEmpty, "An outline that is not in the reply was scored")

        workspace.mock.useStarStory()
        workspace.scoreMockAnswer()
        await finish(workspace)
        sent = await engine.requests
        XCTAssertEqual(sent.count, 1)
        let scoring = try XCTUnwrap(sent.first?.scoring)
        XCTAssertEqual(scoring.track, .behavioral)
        XCTAssertEqual(scoring.answer, outline.assembled)
        XCTAssertEqual(scoring.question, MockInterview.questions(for: .behavioral)[0])
        XCTAssertTrue(scoring.criteria.contains { $0.id == "star" }, "The behavioural rubric lost its star criterion")
        XCTAssertEqual(workspace.mockRubricReviews.last?.response, outline.assembled)
    }

    func testAnOutlineAsksBeforeTheSessionEndsAndEndingClearsIt() {
        var asked: [SessionExit] = []
        let workspace = makeWorkspace(confirmExit: { exit in
            asked.append(exit)
            return false
        })
        workspace.mockTopic = .behavioral
        workspace.mock.star.action = "I asked for help early."
        XCTAssertTrue(workspace.hasSessionWork, "An outline was not counted as session work")
        XCTAssertEqual(workspace.sessionWork.starStory, "I asked for help early.")
        XCTAssertFalse(workspace.mayEndSession(.quit), "A refused quit went ahead")
        XCTAssertEqual(asked, [.quit])
        XCTAssertEqual(workspace.mock.star.action, "I asked for help early.", "A refused quit lost the outline")

        workspace.end()
        XCTAssertEqual(workspace.mock.star, StarStory(), "Ending the session kept the outline")
        XCTAssertFalse(workspace.hasSessionWork)
        XCTAssertEqual(workspace.mockTopic, .behavioral, "The chosen track is kept")
    }

    func testNextQuestionAsTheViewDoesItClearsTheOutline() {
        let workspace = makeWorkspace()
        workspace.mockTopic = .hr
        workspace.mock.star = outline
        workspace.mock.useStarStory()

        // "Next question": a replica of the view's two statements (SessionViews.swift), not the view
        // itself, so it can drift from the view.
        workspace.mockIndex += 1
        workspace.candidate = ""
        XCTAssertEqual(workspace.mock.star, StarStory())
        XCTAssertEqual(workspace.mockQuestion, MockInterview.questions(for: .hr)[1])
    }

    // Regression (STAR review, findings 1 and 4): the track picker writes `mockTopic`, which kept the
    // outline; on Technical the helper is hidden, yet the outline still made the quit question appear.
    // This replaces a test of `objectWillChange` forwarding that passed without the STAR code.
    func testChangingTheTrackClearsTheOutlineAndItsSessionWork() {
        let workspace = makeWorkspace()
        workspace.mockTopic = .behavioral
        workspace.mock.star = outline
        XCTAssertTrue(workspace.hasSessionWork)

        workspace.mockTopic = .technical
        XCTAssertEqual(workspace.mock.star, StarStory(), "The outline outlived its track")
        XCTAssertFalse(workspace.hasSessionWork, "A hidden outline still counted as session work")
        workspace.mockTopic = .behavioral
        XCTAssertEqual(workspace.mock.star, StarStory())
    }
}
