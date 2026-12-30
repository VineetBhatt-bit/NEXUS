// Copyright (c) 2026 Vineet Bhatt
import CryptoKit
import Foundation
import SQLite3
import XCTest
@testable import NexusStorage

/// A key source that holds one key in memory and counts any attempt to create another, so these
/// tests never touch the user's Keychain.
private final class HeldKeys: VaultKeySource {
    private(set) var stored: SymmetricKey?
    private(set) var created = 0

    init(_ key: SymmetricKey?) {
        stored = key
    }

    func existingKey() throws -> SymmetricKey? {
        stored
    }

    func createKey() throws -> SymmetricKey {
        created += 1
        let key = SymmetricKey(size: .bits256)
        stored = key
        return key
    }

    func deleteKey() throws {
        XCTFail("Opening a vault must not delete its key")
    }
}

private struct SQLiteFailure: Error, CustomStringConvertible {
    let description: String
}

/// STO-5: the vault's format version, kept in SQLite's `user_version`.
///
/// These are real tests, with no test double of the code under test: they use temporary files, the
/// system SQLite, and a key held in memory instead of the Keychain. The fixture is the vault written by
/// the vault code of `46d2a97` (see VaultUpgradeTests); it is copied before it is opened, so the file in
/// the repository is never changed. Files are checked through read-only connections; a test writes to one
/// directly only to set up a case (a format version, or another connection's write lock).
final class VaultFormatTests: XCTestCase {
    private static let recordsSQL = "SELECT id, day, body FROM records ORDER BY id"
    private static let schemaSQL = "SELECT type, name, tbl_name, sql FROM sqlite_master ORDER BY name"

    private var directory: URL!

    private var store: URL {
        directory.appendingPathComponent("sessions.sqlite")
    }

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - Helpers

    private func copyFixture() throws {
        try FileManager.default.copyItem(at: VaultUpgradeTests.fixture, to: store)
    }

    /// Every row of `sql`, each value written out exactly (a real as its bit pattern).
    private func rows(_ sql: String, at url: URL) throws -> [[String]] {
        var handle: OpaquePointer?
        defer { sqlite3_close(handle) }
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let handle else {
            throw SQLiteFailure(description: "Could not open \(url.path) to read it")
        }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else {
            throw SQLiteFailure(description: String(cString: sqlite3_errmsg(handle)))
        }
        var result: [[String]] = []
        while true {
            let code = sqlite3_step(statement)
            if code == SQLITE_DONE {
                return result
            }
            guard code == SQLITE_ROW else {
                throw SQLiteFailure(description: String(cString: sqlite3_errmsg(handle)))
            }
            var row: [String] = []
            for column in 0..<sqlite3_column_count(statement) {
                row.append(value(statement, column))
            }
            result.append(row)
        }
    }

    private func value(_ statement: OpaquePointer?, _ column: Int32) -> String {
        switch sqlite3_column_type(statement, column) {
        case SQLITE_INTEGER:
            return "integer \(sqlite3_column_int64(statement, column))"
        case SQLITE_FLOAT:
            return "real \(sqlite3_column_double(statement, column).bitPattern)"
        case SQLITE_TEXT:
            return "text " + String(cString: sqlite3_column_text(statement, column))
        case SQLITE_BLOB:
            let count = Int(sqlite3_column_bytes(statement, column))
            let bytes = sqlite3_column_blob(statement, column).map { Data(bytes: $0, count: count) } ?? Data()
            return "blob " + bytes.base64EncodedString()
        default:
            return "null"
        }
    }

    private func formatVersion(at url: URL) throws -> String {
        try rows("PRAGMA user_version", at: url).first?.first ?? "none"
    }

    private func tableNames(at url: URL) throws -> [String] {
        let names = try rows("SELECT name FROM sqlite_master WHERE type='table' ORDER BY name", at: url)
        return names.map { $0[0].replacingOccurrences(of: "text ", with: "") }
    }

    /// Write `version` into the header of the database at `url`, creating an empty one if needed.
    private func writeFormatVersion(_ version: Int, at url: URL) throws {
        var handle: OpaquePointer?
        defer { sqlite3_close(handle) }
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE
        guard sqlite3_open_v2(url.path, &handle, flags, nil) == SQLITE_OK,
              sqlite3_exec(handle, "PRAGMA user_version = \(version)", nil, nil, nil) == SQLITE_OK else {
            throw SQLiteFailure(description: String(cString: sqlite3_errmsg(handle)))
        }
    }

    /// The files in the test folder: a journal left behind would show here.
    private func files() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
    }

    /// Each entry with every field, so that two lists compare field by field.
    private func encoded(_ entries: [SessionEntry]) throws -> [Data] {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try entries.map { try encoder.encode($0) }
    }

    private func assertUnsupported(_ error: Error, found: Int, supported: Int = 1,
                                   file: StaticString = #filePath, line: UInt = #line) {
        guard case StorageError.unsupportedVaultFormat(let actualFound, let actualSupported) = error else {
            return XCTFail("Unexpected error: \(error)", file: file, line: line)
        }
        XCTAssertEqual(actualFound, found, file: file, line: line)
        XCTAssertEqual(actualSupported, supported, file: file, line: line)
        let message = error.localizedDescription
        XCTAssertTrue(message.contains("vault format \(found)"), message, file: file, line: line)
        XCTAssertTrue(message.contains("Nothing was changed"), message, file: file, line: line)
    }

    // MARK: - Tests

    func testANewVaultIsCreatedAtFormat1WithTheSchemaOfEarlierVaults() async throws {
        XCTAssertEqual(Vault.formatVersion, 1)
        let keys = HeldKeys(nil)
        let vault = try Vault.open(at: store, keys: keys)
        XCTAssertEqual(keys.created, 1)
        XCTAssertEqual(try formatVersion(at: store), "integer 1")
        // The same tables and index, created by the same SQL, as the vault of the development build.
        let reference = directory.appendingPathComponent("reference.sqlite")
        try FileManager.default.copyItem(at: VaultUpgradeTests.fixture, to: reference)
        let fixtureSchema = try rows(Self.schemaSQL, at: reference)
        try FileManager.default.removeItem(at: reference)
        XCTAssertEqual(try rows(Self.schemaSQL, at: store), fixtureSchema)
        XCTAssertEqual(fixtureSchema.count, 3, "records, its primary key index and records_day")

        let saved = SessionEntry(mode: "Mock", question: "format 1", answer: "reply", model: "unit",
                                 firstTokenMS: 1, elapsedMS: 2)
        try await vault.save(saved)
        let reopened = try Vault.open(at: store, keys: keys)
        XCTAssertEqual(keys.created, 1, "The key of a vault at format 1 was replaced")
        let history = try await reopened.sessions()
        XCTAssertEqual(history.entries.map(\.id), [saved.id])
        XCTAssertEqual(try formatVersion(at: store), "integer 1")
        XCTAssertEqual(try files(), ["sessions.sqlite"])
    }

    func testAVaultFromTheDevelopmentBuildIsUpgradedInPlaceWithEveryRecordUnchanged() async throws {
        try copyFixture()
        XCTAssertEqual(try formatVersion(at: store), "integer 0", "The fixture predates format versions")
        let recordsBefore = try rows(Self.recordsSQL, at: store)
        let schemaBefore = try rows(Self.schemaSQL, at: store)
        XCTAssertEqual(recordsBefore.count, 5, "Four answers and the profile")

        let keys = HeldKeys(VaultUpgradeTests.key)
        let vault = try Vault.open(at: store, keys: keys)
        XCTAssertEqual(keys.created, 0)
        XCTAssertEqual(try formatVersion(at: store), "integer 1")
        // Byte for byte: every ID, day and sealed body, and the schema.
        XCTAssertEqual(try rows(Self.recordsSQL, at: store), recordsBefore, "The upgrade changed a record")
        XCTAssertEqual(try rows(Self.schemaSQL, at: store), schemaBefore, "The upgrade changed the schema")
        XCTAssertEqual(try files(), ["sessions.sqlite"], "The upgrade left a journal behind")

        let history = try await vault.sessions()
        XCTAssertEqual(history.unreadableCount, 0)
        XCTAssertEqual(try encoded(history.entries), try encoded(VaultUpgradeTests.savedEntries.reversed()))
        let profile = try await vault.profile()
        XCTAssertEqual(profile, VaultUpgradeTests.savedProfile)
    }

    func testTheUpgradeIsIdempotent() async throws {
        try copyFixture()
        _ = try Vault(url: store, key: VaultUpgradeTests.key)
        let upgraded = try Data(contentsOf: store)
        let records = try rows(Self.recordsSQL, at: store)

        for _ in 0..<2 {
            let vault = try Vault.open(at: store, keys: HeldKeys(VaultUpgradeTests.key))
            let history = try await vault.sessions()
            XCTAssertEqual(history.entries.count, 4)
            XCTAssertEqual(history.unreadableCount, 0)
        }
        XCTAssertEqual(try Data(contentsOf: store), upgraded, "Opening a vault at the current format changed it")
        XCTAssertEqual(try formatVersion(at: store), "integer 1")
        XCTAssertEqual(try rows(Self.recordsSQL, at: store), records)
    }

    // A vault at the current format is only read when it opens, so it does not wait for the write lock
    // that another connection holds while it saves.
    func testAVaultAtTheCurrentFormatOpensWhileAnotherConnectionWrites() async throws {
        try copyFixture()
        _ = try Vault(url: store, key: VaultUpgradeTests.key)
        var writer: OpaquePointer?
        defer { sqlite3_close(writer) }
        XCTAssertEqual(sqlite3_open_v2(store.path, &writer, SQLITE_OPEN_READWRITE, nil), SQLITE_OK)
        XCTAssertEqual(sqlite3_exec(writer, "BEGIN IMMEDIATE", nil, nil, nil), SQLITE_OK)
        defer { sqlite3_exec(writer, "ROLLBACK", nil, nil, nil) }

        let started = Date()
        let vault = try Vault.open(at: store, keys: HeldKeys(VaultUpgradeTests.key))
        XCTAssertLessThan(Date().timeIntervalSince(started), 1, "Opening waited for the write lock")
        let history = try await vault.sessions()
        XCTAssertEqual(history.entries.count, 4)
    }

    func testAWriteProtectedVaultAtTheCurrentFormatStillOpens() async throws {
        try copyFixture()
        _ = try Vault(url: store, key: VaultUpgradeTests.key)
        try FileManager.default.setAttributes([.posixPermissions: 0o400], ofItemAtPath: store.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: store.path) }

        let vault = try Vault.open(at: store, keys: HeldKeys(VaultUpgradeTests.key))
        let history = try await vault.sessions()
        XCTAssertEqual(history.entries.count, 4)
        let profile = try await vault.profile()
        XCTAssertEqual(profile, VaultUpgradeTests.savedProfile)
    }

    // Regression (vault review, finding 1): a write-protected vault at format 0 failed with SQLite's bare
    // "attempt to write a readonly database", because the upgrade's transaction could not write the new
    // version. It is now refused with a message that names the cause, and is not changed.
    func testAWriteProtectedVaultThatNeedsAnUpgradeIsRefusedWithItsReasonAndNotChanged() throws {
        try copyFixture()
        try FileManager.default.setAttributes([.posixPermissions: 0o400], ofItemAtPath: store.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: store.path) }
        let before = try Data(contentsOf: store)
        let expected = Vault.writeProtectedMessage(found: 0, target: 1)
        XCTAssertThrowsError(try Vault.open(at: store, keys: HeldKeys(VaultUpgradeTests.key))) { error in
            guard case StorageError.database(let message) = error else {
                return XCTFail("Unexpected error: \(error)")
            }
            XCTAssertEqual(message, expected)
        }
        XCTAssertEqual(try Data(contentsOf: store), before, "A write-protected vault was changed")
        XCTAssertEqual(try files(), ["sessions.sqlite"])
        XCTAssertEqual(try formatVersion(at: store), "integer 0")
    }

    // The version is read again inside the upgrade's transaction: when another connection upgraded the
    // vault after it was first read, the steps are not run a second time. (Coverage for the vault review's
    // finding 2; the code was already there.)
    func testAnUpgradeAnotherConnectionFinishedFirstIsNotRunAgain() async throws {
        try copyFixture()
        // A hypothetical chain (test data, not this code's) whose one step fails if it runs twice.
        let chain = ["CREATE TABLE step0 (x)"]
        var other: OpaquePointer?
        defer { sqlite3_close(other) }
        XCTAssertEqual(sqlite3_open_v2(store.path, &other, SQLITE_OPEN_READWRITE, nil), SQLITE_OK)
        XCTAssertEqual(sqlite3_exec(other, "BEGIN IMMEDIATE", nil, nil, nil), SQLITE_OK)
        XCTAssertEqual(sqlite3_exec(other, "CREATE TABLE step0 (x); PRAGMA user_version = 1", nil, nil, nil),
                       SQLITE_OK)

        // The open reads format 0, which is still the committed one, then waits for the write lock.
        let store = self.store
        let opening = Task.detached { () -> Result<TimeInterval, Error> in
            let started = Date()
            do {
                _ = try Vault(url: store, key: VaultUpgradeTests.key, upgrades: chain)
                return .success(Date().timeIntervalSince(started))
            } catch {
                return .failure(error)
            }
        }
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(sqlite3_exec(other, "COMMIT", nil, nil, nil), SQLITE_OK)

        switch await opening.value {
        case .success(let waited):
            XCTAssertGreaterThan(waited, 0.3, "The open did not wait for the other connection's upgrade")
        case .failure(let error):
            XCTFail("The upgrade ran again: \(error)")
        }
        XCTAssertEqual(try formatVersion(at: store), "integer 1")
        XCTAssertEqual(try tableNames(at: store), ["records", "step0"])
    }

    func testAVaultFromANewerVersionIsRefusedAndNeverModified() async throws {
        try copyFixture()
        try writeFormatVersion(99, at: store)
        let before = try Data(contentsOf: store)

        // With its key, as when the Keychain item is found.
        let keys = HeldKeys(VaultUpgradeTests.key)
        XCTAssertThrowsError(try Vault.open(at: store, keys: keys)) { error in
            self.assertUnsupported(error, found: 99)
        }
        XCTAssertThrowsError(try Vault(url: store, key: VaultUpgradeTests.key)) { error in
            self.assertUnsupported(error, found: 99)
        }
        // Without its key: the format is refused first, rather than reported as a missing key.
        let lost = HeldKeys(nil)
        XCTAssertThrowsError(try Vault.open(at: store, keys: lost)) { error in
            self.assertUnsupported(error, found: 99)
        }
        XCTAssertEqual(lost.created, 0)

        XCTAssertEqual(try Data(contentsOf: store), before, "A refused vault was modified")
        XCTAssertEqual(try files(), ["sessions.sqlite"])
        XCTAssertEqual(try formatVersion(at: store), "integer 99")
    }

    // A newer vault may keep its records where this code does not look, so an empty-looking one must not
    // get a new key either.
    func testANewerVaultWithoutRecordsThisCodeKnowsGetsNoNewKey() throws {
        try writeFormatVersion(2, at: store)
        let before = try Data(contentsOf: store)
        let lost = HeldKeys(nil)
        XCTAssertThrowsError(try Vault.open(at: store, keys: lost)) { error in
            self.assertUnsupported(error, found: 2)
        }
        XCTAssertEqual(lost.created, 0, "A key was created for a vault that was then refused")
        XCTAssertEqual(try Data(contentsOf: store), before)
        XCTAssertEqual(try tableNames(at: store), [])
    }

    func testANegativeFormatVersionIsRefusedAndNeverModified() throws {
        try copyFixture()
        try writeFormatVersion(-1, at: store)
        let before = try Data(contentsOf: store)
        XCTAssertThrowsError(try Vault.open(at: store, keys: HeldKeys(VaultUpgradeTests.key))) { error in
            self.assertUnsupported(error, found: -1)
        }
        XCTAssertThrowsError(try Vault.open(at: store, keys: HeldKeys(nil))) { error in
            self.assertUnsupported(error, found: -1)
        }
        XCTAssertEqual(try Data(contentsOf: store), before)
        XCTAssertEqual(try files(), ["sessions.sqlite"])
    }

    // The upgrade is one transaction: when a step fails, the steps before it are undone too.
    func testAFailedUpgradeLeavesTheVaultAsItWas() async throws {
        try copyFixture()
        let before = try Data(contentsOf: store)
        // A hypothetical chain (test data, not this code's): a step that writes, then one that fails.
        let failing = Vault.formatUpgrades + ["CREATE TABLE added (x)", "NOT VALID SQL"]
        XCTAssertThrowsError(try Vault(url: store, key: VaultUpgradeTests.key, upgrades: failing)) { error in
            guard case StorageError.database = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        }
        XCTAssertEqual(try Data(contentsOf: store), before, "A failed upgrade changed the vault")
        XCTAssertEqual(try files(), ["sessions.sqlite"])

        // This code's own upgrade still works afterwards.
        let vault = try Vault(url: store, key: VaultUpgradeTests.key)
        XCTAssertEqual(try formatVersion(at: store), "integer 1")
        XCTAssertEqual(try tableNames(at: store), ["records"])
        let history = try await vault.sessions()
        XCTAssertEqual(history.entries.count, 4)
    }

    func testALaterUpgradeRunsOnlyTheStepsTheVaultHasNotHad() async throws {
        let key = SymmetricKey(size: .bits256)
        let vault = try Vault(url: store, key: key)
        let saved = SessionEntry(mode: "Mock", question: "kept", answer: "reply", model: "unit",
                                 firstTokenMS: nil, elapsedMS: 1)
        try await vault.save(saved)
        let records = try rows(Self.recordsSQL, at: store)

        // A hypothetical chain of three steps (test data: this code has one). Its first step differs from
        // this code's, so running it again on a vault at format 1 would show as a table.
        let chain = ["CREATE TABLE step0 (x)", "CREATE TABLE step1 (x)", "CREATE TABLE step2 (x)"]
        let later = try Vault(url: store, key: key, upgrades: chain)
        XCTAssertEqual(try formatVersion(at: store), "integer 3")
        XCTAssertEqual(try tableNames(at: store), ["records", "step1", "step2"])
        XCTAssertEqual(try rows(Self.recordsSQL, at: store), records)
        let history = try await later.sessions()
        XCTAssertEqual(history.entries.map(\.id), [saved.id])

        // This code cannot read what the longer chain wrote, and leaves it unchanged.
        let before = try Data(contentsOf: store)
        XCTAssertThrowsError(try Vault(url: store, key: key)) { error in
            self.assertUnsupported(error, found: 3)
        }
        XCTAssertEqual(try Data(contentsOf: store), before)
    }
}
