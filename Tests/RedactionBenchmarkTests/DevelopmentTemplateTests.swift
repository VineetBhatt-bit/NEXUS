// Copyright (c) 2026 Vineet Bhatt
// Reads and generates the development templates, benchmarks/redaction/dev-templates.jsonl (TEMPLATE_FORMAT.md,
// "Files"). Every template must read cleanly, every item must pass its checks under several seeds, and every
// category and row that has templates must meet Appendix A's target and the upper-case email share. Each written
// ordinary category must have an indented item, and once every ordinary category is written there must be at least
// 1,000 ordinary items. The report is printed for review.
//
// NEXUS_TEMPLATE_FILE names another file to check the same way, such as a writer's draft.

import Foundation
import XCTest

final class DevelopmentTemplateTests: XCTestCase {
    private typealias T = TemplateTestSupport

    /// Trial seeds. The development seed itself is CorpusGenerator.developmentSeed, and CorpusVersionTests pins the
    /// corpus it makes; as a guard, the templates must also generate under these, so that none passes by the luck
    /// of one stream.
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

    /// The committed project-source fixture (TEMPLATE_FORMAT.md, "The project-source fixture") must read cleanly
    /// and generate with the development templates, so that the first corpus hash can include it.
    func testTheProjectSourceFixtureReadsAndGeneratesCleanly() throws {
        let path = T.repositoryRoot.appendingPathComponent(Fixture.relativePath).path
        guard FileManager.default.fileExists(atPath: path) else {
            throw XCTSkip("No project-source fixture at \(path) yet.")
        }
        let fixture = Fixture.read(try Data(contentsOf: URL(fileURLWithPath: path)))
        XCTAssertEqual(fixture.errors, [], fixture.errors.map(\.description).joined(separator: "\n"))
        XCTAssertFalse(fixture.lines.isEmpty)
        print("TEMPLATE-REPORT fixture \(fixture.lines.count) lines")
        let (file, _) = try templateFile()
        guard file.errors.isEmpty, fixture.errors.isEmpty else {
            return
        }
        let result = CorpusGenerator.generate(file, split: .development, seed: Self.seeds[0], development: [],
                                              fixture: fixture)
        XCTAssertEqual(result.errors, [], result.errors.map(\.description).joined(separator: "\n"))
        XCTAssertNotNil(result.hash)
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
        // Appendix A, "Ordinary": each ordinary category includes at least one indented item.
        let writtenOrdinary = Set(report.targets.filter { target in
            target.templates > 0 && Categories.kind(of: target.category) == .ordinary
        }.map(\.category))
        for category in report.unindentedOrdinaryCategories where writtenOrdinary.contains(category) {
            XCTFail("\(category) has no item that starts with a space or tab")
        }
        // PROTOCOL.md, "Size": at least 1,000 ordinary items in the development split, once every ordinary
        // category is written.
        if writtenOrdinary.count == Categories.ordinary.count {
            XCTAssertGreaterThanOrEqual(report.ordinaryItems, 1_000, "ordinary items in all")
        }
        XCTAssertEqual(report.duplicateSkeletons, [], "templates whose skeletons are equal count once")
        // TEMPLATE_FORMAT.md, "EMAIL": at least one template in five writes its ending in upper case.
        for share in report.emailShares {
            XCTAssertTrue(share.meetsShare, "\(share.category): \(share.upperCase) of \(share.templates) upper case")
        }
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
        let writtenOrdinary = Set(templates.map(\.category).filter { Categories.kind(of: $0) == .ordinary })
        if !writtenOrdinary.isEmpty {
            let mark = result.report.ordinaryItems >= 1_000 ? "meets" : "BELOW"
            lines.append("TEMPLATE-REPORT ordinary items \(result.report.ordinaryItems) of 1000 \(mark)")
        }
        for category in result.report.unindentedOrdinaryCategories where writtenOrdinary.contains(category) {
            lines.append("TEMPLATE-REPORT unindented \(category)")
        }
        for entry in result.report.failedAttemptsByTemplate {
            let counts = ItemCheck.allCases.map { "\($0.rawValue):\(entry.count($0))" }.joined(separator: " ")
            lines.append("TEMPLATE-REPORT redraws \(entry.key) \(counts)")
        }
        for share in result.report.emailShares {
            let mark = share.meetsShare ? "meets" : "BELOW"
            lines.append("TEMPLATE-REPORT email \(share.category) \(share.upperCase) of \(share.templates) upper case \(mark)")
        }
        for group in result.report.duplicateSkeletons {
            lines.append("TEMPLATE-REPORT duplicate skeletons " + group.joined(separator: ", "))
        }
        return lines.joined(separator: "\n")
    }
}
