// Copyright (c) 2026 Vineet Bhatt
//
// Opt-in renders (NEXUS_RENDER_STUDIO=1, in a graphical session) of the permissions guide and the
// connection health card, written to NEXUS_RENDER_DIRECTORY when it is set. Mocked: the guide gets
// fixed states and the card a check made with fake probes. No permission is read or requested,
// and no service is reached.
import AppKit
import NexusCapture
import NexusVerification
import SwiftUI
import XCTest
@testable import NexusDesktop
// For `LocalModel`'s internal initialiser.
@testable import NexusIntelligence

@MainActor
final class OnboardingRenderTests: XCTestCase {
    private func render<Content: View>(_ view: Content, size: NSSize, name: String) async throws {
        guard ProcessInfo.processInfo.environment["NEXUS_RENDER_STUDIO"] == "1" else {
            throw XCTSkip("Opt in with NEXUS_RENDER_STUDIO=1 in a graphical macOS session.")
        }
        _ = NSApplication.shared
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height, alignment: .top)
            .background(NexusTheme.canvas))
        // The window keeps the size asked for instead of growing to the view's ideal size.
        host.sizingOptions = []
        let window = NSWindow(contentRect: NSRect(origin: CGPoint(x: 80, y: 80), size: size),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFront(nil)
        defer {
            window.close()
        }
        try await Task.sleep(nanoseconds: 350_000_000)
        window.displayIfNeeded()
        host.layoutSubtreeIfNeeded()
        let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        XCTAssertGreaterThan(png.count, 10_000, "Empty render of " + name)
        if let directory = ProcessInfo.processInfo.environment["NEXUS_RENDER_DIRECTORY"] {
            let folder = URL(fileURLWithPath: directory, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try png.write(to: folder.appendingPathComponent(name + ".png"), options: .atomic)
        }
    }

    func testThePermissionsGuideRenders() async throws {
        let states = CapturePermissionStates(microphone: .allowed, speechRecognition: .notYetAsked,
                                             screenRecording: .notGranted)
        try await render(PermissionsGuideView(states: states), size: NSSize(width: 540, height: 760),
                         name: "permissions-guide")
    }

    func testTheConnectionHealthCardRenders() async throws {
        let probes = ConnectionProbes(inventory: { _ in
            [LocalModel(name: "qwen3-coder:30b", size: 18_000_000_000, supportsVision: false)]
        }, hasAPIKey: { _ in
            false
        }, verifier: {
            VerifierAvailability.Status(state: .missing, reason: "The Docker CLI or the Colima nexus VM's socket "
                                        + "was not found. Start the nexus profile as docs/VERIFICATION.md describes.")
        })
        let health = ConnectionHealth(probes: probes)
        var config = InferenceConfiguration()
        config.localModel = "qwen3-coder:30b"
        config.cloudEndpoint = "https://api.example.com/v1/chat/completions"
        config.cloudModel = "fixture-model"
        await health.check(config)
        let card = ConnectionHealthView(health: health, config: config)
            .padding(26)
        try await render(card, size: NSSize(width: 760, height: 520), name: "connection-health")
    }
}
