// Copyright (c) 2026 Vineet Bhatt
// The redaction benchmark's held-out run (harness step 7; PROTOCOL.md, "Held-out split", "Run log" and "Opt-in"). This
// is the benchmark itself, not a unit test, and nothing in it is mocked: it generates the held-out split from the
// writer's file, appends the run's entry to benchmarks/results/heldout-runs.md, scores the split with the app's own
// redaction through RealPaths, and prints counts per category only. Its order and its documents are HeldOutRun's
// (Harness/HeldOut.swift) and HeldOutReport's (Harness/HeldOutReport.swift), which HeldOutTests checks on temporary
// files with fakes.
//
// It is opt-in: it runs only with NEXUS_BENCH_HELDOUT=1, and any other value or none skips it. It reads the templates
// from NEXUS_BENCH_HELDOUT_TEMPLATES, an absolute path outside the repository, and the seed from the run log's corpus
// section, which must have been written by hand before the first scoring. It needs a clean working tree. Every run
// appends one row, and only the first counts as held-out; later runs are labelled "re-used, run k". Its privacy check
// treats a literal piece of the templates' markup that the public documents hold as public; it lays them out from the
// repository's development split (HeldOutRun.publicDocuments), which adds about the time of the dry check to a run.
//
// Usage, once the corpus section is committed:
//   NEXUS_BENCH_HELDOUT=1 NEXUS_BENCH_HELDOUT_TEMPLATES=/absolute/path/heldout-templates.jsonl \
//     bash scripts/swift.sh test --filter HeldOutRunTests
// Then commit the appended row with the results file, whatever the run printed or failed with.

import Foundation
import XCTest

final class HeldOutRunTests: XCTestCase {
    static let modeVariable = "NEXUS_BENCH_HELDOUT"
    static let templatesVariable = "NEXUS_BENCH_HELDOUT_TEMPLATES"
    static let developmentTemplatesPath = "benchmarks/redaction/dev-templates.jsonl"

    /// True only when the mode variable is exactly `1`.
    static func isEnabled(_ environment: [String: String]) -> Bool {
        guard let value = environment[modeVariable] else {
            return false
        }
        return value.unicodeScalars.elementsEqual("1".unicodeScalars)
    }

    /// Throws XCTSkip unless the mode variable is exactly `1` (HeldOutTests checks it).
    static func requireEnabled(_ environment: [String: String]) throws {
        guard isEnabled(environment) else {
            throw XCTSkip("the held-out run runs only with \(modeVariable)=1")
        }
    }

    func testTheHeldOutRun() throws {
        let variables = ProcessInfo.processInfo.environment
        try Self.requireEnabled(variables)
        let root = TemplateTestSupport.repositoryRoot
        let environment = HeldOutRun.Environment(
            repositoryRoot: root,
            runLog: root.appendingPathComponent(HeldOutLog.relativePath),
            developmentTemplates: root.appendingPathComponent(Self.developmentTemplatesPath),
            heldOutTemplatesPath: variables[Self.templatesVariable],
            git: { Self.git($0, root: root, inherited: variables) },
            today: { HeldOutLog.isoDate(Date(), timeZone: TimeZone.current) },
            score: { corpus in HeldOutScoring.scoreAll(corpus, redactor: RealPaths.redactor(for:)) },
            output: { print($0) },
            publicDocuments: { commit, date in
                HeldOutRun.publicDocuments(repositoryRoot: root, commit: commit, date: date)
            }
        )
        let outcome = HeldOutRun.run(environment)
        fflush(stdout)
        switch outcome {
        case .printed:
            break
        case .refused(let message), .failedAfterAppend(let message):
            XCTFail(message)
        }
    }

    /// The variables git keeps from `inherited`: PATH and HOME, and nothing else. So no inherited GIT_DIR,
    /// GIT_WORK_TREE, GIT_INDEX_FILE or GIT_CONFIG_PARAMETERS, nor any other variable, can point git at another
    /// repository, work tree, index or configuration (HeldOutTests checks it on temporary repositories).
    static func gitEnvironment(_ inherited: [String: String]) -> [String: String] {
        var environment: [String: String] = [:]
        for name in ["PATH", "HOME"] {
            if let value = inherited[name] {
                environment[name] = value
            }
        }
        return environment
    }

    /// Runs /usr/bin/git with `-C <root>` and the query's fixed arguments, in `gitEnvironment(inherited)`; its
    /// standard output when it exits with 0.
    static func git(_ query: HeldOutRun.GitQuery, root: URL, inherited: [String: String]) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = ["-C", root.path] + query.arguments
        process.environment = gitEnvironment(inherited)
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return nil
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }
}
