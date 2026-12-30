// Copyright (c) 2026 Vineet Bhatt
import NexusIntelligence
import SwiftUI

struct Dashboard: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        VStack(alignment: .leading, spacing: NexusTheme.cardSpacing) {
            header
            hero
            shortcuts
            status
            ConnectionHealthCard()
        }
    }

    // MARK: Header

    /// The model's state is in the sidebar and in Workspace status, so the header shows only the
    /// title and the date. It uses the same title as every other page.
    private var header: some View {
        StudioPageTitle("Session overview") {
            Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
        }
    }

    // MARK: Hero

    /// The main card: what the studio is for, the one main action, and a footer with the three
    /// assurances. The headline is a step smaller than the page title, so the page reads top down.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SectionLabel("Interview studio", tint: NexusTheme.accent)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Work through the question in front of you.")
                            .font(.system(size: 24, weight: .bold))
                            .tracking(-0.4)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text("Live transcription, selected screen context and a local model in one place. Nothing "
                             + "leaves this Mac unless you allow a cloud provider.")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: 560, alignment: .leading)
                    }
                }
                heroActions
            }
            .padding(28)

            HairlineDivider()

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 20) {
                    assurances
                }
                VStack(alignment: .leading, spacing: 8) {
                    assurances
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard(cornerRadius: 16)
        .animation(.easeInOut(duration: 0.2), value: studio.busy)
    }

    /// The main action, and while an answer is generated, Stop with the word "Generating" beside
    /// it, so the status sits next to the control that ends it.
    private var heroActions: some View {
        HStack(spacing: 8) {
            Button {
                studio.page = .live
            } label: {
                Label("Open live session", systemImage: "waveform")
            }
            .primaryActionButton()

            if studio.busy {
                Button {
                    studio.cancelAnswer()
                } label: {
                    Label("Stop", systemImage: "stop.fill")
                }
                .secondaryActionButton()
                .transition(.opacity)

                GeneratingIndicator(inPill: false)
                    .padding(.leading, 4)
                    .transition(.opacity)
            }
        }
    }

    @ViewBuilder private var assurances: some View {
        assurance("Speech is transcribed on this Mac")
        assurance("Local model by default")
        assurance("Never hidden from screen sharing or recording")
    }

    private func assurance(_ text: String) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: "checkmark")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(NexusTheme.accent)
        }
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
    }

    // MARK: Shortcuts

    /// Two tiles side by side when they fit, stacked otherwise. Side by side they share one height.
    private var shortcuts: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) {
                shortcutTiles
            }
            .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 16) {
                shortcutTiles
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var shortcutTiles: some View {
        ShortcutTile(page: .coding,
                     detail: "Generate a solution and run it against test cases.",
                     badge: studio.checking ? "Running" : nil) {
            studio.page = .coding
        }
        .frame(minWidth: 260)
        ShortcutTile(page: .mock,
                     detail: "Rehearse an answer and get feedback on it.",
                     badge: studio.mockReviews.isEmpty ? nil : "\(studio.mockReviews.count) reviewed") {
            studio.page = .mock
        }
        .frame(minWidth: 260)
    }

    // MARK: Status

    /// A card laid out like `Card`, with the number of answers in this session beside its title.
    private var status: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("Workspace status")
                    .font(.system(size: 15, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if !studio.current.isEmpty {
                    Text("\(studio.current.count) in session")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                let inUse = studio.modelInUse
                StatusRow(icon: "cpu",
                          label: "Inference",
                          value: Self.inferenceValue(inUse),
                          dot: inUse.name == nil ? NexusTheme.warning : NexusTheme.accent)
                if let warning = studio.memoryWarning {
                    MemoryWarningNote(text: warning)
                }
                HairlineDivider()
                StatusRow(icon: "lock.shield",
                          label: "Session history",
                          value: studio.consentToSave ? "Encrypted local storage" : "In memory only",
                          dot: studio.consentToSave ? NexusTheme.accent : .secondary)
                HairlineDivider()
                StatusRow(icon: "cloud",
                          label: "Cloud processing",
                          value: studio.config.cloudConsent ? "Enabled for this session" : "Off",
                          dot: studio.config.cloudConsent ? .blue : .secondary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard()
    }

    /// The Inference row: the model the next request would use, how it was chosen, or why none
    /// would answer.
    static func inferenceValue(_ inUse: ModelInUse) -> String {
        switch inUse {
        case .local(let name, let routed):
            return routed ? name + " · automatic routing" : name
        case .cloud(let name):
            return name + " · cloud"
        case .unavailable(let reason):
            return reason
        }
    }
}

// MARK: - Shortcut tile

/// A large button that opens a page: its symbol, name and what it is for. Hovering strengthens the
/// border and the chevron; nothing moves.
private struct ShortcutTile: View {
    let page: Page
    let detail: String
    let badge: String?
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: page.symbol)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
                    .wellBackground(cornerRadius: 10)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(page.rawValue)
                            .font(.system(size: 14, weight: .semibold))
                        if let badge {
                            Text(badge)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(NexusTheme.accent)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .pillBackground(tint: NexusTheme.accent)
                        }
                    }
                    Text(detail)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(hovering ? HierarchicalShapeStyle.secondary : .tertiary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .surfaceCard()
            .overlay(shape.strokeBorder(NexusTheme.wellStrong, lineWidth: hovering ? 1 : 0))
            .contentShape(shape)
            .animation(.easeOut(duration: 0.15), value: hovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(badge.map { page.rawValue + ", " + $0 } ?? page.rawValue)
        .accessibilityHint(detail)
    }
}
