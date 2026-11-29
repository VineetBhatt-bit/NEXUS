// Copyright (c) 2026 Vineet Bhatt
import SwiftUI
import NexusCapture
import NexusIntelligence

struct Dashboard: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        let capturing = studio.capture.isMicrophoneActive
            || studio.capture.isScreenActive
            || studio.capture.isSystemAudioActive

        VStack(alignment: .leading, spacing: 22) {
            headerView

            heroBanner(capturing: capturing)

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 250), spacing: 15)],
                spacing: 15
            ) {
                ShortcutCard(
                    page: .coding,
                    detail: "Design a solution and run it against test cases.",
                    accent: NexusTheme.adaptiveCyan,
                    badge: studio.checking ? "Running" : nil
                ) {
                    studio.page = .coding
                }
                ShortcutCard(
                    page: .mock,
                    detail: "Rehearse an answer and review the feedback.",
                    accent: NexusTheme.violet,
                    badge: studio.mockReviews.isEmpty ? nil : "\(studio.mockReviews.count)"
                ) {
                    studio.page = .mock
                }
            }

            HStack(alignment: .firstTextBaseline) {
                Text("Workspace status")
                    .font(.title3.bold())
                Spacer()
                if !studio.current.isEmpty {
                    Text("\(studio.current.count) in session")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
            }

            Card("", glow: NexusTheme.cyan) {
                StatusRow(
                    icon: "cpu",
                    label: "Inference",
                    value: studio.models.first?.name ?? studio.modelStatus,
                    dot: studio.models.isEmpty ? .orange : .green
                )
                GlassDivider()
                StatusRow(
                    icon: "lock.shield",
                    label: "Session history",
                    value: studio.consentToSave ? "Encrypted local storage" : "In memory only",
                    dot: studio.consentToSave ? .green : .gray
                )
                GlassDivider()
                StatusRow(
                    icon: "cloud",
                    label: "Cloud processing",
                    value: studio.config.cloudConsent ? "Enabled for this session" : "Off",
                    dot: studio.config.cloudConsent ? .blue : .gray
                )
            }
        }
    }

    // MARK: - Responsive Header

    private var headerView: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                titleBlock
                Spacer(minLength: 20)
                metaBlock(alignment: .trailing)
            }
            VStack(alignment: .leading, spacing: 10) {
                titleBlock
                metaBlock(alignment: .leading)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: studio.busy)
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Session overview")
                .font(.system(size: 32, weight: .semibold))
            if studio.busy {
                HStack(spacing: 6) {
                    AIThinkingDots()
                    Text("AI is responding…")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(NexusTheme.adaptiveMint)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func metaBlock(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 6) {
            Text(Date.now, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                .foregroundStyle(.secondary)
            Button { studio.page = .models } label: {
                ModelStatusBadge(status: studio.modelStatus, modelName: studio.models.first?.name)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Liquid Glass Hero Banner

    private func heroBanner(capturing: Bool) -> some View {
        ZStack(alignment: .leading) {
            // Smoothly feathered signal waves spanning the right half without hard box edges
            GeometryReader { proxy in
                let width = proxy.size.width
                let height = proxy.size.height
                ZStack(alignment: .trailing) {
                    SignalField(animating: studio.busy || capturing, audioLevel: studio.capture.audioLevel)
                        .frame(width: width * 0.72, height: height * 1.16)
                        .offset(y: -height * 0.08)
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.02),
                                    .init(color: .black.opacity(0.65), location: 0.45),
                                    .init(color: .black, location: 0.85),
                                    .init(color: .clear, location: 1.0)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.0),
                                    .init(color: .black, location: 0.18),
                                    .init(color: .black, location: 0.82),
                                    .init(color: .clear, location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    if width < 640 {
                        LiquidGlassFigure(
                            active: studio.busy,
                            capturing: capturing,
                            audioLevel: studio.capture.audioLevel
                        )
                        .frame(width: 150, height: 150)
                        .opacity(0.35)
                        .padding(.trailing, 18)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            }

            // Responsive foreground: side-by-side figure on normal/wide widths
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 24) {
                    heroCopy
                        .frame(minWidth: 360, maxWidth: .infinity, alignment: .leading)
                    LiquidGlassFigure(
                        active: studio.busy,
                        capturing: capturing,
                        audioLevel: studio.capture.audioLevel
                    )
                    .frame(width: 176, height: 176)
                }
                heroCopy
            }
            .padding(28)
        }
        .frame(minHeight: 222)
        .foregroundStyle(.white)
        .background {
            ZStack {
                LinearGradient(
                    colors: [NexusTheme.deep, NexusTheme.midGreen, Color(red: 0.075, green: 0.175, blue: 0.205)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [
                        NexusTheme.cyan.opacity(studio.busy ? 0.22 : 0.12),
                        .clear
                    ],
                    center: .init(x: 0.82, y: 0.45),
                    startRadius: 10,
                    endRadius: 280
                )
                LinearGradient(
                    colors: [.white.opacity(0.08), .clear, .white.opacity(0.03)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            .white.opacity(0.28),
                            NexusTheme.mint.opacity(studio.busy ? 0.35 : 0.16),
                            NexusTheme.cyan.opacity(0.14),
                            .white.opacity(0.06)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(
            color: (studio.busy ? NexusTheme.mint : NexusTheme.cyan).opacity(studio.busy ? 0.26 : 0.10),
            radius: studio.busy ? 24 : 14,
            x: 0,
            y: 6
        )
        .animation(.easeInOut(duration: 0.5), value: studio.busy)
    }

    private var heroCopy: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label("INTERVIEW WORKSPACE", systemImage: "waveform")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.8)
                    .foregroundStyle(NexusTheme.neon)

                if studio.busy {
                    Text("ACTIVE")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(NexusTheme.mint.opacity(0.24), in: Capsule())
                        .foregroundStyle(NexusTheme.neon)
                }
            }

            Text("Interview studio")
                .font(.system(size: 40, weight: .medium, design: .serif))

            Text("Work through a question with live transcription, selected screen context, and a local model.")
                .foregroundStyle(.white.opacity(0.80))
                .font(.system(size: 14))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 440, alignment: .leading)

            GlassCluster(spacing: 10) {
                HStack(spacing: 10) {
                    Button { studio.page = .live } label: {
                        Label("Open live session", systemImage: "waveform")
                            .padding(.vertical, 3)
                            .padding(.horizontal, 4)
                    }
                    .glassProminentButton()
                    .tint(Color(red: 0.76, green: 0.94, blue: 0.68))
                    .foregroundStyle(Color(red: 0.08, green: 0.15, blue: 0.13))

                    if studio.busy {
                        Button { studio.cancelAnswer() } label: {
                            Label("Stop", systemImage: "stop.circle.fill")
                                .padding(.vertical, 3)
                                .padding(.horizontal, 4)
                        }
                        .glassSecondaryButton()
                        .foregroundStyle(.white)
                        .transition(.opacity.combined(with: .scale(scale: 0.92)))
                    }
                }
            }
            .padding(.top, 7)
            .animation(.easeInOut(duration: 0.2), value: studio.busy)
        }
    }
}

// MARK: - Interactive Glass Shortcut Card

private struct ShortcutCard: View {
    let page: Page
    let detail: String
    let accent: Color
    let badge: String?
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: page.symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(accent)
                        .frame(width: 34, height: 34)
                        .liquidGlassLens(in: Circle(), tint: accent)

                    Spacer()

                    if let badge {
                        Text(badge)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .liquidGlassCapsule(tint: accent)
                            .foregroundStyle(accent)
                    }

                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary.opacity(hovering ? 1.0 : 0.6))
                        .offset(x: hovering ? 2 : 0)
                }

                Text(page.rawValue)
                    .font(.headline)

                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(17)
            .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: 16)
                        .fill(
                            LinearGradient(
                                colors: [
                                    .white.opacity(hovering ? 0.11 : 0.06),
                                    accent.opacity(hovering ? 0.06 : 0.02),
                                    .clear
                                ],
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
                                .white.opacity(hovering ? 0.34 : 0.18),
                                accent.opacity(hovering ? 0.28 : 0.10),
                                .white.opacity(0.05)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: accent.opacity(hovering ? 0.14 : 0.05), radius: hovering ? 16 : 8, x: 0, y: 4)
            .scaleEffect(hovering ? 1.008 : 1.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.78), value: hovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(page.rawValue)
    }
}
