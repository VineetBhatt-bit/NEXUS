// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI
import UniformTypeIdentifiers

extension Workspace {
    /// Whether this session has anything a session report shows: an answer, a Mock review or a rubric
    /// estimate.
    var hasSessionReport: Bool {
        !answers.current.isEmpty || !mock.reviews.isEmpty || !mock.rubricReviews.isEmpty
    }

    /// This session's report as it stands now. Nothing is written.
    func sessionReport(exported: Date = Date()) -> SessionReport {
        SessionReport(exported: exported, page: page, liveMode: mode, mockTrack: mock.topic,
                      entries: answers.current, records: answers.records, mockReviews: mock.reviews,
                      rubricReviews: mock.rubricReviews, generating: answers.busy)
    }
}

/// Writes a session report to the file the user chose.
enum SessionReportFile {
    /// Writes `text` to `url`, replacing any file there, and makes it readable and writable by the user
    /// only, because the report holds the session's questions and answers unencrypted.
    static func write(_ text: String, to url: URL) throws {
        try Data(text.utf8).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

/// The toolbar's "Export report" button. It shows a save panel, and the report is written only to the
/// file the user chooses there: nothing is written without that choice. The report is made when the
/// button is clicked. Disabled while the session has nothing to report.
///
/// Provisional: the button's place, words and icon wait for the owner's review.
struct SessionReportButton: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        Button("Export report", systemImage: "square.and.arrow.up") {
            export()
        }
        .help("Save this session's answers, Mock reviews and rubric estimates as a Markdown file")
        .disabled(!studio.hasSessionReport)
    }

    private func export() {
        let report = studio.sessionReport()
        let panel = NSSavePanel()
        panel.title = "Export Session Report"
        panel.message = "The report holds this session's questions and answers. It is saved unencrypted."
        panel.nameFieldStringValue = report.fileName()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }
        do {
            try SessionReportFile.write(report.markdown(), to: url)
            studio.message = "Session report saved."
        } catch {
            studio.message = "The session report was not saved. " + error.localizedDescription
        }
    }
}
