// Copyright (c) 2026 Vineet Bhatt
//
// No concealment (CLAUDE.md, hard rules): no window of the app may be hidden from screen
// sharing or recording.
// A source check, not a behaviour test: it reads the files under Sources and runs no app code.
// It fails if any source file, comments included, names an API that hides a window from
// capture. Behaviour tests of each window's sharing state belong with that window.
import Foundation
import XCTest

final class ConcealmentPolicyTests: XCTestCase {
    /// Lower-cased names of the APIs that hide a window from screen capture: AppKit's
    /// `NSWindow.sharingType` and its `SharingType`, the Objective-C constant, Core Graphics'
    /// "none" sharing state, and the private SkyLight call. Matching is case-insensitive.
    static let forbidden = [
        "sharingtype",
        "nswindowsharingnone",
        "kcgwindowsharingnone",
        "cgssetwindowsharingstate",
    ]

    /// The forbidden names found in `text`.
    static func violations(in text: String) -> [String] {
        let lowered = text.lowercased()
        return forbidden.filter { lowered.contains($0) }
    }

    private var sources: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources")
    }

    private func sourceFiles() throws -> [URL] {
        let keys: [URLResourceKey] = [.isRegularFileKey]
        let walker = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: keys)
        let found = try XCTUnwrap(walker, "Sources was not found")
        var files: [URL] = []
        for case let url as URL in found where ["swift", "m", "h", "c"].contains(url.pathExtension) {
            files.append(url)
        }
        return files
    }

    func testNoSourceFileHidesAWindowFromCapture() throws {
        let files = try sourceFiles()
        let names = Set(files.map(\.lastPathComponent))
        // Guard against a vacuous pass: the scan must reach the app and the capture code.
        XCTAssertTrue(names.contains("NexusApp.swift"), "The scan did not reach Sources/NexusDesktop")
        XCTAssertTrue(names.contains("CaptureController.swift"), "The scan did not reach Sources/NexusCapture")
        XCTAssertGreaterThan(files.count, 20)

        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            let found = Self.violations(in: text)
            let path = file.path.replacingOccurrences(of: sources.path + "/", with: "Sources/")
            XCTAssertEqual(found, [], "\(path) names an API that hides a window from screen capture")
        }
    }

    /// The matcher itself: it must catch each way of writing the call and leave ordinary code alone.
    func testTheCheckCatchesEachSpellingAndIgnoresOrdinaryCode() {
        let caught = [
            "panel.sharingType = .none",
            "window.sharingType = NSWindow.SharingType(rawValue: 0)!",
            "[window setSharingType:NSWindowSharingNone];",
            "let state = kCGWindowSharingNone",
            "CGSSetWindowSharingState(connection, number, 0)",
        ]
        for line in caught {
            XCTAssertFalse(Self.violations(in: line).isEmpty, "Missed: \(line)")
        }
        let ordinary = [
            "panel.level = .floating",
            "excludesCurrentProcessAudio = true",
            "let picker = SCContentSharingPicker.shared",
            "// Stays visible in screen shares and recordings.",
        ]
        for line in ordinary {
            XCTAssertEqual(Self.violations(in: line), [], "Flagged ordinary code: \(line)")
        }
    }
}
