// Copyright (c) 2026 Vineet Bhatt
//
// Saving a profile over one that cannot be decrypted asks first (DESK-22). Mocked: a temporary
// vault, an in-memory key and a private UserDefaults suite (see TestDoubles.swift). The unreadable
// profile is written directly with another key, as after a key change.
import CryptoKit
import Foundation
import NexusStorage
import XCTest
@testable import NexusDesktop

@MainActor
final class ProfileReplacementTests: WorkspaceTestCase {
    private let notReplaced = "The saved profile could not be decrypted, so it was not replaced."
    private let confirmed = "Confirmed profile saved in the encrypted vault."

    /// A vault on this Mac whose saved profile was sealed with another key.
    private func vaultWithUnreadableProfile() async throws -> (own: Vault, foreign: Vault) {
        let own = try Vault.open(at: service.url, keys: service.keys)
        let foreign = try Vault(url: service.url, key: SymmetricKey(size: .bits256))
        try await foreign.saveProfile("Profile under the old key")
        return (own, foreign)
    }

    func testSavingOverAnUnreadableProfileAsksFirst() async throws {
        let (own, foreign) = try await vaultWithUnreadableProfile()
        let log = MessageLog()
        let saved = makeSaved(messages: log)
        saved.profile = "New facts"
        await saved.saveProfile()

        XCTAssertTrue(saved.confirmingProfileReplacement, "The view asks whether to replace it")
        XCTAssertEqual(log.messages, [notReplaced])
        XCTAssertEqual(saved.sessionProfile, "", "Live requests cannot attach a profile that was not saved")
        let kept = try await foreign.profile()
        XCTAssertEqual(kept, "Profile under the old key", "The old profile is still recoverable with its key")

        // The user agrees.
        saved.confirmingProfileReplacement = false
        await saved.saveProfile(replacingUnreadable: true)
        XCTAssertFalse(saved.confirmingProfileReplacement)
        XCTAssertEqual(log.messages, [notReplaced, confirmed])
        XCTAssertEqual(saved.sessionProfile, "New facts")
        let replaced = try await own.profile()
        XCTAssertEqual(replaced, "New facts")
    }

    func testCancellingKeepsTheUnreadableProfileUntilTheUserReplacesIt() async throws {
        let (own, foreign) = try await vaultWithUnreadableProfile()
        let workspace = makeWorkspace()
        // Loading it first reports the problem, as on launch.
        await workspace.reload()
        XCTAssertEqual(workspace.message, "The saved profile could not be decrypted.")
        workspace.profile = "New facts"
        await workspace.saveProfile()
        XCTAssertTrue(workspace.confirmingProfileReplacement)
        XCTAssertEqual(workspace.message, notReplaced)

        // Cancel closes the alert and saves nothing; asking again asks again.
        workspace.confirmingProfileReplacement = false
        let kept = try await foreign.profile()
        XCTAssertEqual(kept, "Profile under the old key")
        await workspace.saveProfile()
        XCTAssertTrue(workspace.confirmingProfileReplacement)
        let stillKept = try await foreign.profile()
        XCTAssertEqual(stillKept, "Profile under the old key")

        // Replace.
        workspace.confirmingProfileReplacement = false
        await workspace.saveProfile(replacingUnreadable: true)
        XCTAssertEqual(workspace.message, confirmed)
        XCTAssertEqual(workspace.sessionProfile, "New facts")
        let replaced = try await own.profile()
        XCTAssertEqual(replaced, "New facts")
    }

    func testAReadableOrMissingProfileIsSavedWithoutAsking() async throws {
        let log = MessageLog()
        let saved = makeSaved(messages: log)
        saved.profile = "First facts"
        await saved.saveProfile()
        saved.profile = "Second facts"
        await saved.saveProfile()

        XCTAssertFalse(saved.confirmingProfileReplacement)
        XCTAssertEqual(log.messages, [confirmed, confirmed])
        XCTAssertEqual(saved.sessionProfile, "Second facts")
        let own = try Vault.open(at: service.url, keys: service.keys)
        let stored = try await own.profile()
        XCTAssertEqual(stored, "Second facts")
    }

    func testEraseClosesThePendingQuestion() async throws {
        _ = try await vaultWithUnreadableProfile()
        let saved = makeSaved()
        saved.profile = "New facts"
        await saved.saveProfile()
        XCTAssertTrue(saved.confirmingProfileReplacement)
        _ = try await saved.erase(keyWasMissing: false)
        XCTAssertFalse(saved.confirmingProfileReplacement, "Nothing is left to replace")
    }
}
