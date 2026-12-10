// Copyright (c) 2026 Vineet Bhatt
//
// Real screenshots of the studio and the answer panel, for a person (or a reviewer) to look at.
// Opt-in: NEXUS_RENDER_STUDIO=1 and NEXUS_RENDER_DIRECTORY=<folder>, in a graphical session where the
// test runner may record the screen (System Settings > Privacy & Security > Screen & System Audio
// Recording). The windows are shown and captured one at a time with ScreenCaptureKit, so materials,
// translucency and the toolbar look as they do in the app, unlike an offscreen render. Only the
// test's own windows are captured, never the rest of the screen.
// Mocked: `WorkspaceTestCase` supplies a temporary vault, fake engine, fake runner and fake key store,
// and speech is fed straight to the capture controller. No microphone, model or network is used.
import AppKit
import CoreGraphics
import ImageIO
import ScreenCaptureKit
import SwiftUI
import UniformTypeIdentifiers
import XCTest
@testable import NexusCapture
@testable import NexusDesktop

@MainActor
final class StudioScreenshotTests: WorkspaceTestCase {
    private func destination() throws -> URL {
        let environment = ProcessInfo.processInfo.environment
        guard environment["NEXUS_RENDER_STUDIO"] == "1", let path = environment["NEXUS_RENDER_DIRECTORY"] else {
            throw XCTSkip("Opt in with NEXUS_RENDER_STUDIO=1 and NEXUS_RENDER_DIRECTORY=<folder>.")
        }
        guard CGPreflightScreenCaptureAccess() else {
            throw XCTSkip("The test runner may not record the screen, so its windows cannot be captured.")
        }
        let folder = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Captures `window` alone, without its shadow, at the display's scale, and writes a PNG.
    private func capture(_ window: NSWindow, to file: URL) async throws {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        let target = try XCTUnwrap(content.windows.first { $0.windowID == CGWindowID(window.windowNumber) },
                                   "ScreenCaptureKit does not list the test window")
        let filter = SCContentFilter(desktopIndependentWindow: target)
        let configuration = SCStreamConfiguration()
        let scale = window.backingScaleFactor
        configuration.width = Int(window.frame.width * scale)
        configuration.height = Int(window.frame.height * scale)
        configuration.showsCursor = false
        configuration.ignoreShadowsSingleWindow = true
        // A capture started right after another one sometimes fails to start; it works on a retry.
        var image: CGImage?
        for attempt in 1...3 {
            do {
                image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
                break
            } catch where attempt < 3 {
                try await Task.sleep(nanoseconds: 700_000_000)
            }
        }
        let captured = try XCTUnwrap(image)
        let type = UTType.png.identifier as CFString
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(file as CFURL, type, 1, nil))
        CGImageDestinationAddImage(destination, captured, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination), "Could not write " + file.lastPathComponent)
    }

    private func settle(_ window: NSWindow) async throws {
        try await Task.sleep(nanoseconds: 600_000_000)
        window.displayIfNeeded()
    }

    private func hear(_ studio: Workspace, _ text: String, from source: String, final: Bool) {
        let update = TranscriptUpdate(segment: UUID(), text: text, language: "en-US", final: final)
        studio.capture.receive(update, source: source)
    }

    func testScreenshotsOfEveryPageInLightAndDark() async throws {
        let folder = try destination()
        _ = NSApplication.shared
        let studio = makeWorkspace()
        let controller = NSHostingController(rootView: StudioWindow().environmentObject(studio))
        controller.sceneBridgingOptions = [.toolbars, .title]
        let window = NSWindow(contentRect: NSRect(x: 60, y: 60, width: 1180, height: 790),
                              styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.toolbarStyle = .unifiedCompact
        window.contentViewController = controller
        window.setContentSize(NSSize(width: 1180, height: 790))
        window.orderFront(nil)
        defer {
            window.close()
        }
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            window.appearance = NSAppearance(named: appearance)
            for page in Page.allCases {
                studio.page = page
                try await settle(window)
                let file = page.rawValue.lowercased().replacingOccurrences(of: " ", with: "-") + "-\(name).png"
                try await capture(window, to: folder.appendingPathComponent(file))
            }
        }

        // The Live page while listening, with a spoken question under review (DESK-R1).
        studio.authorized = true
        hear(studio, "We store events in Postgres.", from: TranscriptLine.systemAudio, final: true)
        hear(studio, "How would you make the reads faster?", from: TranscriptLine.systemAudio, final: true)
        hear(studio, "I would start with an index.", from: TranscriptLine.microphone, final: true)
        hear(studio, "And how would you keep the index small", from: TranscriptLine.systemAudio, final: false)
        studio.reviewSpokenQuestion()
        studio.page = .live
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            window.appearance = NSAppearance(named: appearance)
            try await settle(window)
            try await capture(window, to: folder.appendingPathComponent("live-review-\(name).png"))
        }
        // The narrowest window the studio allows.
        window.setContentSize(NSSize(width: 740, height: 790))
        window.appearance = NSAppearance(named: .aqua)
        try await settle(window)
        try await capture(window, to: folder.appendingPathComponent("live-review-narrow-light.png"))
    }

    func testScreenshotsOfTheAnswerPanelInLightAndDark() async throws {
        let folder = try destination()
        let studio = makeWorkspace()
        studio.authorized = true
        hear(studio, "Thanks for joining.", from: TranscriptLine.systemAudio, final: true)
        hear(studio, "How would you design a URL shortener?", from: TranscriptLine.systemAudio, final: true)
        hear(studio, "I would start with the write path", from: TranscriptLine.microphone, final: false)
        studio.ask("How would you design a URL shortener?", as: .technical, page: .live)
        await finish(studio)
        let controller = AnswerPanelController(savedFrameName: "NEXUS AI Answer Panel screenshot " + UUID().uuidString)
        let panel = controller.prepare(for: studio)
        panel.setFrame(NSRect(x: 200, y: 200, width: 380, height: 480), display: true)
        panel.orderFront(nil)
        defer {
            panel.close()
        }
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            panel.appearance = NSAppearance(named: appearance)
            try await settle(panel)
            try await capture(panel, to: folder.appendingPathComponent("answer-panel-\(name).png"))
        }
    }
}
