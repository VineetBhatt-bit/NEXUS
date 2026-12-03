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

    var body: some View {
        switch page {
        case .knowledge:
            Card("Resume and project facts", glow: NexusTheme.mint) {
                Text("Review imported text and keep only details you can substantiate. "
                     + "The saved profile is available when you choose to attach it.")
                    .foregroundStyle(.secondary)
                PromptEditor(label: "Profile", text: $studio.profile, height: 230)
                Toggle("I have reviewed these facts.", isOn: $confirmProfile)
                GlassCluster(spacing: 10) {
                    HStack(spacing: 10) {
                        Button("Import text or PDF…") { importing = true }
                            .glassSecondaryButton()
                        Button("Save confirmed profile") {
                            Task { await studio.saveProfile() }
                        }
                        .glassProminentButton()
                        .disabled(!confirmProfile)
                    }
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

        case .history:
            Card("Saved sessions", glow: NexusTheme.cyan) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Search questions or responses", text: $search)
                        .textFieldStyle(.plain)
                    if !search.isEmpty {
                        Button {
                            search = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .liquidGlassCapsule()

                if studio.history.isEmpty {
                    Text("Saved answers appear here when encrypted history is enabled in Privacy.")
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                }

                let filtered = studio.history.filter {
                    search.isEmpty || ($0.question + $0.answer).localizedCaseInsensitiveContains(search)
                }
                ForEach(filtered) { entry in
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
                            FormattedAnswer(text: entry.answer)

                            Button("Delete saved answer", role: .destructive) { deleting = entry }
                                .glassSecondaryButton()
                                .controlSize(.small)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))
                    } label: {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.question)
                                    .lineLimit(1)
                                Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(entry.mode)
                                .font(.system(size: 10, weight: .semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .liquidGlassCapsule(tint: NexusTheme.cyan)
                        }
                    }
                    GlassDivider()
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

        case .analytics:
            Card("Session activity", glow: NexusTheme.violet) {
                let combined = (studio.history + studio.current).map { ($0.id, $0) }
                let entries = Array(Dictionary(combined, uniquingKeysWith: { first, _ in first }).values)

                LabeledContent("Completed answers") {
                    Text("\(entries.count)")
                        .font(.headline.monospacedDigit())
                        .contentTransition(.numericText())
                }

                if !entries.isEmpty {
                    GlassDivider()
                }

                ForEach(Dictionary(grouping: entries, by: \.mode).keys.sorted(), id: \.self) { mode in
                    let count = entries.filter { $0.mode == mode }.count
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            Text(mode)
                                .frame(width: 145, alignment: .leading)
                            ProgressView(value: Double(count), total: Double(max(1, entries.count)))
                                .tint(NexusTheme.mint)
                            Text("\(count)")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .frame(width: 34, alignment: .trailing)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(mode)
                                Spacer()
                                Text("\(count)").monospacedDigit().foregroundStyle(.secondary)
                            }
                            ProgressView(value: Double(count), total: Double(max(1, entries.count)))
                                .tint(NexusTheme.mint)
                        }
                    }
                }

                if entries.isEmpty {
                    Text("Complete a question to see activity by interview mode.")
                        .foregroundStyle(.secondary)
                }
            }

        default:
            VStack(alignment: .leading, spacing: 18) {
                Card("This app run", glow: NexusTheme.mint) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 12)], spacing: 12) {
                        MetricTile(
                            label: "Inference requests",
                            value: "\(studio.requests)",
                            accent: NexusTheme.mint
                        )
                        MetricTile(
                            label: "Failed requests",
                            value: "\(studio.failures)",
                            accent: studio.failures > 0 ? .orange : NexusTheme.cyan
                        )
                        MetricTile(
                            label: "Error rate",
                            value: studio.requests > 0
                                ? String(format: "%.1f%%", Double(studio.failures) * 100 / Double(studio.requests))
                                : "No samples",
                            accent: NexusTheme.violet
                        )
                    }
                }

                Card("Current session latency", glow: NexusTheme.cyan) {
                    let times = studio.current.compactMap(\.firstTokenMS).sorted()
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                        ForEach([50, 95, 99], id: \.self) { percentile in
                            MetricTile(
                                label: "TTFT · p\(percentile)",
                                value: Self.percentile(times, percentile),
                                accent: NexusTheme.cyan
                            )
                        }
                        MetricTile(
                            label: "Completed",
                            value: "\(times.count)",
                            accent: NexusTheme.mint
                        )
                        MetricTile(
                            label: "Last OCR pass",
                            value: studio.capture.lastOCRMilliseconds > 0
                                ? String(format: "%.1f ms", studio.capture.lastOCRMilliseconds)
                                : "No samples",
                            accent: NexusTheme.violet
                        )
                    }
                }
            }
        }
    }

    static func percentile(_ values: [Double], _ percent: Int) -> String {
        guard !values.isEmpty else { return "No samples" }
        let idx = max(0, Int(ceil(Double(percent) * Double(values.count) / 100)) - 1)
        return String(format: "%.1f ms", values[idx])
    }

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

private struct MetricTile: View {
    let label: String
    let value: String
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 18, weight: .semibold, design: .monospaced))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.numericText())
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.16), accent.opacity(0.16), .white.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
        )
    }
}
