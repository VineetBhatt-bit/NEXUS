// Copyright (c) 2026 Vineet Bhatt
// The default-run corpus-hash test (PROTOCOL.md, "The corpus": "A default-run test asserts that the development
// corpus hash equals the hash recorded for the current corpus version"). It generates the development split from
// benchmarks/redaction/dev-templates.jsonl and benchmarks/redaction/source-fixture.txt with the development seed,
// in memory, and compares the hash with a copy of the one recorded for the current corpus version. It also checks
// that benchmarks/redaction/CORPUS_VERSIONS.md records that hash in the version's row and, for corpus version 1,
// that PROTOCOL.md does too. No generated value is written anywhere.
//
// A change to the templates, the fixture or the generator that alters any item changes the hash. That is a new
// corpus version, with a new recorded hash and a new gate baseline; this test is not to be updated on its own.

import CryptoKit
import Foundation
import XCTest

final class CorpusVersionTests: XCTestCase {
    private typealias T = TemplateTestSupport

    /// Corpus version 1 (PROTOCOL.md, "Corpus version 1, 2026-12-16").
    private static let versionOneHash = "4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb"

    func testTheDevelopmentSeedFollowsItsRule() {
        let digest = Array(SHA256.hash(data: Data("nexus-redaction-development-seed-v1".utf8)))
        let seed = digest.prefix(8).reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        XCTAssertEqual(seed, CorpusGenerator.developmentSeed)
    }

    func testTheDevelopmentCorpusHashIsTheRecordedOne() throws {
        let templatesPath = T.repositoryRoot.appendingPathComponent("benchmarks/redaction/dev-templates.jsonl")
        let fixturePath = T.repositoryRoot.appendingPathComponent(Fixture.relativePath)
        let file = TemplateFile.read(try Data(contentsOf: templatesPath), split: .development)
        let fixture = Fixture.read(try Data(contentsOf: fixturePath))
        let result = CorpusGenerator.generate(file, split: .development, seed: CorpusGenerator.developmentSeed,
                                              development: [], fixture: fixture)
        XCTAssertEqual(result.errors, [], result.errors.map(\.description).joined(separator: "\n"))
        let hash = try XCTUnwrap(result.hash)
        print("CORPUS-HASH development \(hash) items \(result.items.count) fixture \(fixture.lines.count)")
        XCTAssertEqual(hash, Self.versionOneHash)
        let protocolText = try T.text("benchmarks/redaction/PROTOCOL.md")
        XCTAssertTrue(protocolText.contains("hash of corpus version 1 is `\(Self.versionOneHash)`"))
        let log = try T.text("benchmarks/redaction/CORPUS_VERSIONS.md")
        let row = log.split(separator: "\n").first { $0.hasPrefix("| 1 | 2026-12-16 |") }
        XCTAssertTrue(row?.contains("`\(Self.versionOneHash)`") == true, "the log's version-1 row records the hash")
    }
}
