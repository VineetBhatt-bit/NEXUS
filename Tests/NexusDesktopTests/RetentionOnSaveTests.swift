// Copyright (c) 2026 Vineet Bhatt
//
// STO-9: retention is applied when an answer is saved, not only when the history reloads, and it never
// deletes more than the retention setting says. Mocked: a temporary vault with an in-memory key and a
// private UserDefaults suite (see TestDoubles.swift). The vault itself is real: Vault, SQLite and AES-GCM.
import NexusStorage
import XCTest
@testable import NexusDesktop

@MainActor
final class RetentionOnSaveTests: WorkspaceTestCase {
    private let day: TimeInterval = 86_400

    /// Writes `entries`, and the profile, straight to the vault, as earlier sessions left them.
    private func seed(_ entries: [SessionEntry], profile: String = "") async throws {
        let vault = try Vault.open(at: service.url, keys: service.keys)
        for entry in entries {
            try await vault.save(entry)
        }
        if !profile.isEmpty {
            try await vault.saveProfile(profile)
        }
    }

    /// The saved answers' questions, read straight from the vault, without applying retention.
    private func storedQuestions() async throws -> Set<String> {
        let vault = try Vault.open(at: service.url, keys: service.keys)
        return Set(try await vault.sessions().entries.map(\.question))
    }

    private func saving(retention: Int) -> SavedData {
        let saved = makeSaved()
        saved.consentToSave = true
        saved.retention = retention
        return saved
    }

    /// Regression (STO-9): only a reload applied retention, so while the app stayed open an answer older
    /// than the setting stayed saved and listed after each new save.
    func testSavingAnAnswerDeletesAnswersOlderThanTheRetentionSetting() async throws {
        let now = Date()
        try await seed([entry("eight days old", date: now - 8 * day), entry("six days old", date: now - 6 * day)])
        let saved = saving(retention: 7)

        try await saved.saveAnswer(entry("new"), stillWanted: { true })

        XCTAssertEqual(Set(saved.history.map(\.question)), ["new", "six days old"])
        let stored = try await storedQuestions()
        XCTAssertEqual(stored, ["new", "six days old"], "The old answer is gone from the vault")
    }

    func testItDeletesNothingRetentionWouldKeep() async throws {
        let now = Date()
        // A minute inside the setting is kept, as a reload keeps it.
        let edge = entry("a minute inside seven days", date: now - 7 * day + 60)
        try await seed([edge, entry("eight days old", date: now - 8 * day)], profile: "Profile facts")
        let saved = saving(retention: 30)

        try await saved.saveAnswer(entry("new"), stillWanted: { true })

        XCTAssertEqual(Set(saved.history.map(\.question)), ["new", "a minute inside seven days", "eight days old"],
                       "Thirty days keeps all three")
        saved.retention = 7
        try await saved.saveAnswer(entry("newer"), stillWanted: { true })
        XCTAssertEqual(Set(saved.history.map(\.question)), ["new", "newer", "a minute inside seven days"])
        let store = try await saved.database()
        let profile = try await store.profile()
        XCTAssertEqual(profile, "Profile facts", "Retention never deletes the profile")

        // A reload applies the same cutoff, so it finds nothing more to delete.
        await saved.reload()
        XCTAssertEqual(Set(saved.history.map(\.question)), ["new", "newer", "a minute inside seven days"])
    }

    func testWithSavingOffNothingIsDeleted() async throws {
        try await seed([entry("eight days old", date: Date() - 8 * day)])
        let saved = makeSaved()
        saved.consentToSave = false
        saved.retention = 7

        try await saved.saveAnswer(entry("new"), stillWanted: { true })

        XCTAssertFalse(saved.isOpen, "Control: with saving off the vault is not even opened")
        let stored = try await storedQuestions()
        XCTAssertEqual(stored, ["eight days old"])
    }

    /// Mocked flow: a completed answer on a workspace saves through the same path.
    func testACompletedAnswerOnTheWorkspaceAppliesRetention() async throws {
        try await seed([entry("eight days old", date: Date() - 8 * day)])
        let workspace = makeWorkspace()
        workspace.consentToSave = true
        workspace.retention = 7

        workspace.ask("What is a heap?", as: .technical, page: .coding)
        await finish(workspace)

        XCTAssertEqual(workspace.history.map(\.question), ["What is a heap?"])
        let stored = try await storedQuestions()
        XCTAssertEqual(stored, ["What is a heap?"])
    }
}
