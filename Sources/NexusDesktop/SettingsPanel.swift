// Copyright (c) 2026 Vineet Bhatt
import SwiftUI
import NexusIntelligence

struct SettingsPanel: View {
    let page: Page
    @EnvironmentObject var studio: Workspace
    @State private var confirmErase = false
    @State private var key = ""
    @State private var editKey = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch page {
            case .models:
                Card("Local inference", glow: NexusTheme.mint) {
                    Text(studio.modelStatus)
                        .foregroundStyle(.secondary)

                    Picker("Preferred model", selection: $studio.config.localModel) {
                        Text("Automatic routing").tag("")
                        ForEach(studio.models) { model in
                            Text(model.name).tag(model.name)
                        }
                    }

                    Picker("Context window", selection: $studio.config.localContextTokens) {
                        ForEach(InferenceConfiguration.localContextChoices, id: \.self) { tokens in
                            Text("\(tokens.formatted()) tokens").tag(tokens)
                        }
                    }
                    Picker("Answer length", selection: $studio.config.localOutputTokens) {
                        ForEach(InferenceConfiguration.localOutputChoices, id: \.self) { tokens in
                            Text("Up to \(tokens.formatted()) tokens").tag(tokens)
                        }
                    }
                    let window = studio.config.localContextTokens
                    let answerCap = min(studio.config.localOutputTokens, window / 2)
                    Text("A larger window holds longer questions and attachments, but uses more memory and can "
                         + "slow answers. Changing it reloads the model. An answer uses at most half the window"
                         + (answerCap < studio.config.localOutputTokens
                            ? ", so with this window answers stop at \(answerCap.formatted()) tokens." : "."))
                        .font(.callout)
                        .foregroundStyle(.secondary)

                    if !studio.models.isEmpty {
                        GlassDivider()
                    }

                    ForEach(studio.models) { model in
                        HStack(spacing: 10) {
                            Label(model.name, systemImage: "cpu")
                            Spacer()
                            if studio.config.localModel == model.name {
                                Text("Preferred")
                                    .font(.system(size: 10, weight: .semibold))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .liquidGlassCapsule(tint: NexusTheme.mint)
                                    .foregroundStyle(NexusTheme.adaptiveMint)
                            }
                            Text(ByteCountFormatter.string(fromByteCount: model.size, countStyle: .file))
                                .font(.caption.monospaced())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .liquidGlassCapsule()
                        }
                    }

                    Button {
                        Task { await studio.refreshModels() }
                    } label: {
                        HStack(spacing: 6) {
                            if studio.loadingModels {
                                ProgressView().controlSize(.small)
                            }
                            Text("Refresh inventory")
                        }
                    }
                    .glassSecondaryButton()
                    .disabled(studio.loadingModels)
                }

            case .api:
                Card("Cloud provider", glow: NexusTheme.cyan) {
                    Text("Enter a compatible HTTPS Chat Completions endpoint. "
                         + "Saving a provider does not enable cloud processing.")
                        .foregroundStyle(.secondary)
                    TextField("Full HTTPS endpoint", text: $studio.config.cloudEndpoint)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: studio.config.cloudEndpoint) { _, _ in
                            studio.config.cloudConsent = false
                            studio.config.cloudContext = []
                            key = ""
                            editKey = false
                        }
                    TextField("Model ID", text: $studio.config.cloudModel)
                        .textFieldStyle(.roundedBorder)
                    Toggle("Update Keychain credential", isOn: $editKey)
                    if editKey {
                        SecureField("API key (leave empty to remove)", text: $key)
                            .textFieldStyle(.roundedBorder)
                    }
                    Button("Save provider") {
                        Task {
                            await studio.saveProvider(key: key, changeKey: editKey)
                            key = ""
                            editKey = false
                        }
                    }
                    .glassProminentButton()
                }
                CloudControls()

            case .about:
                Card("", glow: NexusTheme.mint) {
                    HStack(spacing: 18) {
                        ZStack {
                            LiquidGlassFigure(active: false)
                                .frame(width: 96, height: 96)
                            Insignia()
                                .frame(width: 58, height: 58)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("NEXUS AI")
                                .font(.title.bold())
                            Text("Real-Time Multimodal Interview Intelligence Engine")
                                .foregroundStyle(.secondary)
                        }
                    }
                    GlassDivider()
                    LabeledContent("Development version", value: "1.0.0")
                    LabeledContent("Founder and project owner", value: "Vineet Bhatt")
                    Text("Copyright (c) 2026 Vineet Bhatt")
                        .font(.callout)
                    Text("Development build. Licensed under the GNU Affero General Public License, version 3 only. "
                         + "Product naming awaits owner approval.")
                        .foregroundStyle(.secondary)
                }

            default:
                Card("Local data", glow: NexusTheme.mint) {
                    if studio.eraseIncomplete {
                        Label(
                            "Saved data was erased: its encryption key was destroyed, so the remaining files "
                                + "cannot be read on this Mac. Some files could not be deleted. Choose Delete again "
                                + "to remove them.",
                            systemImage: "exclamationmark.triangle"
                        )
                        .foregroundStyle(.orange)
                    } else if studio.vaultKeyMissing {
                        Label(
                            "Saved history cannot be read because its encryption key is missing from the login "
                                + "keychain (item “dev.vineetbhatt.nexusai”, account “vault-key-v1”). No new key was "
                                + "created, so your encrypted data is unchanged on disk. Restore the Keychain item and "
                                + "choose Check again, or delete the unreadable history below.",
                            systemImage: "exclamationmark.triangle"
                        )
                        .foregroundStyle(.orange)
                        Button("Check again") { Task { await studio.reload() } }
                            .glassSecondaryButton()
                    }

                    Toggle("Save completed answers in encrypted history", isOn: $studio.consentToSave)

                    Text("Saved history stays on this Mac. It is excluded from Time Machine, so it is not restored "
                         + "from a backup or moved to a new Mac.")
                        .font(.callout)
                        .foregroundStyle(.secondary)

                    Picker("Keep history for", selection: $studio.retention) {
                        ForEach([1, 7, 30, 90], id: \.self) { Text("\($0) days").tag($0) }
                    }
                    .onChange(of: studio.retention) { _, _ in
                        if studio.consentToSave || !studio.history.isEmpty {
                            Task { await studio.reload() }
                        }
                    }

                    Text("Capture stays in memory. Ending a session clears live text, images, code, "
                         + "conversation context and cloud consent. Closing the studio window also ends "
                         + "the session.")
                        .font(.callout)
                        .foregroundStyle(.secondary)

                    Button("Delete all saved sessions and profile…", role: .destructive) {
                        confirmErase = true
                    }
                    .glassSecondaryButton()
                }
                CloudControls()
            }
        }
        .alert("Delete all local sessions and profile?", isPresented: $confirmErase) {
            Button("Delete saved data", role: .destructive) {
                Task { await studio.erase() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if studio.vaultKeyMissing || studio.eraseIncomplete {
                Text("The unreadable history will be permanently deleted from this Mac. Restoring the Keychain "
                     + "item afterwards will not recover it. This also ends the current session.")
            } else {
                Text("Saved answers, the profile and their encryption key are permanently deleted from this Mac. "
                     + "Time Machine backups or snapshots made earlier may still hold copies of the history and of "
                     + "your login keychain; delete those too if they must not be recoverable. This also ends the "
                     + "current session. Saved API credentials are managed in API configuration.")
            }
        }
    }
}

struct CloudControls: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        Card("Inference permissions", glow: studio.config.cloudConsent ? .blue : NexusTheme.cyan) {
            Picker("Route", selection: $studio.config.mode) {
                ForEach(InferenceMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            if studio.config.mode != .local {
                let dest = URL(string: studio.config.cloudEndpoint)?.host ?? "an unconfigured endpoint"
                Toggle("Allow sending my question to \(dest) this session", isOn: $studio.config.cloudConsent)
                    .disabled(studio.config.cloudEndpoint.isEmpty)
                Text("Hybrid tries local inference first. Cloud providers may retain inputs under their own policies.")
                    .foregroundStyle(.secondary)
                    .font(.callout)

                ForEach(ContextSource.allCases) { source in
                    let binding = Binding(
                        get: { studio.config.cloudContext.contains(source) },
                        set: { value in
                            if value {
                                studio.config.cloudContext.insert(source)
                            } else {
                                studio.config.cloudContext.remove(source)
                            }
                        }
                    )
                    Toggle("Allow \(label(source)) in cloud requests", isOn: binding)
                        .disabled(!studio.config.cloudConsent)
                }
            } else {
                Text("Questions go to Ollama on this Mac.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    func label(_ source: ContextSource) -> String {
        switch source {
        case .history: return "earlier turns"
        case .resume: return "confirmed profile"
        case .screen: return "attached OCR text"
        case .image: return "reviewed image"
        case .transcript: return "reviewed transcript"
        }
    }
}
