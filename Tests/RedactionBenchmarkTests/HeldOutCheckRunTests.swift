// Copyright (c) 2026 Vineet Bhatt
// The held-out check on a real delivery (held-out writer plan, step 2). This is not a unit test, and nothing in it is
// mocked: it generates the held-out split from the writer's delivery with the given seed and the development
// templates, scores nothing, writes the writer-facing report and prints counts only. Its order is HeldOutCheck's
// (Harness/HeldOutCheck.swift), which HeldOutCheckTests checks on temporary files with fakes.
//
// It is opt-in: it runs only with NEXUS_BENCH_HELDOUT_CHECK=1, and any other value or none skips it. It never reads or
// writes the held-out run log, and it fails, with fixed words only, when it refuses or withholds the hash. Its privacy
// checks treat a literal piece of the delivery's markup that the public documents hold as public; it lays them out
// from the repository's development split (HeldOutRun.publicDocuments).
//
// Usage, all paths absolute and outside the repository; the previous delivery is optional, and the report file is new,
// empty or an earlier report of this check:
//   NEXUS_BENCH_HELDOUT_CHECK=1 \
//   NEXUS_BENCH_HELDOUT_CHECK_TEMPLATES=/absolute/exchange/heldout-templates.jsonl \
//   NEXUS_BENCH_HELDOUT_CHECK_SEED=<decimal seed> \
//   NEXUS_BENCH_HELDOUT_CHECK_REPORT=/absolute/exchange/check-report.md \
//   NEXUS_BENCH_HELDOUT_CHECK_PREVIOUS=/absolute/exchange/previous-templates.jsonl \
//     bash scripts/swift.sh test --filter HeldOutCheckRunTests

import Foundation
import XCTest

final class HeldOutCheckRunTests: XCTestCase {
    static let modeVariable = "NEXUS_BENCH_HELDOUT_CHECK"

    /// True only when the mode variable is exactly `1`.
    static func isEnabled(_ environment: [String: String]) -> Bool {
        guard let value = environment[modeVariable] else {
            return false
        }
        return value.unicodeScalars.elementsEqual("1".unicodeScalars)
    }

    /// Throws XCTSkip unless the mode variable is exactly `1` (HeldOutCheckTests checks it).
    static func requireEnabled(_ environment: [String: String]) throws {
        guard isEnabled(environment) else {
            throw XCTSkip("the held-out check runs only with \(modeVariable)=1")
        }
    }

    func testTheHeldOutCheck() throws {
        let variables = ProcessInfo.processInfo.environment
        try Self.requireEnabled(variables)
        let root = TemplateTestSupport.repositoryRoot
        let environment = HeldOutCheck.Environment(
            repositoryRoot: root,
            developmentTemplates: root.appendingPathComponent(HeldOutRunTests.developmentTemplatesPath),
            templatesPath: variables[HeldOutCheck.templatesVariable],
            seed: variables[HeldOutCheck.seedVariable],
            reportPath: variables[HeldOutCheck.reportVariable],
            previousPath: variables[HeldOutCheck.previousVariable],
            git: { HeldOutRunTests.git($0, root: root, inherited: variables) },
            today: { HeldOutLog.isoDate(Date(), timeZone: TimeZone.current) },
            output: { print($0) },
            publicDocuments: { commit, date in
                HeldOutRun.publicDocuments(repositoryRoot: root, commit: commit, date: date)
            }
        )
        let outcome = HeldOutCheck.run(environment)
        fflush(stdout)
        switch outcome {
        case .checked(hashPrinted: true):
            break
        case .checked(hashPrinted: false):
            XCTFail("the hash was withheld; the HELDOUT-CHECK lines and the report say why")
        case .refused:
            XCTFail("the held-out check refused; its HELDOUT-CHECK line says why")
        }
    }
}
