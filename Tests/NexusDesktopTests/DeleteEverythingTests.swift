// Copyright (c) 2026 Vineet Bhatt
//
// Tests for "Delete everything" (STO-8): it asks first, and only after confirmation erases saved
// data, deletes every stored API key and resets the provider and inference settings, naming any
// step that failed. Mocked: the vault is a temporary file with an in-memory key, the API keys are
// in `FakeKeyStore`, settings are in a temporary UserDefaults suite, and the question is answered
// by an injected closure (see TestDoubles.swift). The real Keychain, preferences and dialog are
// never used, so `Credentials.deleteAllAPIKeys` and the shown dialog are not covered here.
import AppKit
import Foundation
import NexusIntelligence
import NexusStorage
import XCTest
@testable import NexusDesktop

@MainActor
final class DeleteEverythingTests: WorkspaceTestCase {
    private let endpoint = "https://api.example.com/v1/chat/completions"
    private let earlierEndpoint = "https://other.example.org/v1/chat/completions"
    /// Assembled, so that secret scanners do not flag it.
    private let fakeKey = "sk-" + "test-" + "not-a-real-key-"
    /// Names the job description too (job-context review, low: the erase status lines left it out).
    private let success = "Everything was deleted from this Mac: saved answers, the profile, the job description "
        + "and their encryption key, every stored API key, and the provider and inference settings."

    /// A workspace with something in every place "Delete everything" clears: saved history and a
    /// profile, API keys for two endpoints, saved provider settings, chosen local settings, cloud
    /// consent with sharing, and session work.
    private func populatedWorkspace(confirm: @escaping @MainActor () -> Bool) async throws -> Workspace {
        let workspace = makeWorkspace(confirmDeleteEverything: confirm)
        workspace.consentToSave = true
        workspace.retention = 30
        workspace.profile = "Saved profile"
        await workspace.saveProfile()
        workspace.ask("What is a queue?", as: .technical, page: .coding)
        await finish(workspace)
        // A key saved for an earlier endpoint, then the current provider with its own key.
        workspace.config.cloudEndpoint = earlierEndpoint
        await workspace.saveProvider(key: fakeKey + "1", changeKey: true)
        workspace.config.cloudEndpoint = endpoint
        workspace.config.cloudProvider = .anthropic
        workspace.config.cloudModel = "example-model"
        workspace.config.cloudPromptTokens = 32_768
        await workspace.saveProvider(key: fakeKey + "2", changeKey: true)
        workspace.config.localModel = "qwen3-coder:30b"
        workspace.config.localContextTokens = 32_768
        workspace.config.localOutputTokens = 8_192
        workspace.config.historyTurns = 6
        workspace.config.localEndpoint = try XCTUnwrap(OllamaEndpoint(port: 11_500))
        workspace.config.mode = .cloud
        workspace.config.cloudConsent = true
        workspace.config.cloudContext = Set(ContextSource.allCases)
        workspace.authorized = true
        workspace.question = "Unsent question"
        workspace.message = "Before"

        XCTAssertEqual(workspace.history.count, 1)
        XCTAssertEqual(workspace.sessionProfile, "Saved profile")
        XCTAssertNotNil(service.keys.stored)
        XCTAssertEqual(keyStore.stored.count, 2)
        XCTAssertEqual(defaults.string(forKey: ProviderSettings.Keys.endpoint), endpoint)
        return workspace
    }

    /// Every provider and inference setting the app keeps in UserDefaults, written out rather than
    /// taken from `ProviderSettings.Keys.all`, so a setting left out of that list is caught.
    private let providerSettingNames = ["endpoint", "cloudModel", "localModel", "localContextTokens",
                                        "localOutputTokens", "cloudPromptTokens", "historyTurns", "ollamaPort",
                                        "cloudProvider"]

    /// The provider settings still in UserDefaults.
    private func storedProviderSettings() -> [String] {
        providerSettingNames.filter { defaults.object(forKey: $0) != nil }
    }

    func testTheResetListNamesEverySetting() {
        XCTAssertEqual(Set(ProviderSettings.Keys.all), Set(providerSettingNames))
    }

    private func assertSettingsAreTheDefaults(_ config: InferenceConfiguration, file: StaticString = #filePath,
                                              line: UInt = #line) {
        XCTAssertEqual(config.mode, .local, file: file, line: line)
        XCTAssertFalse(config.cloudConsent, file: file, line: line)
        XCTAssertEqual(config.cloudContext, [], file: file, line: line)
        XCTAssertEqual(config.cloudEndpoint, "", file: file, line: line)
        XCTAssertEqual(config.cloudProvider, .openAICompatible, file: file, line: line)
        XCTAssertEqual(config.cloudModel, "", file: file, line: line)
        XCTAssertEqual(config.localModel, "", file: file, line: line)
        XCTAssertEqual(config.localContextTokens, InferenceConfiguration.defaultLocalContextTokens,
                       file: file, line: line)
        XCTAssertEqual(config.localOutputTokens, InferenceConfiguration.defaultLocalOutputTokens,
                       file: file, line: line)
        XCTAssertEqual(config.cloudPromptTokens, InferenceConfiguration.defaultCloudPromptTokens,
                       file: file, line: line)
        XCTAssertEqual(config.historyTurns, InferenceConfiguration.defaultHistoryTurns, file: file, line: line)
        XCTAssertEqual(config.localEndpoint, .standard, file: file, line: line)
    }

    /// The vault's key is gone and its folder holds no file.
    private func assertSavedDataIsGone(file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertNil(service.keys.stored, "The vault key was kept", file: file, line: line)
        let left = try FileManager.default.contentsOfDirectory(atPath: vaultFolder.path)
        XCTAssertEqual(left, [], "Vault files were kept", file: file, line: line)
        XCTAssertFalse(defaults.bool(forKey: SavedData.Keys.hasVault), file: file, line: line)
    }

    // MARK: Asking

    func testCancellingChangesNothing() async throws {
        var asked = 0
        var workspace: Workspace?
        workspace = try await populatedWorkspace(confirm: { [self] in
            asked += 1
            // Nothing has changed while the question shows.
            XCTAssertEqual(workspace?.question, "Unsent question")
            XCTAssertEqual(keyStore.stored.count, 2)
            XCTAssertEqual(service.eraseCount, 0)
            return false
        })
        let studio = try XCTUnwrap(workspace)

        XCTAssertNil(studio.requestDeleteEverything(), "A deletion started without confirmation")
        XCTAssertEqual(asked, 1)
        XCTAssertEqual(service.eraseCount, 0)
        XCTAssertEqual(keyStore.deleteAllCount, 0)
        XCTAssertEqual(keyStore.stored.count, 2)
        XCTAssertNotNil(service.keys.stored)
        await studio.reload()
        XCTAssertEqual(studio.history.count, 1)
        XCTAssertEqual(studio.profile, "Saved profile")
        XCTAssertEqual(studio.config.mode, .cloud)
        XCTAssertTrue(studio.config.cloudConsent)
        XCTAssertEqual(studio.config.cloudContext, Set(ContextSource.allCases))
        XCTAssertEqual(studio.config.cloudEndpoint, endpoint)
        XCTAssertEqual(studio.config.localModel, "qwen3-coder:30b")
        XCTAssertEqual(studio.config.localContextTokens, 32_768)
        XCTAssertEqual(studio.config.historyTurns, 6)
        XCTAssertEqual(storedProviderSettings().count, providerSettingNames.count)
        // The session is not ended either.
        XCTAssertEqual(studio.question, "Unsent question")
        XCTAssertTrue(studio.authorized)
        XCTAssertEqual(studio.current.count, 1)
        XCTAssertEqual(studio.message, "Before")
    }

    func testTheQuestionNamesWhatGoesAndOnlyItsConfirmButtonDeletes() throws {
        _ = NSApplication.shared
        let alert = DeleteEverythingAlert.make()
        XCTAssertEqual(alert.alertStyle, .warning)
        XCTAssertEqual(alert.messageText, "Delete everything NEXUS AI stored on this Mac?")
        XCTAssertEqual(alert.informativeText, DeleteEverythingAlert.message)
        XCTAssertEqual(alert.buttons.map(\.title), ["Delete everything", "Cancel"])
        let confirm = try XCTUnwrap(alert.buttons.first)
        // Provisional styling (M3), as in the close dialog: the destructive style was low contrast.
        XCTAssertFalse(confirm.hasDestructiveAction)
        XCTAssertEqual(confirm.keyEquivalent, "", "Return would delete everything")
        XCTAssertEqual(alert.buttons.last?.keyEquivalent, "\u{1b}", "Escape does not cancel")
        alert.layout()
        XCTAssertEqual(confirm.keyEquivalent, "", "After layout, Return would delete everything")
        XCTAssertEqual(alert.buttons.last?.keyEquivalent, "\u{1b}", "After layout, Escape does not cancel")

        let named = ["saved answers, the profile, the job description and their encryption key", "every API key",
                     "for any endpoint", "provider and inference settings", "cloud processing off",
                     "cannot be undone", "ends the current session", "Ollama's models, the app itself",
                     "answers are saved are kept"]
        for phrase in named {
            XCTAssertTrue(DeleteEverythingAlert.message.contains(phrase), "The question does not say: \(phrase)")
        }

        XCTAssertTrue(DeleteEverythingAlert.confirmed(.alertFirstButtonReturn))
        for response: NSApplication.ModalResponse in [.alertSecondButtonReturn, .cancel, .abort, .stop] {
            XCTAssertFalse(DeleteEverythingAlert.confirmed(response), "\(response.rawValue) confirmed")
        }
    }

    // MARK: Confirming

    func testConfirmingDeletesSavedDataEveryKeyAndTheSettings() async throws {
        let workspace = try await populatedWorkspace(confirm: { true })

        let deletion = workspace.requestDeleteEverything()
        XCTAssertNotNil(deletion)
        // The session ends and the settings are reset before anything is awaited.
        XCTAssertEqual(workspace.question, "")
        XCTAssertFalse(workspace.authorized)
        assertSettingsAreTheDefaults(workspace.config)
        await deletion?.value

        try assertSavedDataIsGone()
        XCTAssertTrue(workspace.history.isEmpty)
        XCTAssertEqual(workspace.profile, "")
        XCTAssertEqual(workspace.sessionProfile, "")
        XCTAssertEqual(keyStore.deleteAllCount, 1)
        XCTAssertEqual(keyStore.stored, [:], "A stored API key was kept")
        assertSettingsAreTheDefaults(workspace.config)
        XCTAssertEqual(storedProviderSettings(), [], "A provider setting stayed in UserDefaults")
        XCTAssertTrue(workspace.current.isEmpty)
        XCTAssertEqual(workspace.message, success)

        // What the question says is kept.
        XCTAssertTrue(defaults.bool(forKey: SavedData.Keys.saveHistory))
        XCTAssertEqual(defaults.integer(forKey: SavedData.Keys.retention), 30)

        // The next launch starts from the defaults, with nothing to read.
        let next = makeWorkspace()
        assertSettingsAreTheDefaults(next.config)
        XCTAssertEqual(try keyStore.apiKey(endpoint: endpoint), "")
        XCTAssertEqual(try keyStore.apiKey(endpoint: earlierEndpoint), "")
    }

    // The question names saved history whether or not it can be read, so a missing key that comes
    // back before the confirmation does not keep it, as it keeps it from "Delete saved data".
    func testUnreadableHistoryIsDeletedEvenIfItsKeyComesBack() async throws {
        let vault = try Vault.open(at: service.url, keys: service.keys)
        try await vault.save(entry("q"))
        let key = service.keys.stored
        service.keys.stored = nil
        let workspace = makeWorkspace(confirmDeleteEverything: { true })
        await workspace.reload()
        XCTAssertTrue(workspace.vaultKeyMissing)
        service.keys.stored = key

        await workspace.requestDeleteEverything()?.value
        try assertSavedDataIsGone()
        XCTAssertFalse(workspace.vaultKeyMissing)
        XCTAssertEqual(workspace.message, success)
    }

    // "Delete saved data" has no rule against running while an answer is generating: it ends the
    // session, which stops the answer. "Delete everything" does the same.
    func testWhileAnAnswerIsGeneratingItStopsTheAnswerAndDeletes() async throws {
        let engine = makeHeldEngine(route: "api.example.com · example-model", local: false)
        let workspace = makeWorkspace(engine: engine, confirmDeleteEverything: { true })
        workspace.consentToSave = true
        workspace.config.cloudEndpoint = endpoint
        await workspace.saveProvider(key: fakeKey, changeKey: true)
        workspace.ask("What is a queue?", as: .technical, page: .coding)
        try await waitUntil { await engine.isHolding() }
        XCTAssertTrue(workspace.busy)
        let run = workspace.answers.runInProgress

        let deletion = workspace.requestDeleteEverything()
        XCTAssertFalse(workspace.busy, "The answer was not stopped")
        await deletion?.value
        await engine.release()
        await run?.value

        XCTAssertEqual(workspace.answer, "")
        XCTAssertTrue(workspace.history.isEmpty)
        XCTAssertEqual(keyStore.stored, [:])
        try assertSavedDataIsGone()
        XCTAssertEqual(workspace.message, success)
    }

    // MARK: A step that fails

    func testAFailedKeyDeletionIsNamedAndTheOtherStepsStillRun() async throws {
        let workspace = try await populatedWorkspace(confirm: { true })
        keyStore.deleteAllFailure = StorageError.keychain(-25293)

        await workspace.requestDeleteEverything()?.value
        XCTAssertEqual(keyStore.stored.count, 2)
        try assertSavedDataIsGone()
        XCTAssertTrue(workspace.history.isEmpty)
        assertSettingsAreTheDefaults(workspace.config)
        XCTAssertEqual(storedProviderSettings(), [])
        XCTAssertEqual(workspace.message,
                       "Not everything was deleted. Stored API keys: Keychain access failed (-25293). Done: saved "
                       + "answers, the profile, the job description and their encryption key were deleted; the "
                       + "provider and inference settings were reset. Choose Delete everything again to retry.")

        // Choosing it again finishes the job.
        keyStore.deleteAllFailure = nil
        await workspace.requestDeleteEverything()?.value
        XCTAssertEqual(keyStore.stored, [:])
        XCTAssertEqual(workspace.message, success)
    }

    func testAFailedVaultEraseIsNamedAndTheOtherStepsStillRun() async throws {
        let workspace = try await populatedWorkspace(confirm: { true })
        // The vault key could not be destroyed, so nothing of the vault was deleted.
        service.eraseFailure = StorageError.keychain(-25308)

        await workspace.requestDeleteEverything()?.value
        XCTAssertEqual(service.eraseCount, 1)
        XCTAssertNotNil(service.keys.stored)
        XCTAssertEqual(keyStore.stored, [:], "The keys were skipped because saved data failed")
        assertSettingsAreTheDefaults(workspace.config)
        XCTAssertEqual(storedProviderSettings(), [])
        XCTAssertEqual(workspace.message,
                       "Not everything was deleted. Saved answers, profile and job description: Keychain access "
                       + "failed (-25308). Done: every stored API key was deleted; the provider and inference "
                       + "settings were reset. Choose Delete everything again to retry.")

        service.eraseFailure = nil
        await workspace.requestDeleteEverything()?.value
        try assertSavedDataIsGone()
        XCTAssertEqual(workspace.message, success)
    }

    func testAnIncompleteEraseAndAFailedKeyDeletionAreBothNamed() async throws {
        let workspace = try await populatedWorkspace(confirm: { true })
        let incomplete = StorageError.eraseIncomplete("Operation not permitted")
        service.eraseFailure = incomplete
        keyStore.deleteAllFailure = StorageError.keychain(-25293)

        await workspace.requestDeleteEverything()?.value
        // The key is destroyed, so nothing saved is shown or readable again.
        XCTAssertNil(service.keys.stored)
        XCTAssertTrue(workspace.eraseIncomplete)
        XCTAssertTrue(workspace.history.isEmpty)
        XCTAssertEqual(workspace.profile, "")
        assertSettingsAreTheDefaults(workspace.config)
        XCTAssertEqual(workspace.message,
                       "Not everything was deleted. Saved answers, profile and job description: "
                       + incomplete.localizedDescription
                       + " Stored API keys: Keychain access failed (-25293). Done: the provider and inference "
                       + "settings were reset. Choose Delete everything again to retry.")
    }
    func testChoosingItAgainWhileItRunsAsksNothingAndDeletesOnce() async throws {
        var asked = 0
        let workspace = try await populatedWorkspace(confirm: {
            asked += 1
            return true
        })

        let first = workspace.requestDeleteEverything()
        XCTAssertTrue(workspace.deletingEverything)
        let second = workspace.requestDeleteEverything()
        XCTAssertNil(second)
        XCTAssertEqual(asked, 1, "The question was asked again while deleting")
        await first?.value

        XCTAssertFalse(workspace.deletingEverything)
        XCTAssertEqual(keyStore.deleteAllCount, 1)
        XCTAssertEqual(service.eraseCount, 1)
        XCTAssertEqual(workspace.message, success)
        // Once it has finished, it can be chosen again.
        await workspace.requestDeleteEverything()?.value
        XCTAssertEqual(asked, 2)
    }

    func testAProviderCannotBeSavedWhileItRuns() async throws {
        let workspace = try await populatedWorkspace(confirm: { true })

        let deletion = workspace.requestDeleteEverything()
        workspace.config.cloudEndpoint = endpoint
        workspace.config.cloudModel = "example-model"
        await workspace.saveProvider(key: fakeKey + "3", changeKey: true)
        XCTAssertEqual(workspace.message,
                       "Delete everything is still running. Save the provider when it has finished.")
        await deletion?.value

        XCTAssertEqual(keyStore.stored, [:], "A key saved during the deletion was kept")
        XCTAssertEqual(storedProviderSettings().filter { $0 == "endpoint" || $0 == "cloudModel" }, [],
                       "A provider saved during the deletion was kept")
        XCTAssertEqual(workspace.message, success)
    }
}
