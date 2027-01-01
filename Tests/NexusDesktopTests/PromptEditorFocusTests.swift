// Copyright (c) 2026 Vineet Bhatt
//
// MOCK-FOCUS: the Mock studio's "Your response" box (a PromptEditor), and the Knowledge page's profile and job
// description editors (a HintedWellEditor each), draw the wells' focus ring while they have keyboard focus,
// and only then. The real MockPanel and LibraryPanel are hosted in an offscreen window that is never shown, a
// box's text view is made the window's first responder, and the box's surroundings are drawn into a bitmap
// (cacheDisplay). The ring's colour is read from a reference drawing of `wellFocusRing`, in the same process
// and appearance, and counted in square points. Mocked: `WorkspaceTestCase` supplies a temporary vault, fake
// engine, runner, key store and capture service.
//
// What this shows: SwiftUI draws a border in the ring's colour round the focused box, of a ring's area, and
// none round it (or round the page's other box) otherwise. What it cannot show: how the ring looks in a shown,
// active window, in Light and Dark, or with Increase Contrast; that Tab or a click gives the box focus (the test
// sets the first responder directly); or the ring's contrast. Those stay on-screen checks
// (docs/ON_SCREEN_CHECKS.md, Part 14).
import AppKit
import SwiftUI
import XCTest
@testable import NexusDesktop

@MainActor
final class PromptEditorFocusTests: WorkspaceTestCase {
    /// A ring 2 points wide round a box over 300 points wide covers well over 1,000 square points; the
    /// insertion point, about 2 by 17, covers under 50.
    private let ringArea: CGFloat = 500

    private func offscreenWindow(for view: some View, size: NSSize) -> (NSWindow, NSHostingView<AnyView>) {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: AnyView(view))
        let window = NSWindow(contentRect: NSRect(origin: CGPoint(x: 200, y: 200), size: size),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        addTeardownBlock {
            MainActor.assumeIsolated {
                window.close()
            }
        }
        return (window, host)
    }

    private func drawing(of host: NSView, in rect: NSRect) throws -> NSBitmapImageRep {
        host.layoutSubtreeIfNeeded()
        host.window?.displayIfNeeded()
        let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: rect))
        host.cacheDisplay(in: rect, to: bitmap)
        return bitmap
    }

    private func pixels(_ bitmap: NSBitmapImageRep) -> [NSColor] {
        var found: [NSColor] = []
        for x in 0..<bitmap.pixelsWide {
            for y in 0..<bitmap.pixelsHigh {
                if let colour = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) {
                    found.append(colour)
                }
            }
        }
        return found
    }

    private func same(_ one: NSColor, _ other: NSColor) -> Bool {
        abs(one.redComponent - other.redComponent) < 0.02
            && abs(one.greenComponent - other.greenComponent) < 0.02
            && abs(one.blueComponent - other.blueComponent) < 0.02
    }

    /// The ring's colour as `wellFocusRing` draws it here: the commonest colour of a ring round white.
    private func ringColour() async throws -> NSColor {
        let reference = Color.white.frame(width: 120, height: 60).wellFocusRing(true)
        let (_, host) = offscreenWindow(for: reference, size: NSSize(width: 120, height: 60))
        try await Task.sleep(nanoseconds: 100_000_000)
        let white = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
        let found = commonestColour(other: white, in: try drawing(of: host, in: host.bounds))
        return try XCTUnwrap(found, "The reference ring drew nothing")
    }

    /// The commonest colour in `bitmap` other than `other`, an sRGB colour, each colour counted by its 8-bit
    /// components.
    private func commonestColour(other: NSColor, in bitmap: NSBitmapImageRep) -> NSColor? {
        var counts: [Int: Int] = [:]
        var colours: [Int: NSColor] = [:]
        for colour in pixels(bitmap) where !same(colour, other) {
            let red = Int((colour.redComponent * 255).rounded())
            let green = Int((colour.greenComponent * 255).rounded())
            let blue = Int((colour.blueComponent * 255).rounded())
            let key = red << 16 | green << 8 | blue
            counts[key, default: 0] += 1
            colours[key] = colour
        }
        return counts.max { $0.value < $1.value }.flatMap { colours[$0.key] }
    }

    /// How many square points of `area` in `host` are drawn in the ring's colour.
    private func ringPoints(of host: NSView, in area: NSRect, colour: NSColor) throws -> CGFloat {
        let scale = host.window?.backingScaleFactor ?? 1
        let matching = pixels(try drawing(of: host, in: area)).filter { same($0, colour) }
        return CGFloat(matching.count) / (scale * scale)
    }

    private func textView(in view: NSView, holding text: String) -> NSTextView? {
        if let found = view as? NSTextView, found.string == text {
            return found
        }
        for child in view.subviews {
            if let found = textView(in: child, holding: text) {
                return found
            }
        }
        return nil
    }

    /// The box round `box` with a margin, where its well and ring are drawn.
    private func area(round box: NSTextView, in host: NSView) -> NSRect {
        let field: NSView = box.enclosingScrollView ?? box
        return field.convert(field.bounds, to: host).insetBy(dx: -16, dy: -16).intersection(host.bounds)
    }

    /// The ring's area round a box before it has keyboard focus, while it has it, and after it gave it up, and
    /// round another box on the page while the first has it.
    private struct Rings {
        var before: CGFloat
        var focused: CGFloat
        var after: CGFloat
        var otherWhileFocused: CGFloat
    }

    private func rings(focusing box: NSTextView, other: NSRect?, in window: NSWindow, host: NSView,
                       colour: NSColor) async throws -> Rings {
        let area = area(round: box, in: host)
        XCTAssertGreaterThan(area.width, 300, "Control: the box is as wide as the card")
        let before = try ringPoints(of: host, in: area, colour: colour)
        XCTAssertTrue(window.makeFirstResponder(box), "Control: the box took keyboard focus")
        try await Task.sleep(nanoseconds: 300_000_000)
        let focused = try ringPoints(of: host, in: area, colour: colour)
        let otherWhileFocused = try other.map { try ringPoints(of: host, in: $0, colour: colour) } ?? 0
        XCTAssertTrue(window.makeFirstResponder(nil), "Control: the box gave up keyboard focus")
        try await Task.sleep(nanoseconds: 300_000_000)
        let after = try ringPoints(of: host, in: area, colour: colour)
        return Rings(before: before, focused: focused, after: after, otherWhileFocused: otherWhileFocused)
    }

    /// Regression (MOCK-FOCUS): PromptEditor had no focus state, so the box drew no ring when focused.
    func testTheMockResponseBoxDrawsTheFocusRingOnlyWhileFocused() async throws {
        let ring = try await ringColour()
        let workspace = makeWorkspace()
        let response = "A response only this box holds"
        workspace.candidate = response
        let page = MockPanel().environmentObject(workspace).frame(width: 720)
        let (window, host) = offscreenWindow(for: page, size: NSSize(width: 760, height: 1_600))
        try await Task.sleep(nanoseconds: 200_000_000)
        host.layoutSubtreeIfNeeded()
        let box = try XCTUnwrap(textView(in: host, holding: response), "No text view holds the response")

        let found = try await rings(focusing: box, other: nil, in: window, host: host, colour: ring)

        XCTAssertLessThan(found.before, ringArea, "A ring before the box had focus")
        XCTAssertGreaterThan(found.focused, ringArea, "No focus ring round the focused box")
        XCTAssertLessThan(found.after, ringArea, "The ring stayed after focus left the box")
    }

    /// Regression (MOCK-FOCUS, the rest): the Knowledge page's profile and job description editors drew no focus
    /// ring. Each draws it while it has focus, and only round itself.
    func testTheProfileAndJobDescriptionEditorsDrawTheFocusRingOnlyWhileFocused() async throws {
        let ring = try await ringColour()
        let workspace = makeWorkspace()
        let profile = "Profile facts only this box holds"
        let job = "A job description only this box holds"
        workspace.profile = profile
        workspace.jobDescription = job
        let page = VStack(spacing: 16) {
            LibraryPanel(page: .knowledge)
        }
        .environmentObject(workspace)
        .frame(width: 720)
        let (window, host) = offscreenWindow(for: page, size: NSSize(width: 760, height: 1_600))
        try await Task.sleep(nanoseconds: 200_000_000)
        host.layoutSubtreeIfNeeded()
        let profileBox = try XCTUnwrap(textView(in: host, holding: profile), "No text view holds the profile")
        let jobBox = try XCTUnwrap(textView(in: host, holding: job), "No text view holds the job description")
        let boxes = [("profile", profileBox, jobBox), ("job description", jobBox, profileBox)]

        for (name, box, other) in boxes {
            let otherArea = area(round: other, in: host)
            XCTAssertFalse(otherArea.intersects(area(round: box, in: host)), "Control: the boxes are apart")
            let found = try await rings(focusing: box, other: otherArea, in: window, host: host, colour: ring)

            XCTAssertLessThan(found.before, ringArea, "A ring round the \(name) box before it had focus")
            XCTAssertGreaterThan(found.focused, ringArea, "No focus ring round the focused \(name) box")
            XCTAssertLessThan(found.otherWhileFocused, ringArea, "A ring round the other box while the \(name) box "
                              + "had focus")
            XCTAssertLessThan(found.after, ringArea, "The ring stayed after focus left the \(name) box")
        }
    }
}
