// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI
import NexusCapture

// MARK: - Theme Palette

/// Shared colour tokens for the liquid-glass visual system.
enum NexusTheme {
    static let mint = Color(red: 0.45, green: 0.87, blue: 0.62)
    static let neon = Color(red: 0.72, green: 0.94, blue: 0.72)
    static let deep = Color(red: 0.055, green: 0.125, blue: 0.125)
    static let midGreen = Color(red: 0.095, green: 0.225, blue: 0.205)
    static let surface = Color(red: 0.068, green: 0.15, blue: 0.14)
    static let cyan = Color(red: 0.30, green: 0.80, blue: 0.88)
    static let violet = Color(red: 0.56, green: 0.44, blue: 0.92)
    static let rose = Color(red: 0.88, green: 0.38, blue: 0.56)

    /// High-contrast emerald mint for foreground text in both Light and Dark appearance.
    static let adaptiveMint = Color(
        nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return isDark
                ? NSColor(red: 0.45, green: 0.87, blue: 0.62, alpha: 1.0)
                : NSColor(red: 0.09, green: 0.48, blue: 0.32, alpha: 1.0)
        }
    )

    /// High-contrast cyan/teal for foreground text in both Light and Dark appearance.
    static let adaptiveCyan = Color(
        nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return isDark
                ? NSColor(red: 0.35, green: 0.84, blue: 0.92, alpha: 1.0)
                : NSColor(red: 0.06, green: 0.45, blue: 0.58, alpha: 1.0)
        }
    )
}

// MARK: - App Insignia

struct Insignia: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let rect = CGRect(origin: .zero, size: size)
            ctx.fill(Path(roundedRect: rect, cornerRadius: w * 0.26), with: .color(NexusTheme.surface))
            var path = Path()
            let segments: [(Double, Double, Double, Double)] = [
                (0.22, 0.71, 0.39, 0.29),
                (0.39, 0.29, 0.60, 0.71),
                (0.60, 0.71, 0.78, 0.29)
            ]
            for (a, b, c, d) in segments {
                path.move(to: CGPoint(x: w * a, y: h * b))
                path.addLine(to: CGPoint(x: w * c, y: h * d))
            }
            ctx.stroke(
                path,
                with: .color(Color(red: 0.70, green: 0.94, blue: 0.65)),
                style: StrokeStyle(lineWidth: w * 0.075, lineCap: .round)
            )
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Native Liquid Glass Modifiers

extension View {
    /// Applies Apple's native Liquid Glass effect on macOS 26+ with a refined
    /// multi-layer frosted glass fallback on macOS 14–15.
    @ViewBuilder
    func liquidGlassCapsule(tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            let base = tint.map { Glass.regular.tint($0) } ?? Glass.regular
            let glass = interactive ? base.interactive() : base
            self.glassEffect(glass, in: Capsule())
        } else {
            self
                .background {
                    ZStack {
                        Capsule().fill(.ultraThinMaterial)
                        if let tint {
                            Capsule().fill(tint.opacity(0.14))
                        }
                    }
                }
                .overlay(
                    Capsule().strokeBorder(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.24),
                                (tint ?? .white).opacity(0.12),
                                .white.opacity(0.05)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.75
                    )
                )
        }
    }

    /// Applies a clear refractive glass lens effect for sculptural UI figures.
    @ViewBuilder
    func liquidGlassLens<S: InsettableShape>(in shape: S, tint: Color? = nil) -> some View {
        if #available(macOS 26.0, *) {
            let base = tint.map { Glass.clear.tint($0) } ?? Glass.clear
            self.glassEffect(base, in: shape)
        } else {
            self
                .background(.ultraThinMaterial.opacity(0.65), in: shape)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.40),
                                (tint ?? NexusTheme.cyan).opacity(0.20),
                                .white.opacity(0.08)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                )
        }
    }

    /// Prominent liquid-glass button treatment on macOS 26+ with bordered-prominent fallback.
    @ViewBuilder
    func glassProminentButton() -> some View {
        if #available(macOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent)
        }
    }

    /// Secondary liquid-glass button treatment on macOS 26+ with bordered fallback.
    @ViewBuilder
    func glassSecondaryButton() -> some View {
        if #available(macOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.bordered)
        }
    }

    /// Soft glass edge blur beneath the top toolbar on macOS 26+.
    @ViewBuilder
    func softTopScrollEdge() -> some View {
        if #available(macOS 26.0, *) {
            self.scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            self
        }
    }
}

/// Wraps grouped glass elements in `GlassEffectContainer` on macOS 26+ so adjacent
/// capsules blend and morph fluidly.
struct GlassCluster<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder var content: Content

    init(spacing: CGFloat = 10, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

// MARK: - Ambient Atmospheric Backdrop

/// Luminous drifting caustics behind the workspace so frosted and liquid-glass layers
/// catch subtle emerald, cyan, and violet refraction.
struct AmbientGlow: View {
    var active: Bool = false
    var capturing: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let interval = reduceMotion ? 1.0 : (active ? 1.0 / 30.0 : 1.0 / 12.0)
        TimelineView(.animation(minimumInterval: interval, paused: reduceMotion)) { context in
            let t = reduceMotion ? 0.0 : context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let w = size.width
                let h = size.height
                let boost = active ? 1.35 : (capturing ? 1.15 : 1.0)
                let primaryColor = capturing && !active ? NexusTheme.cyan : NexusTheme.mint
                let blobs: [(Color, Double, Double, Double, Double)] = [
                    (
                        primaryColor,
                        0.20 + 0.08 * sin(t * 0.28),
                        0.18 + 0.06 * cos(t * 0.22),
                        max(w, h) * (active ? 0.48 : 0.40),
                        (active ? 0.16 : 0.09) * boost
                    ),
                    (
                        NexusTheme.cyan,
                        0.78 + 0.09 * cos(t * 0.20),
                        0.38 + 0.09 * sin(t * 0.17),
                        max(w, h) * (active ? 0.42 : 0.34),
                        (active ? 0.14 : 0.08) * boost
                    ),
                    (
                        NexusTheme.violet,
                        0.52 + 0.12 * sin(t * 0.14),
                        0.82 + 0.06 * cos(t * 0.24),
                        max(w, h) * 0.36,
                        active ? 0.11 : 0.06
                    )
                ]
                for (color, xf, yf, diameter, alpha) in blobs {
                    let rect = CGRect(
                        x: xf * w - diameter / 2,
                        y: yf * h - diameter / 2,
                        width: diameter,
                        height: diameter
                    )
                    ctx.fill(Circle().path(in: rect), with: .color(color.opacity(alpha)))
                }
            }
        }
        .blur(radius: 85)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Animated Signal Waveform

/// Smooth harmonic waveform field rendered via `TimelineView` with zero `@State` churn.
struct SignalField: View {
    var animating: Bool = false
    var audioLevel: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let interval = reduceMotion ? 1.0 : (animating ? 1.0 / 60.0 : 1.0 / 20.0)
        TimelineView(.animation(minimumInterval: interval, paused: reduceMotion)) { context in
            let rawTime = reduceMotion ? 0.0 : context.date.timeIntervalSinceReferenceDate
            let t = animating ? rawTime * 1.9 : rawTime * 0.45
            Canvas { ctx, size in
                let w = size.width
                let h = size.height
                let levelBoost = min(0.14, max(0, audioLevel) * 0.14)
                for row in 0..<38 {
                    var line = Path()
                    let z = Double(row) / 37.0
                    let amp = (animating ? 0.20 + 0.05 * sin(t * 1.4 + z * 2.1) : 0.15) + levelBoost
                    for step in 0...128 {
                        let x = Double(step) / 128.0
                        let envelope = exp(-pow((x - 0.56) * 2.1, 2))
                        let wave = sin(x * 8.2 + z * 3.6 + t) * envelope * amp
                        let crest = cos(x * 11.4 - z * 1.9 + t * 0.4) * 0.038
                        let y = (0.14 + z * 0.72 + wave + crest) * h
                        let point = CGPoint(x: x * w, y: y)
                        if step == 0 {
                            line.move(to: point)
                        } else {
                            line.addLine(to: point)
                        }
                    }
                    let brightness = (animating ? 0.34 + 0.34 * z + 0.12 * sin(t + z) : 0.26 + 0.28 * z)
                    let tint = Color(red: 0.56 + z * 0.18, green: 0.90, blue: 0.72 + (1 - z) * 0.14)
                    ctx.stroke(
                        line,
                        with: .color(tint.opacity(brightness)),
                        lineWidth: animating ? 1.1 : 0.9
                    )
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Liquid Glass AI Figure

/// Sculptural, responsive liquid-glass orb/figure that breathes calmly when idle,
/// ripples with live audio amplitude, and shifts into luminous flow during AI inference.
struct LiquidGlassFigure: View {
    var active: Bool = false
    var capturing: Bool = false
    var audioLevel: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let interval = reduceMotion ? 1.0 : (active || capturing ? 1.0 / 45.0 : 1.0 / 20.0)
        TimelineView(.animation(minimumInterval: interval, paused: reduceMotion)) { context in
            let rawTime = reduceMotion ? 0.0 : context.date.timeIntervalSinceReferenceDate
            let speed = active ? 1.65 : (capturing ? 1.15 : 0.55)
            let t = rawTime * speed
            let audioScale = 1.0 + min(0.14, max(0, audioLevel) * 0.18)

            ZStack {
                // Soft outer refractive aura
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                (active ? NexusTheme.cyan : NexusTheme.mint).opacity(active ? 0.48 : 0.28),
                                NexusTheme.violet.opacity(active ? 0.26 : 0.12),
                                .clear
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: 96
                        )
                    )
                    .scaleEffect(audioScale * (active ? 1.08 + 0.04 * sin(t * 2.0) : 1.0))

                // Morphing harmonic liquid-glass membranes and orbiting droplets
                Canvas { ctx, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let baseR = min(size.width, size.height) * 0.34 * audioScale

                    for layer in 0..<3 {
                        let phaseOffset = Double(layer) * 2.09
                        let layerRadius = baseR * (1.0 - Double(layer) * 0.16)
                        let path = morphingBlobPath(
                            center: center,
                            radius: layerRadius,
                            time: t + phaseOffset,
                            amplitude: active ? 0.13 : 0.075
                        )
                        let gradient = Gradient(colors: [
                            NexusTheme.neon.opacity(0.34 - Double(layer) * 0.05),
                            NexusTheme.cyan.opacity(0.30 - Double(layer) * 0.04),
                            NexusTheme.violet.opacity(0.24 - Double(layer) * 0.04)
                        ])
                        ctx.fill(
                            path,
                            with: .linearGradient(
                                gradient,
                                startPoint: CGPoint(x: 0, y: 0),
                                endPoint: CGPoint(x: size.width, y: size.height)
                            )
                        )
                        ctx.stroke(
                            path,
                            with: .linearGradient(
                                Gradient(colors: [
                                    .white.opacity(0.45 - Double(layer) * 0.08),
                                    NexusTheme.cyan.opacity(0.22),
                                    .white.opacity(0.10)
                                ]),
                                startPoint: CGPoint(x: 0, y: 0),
                                endPoint: CGPoint(x: size.width, y: size.height)
                            ),
                            lineWidth: 1.15
                        )
                    }

                    // Orbital glass satellite droplets
                    let orbitCount = active || capturing ? 3 : 2
                    for idx in 0..<orbitCount {
                        let angle = t * (idx.isMultiple(of: 2) ? 0.9 : -0.7) + Double(idx) * 2.1
                        let orbitR = baseR * (1.14 + 0.08 * sin(t + Double(idx)))
                        let dropR = max(3.0, min(size.width, size.height) * (idx == 0 ? 0.038 : 0.026))
                        let pt = CGPoint(
                            x: center.x + cos(angle) * orbitR - dropR,
                            y: center.y + sin(angle) * orbitR - dropR
                        )
                        let dropRect = CGRect(x: pt.x, y: pt.y, width: dropR * 2, height: dropR * 2)
                        ctx.fill(
                            Circle().path(in: dropRect),
                            with: .color((idx == 0 ? NexusTheme.neon : NexusTheme.cyan).opacity(0.55))
                        )
                        ctx.stroke(
                            Circle().path(in: dropRect),
                            with: .color(.white.opacity(0.60)),
                            lineWidth: 0.75
                        )
                    }
                }

                // Inner native Liquid Glass optical lens disc with specular caustic rim
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    .white.opacity(0.28),
                                    NexusTheme.mint.opacity(active ? 0.24 : 0.12),
                                    .clear
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 68, height: 68)
                        .liquidGlassLens(in: Circle(), tint: active ? NexusTheme.mint : NexusTheme.cyan)
                        .overlay(
                            Circle()
                                .trim(from: 0.55, to: 0.92)
                                .stroke(
                                    LinearGradient(
                                        colors: [.clear, .white.opacity(0.65), .clear],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    ),
                                    lineWidth: 1.4
                                )
                                .padding(2)
                        )

                    Image(systemName: active ? "sparkles" : (capturing ? "waveform" : "cpu"))
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, NexusTheme.neon],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .symbolEffect(.pulse, isActive: active || capturing)
                }
                .scaleEffect(active ? 1.04 + 0.03 * sin(t * 3.0) : audioScale)
            }
        }
        .accessibilityHidden(true)
    }

    private func morphingBlobPath(
        center: CGPoint,
        radius: CGFloat,
        time: Double,
        amplitude: Double
    ) -> Path {
        let steps = 72
        var path = Path()
        for i in 0...steps {
            let angle = (Double(i) / Double(steps)) * .pi * 2.0
            let waveA = sin(angle * 3.0 + time * 1.4) * amplitude
            let waveB = cos(angle * 5.0 - time * 0.9) * (amplitude * 0.45)
            let r = radius * CGFloat(1.0 + waveA + waveB)
            let pt = CGPoint(
                x: center.x + cos(angle) * r,
                y: center.y + sin(angle) * r
            )
            if i == 0 {
                path.move(to: pt)
            } else {
                path.addLine(to: pt)
            }
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Glass Card

/// Frosted-glass content container with specular rim refraction and soft depth shadow.
struct Card<Content: View>: View {
    let title: String
    var glowColor: Color = NexusTheme.mint
    @ViewBuilder var content: Content

    init(_ title: String, glow: Color = NexusTheme.mint, @ViewBuilder content: () -> Content) {
        self.title = title
        self.glowColor = glow
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            if !title.isEmpty {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.07), .clear, glowColor.opacity(0.03)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            .white.opacity(0.22),
                            glowColor.opacity(0.14),
                            .white.opacity(0.05)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: glowColor.opacity(0.07), radius: 14, x: 0, y: 5)
    }
}

// MARK: - Glass Divider

struct GlassDivider: View {
    var body: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [.clear, .white.opacity(0.12), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(height: 1)
    }
}

// MARK: - AI Thinking Dots

/// Three animated dots rendered via `TimelineView` (no Combine timer warnings).
struct AIThinkingDots: View {
    var tint: Color = NexusTheme.mint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.16, paused: reduceMotion)) { context in
            let step = reduceMotion ? 0 : Int(context.date.timeIntervalSinceReferenceDate / 0.32) % 3
            HStack(spacing: 3.5) {
                ForEach(0..<3, id: \.self) { index in
                    let isHot = step == index
                    Circle()
                        .fill(tint)
                        .frame(width: 5, height: 5)
                        .scaleEffect(isHot ? 1.45 : 0.78)
                        .opacity(isHot ? 1.0 : 0.38)
                        .shadow(color: tint.opacity(isHot ? 0.65 : 0), radius: 4)
                        .animation(.easeInOut(duration: 0.25), value: step)
                }
            }
        }
    }
}

// MARK: - Model Status Badge

struct ModelStatusBadge: View {
    let status: String
    let modelName: String?

    var body: some View {
        let label = modelName.map { name -> String in
            let short = name.components(separatedBy: ":").first ?? name
            return short.count > 22 ? String(short.prefix(20)) + "…" : short
        } ?? (status.isEmpty ? "No model" : status)
        let ready = modelName != nil
        HStack(spacing: 6) {
            Circle()
                .fill(ready ? Color.green : Color.orange)
                .frame(width: 7, height: 7)
                .shadow(color: ready ? .green.opacity(0.7) : .orange.opacity(0.6), radius: 4)
            Text(label)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .liquidGlassCapsule(tint: ready ? NexusTheme.mint : .orange)
    }
}

// MARK: - Status Row

struct StatusRow: View {
    let icon: String
    let label: String
    let value: String
    var dot: Color = .secondary

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 20)
            Text(label)
            Spacer(minLength: 12)
            HStack(spacing: 6) {
                Circle()
                    .fill(dot)
                    .frame(width: 6, height: 6)
                    .shadow(color: dot.opacity(0.55), radius: 3)
                Text(value)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }
}

// MARK: - Capture Indicator

struct CaptureIndicator: View {
    @ObservedObject var capture: CaptureController

    var body: some View {
        let active = capture.isMicrophoneActive || capture.isScreenActive || capture.isSystemAudioActive
        HStack(spacing: 5) {
            if active {
                Circle()
                    .fill(Color.red)
                    .frame(width: 7, height: 7)
                    .shadow(color: .red.opacity(0.75), radius: 4)
            }
            Label(active ? "Capturing" : "Capture off", systemImage: active ? "record.circle.fill" : "circle")
                .foregroundStyle(active ? Color.red : .secondary)
                .font(.callout)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .liquidGlassCapsule(tint: active ? .red : nil)
    }
}
