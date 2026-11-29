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

public actor Vault {
    private let db: OpaquePointer
    private let key: SymmetricKey
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    public static func openDefault() throws -> Vault {
        let directory = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                   appropriateFor: nil, create: true)
            .appendingPathComponent("dev.vineetbhatt.nexusai", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                               attributes: [.posixPermissions: 0o700])
        return try Vault(url: directory.appendingPathComponent("sessions.sqlite"), key: Credentials.encryptionKey())
    }
    public init(url: URL, key: SymmetricKey) throws {
        var handle: OpaquePointer?
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK,
              let handle else {
            sqlite3_close(handle)
            throw StorageError.database("Could not open file.")
        }
        db = handle
        self.key = key
        sqlite3_busy_timeout(handle, 3500)
        let sql = """
        PRAGMA secure_delete=ON;
        CREATE TABLE IF NOT EXISTS records (id TEXT PRIMARY KEY, day REAL NOT NULL, body BLOB NOT NULL);
        CREATE INDEX IF NOT EXISTS records_day ON records(day);
        """
        guard sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK else {
            throw StorageError.database(String(cString: sqlite3_errmsg(handle)))
        }
    }
    deinit { sqlite3_close(db) }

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
    private func rows(_ sql: String, id: String? = nil) throws -> [Data] {
        try statement(sql) { stmt in
            if let id { sqlite3_bind_text(stmt, 1, id, -1, Self.transient) }
            var result = [Data]()
            while true {
                switch sqlite3_step(stmt) {
                case SQLITE_ROW:
                    guard let name = sqlite3_column_text(stmt, 0), let ptr = sqlite3_column_blob(stmt, 1) else { throw StorageError.invalidRecord }
                    let blob = Data(bytes: ptr, count: Int(sqlite3_column_bytes(stmt, 1)))
                    result.append(try AES.GCM.open(AES.GCM.SealedBox(combined: blob), using: key,
                                                   authenticating: Data(String(cString: name).utf8)))
                case SQLITE_DONE: return result
                default: throw error()
                }
            }
        }
    }
    public func save(_ entry: SessionEntry) throws {
        try put(JSONEncoder().encode(entry), id: entry.id.uuidString, date: entry.date)
    }
    public func sessions() throws -> [SessionEntry] {
        try rows("SELECT id,body FROM records WHERE id!='profile' ORDER BY day DESC LIMIT 500").map {
            try JSONDecoder().decode(SessionEntry.self, from: $0)
        }
    }
    public func saveProfile(_ text: String) throws {
        guard text.utf8.count <= 128_000 else { throw StorageError.database("Profile exceeds 128 KB.") }
        try put(Data(text.utf8), id: "profile", date: Date())
    }
    public func profile() throws -> String {
        let data = try rows("SELECT id,body FROM records WHERE id=?", id: "profile").first ?? Data()
        return String(decoding: data, as: UTF8.self)
    }
    public func delete(_ id: UUID) throws {
        try statement("DELETE FROM records WHERE id=?") { stmt in
            sqlite3_bind_text(stmt, 1, id.uuidString, -1, Self.transient)
            try run(stmt)
        }
    }
    public func expire(before date: Date) throws {
        try statement("DELETE FROM records WHERE id!='profile' AND day < ?") { stmt in
            sqlite3_bind_double(stmt, 1, date.timeIntervalSince1970)
            try run(stmt)
        }
    }
    public func clear() throws { try statement("DELETE FROM records") { try run($0) } }
}
