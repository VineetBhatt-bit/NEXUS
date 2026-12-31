// Copyright (c) 2026 Vineet Bhatt
//
// STO-10: the vault lists at most `Vault.historyLimit` (500) saved answers, and the History page says so
// once it shows that many. Mocked: a temporary vault with an in-memory key, a fake engine and a private
// UserDefaults suite (see TestDoubles.swift); the vault itself is real. The page test reads SwiftUI's
// accessibility tree with the view hosted offscreen, as CapturePauseRenderTests does; how the notice looks
// is not checked.
import AppKit
import NexusStorage
import SwiftUI
import XCTest
@testable import NexusDesktop

@MainActor
final class HistoryLimitTests: WorkspaceTestCase {
    private let notice = "Showing the latest 500 sessions. Older ones are not listed or searched."

    func testTheNoticeAppearsOnlyAtTheLimit() {
        XCTAssertEqual(Vault.historyLimit, 500)
        XCTAssertNil(LibraryPanel.historyLimitText(shown: 0))
        XCTAssertNil(LibraryPanel.historyLimitText(shown: 499))
        XCTAssertEqual(LibraryPanel.historyLimitText(shown: 500), notice)
    }

    /// The vault holds more than the limit: the history shows the newest 500 and the notice applies.
    func testMoreSavedAnswersThanTheLimitShowTheNewest500AndTheNotice() async throws {
        let vault = try Vault.open(at: service.url, keys: service.keys)
        let now = Date()
        // Numbered from the newest: 0 is a minute old, 500 is 501 minutes old.
        for number in 0...Vault.historyLimit {
            try await vault.save(entry("question \(number)", date: now - Double(number + 1) * 60))
        }
        let saved = makeSaved()
        saved.consentToSave = true
        await saved.reload()

        XCTAssertEqual(saved.history.count, 500)
        XCTAssertEqual(saved.history.first?.question, "question 0")
        XCTAssertEqual(saved.history.last?.question, "question 499")
        XCTAssertEqual(LibraryPanel.historyLimitText(shown: saved.history.count), notice)

        // One fewer saved answer than the limit: every one is listed, with no notice.
        try await saved.delete(try XCTUnwrap(saved.history.first))
        await saved.reload()
        XCTAssertEqual(saved.history.count, 500, "The 501st answer now fits")
        try await saved.delete(try XCTUnwrap(saved.history.first))
        await saved.reload()
        XCTAssertEqual(saved.history.count, 499)
        XCTAssertNil(LibraryPanel.historyLimitText(shown: saved.history.count))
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

    func testTheHistoryPageStatesTheLimitWhenItIsReached() throws {
        let workspace = makeWorkspace()
        workspace.consentToSave = true
        // The list is set directly, as a reload would leave it; the vault test above reads a real vault.
        workspace.saved.history = (0..<Vault.historyLimit).map { entry("question \($0)") }
        let full = texts(of: LibraryPanel(page: .history).environmentObject(workspace))
        let search = try XCTUnwrap(full.firstIndex(of: "Search questions or responses"), "No search field:\n\(full)")
        let shown = try XCTUnwrap(full.firstIndex(of: notice), "No limit notice:\n\(full.prefix(20))")
        XCTAssertLessThan(search, shown, "The notice is not under the search field")
        let firstRow = try XCTUnwrap(full.firstIndex { $0.contains("question 0") }, "No rows")
        XCTAssertLessThan(shown, firstRow, "The notice is not above the list")

        workspace.saved.history.removeLast()
        let fewer = texts(of: LibraryPanel(page: .history).environmentObject(workspace))
        XCTAssertFalse(fewer.contains(notice), "The notice shows below the limit")
        XCTAssertTrue(fewer.contains { $0.contains("question 0") }, "Control: the rows are still listed")
    }
}
