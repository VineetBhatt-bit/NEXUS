// Copyright (c) 2026 Vineet Bhatt
//
// Which sources each answer came from (DATA-7, DATA-9). Mocked: a temporary vault, an in-memory key,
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

    func testAnAnswerIsTaggedOnlyWithWhatItsRouteSent() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        let heard = TranscriptUpdate(segment: UUID(), text: "What is a heap?", language: "en-US", final: true)
        workspace.capture.receive(heard, source: TranscriptLine.systemAudio)
        workspace.reviewSpokenQuestion()
        workspace.answerSpokenQuestion()
        await finish(workspace)

        // The next route leaves the spoken turn out, as a cloud route without transcript sharing does.
        await engine.set(routeSources: [])
        workspace.ask("What is a queue?", as: .technical, page: .live)
        await finish(workspace)
        let requests = await engine.requests
        XCTAssertEqual(requests.last?.derivedSources, [.transcript], "The request held the spoken turn")
        XCTAssertEqual(workspace.answers.turns(for: .live).map(\.sources), [[.transcript], []],
                       "The answer is not tagged with a turn its route never sent")

        // An engine that reports no route leaves everything the request held.
        await engine.set(reportsRoute: false)
        workspace.ask("And a stack?", as: .technical, page: .live)
        await finish(workspace)
        XCTAssertEqual(workspace.answers.turns(for: .live).last?.sources, [.transcript])
    }
}
