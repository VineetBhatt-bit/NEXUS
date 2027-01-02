// Copyright (c) 2026 Vineet Bhatt
import CSQLite
import CryptoKit
import Foundation

public struct SessionEntry: Codable, Identifiable, Sendable {
    public let id: UUID
    public let date: Date
    public let mode, question, answer, model: String
    public let firstTokenMS: Double?
    public let elapsedMS: Double
    public init(id: UUID = UUID(), date: Date = Date(), mode: String, question: String, answer: String,
                model: String, firstTokenMS: Double?, elapsedMS: Double) {
        self.id = id; self.date = date; self.mode = mode; self.question = question
        self.answer = answer; self.model = model; self.firstTokenMS = firstTokenMS; self.elapsedMS = elapsedMS
    }
}

/// Where a vault's encryption key is kept. Tests supply an in-memory source so that they
/// never touch the user's Keychain.
public protocol VaultKeySource {
    /// The stored key, or nil when none exists.
    func existingKey() throws -> SymmetricKey?
    /// Generate and store a new key.
    func createKey() throws -> SymmetricKey
    /// Destroy the stored key. Succeeds when there is no key.
    func deleteKey() throws
}

/// The production key source: one key in the login Keychain.
public struct KeychainVaultKeys: VaultKeySource {
    public init() {}

    public func existingKey() throws -> SymmetricKey? {
        try Credentials.existingEncryptionKey()
    }

    public func createKey() throws -> SymmetricKey {
        try Credentials.createEncryptionKey()
    }

    public func deleteKey() throws {
        try Credentials.deleteEncryptionKey()
    }
}

/// Saved answers, plus the number of records that could not be decrypted or decoded.
public struct SessionHistory: Sendable {
    public let entries: [SessionEntry]
    public let unreadableCount: Int
    /// More readable answers are saved than `entries` holds: the older ones past `Vault.historyLimit` (STO-10).
    public let hasOlderEntries: Bool
}

public actor Vault {
    private let db: OpaquePointer
    private let key: SymmetricKey
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    /// The vault format this code writes and reads (STO-5): the number of steps in `formatUpgrades`.
    /// It is stored in the database header as SQLite's `user_version`. Every vault written before
    /// formats were versioned has 0.
    static var formatVersion: Int {
        formatUpgrades.count
    }

    /// The SQL that upgrades a vault from format `n` to format `n + 1` is at index `n`. To change the
    /// stored format, append a step. Never edit or remove a step: vaults on disk have already run it.
    static let formatUpgrades = [
        // 0 → 1: the schema of every vault written before versioning. On such a vault both statements
        // find what they would create and change nothing, so its records stay byte for byte the same.
        """
        CREATE TABLE IF NOT EXISTS records (id TEXT PRIMARY KEY, day REAL NOT NULL, body BLOB NOT NULL);
        CREATE INDEX IF NOT EXISTS records_day ON records(day);
        """
    ]

    /// `~/Library/Application Support/dev.vineetbhatt.nexusai/sessions.sqlite`.
    public static func defaultURL() throws -> URL {
        let directory = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                   appropriateFor: nil, create: true)
            .appendingPathComponent("dev.vineetbhatt.nexusai", isDirectory: true)
        try prepareDirectory(at: directory)
        return directory.appendingPathComponent("sessions.sqlite")
    }

    /// Create the vault folder if needed, make it private to its owner, and exclude it from
    /// Time Machine so that future backups do not copy the database.
    ///
    /// A new folder is created with mode 0700. An existing folder loses any group and other
    /// access, so one made with wider modes, as by an older version, becomes 0700 (STO-12).
    /// Owner access is never added: a folder its owner made read-only stays read-only. Both
    /// the mode change and the exclusion are best effort: a folder that cannot be changed
    /// must not block opening or erasing the vault. The database is encrypted either way;
    /// the modes are defence in depth. A folder path that is a symlink is left as it is.
    ///
    /// Backups and snapshots made before the exclusion still hold the database, and the
    /// key lives in the login keychain, which is backed up too. Erasing therefore does not
    /// make those older copies unreadable to someone with the backup and the login password
    /// of that time. Keeping the key out of backups needs the data-protection keychain (STO-2).
    static func prepareDirectory(at directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                               attributes: [.posixPermissions: 0o700])
        restrictToOwner(directory.path, type: S_IFDIR)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var folder = directory
        try? folder.setResourceValues(values)
    }

    /// Remove group and other access from the database file at `url` and from SQLite's
    /// journal files next to it (STO-12), found as `removeStore(at:)` finds them: at the
    /// path and, when it is a symlink, beside the file it points to. Only regular files are
    /// changed, and owner access is never added, so a write-protected vault stays
    /// write-protected. Best effort, as in `prepareDirectory(at:)`.
    ///
    /// SQLite creates its journal files with the mode of the database file, so journals made
    /// after this are private too. The files are changed by path and never opened: closing a
    /// descriptor of the database file would drop every POSIX lock this process holds on it,
    /// including the locks of a vault already open.
    static func restrictStoreToOwner(at url: URL) {
        var seen: Set<String> = []
        for base in [url.path, url.resolvingSymlinksInPath().path] {
            for suffix in ["", "-journal", "-wal", "-shm"] {
                let path = base + suffix
                guard seen.insert(path).inserted else {
                    continue
                }
                restrictToOwner(path, type: S_IFREG)
            }
        }
    }

    /// Clear the group and other permission bits, and any set-ID or sticky bit, of the item at
    /// `path` when it is of `type` (`S_IFREG` or `S_IFDIR`), without following a symlink.
    /// Anything else, a missing item, or a failure leaves it unchanged.
    private static func restrictToOwner(_ path: String, type: mode_t) {
        var info = stat()
        guard lstat(path, &info) == 0, info.st_mode & S_IFMT == type else {
            return
        }
        let ownerOnly = info.st_mode & 0o700
        guard info.st_mode & 0o7777 != ownerOnly else {
            return
        }
        _ = fchmodat(AT_FDCWD, path, ownerOnly, AT_SYMLINK_NOFOLLOW)
    }

    /// Erase the vault at `url` from this Mac. The key is destroyed first, then the database
    /// and journal files are deleted, so a copy of the database elsewhere on this Mac can no
    /// longer be decrypted with the key the app holds. See `prepareDirectory(at:)` for what
    /// this does not cover in backups.
    ///
    /// If the key cannot be destroyed, nothing is deleted and that error is thrown. If the
    /// files cannot be deleted afterwards, `StorageError.eraseIncomplete` is thrown; what
    /// remains can no longer be decrypted on this Mac.
    public static func erase(at url: URL, keys: VaultKeySource) throws {
        try keys.deleteKey()
        do {
            try removeStore(at: url)
        } catch {
            throw StorageError.eraseIncomplete(error.localizedDescription)
        }
    }

    public static func openDefault() throws -> Vault {
        try open(at: defaultURL(), keys: KeychainVaultKeys())
    }

    /// Open the vault at `url` with its existing key. A new key is created only when the
    /// vault has no records, because a new key cannot read records sealed with the old one.
    /// Throws `StorageError.vaultKeyMissing` instead of replacing a lost key, and
    /// `StorageError.unsupportedVaultFormat` for a vault in a format this code cannot read,
    /// without changing that vault or creating a key for it.
    public static func open(at url: URL, keys: VaultKeySource) throws -> Vault {
        if let key = try keys.existingKey() {
            return try Vault(url: url, key: key)
        }
        let records = try recordCount(at: url)
        guard records == 0 else {
            throw StorageError.vaultKeyMissing(records: records)
        }
        return try Vault(url: url, key: keys.createKey())
    }

    /// The number of stored records, read without the key. Zero only when the file
    /// definitely does not exist, or has no records table yet. Anything that prevents
    /// checking (an unreadable folder, a symlink to an unmounted disk, a locked file) throws,
    /// so that no new key is created for records that might exist. A vault in a format this
    /// code cannot read throws `StorageError.unsupportedVaultFormat` for the same reason: its
    /// records might be kept where this code does not look.
    static func recordCount(at url: URL) throws -> Int {
        var status = stat()
        if lstat(url.path, &status) != 0 {
            let code = errno
            guard code == ENOENT else {
                throw StorageError.database(String(cString: strerror(code)))
            }
            return 0
        }
        var handle: OpaquePointer?
        defer { sqlite3_close(handle) }
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let handle else {
            throw StorageError.database("Could not open file.")
        }
        sqlite3_busy_timeout(handle, 3500)
        _ = try checkedFormat(of: handle, supported: formatVersion)
        func count(_ sql: String) throws -> Int {
            var statement: OpaquePointer?
            defer { sqlite3_finalize(statement) }
            guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK,
                  sqlite3_step(statement) == SQLITE_ROW else {
                throw StorageError.database(String(cString: sqlite3_errmsg(handle)))
            }
            return Int(sqlite3_column_int64(statement, 0))
        }
        guard try count("SELECT COUNT(*) FROM sqlite_master WHERE type='table' AND name='records'") > 0 else {
            return 0
        }
        return try count("SELECT COUNT(*) FROM records")
    }

    /// Delete the database file together with SQLite's journal files. Called by
    /// `erase(at:keys:)` after the key is destroyed. When the path is a symlink, the files
    /// it points to are deleted as well as the link, because SQLite keeps its journal next
    /// to the real file.
    ///
    /// Only regular files and symlinks are deleted, never a folder: if any candidate is
    /// something else, nothing is deleted and an error is thrown.
    public static func removeStore(at url: URL) throws {
        var paths: [String] = []
        for base in [url.path, url.resolvingSymlinksInPath().path] {
            for suffix in ["-journal", "-wal", "-shm", ""] {
                let path = base + suffix
                if paths.contains(path) {
                    continue
                }
                var info = stat()
                if lstat(path, &info) != 0 {
                    let code = errno
                    if code == ENOENT {
                        continue
                    }
                    throw StorageError.database("Could not check \(path): \(String(cString: strerror(code)))")
                }
                let type = info.st_mode & S_IFMT
                guard type == S_IFREG || type == S_IFLNK else {
                    throw StorageError.database("Refusing to delete \(path) because it is not a file.")
                }
                paths.append(path)
            }
        }
        for path in paths where unlink(path) != 0 {
            let code = errno
            if code != ENOENT {
                throw StorageError.database("Could not delete \(path): \(String(cString: strerror(code)))")
            }
        }
    }

    /// Open or create the vault at `url`. A new vault is created at `formatVersion`; an older
    /// one is upgraded in place (see `upgradeFormat(of:upgrades:)`); one this code cannot read
    /// throws `StorageError.unsupportedVaultFormat` and is not changed.
    public init(url: URL, key: SymmetricKey) throws {
        try self.init(url: url, key: key, upgrades: Vault.formatUpgrades)
    }

    /// Open with the upgrade steps `upgrades` instead of `formatUpgrades`, so that tests can
    /// check upgrades this code does not have yet.
    init(url: URL, key: SymmetricKey, upgrades: [String]) throws {
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        guard sqlite3_open_v2(url.path, &handle, flags, nil) == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw StorageError.database("Could not open file.")
        }
        db = handle
        self.key = key
        // SQLite has created a new file by now, with its default mode (0644 less the umask), and
        // has written nothing to it yet (STO-12).
        Self.restrictStoreToOwner(at: url)
        sqlite3_busy_timeout(handle, 3500)
        // A setting of this connection: it writes nothing to the file.
        try Self.execute("PRAGMA secure_delete=ON", on: handle)
        try Self.upgradeFormat(of: handle, upgrades: upgrades)
    }
    deinit { sqlite3_close(db) }

    /// The format version in the database header. Throws `StorageError.unsupportedVaultFormat`
    /// when it is newer than `supported`, or negative, which no version of NEXUS AI writes.
    /// Reading it changes nothing in the file.
    static func checkedFormat(of handle: OpaquePointer, supported: Int) throws -> Int {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(handle, "PRAGMA user_version", -1, &statement, nil) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW else {
            throw StorageError.database(String(cString: sqlite3_errmsg(handle)))
        }
        let found = Int(sqlite3_column_int64(statement, 0))
        guard found >= 0 && found <= supported else {
            throw StorageError.unsupportedVaultFormat(found: found, supported: supported)
        }
        return found
    }

    /// Bring the vault up to format `upgrades.count`.
    ///
    /// A vault already at that format is only read. Otherwise the missing steps and the new
    /// version are written in one transaction, so a failed upgrade leaves the file as it was.
    /// The version is read again inside the transaction, because another connection may have
    /// upgraded the vault since it was first read.
    ///
    /// A write-protected vault that needs an upgrade is refused with a message that says so, and is
    /// not changed: it cannot be upgraded, and this code reads only the format it writes. A
    /// write-protected vault at that format opens as before.
    private static func upgradeFormat(of handle: OpaquePointer, upgrades: [String]) throws {
        let target = upgrades.count
        let found = try checkedFormat(of: handle, supported: target)
        guard found < target else {
            return
        }
        guard sqlite3_db_readonly(handle, "main") != 1 else {
            throw StorageError.database(writeProtectedMessage(found: found, target: target))
        }
        try execute("BEGIN IMMEDIATE", on: handle)
        do {
            let current = try checkedFormat(of: handle, supported: target)
            if current < target {
                for step in upgrades[current...] {
                    try execute(step, on: handle)
                }
                try execute("PRAGMA user_version = \(target)", on: handle)
            }
            try execute("COMMIT", on: handle)
        } catch {
            sqlite3_exec(handle, "ROLLBACK", nil, nil, nil)
            throw error
        }
    }

    /// Why a write-protected vault in an older format was not opened.
    static func writeProtectedMessage(found: Int, target: Int) -> String {
        "The saved history uses vault format \(found) and must be upgraded to format \(target), but its "
            + "file is write-protected. Nothing was changed. Allow writing to the file, then open NEXUS AI again."
    }

    private static func execute(_ sql: String, on handle: OpaquePointer) throws {
        guard sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK else {
            throw StorageError.database(String(cString: sqlite3_errmsg(handle)))
        }
    }

    private func statement<T>(_ sql: String, _ operation: (OpaquePointer) throws -> T) throws -> T {
        var raw: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &raw, nil) == SQLITE_OK, let raw else { throw error() }
        defer { sqlite3_finalize(raw) }
        return try operation(raw)
    }
    private func error() -> StorageError { .database(String(cString: sqlite3_errmsg(db))) }
    private func run(_ stmt: OpaquePointer) throws {
        guard sqlite3_step(stmt) == SQLITE_DONE else { throw error() }
    }
    private func put(_ plain: Data, id: String, date: Date) throws {
        let sealed = try AES.GCM.seal(plain, using: key, authenticating: Data(id.utf8))
        guard let data = sealed.combined else { throw StorageError.invalidRecord }
        try statement("INSERT OR REPLACE INTO records(id,day,body) VALUES(?,?,?)") { stmt in
            sqlite3_bind_text(stmt, 1, id, -1, Self.transient)
            sqlite3_bind_double(stmt, 2, date.timeIntervalSince1970)
            _ = data.withUnsafeBytes { sqlite3_bind_blob(stmt, 3, $0.baseAddress, Int32($0.count), Self.transient) }
            try run(stmt)
        }
    }
    /// Decrypted bodies of the matching rows, and how many rows failed to decrypt.
    /// An unreadable row is counted and skipped, so it cannot hide the others.
    private func rows(_ sql: String, id: String? = nil) throws -> (bodies: [Data], unreadable: Int) {
        try statement(sql) { stmt in
            if let id { sqlite3_bind_text(stmt, 1, id, -1, Self.transient) }
            var bodies = [Data]()
            var unreadable = 0
            while true {
                switch sqlite3_step(stmt) {
                case SQLITE_ROW:
                    if let body = decrypt(stmt) {
                        bodies.append(body)
                    } else {
                        unreadable += 1
                    }
                case SQLITE_DONE:
                    return (bodies, unreadable)
                default:
                    throw error()
                }
            }
        }
    }

    /// The current row's body, or nil when it is missing or fails authentication.
    ///
    /// The additional data is every stored byte of the row's id (column 0). A row whose id is not text, or holds a
    /// NUL byte, is unreadable (VAULT-ID). Someone who can write the file but has no key could otherwise store the
    /// id as a BLOB with the same bytes, or append a NUL byte and more to it: read as a C string, up to its first
    /// NUL, the id was the old one again, so the record opened and was shown, while a delete by that id matched
    /// no row.
    private func decrypt(_ stmt: OpaquePointer) -> Data? {
        // The type is read before any other column call, which could convert the value.
        guard sqlite3_column_type(stmt, 0) == SQLITE_TEXT, let name = sqlite3_column_text(stmt, 0) else {
            return nil
        }
        let id = Data(bytes: name, count: Int(sqlite3_column_bytes(stmt, 0)))
        guard !id.contains(0), let body = blob(of: stmt, column: 1) else {
            return nil
        }
        return unseal(body, authenticating: id)
    }

    /// The bytes in `column` of the current row, or nil when there are none.
    private func blob(of stmt: OpaquePointer, column: Int32) -> Data? {
        guard let pointer = sqlite3_column_blob(stmt, column) else {
            return nil
        }
        return Data(bytes: pointer, count: Int(sqlite3_column_bytes(stmt, column)))
    }

    /// `sealed` opened with the vault key and `id` as additional data, or nil when it fails authentication.
    private func unseal(_ sealed: Data, authenticating id: Data) -> Data? {
        guard let box = try? AES.GCM.SealedBox(combined: sealed) else {
            return nil
        }
        return try? AES.GCM.open(box, using: key, authenticating: id)
    }

    /// Delete the one record whose id is `id`, which the user asked to delete, and never do nothing silently.
    ///
    /// When no row was removed, the record is either gone already, which is not an error, or still in the file,
    /// out of the delete's reach: under a changed id (a BLOB, a NUL byte and more appended, none, or another text),
    /// or kept by the file itself, as a trigger can. A row still holds it when its body authenticates with `id` as
    /// additional data, whatever the row's id is now: only a record sealed for `id` does. Then this throws
    /// `StorageError.recordNotDeleted`, naming `record`. The body is opened only for that check and not kept
    /// (VAULT-ID).
    private func deleteRecord(id: String, record: String) throws {
        let removed = try statement("DELETE FROM records WHERE id=?") { stmt in
            sqlite3_bind_text(stmt, 1, id, -1, Self.transient)
            try run(stmt)
            return sqlite3_changes(db)
        }
        guard removed == 0 else {
            return
        }
        if try holdsRecord(sealedFor: id) {
            throw StorageError.recordNotDeleted(record)
        }
    }

    /// True when the body of any row, whatever its id, authenticates with `id` as additional data.
    private func holdsRecord(sealedFor id: String) throws -> Bool {
        let expected = Data(id.utf8)
        return try statement("SELECT body FROM records") { stmt in
            while true {
                switch sqlite3_step(stmt) {
                case SQLITE_ROW:
                    if let body = blob(of: stmt, column: 0), unseal(body, authenticating: expected) != nil {
                        return true
                    }
                case SQLITE_DONE:
                    return false
                default:
                    throw error()
                }
            }
        }
    }

    /// The rows that are saved answers: every row but the profile and the job description. A row with no id is
    /// one of them, so that it is counted as unreadable and expires, where `id NOT IN (…)` alone, which is NULL for
    /// a NULL id, would leave it out silently (VAULT-ID).
    private static let answerRows = "(id IS NULL OR id NOT IN ('profile','jobDescription'))"

    public func save(_ entry: SessionEntry) throws {
        try put(JSONEncoder().encode(entry), id: entry.id.uuidString, date: entry.date)
    }

    /// The most saved answers `sessions()` returns. The History page says so when more are saved (STO-10).
    public static let historyLimit = 500

    /// Up to `historyLimit` (500) saved answers, newest first. Records that cannot be decrypted or decoded
    /// are skipped and counted in `unreadableCount`. The limit applies to readable entries,
    /// so unreadable records cannot crowd them out; retention bounds the table's size. `hasOlderEntries` says
    /// whether a readable answer was left out by the limit, so exactly 500 saved answers are told apart from more.
    public func sessions() throws -> SessionHistory {
        let sql = "SELECT id,body FROM records WHERE \(Self.answerRows) ORDER BY day DESC"
        let (bodies, unreadable) = try rows(sql)
        var entries: [SessionEntry] = []
        var undecodable = 0
        var older = false
        for body in bodies {
            if let entry = try? JSONDecoder().decode(SessionEntry.self, from: body) {
                if entries.count < Self.historyLimit {
                    entries.append(entry)
                } else {
                    older = true
                }
            } else {
                undecodable += 1
            }
        }
        return SessionHistory(entries: entries, unreadableCount: unreadable + undecodable, hasOlderEntries: older)
    }

    public func saveProfile(_ text: String) throws {
        guard text.utf8.count <= 128_000 else { throw StorageError.database("Profile exceeds 128 KB.") }
        try put(Data(text.utf8), id: "profile", date: Date())
    }

    /// The saved profile, or an empty string when none is saved. Throws
    /// `StorageError.invalidRecord` when a profile exists but cannot be decrypted.
    /// Only a row whose id is exactly the text `profile` is read. One whose id was changed in the file is never read
    /// as the profile; it is counted with the unreadable answers, and expires with them (VAULT-ID).
    public func profile() throws -> String {
        let (bodies, unreadable) = try rows("SELECT id,body FROM records WHERE id=?", id: "profile")
        guard unreadable == 0 else { throw StorageError.invalidRecord }
        return String(decoding: bodies.first ?? Data(), as: UTF8.self)
    }

    /// The saved job description's record id. Like the profile's, it is not a saved answer: it is not listed
    /// with them and does not expire.
    static let jobDescriptionID = "jobDescription"

    /// Saves the job description (job-description context), or deletes the saved one when `text` is empty.
    ///
    /// Clearing when none is saved is not an error, as before. Clearing one that is still in the file under a
    /// changed id throws `StorageError.recordNotDeleted` (VAULT-ID): the user asked for it to be deleted, and it
    /// was not. Such a record is never read as the job description; it is counted with the unreadable answers.
    public func saveJobDescription(_ text: String) throws {
        guard text.utf8.count <= 64_000 else { throw StorageError.database("Job description exceeds 64 KB.") }
        guard !text.isEmpty else {
            try deleteRecord(id: Self.jobDescriptionID, record: "saved job description")
            return
        }
        try put(Data(text.utf8), id: Self.jobDescriptionID, date: Date())
    }

    /// The saved job description, or an empty string when none is saved. Throws
    /// `StorageError.invalidRecord` when one exists but cannot be decrypted.
    public func jobDescription() throws -> String {
        let (bodies, unreadable) = try rows("SELECT id,body FROM records WHERE id=?", id: Self.jobDescriptionID)
        guard unreadable == 0 else { throw StorageError.invalidRecord }
        return String(decoding: bodies.first ?? Data(), as: UTF8.self)
    }

    /// Delete the saved answer `id`, as the user asked. Deleting one that is already gone (deleted before, or
    /// expired since the list was loaded) is not an error, as before. One still in the file under a changed id, or
    /// kept there by the file, throws `StorageError.recordNotDeleted` (VAULT-ID), so a delete never silently does
    /// nothing.
    public func delete(_ id: UUID) throws {
        try deleteRecord(id: id.uuidString, record: "saved answer")
    }

    /// Delete the saved answers dated before `date`. Finding none is the usual case, so the count is not checked.
    public func expire(before date: Date) throws {
        try statement("DELETE FROM records WHERE \(Self.answerRows) AND day < ?") { stmt in
            sqlite3_bind_double(stmt, 1, date.timeIntervalSince1970)
            try run(stmt)
        }
    }
    /// Delete every row. This is not a permanent erase: copies of the database elsewhere
    /// stay readable while the key exists. Use `Vault.erase(at:keys:)` to erase.
    public func clear() throws { try statement("DELETE FROM records") { try run($0) } }
}
