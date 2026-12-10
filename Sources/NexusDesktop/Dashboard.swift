// Copyright (c) 2026 Vineet Bhatt
import NexusIntelligence
import SwiftUI

struct Dashboard: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            header
            hero
            shortcuts
            status
        }
    }

    // MARK: Header

    /// The model's state is in the sidebar and in Workspace status, so the header shows only the
    /// title and the date.
    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Session overview")
                .font(.system(size: 26, weight: .bold))
                .tracking(-0.3)
                .accessibilityAddTraits(.isHeader)
            Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                SectionLabel("Interview studio", tint: NexusTheme.accent)
                if studio.busy {
                    HStack(spacing: 6) {
                        AIThinkingDots()
                        Text("Generating")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(NexusTheme.accent)
                    }
                    .transition(.opacity)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Work through the question in front of you.")
                    .font(.system(size: 30, weight: .bold))
                    .tracking(-0.6)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Live transcription, selected screen context and a local model in one place. Nothing leaves "
                     + "this Mac unless you allow a cloud provider.")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 560, alignment: .leading)
            }

            HStack(spacing: 10) {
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
                }
            }
            .padding(.top, 4)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) {
                    assurances
                }
                VStack(alignment: .leading, spacing: 6) {
                    assurances
                }
            }
            .padding(.top, 2)
        }
        .padding(28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard(cornerRadius: 16)
        .animation(.easeInOut(duration: 0.2), value: studio.busy)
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

    private var shortcuts: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 14) {
                shortcutTiles
            }
            VStack(spacing: 14) {
                shortcutTiles
            }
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

    private var status: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Workspace status")
                    .font(.system(size: 15, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if !studio.current.isEmpty {
                    Text("\(studio.current.count) in session")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                StatusRow(icon: "cpu",
                          label: "Inference",
                          value: studio.models.first?.name ?? studio.modelStatus,
                          dot: studio.models.isEmpty ? NexusTheme.warning : NexusTheme.accent)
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
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .surfaceCard()
        }
    }
}

// MARK: - Shortcut tile

/// A large button that opens a page: its symbol, name and what it is for.
private struct ShortcutTile: View {
    let page: Page
    let detail: String
    let badge: String?
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: page.symbol)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
                    .wellBackground(cornerRadius: 9)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(page.rawValue)
                            .font(.system(size: 14, weight: .semibold))
                        if let badge {
                            Text(badge)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(NexusTheme.accent)
                                .padding(.horizontal, 7)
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
                    .foregroundStyle(.tertiary)
                    .offset(x: hovering ? 2 : 0)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .surfaceCard()
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(NexusTheme.wellStrong, lineWidth: hovering ? 1 : 0)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .animation(.easeOut(duration: 0.15), value: hovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(badge.map { page.rawValue + ", " + $0 } ?? page.rawValue)
        .accessibilityHint(detail)
    }
}
