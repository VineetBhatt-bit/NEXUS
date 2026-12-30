// Copyright (c) 2026 Vineet Bhatt
//
// Tests for the Mock studio's practice round through the `Workspace` facade. Mocked: see
// TestDoubles.swift. The facade tests also pin that a review keeps the question and reply
// from when it was asked, and that a failed answer records none.
import Combine
import Foundation
import NexusIntelligence
import XCTest
@testable import NexusDesktop

@MainActor
final class MockInterviewTests: WorkspaceTestCase {
    func testQuestionFollowsTheTrackAndRepeatsAfterTheLast() {
        let workspace = makeWorkspace()
        workspace.mockTopic = .algorithms
        let algorithms = MockInterview.questions(for: .algorithms)
        XCTAssertEqual(workspace.mockQuestion, algorithms[0])
        workspace.mockIndex = 1
        XCTAssertEqual(workspace.mockQuestion, algorithms[1])
        workspace.mockIndex = algorithms.count
        XCTAssertEqual(workspace.mockQuestion, algorithms[0], "The questions did not repeat after the last one")

        // Related tracks share a question set; the six sets are different from each other.
        let groups: [[InterviewMode]] = [
            [.hr, .behavioral],
            [.systemDesign, .cloudComputing],
            [.machineLearning, .mlops, .research],
            [.cybersecurity],
            [.algorithms],
            [.technical],
        ]
        for group in groups {
            for track in group.dropFirst() {
                XCTAssertEqual(MockInterview.questions(for: track), MockInterview.questions(for: group[0]),
                               "\(track) no longer shares \(group[0])'s questions")
            }
        }
        let sets = groups.map { MockInterview.questions(for: $0[0]) }
        XCTAssertEqual(Set(sets).count, groups.count, "Two tracks that should differ share questions")
        workspace.mockTopic = .cybersecurity
        workspace.mockIndex = 0
        XCTAssertEqual(workspace.mockQuestion, MockInterview.questions(for: .cybersecurity)[0])
    }

    func testReviewsAreKeptInTheOrderTheyArrive() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.mockTopic = .systemDesign
        workspace.candidate = "First reply"
        workspace.ask("Review my reply", as: .mock, page: .mock)
        await finish(workspace)

        // "Next question", as the view does it.
        workspace.mockIndex += 1
        workspace.candidate = ""
        workspace.candidate = "Second reply"
        await engine.set(reply: "second feedback")
        workspace.ask("Review my reply", as: .mock, page: .mock)
        await finish(workspace)

        let questions = MockInterview.questions(for: .systemDesign)
        XCTAssertEqual(workspace.mockReviews.map(\.question), [questions[0], questions[1]])
        XCTAssertEqual(workspace.mockReviews.map(\.response), ["First reply", "Second reply"])
        XCTAssertEqual(workspace.mockReviews.map(\.feedback), ["fake answer", "second feedback"])
    }

    func testCancelledMockAnswerRecordsNoReview() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.candidate = "My reply"
        workspace.ask("Review my reply", as: .mock, page: .mock)
        try await waitUntil { await engine.isHolding() }
        let run = workspace.answers.runInProgress

        workspace.cancelAnswer()
        await engine.release()
        await run?.value
        XCTAssertTrue(workspace.mockReviews.isEmpty, "A cancelled answer was recorded as a review")
    }

    func testFeedbackArrivingAfterTheSessionEndedRecordsNoReview() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.candidate = "My reply"
        workspace.ask("Review my reply", as: .mock, page: .mock)
        try await waitUntil { await engine.isHolding() }
        let run = workspace.answers.runInProgress

        workspace.end()
        await engine.release()
        await run?.value
        XCTAssertTrue(workspace.mockReviews.isEmpty, "The ended session's feedback was recorded")
    }

    func testEndingTheSessionClearsTheRoundButKeepsTheTrack() async throws {
        let workspace = makeWorkspace()
        workspace.mockTopic = .cybersecurity
        workspace.mockIndex = 2
        workspace.candidate = "My reply"
        workspace.ask("Review my reply", as: .mock, page: .mock)
        await finish(workspace)
        XCTAssertEqual(workspace.mockReviews.count, 1)

        workspace.end()
        XCTAssertEqual(workspace.mockReviews.count, 0)
        XCTAssertEqual(workspace.candidate, "")
        XCTAssertEqual(workspace.mockIndex, 0)
        XCTAssertEqual(workspace.mockTopic, .cybersecurity, "The chosen track is kept")
        XCTAssertEqual(workspace.mockQuestion, MockInterview.questions(for: .cybersecurity)[0])
    }

    // Views observe only `Workspace`, so the practice round's changes must reach it,
    // synchronously and before the change.
    func testMockChangesReachTheViewsBeforeTheyHappen() async throws {
        let workspace = makeWorkspace()
        var replies: [String] = []
        var reviewCounts: [Int] = []
        let subscription = workspace.objectWillChange.sink { [unowned workspace] _ in
            replies.append(workspace.candidate)
            reviewCounts.append(workspace.mockReviews.count)
        }
        defer { subscription.cancel() }

        workspace.candidate = "My reply"
        XCTAssertEqual(replies.last, "")

        let beforeSend = replies.count
        workspace.mock.objectWillChange.send()
        XCTAssertEqual(replies.count, beforeSend + 1)

        let record = workspace.mock.reviewRecorder(run: { nil })
        let beforeReview = reviewCounts.count
        record("feedback")
        XCTAssertEqual(reviewCounts.dropFirst(beforeReview).first, 0,
                       "The views were told only after the review was added")
        XCTAssertEqual(workspace.mockReviews.count, 1)
    }
}
