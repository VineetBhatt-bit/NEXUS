// Copyright (c) 2026 Vineet Bhatt
import CryptoKit
import Foundation
import XCTest
@testable import NexusStorage

final class VaultTests: XCTestCase {
    func testAuthenticatedPersistenceRetentionAndDeletion() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let key = SymmetricKey(size: .bits256)
        let vault = try Vault(url: url, key: key)
        let entry = SessionEntry(mode: "Mock", question: "confidential fixture", answer: "synthetic reply",
                                 model: "unit", firstTokenMS: 9, elapsedMS: 20)
        try await vault.save(entry)
        try await vault.saveProfile("verified profile text")
        let disk = try Data(contentsOf: url)
        XCTAssertNil(disk.range(of: Data(entry.question.utf8)))
        XCTAssertNil(disk.range(of: Data("verified profile text".utf8)))
        let reopened = try Vault(url: url, key: key)
        let history = try await reopened.sessions()
        XCTAssertEqual(history.first?.id, entry.id)
        let wrong = try Vault(url: url, key: SymmetricKey(size: .bits256))
        do { _ = try await wrong.sessions(); XCTFail("Incorrect key accepted") } catch {}
        try await reopened.expire(before: .distantFuture)
        let remaining = try await vault.sessions()
        let profile = try await vault.profile()
        XCTAssertTrue(remaining.isEmpty)
        XCTAssertEqual(profile, "verified profile text")
        try await vault.save(entry)
        try await vault.delete(entry.id)
        try await vault.clear()
        let empty = try await vault.profile()
        XCTAssertEqual(empty, "")
    }
}
