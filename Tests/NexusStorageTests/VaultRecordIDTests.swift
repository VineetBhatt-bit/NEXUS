// Copyright (c) 2026 Vineet Bhatt
//
// VAULT-ID: a record's id is its AES-GCM additional data. Someone who can write the database file but has no key
// could store an id as a BLOB with the same bytes, or append a NUL byte and more to it. The record stayed readable
// under its old id, because the id was read as a C string, up to its first NUL; a delete by that id then matched no
// row and reported nothing, so the answer came back. A missing (NULL) id left the record out of the history without
// counting it. Real SQLite and AES-GCM in a temporary folder, with the key held in memory, so the Keychain is never
// touched. The file is changed through a second SQLite connection, as someone with write access would change it.
import CryptoKit
import Foundation
import SQLite3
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

final class VaultRecordIDTests: XCTestCase {
    /// A change to a record's id, as an SQL expression of the stored id.
    private struct Tampering {
        let name: String
        let expression: String

        /// Stored as a BLOB with the same bytes.
        static let blob = Tampering(name: "BLOB id", expression: "CAST(id AS BLOB)")
        /// A NUL byte and more appended to the text.
        static let nulSuffix = Tampering(name: "NUL-suffixed id", expression: "id || char(0) || 'x'")
        /// No id at all.
        static let missing = Tampering(name: "NULL id", expression: "NULL")
        /// A different text id. The record was already unreadable before VAULT-ID; only its delete went unreported.
        static let renamed = Tampering(name: "renamed id", expression: "'x' || id")

        static let all = [blob, nulSuffix, missing, renamed]
    }

    private var directory: URL!
    private let keys = MemoryKeys()
    private let posting = "JOB-FIXTURE: Platform engineer, Kubernetes."

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func entry(_ question: String) -> SessionEntry {
        SessionEntry(mode: "Mock", question: question, answer: "fixture answer", model: "unit",
                     firstTokenMS: 1, elapsedMS: 2)
    }

    /// A new vault in a file of its own, opened as the app opens it.
    private func makeVault(_ name: String) throws -> (vault: Vault, url: URL) {
        let url = directory.appendingPathComponent(name + ".sqlite")
        return (try Vault.open(at: url, keys: keys), url)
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

    /// Runs `sql` on the vault file at `url` through a second connection.
    private func write(_ sql: String, to url: URL) throws {
        var handle: OpaquePointer?
        defer {
            sqlite3_close(handle)
        }
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else {
            throw StorageError.database("The test vault could not be opened a second time.")
        }
        guard sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK else {
            throw StorageError.database(String(cString: sqlite3_errmsg(handle)))
        }
    }

    /// The number of rows of the vault file at `url` that meet `condition`, read through a second connection.
    private func count(_ condition: String, in url: URL) throws -> Int {
        var handle: OpaquePointer?
        defer {
            sqlite3_close(handle)
        }
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            throw StorageError.database("The test vault could not be opened a second time.")
        }
        var statement: OpaquePointer?
        defer {
            sqlite3_finalize(statement)
        }
        let sql = "SELECT COUNT(*) FROM records WHERE " + condition
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW else {
            throw StorageError.database(String(cString: sqlite3_errmsg(handle)))
        }
        return Int(sqlite3_column_int64(statement, 0))
    }

    /// Changes the id of the record whose id is `id` as `tampering` says, and checks that exactly that row changed.
    private func change(_ id: String, _ tampering: Tampering, in url: URL) throws {
        let before = try count("1", in: url)
        try write("UPDATE records SET id = \(tampering.expression) WHERE id = '\(id)'", to: url)
        XCTAssertEqual(try count("id = '\(id)'", in: url), 0, "\(tampering.name): the fixture did not change the id")
        XCTAssertEqual(try count("1", in: url), before, "\(tampering.name): the fixture changed the row count")
    }

    /// True when `error` is the report of a delete that removed nothing, for the record named `record`.
    private func isNotDeletedReport(_ error: Error?, record: String) -> Bool {
        guard let error, error is StorageError else {
            return false
        }
        return error.localizedDescription.hasPrefix("The \(record) was not deleted")
    }

    // MARK: Reading

    /// A saved answer whose id was changed is neither shown, under its old id or any other, nor left uncounted.
    private func assertUnreadableAndCounted(_ tampering: Tampering) async throws {
        let (vault, url) = try makeVault("read")
        let changed = entry("changed")
        let kept = entry("kept")
        try await vault.save(changed)
        try await vault.save(kept)
        try change(changed.id.uuidString, tampering, in: url)

        let history = try await vault.sessions()
        XCTAssertEqual(history.entries.map(\.id), [kept.id], "\(tampering.name): the changed record was shown")
        XCTAssertEqual(history.unreadableCount, 1, "\(tampering.name): the changed record was not counted")
        let reopened = try await Vault.open(at: url, keys: keys).sessions()
        XCTAssertEqual(reopened.entries.map(\.id), [kept.id], "\(tampering.name): shown after reopening")
        XCTAssertEqual(reopened.unreadableCount, 1, "\(tampering.name): not counted after reopening")
    }

    /// Regression (VAULT-ID): the BLOB id's bytes were the sealed id's, so the record opened and was shown.
    func testARecordWithABlobIDIsUnreadableAndCounted() async throws {
        try await assertUnreadableAndCounted(.blob)
    }

    /// Regression (VAULT-ID): the id was read up to its NUL byte, so the record opened under its old id and was shown.
    func testARecordWithANULSuffixedIDIsUnreadableAndCounted() async throws {
        try await assertUnreadableAndCounted(.nulSuffix)
    }

    /// Regression (VAULT-ID): `id NOT IN (…)` is NULL for a NULL id, so the record was left out, and not counted.
    func testARecordWithNoIDIsCountedAsUnreadable() async throws {
        try await assertUnreadableAndCounted(.missing)
    }

    /// Control: a record renamed to another text id was already unreadable and counted before VAULT-ID.
    func testARecordWithARenamedIDIsUnreadableAndCounted() async throws {
        try await assertUnreadableAndCounted(.renamed)
    }

    // MARK: Deleting a saved answer

    /// A user's delete of an answer whose id was changed (after the History list was loaded) is reported, the record
    /// is never shown under its old id afterwards, and the other records still delete.
    private func assertDeleteIsReported(_ tampering: Tampering) async throws {
        let (vault, url) = try makeVault("delete")
        let changed = entry("changed")
        let kept = entry("kept")
        try await vault.save(changed)
        try await vault.save(kept)
        try change(changed.id.uuidString, tampering, in: url)

        let error = await failure { try await vault.delete(changed.id) }
        XCTAssertTrue(isNotDeletedReport(error, record: "saved answer"),
                      "\(tampering.name): the delete removed nothing and reported \(String(describing: error))")
        let history = try await vault.sessions()
        XCTAssertEqual(history.entries.map(\.id), [kept.id], "\(tampering.name): the answer came back")
        XCTAssertEqual(history.unreadableCount, 1, "\(tampering.name): the record left in the file was not counted")

        let keptDeleted = await failure { try await vault.delete(kept.id) }
        XCTAssertNil(keptDeleted, "\(tampering.name): an untouched record did not delete")
        let after = try await vault.sessions()
        XCTAssertEqual(after.entries.count, 0)
        XCTAssertEqual(after.unreadableCount, 1)
    }

    /// Regression (VAULT-ID): `WHERE id=?` matched no row, the delete reported nothing, and the answer came back.
    func testDeletingAnAnswerWhoseIDBecameABlobIsReported() async throws {
        try await assertDeleteIsReported(.blob)
    }

    /// Regression (VAULT-ID), as above for a NUL byte and more appended to the id.
    func testDeletingAnAnswerWhoseIDGainedANULSuffixIsReported() async throws {
        try await assertDeleteIsReported(.nulSuffix)
    }

    /// Regression (VAULT-ID), as above for a removed id.
    func testDeletingAnAnswerWhoseIDWasRemovedIsReported() async throws {
        try await assertDeleteIsReported(.missing)
    }

    /// Regression (VAULT-ID), as above for an id changed to another text.
    func testDeletingAnAnswerWhoseIDWasRenamedIsReported() async throws {
        try await assertDeleteIsReported(.renamed)
    }

    /// Regression (VAULT-ID): a trigger in the file that skips every delete made the user's delete do nothing, with
    /// no error. The record is intact, so it is still shown, and the report says it was not deleted.
    func testADeleteTheFileSilentlySkipsIsReported() async throws {
        let (vault, url) = try makeVault("trigger")
        let answer = entry("kept by a trigger")
        try await vault.save(answer)
        try write("CREATE TRIGGER keep_records BEFORE DELETE ON records BEGIN SELECT RAISE(IGNORE); END", to: url)

        let error = await failure { try await vault.delete(answer.id) }
        XCTAssertTrue(isNotDeletedReport(error, record: "saved answer"),
                      "The delete removed nothing and reported \(String(describing: error))")
        let history = try await vault.sessions()
        XCTAssertEqual(history.entries.map(\.id), [answer.id], "The record is intact and readable")
    }

    /// Unchanged behaviour: deleting a saved answer removes it, and deleting one that is already gone (deleted before,
    /// or expired since the list was loaded) or was never saved is not an error, also when another record is damaged.
    func testDeletingAnExistingAnswerWorksAndAnAbsentOneIsNoError() async throws {
        let (vault, url) = try makeVault("absent")
        let first = entry("first")
        let second = entry("second")
        let damaged = entry("damaged")
        try await vault.save(first)
        try await vault.save(second)
        try await vault.save(damaged)
        try change(damaged.id.uuidString, .nulSuffix, in: url)

        let deleted = await failure { try await vault.delete(first.id) }
        XCTAssertNil(deleted)
        let history = try await vault.sessions()
        XCTAssertFalse(history.entries.contains { $0.id == first.id }, "The deleted answer is still listed")
        XCTAssertTrue(history.entries.contains { $0.id == second.id }, "The other answer is gone")
        XCTAssertEqual(try count("1", in: url), 2, "The delete removed more or less than the one record")

        let again = await failure { try await vault.delete(first.id) }
        XCTAssertNil(again, "Deleting an answer that is already deleted is not an error")
        let never = await failure { try await vault.delete(UUID()) }
        XCTAssertNil(never, "Deleting an answer that was never saved is not an error")
        try await vault.expire(before: .distantFuture)
        let expired = await failure { try await vault.delete(second.id) }
        XCTAssertNil(expired, "Deleting an answer that retention removed is not an error")
    }

    // MARK: The profile and the job description

    /// A profile record whose id was changed is never read as the profile, and is counted with the unreadable records.
    func testAProfileWhoseIDWasChangedIsNotReadAsTheProfileButCounted() async throws {
        for (index, tampering) in Tampering.all.enumerated() {
            let (vault, url) = try makeVault("profile-\(index)")
            let answer = entry("answer")
            try await vault.save(answer)
            try await vault.saveProfile("PROFILE-FIXTURE")
            try change("profile", tampering, in: url)

            let profile = try await vault.profile()
            XCTAssertEqual(profile, "", "\(tampering.name): the changed record was read as the profile")
            let history = try await vault.sessions()
            XCTAssertEqual(history.entries.map(\.id), [answer.id], "\(tampering.name)")
            XCTAssertEqual(history.unreadableCount, 1, "\(tampering.name): the changed record was not counted")
        }
    }

    /// Regression (VAULT-ID): clearing the saved job description after its id was changed removed nothing and said
    /// nothing. The record is never read as the job description either way.
    func testClearingAJobDescriptionWhoseIDWasChangedIsReported() async throws {
        for (index, tampering) in Tampering.all.enumerated() {
            let (vault, url) = try makeVault("job-\(index)")
            try await vault.saveJobDescription(posting)
            try change(Vault.jobDescriptionID, tampering, in: url)

            let shown = try await vault.jobDescription()
            XCTAssertEqual(shown, "", "\(tampering.name): the changed record was read as the job description")
            let error = await failure { try await vault.saveJobDescription("") }
            XCTAssertTrue(isNotDeletedReport(error, record: "saved job description"),
                          "\(tampering.name): clearing removed nothing and reported \(String(describing: error))")
            let history = try await vault.sessions()
            XCTAssertEqual(history.unreadableCount, 1, "\(tampering.name): the changed record was not counted")
        }
    }

    /// Unchanged behaviour: clearing a saved job description deletes it, and clearing when none is saved is not an
    /// error, also when another record is damaged.
    func testClearingAJobDescriptionWorksAndClearingNoneIsNoError() async throws {
        let (vault, url) = try makeVault("job-absent")
        let damaged = entry("damaged")
        try await vault.save(damaged)
        try change(damaged.id.uuidString, .blob, in: url)

        let none = await failure { try await vault.saveJobDescription("") }
        XCTAssertNil(none, "Clearing when no job description is saved is not an error")
        try await vault.saveJobDescription(posting)
        let cleared = await failure { try await vault.saveJobDescription("") }
        XCTAssertNil(cleared)
        let shown = try await vault.jobDescription()
        XCTAssertEqual(shown, "")
        XCTAssertEqual(try count("1", in: url), 1, "Only the damaged answer is left")
    }

    // MARK: Retention

    /// Regression (VAULT-ID): retention skipped a record with no id, so it was never deleted. It expires like any
    /// other saved answer now, and the profile and job description still never expire.
    func testRetentionDeletesARecordWithNoID() async throws {
        let (vault, url) = try makeVault("retention")
        let old = entry("old")
        try await vault.save(old)
        try await vault.saveProfile("PROFILE-FIXTURE")
        try await vault.saveJobDescription(posting)
        try change(old.id.uuidString, .missing, in: url)

        try await vault.expire(before: .distantFuture)
        let history = try await vault.sessions()
        XCTAssertEqual(history.unreadableCount, 0, "The record with no id was not expired")
        XCTAssertEqual(try count("id IS NULL", in: url), 0)
        let profile = try await vault.profile()
        let job = try await vault.jobDescription()
        XCTAssertEqual(profile, "PROFILE-FIXTURE")
        XCTAssertEqual(job, posting)
    }
}
