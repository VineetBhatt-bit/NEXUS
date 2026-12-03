// Copyright (c) 2026 Vineet Bhatt
//
// A cached replay counts as an answer (TEST-1). Mocked: a fake engine that reports a cached route,
// a temporary vault, an in-memory key and a private UserDefaults suite (see TestDoubles.swift).
// Speech is fed straight to the capture controller, so no microphone or recognizer is involved.
import Foundation
import NexusIntelligence
import XCTest
@testable import NexusCapture
@testable import NexusDesktop

@MainActor
final class CachedReplayTests: WorkspaceTestCase {
    private let cachedLabel = "Fake · model · cached"

    func testACachedReplayIsRecordedLikeAnyAnswer() async throws {
        let engine = FakeEngine()
        await engine.set(routeLabel: cachedLabel)
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        workspace.ask("What is a queue?", as: .technical, page: .live)
        await finish(workspace)
        XCTAssertEqual(workspace.answers.current.map(\.model), [cachedLabel])
        XCTAssertEqual(workspace.answers.current.map(\.answer), ["fake answer"])
        XCTAssertEqual(workspace.answers.turns(for: .live).map(\.question), ["What is a queue?"],
                       "A follow-up sees the replayed turn")
        XCTAssertEqual(workspace.message, "Generated response")
    }

    func testACachedReplayMarksTheSpokenReviewAnswered() async throws {
        let engine = FakeEngine()
        await engine.set(routeLabel: cachedLabel)
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        let heard = TranscriptUpdate(segment: UUID(), text: "What is a heap?", language: "en-US", final: true)
        workspace.capture.receive(heard, source: TranscriptLine.systemAudio)
        workspace.reviewSpokenQuestion()
        workspace.answerSpokenQuestion()
        await finish(workspace)
        XCTAssertEqual(workspace.answers.current.map(\.model), [cachedLabel])
        XCTAssertNotNil(try XCTUnwrap(workspace.spokenReview).answeredAt)
    }
}
