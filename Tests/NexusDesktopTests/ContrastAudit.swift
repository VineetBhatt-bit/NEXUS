// Copyright (c) 2026 Vineet Bhatt
//
// A contrast check of the studio's own colour pairs (release criterion 5), computed from the colours
// DesignSystem.swift defines and the macOS text colours the views use, in Light and Dark.
//
// Computed, not measured. Each colour is resolved in sRGB under the named appearance, and a
// translucent colour is blended over what it is drawn on in sRGB's encoded values, as Core Graphics
// blends into an sRGB surface. Antialiasing, font weight, the display and its colour profile are
// not modelled, and SwiftUI's `.secondary` text is taken to be `NSColor.secondaryLabelColor`.
// docs/ON_SCREEN_CHECKS.md Part 12 measures the drawn pixels; its results file must never be
// filled from these numbers.
import AppKit
import SwiftUI
import XCTest
@testable import NexusDesktop

/// An sRGB colour with alpha, each component from 0 to 1, gamma-encoded as sRGB stores it.
struct SRGBColour: Equatable, CustomStringConvertible {
    let red: Double
    let green: Double
    let blue: Double
    var alpha: Double = 1

    /// Six hexadecimal digits, as Digital Color Meter shows a colour (alpha left out).
    var hex: String {
        [red, green, blue].map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
    }

    var description: String {
        alpha < 1 ? hex + String(format: "@%.2f", alpha) : hex
    }
}

/// WCAG 2.2 relative luminance and contrast ratio (success criteria 1.4.3 and 1.4.11, whose
/// thresholds are the same as in WCAG 2.1).
enum WCAGContrast {
    /// One encoded sRGB component, linearised.
    static func linear(_ component: Double) -> Double {
        component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
    }

    /// The relative luminance of an opaque colour, from 0 (black) to 1 (white).
    static func luminance(_ colour: SRGBColour) -> Double {
        0.2126 * linear(colour.red) + 0.7152 * linear(colour.green) + 0.0722 * linear(colour.blue)
    }

    /// The contrast ratio of two opaque colours, from 1 to 21, whichever is lighter.
    static func ratio(_ first: SRGBColour, _ second: SRGBColour) -> Double {
        let lighter = max(luminance(first), luminance(second))
        let darker = min(luminance(first), luminance(second))
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// `top` drawn over the opaque `bottom`, scaled by `opacity` as SwiftUI's `.opacity` scales it.
    static func over(_ top: SRGBColour, _ bottom: SRGBColour, opacity: Double = 1) -> SRGBColour {
        let alpha = top.alpha * opacity
        func mix(_ upper: Double, _ lower: Double) -> Double {
            upper * alpha + lower * (1 - alpha)
        }
        return SRGBColour(red: mix(top.red, bottom.red), green: mix(top.green, bottom.green),
                          blue: mix(top.blue, bottom.blue))
    }
}

/// The appearances the check resolves colours in.
enum ContrastAppearance: String, CaseIterable {
    case light = "Light"
    case dark = "Dark"

    /// Whether the user's accent colour is macOS's default, which the focus colour follows. A pair
    /// that follows the accent is computed for the default only.
    static var usesDefaultAccent: Bool {
        UserDefaults.standard.object(forKey: "AppleAccentColor") == nil
    }

    var appearance: NSAppearance {
        // Both appearances ship with macOS.
        NSAppearance(named: self == .light ? .aqua : .darkAqua) ?? NSAppearance.currentDrawing()
    }

    /// `colour` resolved in sRGB under this appearance. A colour with no sRGB form, such as a pattern,
    /// fails the running test and resolves as black: reading its components would raise an exception
    /// and end the whole test run instead.
    func resolve(_ colour: NSColor) -> SRGBColour {
        var resolved = SRGBColour(red: 0, green: 0, blue: 0)
        appearance.performAsCurrentDrawingAppearance {
            guard let srgb = colour.usingColorSpace(.sRGB) else {
                XCTFail("\(colour) has no sRGB form under \(rawValue), so its contrast cannot be computed")
                return
            }
            resolved = SRGBColour(red: Double(srgb.redComponent), green: Double(srgb.greenComponent),
                                  blue: Double(srgb.blueComponent), alpha: Double(srgb.alphaComponent))
        }
        return resolved
    }

    func resolve(_ colour: Color) -> SRGBColour {
        resolve(NSColor(colour))
    }
}

/// What a pair is held to.
enum ContrastKind: String {
    /// Text under 18 point, or under 14 point bold: 4.5:1 (1.4.3).
    case text = "text"
    /// Text of at least 18 point, or 14 point bold: 3:1 (1.4.3).
    case largeText = "large text"
    /// A control's state or a graphic needed to understand the content: 3:1 (1.4.11).
    case graphic = "graphic"
    /// A control's edge or fill, needed at 3:1 only when nothing else, such as its label, its words
    /// or its place, shows where the control is (1.4.11). Whether that holds is a judgement.
    case boundary = "boundary"
    /// Decoration, a logo, or a symbol whose meaning the words beside it also give: no threshold.
    case decorative = "decorative"
    /// A greyed-out control's text: exempt (1.4.3), reported all the same.
    case inactive = "inactive"

    /// The ratio the pair needs, or nil when none applies.
    var threshold: Double? {
        switch self {
        case .text:
            return 4.5
        case .largeText, .graphic, .boundary:
            return 3
        case .decorative, .inactive:
            return nil
        }
    }
}

/// A colour and the opacity it is drawn with.
struct ContrastLayer {
    let colour: NSColor
    var opacity: Double = 1

    init(_ colour: NSColor, opacity: Double = 1) {
        self.colour = colour
        self.opacity = opacity
    }

    init(_ colour: Color, opacity: Double = 1) {
        self.init(NSColor(colour), opacity: opacity)
    }
}

/// One of the studio's colour pairs: a foreground drawn over a background, each a stack of layers
/// painted bottom first.
struct ContrastPair {
    let name: String
    let kind: ContrastKind
    let background: [ContrastLayer]
    let foreground: [ContrastLayer]
    /// Where the studio draws it.
    let usedFor: String
    /// Whether a colour of the pair follows the user's accent colour (System Settings, Appearance).
    var followsAccent = false

    /// The pair's two opaque colours under `appearance`: the background's layers, and the
    /// foreground's layers drawn over that background.
    func colours(in appearance: ContrastAppearance) -> (foreground: SRGBColour, background: SRGBColour) {
        func paint(_ layers: [ContrastLayer], over base: SRGBColour) -> SRGBColour {
            layers.reduce(base) { canvas, layer in
                WCAGContrast.over(appearance.resolve(layer.colour), canvas, opacity: layer.opacity)
            }
        }
        // Nothing in the studio is drawn over nothing: the window behind a page is its canvas.
        let base = appearance.resolve(NexusTheme.canvas)
        let background = paint(background, over: base)
        return (paint(foreground, over: background), background)
    }

    func ratio(in appearance: ContrastAppearance) -> Double {
        let pair = colours(in: appearance)
        return WCAGContrast.ratio(pair.foreground, pair.background)
    }
}

/// The studio's colour pairs, from DesignSystem.swift and the views that use its tokens.
enum StudioColourPairs {
    private static var card: [ContrastLayer] {
        [ContrastLayer(NexusTheme.surface)]
    }

    private static var page: [ContrastLayer] {
        [ContrastLayer(NexusTheme.canvas)]
    }

    private static var wellOnCard: [ContrastLayer] {
        card + [ContrastLayer(NexusTheme.well)]
    }

    private static func pill(_ tint: Color) -> [ContrastLayer] {
        card + [ContrastLayer(tint, opacity: 0.12)]
    }

    private static var warningBox: [ContrastLayer] {
        card + [ContrastLayer(NexusTheme.warning, opacity: 0.08)]
    }

    private static let primary = ContrastLayer(NSColor.labelColor)
    private static let secondary = ContrastLayer(NSColor.secondaryLabelColor)

    // The list is long because each pair is one line of the report.
    static var all: [ContrastPair] {
        [
            ContrastPair(name: "Primary text on a card", kind: .text, background: card, foreground: [primary],
                         usedFor: "card text, the message strip, checkbox labels"),
            ContrastPair(name: "Primary text on the page", kind: .text, background: page, foreground: [primary],
                         usedFor: "text outside cards"),
            ContrastPair(name: "Primary text in a well", kind: .text, background: wellOnCard, foreground: [primary],
                         usedFor: "typed text in fields, chips and secondary buttons"),
            ContrastPair(name: "Secondary text on a card", kind: .text, background: card, foreground: [secondary],
                         usedFor: "detail lines, field names, capture status, footnotes"),
            ContrastPair(name: "Secondary text on the page", kind: .text, background: page, foreground: [secondary],
                         usedFor: "the line under each page title"),
            ContrastPair(name: "Secondary text in a well or pill", kind: .text, background: wellOnCard,
                         foreground: [secondary], usedFor: "status pills, code language, latency"),
            ContrastPair(name: "Placeholder text in a field", kind: .text, background: wellOnCard,
                         foreground: [ContrastLayer(NSColor.placeholderTextColor)],
                         usedFor: "\u{201C}Full HTTPS endpoint\u{201D}, \u{201C}Model ID\u{201D}, the search field"),
            ContrastPair(name: "Main action label on ink", kind: .text, background: [ContrastLayer(NexusTheme.ink)],
                         foreground: [ContrastLayer(NexusTheme.onInk)],
                         usedFor: "\u{201C}Generate answer\u{201D}, \u{201C}Save provider\u{201D}"),
            ContrastPair(name: "Green text on a card", kind: .text, background: card,
                         foreground: [ContrastLayer(NexusTheme.accent)],
                         usedFor: "\u{201C}Generating\u{201D} beside Stop"),
            ContrastPair(name: "Green text on a green pill", kind: .text, background: pill(NexusTheme.accent),
                         foreground: [ContrastLayer(NexusTheme.accent)],
                         usedFor: "\u{201C}Generating\u{201D}, \u{201C}Preferred\u{201D}, "
                             + "the \u{201C}Question\u{201D} tag"),
            ContrastPair(name: "Red text on a secondary button", kind: .text, background: wellOnCard,
                         foreground: [ContrastLayer(NexusTheme.danger)],
                         usedFor: "\u{201C}Stop mic\u{201D}, \u{201C}Stop sharing\u{201D}, "
                             + "\u{201C}Delete everything\u{2026}\u{201D}"),
            ContrastPair(name: "Red text on a red pill", kind: .text, background: pill(NexusTheme.danger),
                         foreground: [ContrastLayer(NexusTheme.danger)],
                         usedFor: "\u{201C}Capturing\u{201D} in the answer panel"),
            ContrastPair(name: "Orange text on a card", kind: .text, background: card,
                         foreground: [ContrastLayer(NexusTheme.warning)],
                         usedFor: "a long question's count, the unfinished-answer note"),
            ContrastPair(name: "Orange text on an orange pill", kind: .text, background: pill(NexusTheme.warning),
                         foreground: [ContrastLayer(NexusTheme.warning)], usedFor: "\u{201C}Exceeds memory\u{201D}"),
            ContrastPair(name: "Primary text in a warning box", kind: .text, background: warningBox,
                         foreground: [primary], usedFor: "warning callouts"),
            ContrastPair(name: "Page title on the page (26 pt bold)", kind: .largeText, background: page,
                         foreground: [primary], usedFor: "every page's title"),
            ContrastPair(name: "Focus ring on a card", kind: .graphic, background: card,
                         foreground: [ContrastLayer(NexusTheme.focusRing)],
                         usedFor: "the ring round a focused field in a well", followsAccent: true),
            ContrastPair(name: "Focus ring on a well", kind: .graphic, background: wellOnCard,
                         foreground: [ContrastLayer(NexusTheme.focusRing)],
                         usedFor: "the same ring, against the field inside it", followsAccent: true),
            ContrastPair(name: "Warning symbol in a warning box", kind: .graphic, background: warningBox,
                         foreground: [ContrastLayer(NexusTheme.warning)], usedFor: "the triangle in warning callouts"),
            ContrastPair(name: "Audio level bar at full level", kind: .graphic, background: wellOnCard,
                         foreground: [ContrastLayer(NexusTheme.accent)], usedFor: "the Live page's audio level"),
            ContrastPair(name: "Field or button edge on a card", kind: .boundary, background: card,
                         foreground: [ContrastLayer(NexusTheme.well), ContrastLayer(NexusTheme.hairline)],
                         usedFor: "the hairline round fields, wells and secondary buttons"),
            ContrastPair(name: "Field or button fill on a card", kind: .boundary, background: card,
                         foreground: [ContrastLayer(NexusTheme.well)], usedFor: "fields, wells and secondary buttons"),
            ContrastPair(name: "Card edge on the page", kind: .decorative, background: page,
                         foreground: [ContrastLayer(NexusTheme.surface), ContrastLayer(NexusTheme.hairline)],
                         usedFor: "the hairline round cards"),
            ContrastPair(name: "Audio level bar at rest", kind: .decorative, background: wellOnCard,
                         foreground: [ContrastLayer(NexusTheme.accent, opacity: 0.35)],
                         usedFor: "the level's quietest bars; their height carries the level"),
            ContrastPair(name: "Third-level symbol on a card", kind: .decorative, background: card,
                         foreground: [ContrastLayer(NSColor.tertiaryLabelColor)],
                         usedFor: "the chevron on a Dashboard tile, whose name says where it goes"),
            ContrastPair(name: "Brand stroke on its tile", kind: .decorative,
                         background: [ContrastLayer(NexusTheme.brandTile)],
                         foreground: [ContrastLayer(NexusTheme.brandStroke)], usedFor: "the app mark (a logo)"),
            ContrastPair(name: "Disabled main action label", kind: .inactive,
                         background: card + [ContrastLayer(NexusTheme.wellStrong)], foreground: [secondary],
                         usedFor: "a greyed-out \u{201C}Generate answer\u{201D}"),
        ]
    }
}
