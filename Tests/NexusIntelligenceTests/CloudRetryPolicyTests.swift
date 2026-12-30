// Copyright (c) 2026 Vineet Bhatt
//
// The cloud retry policy (INT-8): which failures are retried, the backoff schedule, Retry-After,
// and the retry loop. Pure unit tests: no network, and nothing sleeps. The loop's attempt, wait
// and permission check are closures that record what the loop asks of them.
import Foundation
import XCTest
@testable import NexusIntelligence

final class CloudRetryPolicyTests: XCTestCase {
    private func rejected(_ status: Int, retryAfter: TimeInterval? = nil) -> ProviderRejection {
        ProviderRejection(status: status, retryAfter: retryAfter)
    }

    // MARK: Schedule

    func testTheCloudPolicyMakesThreeAttemptsWaitingOneThenTwoSeconds() {
        let policy = RetryPolicy.cloud
        XCTAssertEqual(policy.attempts, 3)
        XCTAssertEqual(policy.delay(beforeRetry: 1, after: rejected(503)), 1)
        XCTAssertEqual(policy.delay(beforeRetry: 2, after: rejected(503)), 2)
        XCTAssertNil(policy.delay(beforeRetry: 3, after: rejected(503)), "A fourth attempt was allowed")
        XCTAssertNil(policy.delay(beforeRetry: 0, after: rejected(503)))
        XCTAssertEqual(policy.retryAfterCap, 10)
    }

    func testTheBackoffDoublesUpToItsCeiling() {
        let policy = RetryPolicy(attempts: 10, initialDelay: 0.5, maximumDelay: 4, retryAfterCap: 10)
        XCTAssertEqual((1...7).map(policy.backoff(beforeRetry:)), [0.5, 1, 2, 4, 4, 4, 4])
        XCTAssertEqual(policy.backoff(beforeRetry: 0), 0)
        XCTAssertEqual(policy.backoff(beforeRetry: 1_000), 4, "A late retry overflowed the schedule")
        XCTAssertEqual(policy.delay(beforeRetry: 9, after: URLError(.networkConnectionLost)), 4)
        XCTAssertNil(policy.delay(beforeRetry: 10, after: URLError(.networkConnectionLost)))
    }

    // MARK: Which failures

    func testOnlyALostConnectionAnd429And502To504AreRetried() {
        for status in [429, 502, 503, 504] {
            XCTAssertEqual(RetryPolicy.verdict(for: rejected(status)), .retry(retryAfter: nil), "\(status)")
        }
        XCTAssertEqual(RetryPolicy.verdict(for: URLError(.networkConnectionLost)), .retry(retryAfter: nil))
        let neverRetried: [Error] = [
            rejected(400), rejected(401), rejected(403), rejected(404), rejected(408), rejected(409),
            rejected(413), rejected(422), rejected(500), rejected(501), rejected(505),
            URLError(.timedOut), URLError(.cannotConnectToHost), URLError(.cannotFindHost), URLError(.cancelled),
            URLError(.notConnectedToInternet), URLError(.secureConnectionFailed), CancellationError(),
            InferenceFailure.incomplete, InferenceFailure.noAnswer, InferenceFailure.invalidStream,
            InferenceFailure.rejected(503), InferenceFailure.cloudDisabled,
        ]
        for error in neverRetried {
            XCTAssertEqual(RetryPolicy.verdict(for: error), .stop, "\(error)")
            XCTAssertNil(RetryPolicy.cloud.delay(beforeRetry: 1, after: error), "\(error)")
        }
    }

    func testRetryAfterIsHonouredUpToTheCapAndNeverShortensTheBackoff() {
        let policy = RetryPolicy.cloud
        XCTAssertEqual(RetryPolicy.verdict(for: rejected(429, retryAfter: 4)), .retry(retryAfter: 4))
        XCTAssertEqual(policy.delay(beforeRetry: 1, after: rejected(429, retryAfter: 4)), 4)
        XCTAssertEqual(policy.delay(beforeRetry: 1, after: rejected(429, retryAfter: 10)), 10)
        XCTAssertNil(policy.delay(beforeRetry: 1, after: rejected(429, retryAfter: 10.5)), "The cap was passed")
        XCTAssertNil(policy.delay(beforeRetry: 1, after: rejected(503, retryAfter: 3_600)))
        XCTAssertEqual(policy.delay(beforeRetry: 2, after: rejected(429, retryAfter: 0.5)), 2,
                       "A short Retry-After cut the backoff")
        XCTAssertEqual(policy.delay(beforeRetry: 1, after: rejected(429, retryAfter: 0)), 1)
        XCTAssertEqual(policy.delay(beforeRetry: 1, after: rejected(502, retryAfter: 6)), 6)
        XCTAssertNil(policy.delay(beforeRetry: 1, after: rejected(400, retryAfter: 1)),
                     "Retry-After made a 400 retryable")
    }

    // MARK: Retry-After

    func testRetryAfterReadsSecondsAndTheThreeHTTPDateForms() {
        let now = Date(timeIntervalSince1970: 784_111_747)  // Sun, 06 Nov 1994 08:49:07 GMT
        XCTAssertEqual(RetryAfter.seconds("7", now: now), 7)
        XCTAssertEqual(RetryAfter.seconds(" 12 ", now: now), 12)
        XCTAssertEqual(RetryAfter.seconds("0", now: now), 0)
        XCTAssertEqual(RetryAfter.seconds("Sun, 06 Nov 1994 08:49:37 GMT", now: now), 30)
        XCTAssertEqual(RetryAfter.seconds("Sunday, 06-Nov-94 08:49:37 GMT", now: now), 30)
        XCTAssertEqual(RetryAfter.seconds("Sun Nov  6 08:49:37 1994", now: now), 30)
        XCTAssertEqual(RetryAfter.seconds("Sun, 06 Nov 1994 08:48:37 GMT", now: now), 0, "A past date waits 0")
        let huge = RetryAfter.seconds("99999999999999999999999", now: now)
        XCTAssertGreaterThan(huge ?? 0, RetryPolicy.cloud.retryAfterCap, "A huge wait read as a short one")
        for unreadable in [nil, "", "  ", "-5", "1.5", "soon", "7 seconds", "Sun, 06 Nov 1994"] {
            XCTAssertNil(RetryAfter.seconds(unreadable, now: now), unreadable ?? "nil")
        }
    }

    // MARK: The loop

    func testTheLoopWaitsThenChecksPermissionBeforeEachRetry() async throws {
        var log: [String] = []
        var failures: [Error] = [rejected(503), URLError(.networkConnectionLost)]
        try await RetryPolicy.cloud.run(pause: { log.append("wait \($0)") }, permit: { log.append("permit") },
                                        attempt: {
            log.append("attempt")
            if !failures.isEmpty {
                throw failures.removeFirst()
            }
        })
        XCTAssertEqual(log, ["attempt", "wait 1.0", "permit", "attempt", "wait 2.0", "permit", "attempt"])
    }

    func testARefusedPermissionSendsNoRetry() async {
        var attempts = 0
        do {
            try await RetryPolicy.cloud.run(pause: { _ in }, permit: { throw InferenceFailure.cloudDisabled },
                                            attempt: {
                attempts += 1
                throw self.rejected(503)
            })
            XCTFail("A refused permission did not end the run")
        } catch InferenceFailure.cloudDisabled {
        } catch {
            XCTFail("Unexpected error \(error)")
        }
        XCTAssertEqual(attempts, 1)
    }

    func testAnInterruptedWaitSendsNoRetry() async {
        var attempts = 0
        var permits = 0
        do {
            try await RetryPolicy.cloud.run(pause: { _ in throw CancellationError() }, permit: { permits += 1 },
                                            attempt: {
                attempts += 1
                throw self.rejected(429, retryAfter: 2)
            })
            XCTFail("An interrupted wait did not end the run")
        } catch is CancellationError {
        } catch {
            XCTFail("Unexpected error \(error)")
        }
        XCTAssertEqual(attempts, 1)
        XCTAssertEqual(permits, 0)
    }

    func testAFailureThatIsNotTransientEndsTheRunAtOnce() async {
        var waits = 0
        var attempts = 0
        do {
            try await RetryPolicy.cloud.run(pause: { _ in waits += 1 }, permit: {}, attempt: {
                attempts += 1
                throw self.rejected(401)
            })
            XCTFail("A 401 was not thrown")
        } catch {
            XCTAssertEqual(error as? ProviderRejection, rejected(401))
        }
        XCTAssertEqual(attempts, 1)
        XCTAssertEqual(waits, 0)
    }

    func testTheLastAttemptsFailureIsThrown() async {
        var waits: [TimeInterval] = []
        var attempts = 0
        do {
            try await RetryPolicy.cloud.run(pause: { waits.append($0) }, permit: {}, attempt: {
                attempts += 1
                throw self.rejected(500 + attempts + 1)
            })
            XCTFail("The run did not give up")
        } catch {
            XCTAssertEqual(error as? ProviderRejection, rejected(504), "Not the last attempt's failure")
        }
        XCTAssertEqual(attempts, 3)
        XCTAssertEqual(waits, [1, 2])
    }
}
