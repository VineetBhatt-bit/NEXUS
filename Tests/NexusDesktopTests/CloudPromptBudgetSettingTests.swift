// Copyright (c) 2026 Vineet Bhatt
//
// The cloud prompt budget setting (INFE-1 for cloud requests) through the `Workspace` facade.
// Mocked: `FakeEngine` records the settings each request comes with, `FakeKeyStore` stands in for
// the Keychain, and UserDefaults is a private suite (see TestDoubles.swift). Nothing is sent to a
// provider.
import Foundation
import NexusIntelligence
import XCTest
@testable import NexusDesktop

@MainActor
final class CloudPromptBudgetSettingTests: WorkspaceTestCase {
    private let budgetKey = ProviderSettings.Keys.cloudPrompt
    private let endpoint = "https://api.example.com/v1/chat/completions"

    func testTheBudgetStartsAtTheDefaultAndIsRememberedOnlyBySaveProvider() async {
        let workspace = makeWorkspace()
        XCTAssertEqual(workspace.config.cloudPromptTokens, InferenceConfiguration.defaultCloudPromptTokens)

        // The API configuration page's picker.
        workspace.config.cloudPromptTokens = 32_768
        XCTAssertNil(defaults.object(forKey: budgetKey), "The budget was saved without Save provider")

        workspace.config.cloudEndpoint = endpoint
        workspace.config.cloudModel = "example-model"
        await workspace.saveProvider(key: "", changeKey: false)
        XCTAssertEqual(defaults.object(forKey: budgetKey) as? Int, 32_768)

        workspace.end()
        XCTAssertEqual(workspace.config.cloudPromptTokens, 32_768, "Ending the session reset the budget")
        let next = makeWorkspace()
        XCTAssertEqual(next.config.cloudPromptTokens, 32_768)
    }

    func testAStoredBudgetThePageDoesNotOfferIsIgnored() {
        for stored in [12_345, 4_096, 0] {
            defaults.set(stored, forKey: budgetKey)
            XCTAssertEqual(makeWorkspace().config.cloudPromptTokens, InferenceConfiguration.defaultCloudPromptTokens,
                           "\(stored)")
        }
        defaults.set("16384", forKey: budgetKey)
        XCTAssertEqual(makeWorkspace().config.cloudPromptTokens, InferenceConfiguration.defaultCloudPromptTokens,
                       "A value of the wrong type was used")
    }

    func testEachRequestCarriesTheChosenBudget() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.config.mode = .cloud
        workspace.config.cloudEndpoint = endpoint
        workspace.config.cloudModel = "example-model"
        workspace.config.cloudConsent = true
        workspace.config.cloudPromptTokens = 65_536
        workspace.ask("What is a heap?", as: .technical, page: .coding)
        await finish(workspace)
        let sent = await engine.configurations
        XCTAssertEqual(sent.map(\.cloudPromptTokens), [65_536])
    }
}
