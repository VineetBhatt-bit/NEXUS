// Copyright (c) 2026 Vineet Bhatt
//
// Unit tests for the storage and answering flows that earlier phases could verify only
// by reading the code. Mocked: each test uses a temporary vault, an in-memory key, a
// private UserDefaults suite and a fake inference engine (see TestDoubles.swift).
import Foundation
import NexusIntelligence
import NexusStorage
import XCTest
@testable import NexusDesktop

@MainActor
final class WorkspaceFlowTests: WorkspaceTestCase {
    // MARK: Opening and erasing

    func testConcurrentFirstOpensShareOneConnection() async throws {
        let saved = makeSaved()
        let gate = DispatchSemaphore(value: 0)
        service.openGate = gate
        // Both tasks run on the main actor in order: the first starts the open and waits
        // for it, then the second finds that open under way.
        let first = Task { try await saved.database() }
        let second = Task { try await saved.database() }
        try await waitUntil { service.openCount >= 1 }
        try await Task.sleep(nanoseconds: 20_000_000)
        XCTAssertEqual(service.openCount, 1, "The second caller started its own open")
        // Signal twice, so a second, unexpected open fails the test instead of hanging it.
        gate.signal()
        gate.signal()
        let a = try await first.value
        let b = try await second.value
        XCTAssertTrue(a === b)
        XCTAssertEqual(service.openCount, 1)
    }

    func testEraseDuringAnOpenLeavesNoConnectionToDeletedFiles() async throws {
        let saved = makeSaved()
        let gate = DispatchSemaphore(value: 0)
        service.openGate = gate
        let opener = Task { try await saved.database() }
        try await waitUntil { service.openCount == 1 }
        // The eraser runs on the main actor at the test's next suspension, up to its wait
        // for the open under way.
        let eraser = Task { try await saved.erase(keyWasMissing: false) }
        await Task.yield()
        gate.signal()
        _ = try? await opener.value
        let outcome = try await eraser.value

        XCTAssertEqual(outcome, .erased)
        XCTAssertEqual(service.eraseCount, 1)
        XCTAssertFalse(saved.isOpen, "A connection to the erased files was kept")
        XCTAssertNil(service.keys.stored, "The key survived the erase")
        XCTAssertFalse(FileManager.default.fileExists(atPath: service.url.path))
    }

    func testStaleWarningDoesNotEraseHistoryThatIsReadableAgain() async throws {
        let vault = try Vault.open(at: service.url, keys: service.keys)
        try await vault.save(entry("q"))
        let key = service.keys.stored
        service.keys.stored = nil

        let saved = makeSaved()
        await saved.reload()
        XCTAssertTrue(saved.vaultKeyMissing)

        // The user restores the Keychain item, then confirms the delete they were offered.
        service.keys.stored = key
        let outcome = try await saved.erase(keyWasMissing: true)
        XCTAssertEqual(outcome, .keptBecauseKeyFound)
        XCTAssertEqual(service.eraseCount, 0)
        XCTAssertEqual(saved.history.count, 1)
    }

    func testStaleWarningDeletesNothingWhenTheKeyCannotBeChecked() async throws {
        try await seedVaultAndLoseTheKey()
        let saved = makeSaved()
        await saved.reload()
        XCTAssertTrue(saved.vaultKeyMissing)

        // The Keychain now refuses access, so whether the key is back cannot be known.
        service.openFailure = StorageError.keychain(-25308)
        service.keyStateFailure = StorageError.keychain(-25308)
        do {
            _ = try await saved.erase(keyWasMissing: true)
            XCTFail("Erase went ahead without knowing whether the key was back")
        } catch {
            // Expected.
        }
        XCTAssertEqual(service.eraseCount, 0)
        XCTAssertTrue(FileManager.default.fileExists(atPath: service.url.path))
    }

    func testStaleWarningDeletesNothingWhenTheKeyIsBackButTheVaultWillNotOpen() async throws {
        let vault = try Vault.open(at: service.url, keys: service.keys)
        try await vault.save(entry("q"))
        let key = service.keys.stored
        service.keys.stored = nil
        let saved = makeSaved()
        await saved.reload()
        XCTAssertTrue(saved.vaultKeyMissing)

        // The key is back, but the database cannot be opened right now.
        service.keys.stored = key
        service.openFailure = StorageError.database("database is locked")
        do {
            _ = try await saved.erase(keyWasMissing: true)
            XCTFail("Erase destroyed history whose key is back")
        } catch {
            // Expected.
        }
        XCTAssertEqual(service.eraseCount, 0)
        XCTAssertNotNil(service.keys.stored)
        XCTAssertTrue(FileManager.default.fileExists(atPath: service.url.path))
    }

    func testEraseDeletesHistoryWhoseKeyIsStillMissing() async throws {
        try await seedVaultAndLoseTheKey()
        let saved = makeSaved()
        await saved.reload()
        let outcome = try await saved.erase(keyWasMissing: true)
        XCTAssertEqual(outcome, .erased)
        XCTAssertEqual(service.eraseCount, 1)
        XCTAssertFalse(saved.vaultKeyMissing)
        XCTAssertFalse(FileManager.default.fileExists(atPath: service.url.path))
    }

    func testIncompleteEraseIsRememberedAcrossLaunches() async throws {
        let saved = makeSaved()
        service.eraseFailure = StorageError.eraseIncomplete("Operation not permitted")
        do {
            _ = try await saved.erase(keyWasMissing: false)
            XCTFail("An incomplete erase was reported as complete")
        } catch StorageError.eraseIncomplete {
            // Expected.
        }
        XCTAssertTrue(saved.eraseIncomplete)
        XCTAssertNil(service.keys.stored, "The double should destroy the key, as Vault.erase does")
        XCTAssertTrue(makeSaved().eraseIncomplete, "The next launch forgot the incomplete erase")
    }

    func testEraseAfterAnIncompleteEraseFinishesTheJob() async throws {
        // An empty vault: if the retry stopped to look for the key, opening it would create
        // a new key and report that nothing was deleted.
        _ = try Vault.open(at: service.url, keys: service.keys)
        let saved = makeSaved()
        await saved.reload()
        service.eraseFailure = StorageError.eraseIncomplete("Operation not permitted")
        _ = try? await saved.erase(keyWasMissing: false)
        XCTAssertTrue(saved.eraseIncomplete)
        XCTAssertTrue(saved.vaultKeyMissing)

        // The user retries once the files can be deleted. The missing key is the result of
        // the first erase, so the retry must not stop to look for it.
        service.eraseFailure = nil
        let outcome = try await saved.erase(keyWasMissing: saved.vaultKeyMissing)
        XCTAssertEqual(outcome, .erased)
        XCTAssertEqual(service.eraseCount, 2)
        XCTAssertFalse(saved.eraseIncomplete)
        XCTAssertFalse(saved.vaultKeyMissing)
        XCTAssertNil(service.keys.stored)
        XCTAssertFalse(FileManager.default.fileExists(atPath: service.url.path))
    }

    // An open that starts while erase is checking the key must finish before the files go.
    // Otherwise it can create a new key and an empty vault after the erase, or bring back
    // the key-missing warning.
    func testOpenStartedWhileEraseChecksTheKeyFinishesFirst() async throws {
        try await seedVaultAndLoseTheKey()
        let saved = makeSaved()
        await saved.reload()
        XCTAssertTrue(saved.vaultKeyMissing)

        // Erase's own open fails for another reason, so it stops to check the key.
        service.openFailure = StorageError.database("database is locked")
        let keyState = DispatchSemaphore(value: 0)
        service.keyStateGate = keyState
        let eraser = Task { try await saved.erase(keyWasMissing: true) }
        try await waitUntil { service.keyStateCount == 1 }

        // Meanwhile something else opens the vault, for example Check again.
        service.openFailure = nil
        let open = DispatchSemaphore(value: 0)
        service.openGate = open
        let reloading = Task { await saved.reload() }
        try await waitUntil { service.openCount == 3 }

        // Let erase go on. If it does not wait for that open, it deletes everything now and
        // the open then runs against an empty folder.
        keyState.signal()
        try await Task.sleep(nanoseconds: 100_000_000)
        open.signal()
        let outcome = try await eraser.value
        await reloading.value

        XCTAssertEqual(outcome, .erased)
        XCTAssertNil(service.keys.stored, "A new key was created after the erase")
        let left = try FileManager.default.contentsOfDirectory(atPath: vaultFolder.path)
        XCTAssertEqual(left, [], "A new vault was created after the erase")
        XCTAssertFalse(saved.vaultKeyMissing, "The key-missing warning came back after the erase")
        XCTAssertFalse(saved.hasVault)
    }

    // MARK: Work that an erase overtakes

    func testEraseDuringASaveDoesNotBringBackDeletedHistory() async throws {
        let saved = makeSaved()
        saved.consentToSave = true
        let gate = StoreGate()
        service.storeGate = gate
        await saved.reload()
        await gate.hold(.sessions, .after)
        // The caller still wants the answer, so only the erase can stop the refresh.
        let saving = Task { try await saved.saveAnswer(entry("Saved during the erase"), stillWanted: { true }) }
        try await waitUntil { await gate.isHolding }

        let outcome = try await saved.erase(keyWasMissing: false)
        XCTAssertEqual(outcome, .erased)
        await gate.release()
        _ = try await saving.value
        XCTAssertTrue(saved.history.isEmpty, "Deleted history came back: \(saved.history.map(\.question))")
    }

    func testEraseWhileAnAnswerIsSavingKeepsTheHistoryPageEmpty() async throws {
        let workspace = makeWorkspace()
        workspace.consentToSave = true
        let gate = StoreGate()
        service.storeGate = gate
        await gate.hold(.sessions, .after)
        workspace.ask("What is a queue?", as: .technical, page: .coding)
        try await waitUntil { await gate.isHolding }
        let run = workspace.answers.runInProgress

        await workspace.erase()
        await gate.release()
        await run?.value
        XCTAssertTrue(workspace.history.isEmpty, "Deleted history came back: \(workspace.history.map(\.question))")
        XCTAssertEqual(workspace.message,
                       "Saved answers, the profile and the job description deleted from this Mac, and their "
                       + "encryption key destroyed.")
    }

    func testRefreshAfterTheRunWasReplacedIsNotShown() async throws {
        let saved = makeSaved()
        saved.consentToSave = true
        let gate = StoreGate()
        service.storeGate = gate
        await saved.reload()
        await gate.hold(.sessions, .after)
        let wanted = Flag(true)
        let saving = Task { try await saved.saveAnswer(entry("Replaced run"), stillWanted: { wanted.value }) }
        try await waitUntil { await gate.isHolding }

        wanted.value = false
        await gate.release()
        _ = try await saving.value
        XCTAssertTrue(saved.history.isEmpty, "A refresh for a replaced run was shown")
    }

    func testEraseDuringAReloadShowsNothingFromTheErasedStore() async throws {
        let vault = try Vault.open(at: service.url, keys: service.keys)
        try await vault.save(entry("Old answer"))
        try await vault.saveProfile("Old profile")
        let log = MessageLog()
        let saved = makeSaved(messages: log)
        let gate = StoreGate()
        service.storeGate = gate
        await gate.hold(.sessions, .after)
        let reloading = Task { await saved.reload() }
        try await waitUntil { await gate.isHolding }

        _ = try await saved.erase(keyWasMissing: false)
        await gate.release()
        await reloading.value
        XCTAssertTrue(saved.history.isEmpty)
        XCTAssertEqual(saved.profile, "")
        XCTAssertEqual(saved.sessionProfile, "")
        XCTAssertEqual(log.messages, [])
    }

    func testEraseDuringAProfileSaveDoesNotConfirmIt() async throws {
        let log = MessageLog()
        let saved = makeSaved(messages: log)
        let gate = StoreGate()
        service.storeGate = gate
        await saved.reload()
        await gate.hold(.saveProfile, .after)
        saved.profile = "New profile"
        let saving = Task { await saved.saveProfile() }
        try await waitUntil { await gate.isHolding }

        _ = try await saved.erase(keyWasMissing: false)
        await gate.release()
        await saving.value
        XCTAssertEqual(saved.sessionProfile, "", "Live requests could still attach the erased profile")
        XCTAssertFalse(log.messages.contains("Confirmed profile saved in the encrypted vault."))
    }

    func testSaveThatAnEraseOvertakesFailsQuietly() async throws {
        let saved = makeSaved()
        saved.consentToSave = true
        let gate = StoreGate()
        service.storeGate = gate
        await saved.reload()
        await gate.hold(.save, .before)
        let saving = Task { try await saved.saveAnswer(entry("Written after the erase"), stillWanted: { true }) }
        try await waitUntil { await gate.isHolding }

        _ = try await saved.erase(keyWasMissing: false)
        await gate.release()
        // The write reaches a deleted store. That is expected after an erase, not an error
        // to report.
        _ = try await saving.value
        XCTAssertTrue(saved.history.isEmpty)
        let left = try FileManager.default.contentsOfDirectory(atPath: vaultFolder.path)
        XCTAssertEqual(left, [], "Files reappeared after the erase")
    }

    func testEraseDuringTheProfileLoadShowsNoProfile() async throws {
        let vault = try Vault.open(at: service.url, keys: service.keys)
        try await vault.saveProfile("Old profile")
        let saved = makeSaved()
        let gate = StoreGate()
        service.storeGate = gate
        await gate.hold(.profile, .after)
        let reloading = Task { await saved.reload() }
        try await waitUntil { await gate.isHolding }

        _ = try await saved.erase(keyWasMissing: false)
        await gate.release()
        await reloading.value
        XCTAssertEqual(saved.profile, "")
        XCTAssertEqual(saved.sessionProfile, "", "Live requests could attach the erased profile")
    }

    func testDeleteThatAnEraseOvertakesReportsNothing() async throws {
        let gate = StoreGate()
        service.storeGate = gate
        let workspace = makeWorkspace()
        workspace.consentToSave = true
        workspace.ask("What is a queue?", as: .technical, page: .coding)
        await finish(workspace)
        let answer = try XCTUnwrap(workspace.history.first)

        await gate.hold(.delete, .before)
        let deleting = Task { await workspace.deleteEntry(answer) }
        try await waitUntil { await gate.isHolding }
        await workspace.erase()
        await gate.release()
        await deleting.value
        XCTAssertEqual(workspace.message,
                       "Saved answers, the profile and the job description deleted from this Mac, and their "
                       + "encryption key destroyed.",
                       "A storage error replaced the erase's message")
    }

    func testProfileSaveThatAnEraseOvertakesReportsNothing() async throws {
        let log = MessageLog()
        let saved = makeSaved(messages: log)
        let gate = StoreGate()
        service.storeGate = gate
        await saved.reload()
        await gate.hold(.saveProfile, .before)
        saved.profile = "New profile"
        let saving = Task { await saved.saveProfile() }
        try await waitUntil { await gate.isHolding }

        _ = try await saved.erase(keyWasMissing: false)
        await gate.release()
        await saving.value
        XCTAssertEqual(saved.sessionProfile, "")
        XCTAssertEqual(log.messages, [], "A message would replace the erase's own message")
    }

    // MARK: Settings

    func testLoadingSettingsWritesNothingToUserDefaults() {
        defaults.set("not a number", forKey: SavedData.Keys.retention)
        let saved = makeSaved()
        XCTAssertEqual(saved.retention, 7)
        XCTAssertFalse(saved.consentToSave)
        XCTAssertEqual(defaults.string(forKey: SavedData.Keys.retention), "not a number")
        XCTAssertNil(defaults.object(forKey: SavedData.Keys.saveHistory))
        XCTAssertNil(defaults.object(forKey: SavedData.Keys.eraseIncomplete))
    }

    // MARK: Answering and saving

    func testFailedSaveIsReportedButNotCountedAsAFailedRequest() async throws {
        try await seedVaultAndLoseTheKey()
        let workspace = makeWorkspace()
        workspace.consentToSave = true
        workspace.ask("What is a queue?", as: .technical, page: .coding)
        await finish(workspace)

        XCTAssertEqual(workspace.answer, "fake answer")
        XCTAssertEqual(workspace.failures, 0)
        XCTAssertFalse(workspace.busy)
        XCTAssertTrue(workspace.message.hasPrefix("Answer shown but not saved."), workspace.message)
    }

    // DESK-4: turning saving off while the vault opens used to leave the app busy.
    func testTurningSavingOffWhileTheVaultOpensDoesNotLeaveTheAppBusy() async throws {
        let workspace = makeWorkspace()
        workspace.consentToSave = true
        let gate = DispatchSemaphore(value: 0)
        service.openGate = gate
        workspace.ask("What is a stack?", as: .technical, page: .coding)
        try await waitUntil { service.openCount == 1 }
        workspace.consentToSave = false
        gate.signal()
        await finish(workspace)

        XCTAssertFalse(workspace.busy, "The app stayed busy")
        XCTAssertTrue(workspace.history.isEmpty, "The answer was saved after saving was switched off")
    }

    func testAnswerCancelledWhileTheVaultOpensIsNotSaved() async throws {
        let workspace = makeWorkspace()
        workspace.consentToSave = true
        let gate = DispatchSemaphore(value: 0)
        service.openGate = gate
        workspace.ask("What is a stack?", as: .technical, page: .coding)
        try await waitUntil { service.openCount == 1 }
        let run = workspace.answers.runInProgress
        workspace.cancelAnswer()
        gate.signal()
        await run?.value

        XCTAssertTrue(workspace.history.isEmpty)
        let stored = try await Vault.open(at: service.url, keys: service.keys).sessions()
        XCTAssertTrue(stored.entries.isEmpty, "A cancelled answer was written to the vault")
    }

    // DESK-6: a deleted answer must not be sent again as an earlier turn.
    func testDeletedAnswerIsNotSentAsAnEarlierTurn() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.consentToSave = true
        workspace.ask("First question", as: .technical, page: .coding)
        await finish(workspace)
        let saved = try XCTUnwrap(workspace.history.first)

        // Before the delete, the answer is sent as an earlier turn.
        workspace.ask("Second question", as: .technical, page: .coding)
        await finish(workspace)
        let beforeDelete = await engine.requests
        let control = try XCTUnwrap(beforeDelete.last)
        XCTAssertEqual(control.history.map(\.question), ["First question"])

        let clearsBefore = await engine.cacheClears
        await workspace.deleteEntry(saved)
        let clearsAfter = await engine.cacheClears
        XCTAssertEqual(clearsAfter, clearsBefore + 1, "The engine's cache was not cleared")
        XCTAssertFalse(workspace.history.contains { $0.id == saved.id })
        XCTAssertFalse(workspace.current.contains { $0.id == saved.id })
        let stored = try await Vault.open(at: service.url, keys: service.keys).sessions()
        XCTAssertFalse(stored.entries.contains { $0.id == saved.id }, "The answer is still in the vault")

        workspace.ask("Third question", as: .technical, page: .coding)
        await finish(workspace)
        let afterDelete = await engine.requests
        let last = try XCTUnwrap(afterDelete.last)
        XCTAssertEqual(last.history.map(\.question), ["Second question"],
                       "The deleted answer was sent again, or the kept one was not")
        XCTAssertTrue(workspace.answers.turns(for: .coding).allSatisfy { $0.question != "First question" })
    }

    // DESK-6, end to end: the Live page's switches attach context to Live requests only.
    func testLiveSwitchesAttachContextToLiveRequestsOnly() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.saved.sessionProfile = "PROFILE-MARKER"
        workspace.useProfile = true

        workspace.ask("Explain the bug", as: .algorithms, page: .coding)
        await finish(workspace)
        let afterCoding = await engine.requests
        let coding = try XCTUnwrap(afterCoding.last)
        XCTAssertEqual(coding.resume, "")

        workspace.ask("Explain the bug", as: .technical, page: .live)
        await finish(workspace)
        let afterLive = await engine.requests
        let live = try XCTUnwrap(afterLive.last)
        XCTAssertEqual(live.resume, "PROFILE-MARKER")

        // With the switch off, Live requests carry no profile either.
        workspace.useProfile = false
        workspace.ask("Explain the bug", as: .technical, page: .live)
        await finish(workspace)
        let afterOff = await engine.requests
        let off = try XCTUnwrap(afterOff.last)
        XCTAssertEqual(off.resume, "")
    }

    func testReloadExpiresOldAnswersAndLoadsTheProfileForLiveRequests() async throws {
        let vault = try Vault.open(at: service.url, keys: service.keys)
        try await vault.save(entry("Thirty days old", date: Date().addingTimeInterval(-30 * 86400)))
        try await vault.save(entry("Recent"))
        try await vault.saveProfile("Saved profile")
        let saved = makeSaved()
        saved.retention = 7
        await saved.reload()

        XCTAssertEqual(saved.history.map(\.question), ["Recent"])
        XCTAssertEqual(saved.profile, "Saved profile")
        XCTAssertEqual(saved.sessionProfile, "Saved profile")
        let stored = try await vault.sessions()
        XCTAssertEqual(stored.entries.map(\.question), ["Recent"], "The expired answer is still in the vault")
    }

    func testInferenceErrorIsCountedAndClearsBusy() async throws {
        let engine = FakeEngine()
        await engine.set(failure: InferenceFailure.noLocalModel)
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("What is a heap?", as: .technical, page: .coding)
        await finish(workspace)
        XCTAssertEqual(workspace.failures, 1)
        XCTAssertFalse(workspace.busy)
    }
}
