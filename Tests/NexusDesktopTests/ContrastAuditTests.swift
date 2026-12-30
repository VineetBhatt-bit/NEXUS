// Copyright (c) 2026 Vineet Bhatt
//
// The contrast check of the studio's own colour pairs (ContrastAudit.swift, release criterion 5).
// Real tests: no fake is involved. The colours come from DesignSystem.swift and from macOS, resolved
// in process under the Light and Dark appearances.
//
// Computed, not measured: docs/ON_SCREEN_CHECKS.md Part 12 measures the pixels on screen, and its
// results file is never filled from these numbers. macOS's own text colours, and the focus colour,
// which follows the user's accent colour, are this Mac's (macOS 27 when written).
import AppKit
import SwiftUI
import XCTest
@testable import NexusDesktop

final class WCAGContrastTests: XCTestCase {
    private func colour(_ hex: Int, alpha: Double = 1) -> SRGBColour {
        SRGBColour(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                   blue: Double(hex & 0xFF) / 255, alpha: alpha)
    }

    /// The two values docs/ON_SCREEN_CHECKS.md Part 12 quotes for its own calculator.
    func testTheFormulaGivesTheKnownRatios() {
        XCTAssertEqual(WCAGContrast.ratio(colour(0x000000), colour(0xFFFFFF)), 21, accuracy: 0.001)
        XCTAssertEqual(WCAGContrast.ratio(colour(0x808080), colour(0xFFFFFF)), 3.95, accuracy: 0.005)
        XCTAssertEqual(WCAGContrast.ratio(colour(0xFFFFFF), colour(0x808080)), 3.95, accuracy: 0.005,
                       "The order of the two colours changed the ratio")
        XCTAssertEqual(WCAGContrast.ratio(colour(0x1D1D1F), colour(0x1D1D1F)), 1, accuracy: 0.0001)
    }

    /// Both sides of the 0.04045 knee of the sRGB curve.
    func testTheCurveIsLinearBelowTheKnee() {
        XCTAssertEqual(WCAGContrast.linear(0.04), 0.04 / 12.92, accuracy: 1e-9)
        XCTAssertEqual(WCAGContrast.linear(0.5), pow(0.555 / 1.055, 2.4), accuracy: 1e-9)
        XCTAssertEqual(WCAGContrast.luminance(colour(0xFFFFFF)), 1, accuracy: 1e-9)
    }

    func testATranslucentColourIsBlendedOverWhatItIsDrawnOn() {
        let half = WCAGContrast.over(colour(0x000000, alpha: 0.5), colour(0xFFFFFF))
        XCTAssertEqual(half.hex, "808080")
        let faded = WCAGContrast.over(colour(0x000000), colour(0xFFFFFF), opacity: 0.25)
        XCTAssertEqual(faded.hex, "BFBFBF", "An opacity does not scale the colour's alpha")
        XCTAssertEqual(half.alpha, 1, "A blend over an opaque colour is opaque")
    }

    func testEachKindHasItsThreshold() {
        XCTAssertEqual(ContrastKind.text.threshold, 4.5)
        XCTAssertEqual(ContrastKind.largeText.threshold, 3)
        XCTAssertEqual(ContrastKind.graphic.threshold, 3)
        XCTAssertEqual(ContrastKind.boundary.threshold, 3)
        XCTAssertNil(ContrastKind.decorative.threshold)
        XCTAssertNil(ContrastKind.inactive.threshold)
    }
}

@MainActor
final class StudioContrastTests: XCTestCase {
    /// The kinds whose pairs no colour may take under 3:1.
    private let heldToThreeToOne: Set<ContrastKind> = [.text, .largeText, .graphic]

    /// The pairs computed here: every pair under the default accent colour; otherwise those that do
    /// not follow the accent. `leftOut` names the others, so a test that leaves them out says so with
    /// XCTSkip instead of passing as if it had checked them.
    static func computed(usesDefaultAccent: Bool) -> (pairs: [ContrastPair], leftOut: [String]) {
        let all = StudioColourPairs.all
        let pairs = all.filter { usesDefaultAccent || !$0.followsAccent }
        let leftOut = all.filter { !usesDefaultAccent && $0.followsAccent }.map(\.name)
        return (pairs, leftOut)
    }

    private var pairs: [ContrastPair] {
        Self.computed(usesDefaultAccent: ContrastAppearance.usesDefaultAccent).pairs
    }

    /// Ends a test that checked every other pair as skipped, naming the pairs this Mac's accent colour
    /// left out, so a green run never stands for a check it did not make.
    private func skipIfPairsWereLeftOut() throws {
        let leftOut = Self.computed(usesDefaultAccent: ContrastAppearance.usesDefaultAccent).leftOut
        guard leftOut.isEmpty else {
            throw XCTSkip("Every other pair was checked. Not computed, because they follow the accent colour, "
                          + "which is not macOS's default here: " + leftOut.joined(separator: ", ") + ".")
        }
    }

    /// Regression (accessibility review, low): with a non-default accent colour the focus ring pairs were
    /// filtered out and the two tests below passed without checking them. They are now named, and those
    /// tests end as skipped.
    func testPairsLeftOutForTheAccentColourAreNamed() {
        let custom = Self.computed(usesDefaultAccent: false)
        XCTAssertEqual(custom.leftOut, ["Focus ring on a card", "Focus ring on a well"])
        XCTAssertFalse(custom.pairs.contains { $0.followsAccent })
        let standard = Self.computed(usesDefaultAccent: true)
        XCTAssertEqual(standard.leftOut, [])
        XCTAssertEqual(standard.pairs.count, StudioColourPairs.all.count)
    }

    /// Regression (accessibility review, low): a colour with no sRGB form raised an exception while its
    /// components were read, which ends the whole test run. It now fails the test that resolved it.
    func testAColourWithNoSRGBFormFailsTheTestInsteadOfCrashing() {
        let pattern = NSColor(patternImage: NSImage(size: NSSize(width: 2, height: 2)))
        XCTAssertNil(pattern.usingColorSpace(.sRGB), "Control: a pattern colour has an sRGB form")
        XCTExpectFailure("A pattern colour cannot be resolved in sRGB") {
            let resolved = ContrastAppearance.light.resolve(pattern)
            XCTAssertEqual(resolved.hex, "000000")
        }
    }

    /// One line of the report for `pair` under `appearance`.
    private func line(_ pair: ContrastPair, _ appearance: ContrastAppearance) -> String {
        let colours = pair.colours(in: appearance)
        let ratio = pair.ratio(in: appearance)
        let needs = pair.kind.threshold.map { String(format: "%.1f:1", $0) } ?? "none"
        let verdict: String
        if let threshold = pair.kind.threshold {
            verdict = ratio < threshold ? "UNDER" : "meets"
        } else {
            verdict = pair.kind.rawValue
        }
        return appearance.rawValue + " | " + pair.name + " | " + pair.kind.rawValue + " | "
            + colours.foreground.hex + " on " + colours.background.hex + " | "
            + String(format: "%.2f:1", ratio) + " | needs " + needs + " | " + verdict
    }

    func testColoursResolveAsTheDesignSystemDefinesThem() {
        // DesignSystem.swift: canvas (0.969, 0.969, 0.973) in Light and (0.078, 0.082, 0.090) in
        // Dark; accent (0, 0.44, 0.28) and (0.32, 0.83, 0.57).
        XCTAssertEqual(ContrastAppearance.light.resolve(NexusTheme.canvas).hex, "F7F7F8")
        XCTAssertEqual(ContrastAppearance.dark.resolve(NexusTheme.canvas).hex, "141517")
        XCTAssertEqual(ContrastAppearance.light.resolve(NexusTheme.accent).hex, "007047")
        XCTAssertEqual(ContrastAppearance.dark.resolve(NexusTheme.accent).hex, "52D491")
        XCTAssertEqual(ContrastAppearance.light.resolve(NexusTheme.well).alpha, 0.045, accuracy: 0.001)
    }

    /// Every pair of text, large text or a needed graphic is at least 3:1, in Light and Dark. A
    /// colour under 3:1 is changed (the focus ring was); one between 3:1 and its threshold is
    /// reported for the owner, below.
    func testNoTextOrNeededGraphicIsUnderThreeToOne() throws {
        for appearance in ContrastAppearance.allCases {
            for pair in pairs where heldToThreeToOne.contains(pair.kind) {
                XCTAssertGreaterThanOrEqual(pair.ratio(in: appearance), 3, line(pair, appearance))
            }
        }
        try skipIfPairsWereLeftOut()
    }

    /// The regression test for the focus ring: drawn at full strength it reaches 3:1 against the card
    /// and the field, in Light and Dark; macOS's focus colour at its own half strength did not.
    func testTheFocusRingReachesThreeToOne() throws {
        guard ContrastAppearance.usesDefaultAccent else {
            throw XCTSkip("The focus colour follows the accent colour; this is computed for macOS's default.")
        }
        let ring = StudioColourPairs.all.filter { $0.name.hasPrefix("Focus ring") }
        XCTAssertEqual(ring.count, 2, "Control: the focus ring pairs are missing")
        for appearance in ContrastAppearance.allCases {
            for pair in ring {
                XCTAssertGreaterThanOrEqual(pair.ratio(in: appearance), 3, line(pair, appearance))
            }
            let old = ContrastPair(name: "Focus ring at macOS's own strength", kind: .graphic,
                                   background: [ContrastLayer(NexusTheme.surface)],
                                   foreground: [ContrastLayer(NSColor.keyboardFocusIndicatorColor)],
                                   usedFor: "the ring before ContrastAuditTests")
            XCTAssertLessThan(old.ratio(in: appearance), 3,
                              "Control: the old ring passes, so this test no longer shows the fix")
        }
    }

    /// Every pair under its threshold, so a change in either direction is seen. Reported, not
    /// changed: the secondary text colour is the owner's decision (HANDOVER.md, POLISH-1), and
    /// macOS draws placeholders in the same black at half strength. Whether the edges and fills of
    /// fields and buttons need 3:1 depends on whether anything else shows where the control is
    /// (WCAG 1.4.11), which is the owner's judgement too.
    func testThePairsUnderTheirThresholdAreTheReportedOnes() throws {
        var report: [String] = []
        var under: [String] = []
        for appearance in ContrastAppearance.allCases {
            for pair in pairs {
                report.append(line(pair, appearance))
                if let threshold = pair.kind.threshold, pair.ratio(in: appearance) < threshold {
                    under.append(appearance.rawValue + ": " + pair.name)
                }
            }
        }
        print("Computed contrast of the studio's colour pairs, "
              + ProcessInfo.processInfo.operatingSystemVersionString + ":\n" + report.joined(separator: "\n"))
        XCTAssertEqual(under, [
            "Light: Secondary text on a card",
            "Light: Secondary text on the page",
            "Light: Secondary text in a well or pill",
            "Light: Placeholder text in a field",
            "Light: Field or button edge on a card",
            "Light: Field or button fill on a card",
            "Dark: Field or button edge on a card",
            "Dark: Field or button fill on a card",
        ], report.joined(separator: "\n"))
        try skipIfPairsWereLeftOut()
    }
}
