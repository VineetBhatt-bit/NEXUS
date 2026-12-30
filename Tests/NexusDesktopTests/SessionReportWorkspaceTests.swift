// Copyright (c) 2026 Vineet Bhatt
//
// How this session's runs reach the session report, through the `Workspace` facade. Mocked: a fake or held
// engine reports each route (TestDoubles.swift), with a temporary vault, an in-memory API key store and a
// private UserDefaults suite. No model, network or Keychain is used. These tests show that the app records
// the route an engine reports, with its page and timing; they do not show what a real engine reports.
import Foundation
import NexusIntelligence
import XCTest
@testable import NexusDesktop

@MainActor
final class SessionReportWorkspaceTests: WorkspaceTestCase {
    private let exported = Date(timeIntervalSince1970: 1_798_619_700)

    func testAnAnswerRecordsTheRouteTheEngineReportedWithItsPageAndTiming() async throws {
        let engine = FakeEngine()
        await engine.set(routeLabel: "api.example.com · model")
        await engine.set(routeSources: [.history])
        let workspace = makeWorkspace(engine: engine)
        XCTAssertFalse(workspace.hasSessionReport)
        workspace.page = .coding
        workspace.problem = "Reverse a linked list."
        workspace.ask(workspace.problem, as: .algorithms, page: .coding)
        await finish(workspace)

        let entry = try XCTUnwrap(workspace.answers.current.first)
        let record = try XCTUnwrap(workspace.answers.records[entry.id])
        XCTAssertEqual(record.page, .coding)
        XCTAssertEqual(record.label, "api.example.com · model")
        XCTAssertEqual(record.isLocal, false)
        XCTAssertEqual(record.sources, [.history])
        XCTAssertEqual(record.entryID, entry.id)
        XCTAssertEqual(record.firstTokenMS, entry.firstTokenMS)
        XCTAssertEqual(record.elapsedMS, entry.elapsedMS)
        XCTAssertEqual(workspace.answers.lastRecord, record)

        XCTAssertTrue(workspace.hasSessionReport)
        let report = workspace.sessionReport(exported: exported)
        XCTAssertEqual(report.exported, exported)
        XCTAssertEqual(report.page, .coding)
        XCTAssertEqual(report.entries.map(\.id), [entry.id])
        XCTAssertEqual(report.records, workspace.answers.records)
        XCTAssertFalse(report.generating)
        let text = report.markdown()
        XCTAssertTrue(text.contains("### Answer 1 · shared with a cloud provider"))
        XCTAssertTrue(text.contains("- Shared with the cloud provider: this request, with earlier turns."))
        XCTAssertTrue(text.contains("> Reverse a linked list\\."))
    }

    func testALocalRouteIsRecordedAsLocal() async throws {
        let engine = makeHeldEngine(route: "Ollama · small", local: true)
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("Explain a race condition.", as: .algorithms, page: .coding)
        try await waitUntil { await engine.isHolding() }
        let running = workspace.sessionReport(exported: exported)
        XCTAssertTrue(running.generating, "The running answer is not said to be left out")
        XCTAssertTrue(running.entries.isEmpty)
        XCTAssertFalse(workspace.hasSessionReport, "A still-running answer alone is not yet something to report")
        await engine.release()
        await finish(workspace)

        let entry = try XCTUnwrap(workspace.answers.current.first)
        XCTAssertEqual(workspace.answers.records[entry.id]?.isLocal, true)
        let text = workspace.sessionReport(exported: exported).markdown()
        XCTAssertTrue(text.contains("- Route: Local model"))
        XCTAssertTrue(text.contains("- Model: Ollama · small"))
        XCTAssertFalse(text.contains("· shared with a cloud provider"))
        XCTAssertFalse(text.contains("still being generated"))
    }

    func testAnEngineThatReportsNoRouteIsRecordedAsUnreported() async throws {
        let engine = FakeEngine()
        await engine.set(reportsRoute: false)
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("A question", as: .algorithms, page: .coding)
        await finish(workspace)
        let entry = try XCTUnwrap(workspace.answers.current.first)
        let record = try XCTUnwrap(workspace.answers.records[entry.id])
        XCTAssertNil(record.isLocal)
        let text = workspace.sessionReport(exported: exported).markdown()
        XCTAssertTrue(text.contains("- Route: Not reported by the inference engine"))
        XCTAssertFalse(text.contains("· shared with a cloud provider"))
    }

    func testAMockReviewAndARubricScoreKeepTheirRuns() async throws {
        let engine = FakeEngine()
        await engine.set(routeLabel: "api.example.com · model")
        await engine.set(reply: "Clear, but name a metric.")
        let workspace = makeWorkspace(engine: engine)
        workspace.page = .mock
        workspace.candidate = "I agreed to try my colleague's design first."
        workspace.ask(workspace.mockReviewPrompt, as: .mock, page: .mock)
        await finish(workspace)

        let entry = try XCTUnwrap(workspace.answers.current.first)
        let review = try XCTUnwrap(workspace.mockReviews.first)
        let reviewRun = try XCTUnwrap(review.run)
        XCTAssertEqual(reviewRun, workspace.answers.records[entry.id])
        XCTAssertEqual(reviewRun.entryID, entry.id)
        XCTAssertEqual(reviewRun.page, .mock)

        await engine.set(reply: "Not the rubric's format.")
        workspace.scoreMockAnswer()
        await finish(workspace)
        let rubric = try XCTUnwrap(workspace.mockRubricReviews.first)
        let rubricRun = try XCTUnwrap(rubric.run, "The score's run was not kept")
        XCTAssertNil(rubricRun.entryID, "A score makes no entry")
        XCTAssertEqual(rubricRun.page, .mock)
        XCTAssertEqual(rubricRun.isLocal, false)
        XCTAssertEqual(rubricRun.label, "api.example.com · model")
        XCTAssertEqual(workspace.answers.records.count, 1, "A score was recorded as an answer")

        let report = workspace.sessionReport(exported: exported)
        XCTAssertTrue(report.listedAnswers.isEmpty, "The review's own answer is listed again")
        let text = report.markdown()
        XCTAssertTrue(text.contains("### Mock review 1 · shared with a cloud provider"))
        XCTAssertTrue(text.contains("### Rubric estimate 1 · shared with a cloud provider"))
        XCTAssertTrue(text.contains("> Clear, but name a metric\\."))
        XCTAssertTrue(text.contains("#### Whole answer: Not scored"))
        XCTAssertFalse(text.contains("Not the rubric"), "The model's raw scoring reply is in the report")
    }

    func testDeletingAnAnswerOrEndingTheSessionDropsItsRecord() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.consentToSave = true
        workspace.ask("First", as: .algorithms, page: .coding)
        await finish(workspace)
        workspace.ask("Second", as: .algorithms, page: .coding)
        await finish(workspace)
        let first = try XCTUnwrap(workspace.answers.current.first)
        XCTAssertEqual(workspace.answers.records.count, 2)

        await workspace.deleteEntry(first)
        XCTAssertNil(workspace.answers.records[first.id], "A deleted answer's record is kept")
        XCTAssertEqual(Set(workspace.answers.records.keys), Set(workspace.answers.current.map(\.id)))

        workspace.page = .mock
        workspace.candidate = "A reply"
        workspace.ask(workspace.mockReviewPrompt, as: .mock, page: .mock)
        await finish(workspace)
        XCTAssertTrue(workspace.hasSessionReport)
        workspace.confirmEnd()
        XCTAssertTrue(workspace.answers.records.isEmpty)
        XCTAssertNil(workspace.answers.lastRecord)
        XCTAssertFalse(workspace.hasSessionReport)
        XCTAssertTrue(workspace.sessionReport(exported: exported).isEmpty)
    }

    func testOnlyTheAnswersStillInTheSessionKeepRecords() async throws {
        let workspace = makeWorkspace(engine: FakeEngine())
        for number in 1...101 {
            workspace.ask("Question \(number)", as: .algorithms, page: .coding)
            await finish(workspace)
        }
        XCTAssertEqual(workspace.answers.current.count, 100)
        XCTAssertEqual(Set(workspace.answers.records.keys), Set(workspace.answers.current.map(\.id)))
        XCTAssertEqual(workspace.answers.current.first?.question, "Question 2")
    }
}
