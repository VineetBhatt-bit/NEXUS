// Copyright (c) 2026 Vineet Bhatt
import SwiftUI
import NexusIntelligence

struct SettingsPanel: View {
    let page: Page
    /// What About says this build is. Tests pass their own.
    var build = BuildIdentity.current
    @EnvironmentObject var studio: Workspace
    @State private var confirmErase = false
    @State private var key = ""
    @State private var editKey = false

    var body: some View {
        VStack(alignment: .leading, spacing: NexusTheme.cardSpacing) {
            switch page {
            case .models:
                modelsPage
                OllamaPortSettingsCard()
            case .api:
                apiPage
            case .about:
                aboutPage
            default:
                privacyPage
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
                Text("Saved answers, the profile, the job description and their encryption key are permanently "
                     + "deleted from this Mac. Time Machine backups or snapshots made earlier may still hold copies "
                     + "of the history and of your login keychain; delete those too if they must not be "
                     + "recoverable. This also ends the current session. Saved API credentials are managed in API "
                     + "configuration.")
            }
        }
    }

    // MARK: Models

    private var modelsPage: some View {
        Card("Local inference") {
            inventory

            ModelCheckRow()

            SettingsRows {
                SettingRow("Preferred model") {
                    Picker("Preferred model", selection: $studio.config.localModel) {
                        Text("Automatic routing").tag("")
                        ForEach(studio.models) { model in
                            Text(model.name).tag(model.name)
                        }
                    }
                    .labelsHidden()
                }
                HairlineDivider()
                SettingRow("Context window") {
                    Picker("Context window", selection: $studio.config.localContextTokens) {
                        ForEach(InferenceConfiguration.localContextChoices, id: \.self) { tokens in
                            Text("\(tokens.formatted()) tokens").tag(tokens)
                        }
                    }
                    .labelsHidden()
                }
                HairlineDivider()
                SettingRow("Answer length") {
                    Picker("Answer length", selection: $studio.config.localOutputTokens) {
                        ForEach(InferenceConfiguration.localOutputChoices, id: \.self) { tokens in
                            Text("Up to \(tokens.formatted()) tokens").tag(tokens)
                        }
                    }
                    .labelsHidden()
                }
                HairlineDivider()
                SettingRow(SessionContextText.title) {
                    Picker(SessionContextText.title, selection: $studio.config.historyTurns) {
                        ForEach(InferenceConfiguration.historyTurnChoices, id: \.self) { turns in
                            Text(SessionContextText.choice(turns)).tag(turns)
                        }
                    }
                    .labelsHidden()
                }
            }
            .padding(.top, 4)

            let window = studio.config.localContextTokens
            let answerCap = min(studio.config.localOutputTokens, window / 2)
            Footnote("A larger window holds longer questions and attachments, but uses more memory and can "
                     + "slow answers. Changing it reloads the model. An answer uses at most half the window"
                     + (answerCap < studio.config.localOutputTokens
                        ? ", so with this window answers stop at \(answerCap.formatted()) tokens." : "."))
            Footnote(SessionContextText.footnote)
        }
    }

    /// What Ollama serves: the inventory status with its refresh button, then one row per model.
    /// With no model the box holds only the status, which says why and what to do.
    private var inventory: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(studio.models.isEmpty ? NexusTheme.warning : NexusTheme.accent)
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                    Text(studio.modelStatus)
                        .font(.callout)
                        .foregroundStyle(studio.models.isEmpty ? .primary : .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                Button {
                    Task { await studio.refreshModels() }
                } label: {
                    HStack(spacing: 6) {
                        if studio.loadingModels {
                            // Hidden from assistive apps: a spinner in a button's label makes SwiftUI
                            // give the whole button as a busy indicator (PageAccessibilityAuditTests).
                            ProgressView()
                                .controlSize(.mini)
                                .accessibilityHidden(true)
                        }
                        Text("Refresh inventory")
                    }
                }
                .secondaryActionButton()
                .controlSize(.small)
                .disabled(studio.loadingModels)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            ForEach(studio.models) { model in
                HairlineDivider()
                HStack(spacing: 10) {
                    Image(systemName: "cpu")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .frame(width: 16)
                        .accessibilityHidden(true)
                    Text(model.name)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 12)
                    ModelFacts(model: model, memory: studio.config.localMemory)
                    if studio.config.localModel == model.name {
                        Text("Preferred")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(NexusTheme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .pillBackground(tint: NexusTheme.accent)
                    }
                    Text(ByteCountFormatter.string(fromByteCount: model.size, countStyle: .file))
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                // One element, read as "qwen3-coder:30b, Preferred, 18.56 GB".
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .wellBackground(cornerRadius: 10)
    }

    // MARK: API configuration

    @ViewBuilder
    private var apiPage: some View {
        Card("Cloud provider") {
            ExperimentalCloudNotice()

            Text(studio.config.cloudProvider.endpointHelp + " Saving a provider does not enable cloud processing.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            // Labels in one column, fields filling the rest; the checkbox and the button line up
            // with the fields.
            VStack(alignment: .leading, spacing: 12) {
                fieldRow("Provider") {
                    CloudProviderPicker()
                }
                fieldRow("Endpoint") {
                    TextField("Full HTTPS endpoint", text: $studio.config.cloudEndpoint)
                        .modifier(WellFieldStyle())
                        // The field's name beside it; a placeholder is not a name for assistive apps.
                        .accessibilityLabel("Endpoint")
                        // Voice Control also answers to the placeholder the field shows (WCAG 2.5.3).
                        .accessibilityInputLabels([Text("Endpoint"), Text("Full HTTPS endpoint")])
                        .onChange(of: studio.config.cloudEndpoint) { _, _ in
                            studio.config.cloudConsent = false
                            studio.config.cloudContext = []
                            key = ""
                            editKey = false
                        }
                }
                fieldRow("Model ID") {
                    TextField(studio.config.cloudProvider.modelPlaceholder, text: $studio.config.cloudModel)
                        .modifier(WellFieldStyle())
                        .accessibilityLabel("Model ID")
                }
                fieldRow("Prompt") {
                    // The cloud prompt budget (INFE-1), remembered by Save provider.
                    Picker("Cloud prompt budget", selection: $studio.config.cloudPromptTokens) {
                        ForEach(InferenceConfiguration.cloudPromptChoices, id: \.self) { tokens in
                            Text("Up to \(tokens.formatted()) tokens").tag(tokens)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .help("A longer prompt, by the app's estimate, has its attachments shortened, or is refused "
                          + "before it is sent.")
                }
                Toggle("Update Keychain credential", isOn: $editKey)
                    .padding(.leading, Self.fieldInset)
                if editKey {
                    fieldRow("API key") {
                        SecureField("API key (leave empty to remove)", text: $key)
                            .modifier(WellFieldStyle())
                            .accessibilityLabel("API key")
                            .accessibilityInputLabels([Text("API key"), Text("API key (leave empty to remove)")])
                    }
                }
                Button("Save provider") {
                    Task {
                        await studio.saveProvider(key: key, changeKey: editKey)
                        key = ""
                        editKey = false
                    }
                }
                .primaryActionButton()
                .disabled(studio.deletingEverything)
                .padding(.leading, Self.fieldInset)
                .padding(.top, 4)
            }
        }
        CloudControls()
    }

    /// The width of the field-name column on API configuration.
    private static let fieldLabelWidth: CGFloat = 72
    /// Where the fields start: the name column and the gap after it.
    private static let fieldInset: CGFloat = fieldLabelWidth + 16

    /// A field's name beside it, in the same quiet style as the studio's other field labels.
    private func fieldRow<Field: View>(_ label: String, @ViewBuilder field: () -> Field) -> some View {
        HStack(spacing: 16) {
            Text(label)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: Self.fieldLabelWidth, alignment: .leading)
            field()
        }
    }

    // MARK: About

    private var aboutPage: some View {
        Card("") {
            HStack(spacing: 16) {
                Insignia()
                    .frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 4) {
                    Text("NEXUS AI")
                        .font(.system(size: 22, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                    Text("Real-Time Multimodal Interview Intelligence Engine")
                        .foregroundStyle(.secondary)
                }
            }
            HairlineDivider()
            SettingsRows {
                // From the bundle's Info.plist. A pre-release keeps the "Development" labels here and
                // below; the owner decides when a release drops them (release criterion 16).
                LabeledContent("Development version", value: build.versionText)
                HairlineDivider()
                LabeledContent("Founder and project owner", value: "Vineet Bhatt")
            }
            .labeledContentStyle(SpreadLabeledContentStyle())
            HairlineDivider()
            VStack(alignment: .leading, spacing: 4) {
                Text("Copyright (c) 2026 Vineet Bhatt")
                    .font(.callout)
                Text("Development build. Licensed under the GNU Affero General Public License, version 3 only. "
                     + "Product naming awaits owner approval.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Privacy

    @ViewBuilder
    private var privacyPage: some View {
        Card("Local data") {
            if studio.eraseIncomplete {
                WarningCallout(
                    "Saved data was erased: its encryption key was destroyed, so the remaining files "
                        + "cannot be read on this Mac. Some files could not be deleted. Choose Delete again "
                        + "to remove them."
                )
            } else if studio.vaultKeyMissing {
                WarningCallout(
                    "Saved history cannot be read because its encryption key is missing from the login "
                        + "keychain (item “dev.vineetbhatt.nexusai”, account “vault-key-v1”). No new key was "
                        + "created, so your encrypted data is unchanged on disk. Restore the Keychain item and "
                        + "choose Check again, or delete the unreadable history below."
                ) {
                    Button("Check again") { Task { await studio.reload() } }
                        .secondaryActionButton()
                        .controlSize(.small)
                }
            }

            SettingsRows {
                ToggleRow(
                    "Save completed answers in encrypted history",
                    isOn: $studio.consentToSave,
                    detail: "Saved history stays on this Mac. It is excluded from Time Machine, so it is not "
                        + "restored from a backup or moved to a new Mac. An answer to a spoken question is saved "
                        + "under the question you reviewed, with masked text still masked; the transcript is not "
                        + "saved."
                )
                HairlineDivider()
                SettingRow("Keep history for") {
                    Picker("Keep history for", selection: $studio.retention) {
                        ForEach([1, 7, 30, 90], id: \.self) { Text("\($0) days").tag($0) }
                    }
                    .labelsHidden()
                    .onChange(of: studio.retention) { _, _ in
                        if studio.consentToSave || !studio.history.isEmpty {
                            Task { await studio.reload() }
                        }
                    }
                }
                HairlineDivider()
                Footnote("Capture stays in memory. Ending a session clears live text, images, code, "
                         + "conversation context and cloud consent. Closing the studio window or quitting "
                         + "also ends the session, after asking when it has work.",
                         icon: "info.circle")
                HairlineDivider()
                // Side by side where they fit, as in the studio; stacked in the narrower Settings window.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        deleteButtons
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        deleteButtons
                    }
                }
            }
        }
        CloudControls()
        ScreenAnalysisSettingsCard()
        ShortcutSettingsCard()
        PermissionsGuideCard()
    }

    @ViewBuilder
    private var deleteButtons: some View {
        Button("Delete all saved sessions and profile…", role: .destructive) {
            confirmErase = true
        }
        .secondaryActionButton()
        // STO-8. Provisional: the name, the question's words and its styling await the owner's
        // approval (M3). The question is app-modal, so it is asked from the action itself.
        Button("Delete everything…", role: .destructive) {
            studio.requestDeleteEverything()
        }
        .secondaryActionButton()
        .disabled(studio.deletingEverything)
        .help("After asking, also deletes every stored API key and resets the provider and inference settings.")
    }
}

struct CloudControls: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        Card("Inference permissions") {
            SettingsRows {
                SettingRow(
                    "Route",
                    detail: studio.config.mode == .local
                        ? "Questions go to Ollama on this Mac."
                        : "Hybrid tries local inference first. Cloud providers may retain inputs under their own "
                            + "policies."
                ) {
                    Picker("Route", selection: $studio.config.mode) {
                        ForEach(InferenceMode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                if studio.config.mode != .local {
                    HairlineDivider()
                    VStack(alignment: .leading, spacing: 10) {
                        ExperimentalCloudNotice()
                        let dest = URL(string: studio.config.cloudEndpoint)?.host ?? "an unconfigured endpoint"
                        Toggle("Allow sending my question to \(dest) this session", isOn: $studio.config.cloudConsent)
                            .disabled(studio.config.cloudEndpoint.isEmpty)

                        // What a cloud request may carry. Each switch needs the consent above, so the
                        // group sits under it.
                        VStack(alignment: .leading, spacing: 8) {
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
                        }
                        .padding(.leading, ToggleRow.labelInset)
                    }
                }
            }
        }
    }

    func label(_ source: ContextSource) -> String {
        source.sharingLabel
    }
}

/// Release criterion 9: no real cloud provider has ever been called, so the Cloud provider card and
/// the cloud consent controls say so. The wording is provisional and awaits the owner's approval.
struct ExperimentalCloudNotice: View {
    static let text = "Experimental: tested with mocks only, never with a real provider."

    var body: some View {
        Label {
            Text(Self.text)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "testtube.2")
                .foregroundStyle(NexusTheme.warning)
        }
        .font(.callout)
        // Read as the words alone, without the symbol's name.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.text)
    }
}

// MARK: - Rows

/// Rows of a settings group, 12 points apart. Put a `HairlineDivider` between rows.
private struct SettingsRows<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One setting: its name, and an optional explanation under it, on the left; its control on the
/// right at its natural size. The text wraps, so the row also fits the narrow Settings window.
private struct SettingRow<Control: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder var control: Control

    init(_ title: String, detail: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.detail = detail
        self.control = control()
    }

    var body: some View {
        HStack(alignment: detail == nil ? .center : .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .accessibilityHidden(true)
                if let detail {
                    Text(detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // The control carries the same name as its accessibility label.
            control
                .fixedSize()
        }
    }
}

/// A checkbox with an explanation under its title, indented to line up with the title's text.
private struct ToggleRow: View {
    /// How far a checkbox's title sits from the checkbox's leading edge.
    static let labelInset: CGFloat = 20

    let title: String
    @Binding var isOn: Bool
    let detail: String

    init(_ title: String, isOn: Binding<Bool>, detail: String) {
        self.title = title
        self._isOn = isOn
        self.detail = detail
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Toggle(title, isOn: $isOn)
            Text(detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, Self.labelInset)
        }
    }
}

/// Quiet explanatory text under a group, with an optional symbol.
private struct Footnote: View {
    let text: String
    var icon: String?

    init(_ text: String, icon: String? = nil) {
        self.text = text
        self.icon = icon
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(width: 14)
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A label on the left and its value on the right in secondary text, read as one element.
private struct SpreadLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            configuration.label
            Spacer(minLength: 12)
            configuration.content
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        }
        .accessibilityElement(children: .combine)
    }
}
