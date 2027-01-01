// Copyright (c) 2026 Vineet Bhatt
import Foundation
import NexusIntelligence
import NexusStorage

/// The vault operations this model uses. `Vault` provides them; tests wrap a `Vault` so
/// that an operation can be held at a chosen point.
protocol SessionStore: AnyObject, Sendable {
    func save(_ entry: SessionEntry) async throws
    func sessions() async throws -> SessionHistory
    func saveProfile(_ text: String) async throws
    func profile() async throws -> String
    func delete(_ id: UUID) async throws
    func expire(before date: Date) async throws
    /// Saves the job description, or deletes the saved one when `text` is empty (job-description context).
    func saveJobDescription(_ text: String) async throws
    func jobDescription() async throws -> String
}

extension Vault: SessionStore {}

/// Opens and erases the encrypted vault. Production uses the default location and the
/// login keychain; tests use a temporary file and an in-memory key.
protocol VaultService: Sendable {
    func open() throws -> any SessionStore
    func erase() throws
    /// True when no vault key exists. Throws when the key's state cannot be checked.
    func keyIsAbsent() throws -> Bool
}

struct DefaultVaultService: VaultService {
    func open() throws -> any SessionStore {
        try Vault.openDefault()
    }

    func erase() throws {
        try Vault.erase(at: Vault.defaultURL(), keys: KeychainVaultKeys())
    }

    func keyIsAbsent() throws -> Bool {
        try KeychainVaultKeys().existingKey() == nil
    }
}

/// What an erase did.
enum EraseOutcome: Equatable {
    case erased
    /// The key turned up after the warning that led to the confirmation, so nothing was
    /// deleted.
    case keptBecauseKeyFound
}

/// Saved answers and the profile in the encrypted vault, and the state of that vault.
///
/// Messages for the status line go through `report`. Everything that touches files or the
/// Keychain goes through the injected `VaultService`, so this model can be unit-tested.
@MainActor
final class SavedData: ObservableObject {
    enum Keys {
        static let saveHistory = "saveHistory"
        static let retention = "retention"
        static let hasVault = "hasVault"
        static let eraseIncomplete = "eraseIncomplete"
    }

    @Published var history = [SessionEntry]()
    /// The vault holds more readable answers than `history` lists: older ones past `Vault.historyLimit`, which
    /// the History page and its search do not reach (STO-10). Set with `history` by a reload or a save.
    @Published var olderHistoryExists = false
    @Published var profile = ""
    /// The profile as last saved or loaded: what Live requests may attach.
    @Published var sessionProfile = ""
    /// The job description being edited (job-description context). Requests that include it attach this
    /// text, prepared by `JobDescription.prepared`, whether or not it is saved.
    @Published var jobDescription = ""
    /// The job description as last saved or loaded, or "" when the vault holds none.
    @Published private(set) var savedJobDescription = ""
    /// A save stopped because the saved profile cannot be decrypted. The view asks whether to
    /// replace it, and saves again with `replacingUnreadable` only if the user agrees (DESK-22).
    @Published var confirmingProfileReplacement = false
    @Published var consentToSave = false {
        didSet { defaults.set(consentToSave, forKey: Keys.saveHistory) }
    }
    @Published var retention = 7 {
        didSet { defaults.set(retention, forKey: Keys.retention) }
    }
    /// Saved history exists but its Keychain key is gone (STO-1). Saving is unavailable
    /// until the key is restored or the unreadable history is deleted.
    @Published var vaultKeyMissing = false
    /// An erase destroyed the key but could not delete every file. Persisted so the next
    /// launch does not suggest restoring a key that was destroyed on purpose.
    @Published var eraseIncomplete = false {
        didSet { defaults.set(eraseIncomplete, forKey: Keys.eraseIncomplete) }
    }

    private let service: VaultService
    private let defaults: UserDefaults
    private let report: @MainActor (String) -> Void
    private var vault: (any SessionStore)?
    private var opening: Task<any SessionStore, Error>?
    private var erasing = false
    /// Changed by every erase. Work that started before the change must not put anything
    /// from the old store on screen afterwards, or install its connection, because the
    /// store's files are deleted.
    private var storageGeneration = UUID()

    init(service: VaultService, defaults: UserDefaults, report: @escaping @MainActor (String) -> Void) {
        self.service = service
        self.defaults = defaults
        self.report = report
        // Set the stored values directly, so the `didSet` observers do not write the
        // values just read back to UserDefaults.
        _consentToSave = Published(initialValue: defaults.bool(forKey: Keys.saveHistory))
        _retention = Published(initialValue: defaults.object(forKey: Keys.retention) as? Int ?? 7)
        _eraseIncomplete = Published(initialValue: defaults.bool(forKey: Keys.eraseIncomplete))
    }

    /// A vault has been opened on this Mac before, so history may exist.
    var hasVault: Bool {
        defaults.bool(forKey: Keys.hasVault)
    }

    /// This model holds an open connection. For tests.
    var isOpen: Bool {
        vault != nil
    }

    func database() async throws -> any SessionStore {
        if let vault {
            return vault
        }
        guard !erasing else { throw StorageError.database("Saved data is being erased.") }
        let generationAtStart = storageGeneration
        // Callers that arrive while the vault is opening share that one open, so two
        // first-time opens cannot race each other.
        if let opening {
            let opened = try await opening.value
            try checkNotErased(since: generationAtStart)
            return opened
        }
        let service = self.service
        let task = Task.detached { try service.open() }
        opening = task
        defer { opening = nil }
        let keyWasMissing = vaultKeyMissing
        do {
            let opened = try await task.value
            try checkNotErased(since: generationAtStart)
            vault = opened
            vaultKeyMissing = false
            eraseIncomplete = false
            defaults.set(true, forKey: Keys.hasVault)
            if keyWasMissing {
                report("The encryption key was found. Saved history is readable again.")
            }
            return opened
        } catch StorageError.vaultKeyMissing(let records) {
            vaultKeyMissing = true
            throw StorageError.vaultKeyMissing(records: records)
        }
    }

    /// Wait until no open is under way, including opens that start while waiting.
    private func finishOpens() async {
        var finished: Task<any SessionStore, Error>?
        while let current = opening, current != finished {
            _ = try? await current.value
            finished = current
        }
    }

    private func checkNotErased(since generation: UUID) throws {
        guard generation == storageGeneration else {
            throw StorageError.database("Saved data was erased while it was being opened.")
        }
    }

    /// No erase has started since `generation` was read.
    private func unchanged(since generation: UUID) -> Bool {
        generation == storageGeneration
    }

    /// Load history and the profile independently, so that a problem with one does not
    /// hide the other (DESK-8). Nothing is shown if saved data is erased meanwhile.
    func reload() async {
        let store: any SessionStore
        do {
            store = try await database()
        } catch {
            report(error.localizedDescription)
            return
        }
        let generation = storageGeneration
        var problems: [String] = []
        do {
            try await store.expire(before: retentionCutoff())
            let loaded = try await store.sessions()
            guard unchanged(since: generation) else { return }
            history = loaded.entries
            olderHistoryExists = loaded.hasOlderEntries
            let skipped = loaded.unreadableCount
            if skipped > 0 {
                let noun = skipped == 1 ? "answer could" : "answers could"
                problems.append("\(skipped) saved \(noun) not be read and \(skipped == 1 ? "was" : "were") skipped.")
            }
        } catch {
            problems.append(error.localizedDescription)
        }
        do {
            let text = try await store.profile()
            guard unchanged(since: generation) else { return }
            profile = text
            sessionProfile = text
        } catch StorageError.invalidRecord {
            problems.append("The saved profile could not be decrypted.")
        } catch {
            problems.append(error.localizedDescription)
        }
        if let problem = await reloadJobDescription(from: store, generation: generation) {
            problems.append(problem)
        }
        guard unchanged(since: generation) else { return }
        if !problems.isEmpty {
            report(problems.joined(separator: " "))
        }
    }

    /// Saves the profile in the vault. A saved profile that cannot be decrypted is replaced only
    /// with `replacingUnreadable`, after the user agreed: replacing it destroys it, and restoring
    /// its old key would no longer recover it (DESK-22).
    func saveProfile(replacingUnreadable: Bool = false) async {
        let text = profile
        let store: any SessionStore
        do {
            store = try await database()
        } catch {
            report(error.localizedDescription)
            return
        }
        // If saved data is erased meanwhile, the erase deleted what was written and its
        // own message stands, so neither a confirmation nor an error is shown.
        let generation = storageGeneration
        do {
            if !replacingUnreadable {
                // Read before writing: the profile may never have been loaded on this screen.
                do {
                    _ = try await store.profile()
                } catch StorageError.invalidRecord {
                    guard unchanged(since: generation) else { return }
                    confirmingProfileReplacement = true
                    report("The saved profile could not be decrypted, so it was not replaced.")
                    return
                }
            }
            try await store.saveProfile(text)
        } catch {
            if unchanged(since: generation) {
                report(error.localizedDescription)
            }
            return
        }
        guard unchanged(since: generation) else { return }
        sessionProfile = text
        report("Confirmed profile saved in the encrypted vault.")
    }

    /// The date before which saved answers are deleted: now, less the retention setting's days. Every
    /// expiry uses it, so none deletes more than the setting says.
    private func retentionCutoff() -> Date {
        Date().addingTimeInterval(-Double(retention) * 86400)
    }

    /// The start of the problem `saveAnswer` returns when the answer was saved but retention failed.
    static let retentionFailure = "Answer saved, but answers older than the retention setting could not be "
        + "deleted. "

    /// The start of the problem `saveAnswer` returns when the answer was saved but the history could not be read
    /// back, so the Session history list was not refreshed (SAVE-REFRESH-STATUS).
    static let refreshFailure = "Answer saved, but the Session history list could not be refreshed. "

    /// The start of the problem `saveAnswer` returns when both retention and the refresh failed.
    static let retentionAndRefreshFailure = "Answer saved, but answers older than the retention setting could not "
        + "be deleted, and the Session history list could not be refreshed. "

    /// Save a completed answer, unless saving was switched off or the caller no longer
    /// wants it (the run was cancelled) while the vault was opening. The refreshed
    /// history is shown only if the caller still wants it and nothing was erased meanwhile.
    ///
    /// The answer is written first, so a retention failure cannot lose it. Retention is then applied with the
    /// cutoff a reload uses, so answers older than the setting are deleted while the app stays open, not only
    /// at launch or when the setting changes (STO-9). The new answer is dated when it completed and the
    /// shortest setting is one day, so it is never older than the cutoff.
    ///
    /// Throws when the answer was not saved. Returns the problem to report when it was saved but the older
    /// answers could not be deleted, or the history could not be read back to refresh the list, and nil
    /// otherwise. A list that could not be refreshed is left as it was (SAVE-REFRESH-STATUS).
    @discardableResult
    func saveAnswer(_ entry: SessionEntry, stillWanted: @MainActor () -> Bool) async throws -> String? {
        guard consentToSave else { return nil }
        let store = try await database()
        guard consentToSave && stillWanted() else { return nil }
        let generation = storageGeneration
        do {
            try await store.save(entry)
        } catch {
            // An erase meanwhile deleted the store, so a failure here is expected.
            guard unchanged(since: generation) else { return nil }
            throw error
        }
        var retentionError: Error?
        do {
            try await store.expire(before: retentionCutoff())
        } catch {
            retentionError = error
        }
        let loaded: SessionHistory
        do {
            loaded = try await store.sessions()
        } catch {
            // An erase meanwhile reports itself, and deleted what was written.
            guard unchanged(since: generation) else { return nil }
            // The answer is saved: only the list is out of date.
            if let retentionError {
                return Self.retentionAndRefreshFailure + retentionError.localizedDescription
            }
            return Self.refreshFailure + error.localizedDescription
        }
        // An erase meanwhile reports itself, and deleted what was written.
        guard unchanged(since: generation) else { return nil }
        if stillWanted() {
            history = loaded.entries
            olderHistoryExists = loaded.hasOlderEntries
        }
        return retentionError.map { Self.retentionFailure + $0.localizedDescription }
    }

    func delete(_ entry: SessionEntry) async throws {
        let store = try await database()
        let generation = storageGeneration
        do {
            try await store.delete(entry.id)
        } catch {
            // An erase meanwhile deleted the whole store, and reports that itself.
            guard unchanged(since: generation) else { return }
            throw error
        }
        history.removeAll { $0.id == entry.id }
    }

    /// Erase saved data: destroy the vault key, then delete the database files (STO-4).
    /// This works whatever state the store is in, because it never needs to read it.
    ///
    /// `keyWasMissing` is the state the user saw when confirming. If the key was missing
    /// then but is back now, or its state cannot be checked, nothing is deleted.
    func erase(keyWasMissing: Bool) async throws -> EraseOutcome {
        if keyWasMissing && !eraseIncomplete {
            do {
                _ = try await database()
                await reload()
                return .keptBecauseKeyFound
            } catch StorageError.vaultKeyMissing {
                // Still unreadable: erase as confirmed.
            } catch {
                let service = self.service
                let keyAbsent = try await Task.detached { try service.keyIsAbsent() }.value
                guard keyAbsent else { throw error }
            }
        }
        // Let every open under way finish first, including one that started while the key
        // was being checked. Otherwise it could create a new key and an empty vault after
        // the old ones are deleted. There is no suspension between this and `erasing`.
        await finishOpens()
        // From here on, no open may start, or install a connection to the files being
        // deleted.
        erasing = true
        storageGeneration = UUID()
        vault = nil
        defer {
            erasing = false
            storageGeneration = UUID()
            vault = nil
        }
        let service = self.service
        do {
            try await Task.detached { try service.erase() }.value
        } catch StorageError.eraseIncomplete(let reason) {
            // The key is gone, so nothing saved can be shown again.
            clearFromScreen()
            eraseIncomplete = true
            vaultKeyMissing = true
            throw StorageError.eraseIncomplete(reason)
        }
        clearFromScreen()
        vaultKeyMissing = false
        eraseIncomplete = false
        defaults.set(false, forKey: Keys.hasVault)
        return .erased
    }

    private func clearFromScreen() {
        profile = ""
        sessionProfile = ""
        jobDescription = ""
        savedJobDescription = ""
        history = []
        olderHistoryExists = false
        confirmingProfileReplacement = false
    }
}

// MARK: Job description

extension SavedData {
    /// Loads the saved job description. It replaces the text being edited only when that text has no unsaved
    /// change, because a job description is used whether or not it is saved, and a reload (for example
    /// after the retention setting changes) must not discard one the user pasted. Nothing changes if saved
    /// data is erased meanwhile. Returns the problem to report, if any.
    fileprivate func reloadJobDescription(from store: any SessionStore, generation: UUID) async -> String? {
        do {
            let text = try await store.jobDescription()
            guard unchanged(since: generation) else {
                return nil
            }
            if jobDescription == savedJobDescription {
                jobDescription = text
            }
            savedJobDescription = text
            return nil
        } catch StorageError.invalidRecord {
            return "The saved job description could not be decrypted."
        } catch {
            return error.localizedDescription
        }
    }

    /// Saves the job description in the vault, cut to `JobDescription.characterLimit`, or deletes the saved one
    /// when the text is empty. It is saved only when the user asks: using it never saves it.
    ///
    /// Unlike the profile (DESK-22), a saved job description that cannot be decrypted is replaced without
    /// asking: it is a posting the user can paste again. Provisional, awaiting the owner's decision.
    func saveJobDescription() async {
        let edited = jobDescription
        let text = JobDescription.prepared(edited)
        let store: any SessionStore
        do {
            store = try await database()
        } catch {
            report(error.localizedDescription)
            return
        }
        // If saved data is erased meanwhile, the erase deleted what was written and its own message stands.
        let generation = storageGeneration
        do {
            try await store.saveJobDescription(text)
        } catch {
            if unchanged(since: generation) {
                report(error.localizedDescription)
            }
            return
        }
        guard unchanged(since: generation) else {
            return
        }
        savedJobDescription = text
        // The editor shows what was saved, unless it was edited while the vault was busy.
        if jobDescription == edited {
            jobDescription = text
        }
        report(text.isEmpty
            ? "The saved job description was deleted from the encrypted vault."
            : "Job description saved in the encrypted vault.")
    }
}
