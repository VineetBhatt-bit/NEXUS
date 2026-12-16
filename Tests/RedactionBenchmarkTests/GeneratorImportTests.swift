// Copyright (c) 2026 Vineet Bhatt
// A source check of the generator's independence from the redaction code (harness step 5). No file under
// Tests/RedactionBenchmarkTests/Generator/ may import NexusCapture or NexusIntelligence, and in the whole target only
// Harness/RealPaths.swift, BenchmarkRunTests.swift and Harness/OCRReading.swift (harness step 6) may.
//
// What it cannot prove: in Swift 5 language mode, a module imported by any one file of a target makes that module's
// extensions visible in every file of the target, so a generator file could still call a redaction module's extension
// method without importing the module. It also reads source text, not what the compiler links. Its import reader does
// not handle block comments or `#if canImport` blocks: an import inside either still counts, a false positive that
// fails safe, and one written after a block comment on the same line is missed. The real guard of the generator's
// independence is the corpus hash (CorpusVersionTests): the corpus was hashed before the target linked any redaction
// module, so any change to what the generator makes, from whatever cause, changes the hash and fails that test.

import Foundation
import XCTest

final class GeneratorImportTests: XCTestCase {
    private typealias T = TemplateTestSupport

    private static let redactionModules = ["NexusCapture", "NexusIntelligence"]

    /// The files of the target that may import a redaction module, relative to the target's folder.
    private static let allowedImporters = [
        "Harness/RealPaths.swift", "BenchmarkRunTests.swift", "Harness/OCRReading.swift"
    ]

    private var targetFolder: URL {
        T.repositoryRoot.appendingPathComponent("Tests/RedactionBenchmarkTests")
    }

    /// The modules a source text imports, attributes and import kinds removed and the module's first path
    /// component kept: `@testable import NexusIntelligence`, `import struct NexusCapture.ScreenPrivacy` and
    /// `import Foundation; import NexusCapture` all count. Comment lines are skipped.
    static func importedModules(_ source: String) -> [String] {
        let kinds: Set<String> = ["struct", "class", "enum", "protocol", "typealias", "func", "let", "var", "actor"]
        var modules: [String] = []
        for line in source.components(separatedBy: "\n") {
            for statement in line.components(separatedBy: ";") {
                var words = statement.split { $0 == " " || $0 == "\t" }.map(String.init)
                guard let first = words.first, !first.hasPrefix("//") else {
                    continue
                }
                while let word = words.first, word.hasPrefix("@") {
                    words.removeFirst()
                }
                guard words.first == "import", words.count >= 2 else {
                    continue
                }
                var name = words[1]
                if kinds.contains(name), words.count >= 3 {
                    name = words[2]
                }
                modules.append(String(name.prefix { $0 != "." }))
            }
        }
        return modules
    }

    /// Every Swift file under `folder`, as its path relative to the target's folder.
    private func swiftFiles(under folder: URL) throws -> [String] {
        let base = targetFolder.standardizedFileURL.path + "/"
        let enumerator = try XCTUnwrap(FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil))
        var paths: [String] = []
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            let path = url.standardizedFileURL.path
            XCTAssertTrue(path.hasPrefix(base), "a file outside the target's folder")
            paths.append(String(path.dropFirst(base.count)))
        }
        return paths.sorted()
    }

    private func modules(of relativePath: String) throws -> [String] {
        let url = targetFolder.appendingPathComponent(relativePath)
        return Self.importedModules(try String(contentsOf: url, encoding: .utf8))
    }

    func testTheImportReaderFindsEveryFormOfImport() {
        // The keyword is joined in at run time, so this file's own text holds no import of the modules.
        let keyword = "import"
        let source = [
            "\(keyword) Foundation",
            "@testable \(keyword) NexusIntelligence",
            "@_implementationOnly \(keyword) NexusCapture",
            "\(keyword) struct NexusCapture.ScreenPrivacy",
            "\(keyword) XCTest; \(keyword) NexusIntelligence",
            "  \(keyword) CryptoKit",
            "// \(keyword) NexusCapture",
            "let imported = \"\(keyword) NexusCapture\""
        ].joined(separator: "\n")
        XCTAssertEqual(
            Self.importedModules(source),
            ["Foundation", "NexusIntelligence", "NexusCapture", "NexusCapture", "XCTest", "NexusIntelligence",
             "CryptoKit"]
        )
    }

    func testNoGeneratorFileImportsARedactionModule() throws {
        let files = try swiftFiles(under: targetFolder.appendingPathComponent("Generator"))
        // Control: the check reads the generator's files, and finds the imports they do have.
        XCTAssertGreaterThanOrEqual(files.count, 18)
        XCTAssertTrue(files.contains("Generator/CorpusGenerator.swift"))
        XCTAssertEqual(try modules(of: "Generator/CorpusGenerator.swift"), ["CryptoKit", "Foundation"])
        for file in files {
            for module in try modules(of: file) where Self.redactionModules.contains(module) {
                XCTFail("\(file) imports \(module)")
            }
        }
    }

    func testOnlyTheRealPathsAndTheRunTestImportARedactionModule() throws {
        let files = try swiftFiles(under: targetFolder)
        var importers: [String] = []
        for file in files {
            let imported = try modules(of: file)
            if imported.contains(where: Self.redactionModules.contains) {
                importers.append(file)
            }
        }
        XCTAssertTrue(importers.contains("Harness/RealPaths.swift"), "control: the real paths import the modules")
        for file in importers where !Self.allowedImporters.contains(file) {
            XCTFail("\(file) imports a redaction module")
        }
    }
}
