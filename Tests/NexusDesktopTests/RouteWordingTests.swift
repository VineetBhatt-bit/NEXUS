// Copyright (c) 2026 Vineet Bhatt
//
// ROUTE-WORDING: the Response card's line under "Thinking through your request…" while an answer starts.
// `AnswerSession.streamingLine(route:)` is a pure function. The last test reads the route a workspace
// shows right after a question is asked (mocked: a held fake engine, a temporary vault, see
// TestDoubles.swift). How the card looks is not checked.
import XCTest
@testable import NexusDesktop

@MainActor
final class RouteWordingTests: WorkspaceTestCase {
    /// Regression (ROUTE-WORDING): the card read "Streaming tokens from Selecting model".
    func testWhileAModelIsChosenTheLineHasNoStreamingPrefix() {
        XCTAssertEqual(AnswerSession.streamingLine(route: AnswerSession.selectingRoute), "Selecting model")
        XCTAssertEqual(AnswerSession.streamingLine(route: ""), "Selecting model",
                       "No route reported yet is still a model being chosen")
    }

    func testOnceAModelIsChosenTheLineNamesIt() {
        XCTAssertEqual(AnswerSession.streamingLine(route: "Ollama · qwen3-coder:30b"),
                       "Streaming tokens from Ollama · qwen3-coder:30b")
        XCTAssertEqual(AnswerSession.streamingLine(route: "api.example.com · model"),
                       "Streaming tokens from api.example.com · model")
    }

    /// Mocked: between the question and the engine's route, the workspace's route is the selecting one,
    /// so the card shows no prefix; once the engine names its model, the card names it.
    func testTheCardLineFollowsTheWorkspaceRoute() async throws {
        let engine = makeHeldEngine(route: "Held · model")
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("What is a heap?", as: .technical, page: .coding)
        XCTAssertTrue(workspace.busy, "Control: the answer has started")
        XCTAssertEqual(workspace.route, AnswerSession.selectingRoute)
        XCTAssertEqual(AnswerSession.streamingLine(route: workspace.route), "Selecting model")

        try await waitUntil { await engine.isHolding(0) }
        XCTAssertEqual(AnswerSession.streamingLine(route: workspace.route), "Streaming tokens from Held · model")
        await engine.release(0)
        await finish(workspace)
    }
}
