// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI
import XCTest
@testable import NexusDesktop

/// Renders the production view into its own test window. Fixtures replace the vault,
/// provider, verifier and preferences. No microphone, screen capture or real profile is used.
@MainActor
final class StudioRenderTests: WorkspaceTestCase {
    func testAllSidebarPagesRenderInAnAppKitWindow() async throws {
        guard ProcessInfo.processInfo.environment["NEXUS_RENDER_STUDIO"] == "1" else {
            throw XCTSkip("Opt in with NEXUS_RENDER_STUDIO=1 in a graphical macOS session.")
        }
        _ = NSApplication.shared
        let studio = makeWorkspace()
        let view = NSHostingView(rootView: StudioWindow().environmentObject(studio))
        let window = NSWindow(contentRect: NSRect(x: 80, y: 80, width: 1180, height: 790),
                              styleMask: [.titled, .resizable, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.title = "NEXUS AI"
        window.contentView = view
        window.orderFront(nil)
        defer { window.close() }
        let destination = ProcessInfo.processInfo.environment["NEXUS_RENDER_DIRECTORY"].map {
            URL(fileURLWithPath: $0, isDirectory: true)
        }
        if let destination { try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true) }
        for page in Page.allCases {
            studio.page = page
            try await Task.sleep(nanoseconds: 350_000_000)
            window.displayIfNeeded()
            view.layoutSubtreeIfNeeded()
            let bounds = view.bounds
            XCTAssertGreaterThan(bounds.width, 700)
            let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: bounds))
            view.cacheDisplay(in: bounds, to: bitmap)
            let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
            XCTAssertGreaterThan(png.count, 10_000, "Empty render for " + page.rawValue)
            if let destination, [.dashboard, .live, .coding].contains(page) {
                let name = page.rawValue.lowercased().replacingOccurrences(of: " ", with: "-") + ".png"
                try png.write(to: destination.appendingPathComponent(name), options: .atomic)
            }
        }
    }
}
