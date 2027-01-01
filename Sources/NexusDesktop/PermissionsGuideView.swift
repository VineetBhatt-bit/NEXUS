// Copyright (c) 2026 Vineet Bhatt
import AppKit
import NexusCapture
import SwiftUI

/// The words of the permissions guide that are not about one permission.
enum PermissionsGuideText {
    static let title = "What NEXUS AI asks macOS for"
    static let intro = "macOS asks for each of these only when you start capture, after you give consent on the "
        + "Live session page. This guide only shows their state: it asks for nothing and starts no capture."
    static let reopen = "You can open this guide again from Privacy."
    static let cardTitle = "macOS permissions"
    static let cardDetail = "What NEXUS AI asks macOS for, why, and whether each permission is allowed now."
    static let cardButton = "Show permissions guide"
    /// Each row's link to its System Settings pane. The screen recording error names it (CAP-13).
    static let openSettings = "Open System Settings"
}

/// The permissions guide's sheet: one row per permission, with its state and a link to System
/// Settings. The states are read when it opens, when the app becomes active again (for example
/// after System Settings), and on "Check again"; reading never prompts.
struct PermissionsGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var states: CapturePermissionStates

    /// Opens with `states`; the app passes the states read now, a render test fixed ones.
    init(states: CapturePermissionStates = .current()) {
        _states = State(initialValue: states)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(PermissionsGuideText.title)
                            .font(.system(size: 20, weight: .bold))
                            .accessibilityAddTraits(.isHeader)
                        Text(PermissionsGuideText.intro)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(PermissionsGuide.rows(states)) { row in
                            PermissionsGuideRow(row: row)
                        }
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HairlineDivider()
            HStack(spacing: 12) {
                Text(PermissionsGuideText.reopen)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 12)
                Button("Check again") {
                    states = .current()
                }
                .secondaryActionButton()
                Button("Done") {
                    dismiss()
                }
                .primaryActionButton()
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
        }
        .frame(minWidth: 480, idealWidth: 540, minHeight: 360, idealHeight: 560)
        .background(NexusTheme.canvas)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            states = .current()
        }
    }
}

/// One permission: its name, why it is asked for, its state, and the System Settings pane.
private struct PermissionsGuideRow: View {
    let row: PermissionsGuide.Row

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
                .frame(width: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(row.item.rawValue)
                        .font(.system(size: 14, weight: .semibold))
                    Spacer(minLength: 12)
                    StatusPill(text: row.status, dot: dot)
                }
                Text(row.why)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail = row.detail {
                    Text(detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Link(PermissionsGuideText.openSettings, destination: row.settingsURL)
                    .font(.callout)
                    .accessibilityLabel("Open " + row.item.rawValue + " in System Settings")
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard(cornerRadius: 12)
    }

    private var symbol: String {
        switch row.item {
        case .microphone:
            return "mic"
        case .speechRecognition:
            return "text.bubble"
        case .screenRecording:
            return "rectangle.on.rectangle"
        case .systemAudio:
            return "speaker.wave.2"
        }
    }

    private var dot: Color {
        switch row.tone {
        case .allowed:
            return NexusTheme.accent
        case .pending:
            return .secondary
        case .blocked:
            return NexusTheme.warning
        }
    }
}

/// Privacy: reopens the permissions guide. The sheet belongs to this card, so it opens in the
/// window that shows it, the studio or Settings.
struct PermissionsGuideCard: View {
    @State private var showingGuide = false

    var body: some View {
        Card(PermissionsGuideText.cardTitle) {
            HStack(alignment: .center, spacing: 16) {
                Text(PermissionsGuideText.cardDetail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(PermissionsGuideText.cardButton) {
                    showingGuide = true
                }
                .secondaryActionButton()
                .fixedSize()
            }
        }
        .sheet(isPresented: $showingGuide) {
            PermissionsGuideView()
        }
    }
}
