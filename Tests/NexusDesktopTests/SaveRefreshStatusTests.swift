// Copyright (c) 2026 Vineet Bhatt
//
// SAVE-REFRESH-STATUS: when the answer is saved but reading the history back fails, the status line says the
// answer was saved and only the Session history list could not be refreshed. It used to say "Answer shown but
// not saved." though the answer was in the vault. Mocked: the failures are injected by `RefreshFailingService`
// below, over a temporary vault with an in-memory key and a private UserDefaults suite (see TestDoubles.swift),
// and the workspace tests use the fake engine. The vault the answer is written to is real: Vault, SQLite and
// AES-GCM. Nothing here is seen on screen.
import NexusStorage
import XCTest
@testable import NexusDesktop

/// The test's real vault, whose history read fails once an answer has been saved through it. `failSave` makes
/// the save fail instead, and `failExpire` makes retention fail too. Reads before any save succeed, as the
/// workspace's first load needs.
private actor RefreshFailingStore: SessionStore {
    private let vault: Vault
    private let failSave: Bool
    private let failExpire: Bool
    private var saved = false

    init(vault: Vault, failSave: Bool, failExpire: Bool) {
        self.vault = vault
        self.failSave = failSave
        self.failExpire = failExpire
    }

    func save(_ entry: SessionEntry) async throws {
        if failSave {
            throw StorageError.database("fixture: saving fails")
        }
        try await vault.save(entry)
        saved = true
    }

    func sessions() async throws -> SessionHistory {
        if saved {
            throw StorageError.database("fixture: reading the history fails")
        }
        return try await vault.sessions()
    }

    func saveProfile(_ text: String) async throws {
        try await vault.saveProfile(text)
    }

    func profile() async throws -> String {
        try await vault.profile()
    }

    func delete(_ id: UUID) async throws {
        try await vault.delete(id)
    }

    func expire(before date: Date) async throws {
        if failExpire {
            throw StorageError.database("fixture: deleting is refused")
        }
        try await vault.expire(before: date)
    }

    func saveJobDescription(_ text: String) async throws {
        try await vault.saveJobDescription(text)
    }

    func jobDescription() async throws -> String {
        try await vault.jobDescription()
    }
}

/// Opens the test's vault through `RefreshFailingStore`. Erasing and the key's state go to `inner`.
private struct RefreshFailingService: VaultService {
    let inner: TestVaultService
    var failSave = false
    var failExpire = false

    func open() throws -> any SessionStore {
        let vault = try Vault.open(at: inner.url, keys: inner.keys)
        return RefreshFailingStore(vault: vault, failSave: failSave, failExpire: failExpire)
    }

    func erase() throws {
        try inner.erase()
    }

    func keyIsAbsent() throws -> Bool {
        try inner.keyIsAbsent()
    }
}

@MainActor
final class SaveRefreshStatusTests: WorkspaceTestCase {
    private let refreshProblem = "Answer saved, but the Session history list could not be refreshed. "
        + "Local database: fixture: reading the history fails"

    /// The saved answers' questions, read straight from the vault.
    private func storedQuestions() async throws -> Set<String> {
        let vault = try Vault.open(at: service.url, keys: service.keys)
        return Set(try await vault.sessions().entries.map(\.question))
    }

    private func saving(through failing: RefreshFailingService) -> SavedData {
        let saved = SavedData(service: failing, defaults: defaults, report: { _ in })
        saved.consentToSave = true
        return saved
    }

    /// Regression (SAVE-REFRESH-STATUS): `saveAnswer` threw when the read after the save failed, as if the answer
    /// had not been saved. It returns the problem instead, and leaves the list as it was.
    func testAnAnswerWhoseListCannotBeRefreshedIsReportedAsSaved() async throws {
        let before = try Vault.open(at: service.url, keys: service.keys)
        try await before.save(entry("earlier"))
        let saved = saving(through: RefreshFailingService(inner: service))
        await saved.reload()
        XCTAssertEqual(saved.history.map(\.question), ["earlier"], "Control: reads work until a save")

        let problem = try await saved.saveAnswer(entry("new"), stillWanted: { true })

        XCTAssertEqual(problem, refreshProblem)
        XCTAssertEqual(saved.history.map(\.question), ["earlier"], "The list is left as it was, not emptied")
        let stored = try await storedQuestions()
        XCTAssertEqual(stored, ["earlier", "new"], "The answer is in the vault")
    }

    /// Mocked flow (fake engine): the status line said "Answer shown but not saved." for an answer in the vault.
    func testTheStatusLineSaysTheAnswerWasSaved() async throws {
        let workspace = makeWorkspace(vaultService: RefreshFailingService(inner: service))
        workspace.consentToSave = true

        workspace.ask("What is a heap?", as: .technical, page: .coding)
        await finish(workspace)

        XCTAssertFalse(workspace.message.hasPrefix("Answer shown but not saved."), workspace.message)
        XCTAssertEqual(workspace.message, refreshProblem)
        XCTAssertEqual(workspace.failures, 0, "A storage problem is not a failed request")
        let stored = try await storedQuestions()
        XCTAssertEqual(stored, ["What is a heap?"])
    }

    /// When retention fails as well, the status line says both, and still that the answer was saved.
    func testARetentionFailureAndARefreshFailureAreBothReported() async throws {
        let workspace = makeWorkspace(vaultService: RefreshFailingService(inner: service, failExpire: true))
        workspace.consentToSave = true

        workspace.ask("What is a heap?", as: .technical, page: .coding)
        await finish(workspace)

        XCTAssertEqual(workspace.message, "Answer saved, but answers older than the retention setting could not be "
                       + "deleted, and the Session history list could not be refreshed. Local database: fixture: "
                       + "deleting is refused")
        let stored = try await storedQuestions()
        XCTAssertEqual(stored, ["What is a heap?"])
    }

    /// Control: an answer that was not saved is still reported as not saved.
    func testAnAnswerThatWasNotSavedIsStillReportedAsNotSaved() async throws {
        let workspace = makeWorkspace(vaultService: RefreshFailingService(inner: service, failSave: true))
        workspace.consentToSave = true

        workspace.ask("What is a heap?", as: .technical, page: .coding)
        await finish(workspace)

        XCTAssertEqual(workspace.message, "Answer shown but not saved. Local database: fixture: saving fails")
        let stored = try await storedQuestions()
        XCTAssertEqual(stored, [])
    }
}
