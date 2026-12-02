// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI
import XCTest
@testable import NexusCapture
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

        // The Live page with a spoken question under review (DESK-R1): heard lines are fed straight
        // to the capture controller, so no microphone or recognizer is used.
        studio.authorized = true
        let heard: [(String, String, Bool)] = [
            (TranscriptLine.systemAudio, "We store events in Postgres.", true),
            (TranscriptLine.systemAudio, "How would you make the reads faster?", true),
            (TranscriptLine.microphone, "I would start with an index.", true),
            (TranscriptLine.systemAudio, "And how would you keep the index small when the table keeps growing "
                + "every day for several years", false)
        ]
        for (source, text, final) in heard {
            let update = TranscriptUpdate(segment: UUID(), text: text, language: "en-US", final: final)
            studio.capture.receive(update, source: source)
        }
        studio.reviewSpokenQuestion()
        let review = try XCTUnwrap(studio.spokenReview)
        var cloud = studio.config
        cloud.mode = .cloud
        cloud.cloudConsent = true
        cloud.cloudContext = []
        studio.config = cloud
        studio.page = .live
        // The narrowest window the studio allows, so the review is drawn as cramped as it gets.
        window.setContentSize(NSSize(width: 740, height: 790))
        try await Task.sleep(nanoseconds: 350_000_000)
        window.displayIfNeeded()
        view.layoutSubtreeIfNeeded()
        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        XCTAssertGreaterThan(png.count, 10_000, "Empty render of the spoken-question review")
        if let destination {
            try png.write(to: destination.appendingPathComponent("live-review.png"), options: .atomic)
        }

        XCTAssertEqual(view.bounds.width, 740, "Control: the Live page was drawn at the narrowest window")

        // The card on its own, so all of it is in the picture, at the width it gets in the narrowest
        // window: 740 points, less the sidebar's ideal 212 and the page's 26-point padding each side.
        let narrowestCardWidth: CGFloat = 740 - 212 - 2 * 26
        let card = NSHostingView(rootView: SpokenQuestionCard(capture: studio.capture, review: review)
            .environmentObject(studio)
            .frame(width: narrowestCardWidth)
            .padding(20))
        let size = card.fittingSize
        XCTAssertGreaterThan(size.height, 400, "The card is missing or empty")
        let cardWindow = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled],
                                  backing: .buffered, defer: false)
        cardWindow.isReleasedWhenClosed = false
        cardWindow.contentView = card
        cardWindow.orderFront(nil)
        defer { cardWindow.close() }
        try await Task.sleep(nanoseconds: 350_000_000)
        card.layoutSubtreeIfNeeded()
        let cardBitmap = try XCTUnwrap(card.bitmapImageRepForCachingDisplay(in: card.bounds))
        card.cacheDisplay(in: card.bounds, to: cardBitmap)
        let cardPNG = try XCTUnwrap(cardBitmap.representation(using: .png, properties: [:]))
        XCTAssertGreaterThan(cardPNG.count, 10_000, "Empty render of the spoken-question card")
        if let destination {
            try cardPNG.write(to: destination.appendingPathComponent("spoken-card.png"), options: .atomic)
        }
    }
}
