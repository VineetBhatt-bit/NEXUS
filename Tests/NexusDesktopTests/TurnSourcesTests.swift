// Copyright (c) 2026 Vineet Bhatt
//
// Which sources each answer came from (DATA-7). Mocked: a temporary vault, an in-memory key,
// a private UserDefaults suite and a fake inference engine (see TestDoubles.swift). Speech is fed
// straight to the capture controller, so no microphone or recognizer is involved.
import Foundation
import NexusIntelligence
import XCTest
@testable import NexusCapture
@testable import NexusDesktop

@MainActor
final class TurnSourcesTests: WorkspaceTestCase {
    func testASpokenAnswerIsRecordedAsComingFromTheTranscript() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        let heard = TranscriptUpdate(segment: UUID(), text: "What is a heap?", language: "en-US", final: true)
        workspace.capture.receive(heard, source: TranscriptLine.systemAudio)

        workspace.ask("What is a queue?", as: .technical, page: .live)
        await finish(workspace)
        workspace.reviewSpokenQuestion()
        workspace.answerSpokenQuestion()
        await finish(workspace)
        workspace.ask("Shorter, please.", as: .technical, page: .live)
        await finish(workspace)

        let requests = await engine.requests
        let followUp = try XCTUnwrap(requests.last)
        XCTAssertEqual(followUp.history.map(\.sources), [[], [.transcript]])
        // History keeps the question that was asked: the reviewed spoken question, not the
        // transcript or the app's own request text.
        XCTAssertEqual(followUp.history.map(\.question), ["What is a queue?", "What is a heap?"])
        XCTAssertEqual(workspace.answers.current.map(\.question), ["What is a queue?", "What is a heap?",
                                                                   "Shorter, please."])
    }
}
