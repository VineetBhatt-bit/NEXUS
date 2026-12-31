// Copyright (c) 2026 Vineet Bhatt
import SwiftUI
import UniformTypeIdentifiers
import PDFKit
import NexusStorage

struct LibraryPanel: View {
    let page: Page
    @EnvironmentObject var studio: Workspace
    @State private var importing = false
    @State private var confirmProfile = false
    @State private var deleting: SessionEntry?
    @State private var search = ""
    @FocusState private var searchFocused: Bool

    /// The value a metric shows before it has anything to measure.
    static let noSamples = "No samples"

    var body: some View {
        switch page {
        case .knowledge:
            knowledgePage
            JobDescriptionCard()
        case .history:
            historyPage
        case .analytics:
            analyticsPage
        default:
            performancePage
        }
    }

    // MARK: Knowledge base

    private var knowledgePage: some View {
        Card("Resume and project facts") {
            Text("Review imported text and keep only details you can substantiate. "
                 + "The saved profile is available when you choose to attach it.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 12) {
                    Text("Profile")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 12)
                    Button("Import text or PDF…") { importing = true }
                        .secondaryActionButton()
                        .controlSize(.small)
                }
                ProfileEditor(text: $studio.profile)
            }

            HairlineDivider()

            // The checkbox, then the button it unlocks under it, at the leading edge like every
            // other card's main action.
            VStack(alignment: .leading, spacing: 12) {
                reviewedToggle
                saveProfileButton
            }
        }
        .onChange(of: studio.profile) { _, _ in confirmProfile = false }
        .fileImporter(
            isPresented: $importing,
            allowedContentTypes: [.plainText, .pdf, UTType(filenameExtension: "md") ?? .text]
        ) { result in
            Task {
                do {
                    let url = try result.get()
                    studio.profile = try await Task.detached { try Self.readProfile(url) }.value
                    confirmProfile = false
                } catch {
                    studio.message = error.localizedDescription
                }
            }
        }
        .alert("Replace the unreadable profile?", isPresented: $studio.confirmingProfileReplacement) {
            Button("Replace", role: .destructive) {
                Task { await studio.saveProfile(replacingUnreadable: true) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The saved profile cannot be decrypted, for example because it was saved under another "
                 + "vault key. Replacing it deletes it from the vault, so restoring that key later would no "
                 + "longer recover it.")
        }
    }

    private var reviewedToggle: some View {
        Toggle("I have reviewed these facts.", isOn: $confirmProfile)
    }

    private var saveProfileButton: some View {
        Button("Save confirmed profile") {
            Task { await studio.saveProfile() }
        }
        .primaryActionButton()
        .disabled(!confirmProfile)
    }

    // MARK: Session history

    /// What the history card says with no saved answers to show. It sends the user to Privacy
    /// while saving is off, where saving is turned on, and while saved answers cannot be read,
    /// where Privacy says why.
    static func emptyHistoryText(saving: Bool, unreadable: Bool) -> String {
        if unreadable {
            return "Saved answers cannot be read on this Mac. Privacy says why."
        }
        return saving
            ? "No saved answers yet."
            : "Saved answers appear here when encrypted history is enabled in Privacy."
    }

    /// What the history card says above its list when the vault holds older answers than it returned
    /// (`Vault.historyLimit`, STO-10), or nil when it returned every one, even exactly that many. Older answers
    /// stay saved until retention deletes them, but the list and its search do not reach them. "At most",
    /// because a row deleted since the last reload leaves one fewer.
    static func historyLimitText(olderExist: Bool) -> String? {
        guard olderExist else {
            return nil
        }
        return "At most the latest \(Vault.historyLimit) sessions are listed. Older saved sessions are not listed or "
            + "searched."
    }

    private var historyPage: some View {
        Card("Saved sessions") {
            let unreadable = studio.vaultKeyMissing || studio.eraseIncomplete
            if studio.history.isEmpty && studio.consentToSave && !unreadable {
                EmptyState(icon: "clock.arrow.circlepath", text: Self.emptyHistoryText(saving: true, unreadable: false))
            } else if studio.history.isEmpty {
                EmptyState(icon: "clock.arrow.circlepath",
                           text: Self.emptyHistoryText(saving: studio.consentToSave, unreadable: unreadable)) {
                    Button("Open Privacy") { studio.page = .privacy }
                        .secondaryActionButton()
                        .controlSize(.small)
                }
            } else {
                searchField
                // Above the list, where it is seen without scrolling past 500 rows, and beside the search
                // it also limits.
                if let limit = Self.historyLimitText(olderExist: studio.olderHistoryExists) {
                    Text(limit)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                let filtered = studio.history.filter {
                    search.isEmpty || ($0.question + $0.answer).localizedCaseInsensitiveContains(search)
                }
                if filtered.isEmpty {
                    EmptyState(icon: "magnifyingglass", text: "No saved answers match “\(search)”.")
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(filtered.enumerated()), id: \.element.id) { index, entry in
                            if index > 0 {
                                HairlineDivider()
                            }
                            historyRow(entry)
                                .padding(.vertical, 10)
                        }
                    }
                }
            }
        }
        .alert(
            "Delete this saved answer?",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            presenting: deleting
        ) { entry in
            Button("Delete", role: .destructive) {
                Task { await studio.deleteEntry(entry) }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("Search questions or responses", text: $search)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                // A plain field's placeholder is not a name, so assistive apps get the same words.
                .accessibilityLabel("Search questions or responses")
                // Escape clears the search, as in other Mac search fields.
                .onExitCommand {
                    search = ""
                }
            if !search.isEmpty {
                Button {
                    search = ""
                    // The button goes away with the text, so keyboard focus returns to the field.
                    searchFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .wellBackground(cornerRadius: 8)
        // The same focus ring as the fields on API configuration.
        .wellFocusRing(searchFocused)
    }

    private func historyRow(_ entry: SessionEntry) -> some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(entry.date.formatted())
                    Text("·")
                    Text(entry.model)
                        .font(.caption.monospaced())
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                Text(entry.question)
                    .bold()
                    .fixedSize(horizontal: false, vertical: true)
                FormattedAnswer(text: entry.answer, answerName: AccessibilityNames.savedAnswer(date: entry.date))

                Button("Delete saved answer", role: .destructive) { deleting = entry }
                    .secondaryActionButton()
                    .controlSize(.small)
                    .padding(.top, 4)
                    // Every open row has this button, so its name says which answer it deletes.
                    .accessibilityLabel(AccessibilityNames.deleteSavedAnswer(date: entry.date))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .wellBackground(cornerRadius: 10)
            .padding(.top, 8)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.question)
                        .lineLimit(1)
                    Text(AccessibilityNames.shownTime(entry.date))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                Text(entry.mode)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .pillBackground()
            }
            // One name for the row, with the time to the second: two answers to one question can
            // share the minute the row shows.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(AccessibilityNames.savedAnswerRow(question: entry.question, date: entry.date,
                                                                  mode: entry.mode))
        }
    }

    // MARK: Analytics

    private var analyticsPage: some View {
        Card("Session activity") {
            let combined = (studio.history + studio.current).map { ($0.id, $0) }
            let entries = Array(Dictionary(combined, uniquingKeysWith: { first, _ in first }).values)

            LabeledContent("Completed answers") {
                Text("\(entries.count)")
                    .font(.system(size: 20, weight: .semibold).monospacedDigit())
                    .contentTransition(.numericText())
            }
            .labeledContentStyle(RowLabeledContentStyle())

            HairlineDivider()

            if entries.isEmpty {
                EmptyState(icon: "chart.bar", text: "Complete a question to see activity by interview mode.")
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Dictionary(grouping: entries, by: \.mode).keys.sorted(), id: \.self) { mode in
                        let count = entries.filter { $0.mode == mode }.count
                        modeRow(mode, count: count, total: entries.count)
                    }
                }
            }
        }
    }

    private func modeRow(_ mode: String, count: Int, total: Int) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                Text(mode)
                    .frame(width: 144, alignment: .leading)
                ProgressView(value: Double(count), total: Double(max(1, total)))
                    .tint(NexusTheme.accent)
                Text("\(count)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 36, alignment: .trailing)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(mode)
                    Spacer()
                    Text("\(count)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: Double(count), total: Double(max(1, total)))
                    .tint(NexusTheme.accent)
            }
        }
    }

    // MARK: Performance

    private var performancePage: some View {
        VStack(alignment: .leading, spacing: NexusTheme.cardSpacing) {
            Card("This app run") {
                MetricRow {
                    MetricTile(
                        label: "Inference requests",
                        value: "\(studio.requests)"
                    )
                    MetricTile(
                        label: "Failed requests",
                        value: "\(studio.failures)",
                        warning: studio.failures > 0
                    )
                    MetricTile(
                        label: "Error rate",
                        value: studio.requests > 0
                            ? String(format: "%.1f%%", Double(studio.failures) * 100 / Double(studio.requests))
                            : Self.noSamples
                    )
                }
            }

            Card("Current session latency") {
                let times = studio.current.compactMap(\.firstTokenMS).sorted()
                MetricRow {
                    ForEach([50, 95, 99], id: \.self) { percentile in
                        MetricTile(
                            label: "TTFT · p\(percentile)",
                            value: Self.percentile(times, percentile)
                        )
                    }
                    MetricTile(
                        label: "Completed",
                        value: "\(times.count)"
                    )
                    MetricTile(
                        label: "Last OCR pass",
                        value: studio.capture.lastOCRMilliseconds > 0
                            ? String(format: "%.1f ms", studio.capture.lastOCRMilliseconds)
                            : Self.noSamples
                    )
                }
            }
        }
    }

    static func percentile(_ values: [Double], _ percent: Int) -> String {
        guard !values.isEmpty else { return noSamples }
        let idx = max(0, Int(ceil(Double(percent) * Double(values.count) / 100)) - 1)
        return String(format: "%.1f ms", values[idx])
    }

    // MARK: Reading a profile file

    nonisolated static func readProfile(_ url: URL) throws -> String {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let info = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard info.isRegularFile == true, let size = info.fileSize, size <= 5_000_000 else {
            throw ReadFailure.size
        }
        let text: String
        if url.pathExtension.lowercased() == "pdf" {
            guard let pdf = PDFDocument(url: url), pdf.pageCount <= 40, let value = pdf.string else {
                throw ReadFailure.content
            }
            text = value
        } else {
            text = try String(contentsOf: url, encoding: .utf8)
        }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ReadFailure.content
        }
        guard text.utf8.count <= 128_000 else {
            throw ReadFailure.size
        }
        return text
    }

    enum ReadFailure: LocalizedError {
        case size
        case content
        var errorDescription: String? {
            if self == .size {
                return "Choose a file under 5 MB with up to 128 KB of text."
            }
            return "Choose a UTF-8 text file or a PDF with selectable text and up to 40 pages."
        }
    }
}

// MARK: - Components

/// The profile text in a well, with a hint while it is empty. The hint is drawn behind the text, so
/// clicks reach the editor, and assistive apps read only the editor's "Profile" label.
private struct ProfileEditor: View {
    @Binding var text: String

    var body: some View {
        TextEditor(text: $text)
            .font(.body)
            .scrollContentBackground(.hidden)
            .padding(8)
            .frame(height: 232)
            .background(alignment: .topLeading) {
                if text.isEmpty {
                    // The editor's text starts 5 points in from its own edge.
                    Text("Paste resume and project facts here, or import a text file or PDF.")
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
            .accessibilityLabel("Profile")
    }
}

/// A calm message for a list with nothing in it: a symbol, the words, and an optional action.
private struct EmptyState<Action: View>: View {
    let icon: String
    let text: String
    @ViewBuilder var action: Action

    init(icon: String, text: String, @ViewBuilder action: () -> Action = { EmptyView() }) {
        self.icon = icon
        self.text = text
        self.action = action()
    }

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .regular))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if Action.self != EmptyView.self {
                action
                    .padding(.top, 4)
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
    }
}

/// A label on the left and its value on the right, read as one element.
private struct RowLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            configuration.label
            Spacer(minLength: 12)
            configuration.content
        }
        .accessibilityElement(children: .combine)
    }
}

/// Metric tiles side by side across the card's width, or in a grid when the window is too narrow
/// for one row.
private struct MetricRow<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            // The tiles fill the row's height, so they are one height even when a name wraps.
            HStack(spacing: 12) {
                content
            }
            .fixedSize(horizontal: false, vertical: true)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 152), spacing: 12, alignment: .top)], spacing: 12) {
                content
            }
        }
    }
}

/// One number with its label. A warning adds an orange dot; the number stays in primary text.
/// Before there is anything to measure, "No samples" is smaller and in secondary text, so the
/// numbers stand out.
private struct MetricTile: View {
    let label: String
    let value: String
    var warning = false

    var body: some View {
        let empty = value == LibraryPanel.noSamples
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if warning {
                    Circle()
                        .fill(NexusTheme.warning)
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                }
                SectionLabel(label)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // At least 8 points, and more in a tile beside one whose name wraps, so the value sits
            // at the tile's foot and values in a row line up.
            Spacer(minLength: 8)
            Text(value)
                .font(empty
                      ? .system(size: 15, weight: .medium)
                      : .system(size: 20, weight: .semibold).monospacedDigit())
                .foregroundStyle(empty ? .secondary : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.numericText())
                .frame(height: 24, alignment: .bottomLeading)
        }
        .padding(14)
        .frame(minWidth: 124, maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .wellBackground(cornerRadius: 12)
        .accessibilityElement(children: .combine)
        .accessibilityValue(warning ? "warning" : "")
    }
}
