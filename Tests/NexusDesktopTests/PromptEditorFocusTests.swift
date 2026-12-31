// Copyright (c) 2026 Vineet Bhatt
//
// MOCK-FOCUS: the Mock studio's "Your response" box (a PromptEditor) draws the wells' focus ring while it
// has keyboard focus. The real MockPanel is hosted in an offscreen window that is never shown, its text
// view is made the window's first responder, and the box's surroundings are drawn into a bitmap
// (cacheDisplay). The ring's colour is read from a reference drawing of `wellFocusRing`, in the same
// process and appearance. Mocked: `WorkspaceTestCase` supplies a temporary vault, fake engine, runner, key
// store and capture service. This is not an on-screen check: how the ring looks in a shown, active window
// stays one (docs/ON_SCREEN_CHECKS.md, Part 6).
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
        let field: NSView = box.enclosingScrollView ?? box
        // The box with a margin round it, where its well and ring are drawn.
        let area = field.convert(field.bounds, to: host).insetBy(dx: -16, dy: -16).intersection(host.bounds)
        XCTAssertGreaterThan(area.width, 300, "Control: the box is as wide as the card")

        let unfocused = try ringPoints(of: host, in: area, colour: ring)
        XCTAssertTrue(window.makeFirstResponder(box), "Control: the box took keyboard focus")
        try await Task.sleep(nanoseconds: 300_000_000)
        let focused = try ringPoints(of: host, in: area, colour: ring)
        XCTAssertTrue(window.makeFirstResponder(nil), "Control: the box gave up keyboard focus")
        try await Task.sleep(nanoseconds: 300_000_000)
        let left = try ringPoints(of: host, in: area, colour: ring)

        XCTAssertLessThan(unfocused, ringArea, "A ring before the box had focus")
        XCTAssertGreaterThan(focused, ringArea, "No focus ring round the focused box")
        XCTAssertLessThan(left, ringArea, "The ring stayed after focus left the box")
    }
}
