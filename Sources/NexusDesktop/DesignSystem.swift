// Copyright (c) 2026 Vineet Bhatt
import AppKit
import NexusCapture
import SwiftUI

// MARK: - Colour tokens

/// The studio's colours. Calm and neutral: a light canvas with white cards in Light, graphite in
/// Dark, hairline borders, solid "ink" for the main action, and one green accent for positive states
/// and selection. Every token adapts to the appearance, and fills and borders get stronger when
/// Increase Contrast is on.
enum NexusTheme {
    /// The space between a page's header, its cards and the message strip.
    static let cardSpacing: CGFloat = 20

    /// The one accent, NEXUS green: positive states, selection, and the control tint. Dark enough in
    /// Light for 11-point text on a tinted pill.
    static let accent = adaptive(light: NSColor(red: 0.0, green: 0.44, blue: 0.28, alpha: 1),
                                 dark: NSColor(red: 0.32, green: 0.83, blue: 0.57, alpha: 1))
    /// The page behind the cards.
    static let canvas = adaptive(light: NSColor(red: 0.969, green: 0.969, blue: 0.973, alpha: 1),
                                 dark: NSColor(red: 0.078, green: 0.082, blue: 0.090, alpha: 1))
    /// Cards, panels and other raised surfaces.
    static let surface = adaptive(light: NSColor.white,
                                  dark: NSColor(red: 0.125, green: 0.129, blue: 0.141, alpha: 1))
    /// A quiet fill for secondary buttons, chips, text fields and wells.
    static let well = adaptive(light: NSColor(white: 0, alpha: 0.045), dark: NSColor(white: 1, alpha: 0.07),
                               highContrastLight: NSColor(white: 0, alpha: 0.08),
                               highContrastDark: NSColor(white: 1, alpha: 0.12))
    /// The same fill, a step stronger, for a pressed control or a disabled main action.
    static let wellStrong = adaptive(light: NSColor(white: 0, alpha: 0.09), dark: NSColor(white: 1, alpha: 0.13),
                                     highContrastLight: NSColor(white: 0, alpha: 0.15),
                                     highContrastDark: NSColor(white: 1, alpha: 0.2))
    /// Borders and dividers.
    static let hairline = adaptive(light: NSColor(white: 0, alpha: 0.09), dark: NSColor(white: 1, alpha: 0.10),
                                   highContrastLight: NSColor(white: 0, alpha: 0.45),
                                   highContrastDark: NSColor(white: 1, alpha: 0.5))
    /// The fill of the main action: near-black in Light, near-white in Dark.
    static let ink = adaptive(light: NSColor(red: 0.086, green: 0.090, blue: 0.098, alpha: 1),
                              dark: NSColor(red: 0.945, green: 0.949, blue: 0.957, alpha: 1))
    /// Text and symbols on `ink`.
    static let onInk = adaptive(light: NSColor.white,
                                dark: NSColor(red: 0.078, green: 0.082, blue: 0.090, alpha: 1))
    /// Red for capture and for destructive actions, dark enough in Light for text on a red-tinted pill.
    static let danger = adaptive(light: NSColor(red: 0.70, green: 0.10, blue: 0.10, alpha: 1),
                                 dark: NSColor(red: 1.0, green: 0.42, blue: 0.38, alpha: 1))
    /// Orange for warnings, dark enough in Light for text on a white card or a well.
    static let warning = adaptive(light: NSColor(red: 0.62, green: 0.32, blue: 0.0, alpha: 1),
                                  dark: NSColor(red: 1.0, green: 0.70, blue: 0.30, alpha: 1))
    /// The ring round a focused field drawn in a well: the system's keyboard focus colour, which
    /// follows the user's accent colour, at full strength. macOS gives that colour at half strength,
    /// which with the default accent computes to about 2.2:1 on a white card in Light and 2.5:1 in
    /// Dark, under the 3:1 a focus indicator needs (WCAG 1.4.11; ContrastAuditTests).
    static let focusRing = Color(nsColor: NSColor(name: nil) { _ in
        NSColor.keyboardFocusIndicatorColor.withAlphaComponent(1)
    })
    /// A soft shadow under cards in Light; none in Dark, where borders separate surfaces.
    static let shadow = adaptive(light: NSColor(white: 0, alpha: 0.05), dark: NSColor(white: 0, alpha: 0))
    /// The app mark's tile and stroke, as in the owner's `assets/mark.svg` (#142b28, #b5edaa).
    static let brandTile = Color(red: 20 / 255, green: 43 / 255, blue: 40 / 255)
    static let brandStroke = Color(red: 181 / 255, green: 237 / 255, blue: 170 / 255)

    private static func adaptive(light: NSColor, dark: NSColor, highContrastLight: NSColor? = nil,
                                 highContrastDark: NSColor? = nil) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let names: [NSAppearance.Name] = [.aqua, .darkAqua, .accessibilityHighContrastAqua,
                                              .accessibilityHighContrastDarkAqua]
            switch appearance.bestMatch(from: names) {
            case .accessibilityHighContrastDarkAqua:
                return highContrastDark ?? dark
            case .accessibilityHighContrastAqua:
                return highContrastLight ?? light
            case .darkAqua:
                return dark
            default:
                return light
            }
        })
    }
}

// MARK: - App mark

/// The owner's mark from `assets/mark.svg`, drawn to fill its frame.
struct Insignia: View {
    var body: some View {
        Canvas { context, size in
            let width = size.width
            let height = size.height
            let tile = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: width * 0.23,
                            style: .continuous)
            context.fill(tile, with: .color(NexusTheme.brandTile))
            var path = Path()
            path.move(to: CGPoint(x: width * 0.209, y: height * 0.720))
            path.addLine(to: CGPoint(x: width * 0.388, y: height * 0.275))
            path.addLine(to: CGPoint(x: width * 0.612, y: height * 0.720))
            path.addLine(to: CGPoint(x: width * 0.791, y: height * 0.275))
            let stroke = StrokeStyle(lineWidth: width * 0.076, lineCap: .round, lineJoin: .round)
            context.stroke(path, with: .color(NexusTheme.brandStroke), style: stroke)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Surfaces

extension View {
    /// A raised card: the surface colour, a hairline border and, in Light, a soft shadow under the
    /// card only, not under its text.
    func surfaceCard(cornerRadius: CGFloat = 14) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background {
            shape
                .fill(NexusTheme.surface)
                .shadow(color: NexusTheme.shadow, radius: 3, x: 0, y: 1)
        }
        .overlay(shape.strokeBorder(NexusTheme.hairline, lineWidth: 1))
    }

    /// A sunken area inside a card, for text fields, transcripts, code and quoted text.
    func wellBackground(cornerRadius: CGFloat = 10) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background(NexusTheme.well, in: shape)
            .overlay(shape.strokeBorder(NexusTheme.hairline, lineWidth: 1))
    }

    /// The system focus ring colour, at full strength, as a border over a field drawn in a well,
    /// while it has keyboard focus. The well's own background draws none.
    func wellFocusRing(_ focused: Bool, cornerRadius: CGFloat = 8) -> some View {
        overlay {
            if focused {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(NexusTheme.focusRing, lineWidth: 2)
            }
        }
    }

    /// A small capsule behind status text, badges and chips. A tint colours it faintly.
    func pillBackground(tint: Color? = nil) -> some View {
        background(tint.map { $0.opacity(0.12) } ?? NexusTheme.well, in: Capsule())
            .overlay(Capsule().strokeBorder(tint.map { $0.opacity(0.28) } ?? NexusTheme.hairline, lineWidth: 1))
    }

    /// The main action in a group: solid ink.
    func primaryActionButton() -> some View {
        buttonStyle(PrimaryActionButtonStyle())
    }

    /// Any other button: a quiet fill with a hairline border.
    func secondaryActionButton() -> some View {
        buttonStyle(SecondaryActionButtonStyle())
    }

    /// Soft edge under the toolbar while content scrolls, on macOS 26 and later.
    @ViewBuilder
    func softTopScrollEdge() -> some View {
        if #available(macOS 26.0, *) {
            self.scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            self
        }
    }
}

/// A card with an optional title. The title is a heading for assistive apps.
struct Card<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !title.isEmpty {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard()
    }
}

/// A small label in capitals: the eyebrow over a hero, a metric's name, or a section of the answer
/// panel. Field labels inside cards stay in sentence case. Assistive apps get the text as written:
/// a capitalised word can be spelled out letter by letter.
struct SectionLabel: View {
    let text: String
    var tint: Color?

    init(_ text: String, tint: Color? = nil) {
        self.text = text
        self.tint = tint
    }

    var body: some View {
        Text(verbatim: text.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .tracking(0.6)
            .foregroundStyle(tint ?? .secondary)
            .accessibilityLabel(text)
    }
}

/// A one-point line in the hairline colour.
struct HairlineDivider: View {
    var body: some View {
        Rectangle()
            .fill(NexusTheme.hairline)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

// MARK: - Buttons

/// Solid ink with inverted text. While disabled it turns into a neutral fill with secondary text,
/// so its label stays readable. Small controls get a smaller size.
struct PrimaryActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize

    func makeBody(configuration: Configuration) -> some View {
        let small = controlSize == .small || controlSize == .mini
        let shape = RoundedRectangle(cornerRadius: small ? 7 : 9, style: .continuous)
        let fill = isEnabled ? NexusTheme.ink.opacity(configuration.isPressed ? 0.78 : 1) : NexusTheme.wellStrong
        return configuration.label
            .font(.system(size: small ? 12 : 13, weight: .semibold))
            .foregroundStyle(isEnabled ? AnyShapeStyle(NexusTheme.onInk) : AnyShapeStyle(.secondary))
            .padding(.horizontal, small ? 10 : 14)
            .padding(.vertical, small ? 5 : 7)
            .background(fill, in: shape)
            .contentShape(shape)
    }
}

/// A quiet fill with a hairline border. A destructive role turns the text red.
struct SecondaryActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize

    func makeBody(configuration: Configuration) -> some View {
        let small = controlSize == .small || controlSize == .mini
        let shape = RoundedRectangle(cornerRadius: small ? 7 : 9, style: .continuous)
        return configuration.label
            .font(.system(size: small ? 12 : 13, weight: .medium))
            .foregroundStyle(labelStyle(role: configuration.role))
            .padding(.horizontal, small ? 10 : 13)
            .padding(.vertical, small ? 5 : 7)
            .background(configuration.isPressed ? NexusTheme.wellStrong : NexusTheme.well, in: shape)
            .overlay(shape.strokeBorder(NexusTheme.hairline, lineWidth: 1))
            .contentShape(shape)
    }

    private func labelStyle(role: ButtonRole?) -> AnyShapeStyle {
        if !isEnabled {
            return AnyShapeStyle(.secondary)
        }
        return role == .destructive ? AnyShapeStyle(NexusTheme.danger) : AnyShapeStyle(.primary)
    }
}

/// A compact suggestion or copy chip: a capsule with primary text, secondary while disabled.
struct ChipButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(isEnabled ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(configuration.isPressed ? NexusTheme.wellStrong : NexusTheme.well, in: Capsule())
            .overlay(Capsule().strokeBorder(NexusTheme.hairline, lineWidth: 1))
            .contentShape(Capsule())
    }
}

// MARK: - Status

/// Three dots that step while an answer is generated. Still when Reduce Motion is on.
struct AIThinkingDots: View {
    var tint: Color = NexusTheme.accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.16, paused: reduceMotion)) { context in
            let step = reduceMotion ? 0 : Int(context.date.timeIntervalSinceReferenceDate / 0.32) % 3
            HStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(tint)
                        .frame(width: 4.5, height: 4.5)
                        .opacity(step == index ? 1 : 0.3)
                        .animation(.easeInOut(duration: 0.25), value: step)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A coloured dot and a short status text in a pill.
struct StatusPill: View {
    let text: String
    var dot: Color = .secondary

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(dot)
                .frame(width: 6, height: 6)
                .accessibilityHidden(true)
            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .pillBackground()
    }
}

/// One line of a status list: a symbol, a label, and a value with a coloured dot.
struct StatusRow: View {
    let icon: String
    let label: String
    let value: String
    var dot: Color = .secondary

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(.secondary)
                .frame(width: 20)
                .accessibilityHidden(true)
            Text(label)
            Spacer(minLength: 12)
            HStack(spacing: 6) {
                Circle()
                    .fill(dot)
                    .frame(width: 6, height: 6)
                Text(value)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(.vertical, 2)
        // One element, read as "Inference, No compatible model in Ollama."
        .accessibilityElement(children: .combine)
    }
}

/// Whether anything is being captured: a red dot and "Capturing", or "Capture off". In the toolbar
/// it draws no pill of its own; on macOS 26 and later the toolbar also leaves it out of the glass
/// background it shares between neighbouring items, so it does not read as a button.
struct CaptureIndicator: View {
    @ObservedObject var capture: CaptureController
    var inToolbar = false

    var body: some View {
        let active = capture.isMicrophoneActive || capture.isScreenActive || capture.isSystemAudioActive
        HStack(spacing: 6) {
            Circle()
                .fill(active ? NexusTheme.danger : Color.secondary.opacity(0.6))
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text(active ? "Capturing" : "Capture off")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(active ? NexusTheme.danger : .secondary)
        }
        .padding(.horizontal, inToolbar ? 4 : 10)
        .padding(.vertical, 4)
        .background {
            if !inToolbar {
                Capsule()
                    .fill(active ? NexusTheme.danger.opacity(0.12) : NexusTheme.well)
                    .overlay(Capsule().strokeBorder(active ? NexusTheme.danger.opacity(0.28) : NexusTheme.hairline,
                                                    lineWidth: 1))
            }
        }
    }
}

// MARK: - Warnings

/// Warnings in one faintly orange box: each a triangle and its words in primary text, then an
/// optional action. The triangle and the words carry the meaning; the colour repeats it.
/// Assistive apps hear "Warning:" before each, which the triangle says to the eye.
struct WarningCallout<Action: View>: View {
    let texts: [String]
    @ViewBuilder var action: Action

    init(_ text: String, @ViewBuilder action: () -> Action = { EmptyView() }) {
        self.init([text], action: action)
    }

    init(_ texts: [String], @ViewBuilder action: () -> Action = { EmptyView() }) {
        self.texts = texts
        self.action = action()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(texts.enumerated()), id: \.offset) { _, text in
                Label {
                    Text(text)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(NexusTheme.warning)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Warning: " + text)
            }
            if Action.self != EmptyView.self {
                action
                    .padding(.leading, 28)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NexusTheme.warning.opacity(0.08), in: shape)
        .overlay(shape.strokeBorder(NexusTheme.warning.opacity(0.3), lineWidth: 1))
    }
}

// MARK: - Fields

/// A text field in a well, like the studio's other inputs, as wide as its container allows, with
/// the system focus ring colour as a border while it has keyboard focus.
struct WellFieldStyle: ViewModifier {
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .focused($focused)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .wellBackground(cornerRadius: 8)
            .wellFocusRing(focused)
    }
}

/// A multi-line text box in a well, such as the Knowledge page's profile and job description, with a hint while
/// it is empty, and the system focus ring colour as a border while it has keyboard focus, as the prompt boxes
/// draw (MOCK-FOCUS). The hint is drawn behind the text, so clicks reach the editor, and assistive apps read only
/// the editor's `name`.
struct HintedWellEditor: View {
    @Binding var text: String
    let hint: String
    let height: CGFloat
    /// What assistive apps read for the box.
    let name: String
    @FocusState private var focused: Bool

    var body: some View {
        TextEditor(text: $text)
            .font(.body)
            .scrollContentBackground(.hidden)
            .focused($focused)
            .padding(8)
            .frame(height: height)
            .background(alignment: .topLeading) {
                if text.isEmpty {
                    // The editor's text starts 5 points in from its own edge.
                    Text(hint)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 13)
                        .padding(.top, 8)
                        .padding(.trailing, 16)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .wellBackground(cornerRadius: 10)
            .wellFocusRing(focused, cornerRadius: 10)
            .accessibilityLabel(name)
    }
}

// MARK: - Generating

/// The thinking dots and words, "Generating" unless given others, in the accent colour, while an
/// answer is generated. In a pill in the toolbar, the answer panel and the Response card's route
/// badge; plain beside the Dashboard's Stop button.
struct GeneratingIndicator: View {
    var text = "Generating"
    var inPill = true

    var body: some View {
        let label = HStack(spacing: 6) {
            AIThinkingDots()
            Text(verbatim: text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(NexusTheme.accent)
        }
        Group {
            if inPill {
                label
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .pillBackground(tint: NexusTheme.accent)
            } else {
                label
            }
        }
        // The dots are hidden from assistive apps, so other words need "Generating" said for them.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text == "Generating" ? text : "Generating, " + text)
    }
}
