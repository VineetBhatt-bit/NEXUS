// Copyright (c) 2026 Vineet Bhatt
// Reads and generates the development templates, benchmarks/redaction/dev-templates.jsonl (TEMPLATE_FORMAT.md,
// "Files"). Every template must read cleanly, every item must pass its checks under several seeds, and every
// category and row that has templates must meet Appendix A's target. The report is printed for review.
//
// NEXUS_TEMPLATE_FILE names another file to check the same way, such as a writer's draft.

import Foundation
import XCTest

final class DevelopmentTemplateTests: XCTestCase {
    private typealias T = TemplateTestSupport

    /// The development seed is fixed with the first corpus version. Until then, and as a guard afterwards, the
    /// templates must generate under several seeds, so that none passes by the luck of one stream.
    private static let seeds: [UInt64] = [1, 2, 3]

    private func templateFile() throws -> (file: TemplateFile, path: String) {
        let environment = ProcessInfo.processInfo.environment
        let defaultPath = T.repositoryRoot.appendingPathComponent("benchmarks/redaction/dev-templates.jsonl").path
        let path = environment["NEXUS_TEMPLATE_FILE"] ?? defaultPath
        guard FileManager.default.fileExists(atPath: path) else {
            throw XCTSkip("No template file at \(path) yet.")
        }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        return (TemplateFile.read(data, split: .development), path)
    }

    func testTheTemplatesGenerateWithoutErrorsUnderSeveralSeeds() throws {
        let (file, path) = try templateFile()
        XCTAssertEqual(file.errors, [], "\(path):\n" + file.errors.map(\.description).joined(separator: "\n"))
        guard file.errors.isEmpty else {
            return
        }
        for seed in Self.seeds {
            let result = CorpusGenerator.generate(file, split: .development, seed: seed, development: [],
                                                  fixture: .none)
            let errors = result.errors.map(\.description).joined(separator: "\n")
            XCTAssertEqual(result.errors, [], "seed \(seed):\n" + errors)
            if seed == Self.seeds[0] {
                print(Self.report(result, templates: file.templates))
            }
        }
    }

    func testEveryWrittenCategoryAndRowMeetsItsTarget() throws {
        let (file, _) = try templateFile()
        guard file.errors.isEmpty else {
            return
        }
        let report = CorpusGenerator.generate(file, split: .development, seed: Self.seeds[0], development: [],
                                              fixture: .none).report
        for target in report.targets where target.templates > 0 {
            let row = target.row.map { " (\($0.rawValue))" } ?? ""
            let counts = "\(target.templates) templates, \(target.spans) spans, \(target.items) items"
            XCTAssertTrue(target.meetsTarget, "\(target.category)\(row): \(counts)")
        }
        XCTAssertEqual(report.duplicateSkeletons, [], "templates whose skeletons are equal count once")
    }

    /// One line per written category and row, then every template with failed attempts.
    private static func report(_ result: CorpusResult, templates: [Template]) -> String {
        var lines = ["TEMPLATE-REPORT \(templates.count) templates, \(result.items.count) items"]
        for target in result.report.targets where target.templates > 0 {
            let row = target.row?.rawValue ?? "-"
            let mark = target.meetsTarget ? "meets" : "BELOW"
            let counts = "\(target.templates) templates \(target.spans) spans \(target.items) items"
            lines.append("TEMPLATE-REPORT target \(target.category) \(row) \(counts) \(mark)")
        }
        for entry in result.report.failedAttemptsByTemplate {
            let counts = ItemCheck.allCases.map { "\($0.rawValue):\(entry.count($0))" }.joined(separator: " ")
            lines.append("TEMPLATE-REPORT redraws \(entry.key) \(counts)")
        }
        for group in result.report.duplicateSkeletons {
            lines.append("TEMPLATE-REPORT duplicate skeletons " + group.joined(separator: ", "))
        }
        return lines.joined(separator: "\n")
    }
}
