// Copyright (c) 2026 Vineet Bhatt
//
// How screen analysis paces OCR (`OCRPacing`) and checks a held-back change again (`FrameRecheck`). Real tests:
// the pacing is pure logic given explicit times, and the recheck runs on a real dispatch queue with short real
// delays. Nothing is faked. That the capture controller hands the pacing the chosen rate, and that a real
// ScreenCaptureKit stream sends no new frame while the screen is still, stay unchecked (docs/CAPTURE.md).
import Foundation
import XCTest
@testable import NexusCapture

final class OCRPacingTests: XCTestCase {
    // MARK: Pacing

    func testTheFirstFrameIsReadAtOnce() {
        for rate in ScreenAnalysisRate.allCases {
            let pacing = OCRPacing(rate: rate)
            XCTAssertEqual(pacing.decision(large: true, at: 0), .read)
            XCTAssertEqual(pacing.decision(large: false, at: 0), .read)
        }
    }

    func testALargeChangeIsReadOnceTheChosenIntervalHasPassed() {
        let cases: [(ScreenAnalysisRate, TimeInterval)] = [(.twoPerSecond, 0.5), (.onePerSecond, 1),
                                                          (.onePerTwoSeconds, 2)]
        for (rate, interval) in cases {
            var pacing = OCRPacing(rate: rate)
            pacing.recordRead(large: true, at: 10)
            XCTAssertEqual(pacing.chosenInterval, interval)
            XCTAssertEqual(pacing.decision(large: true, at: 10 + interval / 2), .wait(until: 10 + interval), "\(rate)")
            XCTAssertEqual(pacing.decision(large: true, at: 10 + interval), .read, "\(rate)")
            XCTAssertEqual(pacing.decision(large: true, at: 10 + interval * 3), .read, "\(rate)")
        }
    }

    func testSmallChangesWaitTwiceAsLongEachTimeUpToFourSeconds() {
        let cases: [(ScreenAnalysisRate, [TimeInterval])] = [
            (.twoPerSecond, [0.5, 1, 2, 4, 4, 4]),
            (.onePerSecond, [1, 2, 4, 4]),
            (.onePerTwoSeconds, [2, 4, 4]),
        ]
        for (rate, intervals) in cases {
            var pacing = OCRPacing(rate: rate)
            var now: TimeInterval = 100
            pacing.recordRead(large: true, at: now)
            for interval in intervals {
                XCTAssertEqual(pacing.smallChangeInterval, interval, "\(rate)")
                XCTAssertEqual(pacing.decision(large: false, at: now + interval - 0.01),
                               .wait(until: now + interval), "\(rate)")
                now += interval
                XCTAssertEqual(pacing.decision(large: false, at: now), .read, "\(rate)")
                pacing.recordRead(large: false, at: now)
            }
        }
    }

    func testALargeChangeReturnsSmallChangesToTheChosenRate() {
        var pacing = OCRPacing(rate: .twoPerSecond)
        pacing.recordRead(large: true, at: 0)
        pacing.recordRead(large: false, at: 0.5)
        pacing.recordRead(large: false, at: 1.5)
        pacing.recordRead(large: false, at: 3.5)
        XCTAssertEqual(pacing.smallChangeInterval, 4)
        // While small changes wait 4 seconds, a large one still needs only the chosen interval.
        XCTAssertEqual(pacing.decision(large: false, at: 4), .wait(until: 7.5))
        XCTAssertEqual(pacing.decision(large: true, at: 4), .read)
        pacing.recordRead(large: true, at: 4)
        XCTAssertEqual(pacing.smallChangeInterval, 0.5)
        XCTAssertEqual(pacing.decision(large: false, at: 4.5), .read)
    }

    func testAChosenRateAppliesAtOnceAndSmallChangesStartAgainFromIt() {
        var pacing = OCRPacing(rate: .twoPerSecond)
        pacing.recordRead(large: true, at: 0)
        pacing.recordRead(large: false, at: 0.5)
        pacing.choose(.onePerTwoSeconds)
        XCTAssertEqual(pacing.rate, .onePerTwoSeconds)
        XCTAssertEqual(pacing.smallChangeInterval, 2)
        XCTAssertEqual(pacing.decision(large: true, at: 1), .wait(until: 2.5))
        XCTAssertEqual(pacing.decision(large: false, at: 2.5), .read)
        pacing.choose(.twoPerSecond)
        XCTAssertEqual(pacing.smallChangeInterval, 0.5)
        XCTAssertEqual(pacing.decision(large: false, at: 1), .read)
        XCTAssertEqual(OCRPacing(rate: .onePerTwoSeconds).longestInterval, 4)
        XCTAssertEqual(OCRPacing(rate: .twoPerSecond).longestInterval, 4)
    }

    func testReadsNeverComeFasterThanTheChosenRateAndASmallChangeWaitsAtMostFourSeconds() {
        // A long seeded run of frames at uneven times, small and large changes, and rate changes. Times are
        // multiples of 1/1,024 s, like every interval, so the sums are exact and the comparisons strict.
        var generator = PacingTestRandom(seed: 2_026)
        var pacing = OCRPacing(rate: .standard)
        var now: TimeInterval = 0
        var lastRead: TimeInterval?
        var reads = 0
        var waits = 0
        for _ in 0..<20_000 {
            now += Double(generator.next() % 1_536 + 1) / 1_024
            if generator.next() % 50 == 0 {
                let rates = ScreenAnalysisRate.allCases
                pacing.choose(rates[Int(generator.next() % UInt64(rates.count))])
            }
            let large = generator.next() % 4 == 0
            switch pacing.decision(large: large, at: now) {
            case .read:
                if let lastRead {
                    XCTAssertGreaterThanOrEqual(now - lastRead, pacing.chosenInterval, "faster than the chosen rate")
                }
                pacing.recordRead(large: large, at: now)
                lastRead = now
                reads += 1
            case .wait(let due):
                guard let last = lastRead else {
                    XCTFail("a frame waited before any was read")
                    continue
                }
                XCTAssertGreaterThan(due, now)
                XCTAssertGreaterThanOrEqual(due - last, pacing.chosenInterval)
                XCTAssertLessThanOrEqual(due - last, pacing.longestInterval)
                if large {
                    XCTAssertEqual(due - last, pacing.chosenInterval, accuracy: 1e-9)
                }
                waits += 1
            }
        }
        XCTAssertGreaterThan(reads, 1_000)
        XCTAssertGreaterThan(waits, 1_000)
    }

    // MARK: Recheck

    func testADueCheckRunsOnceOnItsQueue() {
        let queue = DispatchQueue(label: "test.recheck.due")
        let recheck = FrameRecheck()
        let ran = expectation(description: "the check runs")
        ran.assertForOverFulfill = true
        queue.sync {
            recheck.replace(at: 1.05, on: queue, now: 1) {
                dispatchPrecondition(condition: .onQueue(queue))
                ran.fulfill()
            }
        }
        wait(for: [ran], timeout: 2)
        // A second fulfilment would fail the test; give it time to happen.
        let settled = expectation(description: "nothing more runs")
        queue.asyncAfter(deadline: .now() + 0.2) {
            settled.fulfill()
        }
        wait(for: [settled], timeout: 2)
    }

    func testACheckRunsNoEarlierThanItIsDue() {
        let queue = DispatchQueue(label: "test.recheck.early")
        let recheck = FrameRecheck()
        let ran = expectation(description: "the check runs")
        var elapsed: TimeInterval = 0
        let start = ProcessInfo.processInfo.systemUptime
        queue.sync {
            recheck.replace(at: start + 0.15, on: queue, now: start) {
                elapsed = ProcessInfo.processInfo.systemUptime - start
                ran.fulfill()
            }
        }
        wait(for: [ran], timeout: 2)
        XCTAssertGreaterThanOrEqual(elapsed, 0.15)
    }

    func testReplacingACheckCancelsTheOneBefore() {
        let queue = DispatchQueue(label: "test.recheck.replace")
        let recheck = FrameRecheck()
        let first = expectation(description: "the replaced check does not run")
        first.isInverted = true
        let second = expectation(description: "the latest check runs")
        queue.sync {
            recheck.replace(at: 0.05, on: queue, now: 0) {
                first.fulfill()
            }
            recheck.replace(at: 0.1, on: queue, now: 0) {
                second.fulfill()
            }
        }
        wait(for: [second, first], timeout: 0.5)
    }

    func testNoDueTimeOrACancelRunsNoCheck() {
        let queue = DispatchQueue(label: "test.recheck.cancel")
        let recheck = FrameRecheck()
        let cleared = expectation(description: "a check replaced by none does not run")
        cleared.isInverted = true
        let cancelled = expectation(description: "a cancelled check does not run")
        cancelled.isInverted = true
        queue.sync {
            recheck.replace(at: 0.05, on: queue, now: 0) {
                cleared.fulfill()
            }
            recheck.replace(at: nil, on: queue) {
                cleared.fulfill()
            }
        }
        let other = FrameRecheck()
        queue.sync {
            other.replace(at: 0.05, on: queue, now: 0) {
                cancelled.fulfill()
            }
            other.cancel()
        }
        wait(for: [cleared, cancelled], timeout: 0.4)
    }

    func testACheckAlreadyDueRunsPromptly() {
        let queue = DispatchQueue(label: "test.recheck.past")
        let recheck = FrameRecheck()
        let ran = expectation(description: "the check runs")
        queue.sync {
            recheck.replace(at: 5, on: queue, now: 9) {
                ran.fulfill()
            }
        }
        wait(for: [ran], timeout: 1)
    }
}
