// Copyright (c) 2026 Vineet Bhatt
//
// STO-9: retention is applied when an answer is saved, not only when the history reloads, and it never
// deletes more than the retention setting says. A retention failure never loses the answer just saved
// (desktopfixes review F3). Mocked: a temporary vault with an in-memory key and a private UserDefaults suite
// (see TestDoubles.swift). The vault itself is real: Vault, SQLite and AES-GCM. The retention failure is real
// too: a trigger added to the test's own vault file makes SQLite refuse every DELETE, so `Vault.expire` throws.
import NexusStorage
import SQLite3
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

    /// Makes the test's vault file refuse every DELETE, through a second SQLite connection, so retention
    /// (`Vault.expire`) fails while saving still works. The vault itself is opened later, as the app opens it.
    private func refuseDeletes() throws {
        var handle: OpaquePointer?
        defer {
            sqlite3_close(handle)
        }
        guard sqlite3_open_v2(service.url.path, &handle, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else {
            throw StorageError.database("The test vault could not be opened a second time.")
        }
        let sql = "CREATE TRIGGER refuse_deletes BEFORE DELETE ON records "
            + "BEGIN SELECT RAISE(ABORT, 'fixture: deleting is refused'); END"
        XCTAssertEqual(sqlite3_exec(handle, sql, nil, nil, nil), SQLITE_OK,
                       String(cString: sqlite3_errmsg(handle)))
    }

    /// Regression (desktopfixes review F3): retention ran before the save in the same step, so when it failed the
    /// completed answer was not saved either. Now the answer is saved first and the older one is only kept.
    func testAnAnswerIsSavedWhenRetentionCannotDeleteOlderOnes() async throws {
        try await seed([entry("eight days old", date: Date() - 8 * day)])
        try refuseDeletes()
        let saved = saving(retention: 7)

        try await saved.saveAnswer(entry("new"), stillWanted: { true })

        XCTAssertEqual(Set(saved.history.map(\.question)), ["new", "eight days old"])
        let stored = try await storedQuestions()
        XCTAssertEqual(stored, ["new", "eight days old"], "The answer is saved; the old one could not be deleted")
    }

    func testTheRetentionFailureIsReportedAsSuch() async throws {
        try await seed([entry("eight days old", date: Date() - 8 * day)])
        try refuseDeletes()
        let saved = saving(retention: 7)
        let problem = try await saved.saveAnswer(entry("new"), stillWanted: { true })
        XCTAssertEqual(problem, "Answer saved, but answers older than the retention setting could not be deleted. "
                       + "Local database: fixture: deleting is refused")
        let fine = try await saving(retention: 30).saveAnswer(entry("newer"), stillWanted: { true })
        XCTAssertNil(fine, "Control: nothing to delete, so nothing failed")
    }

    /// Mocked flow (fake engine): the status line says the answer was saved and retention failed, not that the
    /// answer was not saved.
    func testACompletedAnswerOnTheWorkspaceIsSavedWhenRetentionFails() async throws {
        try await seed([entry("eight days old", date: Date() - 8 * day)])
        try refuseDeletes()
        let workspace = makeWorkspace()
        workspace.consentToSave = true
        workspace.retention = 7

        workspace.ask("What is a heap?", as: .technical, page: .coding)
        await finish(workspace)

        XCTAssertEqual(workspace.message, "Answer saved, but answers older than the retention setting could not be "
                       + "deleted. Local database: fixture: deleting is refused")
        XCTAssertEqual(workspace.failures, 0, "A storage problem is not a failed request")
        let stored = try await storedQuestions()
        XCTAssertEqual(stored, ["What is a heap?", "eight days old"])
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
