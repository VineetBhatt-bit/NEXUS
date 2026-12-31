// Copyright (c) 2026 Vineet Bhatt
//
// STO-10: the vault lists at most `Vault.historyLimit` (500) saved answers, and the History page says so
// when more are saved (desktopfixes review F2: not when exactly 500 are). Mocked: a temporary vault with an
// in-memory key, a fake engine and a private UserDefaults suite (see TestDoubles.swift); the vault itself is
// real. The page tests read SwiftUI's accessibility tree with the view hosted offscreen, as
// CapturePauseRenderTests does; how the notice looks is not checked.
import AppKit
import NexusStorage
import SwiftUI
import XCTest
@testable import NexusDesktop

@MainActor
final class HistoryLimitTests: WorkspaceTestCase {
    private let notice = "At most the latest 500 sessions are listed. Older saved sessions are not listed or "
        + "searched."

    func testTheNoticeAppearsOnlyWhenOlderAnswersAreSaved() {
        XCTAssertEqual(Vault.historyLimit, 500)
        XCTAssertNil(LibraryPanel.historyLimitText(olderExist: false))
        XCTAssertEqual(LibraryPanel.historyLimitText(olderExist: true), notice)
    }

    /// Writes `count` answers straight to the vault, numbered from the newest: 0 is a minute old.
    private func seed(_ count: Int) async throws {
        let vault = try Vault.open(at: service.url, keys: service.keys)
        let now = Date()
        for number in 0..<count {
            try await vault.save(entry("question \(number)", date: now - Double(number + 1) * 60))
        }
    }

    /// Regression (desktopfixes review F2): exactly 500 saved answers and nothing older is the whole history, so
    /// the vault reports nothing older and the page shows no notice. The notice used to follow the number shown.
    func testExactly500SavedAnswersAreAllListedWithoutTheNotice() async throws {
        try await seed(Vault.historyLimit)
        let history = try await Vault.open(at: service.url, keys: service.keys).sessions()
        XCTAssertEqual(history.entries.count, 500)
        XCTAssertFalse(history.hasOlderEntries)

        let workspace = makeWorkspace()
        workspace.consentToSave = true
        await workspace.saved.reload()
        XCTAssertEqual(workspace.history.count, 500, "Control: all 500 are listed")
        XCTAssertFalse(workspace.olderHistoryExists)
        let page = texts(of: LibraryPanel(page: .history).environmentObject(workspace))
        XCTAssertTrue(page.contains { $0.contains("question 499") }, "Control: the oldest row is listed")
        XCTAssertFalse(page.contains { $0.contains("not listed or searched") }, "A notice with nothing older")
    }

    /// One more than the limit: the history shows the newest 500 and the notice. Deleting a row keeps the notice,
    /// since older answers are still saved; once the vault holds no more than 500, a reload drops it.
    func test501SavedAnswersShowTheNewest500AndTheNotice() async throws {
        try await seed(Vault.historyLimit + 1)
        let history = try await Vault.open(at: service.url, keys: service.keys).sessions()
        XCTAssertEqual(history.entries.count, 500)
        XCTAssertTrue(history.hasOlderEntries)

        let saved = makeSaved()
        saved.consentToSave = true
        await saved.reload()
        XCTAssertEqual(saved.history.count, 500)
        XCTAssertEqual(saved.history.first?.question, "question 0")
        XCTAssertEqual(saved.history.last?.question, "question 499")
        XCTAssertTrue(saved.olderHistoryExists)

        try await saved.delete(try XCTUnwrap(saved.history.first))
        XCTAssertEqual(saved.history.count, 499)
        XCTAssertTrue(saved.olderHistoryExists, "Older answers are still saved after a row is deleted")
        await saved.reload()
        XCTAssertEqual(saved.history.count, 500, "The 501st answer now fits")
        XCTAssertFalse(saved.olderHistoryExists)
    }

    /// Erasing saved data clears the list, and the notice with it.
    func testErasingSavedDataDropsTheNotice() async throws {
        try await seed(Vault.historyLimit + 1)
        let saved = makeSaved()
        saved.consentToSave = true
        await saved.reload()
        XCTAssertTrue(saved.olderHistoryExists, "Control: more than 500 are saved")
        let outcome = try await saved.erase(keyWasMissing: false)
        XCTAssertEqual(outcome, .erased)
        XCTAssertTrue(saved.history.isEmpty)
        XCTAssertFalse(saved.olderHistoryExists)
    }

    /// Saving an answer refreshes the flag with the list: the 501st saved answer brings the notice.
    func testSavingThe501stAnswerBringsTheNotice() async throws {
        try await seed(Vault.historyLimit)
        let saved = makeSaved()
        saved.consentToSave = true
        saved.retention = 7
        await saved.reload()
        XCTAssertFalse(saved.olderHistoryExists)
        try await saved.saveAnswer(entry("newest"), stillWanted: { true })
        XCTAssertEqual(saved.history.first?.question, "newest")
        XCTAssertEqual(saved.history.count, 500)
        XCTAssertTrue(saved.olderHistoryExists)
    }

    /// Every label and string value in `view`'s accessibility tree.
    private func texts<Content: View>(of view: Content) -> [String] {
        let window = AccessibilityTree.host(view.frame(width: 700), size: NSSize(width: 740, height: 900), in: self)
        var found: [String] = []
        let valueSelector = NSSelectorFromString("accessibilityValue")
        func visit(_ node: AnyObject) {
            if let label = node.accessibilityLabel?() ?? nil, !label.isEmpty {
                found.append(label)
            }
            if node.responds(to: valueSelector),
               let value = node.perform(valueSelector)?.takeUnretainedValue() as? String, !value.isEmpty {
                found.append(value)
            }
            for child in (node.accessibilityChildren?() ?? nil) ?? [] {
                visit(child as AnyObject)
            }
        }
        for child in window.contentView?.accessibilityChildren() ?? [] {
            visit(child as AnyObject)
        }
        return found
    }

    func testTheHistoryPageStatesTheLimitWhenOlderAnswersAreSaved() throws {
        let workspace = makeWorkspace()
        workspace.consentToSave = true
        // The list and flag are set directly, as a reload would leave them; the tests above read a real vault.
        workspace.saved.history = (0..<Vault.historyLimit).map { entry("question \($0)") }
        workspace.saved.olderHistoryExists = true
        let full = texts(of: LibraryPanel(page: .history).environmentObject(workspace))
        let search = try XCTUnwrap(full.firstIndex(of: "Search questions or responses"), "No search field:\n\(full)")
        let shown = try XCTUnwrap(full.firstIndex(of: notice), "No limit notice:\n\(full.prefix(20))")
        XCTAssertLessThan(search, shown, "The notice is not under the search field")
        let firstRow = try XCTUnwrap(full.firstIndex { $0.contains("question 0") }, "No rows")
        XCTAssertLessThan(shown, firstRow, "The notice is not above the list")

        workspace.saved.olderHistoryExists = false
        let whole = texts(of: LibraryPanel(page: .history).environmentObject(workspace))
        XCTAssertFalse(whole.contains(notice), "The notice shows with nothing older saved")
        XCTAssertTrue(whole.contains { $0.contains("question 0") }, "Control: the rows are still listed")
    }
}
