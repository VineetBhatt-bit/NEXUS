// Copyright (c) 2026 Vineet Bhatt
import SwiftUI
import NexusIntelligence

/// The words of the Ollama port setting.
enum OllamaPortText {
    static let title = "Ollama port"
    /// Says that only this Mac can be reached, whatever the port.
    static let note = "NEXUS AI connects only to Ollama on this Mac, at \(OllamaEndpoint.host). Only the port "
        + "can be changed, so another computer cannot be reached and local questions stay on this Mac. "
        + "Change it only when Ollama listens on another port."

    /// Why `text` cannot be used as the port, or nil when it can.
    static func problem(_ text: String) -> String? {
        guard OllamaEndpoint(text: text) == nil else {
            return nil
        }
        let range = OllamaEndpoint.ports
        return "Enter a port from \(range.lowerBound) to \(range.upperBound)."
    }

    /// Beside the field: the address requests go to now.
    static func current(_ endpoint: OllamaEndpoint) -> String {
        let suffix = endpoint == .standard ? " (Ollama's default)" : ""
        return "Requests go to \(endpoint.address)" + suffix + "."
    }
}

extension Workspace {
    /// Use the Ollama port typed in `text`, and read the inventory of the service on it. When a read
    /// of the old port is running, that refresh reads the new port once it ends. Changes nothing and
    /// returns false when `text` is not a port from 1024 to 65535. The host is always this Mac's
    /// loopback address.
    @discardableResult
    func useOllamaPort(_ text: String) async -> Bool {
        guard let endpoint = OllamaEndpoint(text: text) else {
            return false
        }
        if endpoint != config.localEndpoint {
            config.localEndpoint = endpoint
            await refreshModels()
        }
        return true
    }
}

/// Settings › Models: the port of the Ollama service on this Mac. The port is kept as soon as it is
/// used, and "Delete everything" returns it to 11434.
struct OllamaPortSettingsCard: View {
    @EnvironmentObject var studio: Workspace
    @State private var text = ""

    private var endpoint: OllamaEndpoint {
        studio.config.localEndpoint
    }

    private var typed: OllamaEndpoint? {
        OllamaEndpoint(text: text)
    }

    var body: some View {
        Card("Ollama connection") {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(OllamaPortText.title)
                        .accessibilityHidden(true)
                    Text(OllamaPortText.note)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) {
                    TextField(String(OllamaEndpoint.defaultPort), text: $text)
                        .modifier(WellFieldStyle())
                        .monospacedDigit()
                        .frame(width: 76)
                        .accessibilityLabel(OllamaPortText.title)
                        .onSubmit(use)
                    Button("Use", action: use)
                        .secondaryActionButton()
                        .disabled(typed == nil || typed == endpoint)
                }
                .fixedSize()
            }

            if let problem = OllamaPortText.problem(text) {
                WarningCallout(problem)
            } else {
                Text(OllamaPortText.current(endpoint))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            if endpoint != .standard {
                Button("Use the default port, \(String(OllamaEndpoint.defaultPort))") {
                    text = String(OllamaEndpoint.defaultPort)
                    use()
                }
                .secondaryActionButton()
                .controlSize(.small)
            }
        }
        .onAppear {
            text = String(endpoint.port)
        }
        // "Delete everything" and the default button change the port from outside the field.
        .onChange(of: endpoint) { _, newValue in
            text = String(newValue.port)
        }
    }

    private func use() {
        let value = text
        Task {
            await studio.useOllamaPort(value)
        }
    }
}
