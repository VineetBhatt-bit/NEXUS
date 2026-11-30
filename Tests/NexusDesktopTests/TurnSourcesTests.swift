// Copyright (c) 2026 Vineet Bhatt
//
// Which sources each answer came from (DATA-7). Mocked: a temporary vault, an in-memory key,
// a private UserDefaults suite and a fake inference engine (see TestDoubles.swift).
import Foundation
import NexusIntelligence
import XCTest
@testable import NexusDesktop

@MainActor
final class TurnSourcesTests: WorkspaceTestCase {
    func testASpokenAnswerIsRecordedAsComingFromTheTranscript() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        let spoken = "Answer the interview question in the attached transcript."

        workspace.ask("What is a queue?", as: .technical, page: .live)
        await finish(workspace)
        workspace.ask(spoken, as: .technical, page: .live, transcript: "System audio: What is a heap?")
        await finish(workspace)
        workspace.ask("Shorter, please.", as: .technical, page: .live)
        await finish(workspace)

        let requests = await engine.requests
        let followUp = try XCTUnwrap(requests.last)
        XCTAssertEqual(followUp.history.map(\.sources), [[], [.transcript]])
        // History keeps the question that was asked, not the raw transcript.
        XCTAssertEqual(followUp.history.map(\.question), ["What is a queue?", spoken])
        XCTAssertEqual(workspace.answers.current.map(\.question), ["What is a queue?", spoken, "Shorter, please."])
    }
}
