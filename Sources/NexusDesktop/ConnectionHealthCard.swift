// Copyright (c) 2026 Vineet Bhatt
import NexusIntelligence
import SwiftUI

/// The words of the connection health card.
enum ConnectionHealthText {
    static let title = "Connection health"
    static let button = "Check connections"
    static let checking = "Checking…"
    static let stale = "Settings changed since the last check. Check again to see them."

    /// What the button checks, and that nothing is checked by itself.
    static func explanation(_ endpoint: OllamaEndpoint) -> String {
        "Only when you press the button: whether Ollama answers on \(endpoint.address), the preferred model is "
            + "installed, a cloud provider is set up, and the verifier VM is ready. The cloud provider is never "
            + "contacted."
    }
}

/// Dashboard: "Check connections" and what the last check found (connection health).
struct ConnectionHealthCard: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        ConnectionHealthView(health: studio.connections, config: studio.config)
    }
}

struct ConnectionHealthView: View {
    @ObservedObject var health: ConnectionHealth
    let config: InferenceConfiguration

    var body: some View {
        Card(ConnectionHealthText.title) {
            HStack(alignment: .top, spacing: 16) {
                Text(ConnectionHealthText.explanation(config.localEndpoint))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    let settings = config
                    Task {
                        await health.check(settings)
                    }
                } label: {
                    HStack(spacing: 6) {
                        if health.checking {
                            ProgressView()
                                .controlSize(.mini)
                        }
                        Text(health.checking ? ConnectionHealthText.checking : ConnectionHealthText.button)
                    }
                }
                .secondaryActionButton()
                .disabled(health.checking)
                .fixedSize()
            }

            if let report = health.report(for: config) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(report.lines) { line in
                        if line.item != report.lines.first?.item {
                            HairlineDivider()
                        }
                        ConnectionLineRow(line: line)
                    }
                }
                Text("Checked at \(report.checkedAt.formatted(date: .omitted, time: .shortened)).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if health.report != nil {
                Text(ConnectionHealthText.stale)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// One line: what was checked, its state, and why, read as one element.
private struct ConnectionLineRow: View {
    let line: ConnectionLine

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(width: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(line.item.rawValue)
                    Spacer(minLength: 12)
                    StatusPill(text: line.state.rawValue, dot: dot)
                }
                Text(line.reason)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var symbol: String {
        switch line.item {
        case .ollama:
            return "server.rack"
        case .preferredModel:
            return "cpu"
        case .cloudProvider:
            return "cloud"
        case .verifier:
            return "shippingbox"
        }
    }

    private var dot: Color {
        switch line.state {
        case .ok:
            return NexusTheme.accent
        case .missing:
            return NexusTheme.warning
        case .unreachable:
            return NexusTheme.danger
        }
    }
}
