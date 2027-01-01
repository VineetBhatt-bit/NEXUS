// Copyright (c) 2026 Vineet Bhatt
//
// STO-12: the vault folder is made private (0700) when it already exists, not only when it is created, and the
// database file and SQLite's journal files get 0600. Real: a real vault and real files in a temporary folder,
// with real modes; the key is held in memory, so the Keychain is never touched. One test starts /usr/bin/sqlite3
// as a second process to see whether this process still holds its lock.
import CryptoKit
import Foundation
import SQLite3
import XCTest
@testable import NexusStorage

/// One key in memory, so these tests never touch the user's Keychain.
private final class MemoryKey: VaultKeySource {
    private var stored: SymmetricKey?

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

final class VaultModeTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        // A test may leave a folder without write access; give it back so the folder can be removed.
        if let items = FileManager.default.enumerator(atPath: directory.path) {
            for case let item as String in items {
                let path = directory.appendingPathComponent(item).path
                var info = stat()
                if lstat(path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR {
                    chmod(path, 0o700)
                }
            }
        }
        try? FileManager.default.removeItem(at: directory)
    }

    private func entry() -> SessionEntry {
        SessionEntry(mode: "Mock", question: "fixture question", answer: "fixture reply", model: "unit",
                     firstTokenMS: nil, elapsedMS: 1)
    }

    /// The permission bits of the item at `path`, in octal, without following a symlink.
    private func mode(_ path: String) throws -> String {
        var info = stat()
        guard lstat(path, &info) == 0 else {
            throw StorageError.database("No item at \(path)")
        }
        return String(info.st_mode & 0o7777, radix: 8)
    }

    private func setMode(_ mode: mode_t, _ path: String) {
        XCTAssertEqual(chmod(path, mode), 0, "Could not set up the mode of \(path)")
    }

    /// A folder made with mode 0755, as by an older version of NEXUS AI.
    private func looseFolder(_ name: String) throws -> URL {
        let folder = directory.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        setMode(0o755, folder.path)
        return folder
    }

    /// Regression (STO-12): a vault folder that already existed kept its mode, and the database file kept SQLite's
    /// default (0644 less the umask). Opening the vault the way `Vault.openDefault()` does, through
    /// `prepareDirectory(at:)`, now leaves the folder 0700 and the database file and a left-over journal 0600, and
    /// the vault still reads, saves and erases.
    func testAnExistingVaultWithWiderModesIsMadePrivateWhenOpened() async throws {
        let folder = try looseFolder("support")
        let store = folder.appendingPathComponent("sessions.sqlite")
        let keys = MemoryKey()
        try await Vault.open(at: store, keys: keys).save(entry())
        // As an older version left it: a readable folder and file, and an empty journal left behind by a crash,
        // which SQLite ignores and reuses.
        setMode(0o755, folder.path)
        setMode(0o644, store.path)
        let journal = store.path + "-journal"
        XCTAssertTrue(FileManager.default.createFile(atPath: journal, contents: Data(),
                                                     attributes: [.posixPermissions: 0o644]))
        setMode(0o644, journal)
        XCTAssertEqual(try mode(folder.path), "755", "Control: the folder starts readable by others")
        XCTAssertEqual(try mode(store.path), "644", "Control: the file starts readable by others")

        try Vault.prepareDirectory(at: folder)
        let vault = try Vault.open(at: store, keys: keys)

        XCTAssertEqual(try mode(folder.path), "700", "The vault folder is still open to others")
        XCTAssertEqual(try mode(store.path), "600", "The database file is still readable by others")
        XCTAssertEqual(try mode(journal), "600", "The journal left behind is still readable by others")
        // The vault works as before.
        let before = try await vault.sessions()
        XCTAssertEqual(before.entries.count, 1)
        try await vault.save(entry())
        let after = try await vault.sessions()
        XCTAssertEqual(after.entries.count, 2)
        XCTAssertEqual(try mode(store.path), "600", "A save widened the file's mode")
        // The erase path still deletes everything.
        try Vault.erase(at: store, keys: keys)
        for suffix in ["", "-journal", "-wal", "-shm"] {
            XCTAssertFalse(FileManager.default.fileExists(atPath: store.path + suffix), "Left behind: \(suffix)")
        }
    }

    /// Regression (STO-12): a new vault's file had SQLite's default mode, so with the usual umask (022) it, and the
    /// journal SQLite writes beside it during a write, were readable by every user of the Mac. The journal is held
    /// open by a second connection's write transaction so that its mode can be read.
    func testANewVaultAndTheJournalOfAWriteArePrivate() async throws {
        let previous = umask(0o022)
        defer { umask(previous) }
        let folder = try looseFolder("new")
        let store = folder.appendingPathComponent("sessions.sqlite")
        let vault = try Vault.open(at: store, keys: MemoryKey())
        try await vault.save(entry())
        XCTAssertEqual(try mode(store.path), "600", "A new database file is readable by others")

        var writer: OpaquePointer?
        defer { sqlite3_close(writer) }
        XCTAssertEqual(sqlite3_open_v2(store.path, &writer, SQLITE_OPEN_READWRITE, nil), SQLITE_OK)
        XCTAssertEqual(sqlite3_exec(writer, "BEGIN IMMEDIATE", nil, nil, nil), SQLITE_OK)
        XCTAssertEqual(sqlite3_exec(writer, "INSERT INTO records VALUES('held', 0, x'00')", nil, nil, nil), SQLITE_OK)
        let journal = store.path + "-journal"
        XCTAssertTrue(FileManager.default.fileExists(atPath: journal), "Control: the write made no journal")
        XCTAssertEqual(try mode(journal), "600", "The journal of a write is readable by others")
        XCTAssertEqual(sqlite3_exec(writer, "ROLLBACK", nil, nil, nil), SQLITE_OK)
    }

    /// Correcting the modes changes files by path and never opens the database file: closing a second descriptor of
    /// it would drop every POSIX lock this process holds on it, those of an open vault included. A write transaction
    /// is held here while the modes are corrected, and a second process must still find the database locked.
    func testCorrectingTheModesKeepsTheLocksOfAnOpenVault() async throws {
        let sqlite = URL(fileURLWithPath: "/usr/bin/sqlite3")
        guard FileManager.default.isExecutableFile(atPath: sqlite.path) else {
            throw XCTSkip("/usr/bin/sqlite3 is not installed")
        }
        let folder = try looseFolder("locked")
        let store = folder.appendingPathComponent("sessions.sqlite")
        let vault = try Vault.open(at: store, keys: MemoryKey())
        try await vault.save(entry())

        var writer: OpaquePointer?
        defer { sqlite3_close(writer) }
        XCTAssertEqual(sqlite3_open_v2(store.path, &writer, SQLITE_OPEN_READWRITE, nil), SQLITE_OK)
        XCTAssertEqual(sqlite3_exec(writer, "BEGIN IMMEDIATE", nil, nil, nil), SQLITE_OK)
        setMode(0o755, folder.path)
        setMode(0o644, store.path)

        try Vault.prepareDirectory(at: folder)
        Vault.restrictStoreToOwner(at: store)
        XCTAssertEqual(try mode(store.path), "600", "Control: the modes were corrected while the lock was held")
        XCTAssertEqual(try mode(folder.path), "700", "Control: the folder was corrected while the lock was held")

        func otherProcessCanWrite() throws -> Bool {
            let process = Process()
            process.executableURL = sqlite
            process.arguments = [store.path, "BEGIN IMMEDIATE; ROLLBACK;"]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        }
        XCTAssertFalse(try otherProcessCanWrite(), "Correcting the modes dropped this process's lock on the vault")
        XCTAssertEqual(sqlite3_exec(writer, "ROLLBACK", nil, nil, nil), SQLITE_OK)
        XCTAssertTrue(try otherProcessCanWrite(), "Control: without the lock the other process can write")
        // The open vault still works.
        try await vault.save(entry())
        let history = try await vault.sessions()
        XCTAssertEqual(history.entries.count, 2)
    }

    /// Owner access is never added: a vault its owner made read-only stays read-only, so it still opens read-only
    /// at the current format (VaultFormatTests), and loses only group and other access.
    func testCorrectingTheModesNeverAddsOwnerAccess() async throws {
        let folder = try looseFolder("readonly")
        let store = folder.appendingPathComponent("sessions.sqlite")
        let keys = MemoryKey()
        try await Vault.open(at: store, keys: keys).save(entry())
        setMode(0o444, store.path)
        setMode(0o555, folder.path)

        try Vault.prepareDirectory(at: folder)
        let vault = try Vault.open(at: store, keys: keys)

        XCTAssertEqual(try mode(folder.path), "500", "The folder did not lose only its group and other access")
        XCTAssertEqual(try mode(store.path), "400", "The file did not lose only its group and other access")
        let history = try await vault.sessions()
        XCTAssertEqual(history.entries.count, 1)
    }

    /// When the store's path is a symlink, the file it points to is the database, so that file is made private; the
    /// link itself has no mode that matters. A vault folder path that is a symlink is left as it is, so a link to a
    /// shared folder never takes other users' access away.
    func testASymlinkedStoreIsMadePrivateAndASymlinkedFolderIsLeftAlone() async throws {
        let real = try looseFolder("real")
        let realStore = real.appendingPathComponent("sessions.sqlite")
        let link = directory.appendingPathComponent("sessions.sqlite")
        let keys = MemoryKey()
        try await Vault.open(at: realStore, keys: keys).save(entry())
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: realStore)
        setMode(0o644, realStore.path)

        _ = try Vault.open(at: link, keys: keys)
        XCTAssertEqual(try mode(realStore.path), "600", "The file behind the link is still readable by others")

        let linkedFolder = directory.appendingPathComponent("linked", isDirectory: true)
        try FileManager.default.createSymbolicLink(at: linkedFolder, withDestinationURL: real)
        try Vault.prepareDirectory(at: linkedFolder)
        XCTAssertEqual(try mode(real.path), "755", "A folder reached through a symlink was changed")
    }

    /// A new folder is still created private, as before STO-12.
    func testANewFolderIsCreatedPrivate() throws {
        let folder = directory.appendingPathComponent("fresh/support", isDirectory: true)
        try Vault.prepareDirectory(at: folder)
        XCTAssertEqual(try mode(folder.path), "700")
    }
}
