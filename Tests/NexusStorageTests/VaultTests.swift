// Copyright (c) 2026 Vineet Bhatt
import CryptoKit
import Foundation
import XCTest
@testable import NexusStorage

/// An in-memory key source, so these tests never touch the user's Keychain.
private final class MemoryKeys: VaultKeySource {
    var stored: SymmetricKey?
    private(set) var created = 0
    /// When set, `deleteKey()` fails as a Keychain error would.
    var failDelete = false

    init(_ key: SymmetricKey? = nil) {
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
        if failDelete {
            throw StorageError.keychain(-25308)
        }
        stored = nil
    }
}

final class VaultTests: XCTestCase {
    private var directory: URL!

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

    private func entry(_ question: String = "confidential fixture") -> SessionEntry {
        SessionEntry(mode: "Mock", question: question, answer: "synthetic reply", model: "unit", firstTokenMS: 9, elapsedMS: 20)
    }

    func testAuthenticatedPersistenceRetentionAndDeletion() async throws {
        let key = SymmetricKey(size: .bits256)
        let vault = try Vault(url: store, key: key)
        let saved = entry()
        try await vault.save(saved)
        try await vault.saveProfile("verified profile text")
        let disk = try Data(contentsOf: store)
        XCTAssertNil(disk.range(of: Data(saved.question.utf8)))
        XCTAssertNil(disk.range(of: Data("verified profile text".utf8)))

        let reopened = try Vault(url: store, key: key)
        let history = try await reopened.sessions()
        XCTAssertEqual(history.entries.first?.id, saved.id)
        XCTAssertEqual(history.unreadableCount, 0)

        // A different key reads nothing, and reports every record as unreadable.
        let wrong = try Vault(url: store, key: SymmetricKey(size: .bits256))
        let unreadable = try await wrong.sessions()
        XCTAssertTrue(unreadable.entries.isEmpty)
        XCTAssertEqual(unreadable.unreadableCount, 1)

        try await reopened.expire(before: .distantFuture)
        let remaining = try await vault.sessions()
        let profile = try await vault.profile()
        XCTAssertTrue(remaining.entries.isEmpty)
        XCTAssertEqual(profile, "verified profile text")

        try await vault.save(saved)
        try await vault.delete(saved.id)
        let afterDelete = try await vault.sessions()
        XCTAssertTrue(afterDelete.entries.isEmpty)
        try await vault.clear()
        let empty = try await vault.profile()
        XCTAssertEqual(empty, "")
    }

    // STO-1: a lost Keychain key must not be silently replaced.
    func testMissingKeyWithExistingRecordsIsRefused() async throws {
        let original = MemoryKeys()
        let vault = try Vault.open(at: store, keys: original)
        try await vault.save(entry())
        try await vault.saveProfile("profile text")

        let lost = MemoryKeys()
        XCTAssertThrowsError(try Vault.open(at: store, keys: lost)) { error in
            guard case StorageError.vaultKeyMissing(let records) = error else {
                return XCTFail("Unexpected error: \(error)")
            }
            XCTAssertEqual(records, 2)
        }
        XCTAssertEqual(lost.created, 0, "A new key must not be created for existing records")
        XCTAssertNil(lost.stored)

        // The original key still opens everything.
        let reopened = try Vault.open(at: store, keys: original)
        let history = try await reopened.sessions()
        XCTAssertEqual(history.entries.count, 1)
    }

    func testNewKeyIsCreatedOnlyForAnEmptyVault() async throws {
        let keys = MemoryKeys()
        let vault = try Vault.open(at: store, keys: keys)
        XCTAssertEqual(keys.created, 1)

        // An existing key is reused, never replaced.
        _ = try Vault.open(at: store, keys: keys)
        XCTAssertEqual(keys.created, 1)

        // Once every record is deleted, a new key loses nothing.
        try await vault.save(entry())
        try await vault.clear()
        let fresh = MemoryKeys()
        _ = try Vault.open(at: store, keys: fresh)
        XCTAssertEqual(fresh.created, 1)
    }

    // DESK-8: one unreadable record must not hide the others or the profile.
    func testUnreadableRecordsAreSkippedAndCounted() async throws {
        let key = SymmetricKey(size: .bits256)
        let vault = try Vault(url: store, key: key)
        let readable = entry("readable")
        try await vault.save(readable)
        try await vault.saveProfile("profile text")

        // A record sealed with another key, as after a key change.
        let foreign = try Vault(url: store, key: SymmetricKey(size: .bits256))
        try await foreign.save(entry("foreign"))

        let history = try await vault.sessions()
        XCTAssertEqual(history.entries.map(\.id), [readable.id])
        XCTAssertEqual(history.unreadableCount, 1)
        let profile = try await vault.profile()
        XCTAssertEqual(profile, "profile text")
    }

    func testUnreadableProfileIsReportedWithoutBlockingHistory() async throws {
        let key = SymmetricKey(size: .bits256)
        let vault = try Vault(url: store, key: key)
        try await vault.save(entry())
        let foreign = try Vault(url: store, key: SymmetricKey(size: .bits256))
        try await foreign.saveProfile("foreign profile")

        do {
            _ = try await vault.profile()
            XCTFail("An unreadable profile was returned")
        } catch StorageError.invalidRecord {
            // Expected.
        }
        let history = try await vault.sessions()
        XCTAssertEqual(history.entries.count, 1)
    }

    // Found in review: an unreadable folder must not look like "no vault yet".
    func testUnsearchableFolderDoesNotCreateKey() async throws {
        let folder = directory.appendingPathComponent("locked", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let lockedStore = folder.appendingPathComponent("sessions.sqlite")
        let vault = try Vault.open(at: lockedStore, keys: MemoryKeys())
        try await vault.save(entry())

        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: folder.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path) }
        let lost = MemoryKeys()
        XCTAssertThrowsError(try Vault.open(at: lockedStore, keys: lost))
        XCTAssertEqual(lost.created, 0)

        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        XCTAssertThrowsError(try Vault.open(at: lockedStore, keys: lost)) { error in
            guard case StorageError.vaultKeyMissing(let records) = error else {
                return XCTFail("Unexpected error: \(error)")
            }
            XCTAssertEqual(records, 1)
        }
    }

    func testDanglingSymlinkDoesNotCreateKey() throws {
        let missingTarget = directory.appendingPathComponent("unmounted/sessions.sqlite")
        try FileManager.default.createSymbolicLink(at: store, withDestinationURL: missingTarget)
        let keys = MemoryKeys()
        XCTAssertThrowsError(try Vault.open(at: store, keys: keys))
        XCTAssertEqual(keys.created, 0)
    }

    func testRemoveStoreFollowsSymlinks() throws {
        let realFolder = directory.appendingPathComponent("real", isDirectory: true)
        try FileManager.default.createDirectory(at: realFolder, withIntermediateDirectories: true)
        let realStore = realFolder.appendingPathComponent("sessions.sqlite")
        for suffix in ["", "-journal"] {
            FileManager.default.createFile(atPath: realStore.path + suffix, contents: Data("x".utf8))
        }
        try FileManager.default.createSymbolicLink(at: store, withDestinationURL: realStore)

        try Vault.removeStore(at: store)
        XCTAssertNil(try? FileManager.default.attributesOfItem(atPath: store.path), "The link was left behind")
        for suffix in ["", "-journal"] {
            XCTAssertFalse(FileManager.default.fileExists(atPath: realStore.path + suffix), "Left behind: \(suffix)")
        }
    }

    // Found in review: the 500-entry limit must not let unreadable records hide readable ones.
    func testUnreadableRecordsCannotCrowdOutReadableOnes() async throws {
        let vault = try Vault(url: store, key: SymmetricKey(size: .bits256))
        let older = SessionEntry(date: Date(timeIntervalSinceNow: -3600), mode: "Mock", question: "readable",
                                 answer: "reply", model: "unit", firstTokenMS: nil, elapsedMS: 1)
        try await vault.save(older)
        let foreign = try Vault(url: store, key: SymmetricKey(size: .bits256))
        for _ in 0..<600 {
            try await foreign.save(entry("foreign"))
        }
        let history = try await vault.sessions()
        XCTAssertEqual(history.entries.map(\.id), [older.id])
        XCTAssertEqual(history.unreadableCount, 600)
    }

    // STO-4: erasing destroys the key as well as the files, so copies elsewhere are unreadable.
    func testEraseDestroysKeyAndFiles() async throws {
        let keys = MemoryKeys()
        let vault = try Vault.open(at: store, keys: keys)
        try await vault.save(entry())
        try await vault.saveProfile("profile text")
        // A copy of the database taken before erasing, as a backup or snapshot would hold.
        let backup = directory.appendingPathComponent("backup.sqlite")
        try FileManager.default.copyItem(at: store, to: backup)

        try Vault.erase(at: store, keys: keys)
        XCTAssertNil(keys.stored, "The key survived the erase")
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.path))

        // The next open starts a fresh, empty vault with a new key.
        let fresh = try Vault.open(at: store, keys: keys)
        XCTAssertEqual(keys.created, 2)
        let freshHistory = try await fresh.sessions()
        XCTAssertTrue(freshHistory.entries.isEmpty)

        // The backup copy cannot be read with the key the app now holds.
        let newKey = try XCTUnwrap(keys.stored)
        let restored = try Vault(url: backup, key: newKey)
        let restoredHistory = try await restored.sessions()
        XCTAssertTrue(restoredHistory.entries.isEmpty)
        XCTAssertEqual(restoredHistory.unreadableCount, 1)
        do {
            _ = try await restored.profile()
            XCTFail("The backup's profile was readable after erase")
        } catch StorageError.invalidRecord {
            // Expected.
        }
    }

    func testEraseKeepsEverythingWhenTheKeyCannotBeDestroyed() async throws {
        let keys = MemoryKeys()
        let vault = try Vault.open(at: store, keys: keys)
        try await vault.save(entry())
        keys.failDelete = true

        XCTAssertThrowsError(try Vault.erase(at: store, keys: keys))
        XCTAssertNotNil(keys.stored)
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.path), "Files were deleted while the key survived")
    }

    func testEraseDestroysTheKeyEvenWhenFilesCannotBeDeleted() async throws {
        let folder = directory.appendingPathComponent("readonly", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let readonlyStore = folder.appendingPathComponent("sessions.sqlite")
        let keys = MemoryKeys()
        let vault = try Vault.open(at: readonlyStore, keys: keys)
        try await vault.save(entry())

        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path) }
        XCTAssertThrowsError(try Vault.erase(at: readonlyStore, keys: keys)) { error in
            guard case StorageError.eraseIncomplete = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        }
        // The files remain, but without the key they can no longer be decrypted.
        XCTAssertNil(keys.stored)

        // A folder that cannot be marked for backup exclusion must not block opening or erasing.
        XCTAssertNoThrow(try Vault.prepareDirectory(at: folder))
    }

    // Found in review: a store path that is a symlink to a folder must never delete the folder.
    func testRemoveStoreRefusesToDeleteAFolder() throws {
        let precious = directory.appendingPathComponent("Documents", isDirectory: true)
        try FileManager.default.createDirectory(at: precious, withIntermediateDirectories: true)
        let thesis = precious.appendingPathComponent("thesis.txt")
        FileManager.default.createFile(atPath: thesis.path, contents: Data("work".utf8))
        try FileManager.default.createSymbolicLink(at: store, withDestinationURL: precious)

        XCTAssertThrowsError(try Vault.removeStore(at: store))
        XCTAssertTrue(FileManager.default.fileExists(atPath: thesis.path), "A folder outside the vault was deleted")
        XCTAssertNotNil(try? FileManager.default.attributesOfItem(atPath: store.path), "Something was deleted")

        let keys = MemoryKeys(SymmetricKey(size: .bits256))
        XCTAssertThrowsError(try Vault.erase(at: store, keys: keys))
        XCTAssertTrue(FileManager.default.fileExists(atPath: thesis.path), "Erase deleted a folder outside the vault")
    }

    func testEraseWithoutAKeyStillRemovesFiles() throws {
        FileManager.default.createFile(atPath: store.path, contents: Data("x".utf8))
        let keys = MemoryKeys()
        try Vault.erase(at: store, keys: keys)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.path))
    }

    func testVaultFolderIsExcludedFromBackup() throws {
        let folder = directory.appendingPathComponent("support", isDirectory: true)
        try Vault.prepareDirectory(at: folder)
        let values = try folder.resourceValues(forKeys: [.isExcludedFromBackupKey])
        XCTAssertEqual(values.isExcludedFromBackup, true)
    }

    func testRemoveStoreDeletesDatabaseAndJournalFiles() throws {
        let suffixes = ["", "-journal", "-wal", "-shm"]
        for suffix in suffixes {
            FileManager.default.createFile(atPath: store.path + suffix, contents: Data("x".utf8))
        }
        try Vault.removeStore(at: store)
        for suffix in suffixes {
            XCTAssertFalse(FileManager.default.fileExists(atPath: store.path + suffix), "Left behind: \(suffix)")
        }
        // Removing a store that is already gone is not an error.
        try Vault.removeStore(at: store)
    }
}
