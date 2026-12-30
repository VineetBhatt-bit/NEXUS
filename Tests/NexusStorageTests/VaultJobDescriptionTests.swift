// Copyright (c) 2026 Vineet Bhatt
//
// The saved job description (job-description context) in the encrypted vault. Real SQLite and AES-GCM
// in a temporary folder; the key is held in memory, so the Keychain is never touched.
import CryptoKit
import Foundation
import XCTest
@testable import NexusStorage

/// An in-memory key source.
private final class MemoryKeys: VaultKeySource {
    var stored: SymmetricKey?

    func existingKey() throws -> SymmetricKey? {
        stored
    }

    func createKey() throws -> SymmetricKey {
        let key = SymmetricKey(size: .bits256)
        stored = key
        return key
    }

    func deleteKey() throws {
        stored = nil
    }
}

final class VaultJobDescriptionTests: XCTestCase {
    private var directory: URL!
    private let posting = "JOB-FIXTURE: Senior data engineer, Spark and Airflow."

    private var store: URL {
        directory.appendingPathComponent("sessions.sqlite")
    }

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func entry() -> SessionEntry {
        SessionEntry(mode: "Mock", question: "fixture question", answer: "fixture answer", model: "unit",
                     firstTokenMS: 1, elapsedMS: 2)
    }

    /// The thrown error, or nil when `body` returns.
    private func failure(_ body: () async throws -> Void) async -> Error? {
        do {
            try await body()
            return nil
        } catch {
            return error
        }
    }

    func testItIsSavedEncryptedAndKeptApartFromAnswersAndTheProfile() async throws {
        let key = SymmetricKey(size: .bits256)
        let vault = try Vault(url: store, key: key)
        let none = try await vault.jobDescription()
        XCTAssertEqual(none, "", "A new vault holds no job description")
        try await vault.save(entry())
        try await vault.saveProfile("profile fixture")
        try await vault.saveJobDescription(posting)
        XCTAssertNil(try Data(contentsOf: store).range(of: Data("JOB-FIXTURE".utf8)), "It was stored in clear")

        let reopened = try Vault(url: store, key: key)
        let loaded = try await reopened.jobDescription()
        let profile = try await reopened.profile()
        XCTAssertEqual(loaded, posting)
        XCTAssertEqual(profile, "profile fixture")
        // It is neither a saved answer nor an unreadable one.
        let history = try await reopened.sessions()
        XCTAssertEqual(history.entries.count, 1)
        XCTAssertEqual(history.unreadableCount, 0)
        // Retention expires answers, not the job description.
        try await reopened.expire(before: .distantFuture)
        let expired = try await reopened.sessions()
        let kept = try await reopened.jobDescription()
        let keptProfile = try await reopened.profile()
        XCTAssertTrue(expired.entries.isEmpty)
        XCTAssertEqual(kept, posting)
        XCTAssertEqual(keptProfile, "profile fixture")
    }

    func testSavingEmptyTextDeletesTheSavedOneAndSavingAgainReplacesIt() async throws {
        let vault = try Vault(url: store, key: SymmetricKey(size: .bits256))
        try await vault.saveJobDescription(posting)
        try await vault.saveJobDescription("A newer posting.")
        let replaced = try await vault.jobDescription()
        XCTAssertEqual(replaced, "A newer posting.")
        try await vault.saveJobDescription("")
        let deleted = try await vault.jobDescription()
        XCTAssertEqual(deleted, "")
        XCTAssertEqual(try Vault.recordCount(at: store), 0, "Saving empty text left a record")
        // Deleting when none is saved is not an error.
        let again = await failure { try await vault.saveJobDescription("") }
        XCTAssertNil(again)
    }

    func testAnOversizedOneIsRefused() async throws {
        let vault = try Vault(url: store, key: SymmetricKey(size: .bits256))
        let over = await failure { try await vault.saveJobDescription(String(repeating: "x", count: 64_001)) }
        XCTAssertNotNil(over)
        let atLimit = await failure { try await vault.saveJobDescription(String(repeating: "x", count: 64_000)) }
        XCTAssertNil(atLimit)
    }

    func testAnUnreadableOneIsReportedWithoutHidingTheRest() async throws {
        let key = SymmetricKey(size: .bits256)
        let vault = try Vault(url: store, key: key)
        try await vault.save(entry())
        try await vault.saveProfile("profile fixture")
        try await Vault(url: store, key: SymmetricKey(size: .bits256)).saveJobDescription(posting)
        let error = await failure { _ = try await vault.jobDescription() }
        guard case StorageError.invalidRecord = try XCTUnwrap(error) else {
            return XCTFail("Expected an unreadable record, got \(String(describing: error))")
        }
        let history = try await vault.sessions()
        let profile = try await vault.profile()
        XCTAssertEqual(history.entries.count, 1)
        XCTAssertEqual(history.unreadableCount, 0)
        XCTAssertEqual(profile, "profile fixture")
    }

    func testEraseDeletesItWithTheKey() async throws {
        let keys = MemoryKeys()
        let vault = try Vault.open(at: store, keys: keys)
        try await vault.saveJobDescription(posting)
        let backup = directory.appendingPathComponent("backup.sqlite")
        try FileManager.default.copyItem(at: store, to: backup)

        try Vault.erase(at: store, keys: keys)
        XCTAssertNil(keys.stored)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.path))
        let fresh = try Vault.open(at: store, keys: keys)
        let afterErase = try await fresh.jobDescription()
        XCTAssertEqual(afterErase, "")
        // A copy made before the erase cannot be read with the key the app now holds.
        let restored = try Vault(url: backup, key: try XCTUnwrap(keys.stored))
        let unreadable = await failure { _ = try await restored.jobDescription() }
        XCTAssertNotNil(unreadable)
    }

    func testASavedOneCountsAsSavedDataWhenTheKeyIsMissing() async throws {
        let original = MemoryKeys()
        let vault = try Vault.open(at: store, keys: original)
        try await vault.saveJobDescription(posting)
        XCTAssertThrowsError(try Vault.open(at: store, keys: MemoryKeys())) { error in
            guard case StorageError.vaultKeyMissing(let records) = error else {
                return XCTFail("A lost key was replaced although a job description was saved: \(error)")
            }
            XCTAssertEqual(records, 1)
        }
    }
}
