// Copyright (c) 2026 Vineet Bhatt
//
// The Models page's "Earlier turns" setting (session context) through the `Workspace` facade.
// Mocked: `FakeEngine` answers and records the settings each request comes with, the vault is a
// temporary file, and UserDefaults is a private suite (see TestDoubles.swift). Nothing is sent to
// Ollama or a provider; SessionContextTests builds the real prompts for these numbers.
import AppKit
import Foundation
import NexusIntelligence
import SwiftUI
import XCTest
@testable import NexusDesktop

@MainActor
final class SessionContextSettingTests: WorkspaceTestCase {
    private let key = ProviderSettings.Keys.historyTurns

    func testTheCountStartsAtFourAndIsRememberedAsSoonAsItIsChosen() {
        let workspace = makeWorkspace()
        XCTAssertEqual(workspace.config.historyTurns, InferenceConfiguration.defaultHistoryTurns)
        XCTAssertNil(defaults.object(forKey: key), "Loading wrote the default")

        workspace.config.historyTurns = 2
        XCTAssertEqual(defaults.object(forKey: key) as? Int, 2)
        workspace.config.historyTurns = 0
        XCTAssertEqual(defaults.object(forKey: key) as? Int, 0)

        workspace.end()
        XCTAssertEqual(workspace.config.historyTurns, 0, "Ending the session reset the count")
        XCTAssertEqual(makeWorkspace().config.historyTurns, 0)
    }

    func testAStoredCountThePageDoesNotOfferIsIgnored() {
        for stored in [-1, 7, 99, Int.max] {
            defaults.set(stored, forKey: key)
            XCTAssertEqual(makeWorkspace().config.historyTurns, InferenceConfiguration.defaultHistoryTurns,
                           "\(stored)")
        }
        defaults.set("2", forKey: key)
        XCTAssertEqual(makeWorkspace().config.historyTurns, InferenceConfiguration.defaultHistoryTurns,
                       "A value of the wrong type was used")
        for offered in InferenceConfiguration.historyTurnChoices {
            defaults.set(offered, forKey: key)
            XCTAssertEqual(makeWorkspace().config.historyTurns, offered)
        }
    }

    func testEachRequestCarriesTheChosenCount() async {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.config.historyTurns = 1
        workspace.ask("What is a heap?", as: .technical, page: .coding)
        await finish(workspace)
        workspace.config.historyTurns = 6
        workspace.ask("And a stack?", as: .technical, page: .coding)
        await finish(workspace)
        let sent = await engine.configurations
        XCTAssertEqual(sent.map(\.historyTurns), [1, 6])
    }

    func testTheSpokenReviewCountsTheTurnsTheSettingAllows() async {
        let workspace = makeWorkspace()
        workspace.authorized = true
        for index in 1...7 {
            workspace.ask("Question \(index)?", as: .technical, page: .live)
            await finish(workspace)
        }
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, 4, "The default, as before")
        for count in InferenceConfiguration.historyTurnChoices {
            workspace.config.historyTurns = count
            XCTAssertEqual(workspace.spokenEarlierTurnsSent, count, "\(count)")
        }
    }

    func testTheWithheldTurnWarningCountsOnlyTheTurnsTheSettingAllows() async {
        // Six turns all carry the profile: the first used it and the rest were derived from it.
        let workspace = makeWorkspace()
        workspace.authorized = true
        workspace.saved.sessionProfile = "Profile"
        for index in 1...6 {
            workspace.useProfile = index == 1
            workspace.ask("Question \(index)?", as: .technical, page: .live)
            await finish(workspace)
        }
        var cloud = workspace.config
        cloud.mode = .cloud
        cloud.cloudConsent = true
        cloud.cloudContext = [.transcript, .history]
        workspace.config = cloud
        let needs = "earlier Live turns are left out of cloud requests: they need \u{201C}Allow confirmed profile "
            + "in cloud requests\u{201D}."
        XCTAssertEqual(workspace.spokenSharingWarnings, ["4 " + needs], "The default, as before")
        workspace.config.historyTurns = 6
        XCTAssertEqual(workspace.spokenSharingWarnings, ["6 " + needs])
        workspace.config.historyTurns = 2
        XCTAssertEqual(workspace.spokenSharingWarnings, ["2 " + needs])
        workspace.config.historyTurns = 0
        XCTAssertEqual(workspace.spokenSharingWarnings, [], "No turn would be sent, so none is left out")
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, 0)
    }

    // MARK: The Models page

    func testTheChoicesAreNamedPlainly() {
        XCTAssertEqual(InferenceConfiguration.historyTurnChoices.map(SessionContextText.choice),
                       ["None", "Newest 1", "Newest 2", "Newest 3", "Newest 4", "Newest 5", "Newest 6"])
        XCTAssertTrue(SessionContextText.footnote.contains("The default is 4, the most 6."))
        XCTAssertTrue(SessionContextText.footnote.contains("\u{201C}Allow earlier turns in cloud requests\u{201D}"))
    }

    func testTheModelsPageShowsTheSettingAndItsNote() {
        let workspace = makeWorkspace()
        workspace.config.historyTurns = 2
        let texts = accessibleTexts(of: SettingsPanel(page: .models).environmentObject(workspace))
        XCTAssertTrue(texts.contains(SessionContextText.title), "No picker named Earlier turns: \(texts)")
        XCTAssertTrue(texts.contains("Newest 2"), "The picker does not show the chosen count: \(texts)")
        XCTAssertTrue(texts.contains { $0.contains(SessionContextText.footnote) }, "The note is missing")
    }

    /// Every label and text value in `view`'s accessibility tree, hosted offscreen, as
    /// ModelHealthTests reads it.
    private func accessibleTexts<Content: View>(of view: Content) -> [String] {
        _ = NSApplication.shared
        let setter = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        let attribute = "AXEnhancedUserInterface"
        _ = NSApp.perform(setter, with: true as NSNumber, with: attribute)
        addTeardownBlock {
            MainActor.assumeIsolated {
                _ = NSApp.perform(setter, with: false as NSNumber, with: attribute)
            }
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 1_600),
                              styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: view.frame(width: 860))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        addTeardownBlock {
            MainActor.assumeIsolated {
                window.close()
            }
        }
        var texts: [String] = []
        let valueSelector = NSSelectorFromString("accessibilityValue")
        func visit(_ node: AnyObject) {
            if let label = node.accessibilityLabel?() ?? nil, !label.isEmpty {
                texts.append(label)
            }
            if node.responds(to: valueSelector),
               let value = node.perform(valueSelector)?.takeUnretainedValue() as? String, !value.isEmpty {
                texts.append(value)
            }
            for child in (node.accessibilityChildren?() ?? nil) ?? [] {
                visit(child as AnyObject)
            }
        }
        for child in host.accessibilityChildren() ?? [] {
            visit(child as AnyObject)
        }
        return texts
    }
}
