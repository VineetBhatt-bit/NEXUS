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
    /// Writes `text` to `url`, replacing any file there. The report holds the session's questions and
    /// answers unencrypted, so it is readable and writable by the user only from the moment it exists:
    /// it is written to a new file beside `url` that is created with that mode (`stage`), then renamed
    /// over `url` in one step, so no reader ever sees a partial report or one with wider permissions.
    static func write(_ text: String, to url: URL) throws {
        let staged = try stage(text, beside: url)
        guard rename(staged.path, url.path) == 0 else {
            let code = errno
            unlink(staged.path)
            throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
        }
    }

    /// Writes `text` to a new hidden file in `url`'s folder, created for the user only (mode 0600), and
    /// returns it. Nothing else is changed. The file is removed again if writing it fails.
    static func stage(_ text: String, beside url: URL) throws -> URL {
        let name = "." + url.lastPathComponent + "." + UUID().uuidString + ".tmp"
        let staged = url.deletingLastPathComponent().appendingPathComponent(name)
        let descriptor = open(staged.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        do {
            // The umask can only narrow the mode `open` was given; this makes it exactly 0600.
            guard fchmod(descriptor, 0o600) == 0 else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
            try handle.write(contentsOf: Data(text.utf8))
            try handle.close()
        } catch {
            try? handle.close()
            unlink(staged.path)
            throw error
        }
        return staged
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
