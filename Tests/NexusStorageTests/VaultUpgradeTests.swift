// Copyright (c) 2026 Vineet Bhatt
import CryptoKit
import Foundation
import XCTest
@testable import NexusStorage

/// A key source that holds one fixed key and records any attempt to create another.
private final class FixtureKeys: VaultKeySource {
    let stored: SymmetricKey?
    private(set) var created = 0

    init(_ key: SymmetricKey?) {
        stored = key
    }

    func existingKey() throws -> SymmetricKey? {
        stored
    }

    func createKey() throws -> SymmetricKey {
        created += 1
        return SymmetricKey(size: .bits256)
    }

    func deleteKey() throws {
        XCTFail("An upgrade must not delete the vault key")
    }
}

/// Release criterion 14: a vault written by the code of the last development build prepared for
/// publishing (`v1.0.0-dev.1`, which was built but never published) opens at this commit with every
/// record unchanged. This is a fixture test, not an end-to-end upgrade: no app bundle is installed
/// over another.
///
/// The fixture is a real database written by `NexusStorage` at `46d2a97` (`v1.0.0-dev.1`); see
/// Fixtures/README.md for how it was made. The key comes from an in-memory source, not the Keychain, so
/// these tests cover the database and its records, not the Keychain item an upgraded app reads.
final class VaultUpgradeTests: XCTestCase {
    private static let fixture = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("Fixtures/vault-46d2a97.sqlite")
    private static let fixtureSHA256 = "3412546c6559de86a7861a910fd7a3402a8cd62f097a4eb999e24c7f09b78870"

    /// The fixture's test key: the SHA-256 of a public phrase. It protects nothing.
    private static let key: SymmetricKey = {
        let phrase = "NEXUS vault upgrade fixture key, " + "test only, 46d2a97"
        return SymmetricKey(data: SHA256.hash(data: Data(phrase.utf8)))
    }()

    private static func id(_ last: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", last))!
    }

    /// The answers the generator saved, oldest first. They must match Fixtures/README.md.
    private static let savedEntries = [
        SessionEntry(
            id: id(1),
            date: Date(timeIntervalSince1970: 1_764_547_200),
            mode: "Authorized live assistance",
            question: "What does the interviewer mean by an idempotent endpoint?",
            answer: "An endpoint is idempotent when repeating a request leaves the same state as sending it once.",
            model: "Local · qwen3-coder:30b",
            firstTokenMS: 640,
            elapsedMS: 2_210.5
        ),
        SessionEntry(
            id: id(2),
            date: Date(timeIntervalSince1970: 1_765_188_900.25),
            mode: "Algorithms",
            question: "Two sum: return the indices of two numbers that add up to target.",
            answer: """
            Use a dictionary from value to index.

            ```swift
            func twoSum(_ nums: [Int], _ target: Int) -> [Int] {
                var seen: [Int: Int] = [:]
                for (i, n) in nums.enumerated() {
                    if let j = seen[target - n] { return [j, i] }
                    seen[n] = i
                }
                return []
            }
            ```
            Time O(n), space O(n). Proposed test: [2, 7, 11, 15], 9 -> [0, 1].
            """,
            model: "Local · qwen3-coder:30b",
            firstTokenMS: 412.5,
            elapsedMS: 5_310.25
        ),
        SessionEntry(
            id: id(3),
            date: Date(timeIntervalSince1970: 1_765_275_300),
            mode: "Behavioral",
            question: "Tell me about a time you disagreed with a reviewer — naïvely or not.",
            answer: "Situation: a café-ordering app.\nTask: 日本語 support.\n\tAction: \"quoted\" \\ escaped.",
            model: "Cloud · example-model",
            firstTokenMS: nil,
            elapsedMS: 980
        ),
        SessionEntry(
            id: id(4),
            date: Date(timeIntervalSince1970: 1_765_361_700.5),
            mode: "Mock interview",
            question: "Design a URL shortener.",
            answer: "",
            model: "Local · qwen3-coder:30b",
            firstTokenMS: 0,
            elapsedMS: 0
        )
    ]

    private static let savedProfile = "Name: Test Candidate\nSkills: Swift, SQLite, CryptoKit\n"
        + "Note: résumé text — 履歴書.\n"

    private var directory: URL!

    /// A copy of the fixture, so that no test can change the file in the repository.
    private var store: URL {
        directory.appendingPathComponent("sessions.sqlite")
    }

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Self.fixture, to: store)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func assertSame(_ actual: [SessionEntry], _ expected: [SessionEntry],
                            file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(actual.map(\.id), expected.map(\.id), file: file, line: line)
        for (read, saved) in zip(actual, expected) {
            XCTAssertEqual(read.date, saved.date, "date of \(saved.id)", file: file, line: line)
            XCTAssertEqual(read.mode, saved.mode, "mode of \(saved.id)", file: file, line: line)
            XCTAssertEqual(read.question, saved.question, "question of \(saved.id)", file: file, line: line)
            XCTAssertEqual(read.answer, saved.answer, "answer of \(saved.id)", file: file, line: line)
            XCTAssertEqual(read.model, saved.model, "model of \(saved.id)", file: file, line: line)
            XCTAssertEqual(read.firstTokenMS, saved.firstTokenMS, "first token of \(saved.id)",
                           file: file, line: line)
            XCTAssertEqual(read.elapsedMS, saved.elapsedMS, "elapsed time of \(saved.id)", file: file, line: line)
        }
    }

    func testTheFixtureIsTheVaultWrittenByTheDevelopmentBuild() throws {
        let data = try Data(contentsOf: Self.fixture)
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        XCTAssertEqual(digest, Self.fixtureSHA256,
                       "The fixture changed. It must stay the file written by 46d2a97 (Fixtures/README.md).")
        // It is a real encrypted vault: none of the saved text is in its bytes.
        for entry in Self.savedEntries {
            XCTAssertNil(data.range(of: Data(entry.question.utf8)), "Plain question in the fixture")
            if !entry.answer.isEmpty {
                XCTAssertNil(data.range(of: Data(entry.answer.utf8)), "Plain answer in the fixture")
            }
        }
        XCTAssertNil(data.range(of: Data("Test Candidate".utf8)), "Plain profile in the fixture")
    }

    func testAVaultFromTheDevelopmentBuildOpensWithEveryRecordUnchanged() async throws {
        let keys = FixtureKeys(Self.key)
        let vault = try Vault.open(at: store, keys: keys)
        XCTAssertEqual(keys.created, 0, "Opening an existing vault must not create a key")

        let history = try await vault.sessions()
        XCTAssertEqual(history.unreadableCount, 0)
        // Newest first; the answer that was deleted before the upgrade stays deleted.
        assertSame(history.entries, Self.savedEntries.reversed())
        let profile = try await vault.profile()
        XCTAssertEqual(profile, Self.savedProfile)
    }

    func testAVaultFromTheDevelopmentBuildStaysUsableAfterTheUpgrade() async throws {
        let vault = try Vault.open(at: store, keys: FixtureKeys(Self.key))
        let added = SessionEntry(id: Self.id(6), date: Date(timeIntervalSince1970: 1_767_000_000),
                                 mode: "Algorithms", question: "Saved after the upgrade", answer: "new answer",
                                 model: "Local · unit", firstTokenMS: 3, elapsedMS: 4)
        try await vault.save(added)
        // Retention reads the `day` column the old build wrote: only the oldest answer is older than this.
        try await vault.expire(before: Date(timeIntervalSince1970: 1_765_000_000))

        let reopened = try Vault.open(at: store, keys: FixtureKeys(Self.key))
        let history = try await reopened.sessions()
        XCTAssertEqual(history.unreadableCount, 0)
        assertSame(history.entries, [added] + Self.savedEntries.dropFirst().reversed())
        let profile = try await reopened.profile()
        XCTAssertEqual(profile, Self.savedProfile, "Retention must keep the profile")
    }

    func testAVaultFromTheDevelopmentBuildIsNotReplacedWhenItsKeyIsMissing() async throws {
        let lost = FixtureKeys(nil)
        XCTAssertThrowsError(try Vault.open(at: store, keys: lost)) { error in
            guard case StorageError.vaultKeyMissing(let records) = error else {
                return XCTFail("Unexpected error: \(error)")
            }
            XCTAssertEqual(records, 5, "Four answers and the profile")
        }
        XCTAssertEqual(lost.created, 0, "A new key must not be created for the old records")

        // The right key still reads everything afterwards.
        let vault = try Vault.open(at: store, keys: FixtureKeys(Self.key))
        let history = try await vault.sessions()
        XCTAssertEqual(history.entries.count, 4)
    }
}
