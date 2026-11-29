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
            Card("Resume and project facts") {
                Text("Review imported text and keep only details you can substantiate. The saved profile is available when you choose to attach it.").foregroundStyle(.secondary)
                PromptEditor(label: "Profile", text: $studio.profile, height: 230)
                Toggle("I have reviewed these facts.", isOn: $confirmProfile)
                HStack {
                    Button("Import text or PDF…") { importing = true }
                    Button("Save confirmed profile") { Task { await studio.saveProfile() } }.buttonStyle(.borderedProminent).disabled(!confirmProfile)
                }
            }.onChange(of: studio.profile) { _, _ in confirmProfile = false }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .pdf, UTType(filenameExtension: "md") ?? .text]) { result in
                Task {
                    do {
                        let url = try result.get()
                        studio.profile = try await Task.detached { try Self.readProfile(url) }.value
                        confirmProfile = false
                    } catch { studio.message = error.localizedDescription }
                }
            }
        case .history:
            Card("Saved sessions") {
                TextField("Search questions or responses", text: $search).textFieldStyle(.roundedBorder)
                if studio.history.isEmpty { Text("Saved answers appear here when encrypted history is enabled in Privacy.").foregroundStyle(.secondary) }
                ForEach(studio.history.filter { search.isEmpty || ($0.question + $0.answer).localizedCaseInsensitiveContains(search) }) { entry in
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(entry.date.formatted() + "  ·  " + entry.model).font(.caption).foregroundStyle(.secondary)
                            Text(entry.question).bold(); Text(entry.answer).textSelection(.enabled)
                            Button("Delete saved answer", role: .destructive) { deleting = entry }
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(8)
                    } label: { VStack(alignment: .leading) { Text(entry.question).lineLimit(1); Text(entry.mode).font(.caption).foregroundStyle(.secondary) } }
                    Divider()
                }
            }.alert("Delete this saved answer?", isPresented: Binding(get:{ deleting != nil },set:{ if !$0 { deleting = nil } }), presenting: deleting) { entry in
                Button("Delete", role: .destructive) { Task { await studio.deleteEntry(entry) } }; Button("Cancel", role: .cancel) {}
            }
        case .analytics:
            Card("Session activity") {
                let entries = Array(Dictionary((studio.history + studio.current).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }).values)
                LabeledContent("Completed answers", value: String(entries.count))
                ForEach(Dictionary(grouping: entries, by: \.mode).keys.sorted(), id: \.self) { mode in
                    let count = entries.filter { $0.mode == mode }.count
                    HStack { Text(mode).frame(width: 145, alignment: .leading); ProgressView(value: Double(count), total: Double(max(1,entries.count))); Text("\(count)").monospacedDigit() }
                }
                if entries.isEmpty { Text("Complete a question to see activity by interview mode.").foregroundStyle(.secondary) }
            }
        default:
            Card("This app run") {
                LabeledContent("Inference requests", value: String(studio.requests))
                LabeledContent("Failed requests", value: String(studio.failures))
                LabeledContent("Error rate", value: studio.requests > 0 ? String(format:"%.1f%%", Double(studio.failures)*100/Double(studio.requests)) : "No samples")
            }
            Card("Current session latency") {
                let times = studio.current.compactMap(\.firstTokenMS).sorted()
                ForEach([50,95,99], id:\.self) { percentile in
                    LabeledContent("First answer token · p\(percentile)", value: Self.percentile(times, percentile))
                }
                LabeledContent("Completed requests", value: String(times.count))
                LabeledContent("Last OCR pass", value: studio.capture.lastOCRMilliseconds > 0 ? String(format:"%.1f ms",studio.capture.lastOCRMilliseconds) : "No samples")
            }
        }
    }
    static func percentile(_ values: [Double], _ percent: Int) -> String {
        guard !values.isEmpty else { return "No samples" }
        return String(format:"%.1f ms", values[max(0, Int(ceil(Double(percent) * Double(values.count)/100))-1)])
    }
    static func readProfile(_ url: URL) throws -> String {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let info = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard info.isRegularFile == true, let size = info.fileSize, size <= 5_000_000 else { throw ReadFailure.size }
        let text: String
        if url.pathExtension.lowercased() == "pdf" {
            guard let pdf = PDFDocument(url: url), pdf.pageCount <= 40, let value = pdf.string else { throw ReadFailure.content }
            text = value
        } else { text = try String(contentsOf: url, encoding: .utf8) }
        guard !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { throw ReadFailure.content }
        guard text.utf8.count <= 128_000 else { throw ReadFailure.size }
        return text
    }
    enum ReadFailure: LocalizedError {
        case size, content
        var errorDescription: String? {
            self == .size ? "Choose a file under 5 MB with up to 128 KB of text." : "Choose a UTF-8 text file or a PDF with selectable text and up to 40 pages."
        }
    }
}
