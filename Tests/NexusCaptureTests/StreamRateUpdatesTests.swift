// Copyright (c) 2026 Vineet Bhatt
//
// How rate changes reach a running screen-analysis stream (`StreamRateUpdates`). Mocked: `RecordedApply`
// (below) stands in for `SCStream.updateConfiguration`, so no stream, screen source or permission is
// involved. These tests show the order and outcome of the changes the controller sends; that a real
// stream takes them, and that the controller asks for the current rate once a stream runs, stay unchecked
// (docs/CAPTURE.md).
//
// Regressions (capture review, findings 1 to 3): a rate chosen while the stream was starting was lost;
// two quick changes could reach the stream out of order, so the older one won; and after a refused change
// nothing recorded the rate the stream still ran at.
import XCTest
@testable import NexusCapture

/// Records each rate it is asked to apply. It can hold the next one until the test releases it, and a
/// held one gives up by itself after 5 seconds, so a test that never releases it fails instead of hanging.
@MainActor
private final class RecordedApply {
    struct Refused: LocalizedError {
        var errorDescription: String? { "refused" }
    }

    private(set) var rates: [ScreenAnalysisRate] = []
    private(set) var mostAtOnce = 0
    private(set) var gaveUp = false
    var refused: Set<ScreenAnalysisRate> = []
    var holdsNext = false
    private var running = 0
    private var held: CheckedContinuation<Void, Never>?

    var isHolding: Bool { held != nil }

    func apply(_ rate: ScreenAnalysisRate) async throws {
        rates.append(rate)
        running += 1
        mostAtOnce = max(mostAtOnce, running)
        defer {
            running -= 1
        }
        if holdsNext {
            holdsNext = false
            await withCheckedContinuation { continuation in
                held = continuation
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                    guard let self, let held = self.held else {
                        return
                    }
                    self.gaveUp = true
                    self.held = nil
                    held.resume()
                }
            }
        }
        if refused.contains(rate) {
            throw Refused()
        }
    }

    func release() {
        held?.resume()
        held = nil
    }
}

@MainActor
final class StreamRateUpdatesTests: XCTestCase {
    private func updates(_ recorder: RecordedApply,
                         startedAt rate: ScreenAnalysisRate = .twoPerSecond) -> StreamRateUpdates {
        StreamRateUpdates(startedAt: rate) { rate in
            try await recorder.apply(rate)
        }
    }

    private func settle(_ updates: StreamRateUpdates) async {
        await updates.running?.value
    }

    func testARateChosenWhileTheStreamStartedIsAppliedOnceItRuns() async {
        let recorder = RecordedApply()
        // The stream was configured at 2 per second; the user chose 1 per second while it started.
        let updates = updates(recorder, startedAt: .twoPerSecond)
        updates.request(.onePerSecond)
        await settle(updates)
        XCTAssertEqual(recorder.rates, [.onePerSecond], "The rate chosen while the stream started was lost")
        XCTAssertEqual(updates.applied, .onePerSecond)
        XCTAssertNil(updates.failure)
    }

    func testTheRateTheStreamStartedWithIsNotSentAgain() async {
        let recorder = RecordedApply()
        let updates = updates(recorder, startedAt: .onePerSecond)
        updates.request(.onePerSecond)
        await settle(updates)
        XCTAssertEqual(recorder.rates, [])
        XCTAssertNil(updates.running)
    }

    func testQuickChangesAreAppliedOneAtATimeAndEndAtTheLatest() async throws {
        let recorder = RecordedApply()
        recorder.holdsNext = true
        let updates = updates(recorder, startedAt: .twoPerSecond)
        updates.request(.onePerSecond)
        for _ in 0..<500 where !recorder.isHolding {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(recorder.isHolding)
        // Two more changes while the first is being applied: only the latest is sent after it.
        updates.request(.onePerTwoSeconds)
        updates.request(.twoPerSecond)
        updates.request(.onePerTwoSeconds)
        XCTAssertEqual(recorder.rates, [.onePerSecond], "A change was sent while another was being applied")
        recorder.release()
        await settle(updates)

        XCTAssertEqual(recorder.rates, [.onePerSecond, .onePerTwoSeconds])
        XCTAssertEqual(recorder.mostAtOnce, 1, "Two changes were applied at once")
        XCTAssertEqual(updates.applied, .onePerTwoSeconds, "The stream did not end at the latest rate")
        XCTAssertFalse(recorder.gaveUp, "The held change had to give up by itself")
    }

    func testARefusedChangeKeepsTheRateBeforeAndSaysWhy() async {
        let recorder = RecordedApply()
        recorder.refused = [.onePerTwoSeconds]
        let updates = updates(recorder, startedAt: .twoPerSecond)
        updates.request(.onePerTwoSeconds)
        await settle(updates)
        XCTAssertEqual(updates.applied, .twoPerSecond, "A refused change was recorded as applied")
        XCTAssertEqual(updates.failure, "refused")
        XCTAssertEqual(recorder.rates, [.onePerTwoSeconds], "A refused change was retried by itself")

        // Back to the rate the stream runs at: nothing to send, and nothing is wrong any more.
        updates.request(.twoPerSecond)
        await settle(updates)
        XCTAssertNil(updates.failure)
        XCTAssertEqual(recorder.rates, [.onePerTwoSeconds])

        // A later change that succeeds clears the failure too.
        updates.request(.onePerTwoSeconds)
        await settle(updates)
        updates.request(.onePerSecond)
        await settle(updates)
        XCTAssertEqual(updates.applied, .onePerSecond)
        XCTAssertNil(updates.failure)
    }

    func testAChangeAskedForWhileAnotherFailsIsStillApplied() async throws {
        let recorder = RecordedApply()
        recorder.refused = [.onePerSecond]
        recorder.holdsNext = true
        let updates = updates(recorder, startedAt: .twoPerSecond)
        updates.request(.onePerSecond)
        for _ in 0..<500 where !recorder.isHolding {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        updates.request(.onePerTwoSeconds)
        recorder.release()
        await settle(updates)
        XCTAssertEqual(recorder.rates, [.onePerSecond, .onePerTwoSeconds])
        XCTAssertEqual(updates.applied, .onePerTwoSeconds)
        XCTAssertNil(updates.failure)
    }

    func testNothingIsSentOnceTheStreamEnded() async {
        let recorder = RecordedApply()
        let updates = updates(recorder)
        updates.end()
        updates.request(.onePerSecond)
        await settle(updates)
        XCTAssertEqual(recorder.rates, [])
        XCTAssertEqual(updates.applied, .twoPerSecond)
    }
}
