// Copyright (c) 2026 Vineet Bhatt
//
// The rubric as data (M5), and its parity with docs/RUBRIC.md. Pure unit tests: no model, network
// or mocks. They read docs/RUBRIC.md from the repository.
import Foundation
import XCTest
@testable import NexusIntelligence

final class RubricTests: XCTestCase {
    static let beginMarker = "<!-- rubric-data:begin -->"
    static let endMarker = "<!-- rubric-data:end -->"

    private static var repositoryRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    /// The lines between the markers of docs/RUBRIC.md, without trailing spaces or outer blank lines.
    static func documentedBlock() throws -> [String] {
        let url = repositoryRoot.appendingPathComponent("docs/RUBRIC.md")
        let text = try String(contentsOf: url, encoding: .utf8)
        let lines = text.components(separatedBy: "\n")
        guard let begin = lines.firstIndex(of: beginMarker), let end = lines.firstIndex(of: endMarker),
              begin < end else {
            XCTFail("docs/RUBRIC.md lacks its rubric markers")
            return []
        }
        XCTAssertEqual(lines.filter { $0 == beginMarker }.count, 1, "The begin marker appears more than once")
        XCTAssertEqual(lines.filter { $0 == endMarker }.count, 1, "The end marker appears more than once")
        return trimmed(Array(lines[(begin + 1)..<end]))
    }

    /// The block docs/RUBRIC.md must hold, rendered from the code's rubric.
    static func renderedBlock() -> [String] {
        var lines: [String] = []
        for family in RubricFamily.allCases {
            let tracks = family.tracks.map(\.rawValue).joined(separator: ", ")
            lines += ["### " + family.name, "", "Family id: `\(family.rawValue)`. Tracks: \(tracks).", ""]
            for criterion in Rubric.criteria(for: family) {
                lines += ["#### `\(criterion.id)`: \(criterion.name)", "", "Judges: " + criterion.judges, "",
                          "| Level id | Shown as | What it means |", "|---|---|---|"]
                for level in criterion.levels {
                    lines.append("| `\(level.id)` | \(level.name) | \(level.description) |")
                }
                lines.append("")
            }
        }
        return trimmed(lines)
    }

    private static func trimmed(_ lines: [String]) -> [String] {
        var result = lines.map { line in
            String(line.reversed().drop(while: { $0 == " " || $0 == "\r" || $0 == "\t" }).reversed())
        }
        while result.first == "" {
            result.removeFirst()
        }
        while result.last == "" {
            result.removeLast()
        }
        return result
    }

    /// The first difference between the documented and the rendered block, as a message, or nil when
    /// they are the same line for line.
    static func firstDifference(_ documented: [String], _ rendered: [String]) -> String? {
        for (index, pair) in zip(documented, rendered).enumerated() where pair.0 != pair.1 {
            return "docs/RUBRIC.md and Rubric.swift disagree at line \(index + 1) of the block:\n"
                + "document: \(pair.0)\ncode:     \(pair.1)"
        }
        guard documented.count == rendered.count else {
            return "docs/RUBRIC.md's block has \(documented.count) lines; the code renders \(rendered.count)"
        }
        return nil
    }

    func testTheDocumentAndTheCodeHoldTheSameRubric() throws {
        let documented = try Self.documentedBlock()
        XCTAssertFalse(documented.isEmpty)
        if let difference = Self.firstDifference(documented, Self.renderedBlock()) {
            XCTFail(difference)
        }
    }

    func testTheParityCheckNoticesAChangedLevelWord() throws {
        // The comparison the test above uses is checked itself: one changed word anywhere must show,
        // and so must a line added or dropped at the end.
        let rendered = Self.renderedBlock()
        XCTAssertNil(Self.firstDifference(rendered, rendered))
        var documented = try Self.documentedBlock()
        let index = try XCTUnwrap(documented.firstIndex { $0.hasPrefix("| `partly` |") })
        documented[index] = documented[index].replacingOccurrences(of: "Partly on the question", with: "Partly")
        let difference = try XCTUnwrap(Self.firstDifference(documented, rendered), "A changed level word passed")
        XCTAssertTrue(difference.contains("at line \(index + 1) of the block"), difference)
        XCTAssertNotNil(Self.firstDifference(rendered + ["| `extra` | Extra | An added level. |"], rendered))
        XCTAssertNotNil(Self.firstDifference(Array(rendered.dropLast()), rendered))
    }

    func testTheDocumentsProseStatesTheCodesLimitsAndVersion() throws {
        // The parity check covers only the block between the markers; these numbers are in the prose.
        let url = Self.repositoryRoot.appendingPathComponent("docs/RUBRIC.md")
        let text = try String(contentsOf: url, encoding: .utf8)
        let phrases = [
            "**Draft, version \(Rubric.version),",
            "read only up to \(Self.grouped(RubricDecoder.maximumOutputBytes)) bytes",
            "longer than \(RubricDecoder.maximumImprovementCharacters) characters,",
            "at least \(EvidenceGrounding.minimumCharacters) and at most \(EvidenceGrounding.maximumCharacters) "
                + "characters long",
            "at least \(EvidenceGrounding.minimumLettersOrDigits) letters or digits",
        ]
        for phrase in phrases {
            XCTAssertTrue(text.contains(phrase), "docs/RUBRIC.md does not say \u{201C}\(phrase)\u{201D}")
        }
        XCTAssertEqual(Self.grouped(16_384), "16,384")
        XCTAssertEqual(Self.grouped(300), "300")
    }

    /// A whole number with commas between groups of three digits, as docs/RUBRIC.md writes it.
    private static func grouped(_ number: Int) -> String {
        var digits = String(number)
        var groups: [String] = []
        while digits.count > 3 {
            groups.insert(String(digits.suffix(3)), at: 0)
            digits.removeLast(3)
        }
        groups.insert(digits, at: 0)
        return groups.joined(separator: ",")
    }

    func testEveryFamilyHasThreeToFiveCriteriaOfThreeOrFourLevels() {
        let identifier = #/[a-z]+(-[a-z]+)*/#
        for family in RubricFamily.allCases {
            let criteria = Rubric.criteria(for: family)
            XCTAssertTrue((3...5).contains(criteria.count), "\(family) has \(criteria.count) criteria")
            XCTAssertEqual(Set(criteria.map(\.id)).count, criteria.count, "\(family) repeats a criterion id")
            XCTAssertEqual(family.criteria, criteria)
            for criterion in criteria {
                XCTAssertNotNil(try? identifier.wholeMatch(in: criterion.id), "Criterion id \(criterion.id)")
                XCTAssertTrue(criterion.judges.hasPrefix("Whether "), "\(criterion.id) judges \(criterion.judges)")
                XCTAssertTrue((3...4).contains(criterion.levels.count), "\(criterion.id) levels")
                XCTAssertEqual(Set(criterion.levels.map(\.id)).count, criterion.levels.count,
                               "\(criterion.id) repeats a level id")
                XCTAssertEqual(Set(criterion.levels.map(\.name)).count, criterion.levels.count,
                               "\(criterion.id) repeats a level's words")
                for level in criterion.levels {
                    XCTAssertNotNil(try? identifier.wholeMatch(in: level.id), "Level id \(level.id)")
                    // Words only: no level is shown as a number (provisional, the owner's decision).
                    XCTAssertFalse(level.name.contains(where: \.isNumber), "\(level.id) is shown with a number")
                    XCTAssertFalse(level.name.isEmpty || level.description.isEmpty)
                    // A pipe would break the document's table.
                    XCTAssertFalse((level.name + level.description).contains("|"))
                }
            }
        }
    }

    func testEveryTrackHasAFamilyAsTheMockStudioGroupsThem() {
        let expected: [InterviewMode: RubricFamily] = [
            .hr: .behavioral, .behavioral: .behavioral,
            .systemDesign: .systemDesign, .cloudComputing: .systemDesign,
            .machineLearning: .machineLearning, .mlops: .machineLearning, .research: .machineLearning,
            .cybersecurity: .security,
            .algorithms: .algorithms,
            .technical: .technical, .mock: .technical, .live: .technical,
        ]
        XCTAssertEqual(Set(expected.keys), Set(InterviewMode.allCases))
        for (track, family) in expected {
            XCTAssertEqual(RubricFamily(track: track), family, "\(track)")
            XCTAssertEqual(Rubric.criteria(for: track), Rubric.criteria(for: family))
        }
        // Each track the studio offers belongs to exactly one family.
        let offered = InterviewMode.allCases.filter { $0 != .mock && $0 != .live }
        XCTAssertEqual(RubricFamily.allCases.flatMap(\.tracks).sorted { $0.rawValue < $1.rawValue },
                       offered.sorted { $0.rawValue < $1.rawValue })
        XCTAssertEqual(Rubric.version, "0", "Version 0 is the draft; the owner's approval makes it 1")
    }
}
