// Copyright (c) 2026 Vineet Bhatt
//
// Tests for the Coding page's isolated test run through the `Workspace` facade. Mocked:
// `FakeRunner` runs no code and starts no container (see TestDoubles.swift).
import Combine
import Foundation
import NexusIntelligence
import NexusVerification
import XCTest
@testable import NexusDesktop

@MainActor
final class CodingSessionTests: WorkspaceTestCase {
    func testCheckSendsTheEditorContentsAndShowsTheReport() async throws {
        let workspace = makeWorkspace()
        workspace.language = .go
        workspace.draftCode = "package main"
        workspace.caseRows = [CaseRow(input: "1 2", expected: "3"), CaseRow(input: "", expected: "")]
        await runner.hold(0)
        workspace.verify()
        XCTAssertTrue(workspace.checking)
        XCTAssertNil(workspace.report)
        try await waitUntil { await runner.isHolding(0) }
        let check = workspace.coding.checkInProgress

        await runner.release(0)
        await check?.value
        XCTAssertFalse(workspace.checking)
        XCTAssertEqual(workspace.report, FakeRunner.report(forCall: 0))
        let calls = await runner.calls
        XCTAssertEqual(calls.count, 1)
        let call = try XCTUnwrap(calls.first)
        XCTAssertEqual(call.language, .go)
        XCTAssertEqual(call.source, "package main")
        XCTAssertEqual(call.cases, [
            VerificationCase(input: "1 2", expectedOutput: "3"),
            VerificationCase(input: "", expectedOutput: ""),
        ])
    }

    func testStartingACheckClearsTheOldReport() async throws {
        let workspace = makeWorkspace()
        workspace.draftCode = "print(1)"
        workspace.verify()
        await workspace.coding.checkInProgress?.value
        XCTAssertEqual(workspace.report, FakeRunner.report(forCall: 0))

        // The views clear a stale result this way when the code or cases change.
        workspace.report = nil
        XCTAssertNil(workspace.coding.report)
        workspace.report = FakeRunner.report(forCall: 0)

        await runner.hold(1)
        workspace.verify()
        XCTAssertNil(workspace.report, "The previous check's result was shown during the new check")
    }

    func testSecondCheckWhileOneRunsIsIgnored() async throws {
        let workspace = makeWorkspace()
        workspace.draftCode = "print(1)"
        await runner.hold(0)
        workspace.verify()
        try await waitUntil { await runner.isHolding(0) }
        let first = workspace.coding.checkInProgress
        workspace.verify()
        XCTAssertEqual(workspace.coding.checkInProgress, first, "A second check replaced the running one")

        await runner.release(0)
        await first?.value
        // Give a wrongly started second run time to reach the runner.
        try await Task.sleep(nanoseconds: 50_000_000)
        let calls = await runner.calls
        XCTAssertEqual(calls.count, 1, "A second container run started while one was running")
    }

    func testCancelledCheckStopsTheRunAndShowsNoResult() async throws {
        let workspace = makeWorkspace()
        workspace.draftCode = "while True: pass"
        await runner.hold(0)
        workspace.verify()
        try await waitUntil { await runner.isHolding(0) }
        let check = workspace.coding.checkInProgress

        workspace.cancelCheck()
        XCTAssertFalse(workspace.checking)
        XCTAssertNil(workspace.coding.checkInProgress)
        await runner.release(0)
        await check?.value
        XCTAssertNil(workspace.report, "A cancelled check's result was shown")
        let cancelled = await runner.cancelled
        XCTAssertEqual(cancelled, [true], "The container run was not told to stop")
    }

    func testNewCheckAfterACancelShowsOnlyItsOwnResult() async throws {
        let workspace = makeWorkspace()
        workspace.draftCode = "print(1)"
        await runner.hold(0)
        await runner.hold(1)
        workspace.verify()
        try await waitUntil { await runner.isHolding(0) }
        let first = workspace.coding.checkInProgress
        workspace.cancelCheck()
        workspace.verify()
        try await waitUntil { await runner.isHolding(1) }
        let second = workspace.coding.checkInProgress

        // The cancelled run returns while the new one is still going.
        await runner.release(0)
        await first?.value
        XCTAssertTrue(workspace.checking, "The cancelled run ended the new check")
        XCTAssertNil(workspace.report, "The cancelled run's result was shown")
        XCTAssertEqual(workspace.coding.checkInProgress, second, "The new check can no longer be cancelled")

        await runner.release(1)
        await second?.value
        XCTAssertFalse(workspace.checking)
        XCTAssertEqual(workspace.report, FakeRunner.report(forCall: 1))
    }

    func testEndingTheSessionStopsTheCheckAndClearsTheEditor() async throws {
        let workspace = makeWorkspace()
        workspace.language = .rust
        workspace.draftCode = "fn main() {}"
        workspace.caseRows = [CaseRow(input: "a", expected: "b"), CaseRow(input: "c", expected: "d")]
        await runner.hold(0)
        workspace.verify()
        try await waitUntil { await runner.isHolding(0) }
        let check = workspace.coding.checkInProgress

        workspace.end()
        XCTAssertFalse(workspace.checking)
        XCTAssertEqual(workspace.draftCode, "")
        XCTAssertEqual(workspace.caseRows.count, 1)
        XCTAssertEqual(workspace.caseRows.first?.input, "")
        XCTAssertEqual(workspace.caseRows.first?.expected, "")
        XCTAssertNil(workspace.report)
        XCTAssertEqual(workspace.language, .rust, "The chosen language is kept")

        await runner.release(0)
        await check?.value
        XCTAssertNil(workspace.report, "The ended session's check result was shown")
        let cancelled = await runner.cancelled
        XCTAssertEqual(cancelled, [true], "The container run was not told to stop")
    }

    // Views observe only `Workspace`, so the coding model's changes must reach it,
    // synchronously and before the change.
    func testCodingChangesReachTheViewsBeforeTheyHappen() async throws {
        let workspace = makeWorkspace()
        var drafts: [String] = []
        var checking: [Bool] = []
        var reports: [VerificationReport?] = []
        let subscription = workspace.objectWillChange.sink { [unowned workspace] _ in
            drafts.append(workspace.draftCode)
            checking.append(workspace.checking)
            reports.append(workspace.report)
        }
        defer { subscription.cancel() }

        workspace.draftCode = "print(1)"
        XCTAssertEqual(drafts.last, "")

        let beforeSend = drafts.count
        workspace.coding.objectWillChange.send()
        XCTAssertEqual(drafts.count, beforeSend + 1)

        let beforeCheck = checking.count
        workspace.verify()
        XCTAssertEqual(checking.dropFirst(beforeCheck).first, false, "The views were told only after checking changed")
        let beforeResult = reports.count
        await workspace.coding.checkInProgress?.value
        XCTAssertGreaterThan(reports.count, beforeResult, "The result did not notify the views")
        XCTAssertEqual(reports.dropFirst(beforeResult).first ?? nil, nil, "The views were told only after the result")
        XCTAssertEqual(workspace.report, FakeRunner.report(forCall: 0))
    }

    func testCodingLanguageGoesWithCodingQuestions() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.language = .rust
        workspace.ask("Why does this not compile?", as: .technical, page: .coding)
        await finish(workspace)
        let requests = await engine.requests
        let request = try XCTUnwrap(requests.last)
        XCTAssertEqual(request.language, "Rust")
    }
}
