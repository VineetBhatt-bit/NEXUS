// Copyright (c) 2026 Vineet Bhatt
//
// The performance tests' own support (M10): nearest-rank percentiles, the printed line, the growth
// guard's rule and its power, and the inputs' exact sizes. Unit tests of pure logic, except the
// guard's power test, which times two synthetic loops on this machine. No app type is faked.
import Foundation
import XCTest
@testable import NexusIntelligence

final class HotPathSupportTests: XCTestCase {
    // MARK: Nearest-rank percentiles

    func testNearestRankPercentilesOfTwentySamples() {
        // 1 to 20 in a fixed shuffled order.
        let values: [Double] = [7, 19, 2, 14, 11, 20, 5, 16, 1, 9, 13, 3, 18, 8, 15, 4, 12, 17, 6, 10]
        XCTAssertEqual(NearestRank.percentile(values, 50), 10, "Rank ceil(0.5 * 20) = 10")
        XCTAssertEqual(NearestRank.percentile(values, 95), 19, "Rank ceil(0.95 * 20) = 19")
        XCTAssertEqual(NearestRank.percentile(values, 96), 20, "Rank ceil(0.96 * 20) = 20")
        XCTAssertEqual(NearestRank.percentile(values, 100), 20)
        XCTAssertEqual(NearestRank.percentile(values, 0), 1, "The rank is at least 1")
        XCTAssertEqual(NearestRank.percentile(values, 5), 1, "Rank ceil(0.05 * 20) = 1")
        XCTAssertEqual(NearestRank.percentile(values, 5.01), 2, "Rank ceil(1.002) = 2")
    }

    func testNearestRankPercentilesAreValuesFromTheSample() {
        XCTAssertNil(NearestRank.percentile([], 50))
        XCTAssertEqual(NearestRank.percentile([4.5], 50), 4.5)
        XCTAssertEqual(NearestRank.percentile([4.5], 95), 4.5)
        XCTAssertEqual(NearestRank.percentile([3, 1, 2], 50), 2, "Rank ceil(1.5) = 2, no interpolation")
        XCTAssertEqual(NearestRank.percentile([1, 2, 3, 4], 50), 2, "Rank 2, not the mean of the middle two")
        let hundred = (1...100).map(Double.init)
        XCTAssertEqual(NearestRank.percentile(hundred, 7), 7, "An integral percent gives the exact rank")
        XCTAssertEqual(NearestRank.percentile(hundred, 95), 95)
    }

    // MARK: The opt-in switch

    func testOnlyNexusPerfSetToOneTurnsTheMeasurementsOn() {
        XCTAssertEqual(HotPathMode.variable, "NEXUS_PERF")
        XCTAssertTrue(HotPathMode.isEnabled(in: ["NEXUS_PERF": "1"]))
        XCTAssertTrue(HotPathMode.isEnabled(in: ["NEXUS_PERF": "1", "NEXUS_LIVE_OLLAMA": "1"]))
        XCTAssertFalse(HotPathMode.isEnabled(in: [:]), "Default runs skip the measurements")
        for value in ["", "0", "true", "yes", " 1", "1 ", "01"] {
            XCTAssertFalse(HotPathMode.isEnabled(in: ["NEXUS_PERF": value]), "NEXUS_PERF=\(value)")
        }
        XCTAssertFalse(HotPathMode.isEnabled(in: ["nexus_perf": "1"]), "The name is case-sensitive")
        XCTAssertGreaterThanOrEqual(HotPathMode.iterations, 20)
    }

    // MARK: The printed line

    func testDurationsArePrintedInASuitableUnit() {
        XCTAssertEqual(HotPathReport.format(seconds: 0.000_012_3), "12.30 µs")
        XCTAssertEqual(HotPathReport.format(seconds: 0.004_5), "4.500 ms")
        XCTAssertEqual(HotPathReport.format(seconds: 1.5), "1.500 s")
        let samples = (1...20).map { Double($0) / 1_000 }
        let line = HotPathReport.line("Path", samples: samples, detail: "input")
        XCTAssertTrue(line.hasPrefix("NEXUS-PERF Path: n=20 P50=10.000 ms P95=19.000 ms per call (input; "), line)
    }

    // MARK: The growth guard

    func testTheGuardFailsOnlyAboveTheLimit() {
        XCTAssertEqual(GrowthGuard.maximumRatio, pow(Double(GrowthGuard.sizeFactor), 1.5), accuracy: 1e-12,
                       "The limit is time growing as the input to the power 1.5")
        let linear = GrowthGuard.Measurement(smallSeconds: 0.002, largeSeconds: 0.008, repeats: 1)
        XCTAssertEqual(linear.ratio, 4, accuracy: 1e-9)
        XCTAssertFalse(linear.isPathological)
        let atTheLimit = GrowthGuard.Measurement(smallSeconds: 1, largeSeconds: 8, repeats: 1)
        XCTAssertFalse(atTheLimit.isPathological, "The limit itself passes")
        let over = GrowthGuard.Measurement(smallSeconds: 1, largeSeconds: 8.01, repeats: 1)
        XCTAssertTrue(over.isPathological)
        let quadratic = GrowthGuard.Measurement(smallSeconds: 0.002, largeSeconds: 0.032, repeats: 1)
        XCTAssertTrue(quadratic.isPathological)
        let instant = GrowthGuard.Measurement(smallSeconds: 0, largeSeconds: 0.001, repeats: 1)
        XCTAssertTrue(instant.isPathological, "A zero small time does not divide by zero")
    }

    func testTheGuardFailsOnlyWhenEveryAttemptIsOverTheLimit() {
        let within = GrowthGuard.Measurement(smallSeconds: 1, largeSeconds: 4, repeats: 1)
        let over = GrowthGuard.Measurement(smallSeconds: 1, largeSeconds: 16, repeats: 1)
        XCTAssertFalse(GrowthGuard.isPathological([]), "No attempt shows nothing")
        XCTAssertFalse(GrowthGuard.isPathological([within]))
        XCTAssertFalse(GrowthGuard.isPathological([over, within]), "A burst of load is measured again")
        XCTAssertFalse(GrowthGuard.isPathological([over, over, within]))
        XCTAssertTrue(GrowthGuard.isPathological([over]))
        XCTAssertTrue(GrowthGuard.isPathological([over, over, over]))
    }

    func testTheGuardTellsAQuadraticLoopFromALinearOne() {
        // Real timing of two synthetic loops on this machine, 4 times the input each. The quadratic one
        // is measured up to `GrowthGuard.attempts` times, as the linear one is (review fix, 2026-12-30).
        var ratios: [Double] = []
        var checksum = 0
        let quadratic = GrowthGuard.anyAttemptIsPathological {
            let result = GrowthGuard.measure(small: { Self.quadraticLoop(300) }, large: { Self.quadraticLoop(1_200) })
            ratios.append(result.measurement.ratio)
            checksum &+= result.checksum
            return result.measurement
        }
        XCTAssertTrue(quadratic, "A quadratic loop measured only \(ratios) times as long")
        XCTAssertGreaterThan(checksum, 0)
        let linear = GrowthGuard.check(small: { Self.linearLoop(100_000) }, large: { Self.linearLoop(400_000) })
        XCTAssertFalse(GrowthGuard.isPathological(linear.attempts),
                       "A linear loop measured \(linear.attempts.map(\.ratio)) times as long")
        XCTAssertTrue((1...GrowthGuard.attempts).contains(linear.attempts.count), "\(linear.attempts.count) attempts")
        XCTAssertGreaterThan(linear.checksum, 0, "The timed work returned nothing")
    }

    func testThePowerCheckMeasuresAgainUntilAnAttemptIsOverTheLimit() {
        // Scripted measurements, no timing (review fix, 2026-12-30): one quiet attempt is measured again.
        let within = GrowthGuard.Measurement(smallSeconds: 1, largeSeconds: 4, repeats: 1)
        let over = GrowthGuard.Measurement(smallSeconds: 1, largeSeconds: 16, repeats: 1)
        var script = [within, within, over]
        var calls = 0
        XCTAssertTrue(GrowthGuard.anyAttemptIsPathological {
            calls += 1
            return script.removeFirst()
        })
        XCTAssertEqual(calls, 3)
        calls = 0
        XCTAssertFalse(GrowthGuard.anyAttemptIsPathological {
            calls += 1
            return within
        })
        XCTAssertEqual(calls, GrowthGuard.attempts, "Every attempt was within the limit")
        calls = 0
        XCTAssertTrue(GrowthGuard.anyAttemptIsPathological {
            calls += 1
            return over
        })
        XCTAssertEqual(calls, 1, "It stops at the first attempt over the limit")
    }

    // MARK: The inputs

    func testEveryInputHasExactlyTheBytesAskedForAndIsTheSameEachTime() {
        let criteria = Rubric.criteria(for: RubricFamily.technical)
        let answer = HotPathInputs.prose(bytes: 4_096, seed: 2)
        let generators: [(String, (Int) -> String, Int)] = [
            ("prose", { HotPathInputs.prose(bytes: $0, seed: 2) }, 48_000),
            ("prompt", HotPathInputs.prompt(bytes:), 48_000),
            ("address run", HotPathInputs.addressRun(bytes:), 12_000),
            ("transcript", HotPathInputs.transcript(bytes:), 65_536),
            ("unbroken line", HotPathInputs.unbrokenLine(bytes:), 32_000),
            ("mixed text", HotPathInputs.mixedText(bytes:), 65_536),
            ("letter run", HotPathInputs.letterRun(bytes:), 16_384),
            ("reply", { HotPathInputs.rubricReply(bytes: $0, criteria: criteria, answer: answer) }, 16_384),
            ("plain reply", { HotPathInputs.plainReply(bytes: $0, criteria: criteria) }, 16_384),
        ]
        for (name, generate, bytes) in generators {
            let text = generate(bytes)
            XCTAssertEqual(text.utf8.count, bytes, name)
            XCTAssertEqual(generate(bytes), text, "\(name) is deterministic")
            XCTAssertFalse(text.unicodeScalars.contains("\u{FFFD}"), "\(name) is valid text")
        }
        XCTAssertTrue(HotPathInputs.prompt(bytes: 48_000).hasPrefix(String(HotPathInputs.prompt(bytes: 12_000)
            .prefix(10_000))), "A smaller input is the start of a larger one")
    }

    func testThePlainReplyHasNoEscapeAndLongStrings() throws {
        let criteria = Rubric.criteria(for: RubricFamily.technical)
        let reply = HotPathInputs.plainReply(bytes: 16_384, criteria: criteria)
        XCTAssertFalse(reply.contains("\\"), "No escape, so the reader takes the plain-character path")
        let entries = try RubricDecoder.readEntries(reply, criteria: criteria)
        XCTAssertEqual(Set(entries.keys), Set(criteria.map(\.id)))
        for entry in entries.values {
            XCTAssertGreaterThan(entry.evidence.utf8.count, 1_500, "Each string fills its share of the reply")
            XCTAssertGreaterThan(entry.improvement.utf8.count, 1_500)
        }
    }

    func testQuotesAndImprovementsAreWholeWords() {
        let text = "Alpha beta gamma delta epsilon zeta"
        XCTAssertEqual(HotPathInputs.quote(in: text, from: 0, characters: 13), "Alpha beta")
        XCTAssertEqual(HotPathInputs.quote(in: text, from: 0.1, characters: 100), "beta gamma delta epsilon zeta")
        XCTAssertEqual(HotPathInputs.quote(in: text, from: 0.1, characters: 10), "beta gamma")
        let improvement = HotPathInputs.improvement(characters: 300)
        XCTAssertLessThanOrEqual(improvement.count, 300)
        XCTAssertGreaterThan(improvement.count, 280)
        XCTAssertTrue(HotPathInputs.advice.hasPrefix(improvement))
        XCTAssertFalse(RubricDecoder.statesAScore(improvement), "Control: the advice states no score")
    }

    // MARK: Helpers

    private static func quadraticLoop(_ count: Int) -> Int {
        var sum = 0
        for outer in 0..<count {
            for inner in 0..<count {
                sum &+= outer ^ inner
            }
        }
        return sum | 1
    }

    private static func linearLoop(_ count: Int) -> Int {
        var sum = 0
        for index in 0..<count {
            sum &+= index ^ (index >> 3)
        }
        return sum | 1
    }
}
